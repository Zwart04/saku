import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

enum Mood { idle, happy, listening, thinking, surprised }

class Mascot extends StatefulWidget {
  final Mood mood;
  final double size;
  // A new value greets once; ordinary rebuilds leave the animation alone.
  final int? greeting;
  const Mascot({
    super.key,
    this.mood = Mood.idle,
    this.size = 48,
    this.greeting,
  });

  @override
  State<Mascot> createState() => _MascotState();
}

class _MascotState extends State<Mascot>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final motion =
      AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 900),
      )..addStatusListener((status) {
        if (status == AnimationStatus.completed) scheduleIdle();
      });
  Timer? idle;
  int? pointer;
  Offset tilt = Offset.zero;
  bool playing = false;
  bool reduced = false;
  bool visible = false;
  bool foreground = true;
  int? greeted;

  bool get active => foreground && visible && widget.size >= 48;

  @override
  void initState() {
    super.initState();
    final binding = WidgetsBinding.instance..addObserver(this);
    foreground =
        binding.lifecycleState == null ||
        binding.lifecycleState == AppLifecycleState.resumed;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    foreground = state == AppLifecycleState.resumed;
    setState(resetMotion);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    reduced = MediaQuery.disableAnimationsOf(context);
    visible = TickerMode.valuesOf(context).enabled;
    resetMotion();
  }

  @override
  void didUpdateWidget(Mascot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.mood != oldWidget.mood ||
        widget.size != oldWidget.size ||
        widget.greeting != oldWidget.greeting) {
      resetMotion();
      if (active && !reduced && !playing && widget.mood != oldWidget.mood) {
        play();
      }
    }
  }

  void resetMotion() {
    pointer = null;
    tilt = Offset.zero;
    playing = false;
    motion.reset();
    if (active && widget.greeting != null && widget.greeting != greeted) {
      greeted = widget.greeting;
      if (!reduced) play(greeting: true);
    } else {
      scheduleIdle();
    }
  }

  void scheduleIdle() {
    idle?.cancel();
    if (active && !reduced) {
      idle = Timer(const Duration(seconds: 4), () {
        tilt = Offset.zero;
        play();
      });
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    idle?.cancel();
    motion.dispose();
    super.dispose();
  }

  void play({bool greeting = false}) {
    idle?.cancel();
    playing = greeting;
    motion.forward(from: 0);
  }

  void greet() {
    if (!active) return;
    if (reduced) {
      setState(() => playing = !playing);
    } else {
      pointer = null;
      play(greeting: true);
    }
  }

  // Observe the finger without competing with a parent scrollable for drags.
  void track(PointerEvent event) {
    if (pointer != event.pointer) return;
    final center = widget.size / 2;
    final delta = (event.localPosition - Offset(center, center)) / center;
    setState(() => tilt = delta / math.max(1.0, delta.distance));
  }

  void press(PointerDownEvent event) {
    if (!active || reduced || pointer != null) return;
    idle?.cancel();
    playing = false;
    motion.reset();
    pointer = event.pointer;
    track(event);
  }

  void release(PointerEvent event) {
    if (pointer != event.pointer) return;
    pointer = null;
    play();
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
              final swing = math.sin(2 * math.pi * t);
              final mood = widget.mood;
              final excited = playing || mood == Mood.happy;
              final pressed = pointer != null;
              final happy = playing && (reduced || wave > .1);
              final talking = playing && !reduced && widget.greeting != null;
              final lean = tilt * (1 - t) * (1 - t);
              final lift = switch (excited ? Mood.happy : mood) {
                Mood.happy => 24 * swing.abs(),
                Mood.surprised => 28 * wave,
                Mood.listening => 9 * swing.abs(),
                Mood.thinking => 6 * wave,
                Mood.idle => 11 * wave,
              };
              final turn = mood == Mood.listening
                  ? .23 * wave
                  : swing * (excited ? .23 : .10);
              final gaze = switch (mood) {
                Mood.thinking => Offset(-6 - 6 * wave, -7),
                Mood.listening => Offset(8 * wave, 0),
                Mood.surprised => const Offset(0, -5),
                _ => Offset.zero,
              };
              return Transform.translate(
                offset: Offset(
                  13 * lean.dx,
                  9 * lean.dy - lift + (pressed ? 10 : 0),
                ),
                child: Transform.rotate(
                  angle: -.105 + turn + lean.dx * .27,
                  child: Stack(
                    children: [
                      back,
                      Transform.translate(
                        offset: Offset(
                          mood == Mood.thinking ? -13 * wave : 0,
                          (pressed ? 14.0 : 0.0) - wave * (excited ? 25 : 12),
                        ),
                        child: coin,
                      ),
                      body,
                      Transform.translate(
                        offset: lean * 11 + gaze,
                        child: Transform.scale(
                          scaleY: (happy && !talking) || t > .38 && t < .51
                              ? .27
                              : pressed
                              ? .65
                              : 1,
                          alignment: const Alignment(0, .087),
                          child: eyes,
                        ),
                      ),
                      Positioned.fill(
                        child: CustomPaint(
                          painter: _Expression(
                            mood,
                            happy,
                            talking ? math.sin(6 * math.pi * t).abs() : 0,
                          ),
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
        child: Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: press,
          onPointerMove: track,
          onPointerUp: release,
          onPointerCancel: release,
          child: portrait,
        ),
      ),
    );
  }
}

class _Expression extends CustomPainter {
  final Mood mood;
  final bool happy;
  final double syllable;
  const _Expression(this.mood, this.happy, this.syllable);

  @override
  void paint(Canvas canvas, Size size) {
    final pen = Paint()
      ..color = const Color(0xff461b16)
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 7;
    if (happy && syllable > 0) {
      canvas.drawOval(
        Rect.fromCenter(
          center: const Offset(132, 184),
          width: 26 - 8 * syllable,
          height: 10 + 18 * syllable,
        ),
        pen,
      );
    } else if (!happy && (mood == Mood.listening || mood == Mood.surprised)) {
      canvas.drawOval(const Rect.fromLTWH(123, 171, 18, 24), pen);
    } else {
      final smile = happy || mood == Mood.happy;
      final path = Path()
        ..moveTo(119, 177)
        ..quadraticBezierTo(
          132,
          smile
              ? 215
              : mood == Mood.thinking
              ? 177
              : 193,
          145,
          177,
        );
      if (!smile) pen.style = PaintingStyle.stroke;
      canvas.drawPath(path, pen);
    }
  }

  @override
  bool shouldRepaint(_Expression old) =>
      old.mood != mood || old.happy != happy || old.syllable != syllable;
}
