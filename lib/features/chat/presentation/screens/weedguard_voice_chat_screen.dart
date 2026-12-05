import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import '../../data/natural_tts_helper.dart';
import '../../data/weedguard_chat_service.dart';
import '../../models/chat_message_model.dart';

enum _VoiceChatPhase {
  listening,
  thinking,
  speaking,
  idle,
  permissionDenied,
}

/// Interactive full-screen Voice Chat powered by cloud AI models (HTTP 200 OK),
/// real-time Speech-to-Text with automatic language detection (English, Kannada, Hindi),
/// and natural Text-to-Speech readout with synchronized left/right animated waveforms.
class WeedGuardVoiceChatScreen extends StatefulWidget {
  final String initialLanguageCode;
  final List<ChatMessage> initialHistory;
  final void Function(ChatMessage userMessage, ChatMessage aiMessage)? onTurnCompleted;

  const WeedGuardVoiceChatScreen({
    super.key,
    required this.initialLanguageCode,
    this.initialHistory = const [],
    this.onTurnCompleted,
  });

  @override
  State<WeedGuardVoiceChatScreen> createState() => _WeedGuardVoiceChatScreenState();
}

class _WeedGuardVoiceChatScreenState extends State<WeedGuardVoiceChatScreen>
    with SingleTickerProviderStateMixin {
  final stt.SpeechToText _speech = stt.SpeechToText();
  final NaturalTtsHelper _ttsHelper = NaturalTtsHelper();
  late final AnimationController _waveController;
  final ValueNotifier<double> _soundLevel = ValueNotifier<double>(0.0);

  late List<ChatMessage> _conversationHistory;
  late String _activeLanguageCode;
  List<stt.LocaleName> _availableLocales = [];

  _VoiceChatPhase _phase = _VoiceChatPhase.idle;
  bool _isSpeechInitialized = false;
  bool _isDisposed = false;
  bool _isStartingListening = false;
  bool _querySubmitted = false;
  bool _exitAfterSpeech = false;

  /// Monotonic epoch incremented on every phase/session transition so stale
  /// async STT, TTS, timer, and API callbacks are safely discarded.
  int _sessionEpoch = 0;
  int _listenSessionEpoch = -1;
  int _speakSessionEpoch = -1;

  int _silentRestartCount = 0;
  static const int _maxSilentRestarts = 6;

  String _recognizedText = '';
  String _aiResponseText = '';
  String? _errorText;
  Timer? _silenceTimer;
  Timer? _restartTimer;

  @override
  void initState() {
    super.initState();
    _conversationHistory = List<ChatMessage>.from(widget.initialHistory);
    _activeLanguageCode = widget.initialLanguageCode;
    if (_activeLanguageCode != 'kn' && _activeLanguageCode != 'hi' && _activeLanguageCode != 'en') {
      _activeLanguageCode = 'en';
    }

    _waveController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );

    if (_conversationHistory.isEmpty) {
      _restoreLatestVoiceHistory();
    }
    _initTts();
    _requestPermissionAndStart();
  }

  Future<void> _restoreLatestVoiceHistory() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool('weedguard_active_chat_cleared') == true) return;
      final raw = prefs.getString('weedguard_chat_history_v1');
      if (raw == null || raw.isEmpty) return;
      final historyList = jsonDecode(raw) as List<dynamic>;
      if (historyList.isEmpty) return;
      final latest = historyList.first as Map<String, dynamic>;
      final msgsJson = latest['messages'] as List<dynamic>? ?? [];
      if (msgsJson.isEmpty) return;

      final restored = msgsJson
          .map((m) {
            final map = m as Map<String, dynamic>;
            return ChatMessage(
              id: map['id'] as String? ??
                  'restored_${DateTime.now().millisecondsSinceEpoch}',
              text: map['text'] as String? ?? '',
              sender: (map['isUser'] as bool? ?? false)
                  ? MessageSender.user
                  : MessageSender.ai,
              isError: map['isError'] as bool? ?? false,
            );
          })
          .where((m) => !m.isError && m.text.trim().isNotEmpty)
          .toList();

      if (mounted && !_isDisposed && restored.isNotEmpty && _conversationHistory.isEmpty) {
        setState(() {
          _conversationHistory.addAll(restored);
        });
      }
    } catch (_) {}
  }

  Future<void> _saveVoiceSessionToHistory() async {
    if (_conversationHistory.isEmpty) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('weedguard_chat_history_v1');
      List<dynamic> historyList = [];
      if (raw != null) {
        historyList = jsonDecode(raw) as List<dynamic>;
      }
      final firstUserMsg = _conversationHistory.firstWhere(
        (m) => m.sender == MessageSender.user,
        orElse: () => _conversationHistory.first,
      );
      final title = firstUserMsg.text.length > 50
          ? '${firstUserMsg.text.substring(0, 48)}...'
          : firstUserMsg.text;
      final session = {
        'id': 'sess_${DateTime.now().millisecondsSinceEpoch}',
        'title': title,
        'timestamp': DateTime.now().toIso8601String(),
        'messages': _conversationHistory
            .map((m) => {
                  'id': m.id,
                  'text': m.text,
                  'isUser': m.sender == MessageSender.user,
                  'isError': m.isError,
                })
            .toList(),
      };
      historyList.removeWhere((item) => item['title'] == title);
      historyList.insert(0, session);
      if (historyList.length > 25) {
        historyList = historyList.sublist(0, 25);
      }
      await prefs.setString('weedguard_chat_history_v1', jsonEncode(historyList));
      await prefs.setBool('weedguard_active_chat_cleared', false);
    } catch (_) {}
  }

  void _setPhase(_VoiceChatPhase nextPhase) {
    _phase = nextPhase;
    if (nextPhase == _VoiceChatPhase.listening || nextPhase == _VoiceChatPhase.speaking) {
      if (!_waveController.isAnimating) {
        _waveController.repeat();
      }
    } else {
      if (_waveController.isAnimating) {
        _waveController.stop();
      }
    }
  }

  Future<void> _initTts() async {
    await _ttsHelper.init(
      onComplete: () {
        if (!mounted || _isDisposed) return;
        if (_phase != _VoiceChatPhase.speaking || _speakSessionEpoch != _sessionEpoch) {
          return;
        }
        if (_exitAfterSpeech) {
          _handleCancelOrBack();
          return;
        }
        final completedEpoch = _speakSessionEpoch;
        setState(() {
          _setPhase(_VoiceChatPhase.idle);
        });
        _restartTimer?.cancel();
        // Allow Android AudioManager to release TTS audio focus before starting SpeechRecognizer
        _restartTimer = Timer(const Duration(milliseconds: 650), () {
          if (mounted &&
              !_isDisposed &&
              _phase == _VoiceChatPhase.idle &&
              _sessionEpoch == completedEpoch) {
            _startListening();
          }
        });
      },
      onError: (_) {
        if (!mounted || _isDisposed) return;
        if (_exitAfterSpeech) {
          _handleCancelOrBack();
          return;
        }
        if (_phase == _VoiceChatPhase.speaking && _speakSessionEpoch == _sessionEpoch) {
          setState(() {
            _setPhase(_VoiceChatPhase.idle);
          });
        }
      },
      onCancel: () {
        if (!mounted || _isDisposed) return;
        if (_phase == _VoiceChatPhase.speaking && _speakSessionEpoch == _sessionEpoch) {
          setState(() {
            _setPhase(_VoiceChatPhase.idle);
          });
        }
      },
    );
  }

  String _buildInitialGreeting(String lang) {
    final hour = DateTime.now().hour;
    if (lang == 'kn') {
      if (hour < 12) {
        return 'ನಮಸ್ಕಾರ, ಶುಭೋದಯ! ನಾನು ನಿಮಗೆ ಹೇಗೆ ಸಹಾಯ ಮಾಡಬಹುದು?';
      }
      return 'ನಮಸ್ಕಾರ! ನಾನು ನಿಮಗೆ ಹೇಗೆ ಸಹಾಯ ಮಾಡಬಹುದು?';
    }
    if (lang == 'hi') {
      if (hour < 12) {
        return 'नमस्ते, सुप्रभात! मैं आपकी क्या मदद कर सकता हूँ?';
      }
      return 'नमस्ते! मैं आपकी क्या मदद कर सकता हूँ?';
    }
    if (hour < 12) {
      return 'Hello, good morning! How can I help you today?';
    } else if (hour < 17) {
      return 'Hello, good afternoon! How can I help you today?';
    }
    return 'Hello, good evening! How can I help you today?';
  }

  @override
  void dispose() {
    _isDisposed = true;
    _sessionEpoch++;
    _silenceTimer?.cancel();
    _restartTimer?.cancel();
    _waveController.dispose();
    _soundLevel.dispose();
    try {
      _speech.cancel();
    } catch (_) {}
    _ttsHelper.clearHandlers();
    _ttsHelper.stop(suppressCancelCallback: true);
    super.dispose();
  }

  Future<void> _requestPermissionAndStart() async {
    final status = await Permission.microphone.request();
    if (!mounted || _isDisposed) return;

    if (status.isPermanentlyDenied || status.isDenied) {
      setState(() {
        _setPhase(_VoiceChatPhase.permissionDenied);
      });
      return;
    }

    await _initializeSpeech();
    if (!mounted || _isDisposed) return;

    // Greet the user first in their selected language, then start listening automatically
    final greeting = _buildInitialGreeting(_activeLanguageCode);
    final speakEpoch = ++_sessionEpoch;
    _speakSessionEpoch = speakEpoch;
    setState(() {
      _aiResponseText = greeting;
      _setPhase(_VoiceChatPhase.speaking);
    });
    await _ttsHelper.speak(greeting, fallbackLanguageCode: _activeLanguageCode);
  }

  Future<void> _initializeSpeech() async {
    try {
      if (!_isSpeechInitialized) {
        _isSpeechInitialized = await _speech.initialize(
          onStatus: (status) {
            if (!mounted || _isDisposed) return;
            if (_phase != _VoiceChatPhase.listening ||
                _querySubmitted ||
                _listenSessionEpoch != _sessionEpoch) {
              return;
            }
            if (status == 'listening') {
              return;
            }
            if (status == 'notListening' || status == 'done') {
              _soundLevel.value = 0.0;
              if (_recognizedText.trim().isNotEmpty) {
                _silenceTimer?.cancel();
                _submitQuery(_recognizedText.trim(), _listenSessionEpoch);
              } else {
                _handleSilentSttEnd(_listenSessionEpoch);
              }
            }
          },
          onError: (error) {
            debugPrint('[VoiceChat STT] error: ${error.errorMsg} (permanent: ${error.permanent})');
            if (!mounted || _isDisposed) return;
            if (_phase != _VoiceChatPhase.listening ||
                _querySubmitted ||
                _listenSessionEpoch != _sessionEpoch) {
              return;
            }
            _soundLevel.value = 0.0;
            if (_recognizedText.trim().isNotEmpty) {
              _silenceTimer?.cancel();
              _submitQuery(_recognizedText.trim(), _listenSessionEpoch);
              return;
            }
            final msg = error.errorMsg.toLowerCase();
            final isRecoverable = msg.contains('no_match') ||
                msg.contains('timeout') ||
                msg.contains('busy') ||
                msg.contains('client') ||
                !error.permanent;
            if (isRecoverable && _silentRestartCount < _maxSilentRestarts) {
              _handleSilentSttEnd(_listenSessionEpoch);
            } else {
              setState(() => _setPhase(_VoiceChatPhase.idle));
            }
          },
        );
        if (_isSpeechInitialized) {
          _availableLocales = await _speech.locales();
        }
      }
    } catch (_) {
      if (mounted && !_isDisposed) {
        setState(() => _setPhase(_VoiceChatPhase.idle));
      }
    }
  }

  String _resolveLocaleId(String langCode) {
    final fallbackLocale = switch (langCode) {
      'kn' => 'kn_IN',
      'hi' => 'hi_IN',
      _ => 'en_IN',
    };
    if (_availableLocales.isEmpty) {
      return fallbackLocale;
    }

    final preferredPrefixes = switch (langCode) {
      'kn' => ['kn_in', 'kn-in', 'kn'],
      'hi' => ['hi_in', 'hi-in', 'hi'],
      _ => ['en_in', 'en-in', 'en_us', 'en-us', 'en'],
    };

    for (final prefix in preferredPrefixes) {
      for (final loc in _availableLocales) {
        final id = loc.localeId.toLowerCase();
        if (id == prefix || id.startsWith('${prefix}_') || id.startsWith('$prefix-')) {
          return loc.localeId;
        }
      }
    }
    return fallbackLocale;
  }

  void _handleSilentSttEnd(int epoch) {
    if (!mounted || _isDisposed || _querySubmitted || epoch != _sessionEpoch) return;
    if (_silentRestartCount >= _maxSilentRestarts) {
      setState(() => _setPhase(_VoiceChatPhase.idle));
      return;
    }
    _silentRestartCount++;
    _restartTimer?.cancel();
    _restartTimer = Timer(const Duration(milliseconds: 350), () {
      if (mounted &&
          !_isDisposed &&
          !_querySubmitted &&
          _phase == _VoiceChatPhase.listening &&
          _sessionEpoch == epoch &&
          !_speech.isListening) {
        _startListening(resetSilentCount: false);
      }
    });
  }

  Future<void> _startListening({bool allowRetry = true, bool resetSilentCount = true}) async {
    if (_isDisposed || _isStartingListening) return;
    _isStartingListening = true;
    final myEpoch = ++_sessionEpoch;
    _listenSessionEpoch = myEpoch;
    _querySubmitted = false;
    _silenceTimer?.cancel();
    _restartTimer?.cancel();
    if (resetSilentCount) {
      _silentRestartCount = 0;
    }

    try {
      if (_phase == _VoiceChatPhase.speaking) {
        await _ttsHelper.stop(suppressCancelCallback: true);
        await Future.delayed(const Duration(milliseconds: 200));
        if (_isDisposed || _sessionEpoch != myEpoch) return;
      }

      if (_speech.isListening) {
        try {
          await _speech.cancel();
        } catch (_) {}
        await Future.delayed(const Duration(milliseconds: 220));
        if (_isDisposed || _sessionEpoch != myEpoch) return;
      }

      if (!_isSpeechInitialized) {
        await _initializeSpeech();
      }
      if (!_isSpeechInitialized || _isDisposed || _sessionEpoch != myEpoch) return;

      final targetLocale = _resolveLocaleId(_activeLanguageCode);

      _soundLevel.value = 0.0;
      if (mounted) {
        setState(() {
          _setPhase(_VoiceChatPhase.listening);
          _recognizedText = '';
          _errorText = null;
        });
      }

      await _speech.listen(
        onResult: (result) {
          if (!mounted ||
              _isDisposed ||
              _querySubmitted ||
              _phase != _VoiceChatPhase.listening ||
              _listenSessionEpoch != _sessionEpoch) {
            return;
          }
          final words = result.recognizedWords;
          if (words.trim().isNotEmpty) {
            _silentRestartCount = 0;
            final detectedLang = _detectLanguage(words);
            setState(() {
              _recognizedText = words;
              _activeLanguageCode = detectedLang;
            });
            if (result.finalResult) {
              _silenceTimer?.cancel();
              _submitQuery(words.trim(), _listenSessionEpoch);
            } else {
              _scheduleAutoSubmit(_listenSessionEpoch);
            }
          }
        },
        listenOptions: stt.SpeechListenOptions(
          listenMode: stt.ListenMode.confirmation,
          partialResults: true,
          cancelOnError: false,
          autoPunctuation: true,
          localeId: targetLocale,
          listenFor: const Duration(seconds: 60),
          pauseFor: const Duration(seconds: 10),
        ),
        onSoundLevelChange: (level) {
          if (!mounted ||
              _isDisposed ||
              _phase != _VoiceChatPhase.listening ||
              _listenSessionEpoch != _sessionEpoch) {
            return;
          }
          final norm = level > -1.0 ? ((level + 1.0) / 11.0).clamp(0.0, 1.0) : 0.0;
          // Smooth jitter without calling setState()
          _soundLevel.value = (_soundLevel.value * 0.35 + norm * 0.65);
        },
      );

      // If Android SpeechRecognizer did not enter listening state (e.g., audio focus race),
      // retry once cleanly with system default locale.
      if (allowRetry && !_speech.isListening && mounted && !_isDisposed && _sessionEpoch == myEpoch) {
        await Future.delayed(const Duration(milliseconds: 400));
        if (mounted &&
            !_isDisposed &&
            !_speech.isListening &&
            !_querySubmitted &&
            _sessionEpoch == myEpoch) {
          _isStartingListening = false;
          await _startListening(allowRetry: false, resetSilentCount: false);
          return;
        }
      }
    } catch (_) {
      if (mounted && !_isDisposed && _sessionEpoch == myEpoch) {
        setState(() => _setPhase(_VoiceChatPhase.idle));
      }
    } finally {
      _isStartingListening = false;
    }
  }

  String _detectLanguage(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return _activeLanguageCode;

    if (RegExp(r'[\u0C80-\u0CFF]').hasMatch(trimmed)) {
      return 'kn';
    }
    if (RegExp(r'[\u0900-\u097F]').hasMatch(trimmed)) {
      return 'hi';
    }

    final words = trimmed.toLowerCase().split(RegExp(r'\s+'));
    const kannadaKeywords = {
      'kale', 'kalegalu', 'hullu', 'hege', 'yava', 'yavudu', 'beku', 'agide',
      'bithane', 'thota', 'neeru', 'gobbara', 'gida', 'gidagalu', 'namaskara',
      'madodu', 'madbeku', 'tholisodu', 'haku', 'raitha', 'raitharu', 'kabbina',
      'bhatta', 'jola', 'tomatada', 'bella', 'kallu', 'kelsa', 'oota'
    };
    const hindiKeywords = {
      'ghaas', 'khet', 'kheti', 'fasal', 'dawa', 'dawai', 'kaise', 'kya', 'kare',
      'rokne', 'upay', 'namaste', 'namashkar', 'podha', 'patti', 'keede',
      'paani', 'mitti', 'gehun', 'chawal', 'dhaan', 'ganna', 'tamatar', 'khad',
      'kharpatwar', 'safai', 'bataye', 'batao', 'chahiye', 'hoga', 'hai', 'hain'
    };

    int knScore = 0;
    int hiScore = 0;
    for (final w in words) {
      if (kannadaKeywords.contains(w)) knScore += 2;
      if (hindiKeywords.contains(w)) hiScore += 2;
    }

    if (knScore > hiScore && knScore > 0) return 'kn';
    if (hiScore > knScore && hiScore > 0) return 'hi';
    // Keep the currently selected language (e.g., 'kn' or 'hi') instead of
    // forcing 'en' when STT returns partial or transliterated Latin text.
    return _activeLanguageCode;
  }

  void _scheduleAutoSubmit(int epoch) {
    _silenceTimer?.cancel();
    _silenceTimer = Timer(const Duration(milliseconds: 1400), () {
      if (mounted &&
          !_isDisposed &&
          !_querySubmitted &&
          epoch == _sessionEpoch &&
          _recognizedText.trim().isNotEmpty &&
          _phase == _VoiceChatPhase.listening) {
        _submitQuery(_recognizedText.trim(), epoch);
      }
    });
  }

  bool _isExitIntent(String text) {
    final normalized = text.trim().toLowerCase().replaceAll(RegExp(r'[.!?]+$'), '');
    if (normalized.isEmpty) return false;

    final exactExit = RegExp(
      r'^(stop|leave|close|exit|quit|bye|goodbye|good bye|see you|see ya|done|finish|finished|thank you|thanks|ಸಾಕು|ಬೈ|ನಿಲ್ಲಿಸಿ|ಮುಚ್ಚಿ|ಹೋಗಿ ಬರುತ್ತೇನೆ|बस|बाय|अलविदा|बंद करो|खत्म)$',
    );
    if (exactExit.hasMatch(normalized)) return true;

    final phraseExit = RegExp(
      r'\b(bye|goodbye|good bye|see you|see ya|end chat|end conversation|stop talking|leave the chat|leave conversation|exit voice|close voice|i am done|i\x27m done|that\x27s all|thats all|no more questions|thank you bye|thanks bye|saaku|hogibartini|hogi baruttene|mugisi|nillisi|alvida|band karo|bas karo|chalta hoon|chalti hoon)\b',
    );
    if (phraseExit.hasMatch(normalized)) return true;

    const nativeExitPhrases = [
      'ಹೋಗಿ ಬರುತ್ತೇನೆ',
      'ಸಾಕು',
      'ಮುಗಿಸಿ',
      'ನಿಲ್ಲಿಸಿ',
      'ಧನ್ಯವಾದ ಬೈ',
      'ಬಂದ್ ಮಾಡಿ',
      'अलविदा',
      'बंद करो',
      'बंद कीजिए',
      'रुक जाओ',
      'धन्यवाद बाय',
      'बस करो',
    ];
    return nativeExitPhrases.any((p) => normalized.contains(p));
  }

  String _buildFarewellMessage(String lang) {
    if (lang == 'kn') {
      return 'ಧನ್ಯವಾದಗಳು! ಉತ್ತಮ ಬೆಳೆಗಾಗಿ ಶುಭಾಶಯಗಳು. ಮತ್ತೆ ಸಿಗೋಣ!';
    }
    if (lang == 'hi') {
      return 'धन्यवाद! आपकी अच्छी फसल की शुभकामनाएँ। फिर मिलेंगे!';
    }
    return 'Thank you! Wishing you a healthy harvest. Goodbye!';
  }

  Future<void> _submitQuery(String query, int fromEpoch) async {
    if (query.isEmpty || _isDisposed || _querySubmitted || fromEpoch != _sessionEpoch) {
      return;
    }
    // Synchronously lock submission before any await to guarantee single-flight per utterance
    _querySubmitted = true;
    final submitEpoch = ++_sessionEpoch;
    _silenceTimer?.cancel();
    _restartTimer?.cancel();
    _soundLevel.value = 0.0;

    try {
      await _speech.cancel();
    } catch (_) {}
    if (!mounted || _isDisposed || _sessionEpoch != submitEpoch) return;

    final detectedLang = _detectLanguage(query);
    if (_isExitIntent(query)) {
      final farewell = _buildFarewellMessage(detectedLang);
      _exitAfterSpeech = true;
      _speakSessionEpoch = submitEpoch;
      setState(() {
        _activeLanguageCode = detectedLang;
        _aiResponseText = farewell;
        _setPhase(_VoiceChatPhase.speaking);
        _errorText = null;
      });
      // Safety timer in case TTS engine does not fire onComplete
      _restartTimer = Timer(const Duration(seconds: 5), () {
        if (mounted && !_isDisposed && _exitAfterSpeech) {
          _handleCancelOrBack();
        }
      });
      await _ttsHelper.speak(farewell, fallbackLanguageCode: detectedLang);
      return;
    }
    final isFirstMessage = _conversationHistory.where((m) => m.sender == MessageSender.user).isEmpty;

    final userMsg = ChatMessage(
      id: 'user_${DateTime.now().millisecondsSinceEpoch}',
      text: query,
      sender: MessageSender.user,
    );

    setState(() {
      _activeLanguageCode = detectedLang;
      _conversationHistory.add(userMsg);
      _setPhase(_VoiceChatPhase.thinking);
      _errorText = null;
    });

    try {
      await _ttsHelper.startStreamingQueue();
      final fullResponseBuffer = StringBuffer();
      var startedSpeaking = false;

      await for (final sentence in WeedGuardChatService.streamVoiceMessage(
        history: _conversationHistory,
        userMessage: query,
        languageCode: _activeLanguageCode,
        isFirstMessage: isFirstMessage,
      )) {
        if (!mounted || _isDisposed || _sessionEpoch != submitEpoch) {
          await _ttsHelper.stop(suppressCancelCallback: true);
          return;
        }

        if (fullResponseBuffer.isNotEmpty) {
          fullResponseBuffer.write(' ');
        }
        fullResponseBuffer.write(sentence);

        if (RegExp(r'[\u0C80-\u0CFF]').hasMatch(sentence)) {
          _activeLanguageCode = 'kn';
        } else if (RegExp(r'[\u0900-\u097F]').hasMatch(sentence)) {
          _activeLanguageCode = 'hi';
        }

        _speakSessionEpoch = submitEpoch;
        if (!startedSpeaking) {
          startedSpeaking = true;
        }
        setState(() {
          _aiResponseText = fullResponseBuffer.toString();
          _setPhase(_VoiceChatPhase.speaking);
        });

        await _ttsHelper.enqueueSentence(
          sentence,
          fallbackLanguageCode: _activeLanguageCode,
        );
      }

      if (!mounted || _isDisposed || _sessionEpoch != submitEpoch) return;

      final responseText = fullResponseBuffer.toString().trim();
      if (responseText.isEmpty) {
        throw Exception('Empty streamed response.');
      }

      _ttsHelper.markStreamComplete();

      final aiMsg = ChatMessage(
        id: 'ai_${DateTime.now().millisecondsSinceEpoch}',
        text: responseText,
        sender: MessageSender.ai,
      );

      setState(() {
        _conversationHistory.add(aiMsg);
      });

      if (widget.onTurnCompleted != null) {
        widget.onTurnCompleted!.call(userMsg, aiMsg);
      } else {
        _saveVoiceSessionToHistory();
      }
    } catch (_) {
      if (!mounted || _isDisposed || _sessionEpoch != submitEpoch) return;
      await _ttsHelper.stop(suppressCancelCallback: true);
      setState(() {
        _recognizedText = '';
        _setPhase(_VoiceChatPhase.idle);
        _errorText = 'AI service unavailable (HTTP 200 OK required). Tap mic to retry.';
      });
    }
  }

  Future<void> _handleMicTap() async {
    HapticFeedback.lightImpact();
    if (_phase == _VoiceChatPhase.permissionDenied) {
      await openAppSettings();
      return;
    }
    if (_phase == _VoiceChatPhase.speaking) {
      // Barge-in: interrupt AI speech immediately and listen
      await _ttsHelper.stop(suppressCancelCallback: true);
      await _startListening();
      return;
    }
    if (_phase == _VoiceChatPhase.listening) {
      if (_recognizedText.trim().isNotEmpty) {
        await _submitQuery(_recognizedText.trim(), _listenSessionEpoch);
      } else {
        _sessionEpoch++;
        _silenceTimer?.cancel();
        _restartTimer?.cancel();
        _soundLevel.value = 0.0;
        try {
          await _speech.cancel();
        } catch (_) {}
        if (mounted && !_isDisposed) {
          setState(() => _setPhase(_VoiceChatPhase.idle));
        }
      }
      return;
    }
    if (_phase == _VoiceChatPhase.idle) {
      await _startListening();
    }
  }

  Future<void> _switchSpokenLanguage(String langCode) async {
    if (_activeLanguageCode == langCode || _isDisposed) return;
    HapticFeedback.selectionClick();
    _sessionEpoch++;
    _querySubmitted = false;
    _silenceTimer?.cancel();
    _restartTimer?.cancel();
    _soundLevel.value = 0.0;
    try {
      await _speech.cancel();
    } catch (_) {}
    await _ttsHelper.stop(suppressCancelCallback: true);

    if (!mounted || _isDisposed) return;
    setState(() {
      _activeLanguageCode = langCode;
      _recognizedText = '';
      _errorText = null;
    });
    await _startListening();
  }

  Future<void> _handleCancelOrBack() async {
    HapticFeedback.lightImpact();
    _isDisposed = true;
    _sessionEpoch++;
    _silenceTimer?.cancel();
    _restartTimer?.cancel();
    try {
      await _speech.cancel();
    } catch (_) {}
    await _ttsHelper.stop(suppressCancelCallback: true);
    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  String _languageBadgeLabel() {
    switch (_activeLanguageCode) {
      case 'kn':
        return 'ಕನ್ನಡ';
      case 'hi':
        return 'हिंदी';
      default:
        return 'English';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFEAF6E3),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final w = constraints.maxWidth;
          final h = constraints.maxHeight;
          final isPulseActive =
              _phase == _VoiceChatPhase.listening || _phase == _VoiceChatPhase.speaking;

          return SizedBox(
            width: w,
            height: h,
            child: Stack(
              children: [
                // 1. Full-screen Voice Chat template background
                Positioned.fill(
                  child: Image.asset(
                    'assets/images/weedguard_voice_chat_bg.png',
                    fit: BoxFit.fill,
                    filterQuality: FilterQuality.high,
                  ),
                ),

                // 2. Top-Left Back Button hitbox
                Positioned(
                  left: w * (10 / 512),
                  top: h * (18 / 1024),
                  width: w * (66 / 512),
                  height: h * (66 / 1024),
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(32),
                      onTap: _handleCancelOrBack,
                      child: const SizedBox.expand(),
                    ),
                  ),
                ),

                // 2b. Top-Right Spoken Language Quick-Switch Pill (EN | ಕನ್ನಡ | हिंदी)
                Positioned(
                  right: w * (14 / 512),
                  top: h * (26 / 1024),
                  child: Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.85),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: const Color(0xFF199E1F).withValues(alpha: 0.35),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (final item in const [
                          ('en', 'EN'),
                          ('kn', 'ಕನ್ನಡ'),
                          ('hi', 'हिंदी'),
                        ])
                          GestureDetector(
                            onTap: () => _switchSpokenLanguage(item.$1),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: _activeLanguageCode == item.$1
                                    ? const Color(0xFF153F00)
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: Text(
                                item.$2,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: _activeLanguageCode == item.$1
                                      ? const Color(0xFF84E865)
                                      : const Color(0xFF153F00),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),

                // 3. Dynamic Speech Bubble Content Overlay
                Positioned(
                  left: w * (84 / 512),
                  top: h * (330 / 1024),
                  width: w * (344 / 512),
                  height: h * (108 / 1024),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF1F9EE).withValues(alpha: 0.94),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: _buildSpeechBubbleContent(),
                  ),
                ),

                // 4. Left Animated Waveform (repaints without widget rebuilds)
                Positioned(
                  left: w * (24 / 512),
                  top: h * (522 / 1024),
                  width: w * (128 / 512),
                  height: h * (108 / 1024),
                  child: IgnorePointer(
                    child: CustomPaint(
                      painter: _VoiceChatSideWavePainter(
                        waveAnimation: _waveController,
                        soundLevel: _soundLevel,
                        isLeft: true,
                        isListening: _phase == _VoiceChatPhase.listening,
                        isSpeakingAi: _phase == _VoiceChatPhase.speaking,
                        isThinking: _phase == _VoiceChatPhase.thinking,
                      ),
                    ),
                  ),
                ),

                // 5. Right Animated Waveform (repaints without widget rebuilds)
                Positioned(
                  left: w * (360 / 512),
                  top: h * (522 / 1024),
                  width: w * (128 / 512),
                  height: h * (108 / 1024),
                  child: IgnorePointer(
                    child: CustomPaint(
                      painter: _VoiceChatSideWavePainter(
                        waveAnimation: _waveController,
                        soundLevel: _soundLevel,
                        isLeft: false,
                        isListening: _phase == _VoiceChatPhase.listening,
                        isSpeakingAi: _phase == _VoiceChatPhase.speaking,
                        isThinking: _phase == _VoiceChatPhase.thinking,
                      ),
                    ),
                  ),
                ),

                // 6. Subtle Animated Glow Ring around Central Mic
                if (isPulseActive)
                  Positioned(
                    left: w * (174 / 512),
                    top: h * (494 / 1024),
                    width: w * (164 / 512),
                    height: h * (164 / 1024),
                    child: IgnorePointer(
                      child: AnimatedBuilder(
                        animation: Listenable.merge([_waveController, _soundLevel]),
                        builder: (context, _) {
                          final level = _phase == _VoiceChatPhase.listening
                              ? _soundLevel.value
                              : (0.48 +
                                      0.34 * math.sin(_waveController.value * 4 * math.pi) +
                                      0.14 * math.cos(_waveController.value * 6 * math.pi))
                                  .clamp(0.2, 0.95);
                          return Container(
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: const Color(0xFF84E865).withValues(
                                  alpha: (0.25 + level * 0.55).clamp(0.0, 0.85),
                                ),
                                width: 2.5 + level * 2.5,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(0xFF84E865).withValues(
                                    alpha: (0.15 + level * 0.30).clamp(0.0, 0.45),
                                  ),
                                  blurRadius: 14 + level * 10,
                                  spreadRadius: 2 + level * 3,
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                  ),

                // 7. Central Mic Button interactive hitbox
                Positioned(
                  left: w * (178 / 512),
                  top: h * (498 / 1024),
                  width: w * (156 / 512),
                  height: h * (156 / 1024),
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      splashColor: const Color(0xFF84E865).withValues(alpha: 0.25),
                      onTap: _handleMicTap,
                      child: const SizedBox.expand(),
                    ),
                  ),
                ),

                // 8. Cancel Pill Button interactive hitbox
                Positioned(
                  left: w * (168 / 512),
                  top: h * (734 / 1024),
                  width: w * (176 / 512),
                  height: h * (68 / 1024),
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(34),
                      splashColor: Colors.red.withValues(alpha: 0.18),
                      onTap: _handleCancelOrBack,
                      child: const SizedBox.expand(),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildSpeechBubbleContent() {
    if (_phase == _VoiceChatPhase.permissionDenied) {
      return const Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            'Mic Permission Needed',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: Color(0xFF153F00),
            ),
            textAlign: TextAlign.center,
          ),
          SizedBox(height: 3),
          Text(
            'Tap the mic button to grant access',
            style: TextStyle(fontSize: 12.5, color: Color(0xFF3E6135), fontWeight: FontWeight.w600),
            textAlign: TextAlign.center,
          ),
        ],
      );
    }

    if (_errorText != null) {
      return Center(
        child: Text(
          _errorText!,
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: Color(0xFFB71C1C),
          ),
        ),
      );
    }

    if (_phase == _VoiceChatPhase.thinking) {
      return Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            'Thinking (${_languageBadgeLabel()})...',
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: Color(0xFF153F00),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '"$_recognizedText"',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: Color(0xFF3E6135),
            ),
          ),
        ],
      );
    }

    if (_phase == _VoiceChatPhase.speaking) {
      final cleanDisplay = _aiResponseText.replaceAll('*', '').replaceAll('#', '').trim();
      return SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.volume_up_rounded, size: 15, color: Color(0xFF199E1F)),
                const SizedBox(width: 5),
                Text(
                  'Speaking (${_languageBadgeLabel()})',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF199E1F),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 3),
            Text(
              cleanDisplay,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: Color(0xFF153F00),
                height: 1.25,
              ),
            ),
          ],
        ),
      );
    }

    if (_phase == _VoiceChatPhase.listening) {
      if (_recognizedText.trim().isNotEmpty) {
        return Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              'Listening (${_languageBadgeLabel()})...',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: Color(0xFF199E1F),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              _recognizedText,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: Color(0xFF153F00),
              ),
            ),
          ],
        );
      }

      return const Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            "I'm listening...",
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              color: Color(0xFF153F00),
              letterSpacing: -0.3,
            ),
          ),
          SizedBox(height: 3),
          Text(
            'Speak now!',
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: Color(0xFF4C6846),
            ),
          ),
        ],
      );
    }

    return const Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          'Tap mic to speak',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w800,
            color: Color(0xFF153F00),
          ),
        ),
        SizedBox(height: 3),
        Text(
          'English • ಕನ್ನಡ • हिंदी',
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: Color(0xFF4C6846),
          ),
        ),
      ],
    );
  }
}

class _VoiceChatSideWavePainter extends CustomPainter {
  final Animation<double> waveAnimation;
  final ValueNotifier<double> soundLevel;
  final bool isLeft;
  final bool isListening;
  final bool isSpeakingAi;
  final bool isThinking;

  _VoiceChatSideWavePainter({
    required this.waveAnimation,
    required this.soundLevel,
    required this.isLeft,
    required this.isListening,
    required this.isSpeakingAi,
    required this.isThinking,
  }) : super(repaint: Listenable.merge([waveAnimation, soundLevel]));

  @override
  void paint(Canvas canvas, Size size) {
    const int barCount = 10;
    final centerY = size.height / 2;
    final slotWidth = size.width / barCount;
    final barWidth = (slotWidth * 0.48).clamp(3.0, 6.0);
    final phase = waveAnimation.value * 2 * math.pi;

    final double amplitude;
    if (isListening) {
      amplitude = soundLevel.value;
    } else if (isSpeakingAi) {
      amplitude = (0.48 + 0.34 * math.sin(phase * 2.0) + 0.14 * math.cos(phase * 3.0))
          .clamp(0.2, 0.95);
    } else if (isThinking) {
      amplitude = 0.18;
    } else {
      amplitude = 0.0;
    }

    // Taper envelope so bars near center mic are taller and outer bars taper to dots
    const envelope = [0.22, 0.35, 0.55, 0.78, 0.98, 0.88, 0.68, 0.48, 0.30, 0.18];

    for (int i = 0; i < barCount; i++) {
      final idx = isLeft ? i : (barCount - 1 - i);
      final env = envelope[idx];

      final double barHeight;
      if (amplitude <= 0.02) {
        // At rest: small rounded dots matching the template aesthetic
        barHeight = barWidth * (0.9 + env * 0.9);
      } else {
        final wave = 0.55 + 0.45 * math.sin(phase * 2.2 + i * 0.65);
        final dynamicFactor = (0.28 + amplitude * 0.72) * wave;
        barHeight = (size.height * 0.85 * env * dynamicFactor).clamp(barWidth, size.height * 0.92);
      }

      final x = (i + 0.5) * slotWidth;
      final rect = RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(x, centerY),
          width: barWidth,
          height: barHeight,
        ),
        Radius.circular(barWidth / 2),
      );

      final paint = Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: isSpeakingAi
              ? const [Color(0xFF84E865), Color(0xFF159B1D), Color(0xFF84E865)]
              : const [Color(0xFF66DC49), Color(0xFF188C1F), Color(0xFF66DC49)],
        ).createShader(rect.outerRect);

      canvas.drawRRect(rect, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _VoiceChatSideWavePainter oldDelegate) {
    return oldDelegate.isListening != isListening ||
        oldDelegate.isSpeakingAi != isSpeakingAi ||
        oldDelegate.isThinking != isThinking ||
        oldDelegate.isLeft != isLeft;
  }
}
