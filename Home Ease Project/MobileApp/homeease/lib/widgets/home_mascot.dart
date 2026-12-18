import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';

import '../theme/home_ease_theme.dart';

/// The five HomeEase helpers, one per need in the picker.
enum MascotKind { cooking, cleaning, childcare, elderCare, repairs }

/// Original HomeEase mascot: a soft sun-coloured blob with a simple face,
/// thin line limbs and a prop for its job.
///
/// [position] is a fractional index into [MascotKind.values]. Between two
/// whole numbers the body outline is interpolated, so the character morphs
/// while the picker is being swiped. The mascot idles with a gentle bob and
/// squash unless animations are disabled.
class HomeMascot extends StatefulWidget {
  const HomeMascot({
    super.key,
    this.position = 0,
    this.size = 220,
    this.idle = true,
  });

  HomeMascot.kind(MascotKind kind, {Key? key, double size = 220, bool idle = true})
      : this(key: key, position: kind.index.toDouble(), size: size, idle: idle);

  final double position;
  final double size;
  final bool idle;

  @override
  State<HomeMascot> createState() => _HomeMascotState();
}

class _HomeMascotState extends State<HomeMascot> with SingleTickerProviderStateMixin {
  late final AnimationController _bob = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 2),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncIdle();
  }

  @override
  void didUpdateWidget(HomeMascot oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncIdle();
  }

  void _syncIdle() {
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final shouldRun = widget.idle && !reduce;
    if (shouldRun && !_bob.isAnimating) {
      _bob.repeat();
    } else if (!shouldRun && _bob.isAnimating) {
      _bob.stop();
      _bob.value = 0;
    }
  }

  @override
  void dispose() {
    _bob.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      image: true,
      label: 'HomeEase helper',
      excludeSemantics: true,
      child: SizedBox.square(
        dimension: widget.size,
        child: AnimatedBuilder(
          animation: _bob,
          builder: (context, _) => CustomPaint(
            painter: MascotPainter(position: widget.position, phase: _bob.value),
          ),
        ),
      ),
    );
  }
}

/// Paints a [HomeMascot]. Public so tests can paint every pose directly.
class MascotPainter extends CustomPainter {
  MascotPainter({required this.position, this.phase = 0});

  /// Fractional index into [MascotKind.values].
  final double position;

  /// Idle loop phase, 0..1.
  final double phase;

  static const Color _line = Color(0xFF141417);

  /// Body radii (fractions of the canvas) for 8 directions, clockwise from
  /// the right. Each row is one mascot silhouette.
  static const List<List<double>> _bodies = [
    [0.33, 0.34, 0.34, 0.34, 0.33, 0.32, 0.32, 0.32], // cooking: round and chubby
    [0.25, 0.28, 0.33, 0.28, 0.25, 0.31, 0.40, 0.31], // cleaning: tall egg
    [0.35, 0.37, 0.33, 0.37, 0.35, 0.29, 0.27, 0.29], // childcare: wide, soft
    [0.28, 0.35, 0.36, 0.35, 0.28, 0.25, 0.28, 0.25], // elder care: pear
    [0.31, 0.40, 0.31, 0.40, 0.31, 0.40, 0.31, 0.40], // repairs: rounded square
  ];

  /// Mouth curvature per mascot (positive smiles).
  static const List<double> _smiles = [1.0, 0.6, 1.0, 0.75, 0.45];

  static const List<Color> _bodyColors = [
    HomeEaseTheme.sun,
    Color(0xFFF6B93B),
    HomeEaseTheme.sun,
    Color(0xFFEFA02A),
    Color(0xFFF2AE2B),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    // Inset everything so props held out to the side stay on the canvas.
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(0.82);
    canvas.translate(-size.width / 2, -size.height / 2);
    _paintMascot(canvas, size);
    canvas.restore();
  }

  void _paintMascot(Canvas canvas, Size size) {
    final count = MascotKind.values.length;
    final p = position.clamp(0.0, (count - 1).toDouble());
    final a = p.floor();
    final b = math.min(a + 1, count - 1);
    final t = p - a;

    final w = size.width;
    final h = size.height;
    final wave = math.sin(phase * 2 * math.pi);
    final squash = 1 + 0.025 * wave;

    final radii = List<double>.generate(8, (i) => lerpDouble(_bodies[a][i], _bodies[b][i], t)! * w);
    final smile = lerpDouble(_smiles[a], _smiles[b], t)!;
    final bodyColor = Color.lerp(_bodyColors[a], _bodyColors[b], t)!;

    final groundY = h * 0.94;
    final centre = Offset(w * 0.5, h * 0.47 - 0.015 * h * wave);

    final stroke = Paint()
      ..color = _line
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.5, w * 0.012)
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    // Ground shadow breathes with the bob.
    canvas.drawOval(
      Rect.fromCenter(center: Offset(w * 0.5, groundY), width: w * (0.42 - 0.02 * wave), height: h * 0.04),
      Paint()..color = Colors.black.withValues(alpha: 0.18),
    );

    // Body outline points (squash: wider and shorter as it lands).
    final points = <Offset>[
      for (var i = 0; i < 8; i++)
        centre +
            Offset(
              math.cos(i * math.pi / 4) * radii[i] * squash,
              math.sin(i * math.pi / 4) * radii[i] / squash,
            ),
    ];
    final bottomY = points[2].dy;
    final leftX = points[4].dx;
    final rightX = points[0].dx;

    // Legs.
    for (final dx in [-0.09, 0.09]) {
      final hip = Offset(centre.dx + dx * w, bottomY - h * 0.02);
      final foot = Offset(centre.dx + dx * w * 1.25, groundY - h * 0.01);
      canvas.drawLine(hip, foot, stroke);
      canvas.drawLine(foot, foot + Offset(dx.sign * w * 0.045, 0), stroke);
    }

    // Arms: the left one waves gently, the right one holds the prop.
    final leftShoulder = Offset(leftX + w * 0.02, centre.dy + h * 0.03);
    final leftHand = Offset(leftX - w * 0.1, centre.dy - h * 0.02 - h * 0.02 * wave);
    canvas.drawLine(leftShoulder, leftHand, stroke);
    final rightShoulder = Offset(rightX - w * 0.02, centre.dy + h * 0.03);
    final rightHand = Offset(rightX + w * 0.09, centre.dy + h * 0.06);
    canvas.drawLine(rightShoulder, rightHand, stroke);

    // Body.
    final body = _smoothClosedPath(points);
    canvas.drawPath(body, Paint()..color = bodyColor);
    canvas.drawPath(
      body,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.35, -0.45),
          radius: 0.9,
          colors: [Colors.white.withValues(alpha: 0.22), Colors.transparent],
        ).createShader(Rect.fromCircle(center: centre, radius: radii.reduce(math.max))),
    );

    // Face.
    final eyeY = centre.dy - h * 0.04;
    final eyeR = w * 0.022;
    final eyePaint = Paint()..color = _line;
    canvas.drawCircle(Offset(centre.dx - w * 0.07, eyeY), eyeR, eyePaint);
    canvas.drawCircle(Offset(centre.dx + w * 0.07, eyeY), eyeR, eyePaint);
    final mouthY = eyeY + h * 0.07;
    final mouth = Path()
      ..moveTo(centre.dx - w * 0.05, mouthY)
      ..quadraticBezierTo(centre.dx, mouthY + h * 0.05 * smile, centre.dx + w * 0.05, mouthY);
    canvas.drawPath(mouth, stroke);
    final blush = Paint()..color = HomeEaseTheme.coral.withValues(alpha: 0.35);
    canvas.drawCircle(Offset(centre.dx - w * 0.12, mouthY - h * 0.005), w * 0.025, blush);
    canvas.drawCircle(Offset(centre.dx + w * 0.12, mouthY - h * 0.005), w * 0.025, blush);

    // Props cross-fade between neighbours.
    _drawProp(canvas, MascotKind.values[a], rightHand, w, stroke, 1 - t);
    if (b != a && t > 0) {
      _drawProp(canvas, MascotKind.values[b], rightHand, w, stroke, t);
    }
  }

  void _drawProp(Canvas canvas, MascotKind kind, Offset hand, double w, Paint stroke, double opacity) {
    if (opacity <= 0.01) return;
    canvas.saveLayer(null, Paint()..color = Color.fromRGBO(0, 0, 0, opacity));
    final fill = Paint()..color = Colors.white;
    final line = Paint()
      ..color = stroke.color
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke.strokeWidth
      ..strokeCap = StrokeCap.round;
    switch (kind) {
      case MascotKind.cooking:
        // Pot with a handle and two wisps of steam.
        final pot = RRect.fromRectAndRadius(
          Rect.fromLTWH(hand.dx - w * 0.01, hand.dy - w * 0.06, w * 0.16, w * 0.1),
          Radius.circular(w * 0.03),
        );
        canvas.drawRRect(pot, Paint()..color = HomeEaseTheme.coral);
        canvas.drawLine(hand, hand + Offset(-w * 0.02, 0), line);
        for (final dx in [0.05, 0.1]) {
          final base = Offset(hand.dx + w * dx, hand.dy - w * 0.08);
          canvas.drawPath(
            Path()
              ..moveTo(base.dx, base.dy)
              ..quadraticBezierTo(base.dx - w * 0.02, base.dy - w * 0.03, base.dx, base.dy - w * 0.06),
            Paint()
              ..color = Colors.white.withValues(alpha: 0.8)
              ..style = PaintingStyle.stroke
              ..strokeWidth = stroke.strokeWidth
              ..strokeCap = StrokeCap.round,
          );
        }
      case MascotKind.cleaning:
        // Spray bottle.
        final bottle = RRect.fromRectAndRadius(
          Rect.fromLTWH(hand.dx, hand.dy - w * 0.12, w * 0.07, w * 0.13),
          Radius.circular(w * 0.02),
        );
        canvas.drawRRect(bottle, fill);
        canvas.drawRect(
          Rect.fromLTWH(hand.dx + w * 0.01, hand.dy - w * 0.16, w * 0.05, w * 0.04),
          Paint()..color = HomeEaseTheme.blue,
        );
        canvas.drawLine(
          Offset(hand.dx + w * 0.06, hand.dy - w * 0.15),
          Offset(hand.dx + w * 0.1, hand.dy - w * 0.15),
          line,
        );
        for (var i = 0; i < 3; i++) {
          canvas.drawCircle(
            Offset(hand.dx + w * (0.13 + 0.025 * i), hand.dy - w * (0.17 - 0.02 * i)),
            w * 0.008,
            Paint()..color = Colors.white.withValues(alpha: 0.8),
          );
        }
      case MascotKind.childcare:
        // Rattle: a stick with a round head.
        final head = hand + Offset(w * 0.06, -w * 0.1);
        canvas.drawLine(hand, head, line);
        canvas.drawCircle(head, w * 0.045, Paint()..color = HomeEaseTheme.coral);
        canvas.drawCircle(head, w * 0.018, fill);
      case MascotKind.elderCare:
        // Walking cane.
        final top = hand + Offset(w * 0.02, -w * 0.02);
        final cane = Path()
          ..moveTo(top.dx + w * 0.02, top.dy + w * 0.3)
          ..lineTo(top.dx + w * 0.02, top.dy)
          ..arcToPoint(top + Offset(-w * 0.04, 0), radius: Radius.circular(w * 0.03), clockwise: false);
        canvas.drawPath(
          cane,
          Paint()
            ..color = Colors.white
            ..style = PaintingStyle.stroke
            ..strokeWidth = stroke.strokeWidth * 2
            ..strokeCap = StrokeCap.round,
        );
      case MascotKind.repairs:
        // Wrench.
        final end = hand + Offset(w * 0.08, -w * 0.12);
        canvas.drawLine(
          hand,
          end,
          Paint()
            ..color = Colors.white
            ..strokeWidth = stroke.strokeWidth * 2.4
            ..strokeCap = StrokeCap.round,
        );
        canvas.drawCircle(end, w * 0.035, fill);
        canvas.drawCircle(end + Offset(w * 0.012, -w * 0.012), w * 0.018, Paint()..color = HomeEaseTheme.ink);
    }
    canvas.restore();
  }

  /// Closed Catmull-Rom spline through [pts], as cubic Béziers.
  static Path _smoothClosedPath(List<Offset> pts) {
    final n = pts.length;
    final path = Path()..moveTo(pts[0].dx, pts[0].dy);
    for (var i = 0; i < n; i++) {
      final p0 = pts[(i - 1 + n) % n];
      final p1 = pts[i];
      final p2 = pts[(i + 1) % n];
      final p3 = pts[(i + 2) % n];
      final c1 = p1 + (p2 - p0) / 6;
      final c2 = p2 - (p3 - p1) / 6;
      path.cubicTo(c1.dx, c1.dy, c2.dx, c2.dy, p2.dx, p2.dy);
    }
    return path..close();
  }

  @override
  bool shouldRepaint(MascotPainter old) => old.position != position || old.phase != phase;
}
