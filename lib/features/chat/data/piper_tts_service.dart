import 'dart:async';
import 'dart:convert';
import 'dart:ffi' as ffi;
import 'dart:io';
import 'package:archive/archive.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:sherpa_onnx/sherpa_onnx.dart' as sherpa_onnx;

/// On-demand Piper Neural TTS service backed by [sherpa_onnx] and [AudioPlayer],
/// with automatic [FlutterTts] fallback while models download or if offline.
///
/// Voice mapping:
/// - `en`: `en_US-lessac-medium`
/// - `hi`: `hi_IN-pratham-medium`
/// - `kn`: `kn_IN-syspin_male-medium`
class PiperTtsService {
  final AudioPlayer _audioPlayer = AudioPlayer();
  final FlutterTts _fallbackTts = FlutterTts();

  final Map<String, sherpa_onnx.OfflineTts> _loadedEngines = {};
  final Set<String> _downloadingLangs = {};
  final Set<String> _failedLangs = {};

  bool _bindingsInitialized = false;
  bool _isDisposed = false;
  bool _isUsingFallback = false;

  VoidCallback? onComplete;
  VoidCallback? onError;

  static const Map<String, _PiperVoiceSpec> _voiceSpecs = {
    'en': _PiperVoiceSpec(
      voiceId: 'en_US-lessac-medium',
      archiveUrl:
          'https://github.com/k2-fsa/sherpa-onnx/releases/download/tts-models/vits-piper-en_US-lessac-medium.tar.bz2',
      folderName: 'vits-piper-en_US-lessac-medium',
      onnxFileName: 'en_US-lessac-medium.onnx',
    ),
    'hi': _PiperVoiceSpec(
      voiceId: 'hi_IN-pratham-medium',
      archiveUrl:
          'https://github.com/k2-fsa/sherpa-onnx/releases/download/tts-models/vits-piper-hi_IN-pratham-medium.tar.bz2',
      folderName: 'vits-piper-hi_IN-pratham-medium',
      onnxFileName: 'hi_IN-pratham-medium.onnx',
    ),
    'kn': _PiperVoiceSpec(
      voiceId: 'kn_IN-syspin_male-medium',
      archiveUrl:
          'https://github.com/k2-fsa/sherpa-onnx/releases/download/tts-models/vits-piper-kn_IN-syspin_male-medium.tar.bz2',
      folderName: 'vits-piper-kn_IN-syspin_male-medium',
      onnxFileName: 'kn_IN-syspin_male-medium.onnx',
      huggingFaceOnnxUrl:
          'https://huggingface.co/micahchoo/piper-kn/resolve/main/kn_IN-syspin_male-medium.onnx',
      huggingFaceJsonUrl:
          'https://huggingface.co/micahchoo/piper-kn/resolve/main/kn_IN-syspin_male-medium.onnx.json',
    ),
  };

  Future<void> init() async {
    try {
      if (!_bindingsInitialized) {
        sherpa_onnx.initBindings();
        _bindingsInitialized = true;
      }
    } catch (e) {
      debugPrint('[PiperTTS] initBindings failed: $e');
    }

    _audioPlayer.onPlayerComplete.listen((_) {
      if (!_isDisposed && !_isUsingFallback) {
        onComplete?.call();
      }
    });

    try {
      await _fallbackTts.setSpeechRate(0.48);
      await _fallbackTts.setVolume(1.0);
      await _fallbackTts.setPitch(1.0);

      _fallbackTts.setCompletionHandler(() {
        if (!_isDisposed && _isUsingFallback) {
          _isUsingFallback = false;
          onComplete?.call();
        }
      });

      _fallbackTts.setErrorHandler((_) {
        if (!_isDisposed && _isUsingFallback) {
          _isUsingFallback = false;
          onError?.call();
        }
      });
    } catch (_) {}
  }

  /// Starts downloading & caching the Piper model for [languageCode] in the background.
  void prewarm(String languageCode) {
    final lang = _normalizeLang(languageCode);
    if (_loadedEngines.containsKey(lang) ||
        _downloadingLangs.contains(lang) ||
        _failedLangs.contains(lang)) {
      return;
    }
    unawaited(_ensureModelReady(lang));
  }

  /// Speaks [text] using the Piper neural voice for [languageCode] if ready,
  /// otherwise starts background download and speaks immediately via [FlutterTts].
  Future<void> speak(String text, {required String languageCode}) async {
    if (_isDisposed) return;
    final cleanText = _cleanForSpeech(text);
    if (cleanText.isEmpty) {
      onComplete?.call();
      return;
    }

    await stop();
    final lang = _normalizeLang(languageCode);

    // 1. Try Piper TTS if bindings are ready and model isn't permanently failed
    if (_bindingsInitialized && !_failedLangs.contains(lang)) {
      var engine = _loadedEngines[lang];
      if (engine == null) {
        final cached = await _isModelCachedOnDisk(lang);
        if (cached) {
          engine = await _loadEngineFromDisk(lang);
        } else {
          // Download in background for next turns, use FlutterTts immediately this turn
          prewarm(lang);
        }
      }

      if (engine != null && !_isDisposed) {
        try {
          final dir = await getTemporaryDirectory();
          final wavPath = '${dir.path}/weedguard_tts_${DateTime.now().millisecondsSinceEpoch}.wav';

          final generated = await Future<bool>(() {
            final audio = engine!.generate(text: cleanText, sid: 0, speed: 1.0);
            if (audio.samples.isEmpty || audio.sampleRate <= 0) {
              return false;
            }
            return sherpa_onnx.writeWave(
              filename: wavPath,
              samples: audio.samples,
              sampleRate: audio.sampleRate,
            );
          });

          if (generated && !_isDisposed) {
            _isUsingFallback = false;
            await _audioPlayer.play(DeviceFileSource(wavPath));
            return;
          }
        } catch (e) {
          debugPrint('[PiperTTS] Synthesis failed for "$lang": $e');
          _failedLangs.add(lang);
        }
      }
    }

    // 2. Fallback to device FlutterTts
    await _speakWithFallback(cleanText, lang);
  }

  Future<void> _speakWithFallback(String cleanText, String lang) async {
    if (_isDisposed) return;
    try {
      _isUsingFallback = true;
      if (lang == 'kn') {
        await _fallbackTts.setLanguage('kn-IN');
      } else if (lang == 'hi') {
        await _fallbackTts.setLanguage('hi-IN');
      } else {
        await _fallbackTts.setLanguage('en-IN');
      }
      await _fallbackTts.speak(cleanText);
    } catch (e) {
      _isUsingFallback = false;
      debugPrint('[PiperTTS] Fallback TTS failed: $e');
      onError?.call();
    }
  }

  Future<void> stop() async {
    _isUsingFallback = false;
    try {
      await _audioPlayer.stop();
    } catch (_) {}
    try {
      await _fallbackTts.stop();
    } catch (_) {}
  }

  void dispose() {
    _isDisposed = true;
    unawaited(stop());
    try {
      _audioPlayer.dispose();
    } catch (_) {}
    for (final engine in _loadedEngines.values) {
      try {
        engine.free();
      } catch (_) {}
    }
    _loadedEngines.clear();
  }

  String _normalizeLang(String code) {
    if (code == 'kn' || code == 'hi' || code == 'en') return code;
    return 'en';
  }

  String _cleanForSpeech(String text) {
    return text
        .replaceAll('*', '')
        .replaceAll('#', '')
        .replaceAll('•', '')
        .replaceAll('_', '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  Future<Directory> _modelsRootDir() async {
    final appDir = await getApplicationDocumentsDirectory();
    final dir = Directory('${appDir.path}/piper_models');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  Future<bool> _isModelCachedOnDisk(String lang) async {
    final spec = _voiceSpecs[lang];
    if (spec == null) return false;
    final root = await _modelsRootDir();
    final modelDir = Directory('${root.path}/${spec.folderName}');
    final onnxFile = File('${modelDir.path}/${spec.onnxFileName}');
    final tokensFile = File('${modelDir.path}/tokens.txt');
    return await onnxFile.exists() && await tokensFile.exists();
  }

  Future<void> _ensureModelReady(String lang) async {
    if (_downloadingLangs.contains(lang) || _loadedEngines.containsKey(lang)) return;
    _downloadingLangs.add(lang);
    try {
      final alreadyCached = await _isModelCachedOnDisk(lang);
      if (!alreadyCached) {
        final downloaded = await _downloadModel(lang);
        if (!downloaded) {
          _failedLangs.add(lang);
          return;
        }
      }
      if (!_isDisposed) {
        await _loadEngineFromDisk(lang);
      }
    } catch (e) {
      debugPrint('[PiperTTS] _ensureModelReady($lang) error: $e');
      _failedLangs.add(lang);
    } finally {
      _downloadingLangs.remove(lang);
    }
  }

  Future<bool> _downloadModel(String lang) async {
    final spec = _voiceSpecs[lang];
    if (spec == null) return false;

    final root = await _modelsRootDir();
    final modelDir = Directory('${root.path}/${spec.folderName}');
    if (!await modelDir.exists()) {
      await modelDir.create(recursive: true);
    }

    // 1. Try official sherpa-onnx tar.bz2 archive first
    try {
      debugPrint('[PiperTTS] Downloading ${spec.voiceId} archive...');
      final resp = await http
          .get(Uri.parse(spec.archiveUrl))
          .timeout(const Duration(minutes: 2));
      if (resp.statusCode == 200 && resp.bodyBytes.isNotEmpty) {
        await _extractTarBz2(resp.bodyBytes, root.path);
        if (await _isModelCachedOnDisk(lang)) {
          debugPrint('[PiperTTS] ${spec.voiceId} downloaded and extracted.');
          return true;
        }
      }
    } catch (e) {
      debugPrint('[PiperTTS] Archive download failed for ${spec.voiceId}: $e');
    }

    // 2. Fallback for HuggingFace-hosted Piper voice (e.g., kn_IN-syspin_male-medium)
    if (spec.huggingFaceOnnxUrl != null && spec.huggingFaceJsonUrl != null) {
      try {
        debugPrint('[PiperTTS] Downloading ${spec.voiceId} from HuggingFace...');
        final onnxResp = await http
            .get(Uri.parse(spec.huggingFaceOnnxUrl!))
            .timeout(const Duration(minutes: 2));
        final jsonResp = await http
            .get(Uri.parse(spec.huggingFaceJsonUrl!))
            .timeout(const Duration(seconds: 30));

        if (onnxResp.statusCode == 200 && jsonResp.statusCode == 200) {
          await File('${modelDir.path}/${spec.onnxFileName}').writeAsBytes(onnxResp.bodyBytes);
          await File('${modelDir.path}/tokens.txt')
              .writeAsString(_buildTokensTxtFromPiperJson(jsonResp.body));

          // Ensure shared espeak-ng-data exists (reuse from en/hi if present, or fetch en archive)
          final sharedEspeak = await _findOrFetchEspeakNgData(root);
          if (sharedEspeak != null) {
            return true;
          }
        }
      } catch (e) {
        debugPrint('[PiperTTS] HuggingFace download failed for ${spec.voiceId}: $e');
      }
    }

    return false;
  }

  Future<void> _extractTarBz2(Uint8List bytes, String targetRootPath) async {
    final tarBytes = BZip2Decoder().decodeBytes(bytes);
    final archive = TarDecoder().decodeBytes(tarBytes);
    for (final file in archive) {
      final outPath = '$targetRootPath/${file.name}';
      if (file.isFile) {
        final outFile = File(outPath);
        await outFile.parent.create(recursive: true);
        await outFile.writeAsBytes(file.content as List<int>);
      } else {
        await Directory(outPath).create(recursive: true);
      }
    }
  }

  String _buildTokensTxtFromPiperJson(String jsonContent) {
    final decoded = jsonDecode(jsonContent) as Map<String, dynamic>;
    final phonemeIdMap = decoded['phoneme_id_map'] as Map<String, dynamic>? ?? {};
    final buffer = StringBuffer();
    for (final entry in phonemeIdMap.entries) {
      final ids = entry.value as List?;
      if (ids != null && ids.isNotEmpty) {
        buffer.writeln('${entry.key} ${ids.first}');
      }
    }
    return buffer.toString();
  }

  Future<String?> _findOrFetchEspeakNgData(Directory root) async {
    for (final spec in _voiceSpecs.values) {
      final candidate = Directory('${root.path}/${spec.folderName}/espeak-ng-data');
      if (await candidate.exists()) {
        return candidate.path;
      }
    }
    // Fetch English archive which bundles espeak-ng-data
    final enSpec = _voiceSpecs['en']!;
    try {
      final resp = await http
          .get(Uri.parse(enSpec.archiveUrl))
          .timeout(const Duration(minutes: 2));
      if (resp.statusCode == 200) {
        await _extractTarBz2(resp.bodyBytes, root.path);
        final candidate = Directory('${root.path}/${enSpec.folderName}/espeak-ng-data');
        if (await candidate.exists()) return candidate.path;
      }
    } catch (_) {}
    return null;
  }

  Future<sherpa_onnx.OfflineTts?> _loadEngineFromDisk(String lang) async {
    if (_loadedEngines.containsKey(lang)) return _loadedEngines[lang];
    final spec = _voiceSpecs[lang];
    if (spec == null) return null;

    try {
      final root = await _modelsRootDir();
      final modelDir = Directory('${root.path}/${spec.folderName}');
      final onnxPath = '${modelDir.path}/${spec.onnxFileName}';
      final tokensPath = '${modelDir.path}/tokens.txt';
      var dataDirPath = '${modelDir.path}/espeak-ng-data';
      if (!await Directory(dataDirPath).exists()) {
        dataDirPath = await _findOrFetchEspeakNgData(root) ?? '';
      }

      final config = sherpa_onnx.OfflineTtsConfig(
        model: sherpa_onnx.OfflineTtsModelConfig(
          vits: sherpa_onnx.OfflineTtsVitsModelConfig(
            model: onnxPath,
            tokens: tokensPath,
            dataDir: dataDirPath,
          ),
          numThreads: 2,
          provider: 'cpu',
        ),
      );

      final engine = sherpa_onnx.OfflineTts(config);
      if (engine.ptr == ffi.nullptr) {
        engine.free();
        _failedLangs.add(lang);
        return null;
      }

      _loadedEngines[lang] = engine;
      debugPrint('[PiperTTS] Loaded ${spec.voiceId} engine successfully.');
      return engine;
    } catch (e) {
      debugPrint('[PiperTTS] Failed to load ${spec.voiceId}: $e');
      _failedLangs.add(lang);
      return null;
    }
  }
}

class _PiperVoiceSpec {
  final String voiceId;
  final String archiveUrl;
  final String folderName;
  final String onnxFileName;
  final String? huggingFaceOnnxUrl;
  final String? huggingFaceJsonUrl;

  const _PiperVoiceSpec({
    required this.voiceId,
    required this.archiveUrl,
    required this.folderName,
    required this.onnxFileName,
    this.huggingFaceOnnxUrl,
    this.huggingFaceJsonUrl,
  });
}
