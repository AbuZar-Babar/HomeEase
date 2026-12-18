import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/home_ease_motion.dart';
import '../theme/home_ease_theme.dart';
import 'animated_scale_button.dart';
import 'home_ease_widgets.dart';
import 'home_mascot.dart';
import '../theme/home_ease_icons.dart';

/// Segmented progress bar for multi-step flows ("Step 2 of 3").
class StepProgress extends StatelessWidget {
  const StepProgress({
    super.key,
    required this.current,
    required this.total,
    this.labels = const [],
    this.isUrdu = false,
  });

  /// Zero-based index of the current step.
  final int current;
  final int total;
  final List<String> labels;
  final bool isUrdu;

  @override
  Widget build(BuildContext context) {
    final d = HomeEaseMotion.duration(context, HomeEaseTheme.animSlow);
    final stepText = isUrdu ? 'مرحلہ ${current + 1} از $total' : 'Step ${current + 1} of $total';
    final label = current < labels.length ? labels[current] : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            for (var i = 0; i < total; i++) ...[
              if (i > 0) const SizedBox(width: 6),
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(HomeEaseTheme.radiusPill),
                  child: Container(
                    height: 5,
                    color: HomeEaseTheme.surfaceHigh,
                    alignment: AlignmentDirectional.centerStart,
                    child: AnimatedFractionallySizedBox(
                      duration: d,
                      curve: HomeEaseTheme.curveEmphasized,
                      widthFactor: i <= current ? 1 : 0,
                      child: Container(color: HomeEaseTheme.coral),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Text(
              stepText,
              style: const TextStyle(
                color: HomeEaseTheme.onDarkMuted,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
            if (label != null) ...[
              const Text('  ·  ', style: TextStyle(color: HomeEaseTheme.onDarkMuted, fontSize: 12)),
              Flexible(
                child: AnimatedSwitcher(
                  duration: d,
                  child: Text(
                    label,
                    key: ValueKey(label),
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: HomeEaseTheme.onDark,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }
}

/// Friendly empty state: small mascot, serif title, one line, one action.
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
    this.mascot = MascotKind.cleaning,
    this.compact = false,
  });

  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;
  final MascotKind mascot;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 24, vertical: compact ? 16 : 32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          HomeMascot.kind(mascot, size: compact ? 96 : 132, idle: false),
          const SizedBox(height: 14),
          Text(
            title,
            textAlign: TextAlign.center,
            style: HomeEaseTheme.serif(size: compact ? 20 : 24, weight: FontWeight.w600),
          ),
          const SizedBox(height: 6),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(color: HomeEaseTheme.onDarkMuted, fontSize: 14, height: 1.4),
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 18),
            SizedBox(
              width: 220,
              child: HomeEaseButton(label: actionLabel!, onPressed: onAction),
            ),
          ],
        ],
      ),
    );
  }
}

/// Coral ring that draws itself and then a tick. Used to confirm success.
class SuccessCheck extends StatefulWidget {
  const SuccessCheck({super.key, this.size = 96, this.color = HomeEaseTheme.coral});

  final double size;
  final Color color;

  @override
  State<SuccessCheck> createState() => _SuccessCheckState();
}

class _SuccessCheckState extends State<SuccessCheck> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (HomeEaseMotion.reduced(context)) {
      _c.value = 1;
    } else if (!_c.isAnimating && _c.value == 0) {
      HapticFeedback.mediumImpact();
      _c.forward();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Success',
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) => CustomPaint(
          size: Size.square(widget.size),
          painter: _CheckPainter(_c.value, widget.color),
        ),
      ),
    );
  }
}

class _CheckPainter extends CustomPainter {
  _CheckPainter(this.t, this.color);
  final double t;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2 - 4;
    final ring = Curves.easeOutCubic.transform((t / 0.6).clamp(0, 1));
    final tick = Curves.easeOutCubic.transform(((t - 0.45) / 0.55).clamp(0, 1));
    canvas.drawCircle(c, r * (0.85 + 0.15 * ring), Paint()..color = color.withValues(alpha: 0.14 * ring));
    canvas.drawArc(
      Rect.fromCircle(center: c, radius: r),
      -math.pi / 2,
      2 * math.pi * ring,
      false,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round,
    );
    if (tick > 0) {
      final a = Offset(c.dx - r * 0.38, c.dy + r * 0.02);
      final b = Offset(c.dx - r * 0.08, c.dy + r * 0.3);
      final e = Offset(c.dx + r * 0.42, c.dy - r * 0.28);
      final path = Path()..moveTo(a.dx, a.dy);
      final first = (tick / 0.4).clamp(0.0, 1.0);
      path.lineTo(a.dx + (b.dx - a.dx) * first, a.dy + (b.dy - a.dy) * first);
      if (tick > 0.4) {
        final second = ((tick - 0.4) / 0.6).clamp(0.0, 1.0);
        path.lineTo(b.dx + (e.dx - b.dx) * second, b.dy + (e.dy - b.dy) * second);
      }
      canvas.drawPath(
        path,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
    }
  }

  @override
  bool shouldRepaint(_CheckPainter old) => old.t != t || old.color != color;
}

/// A secondary action shown in the "more" sheet of [NextActionButton].
class SecondaryAction {
  const SecondaryAction({required this.label, required this.icon, required this.onTap, this.destructive = false});
  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final bool destructive;
}

/// One clear primary action, with everything else behind a "⋯" button.
class NextActionButton extends StatelessWidget {
  const NextActionButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.secondary = const [],
    this.moreTooltip = 'More actions',
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final List<SecondaryAction> secondary;
  final String moreTooltip;

  void _openMore(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: HomeEaseTheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(HomeEaseTheme.radiusSheet)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 10),
                decoration: BoxDecoration(
                  color: HomeEaseTheme.hairline,
                  borderRadius: BorderRadius.circular(HomeEaseTheme.radiusPill),
                ),
              ),
              for (final a in secondary)
                ListTile(
                  leading: Icon(a.icon, color: a.destructive ? HomeEaseTheme.coral : HomeEaseTheme.onDark),
                  title: Text(
                    a.label,
                    style: TextStyle(
                      color: a.destructive ? HomeEaseTheme.coral : HomeEaseTheme.onDark,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(HomeEaseTheme.radiusTile)),
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    a.onTap();
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(child: HomeEaseButton(label: label, onPressed: onPressed, icon: icon)),
        if (secondary.isNotEmpty) ...[
          const SizedBox(width: 10),
          Tooltip(
            message: moreTooltip,
            child: PressScale(
              child: Material(
                color: HomeEaseTheme.surfaceHigh,
                shape: const CircleBorder(),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: () => _openMore(context),
                  child: const SizedBox(
                    width: 52,
                    height: 52,
                    child: Icon(HomeEaseIcons.moreHoriz, color: HomeEaseTheme.onDark),
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// Shimmering placeholder block shown while content loads.
class SkeletonBox extends StatefulWidget {
  const SkeletonBox({super.key, this.height = 16, this.width, this.radius = 12});

  final double height;
  final double? width;
  final double radius;

  @override
  State<SkeletonBox> createState() => _SkeletonBoxState();
}

class _SkeletonBoxState extends State<SkeletonBox> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1300),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final animate = !HomeEaseMotion.reduced(context) && TickerMode.valuesOf(context).enabled;
    if (animate && !_c.isAnimating) {
      // Finite, so tests using pumpAndSettle still settle.
      _c.repeat(count: 12);
    } else if (!animate) {
      _c.stop();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        final x = -1.5 + 3 * _c.value;
        return Container(
          height: widget.height,
          width: widget.width,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(widget.radius),
            gradient: LinearGradient(
              begin: Alignment(x - 1, 0),
              end: Alignment(x + 1, 0),
              colors: const [HomeEaseTheme.surface, HomeEaseTheme.surfaceHigh, HomeEaseTheme.surface],
            ),
          ),
        );
      },
    );
  }
}

/// A card-shaped skeleton matching worker and booking cards.
class SkeletonCard extends StatelessWidget {
  const SkeletonCard({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: HomeEaseTheme.surface,
        borderRadius: BorderRadius.circular(HomeEaseTheme.radiusCard),
      ),
      child: const Row(
        children: [
          SkeletonBox(height: 56, width: 56, radius: 28),
          SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SkeletonBox(height: 14, width: 140),
                SizedBox(height: 10),
                SkeletonBox(height: 12),
                SizedBox(height: 8),
                SkeletonBox(height: 12, width: 90),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Horizontal status timeline (e.g. Requested → Accepted → Paid → Rated).
/// The current step's dot pulses gently.
class StatusTimeline extends StatelessWidget {
  const StatusTimeline({super.key, required this.steps, required this.current, this.color = HomeEaseTheme.coral});

  final List<String> steps;

  /// Index of the current step; -1 for none (e.g. cancelled).
  final int current;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < steps.length; i++)
          Expanded(
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Container(
                        height: 2,
                        color: i == 0
                            ? Colors.transparent
                            : (i <= current ? color : HomeEaseTheme.hairline),
                      ),
                    ),
                    _Dot(done: i < current, active: i == current, color: color),
                    Expanded(
                      child: Container(
                        height: 2,
                        color: i == steps.length - 1
                            ? Colors.transparent
                            : (i < current ? color : HomeEaseTheme.hairline),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  steps[i],
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: i == current ? FontWeight.w700 : FontWeight.w500,
                    color: i <= current ? HomeEaseTheme.onDark : HomeEaseTheme.onDarkMuted,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _Dot extends StatefulWidget {
  const _Dot({required this.done, required this.active, required this.color});
  final bool done;
  final bool active;
  final Color color;

  @override
  State<_Dot> createState() => _DotState();
}

class _DotState extends State<_Dot> with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );
  bool _pulsed = false;

  void _sync() {
    final animate = widget.active && !HomeEaseMotion.reduced(context) && TickerMode.valuesOf(context).enabled;
    if (animate && !_pulse.isAnimating && !_pulsed) {
      _pulsed = true;
      // A few gentle pulses on arrival, then rest.
      _pulse.repeat(count: 3).whenComplete(() {
        if (mounted) _pulse.value = 0;
      });
    } else if (!animate && _pulse.isAnimating) {
      _pulse.stop();
      _pulse.value = 0;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(_Dot oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final filled = widget.done || widget.active;
    return SizedBox(
      width: 18,
      height: 18,
      child: AnimatedBuilder(
        animation: _pulse,
        builder: (context, child) => CustomPaint(
          painter: _PulsePainter(widget.active ? _pulse.value : 0, widget.color),
          child: child,
        ),
        child: Center(
          child: AnimatedContainer(
            duration: HomeEaseMotion.duration(context, HomeEaseTheme.animNormal),
            width: widget.active ? 12 : 9,
            height: widget.active ? 12 : 9,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: filled ? widget.color : HomeEaseTheme.surfaceHigh,
              border: Border.all(color: filled ? widget.color : HomeEaseTheme.hairline, width: 1.5),
            ),
          ),
        ),
      ),
    );
  }
}

class _PulsePainter extends CustomPainter {
  _PulsePainter(this.t, this.color);
  final double t;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (t == 0) return;
    canvas.drawCircle(
      size.center(Offset.zero),
      6 + 6 * t,
      Paint()..color = color.withValues(alpha: 0.35 * (1 - t)),
    );
  }

  @override
  bool shouldRepaint(_PulsePainter old) => old.t != t;
}
