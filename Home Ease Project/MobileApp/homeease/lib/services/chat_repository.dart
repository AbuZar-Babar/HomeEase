import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/chat_message.dart';
import '../models/worker_profile.dart'; // For IdMapping & NotificationModel
import 'notification_service.dart';
import 'supabase_auth_service.dart';

/// Summary of an active 1-on-1 conversation thread for the Messages Inbox.
@immutable
class ChatThreadSummary {
  final String conversationId;
  final String counterpartyId;
  final String counterpartyName;
  final String counterpartyRole;
  final String? counterpartyPhone;
  final String? counterpartyAvatarUrl;
  final String lastMessage;
  final DateTime lastTimestamp;
  final int unreadCount;
  final String? bookingId;
  final bool hasAttachment;

  const ChatThreadSummary({
    required this.conversationId,
    required this.counterpartyId,
    required this.counterpartyName,
    required this.counterpartyRole,
    this.counterpartyPhone,
    this.counterpartyAvatarUrl,
    required this.lastMessage,
    required this.lastTimestamp,
    this.unreadCount = 0,
    this.bookingId,
    this.hasAttachment = false,
  });

  ChatThreadSummary copyWith({
    String? conversationId,
    String? counterpartyId,
    String? counterpartyName,
    String? counterpartyRole,
    String? counterpartyPhone,
    String? counterpartyAvatarUrl,
    String? lastMessage,
    DateTime? lastTimestamp,
    int? unreadCount,
    String? bookingId,
    bool? hasAttachment,
  }) {
    return ChatThreadSummary(
      conversationId: conversationId ?? this.conversationId,
      counterpartyId: counterpartyId ?? this.counterpartyId,
      counterpartyName: counterpartyName ?? this.counterpartyName,
      counterpartyRole: counterpartyRole ?? this.counterpartyRole,
      counterpartyPhone: counterpartyPhone ?? this.counterpartyPhone,
      counterpartyAvatarUrl: counterpartyAvatarUrl ?? this.counterpartyAvatarUrl,
      lastMessage: lastMessage ?? this.lastMessage,
      lastTimestamp: lastTimestamp ?? this.lastTimestamp,
      unreadCount: unreadCount ?? this.unreadCount,
      bookingId: bookingId ?? this.bookingId,
      hasAttachment: hasAttachment ?? this.hasAttachment,
    );
  }
}

/// Cached counterparty identity details fetched from `public.profiles`.
typedef CounterpartyProfile = ({String name, String role, String? phone, String? avatarUrl});

/// Reactive singleton session store and live Supabase Realtime sync for in-app chat.
class ChatRepository extends ChangeNotifier {
  static final ChatRepository _instance = ChatRepository._internal();
  factory ChatRepository({SupabaseClient? client}) {
    if (client != null) {
      _instance._customClient = client;
    }
    return _instance;
  }
  static ChatRepository get instance => _instance;

  static int _msgCounter = 0;

  ChatRepository._internal();

  SupabaseClient? _customClient;
  SupabaseClient? get client {
    if (_customClient != null) return _customClient;
    try {
      return Supabase.instance.client;
    } catch (_) {
      return null;
    }
  }

  /// Inject or override custom Supabase client (e.g. for testing).
  void setClient(SupabaseClient? client) {
    _customClient = client;
  }

  final Map<String, List<ChatMessage>> _conversations = {};
  final Map<String, StreamController<List<ChatMessage>>> _streamControllers = {};
  final Map<String, ValueNotifier<List<ChatMessage>>> _notifiers = {};
  final List<Timer> _pendingTimers = [];

  List<ChatThreadSummary> _inboxThreads = [];
  final Map<String, CounterpartyProfile> _profileCache = {};
  RealtimeChannel? _realtimeChannel;
  String? _realtimeUserId;
  String? _activeConversationId;
  String? lastSendError;

  List<ChatThreadSummary> get inboxThreads => List.unmodifiable(_inboxThreads);

  int get unreadTotal =>
      _inboxThreads.fold<int>(0, (sum, thread) => sum + thread.unreadCount);

  /// Normalizes any user/worker/household ID into canonical UUID when mapped.
  static String normalizeUserId(String rawId) {
    final trimmed = rawId.trim();
    if (trimmed.isEmpty) return '';
    if (IdMapping.isUuid(trimmed)) return trimmed.toLowerCase();
    return (IdMapping.workerLegacyToUuid[trimmed] ??
            IdMapping.householdLegacyToUuid[trimmed] ??
            trimmed)
        .toLowerCase();
  }

  /// Deterministically derives a canonical conversationId.
  ///
  /// When both [currentUserId] and [recipientId] are provided, produces a symmetric
  /// pair key `conv_<min>_<max>` so both Household and Worker share the exact same thread.
  static String buildConversationId({
    String? conversationId,
    String? currentUserId,
    String? recipientId,
    String? recipientName,
  }) {
    if (conversationId != null && conversationId.trim().isNotEmpty) {
      return conversationId.trim();
    }
    final cleanCurrent =
        currentUserId != null ? normalizeUserId(currentUserId) : '';
    final cleanRecipient =
        recipientId != null ? normalizeUserId(recipientId) : '';
    if (cleanCurrent.isNotEmpty && cleanRecipient.isNotEmpty) {
      final pair = [cleanCurrent, cleanRecipient]..sort();
      return 'conv_${pair[0]}_${pair[1]}';
    }
    if (recipientId != null && recipientId.trim().isNotEmpty) {
      final normalized = IdMapping.toWorkerUuid(recipientId.trim());
      return 'conv_$normalized';
    }
    if (recipientName != null && recipientName.trim().isNotEmpty) {
      final slug =
          recipientName.trim().toLowerCase().replaceAll(RegExp(r'\s+'), '_');
      return 'conv_$slug';
    }
    return 'conv_default';
  }

  /// Returns unmodifiable list of messages for a conversation.
  List<ChatMessage> getMessages(String conversationId) {
    return List.unmodifiable(_conversations[conversationId] ?? const []);
  }

  /// Checks if conversation exists and has messages.
  bool hasConversation(String conversationId) {
    return _conversations.containsKey(conversationId) &&
        _conversations[conversationId]!.isNotEmpty;
  }

  /// Tracks which conversation is currently open in the UI so incoming messages
  /// are auto-marked read instead of incrementing unread badges.
  void setActiveConversation(String? conversationId) {
    _activeConversationId = conversationId;
  }

  /// Fetches and caches a counterparty's display name, role, and phone from `public.profiles`.
  Future<CounterpartyProfile?> fetchCounterpartyProfile(String userId) async {
    final normalized = normalizeUserId(userId);
    if (normalized.isEmpty) return null;
    if (_profileCache.containsKey(normalized)) {
      return _profileCache[normalized];
    }
    final sb = client;
    if (sb == null || !IdMapping.isUuid(normalized)) return null;

    try {
      final res = await sb
          .from('profiles')
          .select('id, full_name, role, phone, avatar_url')
          .eq('id', normalized)
          .maybeSingle();
      if (res != null) {
        final profile = (
          name: (res['full_name']?.toString().trim().isNotEmpty == true)
              ? res['full_name'].toString().trim()
              : 'HomeEase User',
          role: res['role']?.toString().trim() ?? 'User',
          phone: res['phone']?.toString().trim(),
          avatarUrl: res['avatar_url']?.toString().trim(),
        );
        _profileCache[normalized] = profile;
        return profile;
      }
    } catch (e) {
      debugPrint('ChatRepository.fetchCounterpartyProfile error: $e');
    }
    return null;
  }

  /// Starts a Supabase Realtime subscription on `public.chat_messages` for [userId].
  Future<void> startRealtimeSync(String userId) async {
    final sb = client;
    final cleanUid = normalizeUserId(userId);
    if (sb == null || !IdMapping.isUuid(cleanUid)) return;
    if (_realtimeUserId == cleanUid && _realtimeChannel != null) return;

    await stopRealtimeSync();
    _realtimeUserId = cleanUid;

    try {
      final channel = sb.channel('chat_messages_$cleanUid');
      channel
          .onPostgresChanges(
            event: PostgresChangeEvent.insert,
            schema: 'public',
            table: 'chat_messages',
            callback: (payload) {
              _handleRealtimeInsert(payload.newRecord, cleanUid);
            },
          )
          .onPostgresChanges(
            event: PostgresChangeEvent.update,
            schema: 'public',
            table: 'chat_messages',
            callback: (payload) {
              _handleRealtimeUpdate(payload.newRecord, cleanUid);
            },
          )
          .subscribe();
      _realtimeChannel = channel;
    } catch (e) {
      debugPrint('ChatRepository.startRealtimeSync error: $e');
    }

    await fetchInboxThreads(cleanUid);
  }

  Future<void> stopRealtimeSync() async {
    final channel = _realtimeChannel;
    _realtimeChannel = null;
    _realtimeUserId = null;
    if (channel != null) {
      try {
        await client?.removeChannel(channel);
      } catch (_) {}
    }
  }

  void _handleRealtimeInsert(Map<String, dynamic> row, String currentUid) {
    final senderId = normalizeUserId(row['sender_id']?.toString() ?? '');
    final recipientId = normalizeUserId(row['recipient_id']?.toString() ?? '');
    if (senderId != currentUid && recipientId != currentUid) return;

    final convId = row['conversation_id']?.toString() ?? '';
    if (convId.isEmpty) return;

    final incoming = _mapRowToChatMessage(row, currentUid);
    final list = List<ChatMessage>.from(_conversations[convId] ?? const []);

    // Replace optimistic message or skip duplicate ID
    final existingIdx = list.indexWhere((m) =>
        m.id == incoming.id ||
        (m.senderId.toLowerCase() == incoming.senderId.toLowerCase() &&
            m.text == incoming.text &&
            (m.attachmentUrl ?? '') == (incoming.attachmentUrl ?? '') &&
            m.timestamp.difference(incoming.timestamp).abs().inSeconds < 15));

    if (existingIdx != -1) {
      list[existingIdx] = incoming;
    } else {
      list.add(incoming);
    }

    _conversations[convId] = list;
    _notify(convId);

    if (senderId != currentUid && _activeConversationId == convId) {
      markConversationRead(convId, currentUid);
    } else {
      unawaited(fetchInboxThreads(currentUid));
    }
  }

  void _handleRealtimeUpdate(Map<String, dynamic> row, String currentUid) {
    final convId = row['conversation_id']?.toString() ?? '';
    final msgId = row['id']?.toString() ?? '';
    if (convId.isEmpty || msgId.isEmpty) return;

    final list = _conversations[convId];
    if (list != null) {
      final idx = list.indexWhere((m) => m.id == msgId);
      if (idx != -1) {
        list[idx] = _mapRowToChatMessage(row, currentUid);
        _notify(convId);
      }
    }
    unawaited(fetchInboxThreads(currentUid));
  }

  ChatMessage _mapRowToChatMessage(Map<String, dynamic> m, String currentUid) {
    final senderId = m['sender_id']?.toString() ?? '';
    final normalizedSender = normalizeUserId(senderId);
    final currentNormalized = normalizeUserId(currentUid);
    return ChatMessage(
      id: m['id']?.toString() ?? '',
      conversationId: m['conversation_id']?.toString() ?? '',
      text: m['message']?.toString() ?? '',
      isMe: normalizedSender.isNotEmpty && normalizedSender == currentNormalized,
      senderId: senderId,
      senderName: m['sender_name']?.toString() ?? 'User',
      timestamp: DateTime.tryParse(m['created_at']?.toString() ?? '')?.toLocal() ??
          DateTime.now(),
      isRead: m['is_read'] as bool? ?? false,
      attachmentUrl: m['attachment_url']?.toString(),
    );
  }

  /// Fetches all conversation threads involving [userId] from Supabase `chat_messages`,
  /// enriched with counterparty `profiles` info and unread counts.
  Future<List<ChatThreadSummary>> fetchInboxThreads(String userId) async {
    final cleanUid = normalizeUserId(userId);
    final sb = client;
    if (sb == null || !IdMapping.isUuid(cleanUid)) {
      return _buildOfflineInbox(cleanUid);
    }

    try {
      final rows = await sb
          .from('chat_messages')
          .select()
          .or('sender_id.eq.$cleanUid,recipient_id.eq.$cleanUid')
          .order('created_at', ascending: false);

      final list = rows as List<dynamic>;
      final Map<String, List<Map<String, dynamic>>> grouped = {};
      final Set<String> counterpartyIds = {};

      for (final raw in list) {
        if (raw is! Map<String, dynamic>) continue;
        final convId = raw['conversation_id']?.toString() ?? '';
        if (convId.isEmpty) continue;
        grouped.putIfAbsent(convId, () => []).add(raw);

        final senderId = normalizeUserId(raw['sender_id']?.toString() ?? '');
        final recipientId = normalizeUserId(raw['recipient_id']?.toString() ?? '');
        final otherId = senderId == cleanUid ? recipientId : senderId;
        if (otherId.isNotEmpty && IdMapping.isUuid(otherId)) {
          counterpartyIds.add(otherId);
        }
      }

      if (counterpartyIds.isNotEmpty) {
        final uncached = counterpartyIds
            .where((id) => !_profileCache.containsKey(id))
            .toList();
        if (uncached.isNotEmpty) {
          try {
            final profRows = await sb
                .from('profiles')
                .select('id, full_name, role, phone, avatar_url')
                .inFilter('id', uncached);
            for (final pr in profRows as List<dynamic>) {
              if (pr is Map<String, dynamic>) {
                final pid = normalizeUserId(pr['id']?.toString() ?? '');
                if (pid.isNotEmpty) {
                  _profileCache[pid] = (
                    name: pr['full_name']?.toString().trim().isNotEmpty == true
                        ? pr['full_name'].toString().trim()
                        : 'HomeEase User',
                    role: pr['role']?.toString().trim() ?? 'User',
                    phone: pr['phone']?.toString().trim(),
                    avatarUrl: pr['avatar_url']?.toString().trim(),
                  );
                }
              }
            }
          } catch (e) {
            debugPrint('ChatRepository.fetchInboxThreads profile lookup note: $e');
          }
        }
      }

      final summaries = <ChatThreadSummary>[];
      grouped.forEach((convId, msgs) {
        // msgs are ordered descending by created_at
        final latest = msgs.first;
        final senderId = normalizeUserId(latest['sender_id']?.toString() ?? '');
        final recipientId =
            normalizeUserId(latest['recipient_id']?.toString() ?? '');
        final otherId = senderId == cleanUid ? recipientId : senderId;
        final prof = _profileCache[otherId];

        final unread = msgs.where((m) {
          final mRecipient =
              normalizeUserId(m['recipient_id']?.toString() ?? '');
          final isRead = m['is_read'] as bool? ?? false;
          return mRecipient == cleanUid && !isRead;
        }).length;

        String fallbackName = 'HomeEase User';
        for (final m in msgs) {
          final ms = normalizeUserId(m['sender_id']?.toString() ?? '');
          final name = m['sender_name']?.toString().trim() ?? '';
          if (ms == otherId && name.isNotEmpty && name != 'HomeEase User') {
            fallbackName = name;
            break;
          }
        }

        final lastMsgText = latest['message']?.toString().trim() ?? '';
        final attach = latest['attachment_url']?.toString().trim() ?? '';
        final displayLast = lastMsgText.isNotEmpty
            ? lastMsgText
            : (attach.isNotEmpty ? 'Photo attachment' : '');

        summaries.add(
          ChatThreadSummary(
            conversationId: convId,
            counterpartyId: otherId,
            counterpartyName: prof?.name ?? fallbackName,
            counterpartyRole: _formatRoleLabel(prof?.role ?? 'User'),
            counterpartyPhone: prof?.phone,
            counterpartyAvatarUrl: prof?.avatarUrl,
            lastMessage: displayLast,
            lastTimestamp:
                DateTime.tryParse(latest['created_at']?.toString() ?? '')
                        ?.toLocal() ??
                    DateTime.now(),
            unreadCount: unread,
            bookingId: latest['booking_id']?.toString(),
            hasAttachment: attach.isNotEmpty,
          ),
        );
      });

      summaries.sort((a, b) => b.lastTimestamp.compareTo(a.lastTimestamp));
      _inboxThreads = summaries;
      notifyListeners();
      return summaries;
    } catch (e) {
      debugPrint('ChatRepository.fetchInboxThreads error: $e');
      return _inboxThreads;
    }
  }

  List<ChatThreadSummary> _buildOfflineInbox(String currentUid) {
    final summaries = <ChatThreadSummary>[];
    _conversations.forEach((convId, msgs) {
      if (msgs.isEmpty) return;
      final latest = msgs.last;
      final otherMsg = msgs.cast<ChatMessage?>().firstWhere(
            (m) => m != null && !m.isMe,
            orElse: () => null,
          );
      final unread = msgs.where((m) => !m.isMe && !m.isRead).length;
      summaries.add(
        ChatThreadSummary(
          conversationId: convId,
          counterpartyId: otherMsg?.senderId ?? convId,
          counterpartyName: (otherMsg?.senderName.isNotEmpty == true)
              ? otherMsg!.senderName
              : 'HomeEase User',
          counterpartyRole: 'User',
          lastMessage: latest.text.isNotEmpty
              ? latest.text
              : ((latest.attachmentUrl ?? '').isNotEmpty
                  ? 'Photo attachment'
                  : ''),
          lastTimestamp: latest.timestamp,
          unreadCount: unread,
          hasAttachment: (latest.attachmentUrl ?? '').isNotEmpty,
        ),
      );
    });
    summaries.sort((a, b) => b.lastTimestamp.compareTo(a.lastTimestamp));
    _inboxThreads = summaries;
    return summaries;
  }

  static String _formatRoleLabel(String rawRole) {
    final lower = rawRole.trim().toLowerCase();
    if (lower == 'worker') return 'Worker';
    if (lower == 'household') return 'Household';
    if (lower == 'admin') return 'Admin';
    return rawRole.isEmpty ? 'User' : rawRole;
  }

  /// Marks all incoming messages in [conversationId] addressed to [currentUserId] as read.
  Future<void> markConversationRead(
    String conversationId,
    String currentUserId,
  ) async {
    final cleanUid = normalizeUserId(currentUserId);
    final list = _conversations[conversationId];
    bool changed = false;
    if (list != null) {
      for (var i = 0; i < list.length; i++) {
        if (!list[i].isMe && !list[i].isRead) {
          list[i] = list[i].copyWith(isRead: true);
          changed = true;
        }
      }
    }

    final tIdx =
        _inboxThreads.indexWhere((t) => t.conversationId == conversationId);
    if (tIdx != -1 && _inboxThreads[tIdx].unreadCount > 0) {
      _inboxThreads[tIdx] = _inboxThreads[tIdx].copyWith(unreadCount: 0);
      changed = true;
    }

    if (changed) {
      _notify(conversationId);
    }

    final sb = client;
    if (sb != null && IdMapping.isUuid(cleanUid)) {
      try {
        await sb
            .from('chat_messages')
            .update({'is_read': true})
            .eq('conversation_id', conversationId)
            .eq('recipient_id', cleanUid)
            .eq('is_read', false);
      } catch (e) {
        debugPrint('ChatRepository.markConversationRead error: $e');
      }
    }
  }

  /// Loads live messages from Supabase `public.chat_messages` when online;
  /// only seeds local greeting messages in offline unit tests (`client == null`).
  void initConversation({
    required String conversationId,
    String? recipientName,
    String? recipientRole,
    String? serviceContext,
    bool isUrdu = false,
  }) {
    final sb = client;
    if (sb != null) {
      final currentUserId = sb.auth.currentUser?.id ?? '';
      sb
          .from('chat_messages')
          .select()
          .eq('conversation_id', conversationId)
          .order('created_at', ascending: true)
          .then((rows) {
        final loaded = (rows as List<dynamic>).map((r) {
          return _mapRowToChatMessage(r as Map<String, dynamic>, currentUserId);
        }).toList();
        _conversations[conversationId] = loaded;
        _notify(conversationId);
        if (currentUserId.isNotEmpty) {
          unawaited(markConversationRead(conversationId, currentUserId));
        }
      }).catchError((e) {
        debugPrint('ChatRepository.initConversation fetch error: $e');
      });
      return;
    }

    if (_conversations.containsKey(conversationId) &&
        _conversations[conversationId]!.isNotEmpty) {
      return;
    }

    final initial = <ChatMessage>[
      ChatMessage(
        id: 'msg_greet_${DateTime.now().microsecondsSinceEpoch}_1',
        conversationId: conversationId,
        text: isUrdu
            ? 'السلام علیکم! ہوم ایز منتخب کرنے کا شکریہ۔ میں تصدیق شدہ ہوں اور آپ کی مدد کے لیے تیار ہوں۔'
            : 'Assalam-o-Alaikum! Thank you for choosing HomeEase. I am verified and ready to assist you.',
        isMe: false,
        senderName: recipientName ?? 'Worker',
        time: '10:15 AM',
      ),
      if (serviceContext != null && serviceContext.isNotEmpty)
        ChatMessage(
          id: 'msg_greet_${DateTime.now().microsecondsSinceEpoch}_2',
          conversationId: conversationId,
          text: isUrdu
              ? '$serviceContext کے حوالے سے: میں تمام ضروری گھریلو اوزار ساتھ لاؤں گا۔'
              : 'Regarding $serviceContext: I will bring all necessary domestic tools with me.',
          isMe: false,
          senderName: recipientName ?? 'Worker',
          time: '10:16 AM',
        ),
    ];

    _conversations[conversationId] = initial;
    _notify(conversationId);
  }

  /// Sends a message and persists to Supabase `public.chat_messages` when online.
  ChatMessage sendMessage({
    required String conversationId,
    required String text,
    bool isMe = true,
    String? senderId,
    String? senderName,
    String? senderRole,
    String? recipientId,
    String? bookingId,
    String? attachmentUrl,
    bool autoReply = false,
    bool isUrdu = false,
  }) {
    final sb = client;
    final authUser = sb != null ? SupabaseAuthService().currentUser : null;
    final realSenderId =
        senderId ?? sb?.auth.currentUser?.id ?? (isMe ? 'user_me' : 'recipient');
    final cleanText = text.trim();
    final cleanAttachment =
        (attachmentUrl != null && attachmentUrl.trim().isNotEmpty)
            ? attachmentUrl.trim()
            : null;
    final resolvedSenderName = (senderName != null && senderName.trim().isNotEmpty)
        ? senderName.trim()
        : (authUser?.fullName.trim().isNotEmpty == true
            ? authUser!.fullName.trim()
            : (isMe ? 'Me' : 'Worker'));
    final resolvedSenderRole = (senderRole != null && senderRole.trim().isNotEmpty)
        ? senderRole.trim().toLowerCase()
        : (authUser?.role.trim().isNotEmpty == true
            ? authUser!.role.trim().toLowerCase()
            : (isMe ? 'sender' : 'recipient'));

    final msg = ChatMessage(
      id: 'msg_${DateTime.now().microsecondsSinceEpoch}_${_msgCounter++}',
      conversationId: conversationId,
      text: cleanText,
      isMe: isMe,
      senderId: realSenderId,
      senderName: resolvedSenderName,
      timestamp: DateTime.now(),
      isRead: false,
      attachmentUrl: cleanAttachment,
    );

    _conversations.putIfAbsent(conversationId, () => []).add(msg);
    lastSendError = null;
    _notify(conversationId);

    if (sb != null && IdMapping.isUuid(realSenderId)) {
      final cleanRecipientId = recipientId != null ? normalizeUserId(recipientId) : '';
      final insertMap = <String, dynamic>{
        'conversation_id': conversationId,
        if (bookingId != null && IdMapping.isUuid(bookingId))
          'booking_id': bookingId,
        'sender_id': realSenderId,
        'sender_name': resolvedSenderName,
        'sender_role': resolvedSenderRole,
        if (cleanRecipientId.isNotEmpty && IdMapping.isUuid(cleanRecipientId))
          'recipient_id': cleanRecipientId,
        'message': cleanText,
        if (cleanAttachment != null) 'attachment_url': cleanAttachment,
        'is_read': false,
      };

      sb
          .from('chat_messages')
          .insert(insertMap)
          .select()
          .maybeSingle()
          .then((persisted) {
        if (persisted != null) {
          final synced = _mapRowToChatMessage(persisted, realSenderId);
          final list = _conversations[conversationId];
          if (list != null) {
            final idx = list.indexWhere((m) => m.id == msg.id);
            if (idx != -1) {
              list[idx] = synced;
              _notify(conversationId);
            }
          }
        }
        unawaited(fetchInboxThreads(realSenderId));
        if (cleanRecipientId.isNotEmpty && IdMapping.isUuid(cleanRecipientId)) {
          final preview = cleanText.isNotEmpty
              ? cleanText
              : (cleanAttachment != null ? 'Sent a photo' : 'New message');
          unawaited(
            NotificationService().addNotification(
              NotificationModel(
                id: 'notif_chat_${DateTime.now().millisecondsSinceEpoch}',
                userId: cleanRecipientId,
                title: 'New Message from $resolvedSenderName',
                titleUrdu: '$resolvedSenderName کی جانب سے نیا پیغام',
                message: preview,
                messageUrdu: preview,
                type: 'Chat',
                isRead: false,
                createdAt: DateTime.now(),
              ),
            ),
          );
        }
      }, onError: (e) {
        lastSendError = e.toString();
        debugPrint('ChatRepository.sendMessage live insert error: $e');
        notifyListeners();
      });
      return msg;
    }

    if (autoReply && isMe) {
      late final Timer timer;
      timer = Timer(const Duration(milliseconds: 1200), () {
        _pendingTimers.remove(timer);
        final replyText = isUrdu
            ? 'سمجھ گیا! میں نے آپ کا پیغام نوٹ کر لیا ہے اور شیڈول کے مطابق پہنچوں گا۔'
            : 'Understood! I have noted your message and will adhere to your schedule.';
        final reply = ChatMessage(
          id: 'msg_reply_${DateTime.now().microsecondsSinceEpoch}_${_msgCounter++}',
          conversationId: conversationId,
          text: replyText,
          isMe: false,
          senderId: 'recipient',
          senderName: senderName ?? 'Worker',
          timestamp: DateTime.now(),
        );
        _conversations.putIfAbsent(conversationId, () => []).add(reply);
        _notify(conversationId);
      });
      _pendingTimers.add(timer);
    }

    return msg;
  }

  /// Broadcast stream for a specific conversation.
  /// Automatically emits the current list of messages upon subscription.
  Stream<List<ChatMessage>> watchConversation(String conversationId) {
    final controller = _streamControllers.putIfAbsent(
      conversationId,
      () => StreamController<List<ChatMessage>>.broadcast(),
    );
    Timer.run(() {
      if (!controller.isClosed) {
        controller.add(getMessages(conversationId));
      }
    });
    return controller.stream;
  }

  /// ValueNotifier for fine-grained per-conversation reactive binding.
  ValueNotifier<List<ChatMessage>> getConversationNotifier(
      String conversationId) {
    return _notifiers.putIfAbsent(
      conversationId,
      () => ValueNotifier<List<ChatMessage>>(getMessages(conversationId)),
    );
  }

  void _notify(String conversationId) {
    final current = getMessages(conversationId);
    if (_notifiers.containsKey(conversationId)) {
      _notifiers[conversationId]!.value = current;
    }
    if (_streamControllers.containsKey(conversationId) &&
        !_streamControllers[conversationId]!.isClosed) {
      _streamControllers[conversationId]!.add(current);
    }
    notifyListeners();
  }

  /// Clears runtime session data on logout without detaching client.
  void clearSession() {
    unawaited(stopRealtimeSync());
    _conversations.clear();
    _inboxThreads = [];
    _profileCache.clear();
    _activeConversationId = null;
    lastSendError = null;
    for (final notifier in _notifiers.values) {
      notifier.value = const [];
    }
    for (final controller in _streamControllers.values) {
      if (!controller.isClosed) {
        controller.add(const []);
      }
    }
    notifyListeners();
  }

  /// Reset repository state (for unit testing isolation).
  @visibleForTesting
  void reset() {
    for (final t in _pendingTimers) {
      t.cancel();
    }
    _pendingTimers.clear();
    _customClient = null;
    _realtimeChannel = null;
    _realtimeUserId = null;
    _activeConversationId = null;
    _conversations.clear();
    _inboxThreads = [];
    _profileCache.clear();
    lastSendError = null;
    for (final notifier in _notifiers.values) {
      notifier.value = const [];
    }
    for (final controller in _streamControllers.values) {
      if (!controller.isClosed) {
        controller.add(const []);
      }
    }
    notifyListeners();
  }

  @visibleForTesting
  static void resetInstance() {
    _instance.reset();
  }
}
