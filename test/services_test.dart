import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gameapp/core/game_catalog.dart';
import 'package:gameapp/core/game_results.dart';
import 'package:gameapp/models/mission.dart';
import 'package:gameapp/models/mission_type.dart';
import 'package:gameapp/services/mission_service.dart';
import 'package:gameapp/services/stats_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

void main() {
  final stats = StatsService();
  setUp(resetApp);

  test('wins and win rate only count win/lose games', () async {
    await stats.recordGameResult(gameID: StatsService.gameTicTacToe, score: 1);
    await stats.recordGameResult(gameID: StatsService.gameTicTacToe, score: 1);
    await stats.recordGameResult(gameID: StatsService.gameTicTacToe, score: 0);
    await stats.recordGameResult(
        gameID: StatsService.gameRockPaperScissors, score: 1);
    await stats.recordGameResult(gameID: StatsService.gameSnake, score: 500);
    expect(stats.totalWins, 3);
    expect(stats.winRate, 75);
    expect(stats.totalGamesPlayed, 5);
    expect(stats.xp, 130);
    expect(stats.levelProgress, (level: 2, current: 30, needed: 200));
  });

  test('the day streak grows, and ends after a missed day', () async {
    final now = DateTime.now();
    String daysAgo(int days) =>
        StatsService.dayKey(DateTime(now.year, now.month, now.day - days));

    await resetApp({
      'day_streak_count': 3,
      'day_streak_last_day': daysAgo(1),
    });
    expect(stats.dayStreak, 3);
    await stats.recordGameResult(gameID: StatsService.gameSnake, score: 1);
    await stats.recordGameResult(gameID: StatsService.gameSnake, score: 1);
    expect(stats.dayStreak, 4);

    await resetApp({
      'day_streak_count': 9,
      'day_streak_last_day': daysAgo(2),
    });
    expect(stats.dayStreak, 0);
    await stats.recordGameResult(gameID: StatsService.gameSnake, score: 1);
    expect(stats.dayStreak, 1);
  });

  test('old Quick Reaction best is kept, and Reset clears everything',
      () async {
    await resetApp({'quick_reaction_highscore': 70, 'memory_best_score': 5});
    expect(stats.getBestScore(gameID: StatsService.gameQuickReaction), 70);
    await stats.recordGameResult(gameID: StatsService.gameSnake, score: 30);
    await stats.resetAllStats();
    expect(stats.totalGamesPlayed, 0);
    expect(stats.dayStreak, 0);
    stats.resetForTest();
    await stats.initialize();
    expect(stats.getBestScore(gameID: StatsService.gameQuickReaction), 0);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.containsKey('memory_best_score'), isFalse);
  });

  test('statistics survive a restart', () async {
    final folder = Directory.systemTemp.createTempSync('gamehub_test');
    const channel = MethodChannel('plugins.flutter.io/path_provider');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (_) async => folder.path);
    addTearDown(() {
      messenger.setMockMethodCallHandler(channel, null);
      folder.deleteSync(recursive: true);
    });
    await stats.recordGameResult(gameID: StatsService.gameSnake, score: 120);
    stats.resetForTest();
    await stats.initialize();
    expect(stats.getBestScore(gameID: StatsService.gameSnake), 120);
  });

  group('missions', () {
    Future<void> seedMissions(List<Mission> missions) async {
      await resetApp();
      SharedPreferences.setMockInitialValues({
          'last_mission_date': DateTime.now().toIso8601String().split('T')[0],
          'daily_missions': Mission.listToJsonString(missions),
      });
      await MissionService().initialize();
    }

    Mission mission(MissionTypeData type, int goal) =>
        Mission(id: 'm$goal', description: '', type: type, goal: goal);

    test('beat your best compares with the score before the game', () async {
      await seedMissions([mission(MissionTypeData.beatPersonalBest('Snake'), 1)]);
      await stats.recordGameResult(gameID: StatsService.gameSnake, score: 50);
      expect(
          await GameResults.record(
              gameTitle: 'Snake', statId: StatsService.gameSnake, score: 50),
          isFalse);
      final beat = MissionService().dailyMissions.single;
      expect(beat.isCompleted, isFalse);
      expect(
          await GameResults.record(
              gameTitle: 'Snake', statId: StatsService.gameSnake, score: 60),
          isTrue);
      expect(MissionService().dailyMissions.single.isCompleted, isTrue);
    });

    test('games in a row shows partial progress', () async {
      await seedMissions([mission(MissionTypeData.playGamesInARow(3), 3)]);
      for (final title in ['Snake', 'Sudoku']) {
        await GameResults.record(
            gameTitle: title, statId: StatsService.gameSnake, score: 1);
      }
      expect(MissionService().dailyMissions.single.progress, 2);
      expect(MissionService().dailyMissions.single.isCompleted, isFalse);
    });

    test('every "beat your best" mission names a real game', () async {
      final titles = {for (final game in gameCatalog) game.title};
      for (var i = 0; i < 60; i++) {
        await MissionService().forceRefreshMissions();
        for (final mission in MissionService().dailyMissions) {
          final game = mission.type.gameID;
          if (game != null) expect(titles, contains(game));
        }
      }
    });
  });

  test('catalog titles and statistics are unique', () {
    expect({for (final g in gameCatalog) g.title}, hasLength(gameCatalog.length));
    final ids = [for (final g in gameCatalog) ...g.statIds.keys];
    expect(ids.toSet(), hasLength(ids.length));
  });
}
