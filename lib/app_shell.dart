import 'dart:async';

import 'package:flutter/material.dart';

import 'core/app_theme.dart';
import 'core/cosmic.dart';
import 'core/fx.dart';
import 'core/motion.dart';
import 'screens/all_games_screen.dart';
import 'screens/home_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/settings_screen.dart';
import 'services/mission_service.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> with WidgetsBindingObserver {
  int _tab = 0;

  static const _tabs = [
    (Icons.home_rounded, 'Home'),
    (Icons.sports_esports_rounded, 'Games'),
    (Icons.person_rounded, 'Profile'),
    (Icons.settings_rounded, 'Settings'),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // The day may have changed while the app was in the background.
    if (state == AppLifecycleState.resumed) {
      unawaited(MissionService().initialize());
    }
  }

  void _select(int index) {
    if (index == _tab) return;
    Fx.select();
    setState(() => _tab = index);
  }

  @override
  Widget build(BuildContext context) {
    final screens = [
      HomeScreen(onSeeAll: () => _select(1)),
      const AllGamesScreen(),
      const ProfileScreen(),
      const SettingsScreen(),
    ];
    return PopScope(
      canPop: _tab == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _select(0);
      },
      child: Scaffold(
        body: CosmicBackground(
          child: IndexedStack(
            index: _tab,
            children: [
              for (final (i, screen) in screens.indexed)
                // Hidden tabs do not animate.
                TickerMode(enabled: i == _tab, child: screen),
            ],
          ),
        ),
        bottomNavigationBar: _buildBar(),
      ),
    );
  }

  Widget _buildBar() {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xFF131937),
        border: Border(
            top: BorderSide(color: Colors.white.withValues(alpha: .08))),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 62,
          child: Row(
            children: [
              for (final (i, (icon, label)) in _tabs.indexed)
                Expanded(
                  child: Semantics(
                    button: true,
                    selected: i == _tab,
                    label: label,
                    excludeSemantics: true,
                    onTap: () => _select(i),
                    child: GestureDetector(
                      key: ValueKey('tab$label'),
                      behavior: HitTestBehavior.opaque,
                      onTap: () => _select(i),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          AnimatedContainer(
                            duration: context.motion(220),
                            curve: Curves.easeOut,
                            padding: EdgeInsets.symmetric(
                                horizontal: i == _tab ? 18 : 6, vertical: 3),
                            decoration: BoxDecoration(
                              color: AppColors.violet
                                  .withValues(alpha: i == _tab ? .55 : 0),
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Icon(icon,
                                size: 25,
                                color: i == _tab
                                    ? Colors.white
                                    : AppColors.muted),
                          ),
                          const SizedBox(height: 2),
                          Text(label,
                              style: AppText.body(11,
                                  weight: FontWeight.w600,
                                  color: i == _tab
                                      ? Colors.white
                                      : AppColors.muted)),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
