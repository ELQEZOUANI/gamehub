import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../../core/app_theme.dart';
import '../../core/cosmic.dart';
import '../../core/fx.dart';
import '../../core/game_results.dart';
import '../../core/motion.dart';
import '../../services/stats_service.dart';
import 'logic/models.dart';
import 'logic/tic_tac_toe_logic.dart';

class TicTacToeScreen extends StatefulWidget {
  final GameMode mode;
  final BotDifficulty? difficulty;

  const TicTacToeScreen({super.key, required this.mode, this.difficulty});

  @override
  State<TicTacToeScreen> createState() => _TicTacToeScreenState();
}

class _TicTacToeScreenState extends State<TicTacToeScreen> {
  static const _xColor = AppColors.teal;
  static const _oColor = AppColors.coral;

  final _random = Random();
  List<String> _board = List.filled(9, '');
  bool _xTurn = true;
  bool _over = false;
  List<int>? _line;
  Timer? _timer;
  int _xWins = 0;
  int _oWins = 0;

  bool get _vsBot => widget.mode == GameMode.playerVsBot;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _newGame() {
    _timer?.cancel();
    setState(() {
      _board = List.filled(9, '');
      _xTurn = true;
      _over = false;
      _line = null;
    });
  }

  void _tap(int index) {
    if (_over || _board[index].isNotEmpty || (_vsBot && !_xTurn)) return;
    _place(index);
    if (!_over && _vsBot) {
      _timer = Timer(const Duration(milliseconds: 550), () {
        _place(TicTacToeLogic.botMove(
            _board, widget.difficulty ?? BotDifficulty.easy, _random));
      });
    }
  }

  void _place(int index) {
    Fx.click();
    setState(() {
      _board[index] = _xTurn ? 'X' : 'O';
      _xTurn = !_xTurn;
    });
    final winner = TicTacToeLogic.winner(_board);
    if (winner == null && _board.contains('')) return;

    setState(() {
      _over = true;
      _line = TicTacToeLogic.winningLine(_board);
      if (winner == 'X') _xWins++;
      if (winner == 'O') _oWins++;
    });
    // With two people on one device there is no "you": the game counts for
    // missions but not as your win or loss.
    unawaited(GameResults.record(
      gameTitle: 'Tic-Tac-Toe',
      statId: StatsService.gameTicTacToe,
      score: _vsBot && winner == 'X' ? 1 : 0,
      countInStats: _vsBot,
    ));
    _timer = Timer(const Duration(milliseconds: 900), () => _showEnd(winner));
  }

  void _showEnd(String? winner) {
    final youWon = winner == 'X' || (winner != null && !_vsBot);
    youWon ? Fx.good() : Fx.bad();
    showResultDialog(
      context,
      title: switch (winner) {
        null => 'It\'s a draw',
        'X' => _vsBot ? 'You win!' : 'X wins!',
        _ => _vsBot ? 'Bot wins' : 'O wins!',
      },
      message: winner == 'O' && _vsBot ? 'So close. Try again!' : null,
      celebrate: youWon,
      color: winner == 'O' ? _oColor : _xColor,
      actions: [
        ResultAction('Play again', _newGame, icon: Icons.replay_rounded),
        ResultAction('Back to menu', () => Navigator.of(context).pop()),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final level = switch (widget.difficulty) {
      BotDifficulty.medium => 'Medium bot',
      BotDifficulty.hard => 'Hard bot',
      _ => 'Easy bot',
    };
    return GameScaffold(
      title: _vsBot ? level : '2 players',
      accent: AppColors.coral,
      actions: [
        RoundIconButton(
            icon: Icons.refresh_rounded, label: 'New game', onTap: _newGame),
      ],
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                  child: _player(_vsBot ? 'You' : 'X', 'X', _xWins, _xTurn)),
              const SizedBox(width: 12),
              Expanded(
                  child: _player(_vsBot ? 'Bot' : 'O', 'O', _oWins, !_xTurn)),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            _over
                ? 'Game over'
                : _vsBot
                    ? (_xTurn ? 'Your turn' : 'Bot is thinking…')
                    : '${_xTurn ? 'X' : 'O'} to play',
            style: AppText.display(20, color: AppColors.muted),
          ),
          Expanded(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: AspectRatio(
                  aspectRatio: 1,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Column(
                        children: [
                          for (var r = 0; r < 3; r++)
                            Expanded(
                              child: Row(
                                children: [
                                  for (var c = 0; c < 3; c++)
                                    Expanded(child: _cell(r * 3 + c)),
                                ],
                              ),
                            ),
                        ],
                      ),
                      if (_line != null)
                        IgnorePointer(
                          child: TweenAnimationBuilder<double>(
                            tween: Tween(begin: 0, end: 1),
                            duration: context.motion(420),
                            curve: Curves.easeOutCubic,
                            builder: (_, t, __) =>
                                CustomPaint(painter: _LinePainter(_line!, t)),
                          ),
                        ),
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

  Widget _player(String name, String mark, int wins, bool active) {
    return AnimatedOpacity(
      duration: context.motion(200),
      opacity: active || _over ? 1 : .55,
      child: Panel(
        tint: active && !_over ? (mark == 'X' ? _xColor : _oColor) : null,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          children: [
            SizedBox.square(
                dimension: 26, child: CustomPaint(painter: _MarkPainter(mark, 1))),
            const SizedBox(width: 10),
            Expanded(
              child: Text(name,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.body(15, weight: FontWeight.w600)),
            ),
            Text('$wins', style: AppText.display(22)),
          ],
        ),
      ),
    );
  }

  Widget _cell(int index) {
    final mark = _board[index];
    return Semantics(
      button: true,
      label: 'Cell ${index + 1}, ${mark.isEmpty ? 'empty' : mark}',
      child: GestureDetector(
        key: ValueKey('cell$index'),
        behavior: HitTestBehavior.opaque,
        onTap: () => _tap(index),
        child: Padding(
          padding: const EdgeInsets.all(5),
          child: Panel(
            padding: EdgeInsets.zero,
            child: SizedBox.expand(
              child: mark.isEmpty
                  ? null
                  : TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0, end: 1),
                      duration: context.motion(280),
                      curve: Curves.easeOut,
                      builder: (_, t, __) => FractionallySizedBox(
                        widthFactor: .52,
                        heightFactor: .52,
                        child: CustomPaint(painter: _MarkPainter(mark, t)),
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Draws an X or an O as if by hand, [t] being how much is drawn.
class _MarkPainter extends CustomPainter {
  final String mark;
  final double t;

  _MarkPainter(this.mark, this.t);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = w * .2
      ..color = mark == 'X'
          ? _TicTacToeScreenState._xColor
          : _TicTacToeScreenState._oColor;
    if (mark == 'O') {
      canvas.drawArc((Offset.zero & size).deflate(w * .06), -pi / 2,
          2 * pi * t, false, paint);
      return;
    }
    final first = (t * 2).clamp(0.0, 1.0);
    final second = (t * 2 - 1).clamp(0.0, 1.0);
    canvas.drawLine(Offset.zero, Offset(w * first, w * first), paint);
    if (second > 0) {
      canvas.drawLine(
          Offset(w, 0), Offset(w - w * second, w * second), paint);
    }
  }

  @override
  bool shouldRepaint(_MarkPainter old) => old.t != t || old.mark != mark;
}

class _LinePainter extends CustomPainter {
  final List<int> line;
  final double t;

  _LinePainter(this.line, this.t);

  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.width / 3;
    Offset center(int i) =>
        Offset((i % 3 + .5) * cell, (i ~/ 3 + .5) * cell);
    final a = center(line.first), b = center(line.last);
    final reach = (b - a) / (b - a).distance * cell * .32;
    canvas.drawLine(
      a - reach,
      Offset.lerp(a - reach, b + reach, t)!,
      Paint()
        ..color = Colors.white.withValues(alpha: .95)
        ..strokeWidth = cell * .09
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_LinePainter old) => old.t != t;
}
