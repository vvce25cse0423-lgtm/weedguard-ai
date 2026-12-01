import 'dart:async';
import 'dart:convert';
import 'dart:ffi' as ffi;
import 'dart:io';
import 'dart:isolate';
import 'package:archive/archive_io.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:sherpa_onnx/sherpa_onnx.dart' as sherpa_onnx;

/// On-demand Piper Neural TTS service backed by [sherpa_onnx] and [AudioPlayer],
/// with automatic [FlutterTts] fallback ONLY if model download/loading fails.
///
/// Uses disk-streamed HTTP downloads and file-streamed `.tar.bz2` extraction
/// inside a background Isolate to keep memory usage minimal on mobile devices.
///
/// Voice mapping:
/// - `en`: `en_US-lessac-medium`
/// - `hi`: `hi_IN-pratham-medium`
/// - `kn`: `kn_IN-syspin_male-medium`
class PiperTtsService {
  final AudioPlayer _audioPlayer = AudioPlayer();
  final FlutterTts _fallbackTts = FlutterTts();

  final Map<String, sherpa_onnx.OfflineTts> _loadedEngines = {};
  final Map<String, Future<bool>> _inFlightLoads = {};
  final Set<String> _failedLangs = {};

  bool _bindingsInitialized = false;
  bool _isDisposed = false;
  bool _isUsingFallback = false;

  VoidCallback? onComplete;
  VoidCallback? onError;
  void Function(String? statusMessage)? onStatusChanged;
  void Function(String? label, double? progress)? onDownloadProgress;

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
        _inFlightLoads.containsKey(lang) ||
        _failedLangs.contains(lang)) {
      return;
    }
    unawaited(_ensureModelReady(lang));
  }

  /// Speaks [text] using the Piper neural voice for [languageCode].
  /// Awaits the model download/initialization if not yet cached, and falls back
  /// to [FlutterTts] only if the Piper model fails to download or initialize.
  Future<void> speak(String text, {required String languageCode}) async {
    if (_isDisposed) return;
    final cleanText = _cleanForSpeech(text);
    if (cleanText.isEmpty) {
      onComplete?.call();
      return;
    }

    await stop();
    final lang = _normalizeLang(languageCode);
    final spec = _voiceSpecs[lang];

    if (_bindingsInitialized && !_failedLangs.contains(lang)) {
      if (!_loadedEngines.containsKey(lang)) {
        final isCached = await _isModelCachedOnDisk(lang);
        if (!isCached && spec != null) {
          onStatusChanged?.call('Downloading ${spec.voiceId}...');
          onDownloadProgress?.call('Downloading ${spec.voiceId}...', 0.0);
        }
        await _ensureModelReady(lang);
        onStatusChanged?.call(null);
        onDownloadProgress?.call(null, null);
      }

      final engine = _loadedEngines[lang];
      if (engine != null && !_isDisposed) {
        try {
          final dir = await getTemporaryDirectory();
          final wavPath =
              '${dir.path}/weedguard_tts_${DateTime.now().millisecondsSinceEpoch}.wav';

          final audio = engine.generate(text: cleanText, sid: 0, speed: 1.0);
          final generated = audio.samples.isNotEmpty &&
              audio.sampleRate > 0 &&
              sherpa_onnx.writeWave(
                filename: wavPath,
                samples: audio.samples,
                sampleRate: audio.sampleRate,
              );

          if (generated && !_isDisposed) {
            _isUsingFallback = false;
            debugPrint('[PiperTTS] Playing ${spec?.voiceId ?? lang} via AudioPlayer.');
            await _audioPlayer.play(DeviceFileSource(wavPath));
            return;
          }
        } catch (e) {
          debugPrint('[PiperTTS] Synthesis failed for "$lang": $e');
          _failedLangs.add(lang);
        }
      }
    }

    // Fallback only if Piper model failed to download or load
    await _speakWithFallback(cleanText, lang);
  }

  Future<void> _speakWithFallback(String cleanText, String lang) async {
    if (_isDisposed) return;
    try {
      _isUsingFallback = true;
      debugPrint('[PiperTTS] Using device FlutterTts fallback for "$lang".');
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

  Future<bool> _ensureModelReady(String lang) {
    if (_loadedEngines.containsKey(lang)) return Future.value(true);
    if (_failedLangs.contains(lang)) return Future.value(false);

    final existing = _inFlightLoads[lang];
    if (existing != null) return existing;

    final future = _doEnsureModelReady(lang).whenComplete(() {
      _inFlightLoads.remove(lang);
    });
    _inFlightLoads[lang] = future;
    return future;
  }

  Future<bool> _doEnsureModelReady(String lang) async {
    final spec = _voiceSpecs[lang];
    try {
      final alreadyCached = await _isModelCachedOnDisk(lang);
      if (!alreadyCached) {
        if (spec != null) {
          onStatusChanged?.call('Downloading ${spec.voiceId}...');
          onDownloadProgress?.call('Downloading ${spec.voiceId}...', 0.0);
        }
        final downloaded = await _downloadModel(lang);
        if (!downloaded) {
          _failedLangs.add(lang);
          return false;
        }
      }
      if (_isDisposed) return false;
      final engine = await _loadEngineFromDisk(lang);
      return engine != null;
    } catch (e) {
      debugPrint('[PiperTTS] _doEnsureModelReady($lang) error: $e');
      _failedLangs.add(lang);
      return false;
    } finally {
      onStatusChanged?.call(null);
      onDownloadProgress?.call(null, null);
    }
  }

  Future<bool> _streamDownloadToFile(String url, String destPath, {String? voiceLabel}) async {
    final client = http.Client();
    IOSink? sink;
    try {
      final request = http.Request('GET', Uri.parse(url));
      final response = await client.send(request).timeout(const Duration(minutes: 3));
      if (response.statusCode != 200) {
        return false;
      }

      final file = File(destPath);
      await file.parent.create(recursive: true);
      sink = file.openWrite();

      final total = response.contentLength ?? 0;
      int received = 0;
      int lastReportedPct = -1;

      await for (final chunk in response.stream) {
        if (_isDisposed) {
          await sink.close();
          return false;
        }
        sink.add(chunk);
        received += chunk.length;
        if (total > 0 && voiceLabel != null) {
          final pct = ((received * 100) ~/ total).clamp(0, 100);
          if (pct >= lastReportedPct + 2 || pct == 100) {
            lastReportedPct = pct;
            final label = 'Downloading $voiceLabel ($pct%)';
            onStatusChanged?.call(label);
            onDownloadProgress?.call(label, received / total);
          }
        } else if (voiceLabel != null && lastReportedPct < 0) {
          lastReportedPct = 0;
          final mb = (received / (1024 * 1024)).toStringAsFixed(1);
          final label = 'Downloading $voiceLabel ($mb MB)';
          onStatusChanged?.call(label);
          onDownloadProgress?.call(label, null);
        }
      }

      await sink.flush();
      await sink.close();
      sink = null;
      return true;
    } catch (e) {
      debugPrint('[PiperTTS] Stream download failed ($url): $e');
      try {
        await sink?.close();
      } catch (_) {}
      try {
        final f = File(destPath);
        if (await f.exists()) await f.delete();
      } catch (_) {}
      return false;
    } finally {
      client.close();
    }
  }

  Future<bool> _downloadModel(String lang) async {
    final spec = _voiceSpecs[lang];
    if (spec == null) return false;

    final root = await _modelsRootDir();
    final tempDir = await getTemporaryDirectory();
    final modelDir = Directory('${root.path}/${spec.folderName}');
    if (!await modelDir.exists()) {
      await modelDir.create(recursive: true);
    }

    final bz2Path = '${tempDir.path}/${spec.folderName}.tar.bz2';
    final tarPath = '${tempDir.path}/${spec.folderName}.tar';

    // 1. Try official sherpa-onnx tar.bz2 archive using disk streaming (zero-OOM)
    try {
      debugPrint('[PiperTTS] Streaming ${spec.voiceId} archive...');
      final ok = await _streamDownloadToFile(
        spec.archiveUrl,
        bz2Path,
        voiceLabel: spec.voiceId,
      );
      if (ok && !_isDisposed) {
        final extractLabel = 'Extracting ${spec.voiceId}...';
        onStatusChanged?.call(extractLabel);
        onDownloadProgress?.call(extractLabel, null);
        await Isolate.run(() => _extractTarBz2FromDiskSync(bz2Path, tarPath, root.path));
        if (await _isModelCachedOnDisk(lang)) {
          debugPrint('[PiperTTS] ${spec.voiceId} downloaded and extracted.');
          return true;
        }
      }
    } catch (e) {
      debugPrint('[PiperTTS] Archive download/extract failed for ${spec.voiceId}: $e');
    } finally {
      try {
        final f1 = File(bz2Path);
        if (await f1.exists()) await f1.delete();
        final f2 = File(tarPath);
        if (await f2.exists()) await f2.delete();
      } catch (_) {}
    }

    // 2. Fallback for HuggingFace-hosted Piper voice (e.g., kn_IN-syspin_male-medium)
    if (spec.huggingFaceOnnxUrl != null && spec.huggingFaceJsonUrl != null) {
      try {
        debugPrint('[PiperTTS] Streaming ${spec.voiceId} from HuggingFace...');
        final onnxPath = '${modelDir.path}/${spec.onnxFileName}';
        final onnxOk = await _streamDownloadToFile(
          spec.huggingFaceOnnxUrl!,
          onnxPath,
          voiceLabel: spec.voiceId,
        );
        final jsonResp = await http
            .get(Uri.parse(spec.huggingFaceJsonUrl!))
            .timeout(const Duration(seconds: 30));

        if (onnxOk && jsonResp.statusCode == 200) {
          await File('${modelDir.path}/tokens.txt')
              .writeAsString(_buildTokensTxtFromPiperJson(jsonResp.body));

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

  static void _extractTarBz2FromDiskSync(
    String bz2Path,
    String tarPath,
    String targetRootPath,
  ) {
    final inputBz2 = InputFileStream(bz2Path);
    final outputTar = OutputFileStream(tarPath);
    try {
      BZip2Decoder().decodeStream(inputBz2, outputTar);
    } finally {
      inputBz2.closeSync();
      outputTar.closeSync();
    }
    final inputTar = InputFileStream(tarPath);
    try {
      final archive = TarDecoder().decodeStream(inputTar);
      extractArchiveToDiskSync(archive, targetRootPath);
    } finally {
      inputTar.closeSync();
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
    final enSpec = _voiceSpecs['en']!;
    final tempDir = await getTemporaryDirectory();
    final bz2Path = '${tempDir.path}/${enSpec.folderName}_espeak.tar.bz2';
    final tarPath = '${tempDir.path}/${enSpec.folderName}_espeak.tar';
    try {
      final ok = await _streamDownloadToFile(enSpec.archiveUrl, bz2Path);
      if (ok && !_isDisposed) {
        await Isolate.run(() => _extractTarBz2FromDiskSync(bz2Path, tarPath, root.path));
        final candidate = Directory('${root.path}/${enSpec.folderName}/espeak-ng-data');
        if (await candidate.exists()) return candidate.path;
      }
    } catch (_) {
    } finally {
      try {
        final f1 = File(bz2Path);
        if (await f1.exists()) await f1.delete();
        final f2 = File(tarPath);
        if (await f2.exists()) await f2.delete();
      } catch (_) {}
    }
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

      if (!await File(onnxPath).exists() || !await File(tokensPath).exists()) {
        return null;
      }

      if (!await Directory(dataDirPath).exists()) {
        dataDirPath = await _findOrFetchEspeakNgData(root) ?? '';
      }
      if (dataDirPath.isEmpty || !await Directory(dataDirPath).exists()) {
        return null;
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
