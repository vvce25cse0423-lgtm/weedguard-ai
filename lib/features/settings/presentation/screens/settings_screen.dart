import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/providers/app_providers.dart';
import '../../../../core/l10n/app_localizations.dart';
import '../../../../shared/widgets/app_usage_manual_dialog.dart';
import '../../../../shared/widgets/rate_app_dialog.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  Future<void> _signOut(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.signOutConfirm),
        content: Text(l10n.signOutMsg),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(l10n.cancel)),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            child: Text(l10n.signOut),
          ),
        ],
      ),
    );
    if (confirm == true) {
      await Supabase.instance.client.auth.signOut();
      if (context.mounted) context.go('/login');
    }
  }

  Future<void> _deleteAccount(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.deleteAccount, style: const TextStyle(color: AppColors.error, fontWeight: FontWeight.bold)),
        content: Text(l10n.deleteAccountConfirm),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(l10n.cancel)),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            child: Text(l10n.deleteAccount, style: const TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
    if (confirm == true) {
      try {
        final client = Supabase.instance.client;
        final uid = client.auth.currentUser?.id;
        if (uid != null) {
          try {
            await client.from('scans').delete().eq('user_id', uid);
          } catch (_) {}
          try {
            await client.from('fields').delete().eq('user_id', uid);
          } catch (_) {}
          try {
            await client.from('profiles').delete().eq('id', uid);
          } catch (_) {}
        }
        await client.auth.signOut();
      } catch (_) {}
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.accountDeleted)),
        );
        context.go('/login');
      }
    }
  }

  void _showLanguagePicker(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final currentLocale = ref.read(localeProvider);
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40, height: 4,
                decoration: BoxDecoration(color: Colors.grey[300], borderRadius: BorderRadius.circular(2)),
              ),
            ),
            const SizedBox(height: 16),
            Text(l10n.selectLanguage,
                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            const SizedBox(height: 12),
            _LangOption(
              code: 'en', label: 'English', sublabel: 'English',
              selected: currentLocale.languageCode == 'en',
              onTap: () { ref.read(localeProvider.notifier).setLocale(const Locale('en')); Navigator.pop(ctx); },
            ),
            const Divider(height: 1),
            _LangOption(
              code: 'kn', label: 'ಕನ್ನಡ', sublabel: 'Kannada',
              selected: currentLocale.languageCode == 'kn',
              onTap: () { ref.read(localeProvider.notifier).setLocale(const Locale('kn')); Navigator.pop(ctx); },
            ),
            const Divider(height: 1),
            _LangOption(
              code: 'hi', label: 'हिंदी', sublabel: 'Hindi',
              selected: currentLocale.languageCode == 'hi',
              onTap: () { ref.read(localeProvider.notifier).setLocale(const Locale('hi')); Navigator.pop(ctx); },
            ),
          ],
        ),
      ),
    );
  }

  void _showNotificationsDialog(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.notifications),
        content: const _NotificationSettings(),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(l10n.done)),
        ],
      ),
    );
  }

  void _showUnitsDialog(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final currentUnits = ref.read(unitsProvider);
    showDialog(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text(l10n.units),
        children: [
          SimpleDialogOption(
            onPressed: () {
              ref.read(unitsProvider.notifier).setUnits('metric');
              Navigator.pop(ctx);
            },
            child: Row(children: [
              if (currentUnits != 'imperial')
                const Icon(Icons.check, color: Color(0xFF2E7D32), size: 18)
              else
                const SizedBox(width: 18),
              const SizedBox(width: 8),
              const Text('Metric (Kg, acre, Km)'),
            ]),
          ),
          SimpleDialogOption(
            onPressed: () {
              ref.read(unitsProvider.notifier).setUnits('imperial');
              Navigator.pop(ctx);
            },
            child: Row(children: [
              if (currentUnits == 'imperial')
                const Icon(Icons.check, color: Color(0xFF2E7D32), size: 18)
              else
                const SizedBox(width: 18),
              const SizedBox(width: 8),
              const Text('Imperial (lb, ha, mi)'),
            ]),
          ),
        ],
      ),
    );
  }

  void _showPrivacyPolicy(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final lang = l10n.locale.languageCode;
    final policyText = lang == 'kn'
        ? 'ವೀಡ್‌ಗಾರ್ಡ್ AI ಕಳೆ ಗುರುತಿಸುವಿಕೆ, ಹವಾಮಾನ ಮತ್ತು ಸಿಂಪರಣಾ ಎಚ್ಚರಿಕೆಗಳನ್ನು ನೀಡಲು ಮಾತ್ರ ಹೊಲದ ಚಿತ್ರಗಳು ಮತ್ತು ಸ್ಥಳದ ಮಾಹಿತಿಯನ್ನು ಬಳಸುತ್ತದೆ.\n\n'
            'ನಿಮ್ಮ ಡೇಟಾವನ್ನು ಸುರಕ್ಷಿತವಾಗಿ ಸಂಗ್ರಹಿಸಲಾಗುತ್ತದೆ ಮತ್ತು ಯಾವುದೇ ಮೂರನೇ ವ್ಯಕ್ತಿಗಳೊಂದಿಗೆ ಹಂಚಿಕೊಳ್ಳಲಾಗುವುದಿಲ್ಲ.\n\n'
            'ನೀವು ಯಾವುದೇ ಸಮಯದಲ್ಲಿ ಈ ಸೆಟ್ಟಿಂಗ್‌ಗಳ ಪರದೆಯಿಂದ ನಿಮ್ಮ ಖಾತೆ ಮತ್ತು ಅದಕ್ಕೆ ಸಂಬಂಧಿಸಿದ ಎಲ್ಲಾ ಡೇಟಾವನ್ನು ಅಳಿಸಬಹುದು.'
        : (lang == 'hi'
            ? 'वीडगार्ड AI केवल खरपतवार पहचान, मौसम और छिड़काव अलर्ट प्रदान करने के लिए खेत की तस्वीरों और स्थान डेटा का उपयोग करता है।\n\n'
                'आपका डेटा सुरक्षित रूप से संग्रहीत किया जाता है और किसी तीसरे पक्ष के साथ साझा नहीं किया जाता है।\n\n'
                'आप किसी भी समय इस सेटिंग्स स्क्रीन से अपना खाता और सभी संबंधित डेटा हटा सकते हैं।'
            : 'WeedGuard AI collects field images and location data solely to provide weed detection, weather-based spray alerts, and agronomy guidance.\n\n'
                'Your data is stored securely and never shared with third parties.\n\n'
                'Images and voice queries are processed only to deliver accurate crop and weed recommendations.\n\n'
                'You may delete your account and all associated data at any time from this settings screen.');
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.privacyPolicy),
        content: SingleChildScrollView(
          child: Text(
            policyText,
            style: const TextStyle(fontSize: 13, height: 1.6),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(l10n.done)),
        ],
      ),
    );
  }


  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final locale = ref.watch(localeProvider);
    final units = ref.watch(unitsProvider);
    final topPad = MediaQuery.of(context).padding.top;

    final langLabel = locale.languageCode == 'kn'
        ? 'ಕನ್ನಡ'
        : locale.languageCode == 'hi'
            ? 'हिंदी'
            : 'English';

    final unitsLabel = units == 'imperial'
        ? '${l10n.imperial} (lb, ha, mi)'
        : '${l10n.metric} (Kg, acre, Km)';

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          // ── Header ──────────────────────────────────────────────────
          Stack(
            children: [
              SizedBox(
                width: double.infinity,
                height: 118 + topPad,
                child: Image.asset(
                  'assets/images/fields_hero_photo.png',
                  fit: BoxFit.cover,
                  alignment: Alignment.topCenter,
                ),
              ),
              Positioned.fill(
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        const Color(0xFFF6FBF7).withValues(alpha: 0.78),
                        const Color(0xFFF6FBF7).withValues(alpha: 0.68),
                        Theme.of(context).scaffoldBackgroundColor,
                      ],
                      stops: const [0.0, 0.55, 1.0],
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 20,
                right: 20,
                top: topPad + 16,
                child: Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: const BoxDecoration(
                        color: Color(0xFFD9ECDD),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.settings_rounded,
                        color: Color(0xFF1B4332),
                        size: 26,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l10n.settings,
                            style: const TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF102A1C),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            locale.languageCode == 'kn'
                                ? 'ನಿಮ್ಮ ಖಾತೆ ಮತ್ತು ಆದ್ಯತೆಗಳನ್ನು ನಿರ್ವಹಿಸಿ'
                                : (locale.languageCode == 'hi'
                                    ? 'अपना खाता और प्राथमिकताएं प्रबंधित करें'
                                    : 'Manage your account and preferences'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: Color(0xFF3E5947),
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          // ── Account ─────────────────────────────────────────────────
          _Section(title: l10n.account, icon: Icons.person_outline_rounded, items: [
            _Tile(
              icon: Icons.person_outline_rounded,
              label: l10n.profile,
              onTap: () => context.push('/profile'),
            ),
          ]),

          // ── Application ─────────────────────────────────────────────
          _Section(title: l10n.application, icon: Icons.tune_rounded, items: [
            _Tile(
              icon: Icons.notifications_outlined,
              label: l10n.notifications,
              onTap: () => _showNotificationsDialog(context),
            ),
            _Tile(
              icon: Icons.language_outlined,
              label: l10n.language,
              trailing: Text(langLabel,
                  style: TextStyle(fontSize: 14, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5))),
              onTap: () => _showLanguagePicker(context, ref),
            ),
            _Tile(
              icon: Icons.straighten_outlined,
              label: l10n.units,
              trailing: Text(unitsLabel,
                  style: TextStyle(fontSize: 14, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5))),
              onTap: () => _showUnitsDialog(context, ref),
            ),
          ]),

          // ── About ───────────────────────────────────────────────────
          _Section(title: l10n.about, icon: Icons.info_outline_rounded, items: [
            _Tile(
              icon: Icons.menu_book_rounded,
              label: l10n.get('app_usage_manual'),
              onTap: () => AppUsageManualDialog.show(context),
            ),
            _Tile(
              icon: Icons.star_rate_rounded,
              label: l10n.get('rate_our_app'),
              trailing: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF8E1),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFFFE082)),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.star_rounded, color: Color(0xFFFFB300), size: 16),
                    SizedBox(width: 3),
                    Text('5.0', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFFE65100))),
                  ],
                ),
              ),
              onTap: () => RateAppDialog.show(context),
            ),
            _Tile(
              icon: Icons.privacy_tip_outlined,
              label: l10n.privacyPolicy,
              onTap: () => _showPrivacyPolicy(context),
            ),
            _Tile(
              icon: Icons.info_outline_rounded,
              label: l10n.appVersion,
              trailing: Text(AppConstants.appVersion,
                  style: TextStyle(fontSize: 14, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5))),
              onTap: null,
            ),
          ]),

          // ── Sign out & Delete Account ──────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
            child: SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () => _signOut(context, ref),
                icon: const Icon(Icons.logout_rounded, color: AppColors.error, size: 20),
                label: Text(l10n.signOut,
                    style: const TextStyle(color: AppColors.error, fontWeight: FontWeight.w600, fontSize: 15)),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  backgroundColor: const Color(0xFFFFF0EE),
                  side: const BorderSide(color: AppColors.error, width: 1.2),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () => _deleteAccount(context, ref),
                icon: const Icon(Icons.delete_forever_rounded, color: AppColors.error, size: 20),
                label: Text(l10n.deleteAccount,
                    style: const TextStyle(color: AppColors.error, fontWeight: FontWeight.w600, fontSize: 15)),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  backgroundColor: const Color(0xFFFFF5F4),
                  side: BorderSide(color: AppColors.error.withValues(alpha: 0.45), width: 1.2),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
              ),
            ),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}

// ── Language Option ───────────────────────────────────────────────────────────
class _LangOption extends StatelessWidget {
  final String code, label, sublabel;
  final bool selected;
  final VoidCallback onTap;
  const _LangOption({required this.code, required this.label, required this.sublabel, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
        child: Row(children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: selected ? const Color(0xFF1B4332) : const Color(0xFFE8F5E9),
              shape: BoxShape.circle,
            ),
            child: Center(
              child: Text(
                code.toUpperCase(),
                style: TextStyle(
                  color: selected ? Colors.white : const Color(0xFF1B4332),
                  fontWeight: FontWeight.w800,
                  fontSize: 13,
                ),
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
            Text(sublabel, style: TextStyle(fontSize: 12, color: Colors.grey[600])),
          ])),
          if (selected) const Icon(Icons.check_circle, color: Color(0xFF2E7D32), size: 22),
        ]),
      ),
    );
  }
}

// ── Notification Settings ─────────────────────────────────────────────────────
class _NotificationSettings extends StatefulWidget {
  const _NotificationSettings();
  @override
  State<_NotificationSettings> createState() => _NotificationSettingsState();
}

class _NotificationSettingsState extends State<_NotificationSettings> {
  bool scanAlerts = true;
  bool weeklyReport = false;
  bool weatherAlerts = true;

  @override
  Widget build(BuildContext context) {
    return Column(mainAxisSize: MainAxisSize.min, children: [
      SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Scan Alerts'), value: scanAlerts, onChanged: (v) => setState(() => scanAlerts = v)),
      SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Weekly Report'), value: weeklyReport, onChanged: (v) => setState(() => weeklyReport = v)),
      SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Weather Alerts'), value: weatherAlerts, onChanged: (v) => setState(() => weatherAlerts = v)),
    ]);
  }
}

// ── Section ───────────────────────────────────────────────────────────────────
class _Section extends StatelessWidget {
  final IconData icon;
  final String title;
  final List<Widget> items;
  const _Section({required this.icon, required this.title, required this.items});

  @override
  Widget build(BuildContext context) {
    final cardBg = Theme.of(context).brightness == Brightness.dark
        ? const Color(0xFF1E1E1E)
        : Colors.white;
    final borderColor = Theme.of(context).brightness == Brightness.dark
        ? const Color(0xFF2C2C2C)
        : const Color(0xFFE8EFE8);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 8, top: 14),
          child: Row(children: [
            Icon(icon, size: 16, color: const Color(0xFF6B8F71)),
            const SizedBox(width: 6),
            Text(title, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF6B8F71), letterSpacing: 0.3)),
            const SizedBox(width: 8),
            const Expanded(child: Divider(color: Color(0xFFCFDFCF), thickness: 1)),
          ]),
        ),
        Container(
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: borderColor),
            boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 6, offset: const Offset(0, 2))],
          ),
          child: Column(children: [
            for (int i = 0; i < items.length; i++) ...[
              items[i],
              if (i < items.length - 1) Divider(indent: 56, endIndent: 0, height: 0, thickness: 0.8, color: borderColor),
            ],
          ]),
        ),
      ]),
    );
  }
}


// ── Tile ──────────────────────────────────────────────────────────────────────
class _Tile extends StatelessWidget {
  final IconData icon;
  final String label;
  final Widget? trailing;
  final VoidCallback? onTap;
  const _Tile({required this.icon, required this.label, this.trailing, this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        child: Row(children: [
          Container(
            width: 36, height: 36,
            decoration: BoxDecoration(color: const Color(0xFFE8F5E9), borderRadius: BorderRadius.circular(10)),
            child: Icon(icon, color: const Color(0xFF2D6A4F), size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(child: Text(label, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500))),
          if (trailing != null) trailing!,
          if (onTap != null) ...[
            const SizedBox(width: 6),
            const Icon(Icons.chevron_right_rounded, color: Color(0xFFBDBDBD), size: 20),
          ],
        ]),
      ),
    );
  }
}
