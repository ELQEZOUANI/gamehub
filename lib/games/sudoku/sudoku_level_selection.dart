import 'package:flutter/material.dart';

import '../../core/app_theme.dart';
import '../../core/cosmic.dart';
import '../../services/sudoku_progress_service.dart';
import '../../services/sudoku_save_service.dart';
import 'sudoku_generator.dart';
import 'sudoku_screen.dart';

const sudokuDifficultyColors = {
  SudokuDifficulty.easy: AppColors.teal,
  SudokuDifficulty.medium: AppColors.sky,
  SudokuDifficulty.hard: AppColors.gold,
  SudokuDifficulty.expert: AppColors.coral,
};

class SudokuLevelSelectionScreen extends StatefulWidget {
  const SudokuLevelSelectionScreen({super.key});

  @override
  State<SudokuLevelSelectionScreen> createState() =>
      _SudokuLevelSelectionScreenState();
}

class _SudokuLevelSelectionScreenState
    extends State<SudokuLevelSelectionScreen> {
  static const _levels = 12;
  int _completed = 0;

  /// Levels with a game that can be continued.
  Set<int> _unfinished = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final completed = await SudokuProgressService.getHighestCompletedLevel();
    final unfinished = {
      for (var level = 1; level <= _levels; level++)
        if (await SudokuSaveService.load(level) != null) level,
    };
    if (!mounted) return;
    setState(() {
      _completed = completed;
      _unfinished = unfinished;
    });
  }

  Future<void> _open(int level) async {
    await Navigator.of(context).push(gameRoute<void>(SudokuScreen(level: level)));
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    return GameScaffold(
      title: 'Sudoku',
      isMenu: true,
      accent: AppColors.sky,
      child: ListView(
        children: [
          Text('Finish a level to unlock the next one',
              textAlign: TextAlign.center,
              style: AppText.body(14, color: AppColors.muted)),
          for (final difficulty in SudokuDifficulty.values) ...[
            const SizedBox(height: 18),
            Text(difficulty.label,
                style: AppText.display(20,
                    color: sudokuDifficultyColors[difficulty]!)),
            const SizedBox(height: 10),
            Row(
              children: [
                for (var level = 1; level <= _levels; level++)
                  if (SudokuDifficulty.forLevel(level) == difficulty)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 5),
                        child: _tile(level, sudokuDifficultyColors[difficulty]!),
                      ),
                    ),
              ],
            ),
          ],
          const SizedBox(height: 12),
        ],
      ),
    );
  }

  Widget _tile(int level, Color color) {
    final done = level <= _completed;
    final unlocked = level <= _completed + 1;
    final started = unlocked && _unfinished.contains(level);
    return Pressable(
      onTap: unlocked ? () => _open(level) : null,
      label: 'Level $level${done ? ', completed' : unlocked ? '' : ', locked'}'
          '${started ? ', in progress' : ''}',
      child: SizedBox(
        height: 52 + MediaQuery.textScalerOf(context).scale(32),
        child: Panel(
          tint: unlocked ? color : null,
          padding: const EdgeInsets.all(8),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text('$level',
                  style: AppText.display(28,
                      color: Colors.white
                          .withValues(alpha: unlocked ? 1 : .35))),
              Icon(
                started
                    ? Icons.pause_circle_filled_rounded
                    : done
                    ? Icons.check_circle_rounded
                    : unlocked
                        ? Icons.play_arrow_rounded
                        : Icons.lock_rounded,
                size: 20,
                color: unlocked ? color : Colors.white.withValues(alpha: .35),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
