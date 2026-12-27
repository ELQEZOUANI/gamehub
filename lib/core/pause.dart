import 'dart:async';

import 'package:flutter/material.dart';

import 'app_theme.dart';
import 'cosmic.dart';

/// Tells a game when the player can no longer see it properly: Control
/// Center, a call, the app switcher or another app.
mixin PausesWhenInactive<T extends StatefulWidget> on State<T> {
  late final AppLifecycleListener _lifecycle;

  /// Called possibly several times in a row.
  void onAppInactive();

  void onAppResumed() {}

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onStateChange: (state) => state == AppLifecycleState.resumed
          ? onAppResumed()
          : onAppInactive(),
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }
}

/// Counts whole seconds of play. A pause keeps the part of a second that was
/// already used, so pausing again and again cannot win time.
class GameClock {
  static const _tick = Duration(milliseconds: 100);

  final VoidCallback onSecond;
  Timer? _timer;
  int _ticks = 0;

  GameClock(this.onSecond);

  bool get isRunning => _timer != null;

  void restart() {
    stop();
    _ticks = 0;
    resume();
  }

  void resume() {
    _timer ??= Timer.periodic(_tick, (_) {
      if (++_ticks < 10) return;
      _ticks = 0;
      onSecond();
    });
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
  }
}

/// Shown instead of a game that is paused, so it cannot be studied meanwhile.
class PausedPanel extends StatelessWidget {
  final VoidCallback onResume;
  final String? message;
  final Color color;

  const PausedPanel({
    super.key,
    required this.onResume,
    this.message,
    this.color = AppColors.teal,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 300),
          child: Panel(
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Icon(Icons.pause_circle_outline_rounded,
                    size: 56, color: color),
                const SizedBox(height: 8),
                Text('Paused',
                    textAlign: TextAlign.center, style: AppText.display(26)),
                if (message != null) ...[
                  const SizedBox(height: 6),
                  Text(message!,
                      textAlign: TextAlign.center,
                      style: AppText.body(14, color: AppColors.muted)),
                ],
                const SizedBox(height: 18),
                BigButton(
                    label: 'Resume',
                    icon: Icons.play_arrow_rounded,
                    color: color,
                    onTap: onResume),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
