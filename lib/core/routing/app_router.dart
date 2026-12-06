import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../l10n/app_localizations.dart';

import '../../features/splash/presentation/screens/splash_screen.dart';
import '../../features/auth/presentation/screens/login_screen.dart';
import '../../features/auth/presentation/screens/signup_screen.dart';
import '../../features/auth/presentation/screens/forgot_password_screen.dart';
import '../../features/dashboard/presentation/screens/dashboard_screen.dart';
import '../../features/fields/presentation/screens/fields_list_screen.dart';
import '../../features/fields/presentation/screens/field_detail_screen.dart';
import '../../features/fields/presentation/screens/create_field_screen.dart';
import '../../features/scanner/presentation/screens/scanner_screen.dart';
import '../../features/detection/presentation/screens/detection_result_screen.dart';
import '../../features/history/presentation/screens/scan_history_screen.dart';
import '../../features/comparison/presentation/screens/scan_comparison_screen.dart';
import '../../features/settings/presentation/screens/settings_screen.dart';
import '../../features/profile/presentation/screens/profile_screen.dart';
import '../../features/dashboard/presentation/screens/weather_screen.dart';
import '../../features/chat/presentation/screens/ask_weedguard_chat_screen.dart';
import '../../shared/models/detection_result_model.dart';

final routerProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: '/splash',
    routes: [
      GoRoute(path: '/splash', builder: (_, __) => const SplashScreen()),
      GoRoute(path: '/login', builder: (_, __) => const LoginScreen()),
      GoRoute(path: '/signup', builder: (_, __) => const SignupScreen()),
      GoRoute(path: '/forgot-password', builder: (_, __) => const ForgotPasswordScreen()),
      ShellRoute(
        builder: (context, state, child) => MainShell(child: child),
        routes: [
          GoRoute(path: '/', builder: (_, __) => const DashboardScreen()),
          GoRoute(path: '/fields', builder: (_, __) => const FieldsListScreen()),
          GoRoute(path: '/fields/new', builder: (_, __) => const CreateFieldScreen()),
          GoRoute(
            path: '/fields/:id',
            builder: (_, state) => FieldDetailScreen(fieldId: state.pathParameters['id']!),
          ),
          GoRoute(
            path: '/fields/:id/edit',
            builder: (_, state) => CreateFieldScreen(fieldId: state.pathParameters['id']),
          ),
          GoRoute(
            path: '/scanner',
            builder: (_, state) {
              final fieldId = state.uri.queryParameters['fieldId'];
              return ScannerScreen(fieldId: fieldId);
            },
          ),
          GoRoute(
            path: '/detection-result',
            builder: (_, state) {
              final extra = state.extra as Map<String, dynamic>;
              return DetectionResultScreen(
                result: extra['result'] as WeedDetectionResult,
                fieldId: (extra['fieldId'] as String?) ?? '',
                scanId: extra['scanId'] as String?,
              );
            },
          ),
          GoRoute(path: '/history', builder: (_, __) => const ScanHistoryScreen()),
          GoRoute(
            path: '/comparison',
            builder: (_, state) {
              final extra = state.extra as Map<String, dynamic>?;
              return ScanComparisonScreen(
                previousScanId: extra?['previousScanId'] as String?,
                currentScanId: extra?['currentScanId'] as String?,
              );
            },
          ),
          GoRoute(path: '/settings', builder: (_, __) => const SettingsScreen()),
          GoRoute(path: '/profile', builder: (_, __) => const ProfileScreen()),
          GoRoute(
            path: '/weather',
            builder: (_, state) => WeatherScreen(
              initialData: state.extra as Map<String, dynamic>?,
            ),
          ),
          GoRoute(
            path: '/chat',
            builder: (_, state) => AskWeedGuardChatScreen(
              initialQuery: state.extra as String?,
            ),
          ),
        ],
      ),
    ],
  );
});

class MainShell extends StatefulWidget {
  final Widget child;
  const MainShell({super.key, required this.child});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _indexFromLocation(String location) {
    if (location.startsWith('/fields')) return 1;
    if (location.startsWith('/history')) return 2;
    if (location.startsWith('/settings')) return 3;
    return 0;
  }

  @override
  Widget build(BuildContext context) {
    final location = GoRouterState.of(context).uri.toString();
    final currentIndex = _indexFromLocation(location);
    final isFullscreen = location == '/fields/new' ||
        location.endsWith('/edit') ||
        location.startsWith('/scanner') ||
        location.startsWith('/detection-result') ||
        location.startsWith('/comparison') ||
        location.startsWith('/chat');

    final bottom = MediaQuery.of(context).padding.bottom;

    return Scaffold(
      body: widget.child,
      bottomNavigationBar: isFullscreen
          ? null
          : Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(28),
            topRight: Radius.circular(28),
          ),
          boxShadow: [
            BoxShadow(
                color: Colors.black.withOpacity(0.08),
                blurRadius: 20,
                offset: const Offset(0, -4))
          ],
        ),
        child: ClipRRect(
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(28),
            topRight: Radius.circular(28),
          ),
          child: Stack(
            children: [
              // Decorative leaves
              const Positioned(
                left: -8,
                bottom: -8,
                child: Icon(Icons.eco_rounded,
                    size: 55, color: Color(0xFFD8F3DC)),
              ),
              const Positioned(
                right: -8,
                bottom: -8,
                child: Icon(Icons.eco_rounded,
                    size: 55, color: Color(0xFFD8F3DC)),
              ),
              Padding(
                padding: EdgeInsets.only(top: 6, bottom: bottom + 4),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _NavItem(
                      icon: Icons.grid_view_rounded,
                      iconAsset: 'assets/images/nav_dashboard.png',
                      label: AppLocalizations.of(context).navDashboard,
                      isActive: currentIndex == 0,
                      onTap: () {
                        context.go('/');
                      },
                    ),
                    _NavItem(
                      icon: Icons.grass_rounded,
                      iconAsset: 'assets/images/nav_fields.png',
                      label: AppLocalizations.of(context).navFields,
                      isActive: currentIndex == 1,
                      onTap: () {
                        context.go('/fields');
                      },
                    ),
                    _NavItem(
                      icon: Icons.history_rounded,
                      iconAsset: 'assets/images/nav_history.png',
                      label: AppLocalizations.of(context).navHistory,
                      isActive: currentIndex == 2,
                      onTap: () {
                        context.go('/history');
                      },
                    ),
                    _NavItem(
                      icon: Icons.settings_outlined,
                      iconAsset: 'assets/images/nav_settings.png',
                      label: AppLocalizations.of(context).navSettings,
                      isActive: currentIndex == 3,
                      onTap: () {
                        context.go('/settings');
                      },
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

class _NavItem extends StatelessWidget {
  final IconData icon;
  final String? iconAsset;
  final String label;
  final bool isActive;
  final VoidCallback onTap;
  const _NavItem(
      {required this.icon,
      this.iconAsset,
      required this.label,
      required this.isActive,
      required this.onTap});

  @override
  Widget build(BuildContext context) {
    final iconColor = isActive
        ? const Color(0xFF1B4332)
        : const Color(0xFF6B8F71);
    final iconSize = isActive ? 24.0 : 22.0;

    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 240),
              curve: Curves.easeOutCubic,
              width: 48,
              height: 44,
              decoration: BoxDecoration(
                color: isActive ? const Color(0xFFD8F3DC) : Colors.transparent,
                borderRadius: BorderRadius.circular(16),
                boxShadow: isActive
                    ? [
                        BoxShadow(
                          color: const Color(0xFF2D6A4F).withOpacity(0.12),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ]
                    : null,
              ),
              child: Center(
                child: iconAsset != null
                    ? Image.asset(
                        iconAsset!,
                        width: iconSize,
                        height: iconSize,
                        color: iconColor,
                        fit: BoxFit.contain,
                        filterQuality: FilterQuality.high,
                        isAntiAlias: true,
                      )
                    : Icon(
                        icon,
                        color: iconColor,
                        size: iconSize,
                      ),
              ),
            ),
            const SizedBox(height: 3),
            AnimatedDefaultTextStyle(
              duration: const Duration(milliseconds: 200),
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
                color: isActive
                    ? const Color(0xFF1B4332)
                    : const Color(0xFF6B8F71),
                letterSpacing: isActive ? -0.1 : 0,
              ),
              child: Text(label),
            ),
            const SizedBox(height: 3),
            AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              width: isActive ? 16 : 0,
              height: 2.5,
              decoration: BoxDecoration(
                color: const Color(0xFF2D6A4F),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
