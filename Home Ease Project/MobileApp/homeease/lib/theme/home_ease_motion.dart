import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import 'home_ease_theme.dart';

/// Direction of a screen change, used to pick the page transition.
enum NavDirection { forward, back, lateral }

/// Shared motion helpers. Every helper honours the platform
/// "reduce motion" setting (`MediaQuery.disableAnimations`).
class HomeEaseMotion {
  HomeEaseMotion._();

  static bool reduced(BuildContext context) =>
      MediaQuery.maybeDisableAnimationsOf(context) ?? false;

  /// [d], or (near) zero when motion is reduced. One millisecond rather
  /// than zero: `AnimatedSize` asserts when re-laid out with a zero duration.
  static Duration duration(BuildContext context, Duration d) =>
      reduced(context) ? const Duration(milliseconds: 1) : d;

  /// Staggered fade + rise entrance for the [order]-th item of a screen.
  static Widget entrance(BuildContext context, Widget child, int order) {
    if (reduced(context)) return child;
    return child
        .animate(delay: HomeEaseTheme.staggerStep * order.clamp(0, 12))
        .fadeIn(duration: 320.ms, curve: HomeEaseTheme.curveEmphasized)
        .slideY(begin: 0.06, end: 0, duration: 320.ms, curve: HomeEaseTheme.curveEmphasized);
  }

  /// Page transition for the flow's [AnimatedSwitcher].
  ///
  /// [isIncoming] tells the incoming page apart from the outgoing one, so
  /// forward navigation pushes the old page left while the new one arrives
  /// from the right (and the reverse for back). Mirrored in RTL.
  static Widget pageTransition({
    required Widget child,
    required Animation<double> animation,
    required NavDirection direction,
    required bool isIncoming,
    required TextDirection textDirection,
  }) {
    final curved = CurvedAnimation(parent: animation, curve: HomeEaseTheme.curveEmphasized);
    if (direction == NavDirection.lateral) {
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.98, end: 1).animate(curved),
          child: child,
        ),
      );
    }
    final rtl = textDirection == TextDirection.rtl ? -1.0 : 1.0;
    final dir = (direction == NavDirection.forward ? 1.0 : -1.0) * rtl;
    // Incoming: slides in from +dir. Outgoing (animation runs 1 → 0):
    // slides out towards -dir.
    final begin = Offset((isIncoming ? 0.08 : -0.08) * dir, 0);
    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: Tween<Offset>(begin: begin, end: Offset.zero).animate(curved),
        child: child,
      ),
    );
  }
}

/// Animates a number change (amounts, counts, earnings).
class AnimatedCount extends StatelessWidget {
  const AnimatedCount({
    super.key,
    required this.value,
    required this.style,
    this.prefix = '',
    this.suffix = '',
  });

  final num value;
  final TextStyle style;
  final String prefix;
  final String suffix;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(end: value.toDouble()),
      duration: HomeEaseMotion.duration(context, const Duration(milliseconds: 700)),
      curve: HomeEaseTheme.curveEmphasized,
      builder: (context, v, _) => Text('$prefix${v.round()}$suffix', style: style),
    );
  }
}
