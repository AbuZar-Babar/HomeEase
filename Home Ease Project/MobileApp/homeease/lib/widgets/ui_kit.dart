import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/service_category.dart';
import '../theme/home_ease_icons.dart';
import '../theme/home_ease_motion.dart';
import '../theme/home_ease_theme.dart';
import 'animated_scale_button.dart';

// -----------------------------------------------------------------------------
// The shared HomeEase building blocks. Every page builds its header, status
// chips, stat tiles, category pickers and tabs from these, so the household,
// worker and admin sides look like one app.
// -----------------------------------------------------------------------------

/// The HomeEase logo on a white plate.
///
/// [BrandMark.icon] is the round app icon used in every top bar.
/// [BrandMark.wordmark] is the full logo used on entry screens (splash, sign
/// in, sign up).
class BrandMark extends StatelessWidget {
  const BrandMark.icon({super.key, this.size = 44})
      : wordmark = false,
        height = size;

  const BrandMark.wordmark({super.key, this.height = 64})
      : wordmark = true,
        size = height;

  final bool wordmark;
  final double size;
  final double height;

  @override
  Widget build(BuildContext context) {
    if (!wordmark) {
      return Semantics(
        label: 'HomeEase',
        image: true,
        child: Container(
          width: size,
          height: size,
          padding: EdgeInsets.all(size * 0.14),
          decoration:
              const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
          child: Image.asset('assets/images/homeease_icon.png',
              fit: BoxFit.contain),
        ),
      );
    }
    return Semantics(
      label: 'HomeEase',
      image: true,
      child: Container(
        height: height,
        padding: EdgeInsets.symmetric(
            horizontal: height * 0.3, vertical: height * 0.14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(HomeEaseTheme.radiusCard),
        ),
        child:
            Image.asset('assets/images/homeease_logo.png', fit: BoxFit.contain),
      ),
    );
  }
}

/// Round 48dp icon button on a tonal fill, used by every header.
class RoundIconButton extends StatelessWidget {
  const RoundIconButton({
    super.key,
    required this.icon,
    required this.semanticLabel,
    required this.onTap,
    this.badgeCount = 0,
    this.iconColor = HomeEaseTheme.onDark,
    this.fill = HomeEaseTheme.surface,
    this.tooltip,
  });

  final IconData icon;
  final String semanticLabel;
  final VoidCallback onTap;
  final int badgeCount;
  final Color iconColor;
  final Color fill;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    Widget button = Semantics(
      label: semanticLabel,
      button: true,
      excludeSemantics: true,
      child: PressScale(
        child: Material(
          color: fill,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: () {
              HapticFeedback.lightImpact();
              onTap();
            },
            child: Container(
              width: 48,
              height: 48,
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              child: Stack(
                alignment: Alignment.center,
                clipBehavior: Clip.none,
                children: [
                  Icon(icon, color: iconColor, size: 21),
                  if (badgeCount > 0)
                    Positioned(
                      right: 6,
                      top: 6,
                      child: Container(
                        constraints:
                            const BoxConstraints(minWidth: 18, minHeight: 18),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 5, vertical: 2),
                        decoration: BoxDecoration(
                          color: HomeEaseTheme.coral,
                          borderRadius:
                              BorderRadius.circular(HomeEaseTheme.radiusSmall),
                          border: Border.all(color: fill, width: 1.5),
                        ),
                        child: Center(
                          child: Text(
                            badgeCount > 9 ? '9+' : '$badgeCount',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              height: 1.0,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    if (tooltip != null) button = Tooltip(message: tooltip!, child: button);
    return button;
  }
}

/// The one page header.
///
/// [PageHeader.root] is the top bar of a tab: brand icon, a small caption
/// (role or greeting), the serif "HomeEase" name and trailing actions.
/// [PageHeader.inner] is for pushed pages: a round back button, a serif title
/// and optional subtitle, and trailing actions.
class PageHeader extends StatelessWidget {
  const PageHeader.root({
    super.key,
    this.caption,
    this.name = 'HomeEase',
    this.actions = const [],
  })  : isRoot = true,
        title = null,
        subtitle = null,
        onBack = null;

  const PageHeader.inner({
    super.key,
    required this.title,
    this.subtitle,
    this.onBack,
    this.actions = const [],
  })  : isRoot = false,
        caption = null,
        name = 'HomeEase';

  final bool isRoot;
  final String? caption;
  final String name;
  final String? title;
  final String? subtitle;
  final VoidCallback? onBack;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final trailing = [
      for (final a in actions) ...[const SizedBox(width: 8), a],
    ];
    if (isRoot) {
      return Row(
        children: [
          const BrandMark.icon(size: 44),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (caption != null)
                  Text(
                    caption!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 12, color: HomeEaseTheme.onDarkMuted),
                  ),
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: HomeEaseTheme.serif(size: 19, weight: FontWeight.w600),
                ),
              ],
            ),
          ),
          ...trailing,
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (onBack != null || actions.isNotEmpty)
          Row(
            children: [
              if (onBack != null)
                RoundIconButton(
                  icon: HomeEaseIcons.arrowBack,
                  semanticLabel: 'Back',
                  tooltip: 'Back',
                  onTap: onBack!,
                ),
              const Spacer(),
              ...trailing,
            ],
          ),
        if (title != null) ...[
          SizedBox(height: (onBack != null || actions.isNotEmpty) ? 16 : 0),
          Text(title!, style: HomeEaseTheme.serif(size: 28)),
        ],
        if (subtitle != null) ...[
          const SizedBox(height: 6),
          Text(
            subtitle!,
            style: const TextStyle(
                color: HomeEaseTheme.onDarkMuted, fontSize: 14, height: 1.4),
          ),
        ],
      ],
    );
  }
}

/// A small status chip: coloured dot and label on a tinted pill.
class StatusPill extends StatelessWidget {
  const StatusPill(
      {super.key,
      required this.label,
      required this.color,
      this.icon,
      this.dense = false});

  /// A pill coloured for a booking / job / verification status string
  /// (pending, accepted, in_progress, completed, paid, disputed, rejected...).
  factory StatusPill.status(String status,
      {Key? key, String? label, bool dense = false}) {
    return StatusPill(
      key: key,
      label: label ?? status,
      color: colorFor(status),
      dense: dense,
    );
  }

  final String label;
  final Color color;
  final IconData? icon;
  final bool dense;

  static Color colorFor(String status) {
    switch (status.trim().toLowerCase().replaceAll(' ', '_')) {
      case 'pending':
      case 'pending_verification':
      case 'open':
      case 'submitted':
      case 'under_review':
      case 'awaiting':
        return HomeEaseTheme.statusPending;
      case 'accepted':
      case 'in_progress':
      case 'completed':
      case 'verified':
      case 'approved':
      case 'paid':
      case 'released':
      case 'confirmed':
      case 'resolved':
        return HomeEaseTheme.statusVerified;
      case 'disputed':
      case 'conflict':
      case 'failed':
        return HomeEaseTheme.statusConflict;
      case 'cancelled':
      case 'rejected':
      case 'declined':
      case 'closed':
      case 'dismissed':
      case 'expired':
        return HomeEaseTheme.onDarkMuted;
      case 'refunded':
      case 'info':
        return HomeEaseTheme.statusInfo;
      default:
        return HomeEaseTheme.coral;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
          horizontal: dense ? 8 : 10, vertical: dense ? 3 : 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(HomeEaseTheme.radiusPill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null)
            Icon(icon, size: dense ? 12 : 14, color: color, fill: 1)
          else
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
          SizedBox(width: dense ? 4 : 6),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: color,
                fontWeight: FontWeight.w700,
                fontSize: dense ? 11 : 12,
                height: 1.1,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A number with a label and an icon chip: earnings, ratings, KPIs.
class StatTile extends StatelessWidget {
  const StatTile({
    super.key,
    required this.icon,
    required this.value,
    required this.label,
    this.caption,
    this.color = HomeEaseTheme.coral,
    this.width,
    this.compact = false,
  });

  final IconData icon;
  final String value;
  final String label;
  final String? caption;
  final Color color;
  final double? width;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      padding: EdgeInsets.all(compact ? 12 : 16),
      decoration: BoxDecoration(
        color: HomeEaseTheme.surface,
        borderRadius: BorderRadius.circular(HomeEaseTheme.radiusTile),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: compact ? 32 : 38,
            height: compact ? 32 : 38,
            decoration: BoxDecoration(
                color: color.withValues(alpha: 0.16), shape: BoxShape.circle),
            child: Icon(icon, size: compact ? 17 : 20, color: color),
          ),
          SizedBox(height: compact ? 8 : 12),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              value,
              maxLines: 1,
              style: TextStyle(
                fontSize: compact ? 17 : 22,
                fontWeight: FontWeight.w800,
                color: HomeEaseTheme.onDark,
                letterSpacing: -0.4,
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
                fontSize: compact ? 11.5 : 12.5,
                color: HomeEaseTheme.onDarkMuted,
                fontWeight: FontWeight.w500),
          ),
          if (caption != null) ...[
            const SizedBox(height: 4),
            Text(
              caption!,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                  fontSize: 11, color: HomeEaseTheme.onDarkMuted, height: 1.3),
            ),
          ],
        ],
      ),
    );
  }
}

/// A square-ish category tile (icon in a tinted circle, label below).
class CategoryTile extends StatelessWidget {
  const CategoryTile({
    super.key,
    required this.category,
    required this.isUrdu,
    required this.selected,
    required this.onTap,
    this.width = 96,
    this.label,
  });

  final ServiceCategory category;
  final bool isUrdu;
  final bool selected;
  final VoidCallback onTap;
  final double width;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final reduce = HomeEaseMotion.reduced(context);
    return Semantics(
      button: true,
      selected: selected,
      child: AnimatedScaleTap(
        onTap: () {
          HapticFeedback.lightImpact();
          onTap();
        },
        borderRadius: BorderRadius.circular(HomeEaseTheme.radiusTile),
        child: AnimatedContainer(
          duration: reduce ? Duration.zero : HomeEaseTheme.animNormal,
          curve: HomeEaseTheme.curveEmphasized,
          width: width,
          padding: const EdgeInsets.fromLTRB(8, 14, 8, 10),
          decoration: BoxDecoration(
            color: selected ? HomeEaseTheme.surfaceHigh : HomeEaseTheme.surface,
            borderRadius: BorderRadius.circular(HomeEaseTheme.radiusTile),
            border: Border.all(
                color: selected ? HomeEaseTheme.coral : Colors.transparent,
                width: 1.5),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedContainer(
                duration: reduce ? Duration.zero : HomeEaseTheme.animNormal,
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: selected ? category.color : category.tint,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  category.icon,
                  size: 22,
                  fill: selected ? 1 : 0,
                  color: selected ? HomeEaseTheme.ink : category.color,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                label ?? category.label(isUrdu),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: HomeEaseTheme.onDark,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A pill-shaped filter chip with an icon. Used for category filters, the
/// admin desk switcher and every other "pick one" row.
class HEChip extends StatelessWidget {
  const HEChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
    this.iconColor,
    this.count,
  });

  /// A chip for a service category, coloured from the catalogue.
  factory HEChip.category(
    ServiceCategory category, {
    Key? key,
    required bool isUrdu,
    required bool selected,
    required VoidCallback onTap,
    String? label,
  }) {
    return HEChip(
      key: key,
      label: label ?? category.label(isUrdu),
      icon: category.icon,
      iconColor: category.color,
      selected: selected,
      onTap: onTap,
    );
  }

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;
  final Color? iconColor;
  final int? count;

  @override
  Widget build(BuildContext context) {
    final reduce = HomeEaseMotion.reduced(context);
    final fg = selected ? Colors.white : HomeEaseTheme.onDark;
    return Semantics(
      button: true,
      selected: selected,
      child: AnimatedScaleTap(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        borderRadius: BorderRadius.circular(HomeEaseTheme.radiusPill),
        child: AnimatedContainer(
          duration: reduce ? Duration.zero : HomeEaseTheme.animFast,
          constraints: const BoxConstraints(minHeight: 44),
          padding: EdgeInsets.symmetric(horizontal: icon != null ? 14 : 16),
          decoration: BoxDecoration(
            color: selected ? HomeEaseTheme.coral : HomeEaseTheme.surface,
            borderRadius: BorderRadius.circular(HomeEaseTheme.radiusPill),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon,
                    size: 18,
                    fill: selected ? 1 : 0,
                    color: selected
                        ? Colors.white
                        : (iconColor ?? HomeEaseTheme.onDarkMuted)),
                const SizedBox(width: 6),
              ],
              Text(
                label,
                style: TextStyle(
                    color: fg,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    fontSize: 13.5),
              ),
              if (count != null && count! > 0) ...[
                const SizedBox(width: 6),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                  decoration: BoxDecoration(
                    color: selected
                        ? Colors.white.withValues(alpha: 0.25)
                        : HomeEaseTheme.coral,
                    borderRadius:
                        BorderRadius.circular(HomeEaseTheme.radiusPill),
                  ),
                  child: Text(
                    count! > 99 ? '99+' : '$count',
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Two or more equal-width tabs in a tonal track, the active one a coral
/// pill that slides across. Used for "Post a gig | My gigs" and similar.
class SegmentedTabs extends StatelessWidget {
  const SegmentedTabs({
    super.key,
    required this.labels,
    required this.index,
    required this.onChanged,
  });

  final List<String> labels;
  final int index;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final reduce = HomeEaseMotion.reduced(context);
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return Container(
      height: 52,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: HomeEaseTheme.surface,
        borderRadius: BorderRadius.circular(HomeEaseTheme.radiusPill),
      ),
      child: LayoutBuilder(
        builder: (context, c) {
          final w = c.maxWidth / labels.length;
          final start = w * index;
          return Stack(
            children: [
              AnimatedPositioned(
                duration: reduce ? Duration.zero : HomeEaseTheme.animNormal,
                curve: HomeEaseTheme.curveEmphasized,
                left: rtl ? null : start,
                right: rtl ? start : null,
                top: 0,
                bottom: 0,
                width: w,
                child: Container(
                  decoration: BoxDecoration(
                    color: HomeEaseTheme.coral,
                    borderRadius:
                        BorderRadius.circular(HomeEaseTheme.radiusPill),
                  ),
                ),
              ),
              Row(
                children: [
                  for (var i = 0; i < labels.length; i++)
                    Expanded(
                      child: Semantics(
                        button: true,
                        selected: i == index,
                        child: InkWell(
                          borderRadius:
                              BorderRadius.circular(HomeEaseTheme.radiusPill),
                          onTap: () {
                            if (i == index) return;
                            HapticFeedback.selectionClick();
                            onChanged(i);
                          },
                          child: Center(
                            child: Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 6),
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  labels[i],
                                  maxLines: 1,
                                  style: TextStyle(
                                    color: i == index
                                        ? Colors.white
                                        : HomeEaseTheme.onDarkMuted,
                                    fontWeight: i == index
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                    fontSize: 14,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

/// A large selectable card with a coloured dot, a title and a one-line hint.
/// The selected card fills with a tint of its colour.
class SelectCard extends StatelessWidget {
  const SelectCard({
    super.key,
    required this.title,
    required this.hint,
    required this.color,
    required this.selected,
    required this.onTap,
    this.icon,
  });

  final String title;
  final String hint;
  final Color color;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final reduce = HomeEaseMotion.reduced(context);
    return Semantics(
      button: true,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      child: AnimatedScaleTap(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        borderRadius: BorderRadius.circular(HomeEaseTheme.radiusTile),
        child: AnimatedContainer(
          duration: reduce ? Duration.zero : HomeEaseTheme.animNormal,
          curve: HomeEaseTheme.curveEmphasized,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: selected
                ? Color.alphaBlend(
                    color.withValues(alpha: 0.16), HomeEaseTheme.surface)
                : HomeEaseTheme.surface,
            borderRadius: BorderRadius.circular(HomeEaseTheme.radiusTile),
            border: Border.all(
                color: selected ? color : Colors.transparent, width: 1.5),
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                    color: color.withValues(alpha: selected ? 0.3 : 0.14),
                    shape: BoxShape.circle),
                child: icon != null
                    ? Icon(icon, size: 20, color: color, fill: selected ? 1 : 0)
                    : Center(
                        child: Container(
                          width: 12,
                          height: 12,
                          decoration: BoxDecoration(
                              color: color, shape: BoxShape.circle),
                        ),
                      ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                          color: HomeEaseTheme.onDark,
                          fontSize: 15.5,
                          fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      hint,
                      style: const TextStyle(
                          color: HomeEaseTheme.onDarkMuted,
                          fontSize: 12.5,
                          height: 1.3),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              AnimatedSwitcher(
                duration: reduce ? Duration.zero : HomeEaseTheme.animFast,
                child: selected
                    ? Icon(HomeEaseIcons.checkCircle,
                        key: const ValueKey(true),
                        color: color,
                        fill: 1,
                        size: 24)
                    : const Icon(HomeEaseIcons.radioButtonUnchecked,
                        key: ValueKey(false),
                        color: HomeEaseTheme.hairline,
                        size: 24),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A slim one-line notice with an icon, e.g. "Profile under review".
class InfoBanner extends StatelessWidget {
  const InfoBanner({
    super.key,
    required this.message,
    this.title,
    this.icon = HomeEaseIcons.info,
    this.color = HomeEaseTheme.statusPending,
    this.action,
  });

  final String? title;
  final String message;
  final IconData icon;
  final Color color;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(HomeEaseTheme.radiusTile),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (title != null)
                  Text(title!,
                      style: TextStyle(
                          color: color,
                          fontWeight: FontWeight.w700,
                          fontSize: 13.5)),
                Text(message,
                    style: const TextStyle(
                        color: HomeEaseTheme.onDark,
                        fontSize: 12.5,
                        height: 1.35)),
              ],
            ),
          ),
          if (action != null) ...[const SizedBox(width: 8), action!],
        ],
      ),
    );
  }
}
