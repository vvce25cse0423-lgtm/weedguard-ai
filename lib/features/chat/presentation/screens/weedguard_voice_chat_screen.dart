import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../shared/data/offline_agronomy_kb.dart';
import '../../../fields/data/fields_repository.dart';
import '../../../scanner/data/scan_repository.dart';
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
  bool _autoListenAfterSpeech = true;
  double _speechSpeedMultiplier = 1.0;
  String? _farmContext;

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
    _loadFarmContext();
    _initTts();
    _requestPermissionAndStart();
  }

  Future<void> _loadFarmContext() async {
    final parts = <String>[];
    double? fieldLat;
    double? fieldLon;

    try {
      final client = Supabase.instance.client;
      final fields = await FieldsRepository(client).getFields();
      final scans = await ScanRepository(client).getAllScans();

      if (fields.isNotEmpty) {
        final fieldSummaries = fields
            .take(5)
            .map((f) => '${f.name} (${f.cropType}${f.areHectares != null ? ', ${f.areHectares} ha' : ''})')
            .join('; ');
        parts.add('Saved fields: $fieldSummaries.');
        for (final f in fields) {
          if (f.latitude != null && f.longitude != null) {
            fieldLat = f.latitude;
            fieldLon = f.longitude;
            break;
          }
        }
      }
      if (scans.isNotEmpty) {
        final latest = scans.first;
        parts.add(
          'Latest scan: ${latest.weedCount} weeds detected, severity ${latest.severity.name}'
          '${latest.cropName != null ? ', crop ${latest.cropName}' : ''}'
          '${latest.priorityZone != null ? ', priority zone ${latest.priorityZone}' : ''}.',
        );
      }
    } catch (_) {
      // Ignore when offline or Supabase isn't initialized in tests
    }

    // Fetch live local weather for the user's GPS or saved field coordinates
    try {
      final weatherSummary = await _fetchLiveWeatherSummary(
        fallbackLat: fieldLat,
        fallbackLon: fieldLon,
      );
      if (weatherSummary != null) {
        parts.add(weatherSummary);
      }
    } catch (_) {}

    if (mounted && !_isDisposed && parts.isNotEmpty) {
      setState(() {
        _farmContext = parts.join(' ');
      });
    }
  }

  Future<String?> _fetchLiveWeatherSummary({
    double? fallbackLat,
    double? fallbackLon,
  }) async {
    double? lat;
    double? lon;
    try {
      final perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.whileInUse || perm == LocationPermission.always) {
        final lastPos = await Geolocator.getLastKnownPosition();
        if (lastPos != null) {
          lat = lastPos.latitude;
          lon = lastPos.longitude;
        } else {
          final pos = await Geolocator.getCurrentPosition(
            desiredAccuracy: LocationAccuracy.medium,
            timeLimit: const Duration(seconds: 4),
          );
          lat = pos.latitude;
          lon = pos.longitude;
        }
      }
    } catch (_) {}

    final effectiveLat = lat ?? fallbackLat ?? 12.9716;
    final effectiveLon = lon ?? fallbackLon ?? 77.5946;
    final uri = Uri.parse(
      'https://api.openweathermap.org/data/2.5/weather'
      '?lat=$effectiveLat&lon=$effectiveLon&appid=${AppConstants.openWeatherApiKey}&units=metric',
    );
    final res = await http.get(uri).timeout(const Duration(seconds: 5));
    if (res.statusCode != 200) return null;

    final data = jsonDecode(res.body) as Map<String, dynamic>;
    final main = data['main'] as Map<String, dynamic>?;
    final wind = data['wind'] as Map<String, dynamic>?;
    final weatherList = data['weather'] as List<dynamic>?;
    final city = (data['name'] as String?)?.trim();
    final temp = (main?['temp'] as num?)?.toDouble();
    final humidity = (main?['humidity'] as num?)?.toInt();
    final windMs = (wind?['speed'] as num?)?.toDouble() ?? 0.0;
    final windKmh = (windMs * 3.6).round();
    final condition = weatherList != null && weatherList.isNotEmpty
        ? ((weatherList.first as Map<String, dynamic>)['description'] as String? ?? 'clear')
        : 'clear';

    final isRainy = condition.toLowerCase().contains('rain') ||
        condition.toLowerCase().contains('drizzle') ||
        condition.toLowerCase().contains('thunderstorm');
    final sprayNote = isRainy
        ? 'Not ideal for spraying due to rain'
        : (windKmh > 15 ? 'High wind — avoid spraying to prevent drift' : 'Good calm conditions for spraying');

    return 'Live local weather${city != null && city.isNotEmpty ? ' in $city' : ''}: '
        '${temp != null ? '${temp.toStringAsFixed(1)}°C' : 'N/A'}, $condition, '
        'humidity ${humidity ?? 0}%, wind $windKmh km/h ($sprayNote).';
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
        if (!_autoListenAfterSpeech) return;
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
    if (_isDisposed || _isStartingListening || _exitAfterSpeech) return;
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
      r'^(stop|leave|close|exit|quit|bye|goodbye|good bye|good night|see you|see ya|done|finish|finished|thank you|thanks|ok bye|okay bye|ok thanks|okay thanks|ok thank you|okay thank you|ಸಾಕು|ಬೈ|ನಿಲ್ಲಿಸಿ|ಮುಚ್ಚಿ|ಹೋಗಿ ಬರುತ್ತೇನೆ|ಹೋಗ್ತೀನಿ|ಮತ್ತೆ ಸಿಗೋಣ|ಸರಿ ಧನ್ಯವಾದ|बस|बाय|अलविदा|बंद करो|खत्म|ठीक है धन्यवाद|फिर मिलेंगे)$',
    );
    if (exactExit.hasMatch(normalized)) return true;

    final phraseExit = RegExp(
      r'\b(bye|bye bye|goodbye|good bye|good night|see you|see ya|talk to you later|got to go|gotta go|i am going|i\x27m going|i am leaving|i\x27m leaving|end chat|end conversation|stop talking|leave the chat|leave conversation|exit voice|close voice|i am done|i\x27m done|that\x27s all|thats all|that\x27s it|nothing else|nothing more|no more questions|thank you bye|thanks bye|saaku|hogibartini|hogi baruttene|hogtini|matte sigona|mugisi|nillisi|alvida|band karo|bas karo|chalta hoon|chalti hoon|chalte hain|phir milenge)\b',
    );
    if (phraseExit.hasMatch(normalized)) return true;

    const nativeExitPhrases = [
      'ಹೋಗಿ ಬರುತ್ತೇನೆ',
      'ಹೋಗ್ತೀನಿ',
      'ಮತ್ತೆ ಸಿಗೋಣ',
      'ಸರಿ ಧನ್ಯವಾದ',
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
      'फिर मिलेंगे',
      'चलता हूँ',
      'चलती हूँ',
      'चलते हैं',
    ];
    return nativeExitPhrases.any((p) => normalized.contains(p));
  }

  bool _isAiFarewellResponse(String text) {
    final lower = text.trim().toLowerCase();
    if (lower.isEmpty) return false;
    if (RegExp(r'\b(goodbye|good bye|bye|see you|take care|have a great|healthy harvest|talk to you later)\b')
        .hasMatch(lower)) {
      return true;
    }
    const nativeFarewells = [
      'ಮತ್ತೆ ಸಿಗೋಣ',
      'ಶುಭಾಶಯಗಳು',
      'ಹೋಗಿ ಬನ್ನಿ',
      'फिर मिलेंगे',
      'अलविदा',
      'शुभकामनाएँ',
    ];
    return nativeFarewells.any((p) => lower.contains(p));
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
      _autoListenAfterSpeech = false;
      _speakSessionEpoch = submitEpoch;
      setState(() {
        _activeLanguageCode = detectedLang;
        _aiResponseText = farewell;
        _setPhase(_VoiceChatPhase.speaking);
        _errorText = null;
      });
      // Safety timer in case TTS engine does not fire onComplete
      _restartTimer = Timer(const Duration(seconds: 6), () {
        if (mounted && !_isDisposed && _exitAfterSpeech) {
          _handleCancelOrBack();
        }
      });
      await _ttsHelper.speak(farewell, fallbackLanguageCode: detectedLang);
      return;
    }

    // Check for hands-free voice navigation / action commands
    final handledCommand = await _tryHandleVoiceCommand(query, detectedLang, submitEpoch);
    if (handledCommand) return;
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
        farmContext: _farmContext,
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

      if (_isAiFarewellResponse(responseText)) {
        _exitAfterSpeech = true;
        _autoListenAfterSpeech = false;
        _restartTimer?.cancel();
        _restartTimer = Timer(const Duration(seconds: 8), () {
          if (mounted && !_isDisposed && _exitAfterSpeech) {
            _handleCancelOrBack();
          }
        });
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
      // Offline / poor-network fallback using bundled agronomy knowledge base
      final offlineReply = _buildOfflineFallbackResponse(query, _activeLanguageCode);
      final aiMsg = ChatMessage(
        id: 'ai_offline_${DateTime.now().millisecondsSinceEpoch}',
        text: offlineReply,
        sender: MessageSender.ai,
      );
      _speakSessionEpoch = submitEpoch;
      setState(() {
        _aiResponseText = offlineReply;
        _conversationHistory.add(aiMsg);
        _setPhase(_VoiceChatPhase.speaking);
        _errorText = null;
      });
      if (widget.onTurnCompleted != null) {
        widget.onTurnCompleted!.call(userMsg, aiMsg);
      } else {
        _saveVoiceSessionToHistory();
      }
      await _ttsHelper.speak(offlineReply, fallbackLanguageCode: _activeLanguageCode);
    }
  }

  Future<void> _handleMicTap() async {
    if (_exitAfterSpeech) return;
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
    final switchEpoch = ++_sessionEpoch;
    _querySubmitted = false;
    _silenceTimer?.cancel();
    _restartTimer?.cancel();
    _soundLevel.value = 0.0;
    try {
      await _speech.cancel();
    } catch (_) {}
    await _ttsHelper.stop(suppressCancelCallback: true);
    _isStartingListening = false;

    // Wait briefly so Android SpeechRecognizer finishes releasing audio focus
    // before starting the new locale session (prevents double mic beep).
    await Future.delayed(const Duration(milliseconds: 300));
    if (!mounted || _isDisposed || _sessionEpoch != switchEpoch) return;

    setState(() {
      _activeLanguageCode = langCode;
      _recognizedText = '';
      _errorText = null;
    });
    await _startListening(allowRetry: false);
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

  Future<bool> _tryHandleVoiceCommand(String query, String lang, int submitEpoch) async {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return false;

    String? routeTarget;
    String? speakText;

    if (RegExp(r'\b(switch to kannada|speak kannada|kannada mode)\b').hasMatch(q) ||
        q.contains('ಕನ್ನಡದಲ್ಲಿ ಮಾತಾಡಿ') ||
        q.contains('ಕನ್ನಡಕ್ಕೆ ಬದಲಿಸಿ')) {
      await _switchSpokenLanguage('kn');
      return true;
    }
    if (RegExp(r'\b(switch to hindi|speak hindi|hindi mode)\b').hasMatch(q) ||
        q.contains('हिंदी में बात') ||
        q.contains('हिन्दी में बात')) {
      await _switchSpokenLanguage('hi');
      return true;
    }
    if (RegExp(r'\b(switch to english|speak english|english mode)\b').hasMatch(q)) {
      await _switchSpokenLanguage('en');
      return true;
    }

    if (RegExp(r'\b(clear chat|new chat|start fresh|reset chat)\b').hasMatch(q) ||
        q.contains('ಹೊಸ ಚಾಟ್') ||
        q.contains('नई चैट')) {
      _conversationHistory.clear();
      SharedPreferences.getInstance()
          .then((p) => p.setBool('weedguard_active_chat_cleared', true))
          .catchError((_) => false);
      speakText = lang == 'kn'
          ? 'ಹೊಸ ಸಂಭಾಷಣೆ ಪ್ರಾರಂಭಿಸಲಾಗಿದೆ. ದಯವಿಟ್ಟು ಕೇಳಿ!'
          : lang == 'hi'
              ? 'नई बातचीत शुरू हो गई है। कृपया पूछें!'
              : 'Started a fresh conversation. How can I help?';
      _speakSessionEpoch = submitEpoch;
      setState(() {
        _aiResponseText = speakText!;
        _recognizedText = '';
        _setPhase(_VoiceChatPhase.speaking);
      });
      await _ttsHelper.speak(speakText, fallbackLanguageCode: lang);
      return true;
    }

    if (RegExp(r'\b(open scanner|scan field|scan weed|open camera)\b').hasMatch(q) ||
        q.contains('ಸ್ಕ್ಯಾನ್ ತೆರೆಯಿರಿ') ||
        q.contains('स्कैन खोलो')) {
      routeTarget = '/scanner';
      speakText = lang == 'kn'
          ? 'ಸ್ಕ್ಯಾನರ್ ತೆರೆಯುತ್ತಿದ್ದೇನೆ.'
          : lang == 'hi'
              ? 'स्कैनर खोल रहा हूँ।'
              : 'Opening the field scanner.';
    } else if (RegExp(r'\b(open history|scan history|show history)\b').hasMatch(q) ||
        q.contains('ಇತಿಹಾಸ ತೋರಿಸಿ') ||
        q.contains('इतिहास दिखाओ')) {
      routeTarget = '/history';
      speakText = lang == 'kn'
          ? 'ಸ್ಕ್ಯಾನ್ ಇತಿಹಾಸವನ್ನು ತೆರೆಯುತ್ತಿದ್ದೇನೆ.'
          : lang == 'hi'
              ? 'स्कैन इतिहास खोल रहा हूँ।'
              : 'Opening your scan history.';
    } else if (RegExp(r'\b(open fields|my fields|show fields)\b').hasMatch(q) ||
        q.contains('ನನ್ನ ಹೊಲಗಳು') ||
        q.contains('मेरे खेत')) {
      routeTarget = '/fields';
      speakText = lang == 'kn'
          ? 'ನಿಮ್ಮ ಹೊಲಗಳನ್ನು ತೆರೆಯುತ್ತಿದ್ದೇನೆ.'
          : lang == 'hi'
              ? 'आपके खेत खोल रहा हूँ।'
              : 'Opening your fields.';
    } else if (RegExp(r'\b(open weather|open weather screen|show weather screen)\b').hasMatch(q) ||
        q.contains('ಹವಾಮಾನ ಪರದೆ ತೆರೆಯಿರಿ') ||
        q.contains('मौसम स्क्रीन खोलो')) {
      routeTarget = '/weather';
      speakText = lang == 'kn'
          ? 'ಹವಾಮಾನ ಮಾಹಿತಿಯನ್ನು ತೆರೆಯುತ್ತಿದ್ದೇನೆ.'
          : lang == 'hi'
              ? 'मौसम की जानकारी खोल रहा हूँ।'
              : 'Opening weather and spray advisory.';
    }

    if (routeTarget == null || speakText == null) return false;

    _speakSessionEpoch = submitEpoch;
    setState(() {
      _aiResponseText = speakText!;
      _setPhase(_VoiceChatPhase.speaking);
    });
    await _ttsHelper.speak(speakText, fallbackLanguageCode: lang);
    await Future.delayed(const Duration(milliseconds: 1100));
    if (!mounted || _isDisposed) return true;
    final router = GoRouter.of(context);
    await _handleCancelOrBack();
    router.push(routeTarget);
    return true;
  }

  String _buildOfflineFallbackResponse(String query, String lang) {
    final guidance = OfflineAgronomyKb.lookup('$query ${_farmContext ?? ''}');
    final weeds = guidance.candidateWeeds.take(2).join(' and ');
    if (lang == 'kn') {
      return 'ನೀವು ಆಫ್‌ಲೈನ್‌ನಲ್ಲಿದ್ದೀರಿ. ${guidance.cropLabel} ಬೆಳೆಯಲ್ಲಿ $weeds ನಿಯಂತ್ರಣಕ್ಕೆ: ${guidance.advisory}';
    }
    if (lang == 'hi') {
      return 'आप अभी ऑफ़लाइन हैं। ${guidance.cropLabel} में $weeds के नियंत्रण के लिए: ${guidance.advisory}';
    }
    return 'You are offline. For ${guidance.cropLabel} ($weeds): ${guidance.advisory}';
  }

  Future<void> _cycleSpeechSpeed() async {
    HapticFeedback.selectionClick();
    final next = _speechSpeedMultiplier == 1.0
        ? 1.15
        : (_speechSpeedMultiplier == 1.15 ? 0.85 : 1.0);
    setState(() => _speechSpeedMultiplier = next);
    await _ttsHelper.setSpeechRateMultiplier(next);
  }

  Future<void> _replayLastResponse() async {
    if (_aiResponseText.trim().isEmpty || _isDisposed) return;
    HapticFeedback.lightImpact();
    _sessionEpoch++;
    _silenceTimer?.cancel();
    _restartTimer?.cancel();
    try {
      await _speech.cancel();
    } catch (_) {}
    final replayEpoch = ++_sessionEpoch;
    _speakSessionEpoch = replayEpoch;
    setState(() => _setPhase(_VoiceChatPhase.speaking));
    await _ttsHelper.speak(_aiResponseText, fallbackLanguageCode: _activeLanguageCode);
  }

  void _showTranscriptHistorySheet() {
    HapticFeedback.lightImpact();
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        final items = _conversationHistory.reversed.toList();
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    const Icon(Icons.history_rounded, color: Color(0xFF1B4332)),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'Voice Conversation History',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF1B4332),
                        ),
                      ),
                    ),
                    Text(
                      '${items.length} msgs',
                      style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                    ),
                    if (items.isNotEmpty) ...[
                      const SizedBox(width: 6),
                      IconButton(
                        tooltip: 'Clear history',
                        icon: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent, size: 20),
                        onPressed: () async {
                          final prefs = await SharedPreferences.getInstance();
                          await prefs.remove('weedguard_chat_history_v1');
                          if (mounted) {
                            setState(() => _conversationHistory.clear());
                          }
                          if (ctx.mounted) {
                            Navigator.of(ctx).pop();
                          }
                        },
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 12),
                Flexible(
                  child: items.isEmpty
                      ? const Padding(
                          padding: EdgeInsets.symmetric(vertical: 24),
                          child: Text('No conversation messages yet.'),
                        )
                      : ListView.separated(
                          shrinkWrap: true,
                          itemCount: items.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 8),
                          itemBuilder: (_, i) {
                            final msg = items[i];
                            final isUser = msg.sender == MessageSender.user;
                            return Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: isUser ? const Color(0xFFE8F5E9) : const Color(0xFFF6F8F6),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    isUser ? 'You' : 'WeedGuard AI',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: isUser ? const Color(0xFF2D6A4F) : const Color(0xFF1B4332),
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    msg.text,
                                    style: const TextStyle(fontSize: 13.5, color: Color(0xFF1A1A1A), height: 1.35),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        );
      },
    );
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
    final isPulseActive =
        _phase == _VoiceChatPhase.listening || _phase == _VoiceChatPhase.speaking;

    return Scaffold(
      backgroundColor: const Color(0xFF0F2918),
      body: Stack(
        children: [
          // 1. Realistic sunlit crop-field photo backdrop
          Positioned.fill(
            child: Image.asset(
              'assets/images/login_bg.png',
              fit: BoxFit.cover,
              alignment: Alignment.bottomCenter,
            ),
          ),
          // 2. Deep emerald atmospheric veil for crisp readability
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    const Color(0xFF0D2818).withValues(alpha: 0.82),
                    const Color(0xFF133A22).withValues(alpha: 0.78),
                    const Color(0xFF0B2214).withValues(alpha: 0.90),
                  ],
                ),
              ),
            ),
          ),
          // 3. Foreground UI
          SafeArea(
            child: Column(
              children: [
                // Top Bar: Back, Title, Speed, Language Pill
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 6, 12, 4),
                  child: Row(
                    children: [
                      IconButton(
                        icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
                        onPressed: _handleCancelOrBack,
                      ),
                      ClipOval(
                        child: SizedBox(
                          width: 30,
                          height: 30,
                          child: Transform.scale(
                            scale: 1.28,
                            child: Image.asset(
                              'assets/images/app_icon.png',
                              fit: BoxFit.cover,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          'Voice AI',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      // Speech Speed Pill
                      GestureDetector(
                        onTap: _cycleSpeechSpeed,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                          margin: const EdgeInsets.only(right: 6),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: Colors.white24),
                          ),
                          child: Text(
                            '${_speechSpeedMultiplier}x',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                      // Language Quick-Switch Pill
                      Container(
                        padding: const EdgeInsets.all(2.5),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: Colors.white24),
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
                                        ? const Color(0xFF84E865)
                                        : Colors.transparent,
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: Text(
                                    item.$2,
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w800,
                                      color: _activeLanguageCode == item.$1
                                          ? const Color(0xFF0F2918)
                                          : Colors.white,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                // Live Transcript / Status Bubble Card
                Expanded(
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                      child: Container(
                        width: double.infinity,
                        constraints: const BoxConstraints(maxHeight: 230),
                        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.94),
                          borderRadius: BorderRadius.circular(24),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.25),
                              blurRadius: 20,
                              offset: const Offset(0, 8),
                            ),
                          ],
                        ),
                        child: _buildSpeechBubbleContent(),
                      ),
                    ),
                  ),
                ),

                // Center Interactive Mic Orb + Left/Right Waveforms
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      SizedBox(
                        width: 72,
                        height: 64,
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
                      const SizedBox(width: 14),
                      GestureDetector(
                        onTap: _handleMicTap,
                        child: AnimatedBuilder(
                          animation: Listenable.merge([_waveController, _soundLevel]),
                          builder: (context, _) {
                            final level = _phase == _VoiceChatPhase.listening
                                ? _soundLevel.value
                                : (isPulseActive
                                    ? (0.45 + 0.35 * math.sin(_waveController.value * 4 * math.pi))
                                        .clamp(0.15, 0.95)
                                    : 0.0);
                            return Container(
                              width: 96,
                              height: 96,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: _phase == _VoiceChatPhase.speaking
                                      ? const [Color(0xFF1B5E20), Color(0xFF2E7D32)]
                                      : const [Color(0xFF153F00), Color(0xFF2D6A4F)],
                                ),
                                border: Border.all(
                                  color: const Color(0xFF84E865).withValues(
                                    alpha: isPulseActive ? (0.45 + level * 0.5).clamp(0.0, 1.0) : 0.45,
                                  ),
                                  width: isPulseActive ? 2.5 + level * 2.5 : 2.0,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: const Color(0xFF84E865).withValues(
                                      alpha: isPulseActive ? (0.22 + level * 0.32).clamp(0.0, 0.55) : 0.15,
                                    ),
                                    blurRadius: isPulseActive ? 16 + level * 14 : 12,
                                    spreadRadius: isPulseActive ? 2 + level * 4 : 1,
                                  ),
                                ],
                              ),
                              child: Icon(
                                _phase == _VoiceChatPhase.speaking
                                    ? Icons.pan_tool_rounded
                                    : (_phase == _VoiceChatPhase.thinking
                                        ? Icons.hourglass_top_rounded
                                        : (_phase == _VoiceChatPhase.listening
                                            ? Icons.mic_rounded
                                            : Icons.mic_none_rounded)),
                                color: const Color(0xFF84E865),
                                size: 42,
                              ),
                            );
                          },
                        ),
                      ),
                      const SizedBox(width: 14),
                      SizedBox(
                        width: 72,
                        height: 64,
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
                    ],
                  ),
                ),

                const SizedBox(height: 18),

                // Bottom Action Row: Replay, History, Auto-Listen Toggle, End
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                  child: Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 10,
                    runSpacing: 8,
                    children: [
                      _buildActionPill(
                        icon: Icons.replay_rounded,
                        label: 'Replay',
                        onTap: _aiResponseText.isNotEmpty ? _replayLastResponse : null,
                      ),
                      if (_conversationHistory.isNotEmpty)
                        _buildActionPill(
                          icon: Icons.history_rounded,
                          label: 'History (${_conversationHistory.length})',
                          onTap: _showTranscriptHistorySheet,
                        ),
                      _buildActionPill(
                        icon: _autoListenAfterSpeech
                            ? Icons.hearing_rounded
                            : Icons.hearing_disabled_rounded,
                        label: _autoListenAfterSpeech ? 'Auto-Mic On' : 'Auto-Mic Off',
                        onTap: () {
                          HapticFeedback.selectionClick();
                          setState(() => _autoListenAfterSpeech = !_autoListenAfterSpeech);
                        },
                      ),
                      _buildActionPill(
                        icon: Icons.close_rounded,
                        label: 'End',
                        isDestructive: true,
                        onTap: _handleCancelOrBack,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionPill({
    required IconData icon,
    required String label,
    VoidCallback? onTap,
    bool isDestructive = false,
  }) {
    final enabled = onTap != null;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: isDestructive
              ? const Color(0xFFC62828).withValues(alpha: 0.9)
              : Colors.white.withValues(alpha: enabled ? 0.16 : 0.08),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isDestructive ? Colors.redAccent.withValues(alpha: 0.5) : Colors.white24,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15, color: enabled ? Colors.white : Colors.white38),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: enabled ? Colors.white : Colors.white38,
              ),
            ),
          ],
        ),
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
