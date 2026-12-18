import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/localization_service.dart';
import '../theme/home_ease_theme.dart';
import 'animated_scale_button.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../theme/home_ease_icons.dart';

class AppScaffold extends StatelessWidget {
  const AppScaffold({
    super.key,
    this.title,
    this.subtitle,
    this.onBack,
    this.onLogout,
    this.trailing,
    this.leading,
    this.roleBadge,
    this.unreadNotificationsCount,
    this.onOpenNotifications,
    this.onToggleLanguage,
    this.bottomNavigationBar,
    this.padding,
    this.child = const SizedBox.shrink(),
  });

  final String? title;
  final String? subtitle;
  final VoidCallback? onBack;
  final VoidCallback? onLogout;
  final Widget? trailing;
  final Widget? leading;
  final String? roleBadge;
  final int? unreadNotificationsCount;
  final VoidCallback? onOpenNotifications;
  final VoidCallback? onToggleLanguage;
  final Widget? bottomNavigationBar;
  final EdgeInsetsGeometry? padding;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasTopBar = (onBack == null && leading == null) &&
        (roleBadge != null || onOpenNotifications != null || onToggleLanguage != null);

    return Directionality(
      textDirection: LocalizationService.direction,
      child: Scaffold(
        bottomNavigationBar: bottomNavigationBar,
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) => SingleChildScrollView(
              padding: padding ?? const EdgeInsets.fromLTRB(20, 16, 20, 24),
              child: Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: constraints.maxWidth > 540 ? 480 : constraints.maxWidth,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (leading != null)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: leading!,
                        )
                      else if (onBack != null)
                        _BackHeader(
                          onBack: onBack!,
                          trailing: trailing,
                          onLogout: onLogout,
                        )
                      else if (hasTopBar)
                        _TopAppBar(
                          roleBadge: roleBadge,
                          unreadCount: unreadNotificationsCount ?? 0,
                          onOpenNotifications: onOpenNotifications,
                          onToggleLanguage: onToggleLanguage,
                          trailing: trailing,
                          onLogout: onLogout,
                        ),

                      if (title != null) ...[
                        SizedBox(height: (onBack == null && leading == null && !hasTopBar) ? 0 : 16),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Text(
                                title!,
                                style: HomeEaseTheme.serif(size: 28, height: 1.15),
                              ),
                            ),
                            if (onBack == null && !hasTopBar) ...[
                              if (trailing != null) trailing!,
                              if (onLogout != null)
                                IconButton(
                                  icon: const Icon(HomeEaseIcons.logout, color: HomeEaseTheme.onDarkMuted),
                                  tooltip: 'Logout',
                                  onPressed: onLogout,
                                ),
                            ],
                          ],
                        ),
                      ],
                      if (subtitle != null) ...[
                        const SizedBox(height: 6),
                        Text(
                          subtitle!,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: HomeEaseTheme.textSecondary,
                            height: 1.4,
                          ),
                        ),
                      ],
                      const SizedBox(height: 18),
                      child,
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Round icon button on a dark tonal fill (48dp target), used by headers.
class _RoundIconButton extends StatelessWidget {
  const _RoundIconButton({
    required this.icon,
    required this.semanticLabel,
    required this.onTap,
    this.badgeCount = 0,
    this.iconColor = HomeEaseTheme.onDark,
  });

  final IconData icon;
  final String semanticLabel;
  final VoidCallback onTap;
  final int badgeCount;
  final Color iconColor;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: semanticLabel,
      button: true,
      excludeSemantics: true,
      child: PressScale(
        child: Material(
          color: HomeEaseTheme.surface,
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
                        constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
                        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                        decoration: BoxDecoration(
                          color: HomeEaseTheme.coral,
                          borderRadius: BorderRadius.circular(HomeEaseTheme.radiusSmall),
                          border: Border.all(color: HomeEaseTheme.surface, width: 1.5),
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
  }
}

class _TopAppBar extends StatelessWidget {
  const _TopAppBar({
    this.roleBadge,
    this.unreadCount = 0,
    this.onOpenNotifications,
    this.onToggleLanguage,
    this.trailing,
    this.onLogout,
  });

  final String? roleBadge;
  final int unreadCount;
  final VoidCallback? onOpenNotifications;
  final VoidCallback? onToggleLanguage;
  final Widget? trailing;
  final VoidCallback? onLogout;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        children: [
          // Brand icon + wordmark, like the video's "Welcome back" row.
          Container(
            width: 44,
            height: 44,
            padding: const EdgeInsets.all(6),
            decoration: const BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
            ),
            child: Image.asset(
              'assets/images/homeease_icon.png',
              fit: BoxFit.contain,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (roleBadge != null)
                  Text(
                    roleBadge!,
                    overflow: TextOverflow.ellipsis,
                    maxLines: 1,
                    style: const TextStyle(
                      fontSize: 12,
                      color: HomeEaseTheme.onDarkMuted,
                    ),
                  ),
                Text(
                  'HomeEase',
                  overflow: TextOverflow.ellipsis,
                  maxLines: 1,
                  style: HomeEaseTheme.serif(size: 19, weight: FontWeight.w600),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          if (onOpenNotifications != null) ...[
            const SizedBox(width: 8),
            _RoundIconButton(
              icon: HomeEaseIcons.notifications,
              semanticLabel: unreadCount > 0 ? 'Notifications, $unreadCount unread' : 'Notifications',
              badgeCount: unreadCount,
              onTap: onOpenNotifications!,
            ),
          ],
          if (trailing != null) trailing!,
          if (onToggleLanguage != null || onLogout != null) ...[
            const SizedBox(width: 8),
            Tooltip(
              message: LocalizationService.isUrdu ? 'مزید' : 'Menu',
              child: _RoundIconButton(
                icon: HomeEaseIcons.moreHoriz,
                semanticLabel: LocalizationService.isUrdu ? 'مینو' : 'Menu',
                onTap: () => _openMenu(context),
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// Language and logout live in one calm sheet, so the bar only shows
  /// the brand, notifications and a menu button.
  void _openMenu(BuildContext context) {
    final isUrdu = LocalizationService.isUrdu;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: HomeEaseTheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(HomeEaseTheme.radiusSheet)),
      ),
      builder: (sheet) => SafeArea(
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
              if (onToggleLanguage != null)
                ListTile(
                  leading: const Icon(HomeEaseIcons.translate, color: HomeEaseTheme.onDark),
                  title: Text(
                    isUrdu ? 'Switch to English' : 'اردو میں دیکھیں',
                    style: const TextStyle(color: HomeEaseTheme.onDark, fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    isUrdu ? 'زبان' : 'Language',
                    style: const TextStyle(color: HomeEaseTheme.onDarkMuted),
                  ),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(HomeEaseTheme.radiusTile)),
                  onTap: () {
                    Navigator.of(sheet).pop();
                    HapticFeedback.lightImpact();
                    onToggleLanguage!();
                  },
                ),
              if (onLogout != null)
                ListTile(
                  leading: const Icon(HomeEaseIcons.logout, color: HomeEaseTheme.coral),
                  title: Text(
                    isUrdu ? 'لاگ آؤٹ' : 'Logout',
                    style: const TextStyle(color: HomeEaseTheme.coral, fontWeight: FontWeight.w600),
                  ),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(HomeEaseTheme.radiusTile)),
                  onTap: () {
                    Navigator.of(sheet).pop();
                    onLogout!();
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BackHeader extends StatelessWidget {
  const _BackHeader({
    required this.onBack,
    this.trailing,
    this.onLogout,
  });

  final VoidCallback onBack;
  final Widget? trailing;
  final VoidCallback? onLogout;

  @override
  Widget build(BuildContext context) {
    // arrowBack mirrors itself in right-to-left layouts.
    const back = HomeEaseIcons.arrowBack;
    return Row(
      children: [
        _RoundIconButton(icon: back, semanticLabel: 'Back', onTap: onBack),
        const Spacer(),
        if (trailing != null) trailing!,
        if (onLogout != null) ...[
          const SizedBox(width: 8),
          _RoundIconButton(
            icon: HomeEaseIcons.logout,
            semanticLabel: 'Logout',
            iconColor: HomeEaseTheme.onDarkMuted,
            onTap: onLogout!,
          ),
        ],
      ],
    ).animate().fadeIn(duration: 200.ms).slideX(begin: -0.05, end: 0, curve: Curves.easeOutCubic);
  }
}

/// Floating pill bottom nav (VibeMove style): icon-only items, the active one
/// sits in a solid coral circle that slides between tabs. Labels stay
/// available to screen readers via [Semantics] and to mouse users via tooltips.
class HomeEaseBottomNav extends StatelessWidget {
  const HomeEaseBottomNav({
    super.key,
    required this.currentIndex,
    required this.onTap,
    required this.isWorker,
    this.unreadCount = 0,
    this.unreadChatCount = 0,
  });

  final int currentIndex;
  final ValueChanged<int> onTap;
  final bool isWorker;
  final int unreadCount;
  final int unreadChatCount;

  static const double _barHeight = 68;
  static const double _bubble = 52;

  @override
  Widget build(BuildContext context) {
    final isUrdu = LocalizationService.isUrdu;

    final householdItems = [
      _NavItemData(icon: HomeEaseIcons.home, activeIcon: HomeEaseIcons.home, label: isUrdu ? 'ہوم' : 'Home'),
      _NavItemData(icon: HomeEaseIcons.postAdd, activeIcon: HomeEaseIcons.postAdd, label: isUrdu ? 'ملازمتیں' : 'Jobs'),
      _NavItemData(
        icon: HomeEaseIcons.calendarToday,
        activeIcon: HomeEaseIcons.calendarMonth,
        label: isUrdu ? 'بکنگز' : 'Bookings',
      ),
      _NavItemData(
        icon: HomeEaseIcons.chatBubble,
        activeIcon: HomeEaseIcons.chatBubble,
        label: isUrdu ? 'پیغامات' : 'Messages',
      ),
    ];

    final workerItems = [
      _NavItemData(
        icon: HomeEaseIcons.dashboard,
        activeIcon: HomeEaseIcons.dashboard,
        label: isUrdu ? 'ڈیش بورڈ' : 'Dashboard',
      ),
      _NavItemData(
        icon: HomeEaseIcons.work,
        activeIcon: HomeEaseIcons.work,
        label: isUrdu ? 'کام تلاش کریں' : 'Find Gigs',
      ),
      _NavItemData(
        icon: HomeEaseIcons.assignment,
        activeIcon: HomeEaseIcons.assignment,
        label: isUrdu ? 'میرے کام' : 'My Jobs',
      ),
      _NavItemData(
        icon: HomeEaseIcons.chatBubble,
        activeIcon: HomeEaseIcons.chatBubble,
        label: isUrdu ? 'پیغامات' : 'Messages',
      ),
      _NavItemData(
        icon: HomeEaseIcons.eventAvailable,
        activeIcon: HomeEaseIcons.eventAvailable,
        label: isUrdu ? 'دستیابی' : 'Availability',
      ),
    ];

    final items = isWorker ? workerItems : householdItems;
    final selected = currentIndex.clamp(0, items.length - 1);
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final slide = reduceMotion ? Duration.zero : const Duration(milliseconds: 320);

    return ColoredBox(
      color: HomeEaseTheme.background,
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.only(bottom: 12),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
          child: Container(
            height: _barHeight,
            decoration: BoxDecoration(
              color: HomeEaseTheme.surface,
              borderRadius: BorderRadius.circular(_barHeight / 2),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final slot = constraints.maxWidth / items.length;
                final bubble = slot < _bubble ? slot : _bubble;
                return Stack(
                  children: [
                    AnimatedPositionedDirectional(
                      duration: slide,
                      curve: HomeEaseTheme.curveEmphasized,
                      start: slot * selected + (slot - bubble) / 2,
                      top: (_barHeight - bubble) / 2,
                      width: bubble,
                      height: bubble,
                      child: const DecoratedBox(
                        decoration: BoxDecoration(
                          color: HomeEaseTheme.coral,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                    Row(
                      children: List.generate(items.length, (index) {
                        final item = items[index];
                        final isSelected = index == selected;
                        final showNotifBadge = !isSelected &&
                            unreadCount > 0 &&
                            ((!isWorker && index == 2) || (isWorker && index == 0));
                        final showChatBadge = !isSelected && unreadChatCount > 0 && index == 3;

                        return SizedBox(
                          width: slot,
                          height: _barHeight,
                          child: Semantics(
                            label: item.label,
                            selected: isSelected,
                            button: true,
                            excludeSemantics: true,
                            child: Tooltip(
                              message: item.label,
                              excludeFromSemantics: true,
                              child: InkResponse(
                                onTap: () {
                                  HapticFeedback.selectionClick();
                                  onTap(index);
                                },
                                radius: bubble / 2,
                                child: Center(
                                  child: Stack(
                                    clipBehavior: Clip.none,
                                    alignment: Alignment.center,
                                    children: [
                                      AnimatedSwitcher(
                                        duration: reduceMotion ? Duration.zero : const Duration(milliseconds: 200),
                                        child: Icon(
                                          isSelected ? item.activeIcon : item.icon,
                                          key: ValueKey(isSelected),
                                          fill: isSelected ? 1 : 0,
                                          color: isSelected ? Colors.white : HomeEaseTheme.onDarkMuted,
                                          size: 22,
                                        ),
                                      ),
                                      if (showChatBadge)
                                        Positioned(
                                          top: -6,
                                          right: -9,
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                            decoration: BoxDecoration(
                                              color: HomeEaseTheme.coral,
                                              borderRadius: BorderRadius.circular(HomeEaseTheme.radiusSmall),
                                            ),
                                            child: Text(
                                              unreadChatCount > 9 ? '9+' : '$unreadChatCount',
                                              style: const TextStyle(
                                                color: Colors.white,
                                                fontSize: 9.5,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ),
                                        )
                                      else if (showNotifBadge)
                                        Positioned(
                                          top: -2,
                                          right: -3,
                                          child: Container(
                                            width: 8,
                                            height: 8,
                                            decoration: const BoxDecoration(
                                              color: HomeEaseTheme.coral,
                                              shape: BoxShape.circle,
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
                      }),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _NavItemData {
  const _NavItemData({
    required this.icon,
    required this.activeIcon,
    required this.label,
  });

  final IconData icon;
  final IconData activeIcon;
  final String label;
}
