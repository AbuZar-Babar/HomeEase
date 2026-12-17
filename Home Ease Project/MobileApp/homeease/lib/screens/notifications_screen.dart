import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/worker_profile.dart';
import '../services/localization_service.dart';
import '../theme/home_ease_theme.dart';
import '../widgets/app_scaffold.dart';
import '../widgets/home_ease_widgets.dart';

class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({
    super.key,
    required this.notifications,
    required this.onBack,
    required this.onClearAll,
    required this.onMarkAsRead,
    this.onRefresh,
  });

  final List<NotificationModel> notifications;
  final VoidCallback onBack;
  final VoidCallback onClearAll;
  final ValueChanged<NotificationModel> onMarkAsRead;
  final Future<void> Function()? onRefresh;

  IconData _getIconForType(String type) {
    switch (type) {
      case 'Booking':
        return Icons.calendar_month_rounded;
      case 'Payment':
        return Icons.receipt_long_rounded;
      case 'Dispute':
        return Icons.gavel_rounded;
      case 'Verification':
        return Icons.verified_user_rounded;
      default:
        return Icons.notifications_rounded;
    }
  }

  Color _getColorForType(String type) {
    switch (type) {
      case 'Booking':
        return HomeEaseTheme.statusInfo;
      case 'Payment':
        return HomeEaseTheme.statusVerified;
      case 'Dispute':
        return HomeEaseTheme.statusConflict;
      case 'Verification':
        return HomeEaseTheme.brandSoft;
      default:
        return HomeEaseTheme.brand;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isUrdu = LocalizationService.isUrdu;
    return AppScaffold(
      title: isUrdu ? 'اطلاعات' : 'Notifications',
      subtitle: isUrdu
          ? 'بکنگ اور ادائیگیوں کی تازہ ترین صورتحال'
          : 'Stay updated on bookings and payments.',
      onBack: onBack,
      trailing: onRefresh != null
          ? IconButton(
              icon: const Icon(Icons.refresh_rounded, color: HomeEaseTheme.brand),
              onPressed: () => onRefresh!(),
              tooltip: 'Refresh',
            )
          : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (notifications.isNotEmpty)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: onClearAll,
                icon: const Icon(Icons.clear_all_rounded, color: HomeEaseTheme.brandSoft),
                label: const Text('Clear All', style: TextStyle(color: HomeEaseTheme.brandSoft)),
              ),
            ),
          if (notifications.isEmpty)
            Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 40),
                child: Column(
                  children: [
                    Icon(
                      Icons.notifications_none_rounded,
                      size: 64,
                      color: HomeEaseTheme.muted.withValues(alpha: 0.35),
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      'No new notifications.',
                      style: TextStyle(
                        fontSize: 16,
                        color: HomeEaseTheme.muted,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            ...notifications.map((notif) {
              final dateStr =
                  '${notif.createdAt.hour.toString().padLeft(2, '0')}:${notif.createdAt.minute.toString().padLeft(2, '0')}';

              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: InkWell(
                  onTap: () {
                    HapticFeedback.lightImpact();
                    onMarkAsRead(notif);
                  },
                  borderRadius: BorderRadius.circular(20),
                  child: HomeEaseCard(
                    color: notif.isRead ? HomeEaseTheme.white : const Color(0xFFF0FDF4),
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: _getColorForType(notif.type).withValues(alpha: 0.12),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            _getIconForType(notif.type),
                            color: _getColorForType(notif.type),
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Text(
                                      (isUrdu && (notif.titleUrdu ?? '').isNotEmpty)
                                          ? notif.titleUrdu!
                                          : notif.title,
                                      style: TextStyle(
                                        fontWeight: notif.isRead ? FontWeight.bold : FontWeight.w800,
                                        fontSize: 14,
                                        color: HomeEaseTheme.textPrimary,
                                      ),
                                    ),
                                  ),
                                  Text(
                                    dateStr,
                                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                          fontSize: 10,
                                        ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                (isUrdu && (notif.messageUrdu ?? '').isNotEmpty)
                                    ? notif.messageUrdu!
                                    : notif.message,
                                style: TextStyle(
                                  fontSize: 13,
                                  color: notif.isRead ? HomeEaseTheme.textSecondary : HomeEaseTheme.textPrimary,
                                  height: 1.35,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (!notif.isRead) ...[
                          const SizedBox(width: 8),
                          Container(
                            width: 8,
                            height: 8,
                            decoration: const BoxDecoration(
                              color: HomeEaseTheme.brand,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }
}
