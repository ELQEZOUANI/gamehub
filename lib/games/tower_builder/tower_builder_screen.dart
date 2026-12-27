import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../core/app_theme.dart';
import '../../core/cosmic.dart';
import '../../core/fx.dart';
import '../../core/game_results.dart';
import '../../core/motion.dart';
import '../../core/pause.dart';
import '../../services/stats_service.dart';
import 'tower_game.dart';

/// Stack the moving floors as high as possible.
class TowerBuilderScreen extends StatefulWidget {
  const TowerBuilderScreen({super.key});

  @override
  State<TowerBuilderScreen> createState() => _TowerBuilderScreenState();
}

/// What changes on every frame. Only the painter listens to it.
class _Scene extends ChangeNotifier {
  TowerGame game = TowerGame();

  /// Number of floors scrolled past, following the top smoothly.
  double camera = 0;

  /// Seconds since the last cut piece started to fall.
  double fall = 9;
  double offcutFloor = 0;

  /// 1 right after a perfect drop, then fades to 0.
  double flash = 0;

  void tick(double dt, {required bool moving}) {
    if (moving) game.advance(dt);
    camera += (game.floors - camera) * (1 - math.exp(-dt * 7));
    fall += dt;
    flash = math.max(0, flash - dt * 2.2);
    notifyListeners();
  }

  /// True when nothing but the moving slab still changes.
  bool get settled =>
      fall > 1.2 && flash == 0 && (game.floors - camera).abs() < .002;
}

class _TowerBuilderScreenState extends State<TowerBuilderScreen>
    with SingleTickerProviderStateMixin, RunRecorder, PausesWhenInactive {
  final _scene = _Scene();
  late final Ticker _ticker;
  Duration _last = Duration.zero;
  bool _playing = false;
  bool _paused = false;
  String? _praise;

  @override
  String get gameTitle => 'Tower Builder';
  @override
  String get statId => StatsService.gameTowerBuilder;
  @override
  int get runScore => _scene.game.score;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((elapsed) {
      // A long pause (app in background) must not make the slab jump.
      final dt = math.min(.05, (elapsed - _last).inMicroseconds / 1e6);
      _last = elapsed;
      _scene.tick(dt, moving: _playing);
      // Nothing moves before the start and after the end: do not draw.
      if (!_playing && _scene.settled) _ticker.stop();
    });
  }

  void _run() {
    if (_ticker.isActive) return;
    _last = Duration.zero;
    unawaited(_ticker.start());
  }

  @override
  void onAppInactive() {
    if (!_playing || _paused) return;
    _ticker.stop();
    setState(() => _paused = true);
  }

  /// The slab comes from its side again, so a pause cannot help to aim.
  void _resume() {
    _scene.game.relaunch();
    setState(() => _paused = false);
    _run();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _scene.dispose();
    super.dispose();
  }

  void _start() {
    beginRun();
    _scene
      ..game = TowerGame()
      ..fall = 9;
    setState(() {
      _playing = true;
      _praise = null;
    });
    _run();
  }

  void _tap() {
    if (!_playing || _paused) return;
    final game = _scene.game;
    final floor = game.floors + 1.0;
    final result = game.drop();
    if (game.offcut != null) {
      _scene
        ..fall = 0
        ..offcutFloor = floor;
    }
    switch (result) {
      case DropResult.perfect:
        Fx.good();
        _scene.flash = context.reduceMotion ? 0 : 1;
        setState(() => _praise = game.perfectStreak > 1
            ? 'Perfect x${game.perfectStreak}'
            : 'Perfect!');
      case DropResult.trimmed:
        Fx.click();
        setState(() => _praise = null);
      case DropResult.missed:
        unawaited(_gameOver());
    }
  }

  Future<void> _gameOver() async {
    setState(() {
      _playing = false;
      _praise = null;
    });
    Fx.bad();
    final game = _scene.game;
    final newBest = await finishRun();
    await Future<void>.delayed(const Duration(milliseconds: 700));
    if (!mounted) return;
    await showResultDialog(
      context,
      title: 'Tower finished',
      message: '${game.floors} floors high',
      score: game.score,
      best: math.max(best, game.score),
      newBest: newBest,
      color: AppColors.coral,
      actions: [
        ResultAction('Build again', _start, icon: Icons.replay_rounded),
        ResultAction('Back to menu', () => Navigator.of(context).pop()),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final game = _scene.game;
    final waiting = !_playing && !game.isOver;
    return GameScaffold(
      title: 'Tower Builder',
      accent: AppColors.coral,
      child: Column(
        children: [
          StatRow([
            StatPill(label: 'SCORE', value: '${game.score}'),
            StatPill(
                label: 'FLOORS',
                value: '${game.floors}',
                color: AppColors.teal),
            StatPill(
                label: 'BEST',
                value: '${math.max(best, game.score)}',
                color: AppColors.gold),
          ]),
          const SizedBox(height: 12),
          Expanded(
            child: Semantics(
              button: true,
              label: 'Drop the floor',
              child: GestureDetector(
                key: const ValueKey('towerArea'),
                behavior: HitTestBehavior.opaque,
                onTapDown: (_) => _tap(),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(24),
                      child: RepaintBoundary(
                        child: CustomPaint(painter: _TowerPainter(_scene)),
                      ),
                    ),
                    Align(
                      alignment: const Alignment(0, -.86),
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 180),
                        child: Text(
                          _praise ?? '',
                          key: ValueKey(_praise),
                          style: AppText.display(30, color: AppColors.gold),
                        ),
                      ),
                    ),
                    if (_paused)
                      PausedPanel(color: AppColors.coral, onResume: _resume),
                    if (waiting)
                      Center(
                        child: SizedBox(
                          width: 250,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text('Tap to drop each floor.\n'
                                  'Line them up to keep the tower wide!',
                                  textAlign: TextAlign.center,
                                  style: AppText.body(16)),
                              const SizedBox(height: 16),
                              BigButton(
                                  label: 'Start building',
                                  icon: Icons.apartment_rounded,
                                  color: AppColors.coral,
                                  onTap: _start),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TowerPainter extends CustomPainter {
  final _Scene scene;

  _TowerPainter(this.scene) : super(repaint: scene);

  /// Colors change gradually as the tower rises.
  static Color _color(num floor) =>
      HSLColor.fromAHSL(1, (345 + floor * 9) % 360, .82, .63).toColor();

  @override
  void paint(Canvas canvas, Size size) {
    final game = scene.game;
    final blockHeight = math.min(46.0, size.height / 11);
    final depth = blockHeight * .34;
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            const Color(0xFF141B40),
            _color(scene.camera - 9).withValues(alpha: .45),
          ],
        ).createShader(Offset.zero & size),
    );

    // Distant skyline, sinking slowly as the tower rises.
    final random = math.Random(5);
    final skyline = Paint()..color = const Color(0xFF0E1433).withValues(alpha: .75);
    for (var x = 0.0; x < size.width;) {
      final width = 22 + random.nextDouble() * 34;
      final height = size.height * (.08 + random.nextDouble() * .2);
      canvas.drawRect(
          Rect.fromLTWH(x, size.height - height + scene.camera * 6, width - 3,
              height + 10),
          skyline);
      x += width;
    }

    // The first floors stand at the bottom; later the top stays mid-screen.
    double yOf(num floor) =>
        size.height -
        blockHeight * (floor + 1) +
        math.max(0.0, scene.camera - 4) * blockHeight;

    void slab(TowerBlock block, double y, num floor, {double opacity = 1}) {
      final color = _color(floor).withValues(alpha: opacity);
      final rect = Rect.fromLTWH(block.left * size.width, y,
          block.width * size.width, blockHeight);
      canvas.drawRect(rect, Paint()..color = color);
      canvas.drawRect(
          Rect.fromLTWH(rect.left, rect.top, rect.width, depth),
          Paint()..color = Color.lerp(color, Colors.white, .32)!);
      final window = Paint()..color = Colors.black.withValues(alpha: .20 * opacity);
      final step = blockHeight * .75;
      final count = ((rect.width - step * .3) / step).floor();
      final first = rect.center.dx - (count - 1) * step / 2 - step * .2;
      for (var i = 0; i < count; i++) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
              Rect.fromLTWH(first + i * step, y + depth + blockHeight * .14,
                  step * .4, blockHeight * .34),
              const Radius.circular(3)),
          window,
        );
      }
    }

    for (final (floor, block) in game.blocks.indexed) {
      final y = yOf(floor);
      if (y > size.height || y < -blockHeight) continue;
      slab(block, y, floor);
    }

    if (scene.flash > 0) {
      final top = game.top;
      canvas.drawRect(
        Rect.fromLTWH(top.left * size.width, yOf(game.floors),
                top.width * size.width, blockHeight)
            .inflate((1 - scene.flash) * 22),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4 * scene.flash
          ..color = Colors.white.withValues(alpha: scene.flash),
      );
    }

    final offcut = game.offcut;
    if (offcut != null && scene.fall < 1.2) {
      slab(offcut, yOf(scene.offcutFloor) + 1500 * scene.fall * scene.fall,
          scene.offcutFloor,
          opacity: (1 - scene.fall / 1.2).clamp(0.0, 1.0));
    }

    if (!game.isOver) {
      final floor = game.floors + 1;
      slab(TowerBlock(game.movingLeft, game.top.width), yOf(floor), floor);
    }
  }

  @override
  bool shouldRepaint(_TowerPainter old) => old.scene != scene;
}
