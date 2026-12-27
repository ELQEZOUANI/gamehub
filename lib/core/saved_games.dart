import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../games/2048/game_2048_screen.dart';
import '../games/2048/logic/game_2048.dart';
import '../games/sudoku/sudoku_screen.dart';
import '../services/sudoku_save_service.dart';

/// Finds the game in progress behind "Continue" on the Home screen.
class SavedGames {
  SavedGames._();

  /// Opens the unfinished game of [title] where it was left, or null when
  /// there is nothing to continue.
  static Future<WidgetBuilder?> resume(String? title) async {
    switch (title) {
      case 'Sudoku':
        final level = await SudokuSaveService.lastUnfinishedLevel();
        return level == null ? null : (_) => SudokuScreen(level: level);
      case '2048':
        final size = await _last2048();
        return size == null ? null : (_) => Game2048Screen(gridSize: size);
      default:
        // The other games are short runs that end when they are left.
        return null;
    }
  }

  static Future<int?> _last2048() async {
    final prefs = await SharedPreferences.getInstance();
    final last = prefs.get(Game2048Screen.lastSizeKey);
    // Versions before this one did not save which board came last.
    for (final size in [if (last is int) last, 4, 5, 3]) {
      final text = prefs.get(Game2048Screen.saveKey(size));
      if (text is! String) continue;
      try {
        final game = Game2048(size)
          ..loadJson(jsonDecode(text) as Map<String, dynamic>);
        if (game.inProgress) return size;
      } catch (_) {
        // A save that cannot be read is not a game to continue.
      }
    }
    return null;
  }
}
