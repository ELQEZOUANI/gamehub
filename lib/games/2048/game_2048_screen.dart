import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/app_theme.dart';
import '../../core/cosmic.dart';
import '../../core/fx.dart';
import '../../core/game_results.dart';
import '../../core/motion.dart';
import '../../services/stats_service.dart';
import 'logic/game_2048.dart';

class Game2048Screen extends StatefulWidget {
  final int gridSize;

  /// Lets tests start from a known board.
  final Game2048? initialGame;

  const Game2048Screen({super.key, this.gridSize = 4, this.initialGame});

  static const lastSizeKey = 'gameStateLastSize';
  static String saveKey(int size) => 'gameState${size}x$size';

  @override
  State<Game2048Screen> createState() => _Game2048ScreenState();
}

class _Game2048ScreenState extends State<Game2048Screen> {
  late final Game2048 _game = widget.initialGame ?? Game2048(widget.gridSize);
  bool _ready = false;
  bool _dialogOpen = false;
  Offset? _dragStart;
  int _best = 0;

  /// Changes with every new game, so that what the last one still had planned
  /// (its end dialog) cannot appear over the next.
  int _run = 0;

  String get _statId =>
      '${StatsService.game2048}_${widget.gridSize}x${widget.gridSize}';
  String get _saveKey => Game2048Screen.saveKey(widget.gridSize);

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final stats = StatsService();
    await stats.initialize();
    final prefs = await SharedPreferences.getInstance();
    if (widget.initialGame == null) {
      try {
        _game.loadJson(jsonDecode(prefs.getString(_saveKey)!)
            as Map<String, dynamic>);
        if (_game.isOver) _game.start();
      } catch (_) {
        // Nothing saved, or a save that cannot be read.
        _game.start();
      }
    }
    if (!mounted) return;
    setState(() {
      _best = stats.getBestScore(gameID: _statId);
      _ready = true;
    });
  }

  Future<void> _save() async {
    final state = jsonEncode({
      'grid': _game.grid,
      'score': _game.score,
      'keepPlaying': _game.keepPlaying,
    });
    final prefs = await SharedPreferences.getInstance();
    await Future.wait([
      prefs.setString(_saveKey, state),
      prefs.setInt(Game2048Screen.lastSizeKey, widget.gridSize),
    ]);
  }

  Future<bool> _record() => GameResults.record(
      gameTitle: '2048', statId: _statId, score: _game.score);

  Future<void> _askNewGame() async {
    if (!_ready) return;
    // The board just reached its goal: that dialog offers a new game itself.
    if (_dialogOpen && !_game.isOver) return;
    if (_game.inProgress) {
      final confirmed = await askConfirm(
        context,
        title: 'Start a new game?',
        message: 'You will lose this board. Your score of ${_game.score} '
            'will be saved.',
        confirm: 'New game',
        cancel: 'Keep playing',
      );
      if (!confirmed || !mounted) return;
    }
    _newGame();
  }

  void _newGame() {
    // Giving up a game counts it, once, with the score it reached.
    if (_game.score > 0 && !_game.isOver) unawaited(_record());
    _restart();
  }

  void _restart() {
    _run++;
    _dialogOpen = false;
    setState(() {
      _best = math.max(_best, _game.score);
      _game.start();
    });
    unawaited(_save());
  }

  void _move(MoveDirection direction) {
    if (!_ready || _dialogOpen) return;
    final points = _game.move(direction);
    if (points == null) return;
    points > 0 ? Fx.good() : Fx.move();
    setState(_game.addRandomTile);
    unawaited(_save());

    if (_game.isOver) {
      unawaited(_onOver());
    } else if (_game.reachedTarget && !_game.keepPlaying) {
      _onTarget();
    }
  }

  Future<void> _onOver() async {
    _dialogOpen = true;
    final run = _run;
    // Saved on its own, so leaving during the pause cannot lose the result.
    final result = _record();
    unawaited(SharedPreferences.getInstance()
        .then((prefs) => prefs.remove(_saveKey)));
    final newBest = await result;
    await Future<void>.delayed(const Duration(milliseconds: 500));
    if (!mounted || run != _run) return;
    await showResultDialog(
      context,
      title: 'No more moves',
      score: _game.score,
      best: math.max(_best, _game.score),
      newBest: newBest,
      color: AppColors.violet,
      actions: [
        ResultAction('Play again', _restart, icon: Icons.replay_rounded),
        ResultAction('Back to menu', () => Navigator.of(context).pop()),
      ],
    );
    if (run == _run) _dialogOpen = false;
  }

  Future<void> _onTarget() async {
    _dialogOpen = true;
    final run = _run;
    await Future<void>.delayed(const Duration(milliseconds: 400));
    if (!mounted || run != _run) return;
    await showResultDialog(
      context,
      title: 'You made ${_game.target}!',
      message: 'Keep going to push your score even higher.',
      celebrate: true,
      color: AppColors.gold,
      actions: [
        ResultAction('Keep playing', () {
          _game.keepPlaying = true;
          unawaited(_save());
        }, icon: Icons.trending_up_rounded),
        ResultAction('New game', _newGame),
      ],
    );
    if (run == _run) _dialogOpen = false;
  }

  void _onPanUpdate(DragUpdateDetails details) {
    final start = _dragStart;
    if (start == null) return;
    final delta = details.localPosition - start;
    if (delta.distance < 22) return;
    _dragStart = null; // One move per swipe.
    if (delta.dx.abs() > delta.dy.abs()) {
      _move(delta.dx > 0 ? MoveDirection.right : MoveDirection.left);
    } else {
      _move(delta.dy > 0 ? MoveDirection.down : MoveDirection.up);
    }
  }

  @override
  Widget build(BuildContext context) {
    return GameScaffold(
      title: '2048',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onPanStart: (d) => _dragStart = d.localPosition,
        onPanUpdate: _onPanUpdate,
        // Swipes stay available to VoiceOver, without joining the scores, the
        // board and the button into one.
        child: Semantics(
          container: true,
          explicitChildNodes: true,
          child: Column(
          children: [
            StatRow([
              StatPill(label: 'SCORE', value: '${_game.score}'),
              StatPill(
                  label: 'BEST',
                  value: '${math.max(_best, _game.score)}',
                  color: AppColors.gold),
              StatPill(
                  label: 'GOAL',
                  value: '${_game.target}',
                  color: AppColors.teal),
            ]),
            const SizedBox(height: 16),
            Expanded(
              child: Center(
                child: AspectRatio(
                  aspectRatio: 1,
                  child: _ready
                      ? Semantics(
                          label: _describeBoard(),
                          excludeSemantics: true,
                          child: _buildBoard())
                      : const SizedBox.shrink(),
                ),
              ),
            ),
            const SizedBox(height: 16),
            BigButton(
              label: 'New game',
              icon: Icons.refresh_rounded,
              secondary: true,
              onTap: () => unawaited(_askNewGame()),
            ),
          ],
        ),
        ),
      ),
    );
  }

  String _describeBoard() => [
        for (final (i, row) in _game.grid.indexed)
          'Row ${i + 1}: '
              '${[for (final v in row) v == 0 ? 'empty' : '$v'].join(', ')}',
      ].join('. ');

  Widget _buildBoard() {
    return LayoutBuilder(builder: (context, constraints) {
      const pad = 8.0;
      final cell = (constraints.maxWidth - pad * 2) / _game.size;

      Widget slot(int row, int col, Widget child, {Key? key}) =>
          AnimatedPositioned(
            key: key,
            duration: context.motion(110),
            curve: Curves.easeOut,
            left: pad + col * cell,
            top: pad + row * cell,
            width: cell,
            height: cell,
            child: Padding(padding: EdgeInsets.all(cell * .055), child: child),
          );

      return Container(
        decoration: BoxDecoration(
          color: AppColors.surface.withValues(alpha: .9),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: Colors.white.withValues(alpha: .12)),
        ),
        child: Stack(
          children: [
            for (var r = 0; r < _game.size; r++)
              for (var c = 0; c < _game.size; c++)
                slot(
                  r,
                  c,
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: .06),
                      borderRadius: BorderRadius.circular(cell * .16),
                    ),
                  ),
                ),
            for (final tile in _game.swallowed)
              slot(tile.row, tile.col, _TileFace(tile.value, cell),
                  key: ValueKey(tile.id)),
            for (final tile in _game.tiles)
              slot(
                tile.row,
                tile.col,
                _Pop(
                  key: ValueKey((tile.id, tile.value)),
                  from: tile.merged ? 1.16 : .3,
                  child: _TileFace(tile.value, cell),
                ),
                key: ValueKey(tile.id),
              ),
          ],
        ),
      );
    });
  }
}

/// Plays once when a tile appears or merges.
class _Pop extends StatelessWidget {
  final double from;
  final Widget child;

  const _Pop({super.key, required this.from, required this.child});

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: context.reduceMotion ? 1 : from, end: 1),
      duration: const Duration(milliseconds: 190),
      curve: Curves.easeOut,
      builder: (_, scale, child) => Transform.scale(scale: scale, child: child),
      child: child,
    );
  }
}

class _TileFace extends StatelessWidget {
  final int value;
  final double cell;

  const _TileFace(this.value, this.cell);

  static const _colors = {
    2: Color(0xFFE9ECFB),
    4: Color(0xFFC9D2FA),
    8: Color(0xFF8FB4FF),
    16: Color(0xFF5B8DF6),
    32: Color(0xFF7C6CFF),
    64: Color(0xFF9B4DEB),
    128: Color(0xFFD648B8),
    256: Color(0xFFF0476F),
    512: Color(0xFFF26B3A),
    1024: Color(0xFFF59A23),
    2048: Color(0xFFFFC531),
    4096: Color(0xFF35D0A5),
  };

  @override
  Widget build(BuildContext context) {
    final color = _colors[value] ?? const Color(0xFF20B8D8);
    final ink = color.computeLuminance() > .42
        ? const Color(0xFF1B2145)
        : Colors.white;
    return Container(
      padding: EdgeInsets.all(cell * .12),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color.lerp(color, Colors.white, .2)!, color],
        ),
        borderRadius: BorderRadius.circular(cell * .16),
      ),
      child: Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text('$value', style: AppText.display(cell * .42, color: ink)),
        ),
      ),
    );
  }
}
