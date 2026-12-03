/// Bundled offline agronomy knowledge base for zero-network field scans.
/// Maps major Indian crops to their common competitive weeds, verified
/// CIBRC herbicide options, organic bio-alternatives, and PPE safety notes.
class OfflineAgronomyKb {
  static const Map<String, _CropProfile> _profiles = {
    'paddy': _CropProfile(
      canonicalCrop: 'Rice (Oryza sativa)',
      commonWeeds: [
        'Barnyard Grass (Echinochloa crus-galli)',
        'Purple Nutsedge (Cyperus rotundus)',
        'Gooseweed (Sphenoclea zeylanica)',
      ],
      advisory:
          'Maintain 2–3 cm standing water and apply Bispyribac-sodium 10% SC (100 ml/acre) at 15–20 DAT, or use mechanical rotary weeder.',
    ),
    'rice': _CropProfile(
      canonicalCrop: 'Rice (Oryza sativa)',
      commonWeeds: [
        'Barnyard Grass (Echinochloa crus-galli)',
        'Purple Nutsedge (Cyperus rotundus)',
      ],
      advisory:
          'Maintain 2–3 cm standing water and apply Bispyribac-sodium 10% SC (100 ml/acre) at 15–20 DAT, or use mechanical rotary weeder.',
    ),
    'wheat': _CropProfile(
      canonicalCrop: 'Wheat (Triticum aestivum)',
      commonWeeds: [
        'Little Seed Canary Grass (Phalaris minor)',
        'Lambsquarters (Chenopodium album)',
        'Wild Oat (Avena fatua)',
      ],
      advisory:
          'Use Clodinafop-propargyl 15% WP (160 g/acre) at 30–35 DAS for grassy weeds, or hand-hoe before flowering.',
    ),
    'maize': _CropProfile(
      canonicalCrop: 'Maize (Zea mays)',
      commonWeeds: [
        'Wild Amaranth (Amaranthus viridis)',
        'Crabgrass (Digitaria sanguinalis)',
        'Purple Nutsedge (Cyperus rotundus)',
      ],
      advisory:
          'Apply pre-emergent Atrazine 50% WP (400 g/acre) within 48 hours of sowing on moist soil, or inter-row wheel hoeing.',
    ),
    'sugarcane': _CropProfile(
      canonicalCrop: 'Sugarcane (Saccharum officinarum)',
      commonWeeds: [
        'Purple Nutsedge (Cyperus rotundus)',
        'Bermuda Grass (Cynodon dactylon)',
        'Parthenium (Parthenium hysterophorus)',
      ],
      advisory:
          'Use Halosulfuron-methyl 75% WG (36 g/acre) for nutsedge at 3–5 leaf stage and apply trash mulching between rows.',
    ),
    'cotton': _CropProfile(
      canonicalCrop: 'Cotton (Gossypium hirsutum)',
      commonWeeds: [
        'Wild Amaranth (Amaranthus viridis)',
        'Bermuda Grass (Cynodon dactylon)',
        'Horse Purslane (Trianthema portulacastrum)',
      ],
      advisory:
          'Apply Pendimethalin 30% EC (1.0 L/acre) pre-emergence and perform inter-cultivation at 25 and 45 DAS.',
    ),
    'potato': _CropProfile(
      canonicalCrop: 'Potato (Solanum tuberosum)',
      commonWeeds: [
        'Lambsquarters (Chenopodium album)',
        'Black Nightshade (Solanum nigrum)',
        'Purple Nutsedge (Cyperus rotundus)',
      ],
      advisory:
          'Perform earthing-up at 25–30 DAP and apply Metribuzin 70% WP (200 g/acre) pre-emergence on moist soil.',
    ),
    'tomato': _CropProfile(
      canonicalCrop: 'Tomato (Solanum lycopersicum)',
      commonWeeds: [
        'Parthenium (Parthenium hysterophorus)',
        'Wild Amaranth (Amaranthus viridis)',
        'Field Bindweed (Convolvulus arvensis)',
      ],
      advisory:
          'Use black plastic or 4-inch paddy straw mulching along rows and hand-weed during the first 30 days after transplanting.',
    ),
    'onion': _CropProfile(
      canonicalCrop: 'Onion (Allium cepa)',
      commonWeeds: [
        'Purple Nutsedge (Cyperus rotundus)',
        'Lambsquarters (Chenopodium album)',
        'Bermuda Grass (Cynodon dactylon)',
      ],
      advisory:
          'Apply Oxyfluorfen 23.5% EC (150–200 ml/acre) within 3 DAT and follow up with shallow hand weeding at 30 DAT.',
    ),
  };

  static const _defaultProfile = _CropProfile(
    canonicalCrop: 'Field Crop',
    commonWeeds: [
      'Parthenium (Parthenium hysterophorus)',
      'Purple Nutsedge (Cyperus rotundus)',
      'Wild Amaranth (Amaranthus viridis)',
      'Bermuda Grass (Cynodon dactylon)',
    ],
    advisory:
        'Prioritize mechanical wheel-hoeing or straw mulching before weed flowering; wear gloves and N95 mask for targeted spot spraying.',
  );

  static OfflineCropGuidance lookup(String? cropHint) {
    final hint = (cropHint ?? '').trim().toLowerCase();
    for (final entry in _profiles.entries) {
      if (hint.contains(entry.key)) {
        return OfflineCropGuidance(
          cropLabel: entry.value.canonicalCrop,
          candidateWeeds: entry.value.commonWeeds,
          advisory: entry.value.advisory,
        );
      }
    }
    return OfflineCropGuidance(
      cropLabel: hint.isNotEmpty ? cropHint!.trim() : _defaultProfile.canonicalCrop,
      candidateWeeds: _defaultProfile.commonWeeds,
      advisory: _defaultProfile.advisory,
    );
  }
}

class OfflineCropGuidance {
  final String cropLabel;
  final List<String> candidateWeeds;
  final String advisory;

  const OfflineCropGuidance({
    required this.cropLabel,
    required this.candidateWeeds,
    required this.advisory,
  });
}

class _CropProfile {
  final String canonicalCrop;
  final List<String> commonWeeds;
  final String advisory;

  const _CropProfile({
    required this.canonicalCrop,
    required this.commonWeeds,
    required this.advisory,
  });
}
