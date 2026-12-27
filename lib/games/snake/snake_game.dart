import 'dart:math';

enum SnakeDirection {
  up(0, -1),
  down(0, 1),
  left(-1, 0),
  right(1, 0);

  final int dx;
  final int dy;

  const SnakeDirection(this.dx, this.dy);

  bool isOpposite(SnakeDirection other) =>
      dx + other.dx == 0 && dy + other.dy == 0;
}

/// Rules of Snake, without any UI.
class SnakeGame {
  static const size = 17;

  final Random _random;

  /// Head first.
  List<Point<int>> body = const [Point(6, 8), Point(5, 8), Point(4, 8)];

  /// The body before the last step, used to draw smooth movement.
  List<Point<int>> previousBody = const [Point(6, 8), Point(5, 8), Point(4, 8)];
  SnakeDirection direction = SnakeDirection.right;
  Point<int> food = const Point(12, 8);
  int score = 0;
  bool isOver = false;
  bool isComplete = false;

  /// Turns wait here and are used one per step, so two quick swipes can never
  /// turn the snake back into itself.
  final List<SnakeDirection> _turns = [];

  SnakeGame({Random? random}) : _random = random ?? Random();

  Duration get stepTime =>
      Duration(milliseconds: max(95, 210 - (score ~/ 10) * 4));

  void turn(SnakeDirection next) {
    final last = _turns.isEmpty ? direction : _turns.last;
    if (_turns.length >= 2 || next == last || next.isOpposite(last)) return;
    _turns.add(next);
  }

  /// Moves one cell. Returns true when food was eaten.
  bool step() {
    if (isOver) return false;
    if (_turns.isNotEmpty) direction = _turns.removeAt(0);
    final head = Point(body.first.x + direction.dx, body.first.y + direction.dy);
    final ate = head == food;
    // The tail moves away during this step, so its cell is free to enter.
    final obstacles = ate ? body : body.take(body.length - 1);
    if (head.x < 0 ||
        head.y < 0 ||
        head.x >= size ||
        head.y >= size ||
        obstacles.contains(head)) {
      previousBody = body;
      isOver = true;
      return false;
    }
    previousBody = body;
    body = [head, ...ate ? body : body.take(body.length - 1)];
    if (ate) {
      score += 10;
      _placeFood();
    }
    return ate;
  }

  void _placeFood() {
    final taken = body.toSet();
    final free = [
      for (var x = 0; x < size; x++)
        for (var y = 0; y < size; y++)
          if (!taken.contains(Point(x, y))) Point(x, y),
    ];
    if (free.isEmpty) {
      isComplete = true;
      isOver = true;
    } else {
      food = free[_random.nextInt(free.length)];
    }
  }
}
