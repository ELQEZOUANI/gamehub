import 'package:flutter/material.dart';

import '../games/2048/level_selection_screen.dart';
import '../games/memory/memory_screen.dart';
import '../games/quick_reaction/quick_reaction_screen.dart';
import '../games/rps/rps_screen.dart';
import '../games/simon_says/simon_says_screen.dart';
import '../games/sketch_it/sketch_it_setup_screen.dart';
import '../games/snake/snake_screen.dart';
import '../games/sudoku/sudoku_level_selection.dart';
import '../games/tic_tac_toe/mode_selection_screen.dart';
import '../games/tower_builder/tower_builder_screen.dart';
import '../games/word_guess/word_guess_screen.dart';
import '../services/game_prefs_service.dart';
import '../services/stats_service.dart';
import 'cosmic.dart';
import 'game_icon.dart';

class GameInfo {
  /// Also the name used by missions and by "last played".
  final String title;
  final String subtitle;
  final GameIconKind icon;
  final Color from;
  final Color to;
  final WidgetBuilder builder;

  /// One entry per set of statistics: 2048 has one for each board size.
  final Map<String, String> statIds;

  /// Win/lose games show wins instead of a best score.
  final bool countsWins;

  const GameInfo({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.from,
    required this.to,
    required this.builder,
    required this.statIds,
    this.countsWins = false,
  });

  int get gamesPlayed => statIds.keys
      .fold(0, (sum, id) => sum + StatsService().getGamesPlayed(gameID: id));

  int get best => statIds.keys.fold(0, (best, id) {
        final value = countsWins
            ? StatsService().getWins(gameID: id)
            : StatsService().getBestScore(gameID: id);
        return value > best ? value : best;
      });

  String get bestLabel => gamesPlayed == 0 && best == 0
      ? 'New'
      : countsWins
          ? '$best ${best == 1 ? 'win' : 'wins'}'
          : 'Best $best';
}

/// Every game of the app. Home, All Games and Profile are built from it.
final List<GameInfo> gameCatalog = [
  GameInfo(
    title: 'Tower Builder',
    subtitle: 'Stack it sky high',
    icon: GameIconKind.tower,
    from: const Color(0xFFFF9A6B),
    to: const Color(0xFFE5436E),
    builder: (_) => const TowerBuilderScreen(),
    statIds: const {StatsService.gameTowerBuilder: ''},
  ),
  GameInfo(
    title: '2048',
    subtitle: 'Slide and merge',
    icon: GameIconKind.tiles2048,
    from: const Color(0xFFFFC857),
    to: const Color(0xFFF07B3F),
    builder: (_) => const LevelSelection2048Screen(),
    statIds: const {
      'game_2048_3x3': '3x3',
      'game_2048_4x4': '4x4',
      'game_2048_5x5': '5x5',
    },
  ),
  GameInfo(
    title: 'Snake',
    subtitle: 'Eat, grow, survive',
    icon: GameIconKind.snake,
    from: const Color(0xFF4BE3A5),
    to: const Color(0xFF12907F),
    builder: (_) => const SnakeScreen(),
    statIds: const {StatsService.gameSnake: ''},
  ),
  GameInfo(
    title: 'Sudoku',
    subtitle: 'Fill the grid',
    icon: GameIconKind.sudoku,
    from: const Color(0xFF63C5FF),
    to: const Color(0xFF3563E0),
    builder: (_) => const SudokuLevelSelectionScreen(),
    statIds: const {StatsService.gameSudoku: ''},
  ),
  GameInfo(
    title: 'Memory Match',
    subtitle: 'Find the pairs',
    icon: GameIconKind.memory,
    from: const Color(0xFFB18CFF),
    to: const Color(0xFF6A3FD9),
    builder: (_) => const MemoryScreen(),
    statIds: const {StatsService.gameMemoryMatch: ''},
  ),
  GameInfo(
    title: 'Quick Reaction',
    subtitle: 'Think fast',
    icon: GameIconKind.reaction,
    from: const Color(0xFFFF8A7A),
    to: const Color(0xFFD9334F),
    builder: (_) => const QuickReactionScreen(),
    statIds: const {StatsService.gameQuickReaction: ''},
  ),
  GameInfo(
    title: 'Simon Says',
    subtitle: 'Repeat the pattern',
    icon: GameIconKind.simon,
    from: const Color(0xFF6E7BFF),
    to: const Color(0xFF38409F),
    builder: (_) => const SimonSaysScreen(),
    statIds: const {StatsService.gameSimonSays: ''},
  ),
  GameInfo(
    title: 'Word Guess',
    subtitle: 'Find the hidden word',
    icon: GameIconKind.wordGuess,
    from: const Color(0xFFFF8FC0),
    to: const Color(0xFFC03A92),
    builder: (_) => const WordGuessScreen(),
    statIds: const {StatsService.gameWordGuess: ''},
  ),
  GameInfo(
    title: 'Tic-Tac-Toe',
    subtitle: 'Three in a row',
    icon: GameIconKind.ticTacToe,
    from: const Color(0xFF5CE0E6),
    to: const Color(0xFF2077B8),
    builder: (_) => const ModeSelectionScreen(),
    statIds: const {StatsService.gameTicTacToe: ''},
    countsWins: true,
  ),
  GameInfo(
    title: 'Rock Paper Scissors',
    subtitle: 'Beat the bot',
    icon: GameIconKind.rps,
    from: const Color(0xFFFFB36B),
    to: const Color(0xFFC9572B),
    builder: (_) => const RpsScreen(),
    statIds: const {StatsService.gameRockPaperScissors: ''},
    countsWins: true,
  ),
  GameInfo(
    title: 'Sketch It!',
    subtitle: 'Draw with friends',
    icon: GameIconKind.sketch,
    from: const Color(0xFF9BE15D),
    to: const Color(0xFF2E9E5B),
    builder: (_) => const SketchItSetupScreen(),
    statIds: const {StatsService.gameSketchIt: ''},
  ),
];

GameInfo? findGame(String? title) {
  for (final game in gameCatalog) {
    if (game.title == title) return game;
  }
  return null;
}

bool _opening = false;

/// Opens a game once, even if the tile is tapped twice quickly. [resume] goes
/// straight to a game in progress instead of the first screen.
Future<void> openGame(BuildContext context, GameInfo game,
    {WidgetBuilder? resume}) async {
  if (_opening) return;
  _opening = true;
  final navigator = Navigator.of(context);
  try {
    await GamePrefsService.setLastPlayedGame(game.title);
    if (!navigator.mounted) return;
    final closed = navigator
        .push(gameRoute<void>(Builder(builder: resume ?? game.builder)));
    _opening = false;
    await closed;
  } finally {
    _opening = false;
  }
}
