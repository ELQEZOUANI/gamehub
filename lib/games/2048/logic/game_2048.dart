import 'dart:math';

enum MoveDirection { up, down, left, right }

class Tile {
  final int id;
  int value;
  int row;
  int col;
  bool merged = false;

  Tile(this.id, this.value, this.row, this.col);
}

/// Rules of 2048, without any UI.
class Game2048 {
  final int size;
  final Random _random;
  int _nextId = 0;

  List<Tile> tiles = [];

  /// Tiles swallowed by the last move, kept so they can slide into place.
  List<Tile> swallowed = [];
  int score = 0;

  /// True once the player chose to go on after reaching the target.
  bool keepPlaying = false;

  Game2048(this.size, {Random? random}) : _random = random ?? Random();

  /// A 3x3 board cannot hold enough tiles to build 2048.
  static int targetFor(int size) => switch (size) {
        3 => 256,
        4 => 2048,
        _ => 4096,
      };

  int get target => targetFor(size);

  bool get reachedTarget => tiles.any((t) => t.value >= target);

  List<List<int>> get grid {
    final result = List.generate(size, (_) => List.filled(size, 0));
    for (final tile in tiles) {
      result[tile.row][tile.col] = tile.value;
    }
    return result;
  }

  void start() {
    tiles = [];
    swallowed = [];
    score = 0;
    keepPlaying = false;
    addRandomTile();
    addRandomTile();
  }

  void load(List<List<int>> grid, {int score = 0, bool keepPlaying = false}) {
    if (grid.length != size || grid.any((row) => row.length != size)) {
      throw const FormatException('Wrong board size');
    }
    tiles = [
      for (var r = 0; r < size; r++)
        for (var c = 0; c < size; c++)
          if (grid[r][c] != 0) Tile(_nextId++, grid[r][c], r, c),
    ];
    if (tiles.isEmpty) throw const FormatException('Empty board');
    swallowed = [];
    this.score = score;
    this.keepPlaying = keepPlaying;
  }

  void loadJson(Map<String, dynamic> state) => load(
        [
          for (final row in state['grid'] as List)
            [for (final value in row as List) value as int],
        ],
        score: state['score'] as int,
        keepPlaying: state['keepPlaying'] as bool? ?? false,
      );

  /// True when starting again would lose something.
  bool get inProgress => !isOver && (score > 0 || tiles.length > 2);

  void addRandomTile() {
    final current = grid;
    final empty = [
      for (var r = 0; r < size; r++)
        for (var c = 0; c < size; c++)
          if (current[r][c] == 0) (r, c),
    ];
    if (empty.isEmpty) return;
    final (r, c) = empty[_random.nextInt(empty.length)];
    tiles.add(Tile(_nextId++, _random.nextInt(10) == 0 ? 4 : 2, r, c));
  }

  /// Slides every tile. Returns the points won, or null if nothing moved.
  int? move(MoveDirection direction) {
    final horizontal = direction == MoveDirection.left ||
        direction == MoveDirection.right;
    final forward =
        direction == MoveDirection.right || direction == MoveDirection.down;
    var moved = false;
    var points = 0;
    final gone = <Tile>[];

    for (var line = 0; line < size; line++) {
      int along(Tile t) => horizontal ? t.col : t.row;
      final lineTiles = tiles
          .where((t) => (horizontal ? t.row : t.col) == line)
          .toList()
        ..sort((a, b) => forward
            ? along(b).compareTo(along(a))
            : along(a).compareTo(along(b)));

      void place(Tile tile, int index) {
        final position = forward ? size - 1 - index : index;
        if (along(tile) != position) moved = true;
        horizontal ? tile.col = position : tile.row = position;
      }

      Tile? last;
      var next = 0;
      for (final tile in lineTiles) {
        tile.merged = false;
        if (last != null && !last.merged && last.value == tile.value) {
          place(tile, next - 1);
          last.value *= 2;
          last.merged = true;
          points += last.value;
          gone.add(tile);
          moved = true;
        } else {
          place(tile, next++);
          last = tile;
        }
      }
    }

    if (!moved) return null;
    tiles.removeWhere(gone.contains);
    swallowed = gone;
    score += points;
    return points;
  }

  bool get isOver {
    if (tiles.length < size * size) return false;
    final g = grid;
    for (var r = 0; r < size; r++) {
      for (var c = 0; c < size; c++) {
        if (c + 1 < size && g[r][c] == g[r][c + 1]) return false;
        if (r + 1 < size && g[r][c] == g[r + 1][c]) return false;
      }
    }
    return true;
  }
}
