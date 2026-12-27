import 'package:flutter/material.dart';

class Stroke {
  final Color color;

  /// Points and width are fractions of the canvas side, so the drawing keeps
  /// its shape when the canvas is resized (for example by the keyboard).
  final double width;
  final List<Offset> points;

  Stroke(this.color, this.width, Offset first) : points = [first];
}

class DrawingController extends ChangeNotifier {
  final List<Stroke> strokes = [];

  void begin(Color color, double width, Offset point) {
    strokes.add(Stroke(color, width, point));
    notifyListeners();
  }

  void extend(Offset point) {
    if (strokes.isEmpty) return;
    strokes.last.points.add(point);
    notifyListeners();
  }

  void undo() {
    if (strokes.isEmpty) return;
    strokes.removeLast();
    notifyListeners();
  }

  void clear() {
    strokes.clear();
    notifyListeners();
  }
}

/// Square sheet of paper.
class DrawingCanvas extends StatelessWidget {
  final DrawingController controller;
  final Color color;
  final double strokeWidth;
  final bool enabled;

  const DrawingCanvas({
    super.key,
    required this.controller,
    required this.color,
    required this.strokeWidth,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 1,
      child: LayoutBuilder(builder: (context, constraints) {
        final side = constraints.maxWidth;
        return GestureDetector(
          onPanDown: enabled
              ? (d) => controller.begin(
                  color, strokeWidth, d.localPosition / side)
              : null,
          onPanUpdate:
              enabled ? (d) => controller.extend(d.localPosition / side) : null,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: ColoredBox(
              color: Colors.white,
              child: RepaintBoundary(
                child: CustomPaint(
                  size: Size.infinite,
                  painter: _DrawingPainter(controller),
                ),
              ),
            ),
          ),
        );
      }),
    );
  }
}

class _DrawingPainter extends CustomPainter {
  final DrawingController controller;

  _DrawingPainter(this.controller) : super(repaint: controller);

  @override
  void paint(Canvas canvas, Size size) {
    final side = size.width;
    for (final stroke in controller.strokes) {
      final paint = Paint()
        ..color = stroke.color
        ..strokeWidth = stroke.width * side
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke;
      final points = stroke.points;
      if (points.length == 1) {
        canvas.drawCircle(points.first * side, stroke.width * side / 2,
            Paint()..color = stroke.color);
        continue;
      }
      final path = Path()
        ..moveTo(points.first.dx * side, points.first.dy * side);
      for (var i = 1; i < points.length - 1; i++) {
        // Curve through the middle of each segment, for smooth lines.
        final middle = (points[i] + points[i + 1]) / 2 * side;
        path.quadraticBezierTo(
            points[i].dx * side, points[i].dy * side, middle.dx, middle.dy);
      }
      path.lineTo(points.last.dx * side, points.last.dy * side);
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(_DrawingPainter old) => old.controller != controller;
}
