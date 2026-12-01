import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import '../../data/piper_tts_service.dart';
import '../../data/weedguard_chat_service.dart';
import '../../models/chat_message_model.dart';

enum _VoiceChatPhase {
  listening,
  thinking,
  speaking,
  idle,
  permissionDenied,
}

/// Interactive full-screen Voice Chat powered by Groq Cloud AI models (HTTP 200 OK),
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
  final PiperTtsService _tts = PiperTtsService();
  late AnimationController _waveController;

  late List<ChatMessage> _conversationHistory;
  late String _activeLanguageCode;

  _VoiceChatPhase _phase = _VoiceChatPhase.idle;
  bool _isSpeechInitialized = false;
  bool _isDisposed = false;
  double _normalizedSoundLevel = 0.0;
  String _recognizedText = '';
  String _aiResponseText = '';
  String? _errorText;
  String? _ttsStatus;
  double? _ttsDownloadProgress;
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
    )..repeat();

    _waveController.addListener(() {
      if (mounted && !_isDisposed) {
        setState(() {});
      }
    });

    _initTts();
    _requestPermissionAndStart();
  }

  Future<void> _initTts() async {
    try {
      await _tts.init();

      _tts.onComplete = () {
        if (!mounted || _isDisposed) return;
        // Interactive loop: once AI finishes speaking, automatically listen for next user turn
        setState(() {
          _phase = _VoiceChatPhase.idle;
        });
        _restartTimer?.cancel();
        _restartTimer = Timer(const Duration(milliseconds: 450), () {
          if (mounted && !_isDisposed && _phase == _VoiceChatPhase.idle) {
            _startListening();
          }
        });
      };

      _tts.onError = () {
        if (!mounted || _isDisposed) return;
        setState(() {
          _phase = _VoiceChatPhase.idle;
          _ttsStatus = null;
          _ttsDownloadProgress = null;
        });
      };

      _tts.onStatusChanged = (status) {
        if (!mounted || _isDisposed) return;
        setState(() {
          _ttsStatus = status;
          if (status == null) {
            _ttsDownloadProgress = null;
          }
        });
      };

      _tts.onDownloadProgress = (label, progress) {
        if (!mounted || _isDisposed) return;
        setState(() {
          _ttsStatus = label;
          _ttsDownloadProgress = progress;
        });
      };

      _tts.prewarm(_activeLanguageCode);
    } catch (_) {}
  }

  @override
  void dispose() {
    _isDisposed = true;
    _silenceTimer?.cancel();
    _restartTimer?.cancel();
    _waveController.dispose();
    try {
      _speech.stop();
    } catch (_) {}
    _tts.dispose();
    super.dispose();
  }

  Future<void> _requestPermissionAndStart() async {
    final status = await Permission.microphone.request();
    if (!mounted || _isDisposed) return;

    if (status.isPermanentlyDenied || status.isDenied) {
      setState(() {
        _phase = _VoiceChatPhase.permissionDenied;
      });
      return;
    }

    await _initializeSpeech();
    if (mounted && !_isDisposed && _isSpeechInitialized) {
      await _startListening();
    }
  }

  Future<void> _initializeSpeech() async {
    try {
      if (!_isSpeechInitialized) {
        _isSpeechInitialized = await _speech.initialize(
          onStatus: (status) {
            if (!mounted || _isDisposed) return;
            if (status == 'listening') {
              if (_phase != _VoiceChatPhase.thinking && _phase != _VoiceChatPhase.speaking) {
                setState(() => _phase = _VoiceChatPhase.listening);
              }
            } else if (status == 'notListening' || status == 'done') {
              if (_phase == _VoiceChatPhase.listening) {
                setState(() {
                  _normalizedSoundLevel = 0.0;
                });
                if (_recognizedText.trim().isNotEmpty) {
                  _scheduleAutoSubmit();
                } else {
                  setState(() => _phase = _VoiceChatPhase.idle);
                }
              }
            }
          },
          onError: (_) {
            if (!mounted || _isDisposed) return;
            if (_phase == _VoiceChatPhase.listening) {
              setState(() {
                _normalizedSoundLevel = 0.0;
                _phase = _VoiceChatPhase.idle;
              });
            }
          },
        );
      }
    } catch (_) {
      if (mounted && !_isDisposed) {
        setState(() => _phase = _VoiceChatPhase.idle);
      }
    }
  }

  Future<void> _startListening() async {
    if (_isDisposed) return;
    _silenceTimer?.cancel();
    _restartTimer?.cancel();

    try {
      await _tts.stop();
    } catch (_) {}

    if (!_isSpeechInitialized) {
      await _initializeSpeech();
    }
    if (!_isSpeechInitialized || _isDisposed) return;

    String targetLocale = 'en_IN';
    if (_activeLanguageCode == 'kn') {
      targetLocale = 'kn_IN';
    } else if (_activeLanguageCode == 'hi') {
      targetLocale = 'hi_IN';
    }

    setState(() {
      _phase = _VoiceChatPhase.listening;
      _recognizedText = '';
      _errorText = null;
      _normalizedSoundLevel = 0.0;
    });

    try {
      await _speech.listen(
        onResult: (result) {
          if (!mounted || _isDisposed) return;
          final words = result.recognizedWords;
          if (words.isNotEmpty) {
            final detectedLang = _detectLanguage(words);
            setState(() {
              _recognizedText = words;
              _activeLanguageCode = detectedLang;
            });
            if (result.finalResult) {
              _scheduleAutoSubmit();
            }
          }
        },
        listenOptions: stt.SpeechListenOptions(
          listenMode: stt.ListenMode.confirmation,
          partialResults: true,
          cancelOnError: false,
          autoPunctuation: true,
          localeId: targetLocale,
          listenFor: const Duration(seconds: 40),
          pauseFor: const Duration(seconds: 3),
        ),
        onSoundLevelChange: (level) {
          if (!mounted || _isDisposed) return;
          final norm = level > -1.0 ? ((level + 1.0) / 11.0).clamp(0.0, 1.0) : 0.0;
          setState(() {
            _normalizedSoundLevel = norm;
          });
        },
      );
    } catch (_) {
      if (mounted && !_isDisposed) {
        setState(() => _phase = _VoiceChatPhase.idle);
      }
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
    return 'en';
  }

  void _scheduleAutoSubmit() {
    _silenceTimer?.cancel();
    _silenceTimer = Timer(const Duration(milliseconds: 900), () {
      if (mounted && !_isDisposed && _recognizedText.trim().isNotEmpty && _phase == _VoiceChatPhase.listening) {
        _submitQuery(_recognizedText.trim());
      }
    });
  }

  Future<void> _submitQuery(String query) async {
    if (query.isEmpty || _isDisposed) return;
    _silenceTimer?.cancel();
    _restartTimer?.cancel();

    try {
      await _speech.stop();
    } catch (_) {}

    final detectedLang = _detectLanguage(query);
    final isFirstMessage = _conversationHistory.where((m) => m.sender == MessageSender.user).isEmpty;

    final userMsg = ChatMessage(
      id: 'user_${DateTime.now().millisecondsSinceEpoch}',
      text: query,
      sender: MessageSender.user,
    );

    if (!mounted || _isDisposed) return;
    setState(() {
      _activeLanguageCode = detectedLang;
      _conversationHistory.add(userMsg);
      _phase = _VoiceChatPhase.thinking;
      _normalizedSoundLevel = 0.0;
      _errorText = null;
    });

    try {
      final responseText = await WeedGuardChatService.sendMessage(
        history: _conversationHistory,
        userMessage: query,
        languageCode: _activeLanguageCode,
        isFirstMessage: isFirstMessage,
        isVoiceMode: true,
      );

      if (!mounted || _isDisposed) return;

      final aiMsg = ChatMessage(
        id: 'ai_${DateTime.now().millisecondsSinceEpoch}',
        text: responseText,
        sender: MessageSender.ai,
      );

      setState(() {
        _conversationHistory.add(aiMsg);
        _aiResponseText = responseText;
        _phase = _VoiceChatPhase.speaking;
      });

      widget.onTurnCompleted?.call(userMsg, aiMsg);
      await _speakResponse(responseText);
    } catch (_) {
      if (!mounted || _isDisposed) return;
      setState(() {
        _phase = _VoiceChatPhase.idle;
        _errorText = 'AI service unavailable (HTTP 200 OK required). Tap mic to retry.';
      });
    }
  }

  Future<void> _speakResponse(String text) async {
    if (_isDisposed) return;
    try {
      var lang = _activeLanguageCode;
      if (RegExp(r'[\u0C80-\u0CFF]').hasMatch(text)) {
        lang = 'kn';
      } else if (RegExp(r'[\u0900-\u097F]').hasMatch(text)) {
        lang = 'hi';
      }
      await _tts.speak(text, languageCode: lang);
    } catch (_) {
      if (mounted && !_isDisposed) {
        setState(() => _phase = _VoiceChatPhase.idle);
      }
    }
  }

  Future<void> _handleMicTap() async {
    HapticFeedback.lightImpact();
    if (_phase == _VoiceChatPhase.permissionDenied) {
      await openAppSettings();
      return;
    }
    if (_phase == _VoiceChatPhase.speaking) {
      await _tts.stop();
      await _startListening();
      return;
    }
    if (_phase == _VoiceChatPhase.listening) {
      if (_recognizedText.trim().isNotEmpty) {
        await _submitQuery(_recognizedText.trim());
      } else {
        await _speech.stop();
        setState(() {
          _phase = _VoiceChatPhase.idle;
          _normalizedSoundLevel = 0.0;
        });
      }
      return;
    }
    if (_phase == _VoiceChatPhase.idle) {
      await _startListening();
    }
  }

  Future<void> _handleCancelOrBack() async {
    HapticFeedback.lightImpact();
    _isDisposed = true;
    _silenceTimer?.cancel();
    _restartTimer?.cancel();
    try {
      await _speech.stop();
    } catch (_) {}
    try {
      await _tts.stop();
    } catch (_) {}
    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  double get _effectiveWaveLevel {
    if (_phase == _VoiceChatPhase.listening) {
      return _normalizedSoundLevel;
    }
    if (_phase == _VoiceChatPhase.speaking) {
      // Smooth rhythmic speaking cadence synced with TTS playback
      final t = _waveController.value * 2 * math.pi;
      return (0.48 + 0.34 * math.sin(t * 2.0) + 0.14 * math.cos(t * 3.0)).clamp(0.2, 0.95);
    }
    if (_phase == _VoiceChatPhase.thinking) {
      return 0.18;
    }
    return 0.0;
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
          final waveLevel = _effectiveWaveLevel;
          final isPulseActive = _phase == _VoiceChatPhase.listening || _phase == _VoiceChatPhase.speaking;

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

                // 3. Dynamic Speech Bubble Content Overlay
                Positioned(
                  left: w * (84 / 512),
                  top: h * (334 / 1024),
                  width: w * (344 / 512),
                  height: h * (98 / 1024),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF1F9EE).withValues(alpha: 0.94),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: _buildSpeechBubbleContent(),
                  ),
                ),

                // 4. Left Animated Waveform (active during user speech & AI TTS)
                Positioned(
                  left: w * (24 / 512),
                  top: h * (522 / 1024),
                  width: w * (128 / 512),
                  height: h * (108 / 1024),
                  child: IgnorePointer(
                    child: CustomPaint(
                      painter: _VoiceChatSideWavePainter(
                        phase: _waveController.value * 2 * math.pi,
                        amplitude: waveLevel,
                        isLeft: true,
                        isSpeakingAi: _phase == _VoiceChatPhase.speaking,
                      ),
                    ),
                  ),
                ),

                // 5. Right Animated Waveform (active during user speech & AI TTS)
                Positioned(
                  left: w * (360 / 512),
                  top: h * (522 / 1024),
                  width: w * (128 / 512),
                  height: h * (108 / 1024),
                  child: IgnorePointer(
                    child: CustomPaint(
                      painter: _VoiceChatSideWavePainter(
                        phase: _waveController.value * 2 * math.pi,
                        amplitude: waveLevel,
                        isLeft: false,
                        isSpeakingAi: _phase == _VoiceChatPhase.speaking,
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
                      child: Container(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: const Color(0xFF84E865).withValues(
                              alpha: (0.25 + waveLevel * 0.55).clamp(0.0, 0.85),
                            ),
                            width: 2.5 + waveLevel * 2.5,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFF84E865).withValues(
                                alpha: (0.15 + waveLevel * 0.30).clamp(0.0, 0.45),
                              ),
                              blurRadius: 14 + waveLevel * 10,
                              spreadRadius: 2 + waveLevel * 3,
                            ),
                          ],
                        ),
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

                // 7b. Live Voice Model Download Progress Banner (visible above Cancel button)
                if (_ttsStatus != null)
                  Positioned(
                    left: w * (48 / 512),
                    right: w * (48 / 512),
                    top: h * (664 / 1024),
                    child: IgnorePointer(
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                        decoration: BoxDecoration(
                          color: const Color(0xFF153F00).withValues(alpha: 0.90),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: const Color(0xFF84E865).withValues(alpha: 0.65),
                            width: 1.2,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.16),
                              blurRadius: 8,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              _ttsStatus!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 6),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(6),
                              child: LinearProgressIndicator(
                                value: _ttsDownloadProgress,
                                minHeight: 5,
                                backgroundColor: Colors.white24,
                                valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFF84E865)),
                              ),
                            ),
                          ],
                        ),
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

    if (_ttsStatus != null) {
      return Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            _ttsStatus!,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              color: Color(0xFF153F00),
            ),
          ),
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: _ttsDownloadProgress,
                minHeight: 6,
                backgroundColor: const Color(0xFFD2EBD0),
                valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFF199E1F)),
              ),
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'First-time voice setup (cached offline after)',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: Color(0xFF4C6846),
            ),
            textAlign: TextAlign.center,
          ),
        ],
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
  final double phase;
  final double amplitude;
  final bool isLeft;
  final bool isSpeakingAi;

  _VoiceChatSideWavePainter({
    required this.phase,
    required this.amplitude,
    required this.isLeft,
    required this.isSpeakingAi,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const int barCount = 10;
    final centerY = size.height / 2;
    final slotWidth = size.width / barCount;
    final barWidth = (slotWidth * 0.48).clamp(3.0, 6.0);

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
    return oldDelegate.phase != phase ||
        oldDelegate.amplitude != amplitude ||
        oldDelegate.isSpeakingAi != isSpeakingAi;
  }
}
