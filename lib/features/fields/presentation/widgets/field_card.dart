import 'package:flutter/material.dart';
import '../../../../shared/models/field_model.dart';

class FieldCard extends StatelessWidget {
  final FieldModel field;
  final VoidCallback onTap;

  const FieldCard({super.key, required this.field, required this.onTap});

  static String cropIconAsset(String crop) {
    final c = crop.trim().toLowerCase();
    if (c.contains('onion')) return 'assets/images/add_field_crop.png';
    if (c.contains('tomato')) return 'assets/images/crop_tomato.png';
    if (c.contains('potato')) return 'assets/images/crop_potato.png';
    if (c.contains('chilli') || c.contains('chili')) return 'assets/images/crop_chilli.png';
    if (c.contains('rice') || c.contains('paddy')) return 'assets/images/crop_rice.png';
    if (c.contains('wheat')) return 'assets/images/crop_wheat.png';
    if (c.contains('sugarcane')) return 'assets/images/crop_sugarcane.png';
    if (c.contains('cotton')) return 'assets/images/crop_cotton.png';
    if (c.contains('maize') || c.contains('corn')) return 'assets/images/crop_maize.png';
    if (c.contains('soybean')) return 'assets/images/crop_soybean.png';
    if (c.contains('pulse')) return 'assets/images/crop_pulses.png';
    if (c.contains('vegetable')) return 'assets/images/crop_vegetables.png';
    if (c.contains('groundnut') || c.contains('peanut')) return 'assets/images/crop_groundnut.png';
    if (c.contains('sunflower')) return 'assets/images/crop_sunflower.png';
    return 'assets/images/crop_other.png';
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFE8F0E8), width: 1.2),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.04),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: const Color(0xFFEBF7EC),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFD5EAD7), width: 1),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(13),
                  child: Image.asset(
                    cropIconAsset(field.cropType),
                    width: 48,
                    height: 48,
                    fit: BoxFit.cover,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      field.name,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF1B4332),
                        letterSpacing: -0.2,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF1F8F1),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: const Color(0xFFC8E6C9), width: 0.8),
                          ),
                          child: Text(
                            field.cropType,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF2E7D32),
                            ),
                          ),
                        ),
                        if (field.areHectares != null) ...[
                          const SizedBox(width: 8),
                          Text(
                            '${field.areHectares!.toStringAsFixed(1)} ha',
                            style: const TextStyle(
                              fontSize: 12,
                              color: Color(0xFF6B8F71),
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAF8),
                  shape: BoxShape.circle,
                  border: Border.all(color: const Color(0xFFE8F0E8)),
                ),
                child: const Icon(Icons.chevron_right_rounded, color: Color(0xFF2D6A4F), size: 18),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
