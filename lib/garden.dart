// The sunflower that grows as a pot fills, and the confetti celebration.

import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'theme.dart';
import 'widgets.dart';

/// A sunflower in a flowerpot. [progress] 0–1: seed, sprout, leaves, bud,
/// opening, full bloom (with a smile).
class Sunflower extends StatelessWidget {
  const Sunflower({super.key, required this.progress, this.size = 110, this.potColour = AppColors.peach});
  final double progress;
  final double size;
  final Color potColour;

  String get _stage {
    if (progress >= 1) return 'in full bloom';
    if (progress >= 0.75) return 'opening';
    if (progress >= 0.5) return 'in bud';
    if (progress >= 0.25) return 'growing leaves';
    if (progress > 0) return 'sprouting';
    return 'a seed';
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Sunflower $_stage',
      child: CustomPaint(size: Size(size, size * 1.25), painter: _SunflowerPainter(progress.clamp(0.0, 1.0).toDouble(), potColour)),
    );
  }
}

class _SunflowerPainter extends CustomPainter {
  _SunflowerPainter(this.p, this.potColour);
  final double p;
  final Color potColour;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final s = w / 100; // drawn on a 100 × 125 grid
    final ink = Paint()
      ..color = AppColors.ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6 * s
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;
    Paint fill(Color c) => Paint()..color = c;

    // Flowerpot
    final pot = Path()
      ..moveTo(26 * s, 92 * s)
      ..lineTo(74 * s, 92 * s)
      ..lineTo(68 * s, 122 * s)
      ..lineTo(32 * s, 122 * s)
      ..close();
    canvas.drawPath(pot, fill(potColour));
    canvas.drawPath(pot, ink);
    final rim = RRect.fromLTRBR(22 * s, 86 * s, 78 * s, 96 * s, Radius.circular(3 * s));
    canvas.drawRRect(rim, fill(potColour));
    canvas.drawRRect(rim, ink);

    final soilY = 86 * s;
    if (p <= 0) {
      // A seed in the soil
      canvas.drawOval(Rect.fromCenter(center: Offset(50 * s, soilY - 3 * s), width: 9 * s, height: 6 * s), fill(const Color(0xFF8B5A2B)));
      canvas.drawOval(Rect.fromCenter(center: Offset(50 * s, soilY - 3 * s), width: 9 * s, height: 6 * s), ink..strokeWidth = 2 * s);
      return;
    }

    // Stem grows with progress
    final stemTop = soilY - (14 + 36 * p) * s;
    final stem = Paint()
      ..color = const Color(0xFF3FAE5A)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5 * s
      ..strokeCap = StrokeCap.round;
    final stemPath = Path()
      ..moveTo(50 * s, soilY)
      ..quadraticBezierTo(46 * s, (soilY + stemTop) / 2, 50 * s, stemTop);
    canvas.drawPath(stemPath, ink..strokeWidth = 8 * s);
    canvas.drawPath(stemPath, stem);
    ink.strokeWidth = 2.6 * s;

    void leaf(double y, bool left, double scale) {
      final dir = left ? -1.0 : 1.0;
      final path = Path()
        ..moveTo(50 * s, y)
        ..quadraticBezierTo((50 + dir * 14 * scale) * s, y - 14 * scale * s, (50 + dir * 26 * scale) * s, y - 4 * scale * s)
        ..quadraticBezierTo((50 + dir * 14 * scale) * s, y + 6 * scale * s, 50 * s, y)
        ..close();
      canvas.drawPath(path, fill(const Color(0xFF6ED37F)));
      canvas.drawPath(path, ink);
    }

    // Sprout leaves
    leaf(soilY - 8 * s, true, p < 0.25 ? 0.6 : 0.8);
    if (p >= 0.25) leaf(soilY - 18 * s, false, 0.9);
    if (p >= 0.5) leaf(soilY - 28 * s, true, 0.7);

    final head = Offset(50 * s, stemTop);
    if (p < 0.5) {
      // Tiny bud tip
      canvas.drawCircle(head, 4 * s, fill(const Color(0xFF6ED37F)));
      canvas.drawCircle(head, 4 * s, ink);
      return;
    }

    // Petals: closed bud at 0.5, opening at 0.75, full at 1
    final open = ((p - 0.5) / 0.5).clamp(0.0, 1.0).toDouble();
    final petals = 12;
    final petalLen = (8 + 12 * open) * s;
    final petalW = (5 + 4 * open) * s;
    final centreR = (8 + 7 * open) * s;
    for (var i = 0; i < petals; i++) {
      final a = i * 2 * math.pi / petals;
      canvas.save();
      canvas.translate(head.dx, head.dy);
      canvas.rotate(a);
      final petal = RRect.fromRectAndRadius(
        Rect.fromLTWH(-petalW / 2, -centreR - petalLen + 2 * s, petalW, petalLen),
        Radius.circular(petalW / 2),
      );
      canvas.drawRRect(petal, fill(AppColors.yellow));
      canvas.drawRRect(petal, ink..strokeWidth = 2 * s);
      canvas.restore();
    }
    ink.strokeWidth = 2.6 * s;
    canvas.drawCircle(head, centreR, fill(const Color(0xFF8B5A2B)));
    canvas.drawCircle(head, centreR, ink);

    if (p >= 1) {
      // Full bloom gets a smile
      final face = Paint()..color = AppColors.cream;
      canvas.drawCircle(head + Offset(-5 * s, -3 * s), 2 * s, face);
      canvas.drawCircle(head + Offset(5 * s, -3 * s), 2 * s, face);
      final smile = Path()
        ..moveTo(head.dx - 6 * s, head.dy + 3 * s)
        ..quadraticBezierTo(head.dx, head.dy + 9 * s, head.dx + 6 * s, head.dy + 3 * s);
      canvas.drawPath(
          smile,
          Paint()
            ..color = AppColors.cream
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2 * s
            ..strokeCap = StrokeCap.round);
    }
  }

  @override
  bool shouldRepaint(_SunflowerPainter old) => old.p != p || old.potColour != potColour;
}

/// A happy pop-up with falling confetti, for milestones, badges and feeding day.
Future<void> showCelebration(BuildContext context, {required String title, required String message, List<String> extras = const []}) {
  return showDialog<void>(
    context: context,
    barrierColor: const Color(0x99221840),
    builder: (ctx) => _Celebration(title: title, message: message, extras: extras),
  );
}

class _Celebration extends StatefulWidget {
  const _Celebration({required this.title, required this.message, required this.extras});
  final String title;
  final String message;
  final List<String> extras;

  @override
  State<_Celebration> createState() => _CelebrationState();
}

class _CelebrationState extends State<_Celebration> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2200))..forward();
  final _bits = List.generate(60, (i) => _Bit(math.Random(i * 7919)));

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned.fill(
          child: IgnorePointer(
            child: AnimatedBuilder(
              animation: _c,
              builder: (_, __) => CustomPaint(painter: _ConfettiPainter(_bits, _c.value)),
            ),
          ),
        ),
        Center(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: ChunkyCard(
              color: AppColors.cream,
              radius: 28,
              shadow: 6,
              padding: const EdgeInsets.fromLTRB(22, 24, 22, 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Coin(size: 96),
                  const SizedBox(height: 14),
                  Text(widget.title, textAlign: TextAlign.center, style: display(28)),
                  const SizedBox(height: 8),
                  Text(widget.message,
                      textAlign: TextAlign.center, style: body(16, color: AppColors.quiet, weight: FontWeight.w700, height: 1.4)),
                  for (final e in widget.extras) ...[
                    const SizedBox(height: 10),
                    ChunkyCard(
                      color: AppColors.yellow,
                      radius: 14,
                      shadow: 0,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.emoji_events_rounded, color: AppColors.ink, size: 20),
                          const SizedBox(width: 6),
                          Flexible(child: Text(e, style: body(14, weight: FontWeight.w800))),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  ChunkyButton(label: 'Yay!', onPressed: () => Navigator.of(context).pop()),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _Bit {
  _Bit(math.Random r)
      : x = r.nextDouble(),
        delay = r.nextDouble() * 0.35,
        speed = 0.7 + r.nextDouble() * 0.6,
        drift = (r.nextDouble() - 0.5) * 0.25,
        spin = r.nextDouble() * 10,
        colour = AppColors.swatches[r.nextInt(AppColors.swatches.length)],
        wide = r.nextBool();
  final double x, delay, speed, drift, spin;
  final Color colour;
  final bool wide;
}

class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter(this.bits, this.t);
  final List<_Bit> bits;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    for (final b in bits) {
      final local = ((t - b.delay) / (1 - b.delay)).clamp(0.0, 1.0).toDouble();
      if (local <= 0) continue;
      final y = -20 + local * b.speed * (size.height + 40);
      final x = (b.x + b.drift * local) * size.width;
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(b.spin * local * math.pi);
      final r = Rect.fromCenter(center: Offset.zero, width: b.wide ? 12 : 7, height: b.wide ? 7 : 12);
      canvas.drawRect(r, Paint()..color = b.colour);
      canvas.drawRect(
          r,
          Paint()
            ..color = AppColors.ink
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.2);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter old) => old.t != t;
}
