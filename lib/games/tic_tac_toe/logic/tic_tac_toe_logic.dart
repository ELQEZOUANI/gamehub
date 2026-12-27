import 'dart:math';

import 'models.dart';

/// Rules and bot of Tic-Tac-Toe. The bot always plays 'O'.
class TicTacToeLogic {
  static const lines = [
    [0, 1, 2], [3, 4, 5], [6, 7, 8], //
    [0, 3, 6], [1, 4, 7], [2, 5, 8], //
    [0, 4, 8], [2, 4, 6],
  ];

  static List<int>? winningLine(List<String> board) {
    for (final line in lines) {
      final mark = board[line[0]];
      if (mark.isNotEmpty &&
          mark == board[line[1]] &&
          mark == board[line[2]]) {
        return line;
      }
    }
    return null;
  }

  static String? winner(List<String> board) {
    final line = winningLine(board);
    return line == null ? null : board[line.first];
  }

  static int botMove(
      List<String> board, BotDifficulty difficulty, Random random) {
    final empty = [
      for (var i = 0; i < 9; i++)
        if (board[i].isEmpty) i,
    ];
    int? completing(String mark) {
      for (final i in empty) {
        final next = [...board]..[i] = mark;
        if (winner(next) == mark) return i;
      }
      return null;
    }

    int any() => empty[random.nextInt(empty.length)];
    return switch (difficulty) {
      BotDifficulty.easy => any(),
      BotDifficulty.medium => completing('O') ?? completing('X') ?? any(),
      BotDifficulty.hard => _best([...board], empty),
    };
  }

  static int _best(List<String> board, List<int> empty) {
    var bestMove = empty.first;
    var bestValue = -100;
    for (final i in empty) {
      board[i] = 'O';
      final value = _minimax(board, 1, false);
      board[i] = '';
      if (value > bestValue) {
        bestValue = value;
        bestMove = i;
      }
    }
    return bestMove;
  }

  static int _minimax(List<String> board, int depth, bool botTurn) {
    final won = winner(board);
    if (won == 'O') return 10 - depth;
    if (won == 'X') return depth - 10;
    if (!board.contains('')) return 0;
    var best = botTurn ? -100 : 100;
    for (var i = 0; i < 9; i++) {
      if (board[i].isNotEmpty) continue;
      board[i] = botTurn ? 'O' : 'X';
      final value = _minimax(board, depth + 1, !botTurn);
      board[i] = '';
      best = botTurn ? max(best, value) : min(best, value);
    }
    return best;
  }
}
