import 'package:flutter/material.dart';
import '../../../../core/l10n/app_localizations.dart';

class RoiSavingsCard extends StatelessWidget {
  final int weedCount;
  final double averageConfidence;
  final double acreage; // in acres, default 1.0

  const RoiSavingsCard({
    super.key,
    required this.weedCount,
    required this.averageConfidence,
    this.acreage = 1.0,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    // Economic calculations:
    final double infectionRatio = (weedCount / 20).clamp(0.15, 0.45);
    final double blanketHerbicideVolumeLiters = 2.0 * acreage;
    final double blanketCost = blanketHerbicideVolumeLiters * 950 + (acreage * 450);

    final double spotHerbicideVolumeLiters = (blanketHerbicideVolumeLiters * infectionRatio);
    final double spotCost = (blanketCost * (infectionRatio + 0.15));

    final double savingsAmount = (blanketCost - spotCost).clamp(400, 50000);
    final int savingsPercent = (((blanketCost - spotCost) / blanketCost) * 100).round().clamp(40, 85);
    final int waterSavedLiters = ((150 * acreage) * (1.0 - infectionRatio)).round();

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        image: const DecorationImage(
          image: AssetImage('assets/images/fields_hero_photo.png'),
          fit: BoxFit.cover,
          alignment: Alignment.bottomCenter,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF1B5E20).withValues(alpha: 0.28),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          gradient: LinearGradient(
            colors: [
              const Color(0xFF0A4216).withValues(alpha: 0.92),
              const Color(0xFF135E22).withValues(alpha: 0.84),
              const Color(0xFF0A3D14).withValues(alpha: 0.92),
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Row(
                    children: [
                      ClipOval(
                        child: Image.asset(
                          'assets/images/ar_roi_icon.png',
                          width: 36,
                          height: 36,
                          fit: BoxFit.cover,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          l10n.get('precision_roi_savings'),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFD54F),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.star_rounded, color: Color(0xFF1B5E20), size: 13),
                      const SizedBox(width: 3),
                      Text(
                        '$savingsPercent% ${l10n.get('roi_savings_badge')}',
                        style: const TextStyle(
                          color: Color(0xFF1B5E20),
                          fontWeight: FontWeight.w800,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            // Savings Highlight
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Text(
                  '₹${savingsAmount.toStringAsFixed(0)}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 28,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -0.5,
                  ),
                ),
                Container(
                  width: 1.5,
                  height: 22,
                  margin: const EdgeInsets.symmetric(horizontal: 10),
                  color: Colors.white38,
                ),
                Expanded(
                  child: Text(
                    l10n.get('roi_saved_per_acre'),
                    style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w500),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            // Comparison Table
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.28),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: Image.asset(
                            'assets/images/ar_traditional_can.png',
                            width: 34,
                            height: 38,
                            fit: BoxFit.contain,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                l10n.get('traditional_spray'),
                                style: const TextStyle(color: Colors.white70, fontSize: 10),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '₹${blanketCost.toStringAsFixed(0)}',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 15,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Text(
                                '${blanketHerbicideVolumeLiters.toStringAsFixed(1)} L ${l10n.get('chemical')}',
                                style: const TextStyle(color: Colors.white60, fontSize: 10),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    width: 1,
                    height: 44,
                    margin: const EdgeInsets.symmetric(horizontal: 8),
                    color: Colors.white24,
                  ),
                  Expanded(
                    child: Row(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: Image.asset(
                            'assets/images/ar_spot_sprayer.png',
                            width: 34,
                            height: 38,
                            fit: BoxFit.contain,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                l10n.get('weedguard_spot_spray'),
                                style: const TextStyle(color: Color(0xFFFFD54F), fontSize: 10, fontWeight: FontWeight.w700),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '₹${spotCost.toStringAsFixed(0)}',
                                style: const TextStyle(
                                  color: Color(0xFFFFD54F),
                                  fontSize: 15,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Text(
                                '${spotHerbicideVolumeLiters.toStringAsFixed(1)} L ${l10n.get('chemical')}',
                                style: const TextStyle(color: Colors.white70, fontSize: 10),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Eco metrics
          Row(
            children: [
              const Icon(Icons.water_drop_outlined, color: Colors.lightBlueAccent, size: 16),
              const SizedBox(width: 6),
              Text(
                '$waterSavedLiters L ${l10n.get('water_saved_label')}',
                style: const TextStyle(color: Colors.white70, fontSize: 11),
              ),
              const Spacer(),
              const Icon(Icons.shield_outlined, color: Colors.lightGreenAccent, size: 16),
              const SizedBox(width: 6),
              Text(
                l10n.get('less_soil_residue'),
                style: const TextStyle(color: Colors.white70, fontSize: 11),
              ),
            ],
          ),
          ],
        ),
      ),
    );
  }
}
