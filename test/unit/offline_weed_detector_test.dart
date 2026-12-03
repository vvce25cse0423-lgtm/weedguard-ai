import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:weedguard/shared/data/offline_agronomy_kb.dart';
import 'package:weedguard/shared/services/offline_weed_detector.dart';

void main() {
  group('OfflineAgronomyKb', () {
    test('returns crop-specific guidance for Paddy', () {
      final guidance = OfflineAgronomyKb.lookup('Paddy');
      expect(guidance.cropLabel, 'Rice (Oryza sativa)');
      expect(guidance.candidateWeeds, isNotEmpty);
      expect(guidance.advisory, contains('Bispyribac-sodium'));
    });

    test('falls back cleanly for unknown crop hints', () {
      final guidance = OfflineAgronomyKb.lookup('Millet');
      expect(guidance.cropLabel, 'Millet');
      expect(guidance.candidateWeeds, isNotEmpty);
    });
  });

  group('OfflineWeedDetector', () {
    test('detects spatial green weed patches with bounding boxes in Isolate', () async {
      // Build a 96x96 brown soil image with two bright green weed patches
      final canvas = img.Image(width: 96, height: 96);
      img.fill(canvas, color: img.ColorRgb8(110, 75, 45));

      // Patch 1 in top-left (Zone A)
      for (int y = 8; y < 26; y++) {
        for (int x = 8; x < 26; x++) {
          canvas.setPixelRgb(x, y, 30, 175, 35);
        }
      }

      // Patch 2 in bottom-right (Zone D)
      for (int y = 64; y < 86; y++) {
        for (int x = 62; x < 84; x++) {
          canvas.setPixelRgb(x, y, 35, 190, 40);
        }
      }

      final jpgBytes = Uint8List.fromList(img.encodeJpg(canvas, quality: 90));
      final result = await OfflineWeedDetector.analyzeInIsolate(
        rawImageBytes: jpgBytes,
        imagePath: '/tmp/synthetic_field.jpg',
        cropHint: 'Maize',
      );

      expect(result.isMockDetection, isFalse);
      expect(result.zones.length, 4);

      final cropDetections = result.detections.where((d) => d.isCrop).toList();
      final weedDetections = result.detections.where((d) => !d.isCrop).toList();
      expect(cropDetections.length, 1);
      expect(cropDetections.first.label, 'Maize (Zea mays)');
      expect(weedDetections.length, greaterThanOrEqualTo(2));
      for (final w in weedDetections) {
        expect(w.boundingBox, isNotNull);
        expect(w.boundingBox!.width, greaterThan(0));
        expect(w.boundingBox!.height, greaterThan(0));
      }
    });
  });
}
