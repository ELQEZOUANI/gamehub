import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_shell.dart';
import 'core/app_theme.dart';
import 'core/cosmic.dart';
import 'core/fx.dart';
import 'core/motion.dart';
import 'screens/onboarding_screen.dart';
import 'screens/splash_screen.dart';
import 'services/mission_service.dart';
import 'services/stats_service.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final view = WidgetsBinding.instance.platformDispatcher.views.first;
  if (view.physicalSize.shortestSide / view.devicePixelRatio < 600) {
    // The games are designed for portrait on phones; tablets rotate freely.
    unawaited(
        SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]));
  }
  registerFontLicenses();
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  /// The largest text that every menu can show; boards hold less, see
  /// [GameScaffold].
  static const maxTextScale = 1.6;

  /// Around every screen: text size and Reduce Motion.
  static Widget wrap(BuildContext context, Widget? child) => MotionScope(
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: maxTextScale,
          child: child!,
        ),
      );

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Game Hub: Fun Challenges',
      theme: buildAppTheme(),
      builder: wrap,
      home: const AppInitializer(),
    );
  }
}

/// Shows the splash while the saved data loads, then the right first screen.
class AppInitializer extends StatefulWidget {
  const AppInitializer({super.key});

  @override
  State<AppInitializer> createState() => _AppInitializerState();
}

class _AppInitializerState extends State<AppInitializer> {
  @override
  void initState() {
    super.initState();
    unawaited(_start());
  }

  Future<void> _start() async {
    final splash = Future<void>.delayed(SplashScreen.duration);
    var hasName = false;
    // Not waited for: a problem with audio must never hold up the app.
    unawaited(Fx.load());
    try {
      final prefs = await SharedPreferences.getInstance();
      hasName = (prefs.getString('user_name') ?? '').isNotEmpty;
      await Future.wait([
        StatsService().initialize(),
        MissionService().initialize(),
      ]);
    } catch (error) {
      // Damaged saved data must never keep the app from opening.
      debugPrint('Startup problem: $error');
    }
    await splash;
    if (!mounted) return;
    await Navigator.of(context).pushReplacement(gameRoute<void>(
        hasName ? const AppShell() : const OnboardingScreen()));
  }

  @override
  Widget build(BuildContext context) => const SplashScreen();
}
