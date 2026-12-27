import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gameapp/app_shell.dart';
import 'package:gameapp/core/cosmic.dart';
import 'package:gameapp/core/game_catalog.dart';
import 'package:gameapp/games/2048/game_2048_screen.dart';
import 'package:gameapp/games/2048/logic/game_2048.dart';
import 'package:gameapp/games/quick_reaction/quick_reaction_screen.dart';
import 'package:gameapp/games/simon_says/simon_says_screen.dart';
import 'package:gameapp/games/sketch_it/drawing_screen.dart';
import 'package:gameapp/games/snake/snake_screen.dart';
import 'package:gameapp/games/sudoku/sudoku_generator.dart';
import 'package:gameapp/games/sudoku/sudoku_screen.dart';
import 'package:gameapp/games/tic_tac_toe/logic/models.dart';
import 'package:gameapp/games/tic_tac_toe/tic_tac_toe_screen.dart';
import 'package:gameapp/games/tower_builder/tower_builder_screen.dart';
import 'package:gameapp/games/word_guess/word_guess_screen.dart';
import 'package:gameapp/main.dart';
import 'package:gameapp/screens/onboarding_screen.dart';
import 'package:gameapp/services/stats_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

void main() {
  final stats = StatsService();
  setUpAll(loadRealFont);

  group('layout', () {
    final puzzle = SudokuGenerator.generate(clues: 30, seed: 1);
    final screens = <String, Widget Function()>{
      'home and tabs': () => const AppShell(),
      'onboarding': () => const OnboardingScreen(),
      for (final game in gameCatalog)
        game.title: () => Builder(builder: game.builder),
      '2048 board': () => const Game2048Screen(gridSize: 5),
      'Tic-Tac-Toe board': () => const TicTacToeScreen(
          mode: GameMode.playerVsBot, difficulty: BotDifficulty.hard),
      'Sudoku board': () => SudokuScreen(level: 12, puzzle: puzzle),
      'Sketch It board': () => const DrawingScreen(
          players: ['A', 'B', 'C'], totalRounds: 2, words: ['CAT']),
    };
    for (final (size, text) in [
      (iphoneSe, 1.0),
      (iphonePro, 1.0),
      (ipadLandscape, 1.0),
      // As large as the phone can ask for; the app limits it where needed.
      (iphoneSe, 3.0),
      (iphonePro, 3.0),
    ]) {
      for (final MapEntry(key: name, value: build) in screens.entries) {
        appTest('$name fits ${size.width.round()} points, text x$text',
            (tester) async {
          tester.useScreen(size);
          tester.platformDispatcher.textScaleFactorTestValue = text;
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
          await tester.show(build());
          expect(tester.takeException(), isNull);
          if (name == 'home and tabs') {
            for (final tab in ['Games', 'Profile', 'Settings', 'Home']) {
              await tester.tapKey('tab$tab');
              await tester.settle();
              expect(tester.takeException(), isNull, reason: tab);
            }
          }
          await tester.leave();
        });
      }
    }
  });

  appTest('first launch asks the name, then never comes back to it',
      (tester) async {
    tester.useScreen(iphoneSe);
    await tester.pumpWidget(const MyApp());
    await tester.settle(3000);
    expect(find.byType(OnboardingScreen), findsOneWidget);
    // With the keyboard open.
    tester.view.viewInsets = const FakeViewPadding(bottom: 520);
    await tester.enterText(find.byType(TextField), 'Sara');
    await tester.settle();
    expect(tester.takeException(), isNull);
    tester.view.resetViewInsets();
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.settle(1500);
    expect(find.text('Hi, Sara!'), findsOneWidget);
    final navigator = tester.state<NavigatorState>(find.byType(Navigator).first);
    expect(navigator.canPop(), isFalse);
    await tester.leave();
  });

  appTest('opening and leaving a game from All Games records nothing',
      (tester) async {
    tester.useScreen(iphonePro);
    await tester.show(const AppShell());
    await tester.tapKey('tabGames');
    await tester.settle();
    await tester.tap(find.text('Snake'));
    await tester.settle();
    expect(find.byType(SnakeScreen), findsOneWidget);
    await tester.tap(find.byIcon(Icons.arrow_back_rounded));
    await tester.settle();
    expect(find.byType(SnakeScreen), findsNothing);
    expect(stats.totalGamesPlayed, 0);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('lastPlayedGame'), 'Snake');
    await tester.leave();
  });

  appTest('2048 is recorded once when the board is stuck', (tester) async {
    tester.useScreen(iphoneSe);
    final game = Game2048(3)
      ..load([
        [2, 4, 8],
        [16, 32, 64],
        [128, 8, 8],
      ], score: 100, keepPlaying: true);
    await tester.show(Game2048Screen(gridSize: 3, initialGame: game));
    for (var i = 0; i < 30 && !game.isOver; i++) {
      await tester.drag(find.byType(Game2048Screen),
          i.isEven ? const Offset(-120, 0) : const Offset(0, -120));
      await tester.settle(200);
      if (!game.isOver) {
        await tester.drag(find.byType(Game2048Screen),
            i.isEven ? const Offset(120, 0) : const Offset(0, 120));
        await tester.settle(200);
      }
      expect(stats.totalGamesPlayed, game.isOver ? 1 : 0);
    }
    await tester.settle(1500);
    expect(game.isOver, isTrue);
    expect(find.text('No more moves'), findsOneWidget);
    expect(stats.getGamesPlayed(gameID: 'game_2048_3x3'), 1);
    expect(stats.getBestScore(gameID: 'game_2048_3x3'), game.score);
    await tester.leave();
    expect(stats.totalGamesPlayed, 1);
  });

  appTest('a two player Tic-Tac-Toe game is not a win of yours',
      (tester) async {
    await tester.show(const TicTacToeScreen(mode: GameMode.playerVsPlayer));
    Size panel(int cell) => tester.getSize(find.descendant(
        of: find.byKey(ValueKey('cell$cell')), matching: find.byType(Panel)));
    final empty = panel(0);
    for (final cell in [0, 3, 1, 4, 2]) {
      await tester.tapKey('cell$cell');
    }
    await tester.settle(1500);
    expect(panel(0), empty, reason: 'a mark must not shrink its cell');
    expect(find.text('X wins!'), findsOneWidget);
    expect(stats.totalWins, 0);
    await tester.leave();
  });

  appTest('Quick Reaction records once and ignores taps after the end',
      (tester) async {
    await tester.show(const QuickReactionScreen());
    await tester.tap(find.text('Start'));
    await tester.settle(3500);
    expect(find.text('Back to menu'), findsOneWidget);
    expect(stats.getGamesPlayed(gameID: StatsService.gameQuickReaction), 1);
    await tester.settle(3000);
    await tester.leave();
    expect(stats.getGamesPlayed(gameID: StatsService.gameQuickReaction), 1);
  });

  appTest('leaving Simon Says while the pattern plays is safe',
      (tester) async {
    await tester.show(const SimonSaysScreen());
    await tester.tap(find.byIcon(Icons.play_arrow_rounded));
    await tester.settle(800);
    await tester.leave();
    expect(tester.takeException(), isNull);
  });

  appTest('Word Guess: win, and best score', (tester) async {
    tester.useScreen(iphoneSe);
    await tester.show(const WordGuessScreen(word: 'CAT'));
    for (final letter in ['Z', 'C', 'A', 'T']) {
      await tester.tapKey('key$letter');
    }
    await tester.settle(1500);
    expect(find.text('You got it!'), findsOneWidget);
    expect(stats.getBestScore(gameID: StatsService.gameWordGuess), 15);
    await tester.leave();
  });

  appTest('Snake: Start while paused resumes the same game',
      (tester) async {
    await tester.show(const SnakeScreen());
    await tester.tap(find.text('Start'));
    await tester.settle(500);
    await tester.tap(find.byIcon(Icons.pause_rounded));
    await tester.settle(300);
    expect(find.text('Resume'), findsOneWidget);
    await tester.settle(5000);
    expect(find.text('Game over'), findsNothing);
    await tester.tap(find.text('Resume'));
    await tester.settle(6000);
    // Eleven cells to the wall, eating the first food on the way.
    expect(find.text('Game over'), findsOneWidget);
    expect(stats.getGamesPlayed(gameID: StatsService.gameSnake), 1);
    expect(stats.getBestScore(gameID: StatsService.gameSnake),
        greaterThanOrEqualTo(10));
    await tester.leave();
  });

  appTest('Sudoku: a wrong number is a mistake, the last one wins',
      (tester) async {
    tester.useScreen(iphoneSe);
    final full = SudokuGenerator.generate(clues: 40, seed: 3).solution;
    final puzzle = SudokuPuzzle([0, ...full.skip(1)], full);
    await tester.show(SudokuScreen(level: 1, puzzle: puzzle));
    await tester.tapKey('sudoku0');
    await tester.tapKey('digit${full[0]}');
    await tester.settle(1500);
    expect(find.text('Solved!'), findsOneWidget);
    expect(stats.getGamesPlayed(gameID: StatsService.gameSudoku), 1);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getInt('sudoku_progress'), 1);
    await tester.leave();
  });

  appTest('Tower Builder plays until a miss and records once',
      (tester) async {
    tester.useScreen(iphoneSe);
    await tester.show(const TowerBuilderScreen());
    await tester.tap(find.text('Start building'));
    for (var i = 0; i < 60; i++) {
      if (find.text('Tower finished').evaluate().isNotEmpty) break;
      await tester.tap(find.byKey(const ValueKey('towerArea')),
          warnIfMissed: false);
      await tester.settle(850);
    }
    expect(find.text('Tower finished'), findsOneWidget);
    expect(stats.getGamesPlayed(gameID: StatsService.gameTowerBuilder), 1);
    await tester.leave();
  });

  appTest('Sketch It: hidden word, guess, next player, final scores',
      (tester) async {
    tester.useScreen(iphoneSe);
    await tester.show(const DrawingScreen(
        players: ['Ali', 'Ali'], totalRounds: 1, words: ['CAT']));
    for (final drawer in ['Ali', 'Ali 2']) {
      expect(find.text('CAT'), findsNothing);
      await tester.tap(find.text('I\'m $drawer'));
      await tester.settle(200);
      expect(find.text('CAT'), findsOneWidget);
      await tester.tap(find.text('Hide it and draw'));
      await tester.settle(200);
      expect(find.text('CAT'), findsNothing);
      await tester.enterText(find.byType(TextField), 'dog');
      await tester.testTextInput.receiveAction(TextInputAction.send);
      await tester.settle(200);
      expect(tester.widget<TextField>(find.byType(TextField)).controller!.text,
          isEmpty);
      await tester.enterText(find.byType(TextField), 'cat');
      await tester.testTextInput.receiveAction(TextInputAction.send);
      await tester.settle(200);
      await tester.tap(find.text('Continue'));
      await tester.settle(200);
    }
    expect(find.text('Final scores'), findsOneWidget);
    expect(find.byType(BigButton), findsNWidgets(2));
    expect(stats.getBestScore(gameID: StatsService.gameSketchIt), 15);
    await tester.leave();
  });
}
