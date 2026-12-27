import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../core/app_theme.dart';
import '../../core/cosmic.dart';
import '../../core/fx.dart';
import '../../core/game_results.dart';
import '../../core/pause.dart';
import '../../core/speak.dart';
import '../../services/stats_service.dart';
import '../../services/sudoku_progress_service.dart';
import '../../services/sudoku_save_service.dart';
import 'sudoku_generator.dart';

SudokuPuzzle _generate((int, int) request) =>
    SudokuGenerator.generate(clues: request.$1, seed: request.$2);

class SudokuScreen extends StatefulWidget {
  final int level;

  /// Used by tests instead of a generated puzzle.
  final SudokuPuzzle? puzzle;

  const SudokuScreen({super.key, required this.level, this.puzzle});

  @override
  State<SudokuScreen> createState() => _SudokuScreenState();
}

class _SudokuScreenState extends State<SudokuScreen>
    with PausesWhenInactive {
  SudokuPuzzle? _puzzle;
  List<int> _cells = [];
  final Map<int, Set<int>> _notes = {};
  int? _selected;
  bool _noteMode = false;
  bool _done = false;
  int _mistakes = 0;
  int _hints = 0;
  int _seconds = 0;
  bool _paused = false;

  /// True once there is something worth keeping when the player leaves.
  bool _touched = false;
  late final _clock = GameClock(() => setState(() => _seconds++));

  SudokuDifficulty get _difficulty => SudokuDifficulty.forLevel(widget.level);

  int get _score => _difficulty.score(
      seconds: _seconds, mistakes: _mistakes, hints: _hints);

  @override
  void initState() {
    super.initState();
    unawaited(_open());
  }

  @override
  void dispose() {
    _clock.stop();
    _save();
    super.dispose();
  }

  @override
  void onAppInactive() {
    if (!_clock.isRunning) return;
    _clock.stop();
    setState(() => _paused = true);
    _save();
  }

  void _resume() {
    setState(() => _paused = false);
    _clock.resume();
  }

  /// Keeps the game on the device, so that leaving never loses it.
  void _save() {
    final puzzle = _puzzle;
    if (puzzle == null || _done || !_touched) return;
    unawaited(SudokuSaveService.save(
      widget.level,
      SudokuSave(
        puzzle: puzzle,
        cells: _cells,
        notes: _notes,
        mistakes: _mistakes,
        hints: _hints,
        seconds: _seconds,
      ),
    ));
  }

  /// Goes on with the unfinished game of this level, or starts a new one.
  Future<void> _open() async {
    final saved = await SudokuSaveService.load(widget.level);
    if (!mounted) return;
    if (saved == null) return _load();
    setState(() {
      _puzzle = saved.puzzle;
      _cells = [...saved.cells];
      _notes.addAll(saved.notes);
      _mistakes = saved.mistakes;
      _hints = saved.hints;
      _seconds = saved.seconds;
      _touched = true;
    });
    _startClock();
  }

  void _startClock() {
    final state = WidgetsBinding.instance.lifecycleState;
    if (state == null || state == AppLifecycleState.resumed) {
      _clock.restart();
    } else {
      // The app was left while the puzzle was being made.
      setState(() => _paused = true);
    }
  }

  Future<void> _askNewPuzzle() async {
    if (_puzzle == null || _done) return;
    if (_touched) {
      final confirmed = await askConfirm(
        context,
        title: 'Start a new puzzle?',
        message: 'You will lose your progress in this one.',
        confirm: 'New puzzle',
        cancel: 'Keep playing',
      );
      if (!confirmed || !mounted) return;
    }
    await _load();
  }

  Future<void> _load() async {
    _clock.stop();
    setState(() {
      _puzzle = null;
      _paused = false;
      _touched = false;
    });
    await SudokuSaveService.clear(widget.level);
    // A new puzzle each time, generated away from the UI thread.
    final SudokuPuzzle puzzle = widget.puzzle ??
        await compute(
            _generate, (_difficulty.clues, math.Random().nextInt(1 << 31)));
    if (!mounted) return;
    setState(() {
      _puzzle = puzzle;
      _cells = [...puzzle.clues];
      _notes.clear();
      _selected = null;
      _noteMode = false;
      _done = false;
      _mistakes = 0;
      _hints = 0;
      _seconds = 0;
    });
    _startClock();
  }

  bool _isWrong(int cell) =>
      _cells[cell] != 0 && _cells[cell] != _puzzle!.solution[cell];

  bool _editable(int cell) =>
      !_done && _cells[cell] != _puzzle!.solution[cell];

  static bool _related(int a, int b) =>
      a ~/ 9 == b ~/ 9 ||
      a % 9 == b % 9 ||
      SudokuGenerator.box(a) == SudokuGenerator.box(b);

  void _enter(int digit) {
    final cell = _selected;
    if (cell == null || !_editable(cell)) return;
    _touched = true;
    if (_noteMode) {
      Fx.select();
      setState(() {
        _cells[cell] = 0;
        final notes = _notes.putIfAbsent(cell, () => {});
        if (!notes.remove(digit)) notes.add(digit);
      });
      _save();
      return;
    }
    if (_cells[cell] == digit) return;
    setState(() {
      _cells[cell] = digit;
      _notes.remove(cell);
    });
    if (_isWrong(cell)) {
      Fx.bad();
      setState(() => _mistakes++);
      speak(context, '$digit is wrong');
      _save();
    } else {
      _placed(cell);
    }
  }

  void _placed(int cell) {
    Fx.click();
    speak(context, '${_cells[cell]} is right');
    setState(() {
      for (final entry in _notes.entries) {
        if (_related(entry.key, cell)) entry.value.remove(_cells[cell]);
      }
    });
    if (listEquals(_cells, _puzzle!.solution)) {
      unawaited(_finish());
    } else {
      _save();
    }
  }

  void _clear() {
    final cell = _selected;
    if (cell == null || !_editable(cell)) return;
    setState(() {
      _cells[cell] = 0;
      _notes.remove(cell);
    });
    _save();
  }

  void _hint() {
    if (_done) return;
    final empty = [
      for (var i = 0; i < 81; i++)
        if (_cells[i] != _puzzle!.solution[i]) i,
    ];
    if (empty.isEmpty) return;
    final cell = empty.contains(_selected)
        ? _selected!
        : empty[math.Random().nextInt(empty.length)];
    _touched = true;
    setState(() {
      _hints++;
      _selected = cell;
      _cells[cell] = _puzzle!.solution[cell];
      _notes.remove(cell);
    });
    _placed(cell);
  }

  Future<void> _finish() async {
    _clock.stop();
    setState(() => _done = true);
    Fx.good();
    await SudokuProgressService.completeLevel(widget.level);
    final score = _score;
    final newBest = await GameResults.record(
      gameTitle: 'Sudoku',
      statId: StatsService.gameSudoku,
      score: score,
    );
    // Last, so that a crash before this can only repeat the final step.
    await SudokuSaveService.clear(widget.level);
    if (!mounted) return;
    await showResultDialog(
      context,
      title: 'Solved!',
      message: '${_time(_seconds)}  •  $_mistakes mistakes  •  $_hints hints',
      score: score,
      best: StatsService().getBestScore(gameID: StatsService.gameSudoku),
      newBest: newBest,
      celebrate: true,
      color: AppColors.sky,
      actions: [
        ResultAction('Levels', () => Navigator.of(context).pop(),
            icon: Icons.grid_view_rounded),
        ResultAction('New puzzle', _load),
      ],
    );
  }

  static String _time(int seconds) =>
      '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    return GameScaffold(
      title: 'Level ${widget.level}  •  ${_difficulty.label}',
      accent: AppColors.sky,
      actions: [
        RoundIconButton(
            icon: Icons.refresh_rounded,
            label: 'New puzzle',
            onTap: _puzzle == null || _done || _paused
                ? null
                : () => unawaited(_askNewPuzzle())),
      ],
      child: _puzzle == null
          ? const Center(child: CircularProgressIndicator())
          : _paused
              ? PausedPanel(
                  color: AppColors.sky,
                  message: 'Time  ${_time(_seconds)}',
                  onResume: _resume)
              : LayoutBuilder(builder: (context, constraints) {
          // Nine numbers in a row would be too small to tap on phones.
          final twoRows = constraints.maxWidth / 9 - 4 < 44;
          return Column(
              children: [
                StatRow([
                  StatPill(label: 'TIME', value: _time(_seconds)),
                  StatPill(
                      label: 'MISTAKES',
                      value: '$_mistakes',
                      color: AppColors.coral),
                  StatPill(
                      label: 'LEFT',
                      value: '${_cells.where((v) => v == 0).length}',
                      color: AppColors.teal),
                ]),
                const SizedBox(height: 10),
                Expanded(
                  child: Center(
                    child: AspectRatio(aspectRatio: 1, child: _buildBoard()),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    _tool(Icons.backspace_outlined, 'Erase', _clear),
                    const SizedBox(width: 8),
                    _tool(Icons.edit_rounded,
                        _noteMode ? 'Notes on' : 'Notes',
                        () => setState(() => _noteMode = !_noteMode),
                        active: _noteMode),
                    const SizedBox(width: 8),
                    _tool(Icons.lightbulb_outline_rounded, 'Hint', _hint),
                  ],
                ),
                const SizedBox(height: 10),
                if (twoRows) ...[
                  Row(children: [
                    for (var digit = 1; digit <= 5; digit++)
                      Expanded(child: _digit(digit, 46)),
                  ]),
                  const SizedBox(height: 6),
                  Row(children: [
                    for (var digit = 6; digit <= 9; digit++)
                      Expanded(child: _digit(digit, 46)),
                  ]),
                ] else
                  Row(
                    children: [
                      for (var digit = 1; digit <= 9; digit++)
                        Expanded(child: _digit(digit, 54)),
                    ],
                  ),
              ],
            );
          }),
    );
  }

  Widget _buildBoard() {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: const Color(0xFF6F7DBB),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          for (var r = 0; r < 9; r++)
            Expanded(
              child: Row(
                children: [
                  for (var c = 0; c < 9; c++)
                    Expanded(child: _cell(r * 9 + c)),
                ],
              ),
            ),
        ],
      ),
    );
  }

  void _select(int index) {
    Fx.select();
    setState(() => _selected = index);
  }

  Widget _cell(int index) {
    final value = _cells[index];
    final given = _puzzle!.clues[index] != 0;
    final wrong = _isWrong(index);
    final selected = _selected;
    final Color background;
    if (index == selected) {
      background = const Color(0xFF4C62C9);
    } else if (selected != null && value != 0 && value == _cells[selected]) {
      background = const Color(0xFF3A4A96);
    } else if (selected != null && _related(index, selected)) {
      background = const Color(0xFF26315F);
    } else {
      background = const Color(0xFF182046);
    }
    final notes = _notes[index] ?? const <int>{};
    // Thick lines between boxes, thin lines between cells.
    double gap(int position) => position % 3 == 2 && position != 8 ? 2.5 : .5;
    return Semantics(
      button: true,
      selected: index == selected,
      label: 'Row ${index ~/ 9 + 1} column ${index % 9 + 1}',
      value: value == 0
          ? notes.isEmpty
              ? 'empty'
              : 'empty, notes ${(notes.toList()..sort()).join(' ')}'
          : given
              ? '$value, given'
              : '$value${wrong ? ', wrong' : ''}',
      excludeSemantics: true,
      onTap: () => _select(index),
      child: GestureDetector(
        key: ValueKey('sudoku$index'),
        onTap: () => _select(index),
        child: Container(
          margin: EdgeInsets.only(
              right: gap(index % 9), bottom: gap(index ~/ 9), left: .5, top: .5),
          color: background,
          alignment: Alignment.center,
          child: value != 0
              ? FittedBox(
                  child: Text(
                    '$value',
                    style: AppText.display(24,
                        color: wrong
                            ? const Color(0xFFFF8C98)
                            : given
                                ? Colors.white
                                : AppColors.teal),
                  ),
                )
              : notes.isEmpty
                  ? null
                  : Column(
                      children: [
                        for (var r = 0; r < 3; r++)
                          Expanded(
                            child: Row(
                              children: [
                                for (var c = 1; c <= 3; c++)
                                  Expanded(
                                    child: FittedBox(
                                      child: Text(
                                        notes.contains(r * 3 + c)
                                            ? '${r * 3 + c}'
                                            : ' ',
                                        style: AppText.body(11,
                                            color: AppColors.muted),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                      ],
                    ),
        ),
      ),
    );
  }

  Widget _tool(IconData icon, String label, VoidCallback onTap,
      {bool active = false}) {
    return Expanded(
      child: Pressable(
        onTap: onTap,
        label: label,
        child: Container(
          height: 44,
          decoration: BoxDecoration(
            color: active ? AppColors.violet : Colors.white.withValues(alpha: .1),
            borderRadius: BorderRadius.circular(14),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              children: [
                Icon(icon, size: 20),
                const SizedBox(width: 6),
                Text(label, style: AppText.body(14, weight: FontWeight.w600)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _digit(int digit, double height) {
    final placed = [
      for (var i = 0; i < 81; i++)
        if (_cells[i] == digit && !_isWrong(i)) i,
    ].length;
    final available = placed < 9;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Pressable(
        key: ValueKey('digit$digit'),
        onTap: available ? () => _enter(digit) : null,
        label: '$digit',
        child: Container(
          height: height,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: available
                ? const Color(0xFF38427A)
                : Colors.white.withValues(alpha: .04),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text('$digit',
              style: AppText.display(26,
                  color: Colors.white.withValues(alpha: available ? 1 : .25))),
        ),
      ),
    );
  }
}
