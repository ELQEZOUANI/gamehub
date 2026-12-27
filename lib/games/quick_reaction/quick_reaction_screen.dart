import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/app_theme.dart';
import '../../core/cosmic.dart';
import '../../core/fx.dart';
import '../../core/game_results.dart';
import '../../core/motion.dart';
import '../../core/pause.dart';
import '../../core/speak.dart';
import '../../services/stats_service.dart';
import 'quick_reaction_logic.dart';

class QuickReactionScreen extends StatefulWidget {
  const QuickReactionScreen({super.key});

  @override
  State<QuickReactionScreen> createState() => _QuickReactionScreenState();
}

class _QuickReactionScreenState extends State<QuickReactionScreen>
    with SingleTickerProviderStateMixin, RunRecorder, PausesWhenInactive {
  static const _colors = {
    'RED': Color(0xFFFF4D5E),
    'BLUE': Color(0xFF3D8BFF),
    'GREEN': Color(0xFF2FCB72),
    'YELLOW': Color(0xFFFFD43B),
  };

  final _logic = QuickReactionLogic();
  late final _timer = AnimationController(
      vsync: this,
      // This is a game clock: it must not speed up with "Reduce Motion".
      animationBehavior: AnimationBehavior.preserve)
    ..addStatusListener((status) {
      if (status == AnimationStatus.completed) _end('Time\'s up!');
    });
  bool _playing = false;
  bool _paused = false;

  /// Set after a pause: that answer earns no points for speed.
  bool _noBonus = false;
  bool _resumed = false;
  int _score = 0;
  int _level = 1;
  Cue? _cue;

  @override
  String get gameTitle => 'Quick Reaction';
  @override
  String get statId => StatsService.gameQuickReaction;
  @override
  int get runScore => _score;

  @override
  void dispose() {
    _timer.dispose();
    super.dispose();
  }

  void _start() {
    beginRun();
    _score = 0;
    _level = 1;
    _playing = true;
    _paused = false;
    _next();
  }

  void _next({double from = 0}) {
    final cue = _logic.nextCue(_level);
    setState(() => _cue = cue);
    _noBonus = _resumed;
    _resumed = false;
    // Listening to the cue and finding a button takes longer than looking.
    _timer.duration = QuickReactionLogic.timeLimit(_level) *
        (usesScreenReader(context) ? 4 : 1);
    _timer.forward(from: from);
    speak(context, '${cue.instruction}. ${cue.description}');
  }

  @override
  void onAppInactive() {
    if (!_playing || _paused) return;
    _timer.stop();
    setState(() => _paused = true);
  }

  /// Shows a new cue: the old one could have been solved during the pause.
  void _resume() {
    _paused = false;
    _resumed = true;
    _next(from: QuickReactionLogic.resumeAt(_timer.value, _timer.duration!));
  }

  void _answer(String color) {
    if (!_playing || _paused) return;
    if (color != _cue!.answer) {
      unawaited(_end('Wrong one!'));
      return;
    }
    Fx.good();
    _score += QuickReactionLogic.points(_noBonus ? 1 : _timer.value);
    _level++;
    _next();
  }

  Future<void> _end(String reason) async {
    if (!_playing) return;
    // Before anything asynchronous, so later taps are ignored.
    setState(() => _playing = false);
    _timer.stop();
    Fx.bad();
    final newBest = await finishRun();
    if (!mounted) return;
    await showResultDialog(
      context,
      title: reason,
      message: 'You reached round $_level',
      score: _score,
      best: math.max(best, _score),
      newBest: newBest,
      color: AppColors.sky,
      actions: [
        ResultAction('Play again', _start, icon: Icons.replay_rounded),
        ResultAction('Back to menu', () => Navigator.of(context).pop()),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return GameScaffold(
      title: 'Quick Reaction',
      accent: AppColors.sky,
      child: Column(
        children: [
          StatRow([
            StatPill(label: 'SCORE', value: '$_score'),
            StatPill(label: 'ROUND', value: '$_level', color: AppColors.sky),
            StatPill(
                label: 'BEST',
                value: '${math.max(best, _score)}',
                color: AppColors.gold),
          ]),
          if (_cue == null)
            Expanded(child: _intro())
          else if (_paused)
            Expanded(
                child: PausedPanel(
                    color: AppColors.sky,
                    message: 'A new color or word comes when you resume.',
                    onResume: _resume))
          else
            ..._game(),
        ],
      ),
    );
  }

  Widget _intro() {
    return Center(
      child: SingleChildScrollView(
        child: Column(
          children: [
            const Icon(Icons.bolt_rounded, size: 96, color: AppColors.gold),
            const SizedBox(height: 8),
            Text('How fast are you?', style: AppText.display(28)),
            const SizedBox(height: 10),
            Text(
              'See a color or a shape: tap its color.\n'
              'See a word: tap what it says, not its color.\n'
              'Faster answers give more points.',
              textAlign: TextAlign.center,
              style: AppText.body(15, color: AppColors.muted),
            ),
            const SizedBox(height: 28),
            BigButton(
                label: 'Start',
                icon: Icons.play_arrow_rounded,
                color: AppColors.sky,
                onTap: _start),
          ],
        ),
      ),
    );
  }

  List<Widget> _game() {
    final cue = _cue!;
    final ink = _colors[cue.ink]!;
    return [
      const SizedBox(height: 14),
      AnimatedBuilder(
        animation: _timer,
        builder: (_, __) => ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(
            value: 1 - _timer.value,
            minHeight: 10,
            backgroundColor: Colors.white.withValues(alpha: .12),
            color:
                Color.lerp(AppColors.teal, AppColors.coral, _timer.value),
          ),
        ),
      ),
      const SizedBox(height: 14),
      Text(cue.instruction, style: AppText.display(20)),
      Expanded(
        child: Center(
          child: Semantics(
            label: cue.description,
            excludeSemantics: true,
            child: TweenAnimationBuilder<double>(
            key: ValueKey(_level),
            tween: Tween(begin: context.reduceMotion ? 1 : .6, end: 1),
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOutBack,
            builder: (_, scale, child) =>
                Transform.scale(scale: scale, child: child),
            child: switch (cue.type) {
              CueType.word => FittedBox(
                  child:
                      Text(cue.word, style: AppText.display(72, color: ink))),
              CueType.color => Container(
                  width: 150,
                  height: 150,
                  decoration: BoxDecoration(
                    color: ink,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                          color: ink.withValues(alpha: .5), blurRadius: 36),
                    ],
                  ),
                ),
              CueType.shape => CustomPaint(
                  size: const Size.square(140),
                  painter: _ShapePainter(cue.shape, ink)),
            },
          ),
          ),
        ),
      ),
      for (final row in [
        ['RED', 'BLUE'],
        ['GREEN', 'YELLOW'],
      ])
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(
            children: [
              for (final (i, name) in row.indexed) ...[
                if (i > 0) const SizedBox(width: 10),
                Expanded(child: _button(name)),
              ],
            ],
          ),
        ),
    ];
  }

  Widget _button(String name) {
    final color = _colors[name]!;
    return Semantics(
      button: true,
      label: name.toLowerCase(),
      excludeSemantics: true,
      onTap: () => _answer(name),
      child: GestureDetector(
        // Reacts when the finger lands: this game is about speed.
        onTapDown: (_) => _answer(name),
        child: Container(
          height: 72,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color.lerp(color, Colors.white, .15)!, color],
            ),
          ),
          child: Text(name,
              style: AppText.display(20, color: const Color(0xFF10152B))),
        ),
      ),
    );
  }
}

class _ShapePainter extends CustomPainter {
  final CueShape shape;
  final Color color;

  _ShapePainter(this.shape, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(8);
    final path = switch (shape) {
      CueShape.circle => Path()..addOval(rect),
      CueShape.square => Path()..addRect(rect),
      CueShape.triangle => Path()
        ..moveTo(rect.center.dx, rect.top)
        ..lineTo(rect.right, rect.bottom)
        ..lineTo(rect.left, rect.bottom)
        ..close(),
    };
    canvas.drawPath(path, Paint()..color = color);
    canvas.drawPath(
        path,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 16
          ..strokeJoin = StrokeJoin.round);
  }

  @override
  bool shouldRepaint(_ShapePainter old) =>
      old.shape != shape || old.color != color;
}
