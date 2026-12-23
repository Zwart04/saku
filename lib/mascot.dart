import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

enum Mood { idle, happy, listening, thinking, surprised }

class Mascot extends StatefulWidget {
  final Mood mood;
  final double size;
  const Mascot({super.key, this.mood = Mood.idle, this.size = 48});

  @override
  State<Mascot> createState() => _MascotState();
}

class _MascotState extends State<Mascot> with SingleTickerProviderStateMixin {
  late final motion = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 850),
  );
  Timer? blink;
  bool playing = false;
  bool reduced = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    reduced = MediaQuery.disableAnimationsOf(context);
    blink?.cancel();
    if (reduced || !TickerMode.of(context) || widget.size < 48) {
      motion.reset();
      return;
    }
    blink = Timer.periodic(const Duration(seconds: 4), (_) {
      if (!motion.isAnimating) {
        playing = false;
        motion.forward(from: 0);
      }
    });
  }

  @override
  void didUpdateWidget(Mascot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.mood != oldWidget.mood && !reduced) {
      playing = widget.mood == Mood.happy;
      motion.forward(from: 0);
    }
  }

  @override
  void dispose() {
    blink?.cancel();
    motion.dispose();
    super.dispose();
  }

  void greet() {
    if (reduced) {
      setState(() => playing = !playing);
    } else {
      playing = true;
      motion.forward(from: 0);
    }
  }

  @override
  Widget build(BuildContext context) {
    Widget layer(String name) => Image.asset(
      'assets/lipat/$name.png',
      width: 300,
      height: 300,
      excludeFromSemantics: true,
    );
    final back = layer('back'),
        coin = layer('coin'),
        body = layer('body'),
        eyes = layer('eyes');
    final portrait = RepaintBoundary(
      child: SizedBox.square(
        dimension: widget.size,
        child: FittedBox(
          child: AnimatedBuilder(
            animation: motion,
            builder: (context, _) {
              final t = motion.value;
              final wave = math.sin(t * math.pi);
              final jump = playing ? wave : 0.0;
              final happy = playing && (reduced || jump > .1);
              final thinking = widget.mood == Mood.thinking;
              return Transform.translate(
                offset: Offset(0, -4 * wave - 12 * jump),
                child: Transform.rotate(
                  angle:
                      -.157 + math.sin(2 * math.pi * t) * (playing ? .15 : .03),
                  child: Stack(
                    children: [
                      back,
                      Transform.translate(
                        offset: Offset(
                          0,
                          -19 * jump - (thinking ? 5 * wave : 0),
                        ),
                        child: coin,
                      ),
                      body,
                      Transform.translate(
                        offset: Offset(thinking ? -5 : 0, thinking ? -7 : 0),
                        child: Transform.scale(
                          scaleY: happy || t > .38 && t < .51 ? .09 : 1,
                          alignment: Alignment.center,
                          child: eyes,
                        ),
                      ),
                      Positioned.fill(
                        child: CustomPaint(
                          painter: _Expression(widget.mood, happy),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
    if (widget.size < 48) return ExcludeSemantics(child: portrait);
    return Semantics(
      label: 'Sapa Lipat',
      button: true,
      child: GestureDetector(
        onTap: greet,
        behavior: HitTestBehavior.opaque,
        child: portrait,
      ),
    );
  }
}

class _Expression extends CustomPainter {
  final Mood mood;
  final bool happy;
  const _Expression(this.mood, this.happy);

  @override
  void paint(Canvas canvas, Size size) {
    final pen = Paint()
      ..color = const Color(0xff461b16)
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 7;
    if (!happy && (mood == Mood.listening || mood == Mood.surprised)) {
      canvas.drawOval(const Rect.fromLTWH(129, 182, 22, 27), pen);
    } else {
      final smile = happy || mood == Mood.happy;
      final path = Path()
        ..moveTo(116, 194)
        ..quadraticBezierTo(
          145,
          smile
              ? 233
              : mood == Mood.thinking
              ? 194
              : 208,
          170,
          182,
        );
      if (!smile) pen.style = PaintingStyle.stroke;
      canvas.drawPath(path, pen);
    }
    pen
      ..style = PaintingStyle.fill
      ..color = const Color(0xffffda5e);
    for (final point in [const Offset(81, 48), const Offset(255, 61)]) {
      canvas.save();
      canvas.translate(point.dx, point.dy);
      canvas.drawPath(
        Path()
          ..moveTo(0, -16)
          ..quadraticBezierTo(1, -1, 12, 0)
          ..quadraticBezierTo(1, 1, 0, 16)
          ..quadraticBezierTo(-1, 1, -12, 0)
          ..quadraticBezierTo(-1, -1, 0, -16),
        pen,
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_Expression old) => old.mood != mood || old.happy != happy;
}
