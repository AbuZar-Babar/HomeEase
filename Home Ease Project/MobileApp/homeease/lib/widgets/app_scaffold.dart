import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/localization_service.dart';
import '../theme/home_ease_theme.dart';
import 'home_ease_widgets.dart';
import 'package:flutter_animate/flutter_animate.dart';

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
        (roleBadge != null ||
            onOpenNotifications != null ||
            onToggleLanguage != null);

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
                    maxWidth: 760,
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
                        SizedBox(
                            height: (onBack == null &&
                                    leading == null &&
                                    !hasTopBar)
                                ? 0
                                : 16),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Semantics(
                                header: true,
                                child: Text(title!,
                                    style: theme.textTheme.headlineLarge),
                              ),
                            ),
                            if (onBack == null && !hasTopBar) ...[
                              if (trailing != null) trailing!,
                              if (onLogout != null)
                                IconButton(
                                  icon: const Icon(Icons.logout_rounded,
                                      color: HomeEaseTheme.onDarkMuted),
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
          // Brand and account role.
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
            HomeEaseIconButton(
              icon: Icons.notifications_none_rounded,
              semanticLabel: unreadCount > 0
                  ? 'Notifications, $unreadCount unread'
                  : 'Notifications',
              badgeCount: unreadCount,
              onTap: onOpenNotifications!,
            ),
          ],
          if (trailing != null) trailing!,
          if (onToggleLanguage != null || onLogout != null) ...[
            const SizedBox(width: 8),
            Tooltip(
              message: LocalizationService.isUrdu ? 'مزید' : 'Menu',
              child: HomeEaseIconButton(
                icon: Icons.more_horiz_rounded,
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
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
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
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
              if (onToggleLanguage != null)
                ListTile(
                  leading: const Icon(Icons.translate_rounded,
                      color: HomeEaseTheme.onDark),
                  title: Text(
                    isUrdu ? 'Switch to English' : 'اردو میں دیکھیں',
                    style: const TextStyle(
                        color: HomeEaseTheme.onDark,
                        fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    isUrdu ? 'زبان' : 'Language',
                    style: const TextStyle(color: HomeEaseTheme.onDarkMuted),
                  ),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                  onTap: () {
                    Navigator.of(sheet).pop();
                    HapticFeedback.lightImpact();
                    onToggleLanguage!();
                  },
                ),
              if (onLogout != null)
                ListTile(
                  leading: const Icon(Icons.logout_rounded,
                      color: HomeEaseTheme.coral),
                  title: Text(
                    isUrdu ? 'لاگ آؤٹ' : 'Logout',
                    style: const TextStyle(
                        color: HomeEaseTheme.coral,
                        fontWeight: FontWeight.w600),
                  ),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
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
    final back = Directionality.of(context) == TextDirection.rtl
        ? Icons.arrow_forward_rounded
        : Icons.arrow_back_rounded;
    return Row(
      children: [
        HomeEaseIconButton(icon: back, semanticLabel: 'Back', onTap: onBack),
        const Spacer(),
        if (trailing != null) trailing!,
        if (onLogout != null) ...[
          const SizedBox(width: 8),
          HomeEaseIconButton(
            icon: Icons.logout_rounded,
            semanticLabel: 'Logout',
            iconColor: HomeEaseTheme.onDarkMuted,
            onTap: onLogout!,
          ),
        ],
      ],
    )
        .animate()
        .fadeIn(duration: 200.ms)
        .slideX(begin: -0.05, end: 0, curve: Curves.easeOutCubic);
  }
}

/// Main app destinations with visible labels and unread counts.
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

  @override
  Widget build(BuildContext context) {
    final isUrdu = LocalizationService.isUrdu;

    final householdItems = [
      _NavItemData(
          icon: Icons.home_outlined,
          activeIcon: Icons.home_rounded,
          label: isUrdu ? 'ہوم' : 'Home'),
      _NavItemData(
          icon: Icons.post_add_outlined,
          activeIcon: Icons.post_add_rounded,
          label: isUrdu ? 'ملازمتیں' : 'Jobs'),
      _NavItemData(
        icon: Icons.calendar_today_outlined,
        activeIcon: Icons.calendar_month_rounded,
        label: isUrdu ? 'بکنگز' : 'Bookings',
      ),
      _NavItemData(
        icon: Icons.chat_bubble_outline_rounded,
        activeIcon: Icons.chat_bubble_rounded,
        label: isUrdu ? 'پیغامات' : 'Messages',
      ),
    ];

    final workerItems = [
      _NavItemData(
        icon: Icons.dashboard_outlined,
        activeIcon: Icons.dashboard_rounded,
        label: isUrdu ? 'ڈیش بورڈ' : 'Dashboard',
      ),
      _NavItemData(
        icon: Icons.work_outline_rounded,
        activeIcon: Icons.work_rounded,
        label: isUrdu ? 'کام تلاش کریں' : 'Find Gigs',
      ),
      _NavItemData(
        icon: Icons.assignment_outlined,
        activeIcon: Icons.assignment_rounded,
        label: isUrdu ? 'میرے کام' : 'My Jobs',
      ),
      _NavItemData(
        icon: Icons.chat_bubble_outline_rounded,
        activeIcon: Icons.chat_bubble_rounded,
        label: isUrdu ? 'پیغامات' : 'Messages',
      ),
      _NavItemData(
        icon: Icons.event_available_outlined,
        activeIcon: Icons.event_available_rounded,
        label: isUrdu ? 'دستیابی' : 'Availability',
      ),
    ];

    final items = isWorker ? workerItems : householdItems;
    final selected = currentIndex.clamp(0, items.length - 1);
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final scheme = Theme.of(context).colorScheme;

    Widget destinationIcon(IconData icon, int count) {
      if (count <= 0) return Icon(icon);
      return Badge.count(
        count: count,
        backgroundColor: HomeEaseTheme.actionFill,
        textColor: Colors.white,
        child: Icon(icon),
      );
    }

    return DecoratedBox(
      decoration: const BoxDecoration(
        color: HomeEaseTheme.surface,
        border: Border(top: BorderSide(color: HomeEaseTheme.hairline)),
      ),
      child: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: NavigationBar(
            height: 76,
            animationDuration:
                reduceMotion ? Duration.zero : HomeEaseTheme.animNormal,
            labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
            selectedIndex: selected,
            onDestinationSelected: (index) {
              HapticFeedback.selectionClick();
              onTap(index);
            },
            destinations: [
              for (final (index, item) in items.indexed)
                NavigationDestination(
                  icon: destinationIcon(
                      item.icon,
                      index == 3
                          ? unreadChatCount
                          : index == (isWorker ? 0 : 2)
                              ? unreadCount
                              : 0),
                  selectedIcon: Icon(item.activeIcon, color: scheme.primary),
                  label: item.label,
                ),
            ],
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
