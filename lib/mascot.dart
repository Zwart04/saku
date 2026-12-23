import 'package:flutter/material.dart';

import 'theme.dart';

enum Mood { idle, happy, listening, thinking, surprised }

/// Pari Saku: sirip terlipat, kantong di perut, dan ekor berupa struk.
class Mascot extends StatelessWidget {
  final Mood mood;
  final double size;

  const Mascot({super.key, this.mood = Mood.idle, this.size = 48});

  @override
  Widget build(BuildContext context) => CustomPaint(
        size: Size.square(size),
        painter: _MascotPainter(mood),
      );
}

class _MascotPainter extends CustomPainter {
  final Mood mood;

  const _MascotPainter(this.mood);

  @override
  void paint(Canvas canvas, Size size) {
    final side = size.shortestSide;
    final small = side < 48;
    canvas.save();
    canvas.translate((size.width - side) / 2, (size.height - side) / 2);
    canvas.scale(side / 100);
    final fill = Paint();
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    void stroke(Path path, Color color, double width) {
      pen.color = color;
      pen.strokeWidth = width;
      canvas.drawPath(path, pen);
    }

    void oval(double x, double y, double w, double h, Color color) {
      canvas.drawOval(
        Rect.fromCenter(center: Offset(x, y), width: w, height: h),
        fill..color = color,
      );
    }

    void spark(double x, double y, double r, Color color) {
      final path = Path()
        ..moveTo(x, y - r)
        ..quadraticBezierTo(x + 1, y - 1, x + r, y)
        ..quadraticBezierTo(x + 1, y + 1, x, y + r)
        ..quadraticBezierTo(x - 1, y + 1, x - r, y)
        ..quadraticBezierTo(x - 1, y - 1, x, y - r);
      canvas.drawPath(path, fill..color = color);
    }

    // Ekor melengkung balik, dengan ujung sobek khas struk.
    final tail = Path()
      ..moveTo(44, 74)
      ..cubicTo(46, 103, 98, 99, 89, 65)
      ..lineTo(85, 69)
      ..lineTo(80, 66)
      ..lineTo(76, 70)
      ..cubicTo(82, 87, 57, 88, 57, 73)
      ..close();
    stroke(tail, C.card, 6);
    canvas.drawPath(tail, fill..color = C.card);
    stroke(tail, C.mascotLine, 3);
    if (!small) {
      stroke(
          Path()
            ..moveTo(81, 74)
            ..lineTo(85, 74)
            ..moveTo(80, 78)
            ..lineTo(84, 79),
          C.mintDeep,
          2);
    }

    final body = Path()
      ..moveTo(50, 17)
      ..cubicTo(31, 17, 29, 32, 7, 25)
      ..cubicTo(-3, 22, 7, 53, 24, 62)
      ..cubicTo(34, 69, 38, 82, 50, 82)
      ..cubicTo(62, 82, 68, 68, 77, 60)
      ..cubicTo(93, 47, 103, 15, 92, 21)
      ..cubicTo(71, 33, 69, 17, 50, 17)
      ..close();
    stroke(body, C.card, small ? 5 : 4);
    canvas.drawPath(body, fill..color = C.mascotLine);
    final mantle = Path()
      ..moveTo(5, 28)
      ..cubicTo(29, 37, 34, 20, 50, 20)
      ..cubicTo(69, 20, 73, 36, 95, 23)
      ..quadraticBezierTo(92, 45, 72, 52)
      ..quadraticBezierTo(50, 69, 27, 53)
      ..quadraticBezierTo(11, 49, 5, 28);
    canvas.drawPath(mantle, fill..color = C.mascotBody);
    spark(17, 39, 6, C.warm);
    spark(83, 36, 6, C.warm);

    final pocket = Path()
      ..moveTo(24, 54)
      ..quadraticBezierTo(50, 65, 76, 54)
      ..cubicTo(69, 66, 58, 78, 50, 78)
      ..cubicTo(42, 78, 31, 66, 24, 54);
    canvas.drawPath(pocket, fill..color = C.warm);
    canvas.drawPath(
      Path()
        ..moveTo(24, 54)
        ..quadraticBezierTo(50, 65, 76, 54)
        ..lineTo(50, 69)
        ..close(),
      fill..color = const Color(0xFFA2D75F),
    );
    oval(50, 68, 5, 5, C.mascotLine);

    final surprised = mood == Mood.surprised;
    final thinking = mood == Mood.thinking;
    for (final x in const [37.0, 63.0]) {
      if (mood == Mood.happy) {
        stroke(
            Path()
              ..moveTo(x - 5, 43)
              ..quadraticBezierTo(x, 32, x + 5, 43),
            C.card,
            4);
      } else {
        final y = thinking && x > 50 ? 37.0 : 40.0;
        oval(x, y, surprised ? 13 : 10, surprised ? 15 : 13, C.card);
        oval(x + (thinking ? 2 : 0), y + (thinking ? -2 : 0), 5, 7,
            C.mascotLine);
      }
    }
    if (!small || mood == Mood.happy) {
      oval(30, 49, 8, 4, C.rose);
      oval(70, 49, 8, 4, C.rose);
    }
    if (surprised) {
      oval(50, 51, 7, 8, C.card);
    } else {
      final mouth = thinking
          ? (Path()
            ..moveTo(48, 51)
            ..lineTo(55, 49))
          : (Path()
            ..moveTo(45, 49)
            ..quadraticBezierTo(50, mood == Mood.happy ? 59 : 56, 55, 49));
      stroke(mouth, C.card, small ? 4 : 3);
    }
    if (mood == Mood.listening) {
      for (var i = -1; i <= 1; i++) {
        final x = 76.0 + i * 7;
        final h = i == 0 ? 7.0 : 4.0;
        stroke(
            Path()
              ..moveTo(x, 12 - h)
              ..lineTo(x, 12 + h),
            C.mint,
            4);
      }
    } else if (thinking) {
      oval(73, 16, 6, 6, C.mint);
      oval(83, 9, 9, 9, C.mintDeep);
    } else {
      spark(76, 12, 9, C.mint);
      if (!small) spark(23, 17, 5, C.mint);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_MascotPainter oldDelegate) => oldDelegate.mood != mood;
}
