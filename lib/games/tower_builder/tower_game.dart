import 'dart:math';

/// A horizontal slab. Positions and widths are fractions of the play area.
class TowerBlock {
  final double left;
  final double width;

  const TowerBlock(this.left, this.width);

  double get right => left + width;
}

enum DropResult { missed, trimmed, perfect }

/// Rules of Tower Builder, without any UI.
class TowerGame {
  static const startWidth = .5;

  /// A drop this close to the edge below counts as perfect.
  static const perfectTolerance = .014;

  final List<TowerBlock> blocks = [
    const TowerBlock((1 - startWidth) / 2, startWidth),
  ];

  /// Left edge of the moving slab, which is as wide as the top of the tower.
  double movingLeft = 0;
  int _heading = 1;
  int score = 0;
  int perfectStreak = 0;
  bool isOver = false;

  /// The piece cut off by the last drop.
  TowerBlock? offcut;

  TowerBlock get top => blocks.last;
  int get floors => blocks.length - 1;

  /// Play-area widths per second.
  double get speed => min(1.35, .5 + floors * .02);

  void advance(double seconds) {
    if (isOver) return;
    final limit = 1 - top.width;
    movingLeft += _heading * speed * seconds;
    if (movingLeft >= limit) {
      movingLeft = limit;
      _heading = -1;
    } else if (movingLeft <= 0) {
      movingLeft = 0;
      _heading = 1;
    }
  }

  /// Sends the moving slab back to its side, after a pause.
  void relaunch() {
    if (!isOver) _launch();
  }

  DropResult drop() {
    final width = top.width;
    final offset = movingLeft - top.left;
    offcut = null;

    if (offset.abs() <= perfectTolerance) {
      perfectStreak++;
      score += 1 + min(perfectStreak, 5);
      // From the third perfect drop in a row the tower grows back a little.
      final newWidth =
          perfectStreak >= 3 ? min(startWidth, width + .03) : width;
      final left = (top.left - (newWidth - width) / 2)
          .clamp(0.0, 1 - newWidth)
          .toDouble();
      blocks.add(TowerBlock(left, newWidth));
      _launch();
      return DropResult.perfect;
    }

    perfectStreak = 0;
    if (offset.abs() >= width) {
      offcut = TowerBlock(movingLeft, width);
      isOver = true;
      return DropResult.missed;
    }
    final kept = width - offset.abs();
    offcut = offset > 0
        ? TowerBlock(top.right, offset)
        : TowerBlock(movingLeft, -offset);
    blocks.add(TowerBlock(max(movingLeft, top.left), kept));
    score++;
    _launch();
    return DropResult.trimmed;
  }

  /// The next slab comes from the other side each time.
  void _launch() {
    final fromLeft = floors.isEven;
    movingLeft = fromLeft ? 0 : 1 - top.width;
    _heading = fromLeft ? 1 : -1;
  }
}
