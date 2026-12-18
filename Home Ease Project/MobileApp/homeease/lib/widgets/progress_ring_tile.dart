import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/home_ease_theme.dart';

/// Stat tile: an icon inside a coral arc gauge, then a value and a unit,
/// e.g. "3 active". The arc animates from empty to [progress] on first build.
class ProgressRingTile extends StatelessWidget {
  const ProgressRingTile({
    super.key,
    required this.icon,
    required this.value,
    required this.unit,
    this.progress = 0.65,
    this.onTap,
  });

  final IconData icon;
  final String value;
  final String unit;

  /// 0..1 share of the ring drawn in coral.
  final double progress;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return Semantics(
      label: '$value $unit',
      button: onTap != null,
      excludeSemantics: true,
      child: Material(
        color: HomeEaseTheme.surface,
        borderRadius: BorderRadius.circular(HomeEaseTheme.radiusTile),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(HomeEaseTheme.radiusTile),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 10, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: progress.clamp(0.0, 1.0)),
                  duration: reduce ? Duration.zero : const Duration(milliseconds: 900),
                  curve: HomeEaseTheme.curveEmphasized,
                  builder: (context, p, _) => SizedBox(
                    width: 44,
                    height: 44,
                    child: CustomPaint(
                      painter: _RingPainter(p),
                      child: Center(
                        child: Container(
                          width: 32,
                          height: 32,
                          decoration: const BoxDecoration(
                            color: HomeEaseTheme.surfaceHigh,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(icon, size: 17, color: HomeEaseTheme.onDark),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: value,
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w600,
                            color: HomeEaseTheme.onDark,
                          ),
                        ),
                        TextSpan(
                          text: ' $unit',
                          style: const TextStyle(
                            fontSize: 13,
                            color: HomeEaseTheme.onDarkMuted,
                          ),
                        ),
                      ],
                    ),
                    maxLines: 1,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.progress);

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final track = Paint()
      ..color = HomeEaseTheme.hairline
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5;
    final arc = Paint()
      ..color = HomeEaseTheme.coral
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round;
    final inset = rect.deflate(1.5);
    canvas.drawArc(inset, 0, 2 * math.pi, false, track);
    canvas.drawArc(inset, -math.pi / 2, 2 * math.pi * progress, false, arc);
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.progress != progress;
}
