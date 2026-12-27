import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:ui' show Tristate;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gameapp/app_shell.dart';
import 'package:gameapp/core/app_theme.dart';
import 'package:gameapp/core/cosmic.dart';
import 'package:gameapp/core/game_results.dart';
import 'package:gameapp/games/2048/game_2048_screen.dart';
import 'package:gameapp/games/2048/logic/game_2048.dart';
import 'package:gameapp/games/memory/memory_screen.dart';
import 'package:gameapp/games/quick_reaction/quick_reaction_logic.dart';
import 'package:gameapp/games/quick_reaction/quick_reaction_screen.dart';
import 'package:gameapp/games/simon_says/simon_says_screen.dart';
import 'package:gameapp/games/sketch_it/drawing_screen.dart';
import 'package:gameapp/games/sketch_it/sketch_it_setup_screen.dart';
import 'package:gameapp/games/snake/snake_screen.dart';
import 'package:gameapp/games/sudoku/sudoku_generator.dart';
import 'package:gameapp/games/sudoku/sudoku_level_selection.dart';
import 'package:gameapp/games/sudoku/sudoku_screen.dart';
import 'package:gameapp/games/tower_builder/tower_builder_screen.dart';
import 'package:gameapp/games/word_guess/word_guess_screen.dart';
import 'package:gameapp/models/mission.dart';
import 'package:gameapp/models/mission_type.dart';
import 'package:gameapp/services/mission_service.dart';
import 'package:gameapp/services/stats_service.dart';
import 'package:gameapp/services/sudoku_save_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

void main() {
  final stats = StatsService();
  setUpAll(loadRealFont);

  appTest('Share points at its button on iPad', (tester) async {
    tester.useScreen(ipadLandscape);
    Map<Object?, Object?>? sent;
    const channel = MethodChannel('dev.fluttercommunity.plus/share');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel,
        (call) async {
      sent = call.arguments as Map;
      return '';
    });
    await tester.show(const AppShell());
    await tester.tapKey('tabSettings');
    await tester.settle();
    final button = find.ancestor(
        of: find.text('Share Game Hub'), matching: find.byType(Pressable));
    await tester.tap(button);
    await tester.settle();
    final origin = Rect.fromLTWH(
        sent!['originX']! as double,
        sent!['originY']! as double,
        sent!['originWidth']! as double,
        sent!['originHeight']! as double);
    expect(origin.height, lessThan(150));
    expect(origin.contains(tester.getCenter(button)), isTrue);
    await tester.leave();
  });

  group('2048', () {
    Game2048 running() => Game2048(3)
      ..load([
        [2, 4, 8],
        [16, 32, 64],
        [0, 0, 0],
      ], score: 100);

    appTest('New game asks before it ends a running game', (tester) async {
      final game = running();
      await tester.show(Game2048Screen(gridSize: 3, initialGame: game));
      await tester.tap(find.text('New game'));
      await tester.settle();
      expect(find.text('Start a new game?'), findsOneWidget);
      await tester.tap(find.text('Keep playing'));
      await tester.settle();
      expect(game.score, 100);
      expect(stats.totalGamesPlayed, 0);

      await tester.tap(find.text('New game'));
      await tester.settle();
      await tester.tap(find.widgetWithText(FilledButton, 'New game'));
      await tester.settle();
      expect(game.score, 0);
      expect(stats.getBestScore(gameID: 'game_2048_3x3'), 100);

      // Nothing to lose on a fresh board.
      await tester.tap(find.text('New game'));
      await tester.settle();
      expect(find.text('Start a new game?'), findsNothing);
      await tester.leave();
    });

    appTest('New game right after the end is not covered by "No more moves"',
        (tester) async {
      // Left is the only move, and fills the board without a pair.
      final game = Game2048(3, random: _FirstRandom())
        ..load([
          [16, 8, 16],
          [32, 64, 32],
          [0, 128, 256],
        ], score: 100, keepPlaying: true);
      await tester.show(Game2048Screen(gridSize: 3, initialGame: game));
      await tester.drag(find.byType(Game2048Screen), const Offset(-120, 0));
      await tester.pump(const Duration(milliseconds: 100));
      expect(game.isOver, isTrue);
      await tester.tap(find.text('New game'));
      await tester.settle(2000);
      expect(find.text('No more moves'), findsNothing);
      expect(game.tiles, hasLength(2));
      expect(stats.totalGamesPlayed, 1);
      // The new game can be played.
      for (final way in const [Offset(-120, 0), Offset(0, -120), Offset(120, 0)]) {
        await tester.drag(find.byType(Game2048Screen), way);
        await tester.settle(200);
      }
      expect(game.tiles.length + game.score, greaterThan(2));
      await tester.leave();
    });
  });

  group('Sudoku', () {
    final puzzle = SudokuGenerator.generate(clues: 40, seed: 3);
    final empty = [
      for (var i = 0; i < 81; i++)
        if (puzzle.clues[i] == 0) i,
    ];
    int wrongFor(int cell) => puzzle.solution[cell] % 9 + 1;

    appTest('a game that was left goes on exactly where it was',
        (tester) async {
      tester.useScreen(iphoneSe);
      await tester.show(SudokuScreen(level: 5, puzzle: puzzle));
      await tester.settle(3000);
      await tester.tapKey('sudoku${empty[0]}');
      await tester.tapKey('digit${wrongFor(empty[0])}');
      await tester.tapKey('digit${puzzle.solution[empty[0]]}');
      await tester.tapKey('sudoku${empty[1]}');
      await tester.tap(find.text('Hint'));
      await tester.pump();
      await tester.tapKey('sudoku${empty[2]}');
      await tester.tap(find.text('Notes'));
      await tester.pump();
      await tester.tapKey('digit${puzzle.solution[empty[2]]}');
      final time = tester.stat('TIME');
      expect(time, isNot('0:00'));
      await tester.leave();

      final saved = (await SudokuSaveService.load(5))!;
      expect(saved.puzzle.clues, puzzle.clues);
      expect(saved.notes[empty[2]], {puzzle.solution[empty[2]]});
      expect(saved.hints, 1);

      // Without a puzzle of its own: only the saved one can appear.
      await tester.pumpWidget(MaterialApp(
          theme: buildAppTheme(), home: const SudokuScreen(level: 5)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(tester.stat('TIME'), time);
      expect(tester.stat('MISTAKES'), '1');
      expect(tester.stat('LEFT'), '${empty.length - 2}');
      await tester.leave();
    });

    appTest('a finished game is not kept', (tester) async {
      final almost = SudokuPuzzle(
          [0, 0, ...puzzle.solution.skip(2)], puzzle.solution);
      await tester.show(SudokuScreen(level: 1, puzzle: almost));
      await tester.tapKey('sudoku0');
      await tester.tapKey('digit${puzzle.solution[0]}');
      await tester.settle(200);
      expect(await SudokuSaveService.load(1), isNotNull);
      await tester.tapKey('sudoku1');
      await tester.tapKey('digit${puzzle.solution[1]}');
      await tester.settle(1500);
      expect(find.text('Solved!'), findsOneWidget);
      await tester.leave();
      expect(await SudokuSaveService.load(1), isNull);
      expect(await SudokuSaveService.lastUnfinishedLevel(), isNull);
    });

    appTest('New puzzle asks before it replaces a started one',
        (tester) async {
      await tester.show(SudokuScreen(level: 1, puzzle: puzzle));
      await tester.tapKey('sudoku${empty[0]}');
      await tester.tapKey('digit${wrongFor(empty[0])}');
      await tester.tap(find.byIcon(Icons.refresh_rounded));
      await tester.settle();
      expect(find.text('Start a new puzzle?'), findsOneWidget);
      await tester.tap(find.text('Keep playing'));
      await tester.settle();
      expect(tester.stat('MISTAKES'), '1');
      await tester.tap(find.byIcon(Icons.refresh_rounded));
      await tester.settle();
      await tester.tap(find.text('New puzzle'));
      await tester.settle();
      expect(tester.stat('MISTAKES'), '0');
      await tester.leave();
      expect(await SudokuSaveService.load(1), isNull);
    });

    test('a damaged save is ignored', () async {
      final good = SudokuSave(puzzle: puzzle, cells: puzzle.clues).encode(2);
      final json = jsonDecode(good) as Map<String, dynamic>;
      for (final bad in [
        'x',
        '{}',
        jsonEncode({...json, 'cells': [1, 2]}),
        jsonEncode({...json, 'seconds': 'ten'}),
        jsonEncode({...json, 'cells': List.filled(81, 0)}),
        jsonEncode({...json, 'cells': puzzle.solution}),
      ]) {
        SharedPreferences.setMockInitialValues({'sudoku_game_2': bad});
        expect(await SudokuSaveService.load(2), isNull, reason: bad);
      }
      SharedPreferences.setMockInitialValues({'sudoku_game_2': good});
      expect(await SudokuSaveService.load(2), isNotNull);
    });

    test('a slow Expert puzzle is worth more than any Easy one', () {
      int score(SudokuDifficulty d, int minutes, {int hints = 0}) =>
          d.score(seconds: minutes * 60, hints: hints);
      final bestEasy = score(SudokuDifficulty.easy, 0);
      expect(bestEasy, 500);
      expect(score(SudokuDifficulty.expert, 0), 2000);
      expect(score(SudokuDifficulty.expert, 33), greaterThan(bestEasy));
      expect(score(SudokuDifficulty.expert, 600), greaterThan(bestEasy));
      for (final minutes in [0, 5, 20, 60, 300]) {
        final scores = [
          for (final d in SudokuDifficulty.values) score(d, minutes),
        ];
        expect(scores, [...scores]..sort());
      }
      expect(score(SudokuDifficulty.expert, 10),
          greaterThan(score(SudokuDifficulty.expert, 20)));
      expect(score(SudokuDifficulty.expert, 5, hints: 50), 50);
    });

    appTest('number buttons are at least 44 points on iPhone SE',
        (tester) async {
      tester.useScreen(iphoneSe);
      await tester.show(SudokuScreen(level: 1, puzzle: puzzle));
      for (var digit = 1; digit <= 9; digit++) {
        final size = tester.getSize(find.byKey(ValueKey('digit$digit')));
        expect(size.shortestSide, greaterThanOrEqualTo(44));
      }
      // And the board did not pay for it.
      expect(tester.getSize(find.byKey(const ValueKey('sudoku0'))).width,
          greaterThan(36));
      await tester.leave();
    });
  });

  group('Continue on Home', () {
    final puzzle = SudokuGenerator.generate(clues: 40, seed: 3);
    final today = DateTime.now().toIso8601String().substring(0, 10);

    Future<void> home(WidgetTester tester, String last,
        [Map<String, Object> more = const {}]) async {
      await resetApp({
        'lastPlayedGame': last,
        'lastChallengeDate': today,
        'dailyChallengeGame': 'Snake',
        ...more,
      });
      await tester.show(const AppShell());
    }

    appTest('opens the unfinished Sudoku itself', (tester) async {
      await home(tester, 'Sudoku', {
        'sudoku_game_4':
            SudokuSave(puzzle: puzzle, cells: puzzle.clues, seconds: 95)
                .encode(4),
        'sudoku_game_last_level': 4,
      });
      await tester.tap(find.text('Continue'));
      await tester.settle(500);
      expect(find.byType(SudokuLevelSelectionScreen), findsNothing);
      expect(find.textContaining('Level 4'), findsOneWidget);
      expect(tester.stat('TIME'), startsWith('1:3'));
      await tester.leave();
    });

    appTest('opens the 2048 board that was played last', (tester) async {
      String board(int score) => jsonEncode({
            'grid': [
              [2, 4, 8],
              [0, 0, 0],
              [0, 0, 0],
            ],
            'score': score,
          });
      await home(tester, '2048',
          {'gameState3x3': board(12), 'gameStateLastSize': 3});
      await tester.tap(find.text('Continue'));
      await tester.settle();
      expect(tester.stat('SCORE'), '12');
      await tester.leave();
    });

    appTest('is not shown when there is nothing to continue', (tester) async {
      for (final title in ['Sudoku', '2048', 'Memory Match', 'Sketch It!']) {
        await home(tester, title);
        expect(find.text('Continue'), findsNothing, reason: title);
        expect(find.text(title), findsWidgets);
        await tester.leave();
      }
    });
  });

  group('Control Center pauses', () {
    appTest('Quick Reaction, and resuming shows a new cue', (tester) async {
      await tester.show(const QuickReactionScreen());
      await tester.tap(find.text('Start'));
      await tester.settle(300);
      await tester.openControlCenter();
      await tester.settle(6000);
      expect(find.text('Resume'), findsOneWidget);
      expect(find.text('RED'), findsNothing, reason: 'cue must be hidden');
      await tester.closeControlCenter();
      await tester.settle(6000);
      expect(find.text('Time\'s up!'), findsNothing);
      await tester.tap(find.text('Resume'));
      await tester.settle(300);
      expect(find.text('RED'), findsOneWidget);
      await tester.settle(3000);
      expect(find.text('Time\'s up!'), findsOneWidget);
      expect(stats.totalGamesPlayed, 1);
      await tester.leave();
    });

    test('a pause gives no extra thinking time', () {
      const limit = Duration(milliseconds: 1800);
      expect(QuickReactionLogic.resumeAt(.2, limit), .2);
      expect(QuickReactionLogic.resumeAt(.99, limit), .5);
      expect(QuickReactionLogic.resumeAt(.4, QuickReactionLogic.fastest), 0);
    });

    appTest('Memory Match, hiding the cards', (tester) async {
      await tester.show(const MemoryScreen());
      await tester.settle(2000);
      await tester.openControlCenter();
      final time = tester.stat('TIME');
      await tester.settle(20000);
      expect(tester.stat('TIME'), time);
      expect(find.byKey(const ValueKey('card0')), findsNothing);
      await tester.closeControlCenter();
      await tester.settle(5000);
      expect(tester.stat('TIME'), time);
      await tester.tap(find.text('Resume'));
      await tester.settle(2000);
      expect(tester.stat('TIME'), isNot(time));
      await tester.leave();
    });

    appTest('Memory Match, without winning time by pausing often',
        (tester) async {
      await tester.show(const MemoryScreen());
      final before = int.parse(tester.stat('TIME').replaceAll('s', ''));
      for (var i = 0; i < 10; i++) {
        await tester.settle(900);
        await tester.openControlCenter();
        await tester.closeControlCenter();
        await tester.tap(find.text('Resume'));
        await tester.pump();
      }
      final after = int.parse(tester.stat('TIME').replaceAll('s', ''));
      expect(before - after, greaterThanOrEqualTo(7));
      await tester.leave();
    });

    appTest('Sudoku, and saves it', (tester) async {
      final puzzle = SudokuGenerator.generate(clues: 40, seed: 3);
      await tester.show(SudokuScreen(level: 1, puzzle: puzzle));
      await tester.tap(find.text('Hint'));
      await tester.settle(2000);
      await tester.openControlCenter();
      final time = tester.stat2('Time');
      await tester.settle(9000);
      expect(tester.stat2('Time'), time);
      expect(await SudokuSaveService.load(1), isNotNull);
      await tester.closeControlCenter();
      await tester.tap(find.text('Resume'));
      await tester.settle(2000);
      expect(find.byKey(const ValueKey('sudoku0')), findsOneWidget);
      await tester.leave();
    });

    appTest('Sketch It, hiding the drawing', (tester) async {
      tester.useScreen(iphoneSe);
      await tester.show(const DrawingScreen(
          players: ['Ali', 'Mia'], totalRounds: 1, words: ['CAT']));
      await tester.tap(find.text('I\'m Ali'));
      await tester.settle(200);
      await tester.tap(find.text('Hide it and draw'));
      await tester.settle(3000);
      await tester.openControlCenter();
      await tester.settle(90000);
      expect(find.text('Paused'), findsOneWidget);
      await tester.closeControlCenter();
      await tester.tap(find.text('Resume'));
      await tester.settle(200);
      expect(find.text('Ali is drawing'), findsOneWidget);
      await tester.leave();
    });

    appTest('Snake', (tester) async {
      await tester.show(const SnakeScreen());
      await tester.tap(find.text('Start'));
      await tester.settle(300);
      await tester.openControlCenter();
      await tester.settle(9000);
      await tester.closeControlCenter();
      expect(find.text('Resume'), findsOneWidget);
      expect(stats.totalGamesPlayed, 0);
      await tester.leave();
    });

    appTest('Tower Builder, and the floor starts again from its side',
        (tester) async {
      await tester.show(const TowerBuilderScreen());
      await tester.tap(find.text('Start building'));
      await tester.settle(700);
      await tester.openControlCenter();
      expect(find.text('Resume'), findsOneWidget);
      // A tap outside the button must not drop the floor.
      await tester.tapAt(
          tester.getTopLeft(find.byKey(const ValueKey('towerArea'))) +
              const Offset(20, 20));
      await tester.settle(3000);
      expect(tester.stat('FLOORS'), '0');
      await tester.closeControlCenter();
      await tester.tap(find.text('Resume'));
      await tester.pump(const Duration(milliseconds: 20));
      // At the side the floor is a quarter off, so it is cut.
      await tester.tapKey('towerArea');
      await tester.settle(300);
      expect(tester.stat('FLOORS'), '1');
      expect(find.textContaining('Perfect'), findsNothing);
      await tester.leave();
    });

    appTest('Simon Says, without missing part of the pattern',
        (tester) async {
      await tester.show(const SimonSaysScreen());
      await tester.tap(find.byIcon(Icons.play_arrow_rounded));
      await tester.settle(300);
      await tester.openControlCenter();
      await tester.settle(5000);
      expect(find.text('Watch…'), findsOneWidget);
      await tester.closeControlCenter();
      await tester.settle(2500);
      expect(find.textContaining('Your turn'), findsOneWidget);
      await tester.leave();
    });
  });

  group('scores file', () {
    late Directory folder;
    File file([String end = '']) =>
        File('${folder.path}/game_statistics.json$end');

    setUp(() async {
      await resetApp();
      folder = Directory.systemTemp.createTempSync('gamehub_scores');
      const channel = MethodChannel('plugins.flutter.io/path_provider');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(channel, (_) async => folder.path);
      addTearDown(() {
        messenger.setMockMethodCallHandler(channel, null);
        folder.deleteSync(recursive: true);
      });
      stats.resetForTest();
    });

    Map<String, Object?> entry(String id, Object? played, Object? best) => {
          'gameID': id,
          'gamesPlayed': played,
          'bestScore': best,
          'totalScore': 50.0,
          'averageScore': 10.0,
        };

    test('from the previous version loads unchanged', () async {
      file().writeAsStringSync(jsonEncode({
        'snake_game': entry('snake_game', 5, 40),
        'tic_tac_toe': entry('tic_tac_toe', 3, 1),
      }));
      await stats.initialize();
      expect(stats.getBestScore(gameID: 'snake_game'), 40);
      expect(stats.getAverageScore(gameID: 'snake_game'), 10);
      expect(stats.totalGamesPlayed, 8);
    });

    test('one bad value costs nothing else', () async {
      file().writeAsStringSync(jsonEncode({
        'snake_game': entry('snake_game', 5, 40),
        'sudoku': entry('sudoku', 4, 'many'),
        'word_guess': entry('word_guess', 2, 30.5),
        'simon_says': 7,
      }));
      await stats.initialize();
      expect(stats.getBestScore(gameID: 'snake_game'), 40);
      expect(stats.getGamesPlayed(gameID: 'sudoku'), 4);
      expect(stats.getBestScore(gameID: 'word_guess'), 30);
      expect(stats.totalGamesPlayed, 11);
      expect(stats.levelProgress.level, greaterThan(1));
    });

    test('damaged values and entries come back from the copy', () async {
      file('.bak').writeAsStringSync(jsonEncode({
        'sudoku': entry('sudoku', 4, 900),
        'simon_says': entry('simon_says', 6, 12),
      }));
      file().writeAsStringSync(jsonEncode({
        'sudoku': entry('sudoku', 5, null),
        'simon_says': 'x',
      }));
      await stats.initialize();
      expect(stats.getBestScore(gameID: 'sudoku'), 900);
      expect(stats.getGamesPlayed(gameID: 'sudoku'), 5);
      expect(stats.getBestScore(gameID: 'simon_says'), 12);
    });

    test('a file that was cut off keeps its readable part', () async {
      final text = jsonEncode({
        'snake_game': entry('snake_game', 5, 40),
        'sudoku': entry('sudoku', 4, 900),
      });
      file().writeAsStringSync(text.substring(0, text.length - 30));
      await stats.initialize();
      expect(stats.getBestScore(gameID: 'snake_game'), 40);
      // Repaired on disk as well.
      expect(jsonDecode(file().readAsStringSync()), contains('snake_game'));
    });

    test('a missing or binary file falls back to the copy', () async {
      for (final broken in [null, <int>[0, 255, 254, 12]]) {
        stats.resetForTest();
        file('.bak').writeAsStringSync(
            jsonEncode({'sudoku': entry('sudoku', 4, 900)}));
        if (file().existsSync()) file().deleteSync();
        if (broken != null) file().writeAsBytesSync(broken);
        await stats.initialize();
        expect(stats.getBestScore(gameID: 'sudoku'), 900);
      }
    });

    test('games that end together are all saved, and a copy is kept',
        () async {
      await Future.wait([
        for (var i = 1; i <= 8; i++)
          stats.recordGameResult(gameID: 'game$i', score: i),
      ]);
      expect(jsonDecode(file().readAsStringSync()), hasLength(8));
      expect(jsonDecode(file('.bak').readAsStringSync()), isNotEmpty);
      expect(file('.tmp').existsSync(), isFalse);
    });

    test('Reset also erases the copy', () async {
      await stats.recordGameResult(gameID: 'sudoku', score: 900);
      await stats.recordGameResult(gameID: 'sudoku', score: 100);
      await stats.resetAllStats();
      expect(file('.bak').existsSync(), isFalse);
      stats.resetForTest();
      await stats.initialize();
      expect(stats.totalGamesPlayed, 0);
    });

    test('a streak of the wrong type does not stop the scores', () async {
      SharedPreferences.setMockInitialValues(
          {'day_streak_count': 'three', 'day_streak_last_day': 5});
      file().writeAsStringSync(
          jsonEncode({'sudoku': entry('sudoku', 4, 900)}));
      await stats.initialize();
      expect(stats.getBestScore(gameID: 'sudoku'), 900);
      expect(stats.dayStreak, 0);
    });
  });

  group('damaged missions', () {
    final today = DateTime.now().toIso8601String().split('T')[0];
    final good = Mission(
        id: 'a',
        description: 'Play',
        type: MissionTypeData.playGamesInARow(3),
        goal: 3);

    for (final (name, data) in <(String, Map<String, Object>)>[
      ('played games', {'last_played_games': '{broken'}),
      ('played games of a wrong type', {'last_played_games': 3}),
      ('count', {'games_played_today': 'two'}),
      ('missions', {'daily_missions': '[{"id":5}]'}),
      ('missions of a wrong type', {'daily_missions': 1}),
    ]) {
      appTest('a game still ends: $name', (tester) async {
        await resetApp({'last_mission_date': today, ...data});
        await tester.show(const QuickReactionScreen());
        await tester.tap(find.text('Start'));
        await tester.settle(4000);
        expect(find.text('Back to menu'), findsOneWidget);
        expect(stats.totalGamesPlayed, 1);
        await MissionService().initialize();
        expect(MissionService().dailyMissions, isNotEmpty);
        await tester.leave();
      });
    }

    test('one bad mission does not cost the others', () async {
      final list = jsonDecode(Mission.listToJsonString([good])) as List;
      await resetApp({
        'last_mission_date': today,
        'daily_missions': jsonEncode([
          {'id': 'x', 'type': {'type': 99}},
          ...list,
        ]),
      });
      await GameResults.record(gameTitle: 'Snake', statId: 'snake_game', score: 1);
      expect(MissionService().dailyMissions.single.progress, 1);
    });
  });

  group('VoiceOver', () {
    SemanticsNode node(WidgetTester tester, String key) => tester.getSemantics(
        find.byKey(ValueKey(key)).hitTestable());

    void activate(WidgetTester tester, SemanticsNode node) {
      expect(node.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
      // The way a press with VoiceOver arrives from the system.
      tester.platformDispatcher.onSemanticsActionEvent!(SemanticsActionEvent(
          type: SemanticsAction.tap,
          nodeId: node.id,
          viewId: tester.view.viewId));
    }

    appTest('Memory cards say their picture only when it is shown',
        (tester) async {
      final handle = tester.ensureSemantics();
      await tester.show(const MemoryScreen());
      for (var i = 0; i < 4; i++) {
        expect(node(tester, 'card$i').value, 'face down');
        expect(node(tester, 'card$i').label, 'Card ${i + 1}');
      }
      activate(tester, node(tester, 'card0'));
      await tester.settle(400);
      expect(node(tester, 'card0').value, endsWith(', face up'));
      expect(node(tester, 'card1').value, 'face down');
      handle.dispose();
      await tester.leave();
    });

    appTest('Sudoku cells can be chosen and tell their state',
        (tester) async {
      final handle = tester.ensureSemantics();
      final puzzle = SudokuGenerator.generate(clues: 40, seed: 3);
      final cell = puzzle.clues.indexOf(0);
      final given = puzzle.clues.indexWhere((v) => v != 0);
      await tester.show(SudokuScreen(level: 1, puzzle: puzzle));
      expect(node(tester, 'sudoku$given').value, endsWith(', given'));
      expect(node(tester, 'sudoku$cell').value, 'empty');
      activate(tester, node(tester, 'sudoku$cell'));
      await tester.pump();
      expect(node(tester, 'sudoku$cell').getSemanticsData().flagsCollection
          .isSelected, Tristate.isTrue);
      final wrong = puzzle.solution[cell] % 9 + 1;
      await tester.tapKey('digit$wrong');
      expect(node(tester, 'sudoku$cell').value, '$wrong, wrong');
      handle.dispose();
      await tester.leave();
    });

    appTest('Word Guess keys can be pressed and tell the result',
        (tester) async {
      final handle = tester.ensureSemantics();
      tester.useScreen(iphoneSe);
      await tester.show(const WordGuessScreen(word: 'CAT'));
      activate(tester, node(tester, 'keyC'));
      await tester.pump();
      expect(node(tester, 'keyC').value, 'in the word');
      activate(tester, node(tester, 'keyZ'));
      await tester.pump();
      expect(node(tester, 'keyZ').value, 'not in the word');
      expect(find.bySemanticsLabel('Word: C, blank, blank'), findsOneWidget);
      expect(find.bySemanticsLabel('5 lives left'), findsOneWidget);
      handle.dispose();
      await tester.leave();
    });

    appTest('Quick Reaction can be played', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.show(const QuickReactionScreen());
      await tester.tap(find.text('Start'));
      await tester.settle(300);
      final saysWord = find.text('Tap what the word SAYS').evaluate().isNotEmpty;
      final pattern = saysWord
          ? RegExp(r'^The word (\w+)$')
          : RegExp(r'^(\w+) (circle|square|triangle)$');
      final cue = tester
          .getSemantics(find.bySemanticsLabel(pattern))
          .label;
      final color = pattern.firstMatch(cue)![1]!;
      activate(tester, tester.getSemantics(find.bySemanticsLabel(color)));
      await tester.pump();
      expect(tester.stat('ROUND'), '2');
      handle.dispose();
      await tester.leave();
    });

    appTest('only players who press with VoiceOver get more time',
        (tester) async {
      final handle = tester.ensureSemantics();
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(accessibleNavigation: true);
      addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
      for (final spoken in [false, true]) {
        await tester.show(const QuickReactionScreen());
        spoken
            ? activate(tester, tester.getSemantics(find.bySemanticsLabel('Start')))
            : await tester.tap(find.text('Start'));
        await tester.settle(5000);
        expect(find.text('Time\'s up!'), spoken ? findsNothing : findsOneWidget);
        await tester.leave();
      }
      handle.dispose();
    });

    appTest('2048 keeps its button and board apart', (tester) async {
      final handle = tester.ensureSemantics();
      final game = Game2048(3)
        ..load([
          [2, 0, 0],
          [0, 4, 0],
          [0, 0, 0],
        ]);
      await tester.show(Game2048Screen(gridSize: 3, initialGame: game));
      expect(find.bySemanticsLabel('New game'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('^Row 1: 2, empty, empty')),
          findsOneWidget);
      handle.dispose();
      await tester.leave();
    });
  });

  group('idle screens', () {
    var drawn = 0;
    var counting = false;

    /// Frames that are drawn in five quiet seconds.
    Future<int> frames(WidgetTester tester) async {
      await tester.settle(3000);
      if (!counting) {
        counting = true;
        tester.binding.addPersistentFrameCallback((_) => drawn++);
      }
      drawn = 0;
      for (var t = 0; t < 5000; t += 10) {
        await tester.pump(const Duration(milliseconds: 10));
      }
      return drawn;
    }

    final screens = <String, Widget Function()>{
      'Home': () => const AppShell(),
      'Tower Builder before its start': () => const TowerBuilderScreen(),
      'Sketch It setup': () => const SketchItSetupScreen(),
    };
    for (final MapEntry(key: name, value: build) in screens.entries) {
      appTest('$name draws at most 20 times per second', (tester) async {
        await tester.show(build());
        final count = await frames(tester);
        expect(count, greaterThan(0));
        expect(count, lessThanOrEqualTo(110));
        await tester.leave();
      });

      appTest('$name stands still with Reduce Motion', (tester) async {
        tester.platformDispatcher.accessibilityFeaturesTestValue =
            const FakeAccessibilityFeatures(reduceMotion: true);
        addTearDown(
            tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
        await tester.show(build());
        expect(await frames(tester), 0);
        // Switched off in the settings while the app is open.
        tester.platformDispatcher.accessibilityFeaturesTestValue =
            const FakeAccessibilityFeatures();
        expect(await frames(tester), greaterThan(0));
        await tester.leave();
      });
    }

    appTest('nothing moves behind Control Center', (tester) async {
      await tester.show(const AppShell());
      await tester.openControlCenter();
      expect(await frames(tester), 0);
      await tester.closeControlCenter();
      expect(await frames(tester), greaterThan(0));
      await tester.leave();
    });
  });

  group('Sketch It', () {
    List<String> names(WidgetTester tester) => [
          for (final field in tester.widgetList<TextField>(find.byType(TextField)))
            field.controller!.text,
        ];

    appTest('default names stay different after a player is removed',
        (tester) async {
      tester.useScreen(iphonePro);
      await tester.show(const SketchItSetupScreen());
      await tester.tap(find.text('Add player'));
      await tester.pump();
      await tester.tap(find.byTooltip('Remove player').at(1));
      await tester.pump();
      expect(names(tester), ['Player 1', 'Player 3']);
      await tester.tap(find.text('Add player'));
      await tester.pump();
      expect(names(tester).toSet(), {'Player 1', 'Player 2', 'Player 3'});
      await tester.leave();
    });

    appTest('Back asks first while a game is running', (tester) async {
      tester.useScreen(iphoneSe);
      await tester.show(Builder(
          builder: (context) => TextButton(
              onPressed: () => Navigator.of(context).push(gameRoute<void>(
                  const DrawingScreen(
                      players: ['Ali', 'Mia'],
                      totalRounds: 1,
                      words: ['CAT']))),
              child: const Text('open'))));
      await tester.tap(find.text('open'));
      await tester.settle();
      await tester.tap(find.text('I\'m Ali'));
      await tester.settle(200);
      await tester.tap(find.text('Hide it and draw'));
      await tester.settle(200);
      await tester.tap(find.byIcon(Icons.arrow_back_rounded));
      await tester.settle(100000);
      expect(find.text('Leave this game?'), findsOneWidget);
      await tester.tap(find.text('Keep playing'));
      await tester.settle(300);
      expect(find.text('Ali is drawing'), findsOneWidget,
          reason: 'the clock waits for the answer');
      await tester.tap(find.byIcon(Icons.arrow_back_rounded));
      await tester.settle(300);
      await tester.tap(find.text('Leave'));
      await tester.settle();
      expect(find.byType(DrawingScreen), findsNothing);
      await tester.leave();
    });
  });

  appTest('menus follow a large text size', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.show(const AppShell());
    final context = tester.element(find.text('Quick play'));
    expect(MediaQuery.textScalerOf(context).scale(10), 15);
    await tester.leave();
  });

  group('fonts', () {
    testWidgets('are inside the app with their licences', (tester) async {
      final manifest =
          jsonDecode(await rootBundle.loadString('FontManifest.json')) as List;
      final families = {for (final font in manifest) (font as Map)['family']};
      expect(families, containsAll(['Fredoka', 'Poppins']));
      registerFontLicenses();
      final licenses = <String>{};
      await tester.runAsync(() async {
        await for (final entry in LicenseRegistry.licenses) {
          if (entry.paragraphs.any((p) => p.text.contains('OPEN FONT LICENSE'))) {
            licenses.addAll(entry.packages);
          }
        }
      });
      expect(licenses, containsAll(['Fredoka', 'Poppins']));
    });

    test('are never downloaded', () {
      expect(File('pubspec.yaml').readAsStringSync(),
          isNot(contains('google_fonts')));
      for (final file in Directory('lib').listSync(recursive: true)) {
        if (file is! File || !file.path.endsWith('.dart')) continue;
        final text = file.readAsStringSync();
        for (final network in ['google_fonts', 'package:http', 'HttpClient']) {
          expect(text, isNot(contains(network)), reason: file.path);
        }
      }
    });
  });
}

/// Always the first empty cell. A new tile is a 4.
class _FirstRandom implements Random {
  @override
  int nextInt(int max) => 0;
  @override
  bool nextBool() => false;
  @override
  double nextDouble() => 0;
}

extension on WidgetTester {
  /// The time on the "Paused" panel.
  String stat2(String label) =>
      widget<Text>(find.textContaining('$label  ')).data!;
}
