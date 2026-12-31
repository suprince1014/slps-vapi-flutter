import 'dart:async';

import 'package:flutter/material.dart';
import 'theme/app_theme.dart';
import 'services/app_version_service.dart';
import 'services/repository.dart';
import 'services/fcm_service.dart';
import 'screens/splash/splash_screen.dart';
import 'screens/auth/login_screen.dart';
import 'screens/dashboard/dashboard_screen.dart';
import 'widgets/app_update_gate.dart';
import 'widgets/processing_overlay.dart';

final GlobalKey<NavigatorState> rootNavigatorKey = GlobalKey<NavigatorState>();

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AppTheme.loadSavedTheme();
  await AppVersionService.instance.ensureLoaded();
  await Repository.instance.initialize();
  await FcmService.instance.initialize();
  unawaited(FcmService.instance.syncTokenWithBackend());
  runApp(const SlpsApp());
}

class SlpsApp extends StatefulWidget {
  const SlpsApp({super.key});

  @override
  State<SlpsApp> createState() => _SlpsAppState();
}

class _SlpsAppState extends State<SlpsApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    AppVersionService.instance.checkForUpdate(force: true);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      AppVersionService.instance.checkForUpdate(force: true);
      unawaited(FcmService.instance.syncTokenWithBackend());
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: AppTheme.themeModeNotifier,
      builder: (context, mode, _) {
        return MaterialApp(
          navigatorKey: rootNavigatorKey,
          title: 'SLPS VAPI',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: mode,
      builder: (context, child) {
        final mediaQuery = MediaQuery.of(context);
        final clampedScale =
            mediaQuery.textScaler.scale(1.0).clamp(0.85, 1.2);
        return MediaQuery(
          data: mediaQuery.copyWith(
            textScaler: TextScaler.linear(clampedScale),
          ),
          child: AppUpdateGate(
            child: ProcessingOverlay(
              child: child ?? const SizedBox.shrink(),
            ),
          ),
        );
      },
      initialRoute: '/splash',
      onGenerateRoute: (settings) {
        if (settings.name == '/login') {
          return PageRouteBuilder(
            settings: settings,
            transitionDuration: const Duration(milliseconds: 500),
            pageBuilder: (_, _, _) => const LoginScreen(),
            transitionsBuilder: (_, anim, _, child) =>
                FadeTransition(opacity: anim, child: child),
          );
        }
        if (settings.name == '/dashboard') {
          final args = settings.arguments as Map<String, dynamic>?;
          final initialTab = args?['initialTab'] as int? ?? 0;
          final highlightNoticeId = args?['highlightNoticeId'] as String?;
          return PageRouteBuilder(
            transitionDuration: Duration.zero,
            reverseTransitionDuration: Duration.zero,
            pageBuilder: (_, _, _) => DashboardScreen(
              initialTabIndex: initialTab,
              highlightNoticeId: highlightNoticeId,
            ),
            settings: settings,
          );
        }
        // Default splash route
        return MaterialPageRoute(
          builder: (_) => const SplashScreen(),
          settings: settings,
        );
      },
    );
      },
    );
  }
}
