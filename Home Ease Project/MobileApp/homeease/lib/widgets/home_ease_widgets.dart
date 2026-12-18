import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/home_ease_theme.dart';
import 'animated_scale_button.dart';
import '../theme/home_ease_icons.dart';

/// Pill button. Primary = coral fill; secondary = outlined; [light] = white
/// fill with dark text (used on coloured hero cards, as in "Find my match").
class HomeEaseButton extends StatelessWidget {
  const HomeEaseButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.isPrimary = true,
    this.light = false,
    this.icon,
    this.dense = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool isPrimary;
  final bool light;
  final IconData? icon;

  /// Tighter side padding and text, for two buttons sharing a narrow row.
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final Color bg = light
        ? HomeEaseTheme.white
        : (isPrimary ? HomeEaseTheme.coral : Colors.transparent);
    final Color fg = light
        ? HomeEaseTheme.ink
        : (isPrimary ? HomeEaseTheme.white : HomeEaseTheme.onDark);

    return ConstrainedBox(
      constraints: const BoxConstraints(
        minWidth: double.infinity,
        minHeight: 52, // Guarantees min 48dp target; allows dynamic vertical expansion
      ),
      child: Semantics(
        button: true,
        label: label,
        child: PressScale(
          child: FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: bg,
              foregroundColor: fg,
              disabledBackgroundColor: HomeEaseTheme.surfaceHigh,
              disabledForegroundColor: HomeEaseTheme.onDarkMuted,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(HomeEaseTheme.radiusPill),
                side: (isPrimary || light)
                    ? BorderSide.none
                    : const BorderSide(color: HomeEaseTheme.hairline, width: 1),
              ),
              padding: EdgeInsets.symmetric(horizontal: dense ? 12 : 22, vertical: 14),
            ),
            onPressed: onPressed == null
                ? null
                : () {
                    HapticFeedback.lightImpact();
                    onPressed!();
                  },
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[
                  ExcludeSemantics(child: Icon(icon, size: 18)),
                  const SizedBox(width: 8),
                ],
                Flexible(
                  child: Text(
                    label,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: dense ? 15 : 16,
                    ),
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

class HomeEaseTextAction extends StatelessWidget {
  const HomeEaseTextAction({
    super.key,
    required this.label,
    required this.onTap,
    this.alignment = Alignment.center,
  });

  final String label;
  final VoidCallback onTap;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: alignment,
      child: TextButton(
        onPressed: () {
          HapticFeedback.lightImpact();
          onTap();
        },
        style: TextButton.styleFrom(
          foregroundColor: HomeEaseTheme.onDark,
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
          textStyle: const TextStyle(fontWeight: FontWeight.w500, fontSize: 14),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(label),
            const SizedBox(width: 4),
            const Icon(HomeEaseIcons.chevronRight, size: 18),
          ],
        ),
      ),
    );
  }
}

/// Tonal card. Light colours passed by older call sites (white, pale tints)
/// are mapped to the dark surface so every card reads correctly on dark.
class HomeEaseCard extends StatelessWidget {
  const HomeEaseCard({
    super.key,
    required this.child,
    this.color = HomeEaseTheme.surface,
    this.padding = const EdgeInsets.all(18),
  });

  final Widget child;
  final Color color;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: HomeEaseTheme.onSurfaceFill(color),
        borderRadius: BorderRadius.circular(HomeEaseTheme.radiusCard),
      ),
      child: child,
    );
  }
}

/// Section heading in the editorial serif, with an optional "See all ›" action.
class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key, this.actionLabel, this.onAction});

  final String text;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final title = Text(
      text,
      style: HomeEaseTheme.serif(size: 19),
    );
    if (actionLabel == null || onAction == null) return title;
    return Row(
      children: [
        Expanded(child: title),
        HomeEaseTextAction(label: actionLabel!, onTap: onAction!),
      ],
    );
  }
}

class WorkerAvatar extends StatelessWidget {
  const WorkerAvatar({
    super.key,
    this.size = 56,
    this.circular = false,
    this.imageUrl,
    this.initials,
  });

  final double size;
  final bool circular;
  final String? imageUrl;
  final String? initials;

  @override
  Widget build(BuildContext context) {
    final hasNetworkImage = imageUrl != null &&
        imageUrl!.trim().isNotEmpty &&
        (imageUrl!.startsWith('http://') || imageUrl!.startsWith('https://'));
    final radius = BorderRadius.circular(circular ? size / 2 : 18);

    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: HomeEaseTheme.surfaceHigh,
          borderRadius: radius,
        ),
        child: ClipRRect(
          borderRadius: radius,
          child: hasNetworkImage
              ? Image.network(
                  imageUrl!,
                  width: size,
                  height: size,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => _fallbackChild(),
                )
              : _fallbackChild(),
        ),
      ),
    );
  }

  Widget _fallbackChild() {
    if (initials != null && initials!.trim().isNotEmpty) {
      return Center(
        child: Text(
          initials!.trim().toUpperCase(),
          style: HomeEaseTheme.serif(
            size: size * 0.38,
            weight: FontWeight.w600,
          ),
        ),
      );
    }
    return Icon(
      HomeEaseIcons.homeRepairService,
      color: HomeEaseTheme.onDarkMuted,
      size: size * 0.46,
    );
  }
}

class LabelValueChip extends StatelessWidget {
  const LabelValueChip({super.key, required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(HomeEaseTheme.radiusSmall),
        border: Border.all(color: HomeEaseTheme.hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.w500,
                  color: HomeEaseTheme.muted,
                ),
          ),
          const SizedBox(height: 3),
          Text(
            value,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: HomeEaseTheme.text,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
