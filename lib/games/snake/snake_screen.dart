import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/app_theme.dart';
import '../../core/cosmic.dart';
import '../../core/fx.dart';
import '../../core/game_results.dart';
import '../../core/motion.dart';
import '../../core/pause.dart';
import '../../services/stats_service.dart';
import 'snake_game.dart';

enum _Phase { ready, playing, paused, over }

class SnakeScreen extends StatefulWidget {
  const SnakeScreen({super.key});

  @override
  State<SnakeScreen> createState() => _SnakeScreenState();
}

class _SnakeScreenState extends State<SnakeScreen>
    with
        SingleTickerProviderStateMixin,
        RunRecorder,
        PausesWhenInactive {
  SnakeGame _game = SnakeGame();
  _Phase _phase = _Phase.ready;
  Offset _drag = Offset.zero;

  /// Runs once per cell; its value is how far the snake is into the cell.
  late final _step = AnimationController(
      vsync: this, animationBehavior: AnimationBehavior.preserve)
    ..addStatusListener((status) {
      if (status == AnimationStatus.completed) _advance();
    });

  @override
  String get gameTitle => 'Snake';
  @override
  String get statId => StatsService.gameSnake;
  @override
  int get runScore => _game.score;

  @override
  void dispose() {
    _step.dispose();
    super.dispose();
  }

  @override
  void onAppInactive() => _pause();

  void _advance() {
    final ate = _game.step();
    if (_game.isOver) {
      unawaited(_gameOver());
      return;
    }
    if (ate) Fx.good();
    setState(() {});
    _step
      ..duration = _game.stepTime
      ..forward(from: 0);
  }

  /// Starts a new game, or resumes the one that is paused.
  void _play() {
    if (_phase == _Phase.playing) return;
    final resuming = _phase == _Phase.paused;
    if (!resuming) {
      _game = SnakeGame();
      beginRun();
    }
    setState(() => _phase = _Phase.playing);
    if (resuming) {
      unawaited(_step.forward());
    } else {
      _advance();
    }
  }

  void _pause() {
    if (_phase != _Phase.playing) return;
    _step.stop();
    setState(() => _phase = _Phase.paused);
  }

  void _turn(SnakeDirection direction) {
    if (_phase == _Phase.playing) _game.turn(direction);
  }

  void _onDrag(DragUpdateDetails details) {
    _drag += details.delta;
    if (_drag.distance < 18) return;
    _turn(_drag.dx.abs() > _drag.dy.abs()
        ? (_drag.dx > 0 ? SnakeDirection.right : SnakeDirection.left)
        : (_drag.dy > 0 ? SnakeDirection.down : SnakeDirection.up));
    _drag = Offset.zero;
  }

  Future<void> _gameOver() async {
    setState(() => _phase = _Phase.over);
    _game.isComplete ? Fx.good() : Fx.bad();
    final newBest = await finishRun();
    await Future<void>.delayed(const Duration(milliseconds: 450));
    if (!mounted) return;
    await showResultDialog(
      context,
      title: _game.isComplete ? 'You filled the board!' : 'Game over',
      message: 'Length ${_game.body.length}',
      score: _game.score,
      best: math.max(best, _game.score),
      newBest: newBest,
      celebrate: _game.isComplete,
      actions: [
        ResultAction('Play again', _play, icon: Icons.replay_rounded),
        ResultAction('Back to menu', () => Navigator.of(context).pop()),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return GameScaffold(
      title: 'Snake',
      accent: AppColors.teal,
      actions: [
        RoundIconButton(
          icon: _phase == _Phase.playing
              ? Icons.pause_rounded
              : Icons.play_arrow_rounded,
          label: _phase == _Phase.playing ? 'Pause' : 'Play',
          onTap: _phase == _Phase.playing
              ? _pause
              : _phase == _Phase.over
                  ? null
                  : _play,
        ),
      ],
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onPanStart: (_) => _drag = Offset.zero,
        onPanUpdate: _onDrag,
        child: Semantics(
          container: true,
          explicitChildNodes: true,
          child: Column(
          children: [
            StatRow([
              StatPill(label: 'SCORE', value: '${_game.score}'),
              StatPill(
                  label: 'LENGTH',
                  value: '${_game.body.length}',
                  color: AppColors.teal),
              StatPill(
                  label: 'BEST',
                  value: '${math.max(best, _game.score)}',
                  color: AppColors.gold),
            ]),
            const SizedBox(height: 12),
            Expanded(
              child: Center(
                child: AspectRatio(
                  aspectRatio: 1,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      RepaintBoundary(
                        child: CustomPaint(painter: _SnakePainter(_game, _step,
                            pulse: !context.reduceMotion)),
                      ),
                      if (_phase == _Phase.ready || _phase == _Phase.paused)
                        Center(
                          child: SizedBox(
                            width: 200,
                            child: BigButton(
                              label:
                                  _phase == _Phase.ready ? 'Start' : 'Resume',
                              icon: Icons.play_arrow_rounded,
                              onTap: _play,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            _buildPad(),
          ],
        ),
        ),
      ),
    );
  }

  Widget _buildPad() {
    Widget arrow(SnakeDirection direction, IconData icon) => Semantics(
          button: true,
          label: direction.name,
          child: GestureDetector(
            // On touch down: a tap callback would be too late for a turn.
            onTapDown: (_) {
              Fx.select();
              _turn(direction);
            },
            child: Container(
              width: 68,
              height: 52,
              margin: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: .10),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Icon(icon, size: 34),
            ),
          ),
        );
    return Column(
      children: [
        arrow(SnakeDirection.up, Icons.keyboard_arrow_up_rounded),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            arrow(SnakeDirection.left, Icons.keyboard_arrow_left_rounded),
            arrow(SnakeDirection.down, Icons.keyboard_arrow_down_rounded),
            arrow(SnakeDirection.right, Icons.keyboard_arrow_right_rounded),
          ],
        ),
      ],
    );
  }
}

class _SnakePainter extends CustomPainter {
  final SnakeGame game;
  final Animation<double> step;

  /// The food grows and shrinks a little.
  final bool pulse;

  _SnakePainter(this.game, this.step, {required this.pulse})
      : super(repaint: step);

  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.width / SnakeGame.size;
    final board =
        RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(cell));
    canvas.drawRRect(board, Paint()..color = const Color(0xFF111A3A));
    canvas.save();
    canvas.clipRRect(board);
    final tile = Paint()..color = const Color(0xFF162147);
    for (var x = 0; x < SnakeGame.size; x++) {
      for (var y = x.isEven ? 0 : 1; y < SnakeGame.size; y += 2) {
        canvas.drawRect(
            Rect.fromLTWH(x * cell, y * cell, cell + .5, cell + .5), tile);
      }
    }
    _paintFood(canvas, cell);
    _paintSnake(canvas, cell);
    canvas.restore();
    canvas.drawRRect(
      board,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = AppColors.teal.withValues(alpha: .45),
    );
  }

  Offset _center(math.Point<int> p, double cell) =>
      Offset((p.x + .5) * cell, (p.y + .5) * cell);

  void _paintFood(Canvas canvas, double cell) {
    final center = _center(game.food, cell);
    final r = cell *
        (.36 + (pulse ? .03 * math.sin(step.value * 2 * math.pi) : 0));
    canvas.drawCircle(center, r * 1.9,
        Paint()..color = AppColors.coral.withValues(alpha: .18));
    canvas.drawCircle(center, r, Paint()..color = AppColors.coral);
    canvas.drawCircle(center + Offset(-r * .32, -r * .32), r * .24,
        Paint()..color = Colors.white.withValues(alpha: .8));
    canvas.save();
    canvas.translate(center.dx + r * .25, center.dy - r * 1.05);
    canvas.rotate(-.6);
    canvas.drawOval(
        Rect.fromCenter(center: Offset.zero, width: r, height: r * .5),
        Paint()..color = const Color(0xFF6BE58B));
    canvas.restore();
  }

  void _paintSnake(Canvas canvas, double cell) {
    final body = game.body;
    final before = game.previousBody;
    final t = game.isOver ? 1.0 : step.value;

    // The head slides into its new cell and the tail out of its old one. The
    // cells in between stay full, so corners are always followed exactly.
    final points = [
      Offset.lerp(_center(body[1], cell), _center(body.first, cell), t)!,
      for (var i = 1; i < body.length; i++) _center(body[i], cell),
      if (before.length == body.length)
        Offset.lerp(
            _center(before.last, cell), _center(body.last, cell), t)!,
    ];
    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (final p in points.skip(1)) {
      path.lineTo(p.dx, p.dy);
    }
    Paint stroke(double width, Color color) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = cell * width
      ..color = color;
    final color = game.isOver && !game.isComplete
        ? const Color(0xFF8A93B8)
        : AppColors.teal;
    canvas.drawPath(path, stroke(.86, Color.lerp(color, Colors.black, .45)!));
    canvas.drawPath(path, stroke(.70, color));
    canvas.drawPath(
        path, stroke(.18, Colors.white.withValues(alpha: .28)));

    final head = points.first;
    final forward =
        Offset(game.direction.dx.toDouble(), game.direction.dy.toDouble());
    final side = Offset(-forward.dy, forward.dx);
    canvas.drawCircle(head, cell * .47, Paint()..color = color);
    for (final s in [-1.0, 1.0]) {
      final eye = head + (forward * .12 + side * (.21 * s)) * cell;
      canvas.drawCircle(eye, cell * .14, Paint()..color = Colors.white);
      canvas.drawCircle(eye + forward * (cell * .05), cell * .07,
          Paint()..color = AppColors.night);
    }
  }

  @override
  bool shouldRepaint(_SnakePainter old) => true;
}
