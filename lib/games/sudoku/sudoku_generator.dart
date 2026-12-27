import 'dart:math';

class SudokuPuzzle {
  /// 81 cells, row by row. 0 is an empty cell.
  final List<int> clues;
  final List<int> solution;

  const SudokuPuzzle(this.clues, this.solution);
}

/// Makes puzzles that always have exactly one solution.
class SudokuGenerator {
  static const _all = 0x1FF;

  /// The same [seed] always gives the same puzzle.
  static SudokuPuzzle generate({required int clues, required int seed}) {
    final random = Random(seed);
    final solution = _solvedGrid(random);
    final cells = [...solution];
    var left = 81;
    // Remove numbers in a random order, as long as the solution stays unique.
    for (final i in List.generate(81, (i) => i)..shuffle(random)) {
      if (left <= clues) break;
      final value = cells[i];
      cells[i] = 0;
      if (countSolutions(cells) == 1) {
        left--;
      } else {
        cells[i] = value;
      }
    }
    return SudokuPuzzle(List.unmodifiable(cells), List.unmodifiable(solution));
  }

  /// Shuffles a valid grid in ways that keep it valid.
  static List<int> _solvedGrid(Random random) {
    List<int> order() => [
          for (final band in [0, 1, 2]..shuffle(random))
            for (final line in [0, 1, 2]..shuffle(random)) band * 3 + line,
        ];
    final rows = order();
    final columns = order();
    final digits = List.generate(9, (i) => i + 1)..shuffle(random);
    final flip = random.nextBool();
    return [
      for (var r = 0; r < 9; r++)
        for (var c = 0; c < 9; c++)
          () {
            final row = rows[flip ? c : r];
            final column = columns[flip ? r : c];
            return digits[(row * 3 + row ~/ 3 + column) % 9];
          }(),
    ];
  }

  static int box(int cell) => (cell ~/ 27) * 3 + (cell % 9) ~/ 3;

  /// Counts solutions, stopping at [limit].
  static int countSolutions(List<int> cells, {int limit = 2}) {
    final grid = [...cells];
    final rows = List.filled(9, 0);
    final columns = List.filled(9, 0);
    final boxes = List.filled(9, 0);
    for (var i = 0; i < 81; i++) {
      if (grid[i] == 0) continue;
      final bit = 1 << (grid[i] - 1);
      if ((rows[i ~/ 9] | columns[i % 9] | boxes[box(i)]) & bit != 0) return 0;
      rows[i ~/ 9] |= bit;
      columns[i % 9] |= bit;
      boxes[box(i)] |= bit;
    }

    var found = 0;
    void search() {
      // Continue with the empty cell that has the fewest candidates.
      var target = -1;
      var candidates = 0;
      var fewest = 10;
      for (var i = 0; i < 81 && fewest > 1; i++) {
        if (grid[i] != 0) continue;
        final free = _all & ~(rows[i ~/ 9] | columns[i % 9] | boxes[box(i)]);
        var count = 0;
        for (var bits = free; bits != 0; bits &= bits - 1) {
          count++;
        }
        if (count < fewest) {
          fewest = count;
          target = i;
          candidates = free;
        }
      }
      if (target < 0) {
        found++;
        return;
      }
      for (var bits = candidates; bits != 0 && found < limit; bits &= bits - 1) {
        final bit = bits & -bits;
        grid[target] = bit.bitLength;
        rows[target ~/ 9] |= bit;
        columns[target % 9] |= bit;
        boxes[box(target)] |= bit;
        search();
        rows[target ~/ 9] &= ~bit;
        columns[target % 9] &= ~bit;
        boxes[box(target)] &= ~bit;
      }
      grid[target] = 0;
    }

    search();
    return found;
  }
}

enum SudokuDifficulty {
  easy('Easy', 40, 500),
  medium('Medium', 34, 1000),
  hard('Hard', 30, 1500),
  expert('Expert', 27, 2000);

  final String label;
  final int clues;
  final int points;

  const SudokuDifficulty(this.label, this.clues, this.points);

  /// Points lost per second. Harder puzzles take longer, so they lose less.
  double get _perSecond => switch (this) {
        easy => 1,
        medium => .75,
        hard => .5,
        expert => .4,
      };

  /// Time costs at most half of the points: a slow Expert puzzle solved
  /// without help is still worth more than a quick Easy one.
  int score({required int seconds, int mistakes = 0, int hints = 0}) {
    final time = min((seconds * _perSecond).round(), points ~/ 2);
    return max(50, points - time - mistakes * 25 - hints * 60);
  }

  /// Levels 1-3 are easy, 4-6 medium, 7-9 hard and 10-12 expert.
  static SudokuDifficulty forLevel(int level) =>
      values[((level - 1) ~/ 3).clamp(0, values.length - 1)];
}
