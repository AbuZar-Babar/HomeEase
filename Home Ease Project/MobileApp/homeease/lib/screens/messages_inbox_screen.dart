import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/chat_repository.dart';
import '../services/localization_service.dart';
import '../services/supabase_auth_service.dart';
import '../theme/home_ease_theme.dart';
import '../widgets/app_scaffold.dart';
import '../widgets/home_ease_widgets.dart';
import '../widgets/in_app_chat_sheet.dart';

class MessagesInboxScreen extends StatefulWidget {
  const MessagesInboxScreen({
    super.key,
    this.currentUserId,
    this.onBack,
    this.bottomNavigationBar,
    this.roleBadge,
    this.onToggleLanguage,
    this.onOpenNotifications,
    this.unreadNotificationsCount,
    this.onLogout,
  });

  final String? currentUserId;
  final VoidCallback? onBack;
  final Widget? bottomNavigationBar;
  final String? roleBadge;
  final VoidCallback? onToggleLanguage;
  final VoidCallback? onOpenNotifications;
  final int? unreadNotificationsCount;
  final VoidCallback? onLogout;

  @override
  State<MessagesInboxScreen> createState() => _MessagesInboxScreenState();
}

class _MessagesInboxScreenState extends State<MessagesInboxScreen> {
  final ChatRepository _chatRepo = ChatRepository.instance;
  bool _isLoading = false;

  String get _effectiveUserId {
    if (widget.currentUserId != null && widget.currentUserId!.isNotEmpty) {
      return widget.currentUserId!;
    }
    final authId = SupabaseAuthService().currentUser?.id;
    if (authId != null && authId.isNotEmpty) return authId;
    final isWorker = widget.roleBadge?.toLowerCase() == 'worker';
    return isWorker
        ? '00000000-0000-0000-0000-000000000010'
        : '00000000-0000-0000-0000-000000000001';
  }

  @override
  void initState() {
    super.initState();
    _refreshThreads();
  }

  Future<void> _refreshThreads() async {
    if (_isLoading) return;
    setState(() => _isLoading = true);
    try {
      await _chatRepo.fetchInboxThreads(_effectiveUserId);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  String _formatTimestamp(DateTime dt, bool isUrdu) {
    final now = DateTime.now();
    final diff = now.difference(dt);
    if (diff.inMinutes < 1) {
      return isUrdu ? 'ابھی' : 'Just now';
    }
    if (diff.inMinutes < 60) {
      return isUrdu ? '${diff.inMinutes}م' : '${diff.inMinutes}m';
    }
    if (diff.inHours < 24 && dt.day == now.day) {
      final h = dt.hour == 0 ? 12 : (dt.hour > 12 ? dt.hour - 12 : dt.hour);
      final m = dt.minute.toString().padLeft(2, '0');
      final p = dt.hour >= 12 ? 'PM' : 'AM';
      return '$h:$m $p';
    }
    return '${dt.day}/${dt.month}';
  }

  @override
  Widget build(BuildContext context) {
    final isUrdu = LocalizationService.isUrdu;

    return AppScaffold(
      title: isUrdu ? 'پیغامات' : 'Messages',
      subtitle: isUrdu
          ? 'گھریلو صارفین اور ورکرز کے ساتھ براہ راست گفتگو'
          : 'Direct conversations with workers & households',
      onBack: widget.onBack,
      roleBadge: widget.roleBadge,
      onToggleLanguage: widget.onToggleLanguage,
      onOpenNotifications: widget.onOpenNotifications,
      unreadNotificationsCount: widget.unreadNotificationsCount,
      onLogout: widget.onLogout,
      bottomNavigationBar: widget.bottomNavigationBar,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_isLoading)
            const Padding(
              padding: EdgeInsets.only(right: 8),
              child: SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: HomeEaseTheme.brand,
                ),
              ),
            ),
          IconButton(
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            icon: const Icon(Icons.refresh_rounded, color: HomeEaseTheme.brand),
            tooltip: isUrdu ? 'تازہ کریں' : 'Refresh messages',
            onPressed: _refreshThreads,
          ),
        ],
      ),
      child: ListenableBuilder(
        listenable: _chatRepo,
        builder: (context, _) {
          final threads = _chatRepo.inboxThreads;

          if (_isLoading && threads.isEmpty) {
            return const Padding(
              padding: EdgeInsets.symmetric(vertical: 48),
              child: Center(
                child: CircularProgressIndicator(color: HomeEaseTheme.brand),
              ),
            );
          }

          if (threads.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 16),
                child: Column(
                  children: [
                    Container(
                      width: 72,
                      height: 72,
                      decoration: const BoxDecoration(
                        color: HomeEaseTheme.mintSoft,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.chat_bubble_outline_rounded,
                        size: 34,
                        color: HomeEaseTheme.brand,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      isUrdu
                          ? 'ابھی تک کوئی پیغام نہیں ہے۔'
                          : 'No conversations yet.',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: HomeEaseTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      isUrdu
                          ? 'جب آپ کسی ورکر یا بکنگ سے چیٹ شروع کریں گے تو تمام گفتگو یہاں نظر آئے گی۔'
                          : 'Start a chat from a worker profile, job bid, or active booking and it will appear here.',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: HomeEaseTheme.textSecondary,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: threads.map((thread) {
              final hasUnread = thread.unreadCount > 0;
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: InkWell(
                  borderRadius: BorderRadius.circular(18),
                  onTap: () {
                    HapticFeedback.selectionClick();
                    InAppChatSheet.show(
                      context,
                      conversationId: thread.conversationId,
                      recipientId: thread.counterpartyId,
                      bookingId: thread.bookingId,
                      recipientName: thread.counterpartyName,
                      recipientRole: thread.counterpartyRole,
                      recipientPhone: thread.counterpartyPhone,
                    );
                  },
                  child: HomeEaseCard(
                    color: hasUnread
                        ? HomeEaseTheme.mintSoft.withValues(alpha: 0.45)
                        : HomeEaseTheme.white,
                    child: Row(
                      children: [
                        Stack(
                          clipBehavior: Clip.none,
                          children: [
                            CircleAvatar(
                              radius: 24,
                              backgroundColor: HomeEaseTheme.mintSoft,
                              child: Text(
                                thread.counterpartyName.isNotEmpty
                                    ? thread.counterpartyName[0].toUpperCase()
                                    : 'U',
                                style: const TextStyle(
                                  color: HomeEaseTheme.brand,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 18,
                                ),
                              ),
                            ),
                            if (hasUnread)
                              Positioned(
                                top: -2,
                                right: -2,
                                child: Container(
                                  width: 12,
                                  height: 12,
                                  decoration: BoxDecoration(
                                    color: HomeEaseTheme.statusConflict,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                        color: Colors.white, width: 2),
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      thread.counterpartyName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: hasUnread
                                            ? FontWeight.w800
                                            : FontWeight.w700,
                                        color: HomeEaseTheme.textPrimary,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    _formatTimestamp(
                                        thread.lastTimestamp, isUrdu),
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: hasUnread
                                          ? FontWeight.w700
                                          : FontWeight.w500,
                                      color: hasUnread
                                          ? HomeEaseTheme.brand
                                          : HomeEaseTheme.muted,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 3),
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 7, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: HomeEaseTheme.brand
                                          .withValues(alpha: 0.08),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      thread.counterpartyRole,
                                      style: const TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w700,
                                        color: HomeEaseTheme.brand,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  if (thread.hasAttachment) ...[
                                    const Icon(
                                      Icons.photo_camera_rounded,
                                      size: 13,
                                      color: HomeEaseTheme.textSecondary,
                                    ),
                                    const SizedBox(width: 4),
                                  ],
                                  Expanded(
                                    child: Text(
                                      thread.lastMessage,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: hasUnread
                                            ? FontWeight.w600
                                            : FontWeight.w400,
                                        color: hasUnread
                                            ? HomeEaseTheme.textPrimary
                                            : HomeEaseTheme.textSecondary,
                                      ),
                                    ),
                                  ),
                                  if (hasUnread) ...[
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 7, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: HomeEaseTheme.brand,
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: Text(
                                        '${thread.unreadCount}',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }).toList(),
          );
        },
      ),
    );
  }
}
