import 'dart:async';

import 'package:flutter/widgets.dart';

import '../services/mission_service.dart';
import '../services/stats_service.dart';

/// The only place where a finished game is saved, so that statistics and
/// missions always agree.
class GameResults {
  GameResults._();

  /// Saves a result and returns true when it beats the previous best.
  static Future<bool> record({
    required String gameTitle,
    required String statId,
    required int score,
    bool countInStats = true,
  }) async {
    final stats = StatsService();
    await stats.initialize();
    // Read the best before saving, or the new score is compared with itself.
    final previousBest = stats.getBestScore(gameID: statId);
    if (countInStats) {
      await stats.recordGameResult(gameID: statId, score: score);
    }
    try {
      await MissionService().trackEvent(
        gameID: gameTitle,
        score: score,
        previousBest: previousBest,
      );
    } catch (error) {
      // Missions are an extra: the end of a game never waits for them.
      debugPrint('Missions were not updated: $error');
    }
    return score > previousBest;
  }
}

/// Saves each run exactly once: when it ends, or when the player leaves it.
mixin RunRecorder<T extends StatefulWidget> on State<T> {
  String get gameTitle;
  String get statId;

  /// Score of the run in progress, saved if the player leaves the screen.
  int get runScore;

  bool _runActive = false;

  int get best => StatsService().getBestScore(gameID: statId);

  @override
  void initState() {
    super.initState();
    unawaited(StatsService().initialize().then((_) {
      if (mounted) setState(() {});
    }));
  }

  void beginRun() => _runActive = true;

  Future<bool> finishRun() async {
    if (!_runActive) return false;
    _runActive = false;
    return GameResults.record(
        gameTitle: gameTitle, statId: statId, score: runScore);
  }

  @override
  void dispose() {
    if (_runActive && runScore > 0) unawaited(finishRun());
    super.dispose();
  }
}
