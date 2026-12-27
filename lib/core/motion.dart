import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'speak.dart';

/// Follows the accessibility settings of the phone, around every screen.
///
/// Makes `MediaQuery.disableAnimations` true for "Reduce Motion" on iOS too.
///
/// Flutter reports that setting separately and does not act on it by itself.
class MotionScope extends StatefulWidget {
  final Widget child;

  const MotionScope({super.key, required this.child});

  @override
  State<MotionScope> createState() => _MotionScopeState();
}

class _MotionScopeState extends State<MotionScope>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    watchPresses();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unwatchPresses();
    super.dispose();
  }

  @override
  void didChangeAccessibilityFeatures() => setState(() {});

  @override
  Widget build(BuildContext context) {
    final features = View.of(context).platformDispatcher.accessibilityFeatures;
    final data = MediaQuery.of(context);
    return MediaQuery(
      data: data.copyWith(
          disableAnimations: data.disableAnimations ||
              features.disableAnimations ||
              features.reduceMotion),
      child: widget.child,
    );
  }
}

extension MotionContext on BuildContext {
  bool get reduceMotion => MediaQuery.disableAnimationsOf(this);

  /// [milliseconds], or no time at all with Reduce Motion.
  Duration motion(int milliseconds) =>
      Duration(milliseconds: reduceMotion ? 0 : milliseconds);
}

/// Slow decoration that repeats for ever, going from 0 to 1.
///
/// It moves in a few steps per second instead of on every frame, and not at
/// all while its screen is covered, the app is not in front, or Reduce Motion
/// is on. That is what keeps an idle screen from draining the battery.
mixin IdleLoop<T extends StatefulWidget> on State<T> {
  static const stepsPerSecond = 10;

  Duration get loopPeriod;

  final ValueNotifier<double> _loop = ValueNotifier(0);
  ValueListenable<double> get loop => _loop;

  Timer? _steps;
  ValueListenable<TickerModeData>? _visible;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onStateChange: (_) => _updateLoop());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _visible?.removeListener(_updateLoop);
    _visible = TickerMode.getValuesNotifier(context)..addListener(_updateLoop);
    _updateLoop();
  }

  @override
  void dispose() {
    _visible?.removeListener(_updateLoop);
    _lifecycle.dispose();
    _steps?.cancel();
    _loop.dispose();
    super.dispose();
  }

  void _updateLoop() {
    if (!mounted) return;
    final state = WidgetsBinding.instance.lifecycleState;
    final run = _visible!.value.enabled &&
        !MediaQuery.disableAnimationsOf(context) &&
        (state == null || state == AppLifecycleState.resumed);
    if (!run) {
      _steps?.cancel();
      _steps = null;
      if (MediaQuery.disableAnimationsOf(context)) _loop.value = 0;
      return;
    }
    final step = 1 / (loopPeriod.inMilliseconds / 1000 * stepsPerSecond);
    _steps ??= Timer.periodic(
        const Duration(milliseconds: 1000 ~/ stepsPerSecond),
        (_) => _loop.value = (_loop.value + step) % 1);
  }
}
