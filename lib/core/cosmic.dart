import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'app_theme.dart';
import 'fx.dart';
import 'motion.dart';

/// Night sky behind every screen.
///
/// The sky is painted once and cached. Only a handful of stars are repainted
/// while they twinkle, a few times per second, so the background costs almost
/// nothing.
class CosmicBackground extends StatefulWidget {
  final Color accent;
  final Widget? child;

  const CosmicBackground(
      {super.key, this.accent = AppColors.violet, this.child});

  @override
  State<CosmicBackground> createState() => _CosmicBackgroundState();
}

class _CosmicBackgroundState extends State<CosmicBackground>
    with IdleLoop {
  @override
  Duration get loopPeriod => const Duration(seconds: 8);

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        RepaintBoundary(
          child: CustomPaint(painter: _SkyPainter(widget.accent)),
        ),
        RepaintBoundary(
          child: CustomPaint(painter: _TwinklePainter(loop)),
        ),
        if (widget.child != null) widget.child!,
      ],
    );
  }
}

class _SkyPainter extends CustomPainter {
  final Color accent;

  _SkyPainter(this.accent);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF151C3F), AppColors.night, Color(0xFF070A18)],
        ).createShader(rect),
    );
    void glow(Offset center, double radius, Color color, double alpha) {
      final area = Rect.fromCircle(center: center, radius: radius);
      canvas.drawRect(
        rect,
        Paint()
          ..shader = RadialGradient(
            colors: [color.withValues(alpha: alpha), color.withValues(alpha: 0)],
          ).createShader(area),
      );
    }

    final side = size.shortestSide;
    glow(Offset(size.width * .95, size.height * .04), side * .95, accent, .34);
    glow(Offset(0, size.height * .5), side * .8, const Color(0xFF3B6CFF), .16);
    glow(Offset(size.width * .85, size.height), side * .9, accent, .18);

    final random = math.Random(7);
    final paint = Paint();
    for (var i = 0; i < 70; i++) {
      paint.color =
          Colors.white.withValues(alpha: .08 + random.nextDouble() * .3);
      canvas.drawCircle(
        Offset(random.nextDouble() * size.width,
            random.nextDouble() * size.height),
        .4 + random.nextDouble() * .9,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_SkyPainter old) => old.accent != accent;
}

class _TwinklePainter extends CustomPainter {
  final ValueListenable<double> animation;

  _TwinklePainter(this.animation) : super(repaint: animation);

  @override
  void paint(Canvas canvas, Size size) {
    final random = math.Random(21);
    final paint = Paint();
    for (var i = 0; i < 14; i++) {
      final center = Offset(
          random.nextDouble() * size.width, random.nextDouble() * size.height);
      final phase = random.nextDouble();
      final speed = 1 + random.nextInt(3);
      final wave =
          (math.sin((animation.value * speed + phase) * 2 * math.pi) + 1) / 2;
      paint.color = Colors.white.withValues(alpha: .08 + wave * .34);
      final r = 1.2 + wave * 1.3;
      canvas.drawCircle(center, r * .55, paint);
      canvas.drawRect(
          Rect.fromCenter(center: center, width: r * 5, height: .5), paint);
      canvas.drawRect(
          Rect.fromCenter(center: center, width: .5, height: r * 5), paint);
    }
  }

  @override
  bool shouldRepaint(_TwinklePainter old) => false;
}

/// Shrinks slightly while pressed. The base of every tappable surface.
class Pressable extends StatefulWidget {
  final VoidCallback? onTap;
  final Widget child;
  final String? label;

  const Pressable({super.key, required this.onTap, required this.child, this.label});

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;

  void _set(bool value) {
    if (_down != value) setState(() => _down = value);
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.label,
      excludeSemantics: widget.label != null,
      onTap: widget.onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: enabled ? (_) => _set(true) : null,
        onTapUp: enabled ? (_) => _set(false) : null,
        onTapCancel: enabled ? () => _set(false) : null,
        onTap: enabled
            ? () {
                Fx.select();
                widget.onTap!();
              }
            : null,
        child: AnimatedScale(
          scale: _down && !context.reduceMotion ? .95 : 1,
          duration: Duration(milliseconds: _down ? 70 : 180),
          curve: Curves.easeOut,
          child: widget.child,
        ),
      ),
    );
  }
}

/// Translucent rounded surface.
class Panel extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final double radius;
  final Color? tint;

  const Panel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.radius = 22,
    this.tint,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: Color.alphaBlend(
          (tint ?? Colors.white).withValues(alpha: tint == null ? .05 : .16),
          AppColors.surface.withValues(alpha: .82),
        ),
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
            color: (tint ?? Colors.white)
                .withValues(alpha: tint == null ? .10 : .38)),
      ),
      child: child,
    );
  }
}

class BigButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onTap;
  final Color color;
  final bool secondary;

  const BigButton({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
    this.color = AppColors.teal,
    this.secondary = false,
  });

  @override
  Widget build(BuildContext context) {
    // Dark text on light buttons and white text on dark ones.
    final ink = secondary || color.computeLuminance() < .3
        ? Colors.white
        : const Color(0xFF10152B);
    return Pressable(
      onTap: onTap,
      label: label,
      child: Container(
        height: 54,
        padding: const EdgeInsets.symmetric(horizontal: 22),
        decoration: BoxDecoration(
          color: secondary ? Colors.white.withValues(alpha: .10) : null,
          gradient: secondary
              ? null
              : LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color.lerp(color, Colors.white, .18)!, color],
                ),
          borderRadius: BorderRadius.circular(18),
          border: secondary
              ? Border.all(color: Colors.white.withValues(alpha: .2))
              : null,
          boxShadow: secondary
              ? null
              : [
                  BoxShadow(
                    color: color.withValues(alpha: .35),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ],
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, color: ink, size: 24),
                const SizedBox(width: 8),
              ],
              Text(label, style: AppText.display(18, color: ink)),
            ],
          ),
        ),
      ),
    );
  }
}

class RoundIconButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  const RoundIconButton(
      {super.key, required this.icon, required this.label, this.onTap});

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      label: label,
      child: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: .10),
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white.withValues(alpha: .14)),
        ),
        child: Icon(icon,
            size: 23,
            color: Colors.white.withValues(alpha: onTap == null ? .35 : 1)),
      ),
    );
  }
}

/// Small "SCORE 120" box shown above the games.
class StatPill extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const StatPill(
      {super.key,
      required this.label,
      required this.value,
      this.color = Colors.white});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '$label $value',
      excludeSemantics: true,
      child: Panel(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
        radius: 16,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            FittedBox(
              child: Text(label,
                  style: AppText.body(11,
                      color: AppColors.muted, weight: FontWeight.w600)),
            ),
            FittedBox(
                child: Text(value, style: AppText.display(20, color: color))),
          ],
        ),
      ),
    );
  }
}

class StatRow extends StatelessWidget {
  final List<StatPill> pills;

  const StatRow(this.pills, {super.key});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (final (i, pill) in pills.indexed) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(child: pill),
        ],
      ],
    );
  }
}

/// Frame shared by all game screens: sky, back button, title, actions.
class GameScaffold extends StatelessWidget {
  final String title;
  final Widget child;
  final Color accent;
  final List<Widget> actions;
  final EdgeInsets padding;

  /// Boards have a fixed size and hold text up to 1.2 times its normal size.
  /// Menus scroll, so they follow the size chosen in the phone's settings.
  final bool isMenu;

  const GameScaffold({
    super.key,
    required this.title,
    required this.child,
    this.accent = AppColors.violet,
    this.actions = const [],
    this.padding = const EdgeInsets.fromLTRB(16, 4, 16, 12),
    this.isMenu = false,
  });

  @override
  Widget build(BuildContext context) {
    // The sky is outside the Scaffold so that the keyboard does not resize it.
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: isMenu ? double.infinity : 1.2,
      child: Stack(
      fit: StackFit.expand,
      children: [
        CosmicBackground(accent: accent),
        Scaffold(
          backgroundColor: Colors.transparent,
          body: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 620),
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
                      child: Row(
                        children: [
                          RoundIconButton(
                            icon: Icons.arrow_back_rounded,
                            label: 'Back',
                            onTap: () => Navigator.of(context).maybePop(),
                          ),
                          Expanded(
                            child: Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 10),
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(title,
                                    style: AppText.display(23)),
                              ),
                            ),
                          ),
                          if (actions.isEmpty) const SizedBox(width: 44),
                          ...actions,
                        ],
                      ),
                    ),
                    Expanded(child: Padding(padding: padding, child: child)),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    ),
    );
  }
}

/// Large option used by the "choose a mode" screens.
class ChoiceTile extends StatelessWidget {
  final String title;
  final String subtitle;
  final Widget leading;
  final Color color;
  final VoidCallback onTap;

  const ChoiceTile({
    super.key,
    required this.title,
    required this.subtitle,
    required this.leading,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Pressable(
        onTap: onTap,
        label: '$title, $subtitle',
        child: Panel(
          tint: color,
          child: Row(
            children: [
              SizedBox(width: 54, height: 54, child: Center(child: leading)),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: AppText.display(20)),
                    const SizedBox(height: 2),
                    Text(subtitle,
                        style: AppText.body(13, color: AppColors.muted)),
                  ],
                ),
              ),
              Icon(Icons.play_arrow_rounded,
                  color: Color.lerp(color, Colors.white, .4), size: 30),
            ],
          ),
        ),
      ),
    );
  }
}

/// Game screens fade in while growing slightly (only fading with Reduce
/// Motion).
Route<T> gameRoute<T>(Widget screen) {
  return PageRouteBuilder<T>(
    transitionDuration: const Duration(milliseconds: 320),
    reverseTransitionDuration: const Duration(milliseconds: 220),
    pageBuilder: (_, __, ___) => screen,
    transitionsBuilder: (context, animation, __, child) {
      final curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
          reverseCurve: Curves.easeInCubic);
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: Tween(begin: context.reduceMotion ? 1.0 : .94, end: 1.0)
              .animate(curved),
          child: child,
        ),
      );
    },
  );
}

class ResultAction {
  final String label;
  final VoidCallback onTap;
  final IconData? icon;

  const ResultAction(this.label, this.onTap, {this.icon});
}

/// End-of-game dialog. Each action closes the dialog first.
Future<void> showResultDialog(
  BuildContext context, {
  required String title,
  String? message,
  int? score,
  int? best,
  bool celebrate = false,
  bool newBest = false,
  Color color = AppColors.teal,
  Widget? extra,
  required List<ResultAction> actions,
}) {
  return showGeneralDialog<void>(
    context: context,
    barrierColor: Colors.black.withValues(alpha: .62),
    transitionDuration: const Duration(milliseconds: 300),
    transitionBuilder: (context, animation, __, child) => FadeTransition(
      opacity: animation,
      child: ScaleTransition(
        scale: Tween(begin: context.reduceMotion ? 1.0 : .8, end: 1.0).animate(
            CurvedAnimation(parent: animation, curve: Curves.easeOutBack)),
        child: child,
      ),
    ),
    pageBuilder: (dialogContext, _, __) => PopScope(
      canPop: false,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if ((celebrate || newBest) && !dialogContext.reduceMotion)
            const IgnorePointer(child: Confetti()),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 380),
                  child: Material(
                    type: MaterialType.transparency,
                    child: Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(28),
                        border:
                            Border.all(color: color.withValues(alpha: .55)),
                        boxShadow: [
                          BoxShadow(
                              color: color.withValues(alpha: .3),
                              blurRadius: 40),
                        ],
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(title,
                              textAlign: TextAlign.center,
                              style: AppText.display(27)),
                          if (message != null) ...[
                            const SizedBox(height: 8),
                            Text(message,
                                textAlign: TextAlign.center,
                                style: AppText.body(15,
                                    color: AppColors.muted)),
                          ],
                          if (score != null) ...[
                            const SizedBox(height: 14),
                            TweenAnimationBuilder<double>(
                              tween: Tween(begin: 0, end: score.toDouble()),
                              duration: dialogContext.motion(700),
                              curve: Curves.easeOutCubic,
                              builder: (_, value, __) => Text(
                                '${value.round()}',
                                textAlign: TextAlign.center,
                                style: AppText.display(54,
                                    color:
                                        Color.lerp(color, Colors.white, .25)!),
                              ),
                            ),
                            Text(
                              newBest ? 'New best!' : 'Best: ${best ?? score}',
                              textAlign: TextAlign.center,
                              style: AppText.body(15,
                                  weight: FontWeight.w700,
                                  color: newBest
                                      ? AppColors.gold
                                      : AppColors.muted),
                            ),
                          ],
                          if (extra != null) ...[
                            const SizedBox(height: 14),
                            extra,
                          ],
                          const SizedBox(height: 22),
                          for (final (i, action) in actions.indexed) ...[
                            if (i > 0) const SizedBox(height: 10),
                            BigButton(
                              label: action.label,
                              icon: action.icon,
                              color: color,
                              secondary: i > 0,
                              onTap: () {
                                Navigator.of(dialogContext).pop();
                                action.onTap();
                              },
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

/// Asks before something is lost. Returns true only for [confirm].
Future<bool> askConfirm(
  BuildContext context, {
  required String title,
  required String message,
  required String confirm,
  String cancel = 'Cancel',
}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialog) => AlertDialog(
      scrollable: true,
      backgroundColor: AppColors.surface,
      title: Text(title, style: AppText.display(22)),
      content: Text(message),
      actions: [
        TextButton(
            onPressed: () => Navigator.of(dialog).pop(false),
            child: Text(cancel)),
        FilledButton(
            style: FilledButton.styleFrom(
                backgroundColor: AppColors.coral,
                foregroundColor: AppColors.night),
            onPressed: () => Navigator.of(dialog).pop(true),
            child: Text(confirm)),
      ],
    ),
  );
  return confirmed ?? false;
}

/// One short burst of falling paper.
class Confetti extends StatefulWidget {
  const Confetti({super.key});

  @override
  State<Confetti> createState() => _ConfettiState();
}

class _ConfettiState extends State<Confetti>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 2600))
    ..forward();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      RepaintBoundary(child: CustomPaint(painter: _ConfettiPainter(_controller)));
}

class _ConfettiPainter extends CustomPainter {
  final Animation<double> animation;

  _ConfettiPainter(this.animation) : super(repaint: animation);

  static const _colors = [
    AppColors.teal,
    AppColors.coral,
    AppColors.gold,
    AppColors.sky,
    AppColors.violet,
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final t = animation.value;
    if (t >= 1) return;
    final random = math.Random(3);
    final paint = Paint();
    for (var i = 0; i < 60; i++) {
      final x = random.nextDouble() * size.width;
      final fall = .7 + random.nextDouble() * .7;
      final delay = random.nextDouble() * .2;
      final spin = random.nextDouble() * 12;
      final y = (t - delay) * fall * size.height * 1.3 - 20;
      paint.color = _colors[i % _colors.length]
          .withValues(alpha: (1 - t).clamp(0.0, .35) / .35);
      canvas.save();
      canvas.translate(x + math.sin(t * 9 + i) * 14, y);
      canvas.rotate(t * spin);
      canvas.scale(1, math.cos(t * spin * 1.6));
      canvas.drawRRect(
        RRect.fromRectAndRadius(
            const Rect.fromLTWH(-4, -6, 8, 12), const Radius.circular(2)),
        paint,
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter old) => false;
}
