import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

enum GameIconKind {
  tiles2048,
  ticTacToe,
  rps,
  reaction,
  sketch,
  memory,
  simon,
  wordGuess,
  snake,
  sudoku,
  tower,
}

/// App-style icon of a game, drawn entirely in vectors.
///
/// Pass [animation] (0..1, looping) to give the drawing a gentle motion.
class GameIcon extends StatelessWidget {
  final GameIconKind kind;
  final Color from;
  final Color to;
  final double size;
  final ValueListenable<double>? animation;

  const GameIcon({
    super.key,
    required this.kind,
    required this.from,
    required this.to,
    this.size = 64,
    this.animation,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: size,
      child: Stack(
        fit: StackFit.expand,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(size * .27),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [from, to],
              ),
              boxShadow: [
                BoxShadow(
                  color: to.withValues(alpha: .4),
                  blurRadius: size * .18,
                  offset: Offset(0, size * .08),
                ),
              ],
            ),
            child: CustomPaint(painter: _GlossPainter()),
          ),
          RepaintBoundary(
            child: CustomPaint(painter: _GlyphPainter(kind, animation)),
          ),
        ],
      ),
    );
  }
}

class _GlossPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final shape = RRect.fromRectAndRadius(
        Offset.zero & size, Radius.circular(size.width * .27));
    canvas.save();
    canvas.clipRRect(shape);
    final gloss = Rect.fromLTWH(-size.width * .25, -size.height * .62,
        size.width * 1.5, size.height * 1.1);
    canvas.drawOval(
      gloss,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.white.withValues(alpha: .34),
            Colors.white.withValues(alpha: .05),
          ],
        ).createShader(gloss),
    );
    canvas.restore();
    canvas.drawRRect(
      shape.deflate(size.width * .012),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = size.width * .022
        ..color = Colors.white.withValues(alpha: .28),
    );
  }

  @override
  bool shouldRepaint(_GlossPainter old) => false;
}

/// Draws in a 100 x 100 space, scaled to the icon.
class _GlyphPainter extends CustomPainter {
  final GameIconKind kind;
  final ValueListenable<double>? animation;

  _GlyphPainter(this.kind, this.animation) : super(repaint: animation);

  static const _ink = Color(0xFF232A4D);
  static const _amber = Color(0xFFFFC53D);
  static const _rose = Color(0xFFFF5D73);
  static const _mint = Color(0xFF2FD4A7);
  static const _azure = Color(0xFF3FA9FF);

  @override
  void paint(Canvas canvas, Size size) {
    final t = animation?.value ?? 0;
    // -1..1, back to the start at the end of each loop.
    final wave = math.sin(t * 2 * math.pi);
    canvas.save();
    canvas.scale(size.width / 100, size.height / 100);
    switch (kind) {
      case GameIconKind.tiles2048:
        _tiles(canvas, wave);
      case GameIconKind.ticTacToe:
        _ticTacToe(canvas, wave);
      case GameIconKind.rps:
        _rps(canvas, wave);
      case GameIconKind.reaction:
        _reaction(canvas, t, wave);
      case GameIconKind.sketch:
        _sketch(canvas, wave);
      case GameIconKind.memory:
        _memory(canvas, wave);
      case GameIconKind.simon:
        _simon(canvas, t);
      case GameIconKind.wordGuess:
        _word(canvas, wave);
      case GameIconKind.snake:
        _snake(canvas, wave);
      case GameIconKind.sudoku:
        _sudoku(canvas, t);
      case GameIconKind.tower:
        _tower(canvas, wave);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_GlyphPainter old) =>
      old.kind != kind || old.animation != animation;

  // --- helpers -------------------------------------------------------------

  static Paint _fill(Color color) => Paint()..color = color;

  static Paint _stroke(Color color, double width) => Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  static void _box(Canvas canvas, Rect rect, double radius, Color color) {
    final shape = RRect.fromRectAndRadius(rect, Radius.circular(radius));
    canvas.drawRRect(
        shape.shift(const Offset(0, 3)), _fill(const Color(0x33000022)));
    canvas.drawRRect(
      shape,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color.lerp(color, Colors.white, .3)!, color],
        ).createShader(rect),
    );
  }

  static final Map<(String, double, Color), TextPainter> _texts = {};

  static void _text(
      Canvas canvas, String text, Offset center, double size, Color color) {
    final painter = _texts.putIfAbsent(
      (text, size, color),
      () => TextPainter(
        textDirection: TextDirection.ltr,
        text: TextSpan(
          text: text,
          style: TextStyle(
              fontSize: size, color: color, fontWeight: FontWeight.w900),
        ),
      )..layout(),
    );
    painter.paint(
        canvas, center - Offset(painter.width / 2, painter.height / 2));
  }

  // --- glyphs --------------------------------------------------------------

  void _tiles(Canvas canvas, double wave) {
    void tile(double x, double y, String text, Color color, Color ink) {
      _box(canvas, Rect.fromLTWH(x, y, 28, 28), 8, color);
      _text(canvas, text, Offset(x + 14, y + 14), 18, ink);
    }

    tile(20, 20, '2', Colors.white, _ink);
    tile(52, 20 + wave.abs() * 2, '0', const Color(0xFFFFE08A), _ink);
    tile(20, 52, '4', const Color(0xFFFFB03A), Colors.white);
    tile(52, 52 - wave.abs() * 2, '8', _rose, Colors.white);
  }

  void _ticTacToe(Canvas canvas, double wave) {
    final grid = _stroke(Colors.white.withValues(alpha: .55), 4);
    for (final p in [41.0, 59.0]) {
      canvas.drawLine(Offset(p, 22), Offset(p, 78), grid);
      canvas.drawLine(Offset(22, p), Offset(78, p), grid);
    }
    final x = _stroke(Colors.white, 8);
    void cross(double cx, double cy, double r) {
      canvas.drawLine(Offset(cx - r, cy - r), Offset(cx + r, cy + r), x);
      canvas.drawLine(Offset(cx + r, cy - r), Offset(cx - r, cy + r), x);
    }

    cross(29, 29, 6 + wave * .8);
    cross(50, 50, 6 + wave * .8);
    cross(71, 71, 6 + wave * .8);
    final o = _stroke(_amber, 7);
    canvas.drawCircle(const Offset(71, 29), 7 - wave * .8, o);
    canvas.drawCircle(const Offset(29, 71), 7 - wave * .8, o);
  }

  void _rps(Canvas canvas, double wave) {
    void disc(Offset center, Color color, RpsShape shape, double angle) {
      canvas.drawCircle(center + const Offset(0, 3), 19.5,
          _fill(const Color(0x33000022)));
      canvas.drawCircle(center, 19.5, _fill(Colors.white));
      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.rotate(angle);
      paintRpsShape(canvas, shape, 13, color);
      canvas.restore();
    }

    disc(const Offset(50, 31), _rose, RpsShape.scissors, wave * .12);
    disc(const Offset(29, 65), _azure, RpsShape.paper, wave * .12);
    disc(const Offset(71, 65), const Color(0xFF7D88A8), RpsShape.rock,
        wave * .12);
  }

  void _reaction(Canvas canvas, double t, double wave) {
    for (final shift in [0.0, .5]) {
      final p = (t + shift) % 1;
      canvas.drawCircle(const Offset(50, 50), 18 + p * 24,
          _stroke(Colors.white.withValues(alpha: (1 - p) * .5), 3));
    }
    final bolt = Path()
      ..moveTo(57, 15)
      ..lineTo(28, 55)
      ..lineTo(46, 55)
      ..lineTo(41, 85)
      ..lineTo(73, 43)
      ..lineTo(54, 43)
      ..close();
    canvas.save();
    canvas.translate(50, 50);
    canvas.scale(1 + wave * .04);
    canvas.translate(-50, -50);
    canvas.drawPath(bolt.shift(const Offset(0, 4)),
        _stroke(const Color(0x33000022), 7));
    canvas.drawPath(bolt, _stroke(Colors.white, 7));
    canvas.drawPath(
      bolt,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFFFE169), Color(0xFFFFA62B)],
        ).createShader(const Rect.fromLTWH(20, 15, 60, 70)),
    );
    canvas.restore();
  }

  void _sketch(Canvas canvas, double wave) {
    final line = Path()
      ..moveTo(20, 74)
      ..cubicTo(30, 58, 36, 88, 47, 75)
      ..cubicTo(55, 66, 60, 86, 78, 76);
    canvas.drawPath(line, _stroke(Colors.white.withValues(alpha: .9), 5.5));
    canvas.save();
    canvas.translate(36 + wave * 3, 64);
    canvas.rotate(math.pi / 4 + wave * .05);
    // The pencil points down at the origin.
    canvas.drawPath(
        Path()
          ..moveTo(0, 0)
          ..lineTo(-8.5, -15)
          ..lineTo(8.5, -15)
          ..close(),
        _fill(const Color(0xFFFFE3BF)));
    canvas.drawPath(
        Path()
          ..moveTo(0, 0)
          ..lineTo(-3.4, -6)
          ..lineTo(3.4, -6)
          ..close(),
        _fill(_ink));
    canvas.drawRect(
        const Rect.fromLTRB(-8.5, -46, 0, -15), _fill(const Color(0xFFFFD257)));
    canvas.drawRect(
        const Rect.fromLTRB(0, -46, 8.5, -15), _fill(const Color(0xFFFFAE2E)));
    canvas.drawRect(const Rect.fromLTRB(-8.5, -51, 8.5, -46),
        _fill(const Color(0xFFDDE3F5)));
    canvas.drawRRect(
        RRect.fromRectAndCorners(const Rect.fromLTRB(-8.5, -60, 8.5, -51),
            topLeft: const Radius.circular(5),
            topRight: const Radius.circular(5)),
        _fill(_rose));
    canvas.restore();
  }

  void _memory(Canvas canvas, double wave) {
    void card(Offset center, double angle, double flip, bool front) {
      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.rotate(angle);
      canvas.scale(flip, 1);
      const rect = Rect.fromLTWH(-17, -23, 34, 46);
      _box(canvas, rect, 8, front ? Colors.white : const Color(0xFF6C5CE7));
      if (front) {
        canvas.drawPath(_star(12), _fill(_rose));
      } else {
        canvas.drawRRect(
            RRect.fromRectAndRadius(rect.deflate(5), const Radius.circular(4)),
            _stroke(Colors.white.withValues(alpha: .6), 2.2));
        canvas.drawCircle(
            Offset.zero, 6, _fill(Colors.white.withValues(alpha: .75)));
      }
      canvas.restore();
    }

    card(const Offset(37, 49), -.2, 1, false);
    card(const Offset(62, 52), .16 + wave * .03, 1 - wave.abs() * .14, true);
  }

  static Path _star(double r) {
    final path = Path();
    for (var i = 0; i < 10; i++) {
      final radius = i.isEven ? r : r * .48;
      final angle = -math.pi / 2 + i * math.pi / 5;
      final p = Offset(math.cos(angle) * radius, math.sin(angle) * radius);
      i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
    }
    return path..close();
  }

  void _simon(Canvas canvas, double t) {
    const colors = [_rose, _azure, _mint, _amber];
    final lit = (t * 4).floor() % 4;
    const center = Offset(50, 50);
    canvas.drawCircle(
        const Offset(50, 53), 33, _fill(const Color(0x33000022)));
    canvas.drawCircle(center, 33, _fill(_ink));
    for (var i = 0; i < 4; i++) {
      final on = animation != null && i == lit;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: 21),
        -math.pi + i * math.pi / 2 + .22,
        math.pi / 2 - .44,
        false,
        _stroke(on ? Color.lerp(colors[i], Colors.white, .55)! : colors[i], 14),
      );
    }
    canvas.drawCircle(center, 8, _fill(Colors.white));
  }

  void _word(Canvas canvas, double wave) {
    void letter(double x, double dy, String text, Color color, Color ink) {
      _box(canvas, Rect.fromLTWH(x, 30 + dy, 23, 28), 7, color);
      _text(canvas, text, Offset(x + 11.5, 44 + dy), 18, ink);
    }

    letter(12.5, 0, 'A', Colors.white, _ink);
    letter(38.5, -5 * wave.abs(), '?', _amber, _ink);
    letter(64.5, 0, 'C', Colors.white, _ink);
    final dash = _stroke(Colors.white.withValues(alpha: .85), 5);
    for (final x in [16.0, 42.0, 68.0]) {
      canvas.drawLine(Offset(x, 70), Offset(x + 16, 70), dash);
    }
  }

  void _snake(Canvas canvas, double wave) {
    final body = Path()
      ..moveTo(24, 74)
      ..lineTo(60, 74)
      ..arcToPoint(const Offset(60, 52),
          radius: const Radius.circular(11), clockwise: false)
      ..lineTo(38, 52)
      ..arcToPoint(const Offset(38, 30), radius: const Radius.circular(11))
      ..lineTo(54 + wave * 2, 30);
    canvas.drawPath(
        body.shift(const Offset(0, 3)), _stroke(const Color(0x33000022), 14));
    canvas.drawPath(body, _stroke(Colors.white, 14));
    canvas.drawPath(body, _stroke(const Color(0xFF7BE495), 9));
    final head = Offset(56 + wave * 2, 30);
    canvas.drawCircle(head, 10.5, _fill(Colors.white));
    canvas.drawCircle(head, 8.5, _fill(const Color(0xFF38C172)));
    for (final dy in [-3.6, 3.6]) {
      canvas.drawCircle(head + Offset(2.5, dy), 2.5, _fill(Colors.white));
      canvas.drawCircle(head + Offset(3.3, dy), 1.3, _fill(_ink));
    }
    final apple = Offset(80, 30 - wave);
    canvas.drawCircle(apple, 7, _fill(_rose));
    canvas.drawCircle(apple + const Offset(-2, -2), 2,
        _fill(Colors.white.withValues(alpha: .7)));
    canvas.drawLine(apple + const Offset(0, -7), apple + const Offset(3, -11),
        _stroke(Colors.white, 2.4));
  }

  void _sudoku(Canvas canvas, double t) {
    _box(canvas, const Rect.fromLTWH(20, 20, 60, 60), 11, Colors.white);
    final lit = animation == null ? 4 : (t * 9).floor() % 9;
    final cell = Rect.fromLTWH(23 + (lit % 3) * 18, 23 + (lit ~/ 3) * 18, 18, 18);
    canvas.drawRRect(
        RRect.fromRectAndRadius(cell.deflate(1), const Radius.circular(4)),
        _fill(const Color(0xFFFFE08A)));
    final line = _stroke(const Color(0xFFC3CBE6), 2);
    for (final p in [41.0, 59.0]) {
      canvas.drawLine(Offset(p, 25), Offset(p, 75), line);
      canvas.drawLine(Offset(25, p), Offset(75, p), line);
    }
    const digits = ['5', '', '3', '', '7', '', '1', '', '9'];
    for (var i = 0; i < 9; i++) {
      if (digits[i].isEmpty) continue;
      _text(canvas, digits[i], Offset(32 + (i % 3) * 18, 32 + (i ~/ 3) * 18),
          13, i == 4 ? const Color(0xFF6C5CE7) : _ink);
    }
  }

  void _tower(Canvas canvas, double wave) {
    const colors = [Color(0xFF6C5CE7), _azure, _mint, _amber];
    const lefts = [24.0, 27.0, 25.0, 29.0];
    const widths = [52.0, 47.0, 45.0, 41.0];
    for (var i = 0; i < 4; i++) {
      _box(canvas, Rect.fromLTWH(lefts[i], 71 - i * 13.5, widths[i], 12), 4,
          colors[i]);
    }
    _box(canvas, Rect.fromLTWH(31 + wave * 9, 14, 38, 12), 4, _rose);
  }
}

enum RpsShape { rock, paper, scissors }

/// Draws a rock, a sheet of paper or scissors centered on the origin,
/// fitting in a circle of radius [r].
void paintRpsShape(Canvas canvas, RpsShape shape, double r, Color color) {
  canvas.save();
  canvas.scale(r / 13);
  final fill = Paint()..color = color;
  final light = Paint()..color = Color.lerp(color, Colors.white, .45)!;
  switch (shape) {
    case RpsShape.rock:
      final rock = Path()
        ..moveTo(-11, 4)
        ..lineTo(-8, -6)
        ..lineTo(0, -10)
        ..lineTo(8, -7)
        ..lineTo(11.5, 2)
        ..lineTo(8, 8.5)
        ..lineTo(-7, 8.5)
        ..close();
      canvas.drawPath(
          rock,
          Paint()
            ..color = color
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2
            ..strokeJoin = StrokeJoin.round);
      canvas.drawPath(rock, fill);
      canvas.drawPath(
          Path()
            ..moveTo(-8, -6)
            ..lineTo(0, -10)
            ..lineTo(8, -7)
            ..lineTo(1, -2)
            ..close(),
          light);
    case RpsShape.paper:
      canvas.drawRRect(
          RRect.fromRectAndRadius(
              const Rect.fromLTRB(-8, -11, 8, 11), const Radius.circular(2)),
          fill);
      canvas.drawPath(
          Path()
            ..moveTo(2.5, -11)
            ..lineTo(8, -5.5)
            ..lineTo(2.5, -5.5)
            ..close(),
          light);
      final line = Paint()
        ..color = Colors.white.withValues(alpha: .85)
        ..strokeWidth = 1.7
        ..strokeCap = StrokeCap.round;
      for (final y in [-2.0, 2.0, 6.0]) {
        canvas.drawLine(Offset(-4.5, y), Offset(4.5, y), line);
      }
    case RpsShape.scissors:
      final blade = Paint()
        ..color = color
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(const Offset(-5, -11), const Offset(3.6, 4), blade);
      canvas.drawLine(const Offset(5, -11), const Offset(-3.6, 4), blade);
      final ring = Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6;
      canvas.drawCircle(const Offset(-5, 7.3), 3.5, ring);
      canvas.drawCircle(const Offset(5, 7.3), 3.5, ring);
      canvas.drawCircle(const Offset(0, -2.2), 1.2, Paint()..color = Colors.white);
  }
  canvas.restore();
}

/// Rock, paper or scissors as a widget.
class RpsGlyph extends StatelessWidget {
  final RpsShape shape;
  final Color color;
  final double size;

  const RpsGlyph(
      {super.key, required this.shape, required this.color, this.size = 48});

  @override
  Widget build(BuildContext context) => CustomPaint(
      size: Size.square(size), painter: _RpsGlyphPainter(shape, color));
}

class _RpsGlyphPainter extends CustomPainter {
  final RpsShape shape;
  final Color color;

  _RpsGlyphPainter(this.shape, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.translate(size.width / 2, size.height / 2);
    paintRpsShape(canvas, shape, size.shortestSide / 2, color);
  }

  @override
  bool shouldRepaint(_RpsGlyphPainter old) =>
      old.shape != shape || old.color != color;
}
