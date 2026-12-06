import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../../../shared/models/detection_result_model.dart';
import '../../../../core/l10n/app_localizations.dart';

class DetectionOverlayPainter extends CustomPainter {
  final List<WeedDetection> detections;
  final AppLocalizations? l10n;
  DetectionOverlayPainter({required this.detections, this.l10n});

  static const _cropKeywords = [
    'maize', 'rice', 'wheat', 'soybean', 'cotton', 'corn',
    'sugarcane', 'barley', 'sorghum', 'sunflower', 'tomato', 'potato', 'crop', 'onion',
    'chilli', 'chili', 'garlic', 'ginger', 'turmeric', 'brinjal', 'eggplant', 'okra', 'ragi'
  ];

  bool _isCrop(WeedDetection d) {
    if (d.isCrop) return true;
    final lower = d.label.toLowerCase();
    return _cropKeywords.any((k) => lower.contains(k));
  }

  // Compact, well-spaced non-overlapping vegetation-zone regions (avoids upper sky & top-right AI badge)
  static const _compactSlots = [
    Rect.fromLTWH(0.05, 0.45, 0.40, 0.42), // Left crop canopy
    Rect.fromLTWH(0.51, 0.49, 0.42, 0.39), // Right foliage/ground
    Rect.fromLTWH(0.16, 0.56, 0.36, 0.34), // Center-left lower
    Rect.fromLTWH(0.54, 0.58, 0.38, 0.32), // Center-right lower
  ];

  double _iou(Rect a, Rect b) {
    final inter = a.intersect(b);
    if (inter.isEmpty) return 0.0;
    final interArea = inter.width * inter.height;
    final unionArea = (a.width * a.height) + (b.width * b.height) - interArea;
    return unionArea <= 0 ? 0.0 : interArea / unionArea;
  }

  @override
  void paint(Canvas canvas, Size size) {
    const textStyle = TextStyle(
      color: Colors.white,
      fontSize: 10.5,
      fontWeight: FontWeight.w700,
      letterSpacing: 0.2,
    );

    final valid = detections.where((d) => d.label.trim().isNotEmpty).toList();
    if (valid.isEmpty) return;

    // Deduplicate detections without distinct bounding boxes into 1 entry per species with count
    final List<({WeedDetection det, int count, Rect rect, bool isCrop})> items = [];
    final Map<String, int> noBoxCounts = {};
    final Map<String, WeedDetection> noBoxSample = {};

    for (final d in valid) {
      if (d.boundingBox != null &&
          d.boundingBox!.width > 0.02 &&
          d.boundingBox!.height > 0.02) {
        final rawRect = Rect.fromLTWH(
          (d.boundingBox!.x * size.width).clamp(4.0, size.width - 40.0),
          (d.boundingBox!.y * size.height).clamp(4.0, size.height - 40.0),
          (d.boundingBox!.width * size.width).clamp(32.0, size.width - 8.0),
          (d.boundingBox!.height * size.height).clamp(32.0, size.height - 8.0),
        );
        // Skip heavily overlapping boxes of the same class
        final overlaps = items.any((existing) =>
            existing.isCrop == _isCrop(d) && _iou(existing.rect, rawRect) > 0.45);
        if (!overlaps && items.length < 5) {
          items.add((det: d, count: 1, rect: rawRect, isCrop: _isCrop(d)));
        }
      } else {
        final key = '${_isCrop(d) ? 'C' : 'W'}:${d.label.toLowerCase()}';
        noBoxCounts[key] = (noBoxCounts[key] ?? 0) + 1;
        noBoxSample.putIfAbsent(key, () => d);
      }
    }

    int slotIdx = 0;
    // Place crop first, then weeds in non-overlapping compact slots (max 4 total)
    final sortedKeys = noBoxSample.keys.toList()
      ..sort((a, b) => a.startsWith('C:') ? -1 : (b.startsWith('C:') ? 1 : 0));

    for (final key in sortedKeys) {
      if (items.length >= 4 || slotIdx >= _compactSlots.length) break;
      final d = noBoxSample[key]!;
      final count = noBoxCounts[key] ?? 1;
      final norm = _compactSlots[slotIdx++];
      final rect = Rect.fromLTWH(
        norm.left * size.width,
        norm.top * size.height,
        norm.width * size.width,
        norm.height * size.height,
      );
      items.add((det: d, count: count, rect: rect, isCrop: _isCrop(d)));
    }

    // Reserve top-right "AI Analysis" badge area so labels never collide with it
    final List<Rect> placedLabels = [
      Rect.fromLTWH(size.width - 135, 0, 135, 42),
    ];

    for (final item in items) {
      final d = item.det;
      final isCrop = item.isCrop;
      final rect = item.rect;

      // Green for identified crop, crisp red-orange for invasive weeds
      final primaryColor =
          isCrop ? const Color(0xFF2E7D32) : const Color(0xFFE53935);

      // 1. Very light translucent tint so underlying foliage stays completely clear
      final fillPaint = Paint()
        ..color = primaryColor.withValues(alpha: 0.07)
        ..style = PaintingStyle.fill;
      final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(8));
      canvas.drawRRect(rrect, fillPaint);

      // 2. Thin subtle outer border
      final thinBorder = Paint()
        ..color = primaryColor.withValues(alpha: 0.55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4;
      canvas.drawRRect(rrect, thinBorder);

      // 3. Crisp CV corner brackets
      final bracketLen = math.min(14.0, math.min(rect.width, rect.height) * 0.25);
      final bracketPaint = Paint()
        ..color = primaryColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round;

      // Top-left
      canvas.drawLine(rect.topLeft, rect.topLeft + Offset(bracketLen, 0), bracketPaint);
      canvas.drawLine(rect.topLeft, rect.topLeft + Offset(0, bracketLen), bracketPaint);
      // Top-right
      canvas.drawLine(rect.topRight, rect.topRight + Offset(-bracketLen, 0), bracketPaint);
      canvas.drawLine(rect.topRight, rect.topRight + Offset(0, bracketLen), bracketPaint);
      // Bottom-left
      canvas.drawLine(rect.bottomLeft, rect.bottomLeft + Offset(bracketLen, 0), bracketPaint);
      canvas.drawLine(rect.bottomLeft, rect.bottomLeft + Offset(0, -bracketLen), bracketPaint);
      // Bottom-right
      canvas.drawLine(rect.bottomRight, rect.bottomRight + Offset(-bracketLen, 0), bracketPaint);
      canvas.drawLine(rect.bottomRight, rect.bottomRight + Offset(0, -bracketLen), bracketPaint);

      // 4. Non-overlapping pill badge
      final translatedName = l10n != null
          ? (isCrop ? l10n!.translateCrop(d.label) : l10n!.translateWeed(d.label))
          : d.label;
      final shortName = translatedName.split('(').first.trim();
      final tag = isCrop ? 'Crop: ' : 'Weed: ';
      final countSuffix = item.count > 1 ? ' ×${item.count}' : '';
      final confPercent = (d.confidence * 100).toStringAsFixed(0);
      final label = '$tag$shortName$countSuffix ($confPercent%)';

      final tp = TextPainter(
        text: TextSpan(text: label, style: textStyle),
        textDirection: TextDirection.ltr,
      )..layout();

      const badgeH = 20.0;
      final badgeW = math.min(size.width - 12, tp.width + 12);
      double badgeTop = math.max(6.0, rect.top - badgeH - 4);
      final double preferredLeft = rect.left + badgeW <= size.width - 6
          ? rect.left
          : size.width - badgeW - 6;
      final double badgeLeft = preferredLeft.clamp(6.0, math.max(6.0, size.width - badgeW - 6));
      Rect badgeRect = Rect.fromLTWH(badgeLeft, badgeTop, badgeW, badgeH);

      // If colliding with an already-placed label or the AI Analysis badge, place inside top of box
      if (placedLabels.any((p) => p.overlaps(badgeRect))) {
        badgeTop = (rect.top + 6).clamp(6.0, size.height - badgeH - 6);
        badgeRect = Rect.fromLTWH(badgeLeft, badgeTop, badgeW, badgeH);
      }
      if (placedLabels.any((p) => p.overlaps(badgeRect))) {
        badgeTop = (rect.bottom - badgeH - 6).clamp(6.0, size.height - badgeH - 6);
        badgeRect = Rect.fromLTWH(badgeLeft, badgeTop, badgeW, badgeH);
      }

      placedLabels.add(badgeRect);

      final badgeRRect = RRect.fromRectAndRadius(badgeRect, const Radius.circular(6));
      final badgePaint = Paint()
        ..color = primaryColor.withValues(alpha: 0.92)
        ..style = PaintingStyle.fill;
      canvas.drawRRect(badgeRRect, badgePaint);

      tp.paint(canvas, Offset(badgeRect.left + 6, badgeRect.top + 2.5));
    }
  }

  @override
  bool shouldRepaint(covariant DetectionOverlayPainter oldDelegate) =>
      oldDelegate.detections != detections || oldDelegate.l10n != l10n;
}
