import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../shared/services/weed_detection_service.dart';
import '../../../../shared/models/detection_result_model.dart';
import '../../../../shared/models/scan_model.dart';
import '../../../scanner/data/scan_repository.dart';
import '../../../fields/data/fields_repository.dart';
import '../../../dashboard/presentation/screens/dashboard_screen.dart';
import '../../../history/presentation/screens/scan_history_screen.dart';
import '../../../../core/l10n/app_localizations.dart';
import '../../../../shared/widgets/offline_banner.dart';

class ScannerScreen extends ConsumerStatefulWidget {
  final String? fieldId;
  const ScannerScreen({super.key, this.fieldId});
  @override
  ConsumerState<ScannerScreen> createState() => _ScannerScreenState();
}

enum _ScannerStep { select, preview, analyzing }

class _ScannerScreenState extends ConsumerState<ScannerScreen> {
  final _picker = ImagePicker();
  final _detectionService = GeminiWeedDetectionService();
  File? _imageFile;
  _ScannerStep _step = _ScannerStep.select;
  String _analysisMessage = '';
  String? _error;

  Future<void> _pickImage(ImageSource source) async {
    try {
      if (source == ImageSource.camera) {
        final status = await Permission.camera.status;
        if (!status.isGranted) {
          final res = await Permission.camera.request();
          if (!res.isGranted) {
            setState(() => _error = 'Camera permission is required to scan fields.');
            return;
          }
        }
      }
      final picked = await _picker.pickImage(
          source: source, maxWidth: 1920, maxHeight: 1920, imageQuality: 88);
      if (picked == null) return;

      // Copy permanently into documents directory so OS cache cleaner never removes it
      final appDir = await getApplicationDocumentsDirectory();
      final scansDir = Directory('${appDir.path}/scans');
      if (!scansDir.existsSync()) scansDir.createSync(recursive: true);
      final filename = 'scan_${DateTime.now().millisecondsSinceEpoch}.jpg';
      final permanentFile = File('${scansDir.path}/$filename');
      final bytes = await picked.readAsBytes();
      await permanentFile.writeAsBytes(bytes);

      final size = await permanentFile.length();
      if (size > AppConstants.maxImageSizeBytes) {
        setState(() => _error = 'Image is too large. Maximum size is 10 MB.');
        return;
      }
      setState(() { _imageFile = permanentFile; _step = _ScannerStep.preview; _error = null; });
    } catch (_) {
      setState(() => _error = 'Unable to access the image. Please try again.');
    }
  }

  Future<void> _analyze() async {
    if (_imageFile == null) return;
    setState(() { _step = _ScannerStep.analyzing; _error = null; });
    _analysisMessage = AppLocalizations.of(context).analyzing;
    _runAnalysisMessages(context);
    try {
      String? cropHint;
      try {
        final fid = widget.fieldId;
        if (fid != null && fid.isNotEmpty) {
          final fields = ref.read(dashboardFieldsProvider).value;
          if (fields != null) {
            final match = fields.where((f) => f.id == fid).firstOrNull;
            if (match != null && match.cropType.isNotEmpty) {
              cropHint = match.cropType;
            }
          }
          if (cropHint == null) {
            final repo = FieldsRepository(Supabase.instance.client);
            final field = await repo.getField(fid);
            cropHint = field.cropType;
          }
        }
      } catch (_) {}

      final result = await _detectionService.analyzeImage(_imageFile!, cropHint: cropHint);
      String? savedScanId;
      String? uploadedUrl;
      ScanModel? savedScan;
      try {
        final scanRepo = ScanRepository(Supabase.instance.client);
        final fid = widget.fieldId ?? '';
        uploadedUrl = await scanRepo.uploadScanImage(
          _imageFile!,
          fid.isNotEmpty ? fid : 'direct_scans',
        );
        savedScan = await scanRepo.saveScan(
          fieldId: fid.isEmpty ? null : fid,
          result: result,
          imageUrl: uploadedUrl ?? _imageFile!.path,
        );
        savedScanId = savedScan.id;
      } catch (saveErr) {
        // Save/upload failed — continue to show result anyway
      } finally {
        ref.invalidate(dashboardFieldsProvider);
        ref.invalidate(dashboardScansProvider);
        ref.invalidate(scanHistoryProvider);
      }
      final finalResult = WeedDetectionResult(
        imagePath: _imageFile!.path,
        imageUrl: uploadedUrl ?? _imageFile!.path,
        detections: result.detections,
        weedCount: result.weedCount,
        averageConfidence: result.averageConfidence,
        severity: result.severity,
        infestationScore: result.infestationScore,
        zones: (savedScan != null && savedScan.zones.isNotEmpty) ? savedScan.zones : result.zones,
        priorityZone: savedScan?.priorityZone ?? result.priorityZone,
        analyzedAt: result.analyzedAt,
        isMockDetection: result.isMockDetection,
      );
      if (mounted) {
        context.push('/detection-result', extra: {
          'result': finalResult,
          'fieldId': widget.fieldId ?? '',
          'scanId': savedScanId ?? '',
        });
        setState(() { _step = _ScannerStep.select; _imageFile = null; });
      }
    } on AnalysisException catch (e) {
      if (mounted) {
        setState(() {
          _step = _ScannerStep.preview;
          _error = e.message;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _step = _ScannerStep.preview;
          _error = 'Analysis failed. Please check your connection and try again.';
        });
      }
    }
  }

  void _runAnalysisMessages(BuildContext context) async {
    final msgs = [
      AppLocalizations.of(context).analyzing,
      AppLocalizations.of(context).get('loading'),
      AppLocalizations.of(context).get('analyzing'),
      AppLocalizations.of(context).get('analyzing'),
    ];
    for (int i = 0; i < msgs.length; i++) {
      await Future.delayed(const Duration(milliseconds: 900));
      if (mounted && _step == _ScannerStep.analyzing) {
        setState(() => _analysisMessage = msgs[i]);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      // No AppBar at all
      body: SafeArea(
        child: Column(
          children: [
            const OfflineBanner(),
            Expanded(
              child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 220),
          child: switch (_step) {
            _ScannerStep.select => _SelectStep(
                onCamera: () => _pickImage(ImageSource.camera),
                onGallery: () => _pickImage(ImageSource.gallery),
                onBack: () => context.pop(),
                error: _error),
            _ScannerStep.preview => _PreviewStep(
                imageFile: _imageFile!,
                onRetake: () => setState(() { _step = _ScannerStep.select; _imageFile = null; }),
                onAnalyze: _analyze,
                error: _error),
            _ScannerStep.analyzing => _AnalyzingStep(message: _analysisMessage),
          },
        ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─── SELECT STEP ─────────────────────────────────────────────────────────────
class _SelectStep extends StatelessWidget {
  final VoidCallback onCamera, onGallery, onBack;
  final String? error;
  const _SelectStep({required this.onCamera, required this.onGallery, required this.onBack, this.error});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final lang = l10n.locale.languageCode;
    final heroTitle = lang == 'kn'
        ? 'ಹೊಲದ ಚಿತ್ರವನ್ನು ಸೆರೆಹಿಡಿಯಿರಿ'
        : (lang == 'hi' ? 'खेत की तस्वीर लें' : 'Capture field image');
    final heroDesc = lang == 'kn'
        ? 'ಬೆಳೆ ಪ್ರದೇಶದ ಸ್ಪಷ್ಟ ಮತ್ತು ಬೆಳಕಿರುವ ಫೋಟೋ ತೆಗೆಯಿರಿ. ಗುರಿ ಪ್ರದೇಶ ಸಂಪೂರ್ಣವಾಗಿ ಕಾಣುವಂತೆ ನೋಡಿಕೊಳ್ಳಿ.'
        : (lang == 'hi'
            ? 'फसल क्षेत्र की स्पष्ट और अच्छी रोशनी वाली तस्वीर लें। सुनिश्चित करें कि पूरा क्षेत्र दिखे।'
            : 'Take a clear, well-lit photograph of the crop area. Ensure the image covers the target zone adequately.');
    final cameraSub = lang == 'kn'
        ? 'ಹೊಸ ಫೋಟೋ ತೆಗೆಯಿರಿ'
        : (lang == 'hi' ? 'नई तस्वीर खींचें' : 'Capture a new photograph');
    final gallerySub = lang == 'kn'
        ? 'ಇರುವ ಫೋಟೋಗಳಿಂದ ಆರಿಸಿ'
        : (lang == 'hi' ? 'मौजूदा तस्वीरों में से चुनें' : 'Choose from existing photos');
    final tipText = lang == 'kn'
        ? 'ಗುರುತಿಸುವಿಕೆಯ ನಿಖರತೆ ಚಿತ್ರದ ಗುಣಮಟ್ಟವನ್ನು ಅವಲಂಬಿಸಿರುತ್ತದೆ. ನೆರಳುಗಳನ್ನು ತಪ್ಪಿಸಿ ಮತ್ತು ಪ್ರತಿ ಬಾರಿ ಒಂದೇ ಕೋನದಿಂದ ಫೋಟೋ ತೆಗೆಯಿರಿ.'
        : (lang == 'hi'
            ? 'पहचान की सटीकता तस्वीर की गुणवत्ता पर निर्भर करती है। छाया से बचें और हर बार एक ही कोण से फोटो लें।'
            : 'Detection accuracy depends on image quality. Avoid shadows across the frame. Capture from a consistent angle for reliable comparison between scans.');

    return Column(
      children: [
        if (error != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.errorContainer,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(error!, style: const TextStyle(color: AppColors.error, fontSize: 13)),
            ),
          ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(0, 0, 0, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // ── Top Bar ──
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 6, 16, 4),
                  child: Row(
                    children: [
                      IconButton(
                        icon: const Icon(Icons.arrow_back_rounded, color: Color(0xFF1B4332)),
                        onPressed: onBack,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        l10n.scanField,
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF1B4332),
                        ),
                      ),
                    ],
                  ),
                ),

                // ── Hero Banner ──
                Container(
                  padding: const EdgeInsets.fromLTRB(20, 12, 0, 0),
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFFF6FBF7), Color(0xFFE1F3E4)],
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        flex: 6,
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 18),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                heroTitle,
                                style: const TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFF163828),
                                  height: 1.2,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                heroDesc,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  color: Color(0xFF335C44),
                                  height: 1.4,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      Expanded(
                        flex: 5,
                        child: Align(
                          alignment: Alignment.bottomRight,
                          child: Image.asset(
                            'assets/images/scanner_phone_illus.png',
                            height: 155,
                            fit: BoxFit.contain,
                            alignment: Alignment.bottomRight,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 18),

                // ── Camera Card ──
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Material(
                    color: const Color(0xFFF4FBF5),
                    borderRadius: BorderRadius.circular(18),
                    child: InkWell(
                      onTap: onCamera,
                      borderRadius: BorderRadius.circular(18),
                      child: Container(
                        padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: const Color(0xFFCDE7D0)),
                        ),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: const Color(0xFFDDF3E0),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Icon(
                                Icons.camera_alt_outlined,
                                color: Color(0xFF1B5E20),
                                size: 26,
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    l10n.takePhoto,
                                    style: const TextStyle(
                                      fontSize: 15.5,
                                      fontWeight: FontWeight.w800,
                                      color: Color(0xFF1B4332),
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    cameraSub,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: Color(0xFF456654),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Image.asset(
                              'assets/images/scanner_camera_illus.png',
                              width: 84,
                              height: 68,
                              fit: BoxFit.contain,
                            ),
                            const SizedBox(width: 4),
                            const Icon(Icons.chevron_right_rounded, color: Color(0xFF1B5E20)),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 14),

                // ── Gallery Card ──
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Material(
                    color: const Color(0xFFF5F9FD),
                    borderRadius: BorderRadius.circular(18),
                    child: InkWell(
                      onTap: onGallery,
                      borderRadius: BorderRadius.circular(18),
                      child: Container(
                        padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: const Color(0xFFD5E4F3)),
                        ),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: const Color(0xFFE3EFFA),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Icon(
                                Icons.photo_library_outlined,
                                color: Color(0xFF1E5F74),
                                size: 26,
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    l10n.chooseGallery,
                                    style: const TextStyle(
                                      fontSize: 15.5,
                                      fontWeight: FontWeight.w800,
                                      color: Color(0xFF1B4332),
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    gallerySub,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: Color(0xFF456654),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Image.asset(
                              'assets/images/scanner_gallery_illus.png',
                              width: 84,
                              height: 68,
                              fit: BoxFit.contain,
                            ),
                            const SizedBox(width: 4),
                            const Icon(Icons.chevron_right_rounded, color: Color(0xFF1E5F74)),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 18),

                // ── Tip Banner ──
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEBF6EC),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFFCDE7D0)),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 28,
                          height: 28,
                          decoration: const BoxDecoration(
                            color: Color(0xFF1B5E20),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.info_outline_rounded, color: Colors.white, size: 17),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            tipText,
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: Color(0xFF284D38),
                              height: 1.4,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

// ─── PREVIEW STEP ────────────────────────────────────────────────────────────
class _PreviewStep extends StatelessWidget {
  final File imageFile;
  final VoidCallback onRetake, onAnalyze;
  final String? error;
  const _PreviewStep({required this.imageFile, required this.onRetake, required this.onAnalyze, this.error});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(
          child: Container(
            color: const Color(0xFF0D1B12),
            child: Center(
              child: Image.file(
                imageFile,
                fit: BoxFit.contain,
                width: double.infinity,
                errorBuilder: (_, __, ___) => const Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.photo_library_outlined, size: 56, color: Colors.white54),
                      SizedBox(height: 10),
                      Text('Image Selected', style: TextStyle(color: Colors.white70, fontSize: 14)),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        Container(
          color: Colors.white,
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          child: Column(children: [
            if (error != null) ...[
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(color: AppColors.errorContainer, borderRadius: BorderRadius.circular(8)),
                child: Text(error!, style: const TextStyle(color: AppColors.error, fontSize: 13))),
              const SizedBox(height: 12),
            ],
            Row(children: [
              Expanded(child: OutlinedButton.icon(
                  onPressed: onRetake, icon: const Icon(Icons.refresh_outlined), label: Text(AppLocalizations.of(context).get('retry')))),
              const SizedBox(width: 12),
              Expanded(child: ElevatedButton.icon(
                  onPressed: onAnalyze, icon: const Icon(Icons.search_outlined), label: Text(AppLocalizations.of(context).analyzing.replaceAll('…','')))),
            ]),
          ]),
        ),
      ],
    );
  }
}

// ─── ANALYZING STEP ──────────────────────────────────────────────────────────
class _AnalyzingStep extends StatefulWidget {
  final String message;
  const _AnalyzingStep({required this.message});
  @override
  State<_AnalyzingStep> createState() => _AnalyzingStepState();
}

class _AnalyzingStepState extends State<_AnalyzingStep> with TickerProviderStateMixin {
  late AnimationController _ctrl;
  late AnimationController _radarCtrl;
  late Animation<double> _pulse;
  late Animation<double> _beamPos;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))..repeat(reverse: true);
    _radarCtrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 2200))..repeat();
    _pulse = Tween<double>(begin: 0.92, end: 1.08).animate(CurvedAnimation(parent: _ctrl, curve: Curves.easeInOut));
    _beamPos = Tween<double>(begin: 0.0, end: 1.0).animate(CurvedAnimation(parent: _ctrl, curve: Curves.easeInOutSine));
  }

  @override
  void dispose() {
    _ctrl.dispose();
    _radarCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Theme.of(context).scaffoldBackgroundColor,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Premium High-Tech Scan Reticle
              SizedBox(
                width: 140,
                height: 140,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    // Outer rotating radar glow
                    RotationTransition(
                      turns: _radarCtrl,
                      child: Container(
                        width: 136,
                        height: 136,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: const Color(0xFF2D6A4F).withOpacity(0.25),
                            width: 2,
                            strokeAlign: BorderSide.strokeAlignOutside,
                          ),
                          gradient: SweepGradient(
                            colors: [
                              Colors.transparent,
                              const Color(0xFF52B788).withOpacity(0.0),
                              const Color(0xFF52B788).withOpacity(0.35),
                            ],
                          ),
                        ),
                      ),
                    ),
                    // Inner pulsing container
                    ScaleTransition(
                      scale: _pulse,
                      child: Container(
                        width: 96,
                        height: 96,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: const RadialGradient(
                            colors: [Color(0xFFE8F5E9), Color(0xFFD8F3DC)],
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFF2D6A4F).withOpacity(0.25),
                              blurRadius: 24,
                              spreadRadius: 6,
                            ),
                          ],
                        ),
                        child: const Icon(Icons.biotech_rounded, size: 48, color: Color(0xFF2D6A4F)),
                      ),
                    ),
                    // Laser scanning horizontal bar
                    AnimatedBuilder(
                      animation: _beamPos,
                      builder: (context, _) {
                        return Positioned(
                          top: 20 + _beamPos.value * 100,
                          left: 20,
                          right: 20,
                          child: Container(
                            height: 2.5,
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [
                                  Colors.transparent,
                                  Color(0xFF52B788),
                                  Color(0xFF2D6A4F),
                                  Color(0xFF52B788),
                                  Colors.transparent,
                                ],
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(0xFF52B788).withOpacity(0.8),
                                  blurRadius: 6,
                                  spreadRadius: 1.5,
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 36),
              // Glowing smooth progress bar
              Container(
                width: 220,
                height: 6,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(3),
                  color: const Color(0xFFD8F3DC),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(3),
                  child: const LinearProgressIndicator(
                    color: Color(0xFF2D6A4F),
                    backgroundColor: Color(0xFFD8F3DC),
                    minHeight: 6,
                  ),
                ),
              ),
              const SizedBox(height: 28),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 350),
                transitionBuilder: (child, anim) => FadeTransition(
                  opacity: anim,
                  child: SlideTransition(
                    position: Tween<Offset>(begin: const Offset(0, 0.25), end: Offset.zero).animate(anim),
                    child: child,
                  ),
                ),
                child: Text(
                  widget.message.isEmpty ? AppLocalizations.of(context).analyzing : widget.message,
                  key: ValueKey(widget.message),
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF1B4332),
                    letterSpacing: -0.2,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFFE8F5E9),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.auto_awesome, size: 13, color: Color(0xFF2D6A4F)),
                    SizedBox(width: 5),
                    Text(
                      'AI Vision Neural Analysis Active',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF2D6A4F),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
