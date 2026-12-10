import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'theme.dart';

/// A card with a dark outline and a hard "sticker" shadow.
class ChunkyCard extends StatelessWidget {
  const ChunkyCard({
    super.key,
    required this.child,
    this.color = AppColors.white,
    this.radius = 22,
    this.padding = const EdgeInsets.all(16),
    this.shadow = 4,
    this.onTap,
    this.semanticLabel,
  });

  final Widget child;
  final Color color;
  final double radius;
  final EdgeInsetsGeometry padding;
  final double shadow;
  final VoidCallback? onTap;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(radius),
      side: const BorderSide(color: AppColors.ink, width: borderWidth),
    );
    Widget content = Padding(padding: padding, child: child);
    if (onTap != null) {
      content = InkWell(
        onTap: onTap,
        customBorder: shape,
        child: content,
      );
    }
    return Semantics(
      button: onTap != null,
      label: semanticLabel,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(radius),
          boxShadow: shadow > 0
              ? [BoxShadow(color: AppColors.ink, offset: Offset(shadow, shadow))]
              : null,
        ),
        child: Material(
          color: color,
          shape: shape,
          clipBehavior: Clip.antiAlias,
          child: content,
        ),
      ),
    );
  }
}

/// The big chunky call-to-action button.
class ChunkyButton extends StatelessWidget {
  const ChunkyButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.color = AppColors.purple,
    this.textColor = AppColors.white,
    this.icon,
  });

  final String label;
  final VoidCallback? onPressed;
  final Color color;
  final Color textColor;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    return Opacity(
      opacity: enabled ? 1 : 0.45,
      child: ChunkyCard(
        color: color,
        radius: 18,
        padding: EdgeInsets.zero,
        shadow: enabled ? 4 : 0,
        onTap: onPressed,
        child: SizedBox(
          height: 56,
          child: Center(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[
                  Icon(icon, color: textColor, size: 22),
                  const SizedBox(width: 8),
                ],
                Flexible(
                  child: Text(label,
                      overflow: TextOverflow.ellipsis,
                      style: display(19, color: textColor, weight: FontWeight.w600)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A rounded selectable chip (pay frequency, category, weekday…).
class PillChoice extends StatelessWidget {
  const PillChoice({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.selectedColor = AppColors.yellow,
    this.radius = 14,
    this.height = 48,
    this.fontSize = 15,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Color selectedColor;
  final double radius;
  final double height;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: selected,
      child: ChunkyCard(
        color: selected ? selectedColor : AppColors.white,
        radius: radius,
        padding: EdgeInsets.zero,
        shadow: selected ? 3 : 0,
        onTap: onTap,
        child: SizedBox(
          height: height,
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(label,
                    style: body(fontSize, weight: selected ? FontWeight.w800 : FontWeight.w700)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A round outlined icon button (close, back, settings).
class RoundIconButton extends StatelessWidget {
  const RoundIconButton({super.key, required this.icon, required this.onTap, required this.label});
  final IconData icon;
  final VoidCallback onTap;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: label,
      child: ChunkyCard(
        radius: 999,
        padding: EdgeInsets.zero,
        shadow: 0,
        onTap: onTap,
        semanticLabel: label,
        child: SizedBox(width: 44, height: 44, child: Icon(icon, color: AppColors.ink, size: 22)),
      ),
    );
  }
}

/// A small coloured square with an icon, used in bill and spending rows.
class IconBadge extends StatelessWidget {
  const IconBadge({super.key, required this.icon, required this.color, this.size = 38});
  final IconData icon;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.ink, width: 2),
      ),
      child: Icon(icon, size: size * 0.5, color: AppColors.ink),
    );
  }
}

enum CoinMood { happy, unsure, thinking }

/// The friendly coin character.
class Coin extends StatelessWidget {
  const Coin({super.key, this.size = 72, this.mood = CoinMood.happy});
  final double size;
  final CoinMood mood;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: switch (mood) {
        CoinMood.happy => 'Happy coin',
        CoinMood.unsure => 'Unsure coin',
        CoinMood.thinking => 'Thinking coin',
      },
      child: CustomPaint(size: Size.square(size), painter: _CoinPainter(mood)),
    );
  }
}

class _CoinPainter extends CustomPainter {
  _CoinPainter(this.mood);
  final CoinMood mood;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 74; // drawn on a 74×74 grid
    final c = Offset(37 * s, 37 * s);
    final ink = Paint()
      ..color = AppColors.ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3 * s
      ..strokeCap = StrokeCap.round;

    canvas.drawCircle(c, 32 * s, Paint()..color = AppColors.yellow);
    canvas.drawCircle(c, 32 * s, ink);
    canvas.drawCircle(
        c,
        24 * s,
        Paint()
          ..color = AppColors.coinGold
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5 * s);

    final fill = Paint()..color = AppColors.ink;
    canvas.drawCircle(Offset(29 * s, 33 * s), 3.5 * s, fill);
    canvas.drawCircle(Offset(45 * s, 33 * s), 3.5 * s, fill);

    final mouth = Path();
    switch (mood) {
      case CoinMood.happy:
        mouth.moveTo(27 * s, 42 * s);
        mouth.quadraticBezierTo(37 * s, 51 * s, 47 * s, 42 * s);
        final cheek = Paint()..color = AppColors.pink;
        canvas.drawCircle(Offset(23 * s, 41 * s), 3 * s, cheek);
        canvas.drawCircle(Offset(51 * s, 41 * s), 3 * s, cheek);
      case CoinMood.unsure:
        mouth.moveTo(28 * s, 45 * s);
        mouth.lineTo(46 * s, 45 * s);
      case CoinMood.thinking:
        mouth.moveTo(28 * s, 46 * s);
        mouth.quadraticBezierTo(37 * s, 40 * s, 46 * s, 46 * s);
    }
    canvas.drawPath(mouth, ink);
  }

  @override
  bool shouldRepaint(_CoinPainter old) => old.mood != mood;
}

/// The chunky progress bar on the home card.
class ChunkyProgress extends StatelessWidget {
  const ChunkyProgress({super.key, required this.value, this.color = AppColors.mint});
  final double value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final v = value.isNaN ? 0.0 : math.max(0.0, math.min(1.0, value));
    return Container(
      height: 16,
      decoration: BoxDecoration(
        color: const Color(0x4DFFFFFF),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppColors.ink, width: 2),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(999),
        child: Align(
          alignment: Alignment.centerLeft,
          child: FractionallySizedBox(
            widthFactor: v,
            heightFactor: 1,
            child: Container(color: color),
          ),
        ),
      ),
    );
  }
}

/// Section heading with an optional action on the right.
class SectionHeader extends StatelessWidget {
  const SectionHeader(this.title, {super.key, this.action, this.onAction});
  final String title;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(child: Text(title, style: display(19, weight: FontWeight.w600))),
        if (action != null)
          TextButton(
            onPressed: onAction,
            child: Text(action!, style: body(14, color: AppColors.purple, weight: FontWeight.w800)),
          ),
      ],
    );
  }
}
