import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/game_stats.dart';

/// Centralized singleton service for managing all game statistics
/// Provides instant updates across the app with disk persistence
class StatsService extends ChangeNotifier {
  // Singleton instance
  static final StatsService _instance = StatsService._internal();
  factory StatsService() => _instance;
  StatsService._internal();

  // Private storage
  Map<String, GameStats> _stats = {};
  bool _isInitialized = false;
  
  // File path for persistent storage
  static const String _statsFileName = 'game_statistics.json';
  
  // Game ID constants for consistency
  static const String game2048 = 'game_2048';
  static const String gameTicTacToe = 'tic_tac_toe';
  static const String gameRockPaperScissors = 'rock_paper_scissors';
  static const String gameMemoryMatch = 'memory_match';
  static const String gameQuickReaction = 'quick_reaction';
  static const String gameSketchIt = 'sketch_it';
  static const String gameSimonSays = 'simon_says';

  static const String gameWordGuess = 'word_guess';
  static const String gameSnake = 'snake_game';
  static const String gameSudoku = 'sudoku';
  static const String gameTowerBuilder = 'tower_builder';

  static const String _streakCountKey = 'day_streak_count';
  static const String _streakDayKey = 'day_streak_last_day';

  // Bests that older versions kept outside this service.
  static const String _legacyReactionKey = 'quick_reaction_highscore';
  static const List<String> _legacyBestKeys = [
    _legacyReactionKey,
    'simonSays_bestScore',
    'towerBuilder_bestScore',
    'memory_best_score',
    'bestScore3x3',
    'bestScore4x4',
    'bestScore5x5',
  ];

  Future<void>? _initializing;
  int _streakCount = 0;
  String? _streakDay;

  /// Initialize the service - must be called before using
  Future<void> initialize() => _initializing ??= _initialize();

  Future<void> _initialize() async {
    await _loadStatsFromDisk();
    final prefs = await SharedPreferences.getInstance();
    // Not getInt and getString: those throw when the saved type is wrong.
    final count = prefs.get(_streakCountKey);
    final day = prefs.get(_streakDayKey);
    _streakCount = count is int && count > 0 ? count : 0;
    _streakDay = day is String ? day : null;

    // Quick Reaction bests were never saved here before: bring them over.
    final legacy = prefs.get(_legacyReactionKey);
    final legacyBest = legacy is int ? legacy : 0;
    if (legacyBest > getBestScore(gameID: gameQuickReaction)) {
      final stats = _stats[gameQuickReaction] ??=
          GameStats(gameID: gameQuickReaction);
      stats.bestScore = legacyBest;
    }
    _isInitialized = true;
    notifyListeners();
  }

  /// Forgets everything held in memory, as if the app had just started.
  @visibleForTesting
  void resetForTest() {
    _stats = {};
    _isInitialized = false;
    _fileIntact = false;
    _saving = Future.value();
    _initializing = null;
    _streakCount = 0;
    _streakDay = null;
  }

  static String dayKey(DateTime day) =>
      '${day.year}-${day.month.toString().padLeft(2, '0')}-'
      '${day.day.toString().padLeft(2, '0')}';

  /// Days in a row with at least one game, 0 once a day was missed.
  int get dayStreak {
    final now = DateTime.now();
    final yesterday = DateTime(now.year, now.month, now.day - 1);
    final alive =
        _streakDay == dayKey(now) || _streakDay == dayKey(yesterday);
    return alive ? _streakCount : 0;
  }

  Future<void> _updateStreak() async {
    final today = dayKey(DateTime.now());
    if (_streakDay == today) return;
    _streakCount = dayStreak + 1;
    _streakDay = today;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_streakCountKey, _streakCount);
    await prefs.setString(_streakDayKey, today);
  }

  /// Wins of a game that scores 1 per win and 0 otherwise.
  int getWins({required String gameID}) =>
      _stats[gameID]?.totalScore.round() ?? 0;

  /// Win/lose games only: other games have scores, not wins.
  int get totalWins =>
      getWins(gameID: gameTicTacToe) + getWins(gameID: gameRockPaperScissors);

  /// Percentage of won games among the win/lose games.
  double get winRate {
    final games = getGamesPlayed(gameID: gameTicTacToe) +
        getGamesPlayed(gameID: gameRockPaperScissors);
    return games == 0 ? 0 : totalWins / games * 100;
  }

  /// Experience earned by playing: 20 per game and 10 more per win.
  int get xp => totalGamesPlayed * 20 + totalWins * 10;

  /// Level n needs n * 100 XP to complete.
  ({int level, int current, int needed}) get levelProgress {
    var level = 1;
    var rest = xp;
    while (rest >= level * 100) {
      rest -= level * 100;
      level++;
    }
    return (level: level, current: rest, needed: level * 100);
  }

  /// The saved statistics, the copy from before the last change, and the file
  /// that is being written.
  Future<(File, File, File)> _files() async {
    final folder = (await getApplicationDocumentsDirectory()).path;
    return (
      File('$folder/$_statsFileName'),
      File('$folder/$_statsFileName.bak'),
      File('$folder/$_statsFileName.tmp'),
    );
  }

  /// Bytes that are not text are replaced instead of failing the whole file.
  static Future<String?> _read(File file) async => await file.exists()
      ? utf8.decode(await file.readAsBytes(), allowMalformed: true)
      : null;

  Future<void> _loadStatsFromDisk() async {
    _stats = {};
    _fileIntact = false;
    try {
      final (file, backup, _) = await _files();
      final text = await _read(file);
      var saved = const <String, GameStats>{};
      try {
        saved = GameStatsCollection.decode(await _read(backup) ?? '', {}).stats;
      } catch (error) {
        debugPrint('The copy of the scores cannot be read: $error');
      }
      if (text == null) {
        _stats = {...saved};
        return;
      }
      final (:stats, :intact) = GameStatsCollection.decode(text, saved);
      _stats = stats;
      _fileIntact = intact;
      if (!intact) await _saveStatsToDisk();
    } catch (error) {
      debugPrint('Scores cannot be loaded: $error');
    }
  }

  /// True while the file is known to be good enough to become the copy.
  bool _fileIntact = false;

  // One save at a time: two games can end together.
  Future<void> _saving = Future.value();

  Future<void> _saveStatsToDisk() => _saving = _saving.then((_) => _write());

  /// Writes a new file next to the old one and then swaps them, so that a
  /// crash or a full disk leaves the old scores as they were.
  Future<void> _write() async {
    try {
      final (file, backup, fresh) = await _files();
      await fresh.writeAsString(GameStatsCollection.encodeStatsMap(_stats),
          flush: true);
      if (_fileIntact && await file.exists()) await file.copy(backup.path);
      await fresh.rename(file.path);
      _fileIntact = true;
    } catch (error) {
      debugPrint('Scores cannot be saved: $error');
    }
  }

  /// Main function to record a game result
  /// This is the core function that updates all statistics
  Future<void> recordGameResult({
    required String gameID,
    required int score,
  }) async {
    if (!_isInitialized) {
      await initialize();
    }

    // Get existing stats or create new ones
    GameStats gameStats = _stats[gameID] ?? GameStats(gameID: gameID);
    
    // Update the statistics
    gameStats.recordGameResult(score);
    
    // Store back in the map
    _stats[gameID] = gameStats;
    
    await _updateStreak();

    // Persist to disk
    await _saveStatsToDisk();
    
    // Notify listeners for instant UI updates
    notifyListeners();
    
    debugPrint('🎯 Recorded result for $gameID: score=$score, games=${gameStats.gamesPlayed}, best=${gameStats.bestScore}');
  }

  /// Get statistics for a specific game
  GameStats? getStats({required String gameID}) {
    return _stats[gameID];
  }

  /// Get all stored statistics
  List<GameStats> getAllStats() {
    return _stats.values.toList();
  }

  /// Get statistics as a map (gameID -> GameStats)
  Map<String, GameStats> getStatsMap() {
    return Map.from(_stats);
  }

  /// Check if a game has any recorded statistics
  bool hasStats({required String gameID}) {
    return _stats.containsKey(gameID) && _stats[gameID]!.hasBeenPlayed;
  }

  /// Get total games played across all games
  int get totalGamesPlayed {
    return _stats.values.fold(0, (sum, stats) => sum + stats.gamesPlayed);
  }

  /// Get best score for a specific game
  int getBestScore({required String gameID}) {
    return _stats[gameID]?.bestScore ?? 0;
  }

  /// Get games played count for a specific game
  int getGamesPlayed({required String gameID}) {
    return _stats[gameID]?.gamesPlayed ?? 0;
  }

  /// Get average score for a specific game
  double getAverageScore({required String gameID}) {
    return _stats[gameID]?.averageScore ?? 0.0;
  }

  /// Reset statistics for a specific game
  Future<void> resetGameStats({required String gameID}) async {
    if (_stats.containsKey(gameID)) {
      _stats[gameID]!.reset();
      await _saveStatsToDisk();
      notifyListeners();
      debugPrint('🔄 Reset statistics for $gameID');
    }
  }

  /// Reset all statistics
  Future<void> resetAllStats() async {
    _stats.clear();
    _streakCount = 0;
    _streakDay = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_streakCountKey);
    await prefs.remove(_streakDayKey);
    for (final key in _legacyBestKeys) {
      await prefs.remove(key);
    }
    await _saveStatsToDisk();
    try {
      // Or the erased scores could come back from it.
      final (_, backup, _) = await _files();
      if (await backup.exists()) await backup.delete();
    } catch (error) {
      debugPrint('The copy of the scores cannot be deleted: $error');
    }
    notifyListeners();
    debugPrint('🔄 Reset all game statistics');
  }

  /// Get top performing games (by best score)
  List<GameStats> getTopGames({int limit = 5}) {
    final allStats = getAllStats();
    allStats.sort((a, b) => b.bestScore.compareTo(a.bestScore));
    return allStats.take(limit).toList();
  }

  /// Get most played games
  List<GameStats> getMostPlayedGames({int limit = 5}) {
    final allStats = getAllStats();
    allStats.sort((a, b) => b.gamesPlayed.compareTo(a.gamesPlayed));
    return allStats.take(limit).toList();
  }

  /// Get games with best average performance
  List<GameStats> getBestAverageGames({int limit = 5}) {
    final allStats = getAllStats().where((stats) => stats.hasBeenPlayed).toList();
    allStats.sort((a, b) => b.averageScore.compareTo(a.averageScore));
    return allStats.take(limit).toList();
  }

  // MARK: - Legacy Compatibility Methods
  // These methods maintain compatibility with existing code

  /// Legacy: Get 2048 best score
  Future<int> getBest2048(int gridSize) async {
    if (!_isInitialized) await initialize();
    return getBestScore(gameID: '${game2048}_${gridSize}x$gridSize');
  }

  /// Legacy: Set 2048 best score
  Future<void> setBest2048(int gridSize, int score) async {
    await recordGameResult(
      gameID: '${game2048}_${gridSize}x$gridSize',
      score: score,
    );
  }

  /// Legacy: Get Tic-Tac-Toe stats
  Future<Map<String, int>> getTttStats() async {
    if (!_isInitialized) await initialize();
    final stats = getStats(gameID: gameTicTacToe);
    return {
      'wins': getWins(gameID: gameTicTacToe),
      'games': stats?.gamesPlayed ?? 0,
      'winRate': stats?.hasBeenPlayed == true 
          ? (stats!.averageScore * 100).round()
          : 0,
    };
  }

  /// Legacy: Record Tic-Tac-Toe result
  Future<void> recordTttResult({required bool isWin}) async {
    await recordGameResult(
      gameID: gameTicTacToe,
      score: isWin ? 1 : 0,
    );
  }

  /// Legacy: Get Memory Match stats
  Future<Map<String, int>> getMemoryStats() async {
    if (!_isInitialized) await initialize();
    final stats = getStats(gameID: gameMemoryMatch);
    return {
      'bestScore': stats?.bestScore ?? 0,
      'gamesPlayed': stats?.gamesPlayed ?? 0,
      'averageScore': stats?.averageScore.round() ?? 0,
    };
  }

  /// Legacy: Set Memory Match best score
  Future<void> setMemoryBest(int score) async {
    await recordGameResult(gameID: gameMemoryMatch, score: score);
  }

  /// Legacy: Increment Memory Match games
  Future<void> incMemoryGames() async {
    // This will be handled automatically by recordGameResult
    // Keeping for compatibility but games should use recordGameResult directly
  }

  /// Legacy: Get Quick Reaction stats
  Future<Map<String, int>> getQuickReactionStats() async {
    if (!_isInitialized) await initialize();
    final stats = getStats(gameID: gameQuickReaction);
    return {
      'bestScore': stats?.bestScore ?? 0,
      'gamesPlayed': stats?.gamesPlayed ?? 0,
      'averageScore': stats?.averageScore.round() ?? 0,
    };
  }

  /// Legacy: Set Quick Reaction best score
  Future<void> setQuickReactionBest(int score) async {
    await recordGameResult(gameID: gameQuickReaction, score: score);
  }

  /// Legacy: Get Word Guess stats
  Future<Map<String, int>> getWordGuessStats() async {
    if (!_isInitialized) await initialize();
    final stats = getStats(gameID: gameWordGuess);
    return {
      'bestScore': stats?.bestScore ?? 0,
      'gamesPlayed': stats?.gamesPlayed ?? 0,
      'averageScore': stats?.averageScore.round() ?? 0,
    };
  }

  /// Legacy: Set Word Guess best score
  Future<void> setWordGuessBest(int score) async {
    await recordGameResult(gameID: gameWordGuess, score: score);
  }

  /// Legacy: Increment Word Guess games
  Future<void> incWordGuessGames() async {
    // This will be handled automatically by recordGameResult
  }

  // MARK: - User Profile Integration

  /// Get user avatar emoji (moved from old implementation)
  static const String _userAvatarEmoji = 'user_avatar_emoji';
  
  Future<String> getUserAvatarEmoji() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_userAvatarEmoji) ?? '😊';
  }

  Future<void> setUserAvatarEmoji(String emoji) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_userAvatarEmoji, emoji);
    notifyListeners(); // Notify for profile updates
  }

  /// Get user name
  static const String _userNameKey = 'user_name';

  Future<String> getUserName() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_userNameKey) ?? 'Player';
  }

  Future<void> setUserName(String name) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_userNameKey, name);
    notifyListeners();
  }

  // MARK: - Debug and Maintenance

  /// Get detailed information about stored statistics
  Map<String, dynamic> getDebugInfo() {
    return {
      'totalGames': _stats.length,
      'totalGamesPlayed': totalGamesPlayed,
      'isInitialized': _isInitialized,
      'statsBreakdown': _stats.map((key, value) => MapEntry(key, {
        'gamesPlayed': value.gamesPlayed,
        'bestScore': value.bestScore,
        'averageScore': value.averageScore,
      })),
    };
  }

  /// Print debug information
  void printDebugInfo() {
    final info = getDebugInfo();
    debugPrint('📊 === STATS SERVICE DEBUG INFO ===');
    debugPrint('📱 Total Games: ${info['totalGames']}');
    debugPrint('🎮 Total Games Played: ${info['totalGamesPlayed']}');
    debugPrint('✅ Initialized: ${info['isInitialized']}');
    debugPrint('📋 Game Breakdown:');
    
    final breakdown = info['statsBreakdown'] as Map<String, dynamic>;
    breakdown.forEach((gameID, stats) {
      debugPrint('  🎯 $gameID: ${stats['gamesPlayed']} games, best: ${stats['bestScore']}, avg: ${(stats['averageScore'] as double).toStringAsFixed(2)}');
    });
    debugPrint('================================');
  }
}
