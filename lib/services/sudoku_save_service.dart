import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../games/sudoku/sudoku_generator.dart';

/// A Sudoku that was left before its end.
class SudokuSave {
  final SudokuPuzzle puzzle;
  final List<int> cells;
  final Map<int, Set<int>> notes;
  final int mistakes;
  final int hints;
  final int seconds;

  const SudokuSave({
    required this.puzzle,
    required this.cells,
    this.notes = const {},
    this.mistakes = 0,
    this.hints = 0,
    this.seconds = 0,
  });

  String encode(int level) => jsonEncode({
        'level': level,
        'clues': puzzle.clues,
        'solution': puzzle.solution,
        'cells': cells,
        'notes': {
          for (final MapEntry(:key, :value) in notes.entries)
            if (value.isNotEmpty) '$key': value.toList(),
        },
        'mistakes': mistakes,
        'hints': hints,
        'seconds': seconds,
      });

  /// Throws when [text] is not a game that can be played on.
  factory SudokuSave.decode(String text) {
    final json = jsonDecode(text) as Map<String, dynamic>;
    List<int> grid(String key, int smallest) {
      final values = List<int>.from(json[key] as List);
      if (values.length != 81 || values.any((v) => v < smallest || v > 9)) {
        throw FormatException('Bad $key');
      }
      return values;
    }

    int count(String key) {
      final value = json[key] as int;
      if (value < 0) throw FormatException('Bad $key');
      return value;
    }

    final clues = grid('clues', 0);
    final solution = grid('solution', 1);
    final cells = grid('cells', 0);
    for (var i = 0; i < 81; i++) {
      if (clues[i] != 0 && (clues[i] != solution[i] || cells[i] != clues[i])) {
        throw const FormatException('Clues do not match');
      }
    }
    if (SudokuGenerator.countSolutions(solution) != 1 ||
        listEquals(cells, solution)) {
      throw const FormatException('Nothing left to play');
    }
    return SudokuSave(
      puzzle: SudokuPuzzle(clues, solution),
      cells: cells,
      notes: {
        for (final MapEntry(:key, :value)
            in (json['notes'] as Map<String, dynamic>).entries)
          int.parse(key): {
            for (final digit in value as List)
              if (digit is int && digit >= 1 && digit <= 9) digit,
          },
      },
      mistakes: count('mistakes'),
      hints: count('hints'),
      seconds: count('seconds'),
    );
  }
}

/// Keeps one unfinished Sudoku per level on the device.
class SudokuSaveService {
  static const _lastLevelKey = 'sudoku_game_last_level';
  static String _key(int level) => 'sudoku_game_$level';

  static Future<void> save(int level, SudokuSave game) async {
    final text = game.encode(level);
    final prefs = await SharedPreferences.getInstance();
    await Future.wait([
      prefs.setString(_key(level), text),
      prefs.setInt(_lastLevelKey, level),
    ]);
  }

  static Future<void> clear(int level) async =>
      (await SharedPreferences.getInstance()).remove(_key(level));

  /// The unfinished game of [level], or null when there is none to play on.
  static Future<SudokuSave?> load(int level) async {
    final text = (await SharedPreferences.getInstance()).get(_key(level));
    if (text is! String) return null;
    try {
      return SudokuSave.decode(text);
    } catch (error) {
      debugPrint('Sudoku save of level $level cannot be read: $error');
      return null;
    }
  }

  /// The level played last, if its game can be continued.
  static Future<int?> lastUnfinishedLevel() async {
    final level = (await SharedPreferences.getInstance()).get(_lastLevelKey);
    if (level is! int || level < 1) return null;
    return await load(level) == null ? null : level;
  }
}
