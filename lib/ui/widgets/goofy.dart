import 'dart:math';

import 'package:flutter/material.dart';

import '../theme.dart';

/// The sticky-note mascot. [mood] 0 = happy, 1 = worried (duplicate).
class Mascot extends StatelessWidget {
  final double size;
  final int mood;
  final Color color;

  const Mascot({super.key, this.size = 120, this.mood = 0, this.color = AppColors.accent});

  @override
  Widget build(BuildContext context) => CustomPaint(
        size: Size.square(size),
        painter: _MascotPainter(mood, color),
      );
}

class _MascotPainter extends CustomPainter {
  final int mood;
  final Color color;
  _MascotPainter(this.mood, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 120;
    canvas.save();
    canvas.translate(60 * s, 60 * s);
    canvas.rotate(-6 * pi / 180);
    canvas.translate(-60 * s, -60 * s);
    final body = RRect.fromRectAndRadius(
        Rect.fromLTWH(18 * s, 14 * s, 84 * s, 92 * s), Radius.circular(14 * s));
    canvas.drawRRect(body, Paint()..color = color);
    canvas.restore();

    final ink = Paint()..color = AppColors.ink;
    canvas.drawCircle(Offset(46 * s, 54 * s), 7 * s, ink);
    canvas.drawCircle(Offset(74 * s, 50 * s), 7 * s, ink);
    final white = Paint()..color = Colors.white;
    canvas.drawCircle(Offset(48 * s, 52 * s), 2.5 * s, white);
    canvas.drawCircle(Offset(76 * s, 48 * s), 2.5 * s, white);

    final mouth = Path();
    if (mood == 0) {
      mouth
        ..moveTo(46 * s, 74 * s)
        ..quadraticBezierTo(62 * s, 88 * s, 80 * s, 70 * s);
    } else {
      mouth
        ..moveTo(48 * s, 80 * s)
        ..quadraticBezierTo(62 * s, 70 * s, 78 * s, 78 * s);
    }
    canvas.drawPath(
        mouth,
        Paint()
          ..color = AppColors.ink
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4 * s
          ..strokeCap = StrokeCap.round);
  }

  @override
  bool shouldRepaint(_MascotPainter old) => old.mood != mood || old.color != color;
}

/// A short confetti burst, played when a memo is saved or done.
class ConfettiBurst extends StatefulWidget {
  final VoidCallback? onDone;
  const ConfettiBurst({super.key, this.onDone});

  @override
  State<ConfettiBurst> createState() => _ConfettiBurstState();
}

class _ConfettiBurstState extends State<ConfettiBurst> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))
        ..forward().whenComplete(() => widget.onDone?.call());
  final _rnd = Random();
  late final List<_Bit> _bits = List.generate(
    36,
    (_) => _Bit(
      angle: _rnd.nextDouble() * 2 * pi,
      speed: 160 + _rnd.nextDouble() * 220,
      spin: (_rnd.nextDouble() - 0.5) * 12,
      color: [AppColors.accent, AppColors.ink, const Color(0xFF7FD1AE), const Color(0xFF9DB4FF), const Color(0xFFFF8A73)][_rnd.nextInt(5)],
    ),
  );

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: AnimatedBuilder(
          animation: _c,
          builder: (_, __) => CustomPaint(
            size: Size.infinite,
            painter: _ConfettiPainter(_bits, _c.value),
          ),
        ),
      );
}

class _Bit {
  final double angle, speed, spin;
  final Color color;
  _Bit({required this.angle, required this.speed, required this.spin, required this.color});
}

class _ConfettiPainter extends CustomPainter {
  final List<_Bit> bits;
  final double t;
  _ConfettiPainter(this.bits, this.t);

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height * 0.45);
    for (final b in bits) {
      final d = b.speed * t;
      final pos = center + Offset(cos(b.angle) * d, sin(b.angle) * d + 300 * t * t);
      canvas.save();
      canvas.translate(pos.dx, pos.dy);
      canvas.rotate(b.spin * t);
      canvas.drawRect(const Rect.fromLTWH(-4, -2, 8, 4),
          Paint()..color = b.color.withValues(alpha: 1 - t));
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter old) => old.t != t;
}

/// Wobbles its child once when [trigger] changes.
class Wobble extends StatefulWidget {
  final Widget child;
  final Object? trigger;
  const Wobble({super.key, required this.child, this.trigger});

  @override
  State<Wobble> createState() => _WobbleState();
}

class _WobbleState extends State<Wobble> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 600));

  @override
  void didUpdateWidget(Wobble old) {
    super.didUpdateWidget(old);
    if (old.trigger != widget.trigger) _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (_, child) => Transform.rotate(
          angle: sin(_c.value * pi * 4) * 0.12 * (1 - _c.value),
          child: Transform.scale(scale: 1 + sin(_c.value * pi) * 0.12, child: child),
        ),
        child: widget.child,
      );
}
