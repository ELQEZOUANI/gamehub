import 'dart:convert';

/// Centralized game statistics data model
/// Stores all statistical data for a specific game
class GameStats {
  final String gameID;
  int gamesPlayed;
  int bestScore;
  double totalScore;
  double averageScore;

  GameStats({
    required this.gameID,
    this.gamesPlayed = 0,
    this.bestScore = 0,
    this.totalScore = 0.0,
    this.averageScore = 0.0,
  });

  /// Reads one saved entry. A value that cannot be used is taken from [backup]
  /// instead, so that it never costs the other values.
  factory GameStats.fromJson(Map<String, dynamic> json,
      {String? gameID, GameStats? backup}) {
    final played = readCount(json['gamesPlayed']) ?? backup?.gamesPlayed ?? 0;
    final best = readCount(json['bestScore']) ?? backup?.bestScore ?? 0;
    final total = readCount(json['totalScore']) ?? backup?.totalScore ?? 0;
    final id = json['gameID'];
    return GameStats(
      gameID: gameID ?? (id is String ? id : ''),
      gamesPlayed: played.toInt(),
      bestScore: best.toInt(),
      totalScore: total.toDouble(),
      averageScore: played > 0 ? total / played : 0,
    );
  }

  /// A number that is not negative, or null when [value] is anything else.
  static num? readCount(Object? value) {
    final number = switch (value) {
      num() => value,
      String() => num.tryParse(value),
      _ => null,
    };
    return number != null && number.isFinite && number >= 0 ? number : null;
  }

  /// True when [json] was saved completely by this app.
  static bool isIntact(Object? json) =>
      json is Map<String, dynamic> &&
      json['gamesPlayed'] is int &&
      json['bestScore'] is int &&
      readCount(json['gamesPlayed']) != null &&
      readCount(json['bestScore']) != null &&
      json['totalScore'] is num &&
      readCount(json['totalScore']) != null;

  /// Convert GameStats to JSON for persistence
  Map<String, dynamic> toJson() {
    return {
      'gameID': gameID,
      'gamesPlayed': gamesPlayed,
      'bestScore': bestScore,
      'totalScore': totalScore,
      'averageScore': averageScore,
    };
  }

  /// Update statistics with a new game result
  void recordGameResult(int score) {
    // Increment games played
    gamesPlayed++;
    
    // Update best score if this score is better
    if (score > bestScore) {
      bestScore = score;
    }
    
    // Update total score
    totalScore += score;
    
    // Recalculate average score (handle division by zero)
    averageScore = gamesPlayed > 0 ? totalScore / gamesPlayed : 0.0;
  }

  /// Reset all statistics to default values
  void reset() {
    gamesPlayed = 0;
    bestScore = 0;
    totalScore = 0.0;
    averageScore = 0.0;
  }

  /// Get formatted average score (2 decimal places)
  String get formattedAverageScore {
    return averageScore.toStringAsFixed(2);
  }

  /// Check if this game has been played
  bool get hasBeenPlayed => gamesPlayed > 0;

  /// Get win rate (if applicable - can be overridden by specific games)
  double get winRate {
    // Default implementation - can be customized per game
    return gamesPlayed > 0 ? (bestScore / (averageScore * gamesPlayed)) : 0.0;
  }

  /// Create a copy of this GameStats object
  GameStats copyWith({
    String? gameID,
    int? gamesPlayed,
    int? bestScore,
    double? totalScore,
    double? averageScore,
  }) {
    return GameStats(
      gameID: gameID ?? this.gameID,
      gamesPlayed: gamesPlayed ?? this.gamesPlayed,
      bestScore: bestScore ?? this.bestScore,
      totalScore: totalScore ?? this.totalScore,
      averageScore: averageScore ?? this.averageScore,
    );
  }

  @override
  String toString() {
    return 'GameStats(gameID: $gameID, gamesPlayed: $gamesPlayed, bestScore: $bestScore, averageScore: $formattedAverageScore)';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is GameStats &&
        other.gameID == gameID &&
        other.gamesPlayed == gamesPlayed &&
        other.bestScore == bestScore &&
        other.totalScore == totalScore &&
        other.averageScore == averageScore;
  }

  @override
  int get hashCode {
    return gameID.hashCode ^
        gamesPlayed.hashCode ^
        bestScore.hashCode ^
        totalScore.hashCode ^
        averageScore.hashCode;
  }
}

/// Helper class for encoding/decoding multiple GameStats
class GameStatsCollection {
  /// Convert a map of GameStats to JSON string
  static String encodeStatsMap(Map<String, GameStats> stats) {
    final Map<String, dynamic> jsonMap = {};
    stats.forEach((key, value) {
      jsonMap[key] = value.toJson();
    });
    return jsonEncode(jsonMap);
  }

  /// Reads saved statistics entry by entry. What is damaged comes from
  /// [backup]; `intact` tells whether nothing had to be repaired.
  static ({Map<String, GameStats> stats, bool intact}) decode(
      String text, Map<String, GameStats> backup) {
    Object? json;
    try {
      json = jsonDecode(text);
    } catch (_) {
      // Handled below, like any other content that is not a map.
    }
    if (json is Map<String, dynamic>) {
      return (
        stats: {
          for (final MapEntry(:key, :value) in json.entries)
            if (value is Map<String, dynamic>)
              key: GameStats.fromJson(value, gameID: key, backup: backup[key])
            else if (backup[key] case final saved?)
              key: saved,
        },
        intact: json.values.every(GameStats.isIntact),
      );
    }
    // Not JSON as a whole, for example cut off: keep every entry that is.
    final found = <String, GameStats>{};
    for (final match in RegExp(r'"([^"]+)"\s*:\s*(\{[^{}]*\})').allMatches(text)) {
      final key = match[1]!;
      try {
        found[key] = GameStats.fromJson(
            jsonDecode(match[2]!) as Map<String, dynamic>,
            gameID: key,
            backup: backup[key]);
      } catch (_) {
        // The backup has it, or nobody does.
      }
    }
    return (stats: {...backup, ...found}, intact: false);
  }
}
