import 'package:flutter_tts/flutter_tts.dart';

/// Shared natural-voice TTS helper used by both [AskWeedGuardChatScreen]
/// and [WeedGuardVoiceChatScreen] so both screens speak with the same
/// neural/network voice selection and warm conversational prosody.
class NaturalTtsHelper {
  final FlutterTts tts = FlutterTts();
  final Map<String, Map<String, String>> _selectedVoices = {};
  bool _initialized = false;
  bool _suppressCancel = false;

  Future<void> init({
    void Function()? onComplete,
    void Function(dynamic msg)? onError,
    void Function()? onCancel,
  }) async {
    if (!_initialized) {
      try {
        await tts.setSpeechRate(0.47);
        await tts.setVolume(1.0);
        await tts.setPitch(1.03);
      } catch (_) {}
      _initialized = true;
    }

    tts.setCompletionHandler(onComplete ?? () {});
    tts.setErrorHandler(onError ?? (_) {});
    tts.setCancelHandler(() {
      if (_suppressCancel) return;
      onCancel?.call();
    });

    await cacheNaturalVoices();
  }

  /// Clears platform-channel closures when a screen is disposed.
  void clearHandlers() {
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

  /// Detects language from [text] (falling back to [fallbackLanguageCode])
  /// and speaks it cleanly using the cached natural voice.
  Future<void> speak(String text, {required String fallbackLanguageCode}) async {
    _suppressCancel = true;
    try {
      await tts.stop();
    } catch (_) {}
    _suppressCancel = false;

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

    await tts.setSpeechRate(0.47);
    await tts.setPitch(1.03);

    final cleanText = text
        .replaceAll('*', '')
        .replaceAll('#', '')
        .replaceAll('•', '')
        .replaceAll('_', '')
        .replaceAll('/', ', ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();

    if (cleanText.isNotEmpty) {
      await tts.speak(cleanText);
    }
  }

  Future<void> stop({bool suppressCancelCallback = false}) async {
    _suppressCancel = suppressCancelCallback;
    try {
      await tts.stop();
    } catch (_) {
    } finally {
      _suppressCancel = false;
    }
  }
}
