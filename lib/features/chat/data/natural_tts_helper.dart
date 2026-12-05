import 'package:flutter_tts/flutter_tts.dart';

/// Shared natural-voice TTS helper used by both [AskWeedGuardChatScreen]
/// and [WeedGuardVoiceChatScreen] so both screens speak with the same
/// neural/network voice selection and warm conversational prosody.
class NaturalTtsHelper {
  final FlutterTts tts = FlutterTts();
  final Map<String, Map<String, String>> _selectedVoices = {};
  final List<({String text, String lang})> _queue = [];

  bool _initialized = false;
  bool _suppressCancel = false;
  bool _isSpeakingQueued = false;
  bool _streamComplete = true;
  double _speechRate = 0.47;

  double get speechRate => _speechRate;

  Future<void> setSpeechRateMultiplier(double multiplier) async {
    _speechRate = (0.47 * multiplier).clamp(0.35, 0.65);
    try {
      await tts.setSpeechRate(_speechRate);
    } catch (_) {}
  }

  void Function()? _onComplete;
  void Function(dynamic msg)? _onError;
  void Function()? _onCancel;

  Future<void> init({
    void Function()? onComplete,
    void Function(dynamic msg)? onError,
    void Function()? onCancel,
  }) async {
    _onComplete = onComplete;
    _onError = onError;
    _onCancel = onCancel;

    if (!_initialized) {
      try {
        await tts.setSpeechRate(0.47);
        await tts.setVolume(1.0);
        await tts.setPitch(1.03);
      } catch (_) {}
      _initialized = true;
    }

    tts.setCompletionHandler(() {
      if (_queue.isNotEmpty) {
        final next = _queue.removeAt(0);
        _speakSingle(next.text, fallbackLanguageCode: next.lang, stopFirst: false);
        return;
      }
      _isSpeakingQueued = false;
      if (_streamComplete) {
        _onComplete?.call();
      }
    });

    tts.setErrorHandler((msg) {
      _queue.clear();
      _isSpeakingQueued = false;
      _streamComplete = true;
      _onError?.call(msg);
    });

    tts.setCancelHandler(() {
      if (_suppressCancel) return;
      _queue.clear();
      _isSpeakingQueued = false;
      _streamComplete = true;
      _onCancel?.call();
    });

    await cacheNaturalVoices();
  }

  /// Clears platform-channel closures when a screen is disposed.
  void clearHandlers() {
    _onComplete = null;
    _onError = null;
    _onCancel = null;
    _queue.clear();
    _isSpeakingQueued = false;
    _streamComplete = true;
    tts.setCompletionHandler(() {});
    tts.setErrorHandler((_) {});
    tts.setCancelHandler(() {});
  }

  /// Scans installed system TTS voices and caches the highest-quality
  /// neural/network voice for English, Hindi, and Kannada.
  Future<void> cacheNaturalVoices() async {
    if (_selectedVoices.length == 3) return;
    try {
      final rawVoices = await tts.getVoices;
      if (rawVoices is! List) return;

      for (final lang in ['en', 'hi', 'kn']) {
        Map<String, String>? bestVoice;
        int bestScore = -1;

        for (final item in rawVoices) {
          if (item is! Map) continue;
          final name = (item['name'] ?? '').toString();
          final locale = (item['locale'] ?? '').toString();
          if (name.isEmpty || locale.isEmpty) continue;

          final lowerLocale = locale.toLowerCase();
          final lowerName = name.toLowerCase();

          final matchesLang = (lang == 'en' && lowerLocale.startsWith('en')) ||
              (lang == 'hi' && lowerLocale.startsWith('hi')) ||
              (lang == 'kn' && lowerLocale.startsWith('kn'));
          if (!matchesLang) continue;

          int score = 0;
          if (lowerName.contains('network') ||
              lowerName.contains('neural') ||
              lowerName.contains('wavenet') ||
              lowerName.contains('studio') ||
              lowerName.contains('journey') ||
              lowerName.contains('natural')) {
            score += 100;
          }
          if (lang == 'en' && (lowerLocale == 'en-in' || lowerLocale == 'en_in')) {
            score += 20;
          } else if (lang == 'en' && (lowerLocale == 'en-us' || lowerLocale == 'en_us')) {
            score += 15;
          }
          if (lowerName.contains('local')) {
            score += 5;
          }

          if (score > bestScore) {
            bestScore = score;
            bestVoice = {'name': name, 'locale': locale};
          }
        }

        if (bestVoice != null) {
          _selectedVoices[lang] = bestVoice;
        }
      }
    } catch (_) {}
  }

  /// Prepares a new streaming TTS session where sentences arrive incrementally.
  Future<void> startStreamingQueue() async {
    await stop(suppressCancelCallback: true);
    _queue.clear();
    _isSpeakingQueued = false;
    _streamComplete = false;
  }

  /// Enqueues a streamed sentence for immediate sequential playback.
  Future<void> enqueueSentence(
    String sentence, {
    required String fallbackLanguageCode,
  }) async {
    final cleaned = _cleanForSpeech(sentence);
    if (cleaned.isEmpty) return;

    if (!_isSpeakingQueued && _queue.isEmpty) {
      _isSpeakingQueued = true;
      await _speakSingle(cleaned, fallbackLanguageCode: fallbackLanguageCode, stopFirst: false);
    } else {
      _queue.add((text: cleaned, lang: fallbackLanguageCode));
    }
  }

  /// Marks that no more sentences will arrive for the current stream.
  void markStreamComplete() {
    _streamComplete = true;
    if (!_isSpeakingQueued && _queue.isEmpty) {
      _onComplete?.call();
    }
  }

  /// Speaks a single complete message immediately (cancelling any prior queue).
  Future<void> speak(String text, {required String fallbackLanguageCode}) async {
    _queue.clear();
    _streamComplete = true;
    _isSpeakingQueued = true;
    await _speakSingle(text, fallbackLanguageCode: fallbackLanguageCode, stopFirst: true);
  }

  Future<void> _speakSingle(
    String text, {
    required String fallbackLanguageCode,
    required bool stopFirst,
  }) async {
    if (stopFirst) {
      _suppressCancel = true;
      try {
        await tts.stop();
      } catch (_) {}
      _suppressCancel = false;
    }

    var lang = fallbackLanguageCode;
    if (RegExp(r'[\u0C80-\u0CFF]').hasMatch(text)) {
      lang = 'kn';
    } else if (RegExp(r'[\u0900-\u097F]').hasMatch(text)) {
      lang = 'hi';
    }

    if (lang == 'kn') {
      await tts.setLanguage('kn-IN');
    } else if (lang == 'hi') {
      await tts.setLanguage('hi-IN');
    } else {
      await tts.setLanguage('en-IN');
    }

    final preferredVoice = _selectedVoices[lang];
    if (preferredVoice != null) {
      await tts.setVoice(preferredVoice);
    }

    await tts.setSpeechRate(_speechRate);
    await tts.setPitch(1.03);

    final cleanText = _cleanForSpeech(text);
    if (cleanText.isNotEmpty) {
      await tts.speak(cleanText);
    } else if (_queue.isNotEmpty) {
      final next = _queue.removeAt(0);
      await _speakSingle(next.text, fallbackLanguageCode: next.lang, stopFirst: false);
    } else {
      _isSpeakingQueued = false;
      if (_streamComplete) {
        _onComplete?.call();
      }
    }
  }

  String _cleanForSpeech(String text) {
    var out = text
        .replaceAll('*', '')
        .replaceAll('#', '')
        .replaceAll('•', '')
        .replaceAll('_', '');
    out = out
        .replaceAll(RegExp(r'\bkg/ha\b', caseSensitive: false), ' kilograms per hectare ')
        .replaceAll(RegExp(r'\bg/ha\b', caseSensitive: false), ' grams per hectare ')
        .replaceAll(RegExp(r'\bml/ha\b', caseSensitive: false), ' milliliters per hectare ')
        .replaceAll(RegExp(r'\bl/ha\b', caseSensitive: false), ' liters per hectare ')
        .replaceAll(RegExp(r'\bml/l\b', caseSensitive: false), ' milliliters per liter ')
        .replaceAll(RegExp(r'\bg/l\b', caseSensitive: false), ' grams per liter ')
        .replaceAll(RegExp(r'\bml/acre\b', caseSensitive: false), ' milliliters per acre ')
        .replaceAll(RegExp(r'\bg/acre\b', caseSensitive: false), ' grams per acre ')
        .replaceAll(RegExp(r'\bl/acre\b', caseSensitive: false), ' liters per acre ')
        .replaceAll(RegExp(r'\b2,4-D\b', caseSensitive: false), '2 4 D')
        .replaceAll(RegExp(r'\bDAT\b'), ' days after transplanting ')
        .replaceAll(RegExp(r'\bDAS\b'), ' days after sowing ')
        .replaceAll(RegExp(r'\bDAP\b'), ' days after planting ')
        .replaceAll('%', ' percent ');
    return out
        .replaceAll('/', ', ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  Future<void> stop({bool suppressCancelCallback = false}) async {
    _queue.clear();
    _isSpeakingQueued = false;
    _streamComplete = true;
    _suppressCancel = suppressCancelCallback;
    try {
      await tts.stop();
    } catch (_) {
    } finally {
      _suppressCancel = false;
    }
  }
}
