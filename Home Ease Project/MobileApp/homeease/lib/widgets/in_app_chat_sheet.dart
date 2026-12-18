import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../models/chat_message.dart';
import '../services/chat_repository.dart';
import '../services/hardware_interoperability.dart';
import '../services/localization_service.dart';
import '../services/supabase_auth_service.dart';
import '../theme/home_ease_theme.dart';
import 'animated_scale_button.dart';
import '../theme/home_ease_icons.dart';

/// Interactive Serene Hearth In-App Messaging Sheet
/// Supports canonical 1-on-1 Supabase Realtime threads, photo attachments,
/// read receipts, and counterparty phone dialing.
class InAppChatSheet extends StatefulWidget {
  const InAppChatSheet({
    super.key,
    this.conversationId,
    this.recipientId,
    this.bookingId,
    required this.recipientName,
    required this.recipientRole,
    this.recipientPhone,
    this.serviceContext,
    this.onCallPressed,
  });

  final String? conversationId;
  final String? recipientId;
  final String? bookingId;
  final String recipientName;
  final String recipientRole;
  final String? recipientPhone;
  final String? serviceContext;
  final VoidCallback? onCallPressed;

  static void show(
    BuildContext context, {
    String? conversationId,
    String? recipientId,
    String? bookingId,
    required String recipientName,
    required String recipientRole,
    String? recipientPhone,
    String? serviceContext,
    VoidCallback? onCallPressed,
  }) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => InAppChatSheet(
        conversationId: conversationId,
        recipientId: recipientId,
        bookingId: bookingId,
        recipientName: recipientName,
        recipientRole: recipientRole,
        recipientPhone: recipientPhone,
        serviceContext: serviceContext,
        onCallPressed: onCallPressed,
      ),
    );
  }

  @override
  State<InAppChatSheet> createState() => _InAppChatSheetState();
}

class _InAppChatSheetState extends State<InAppChatSheet> {
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final ChatRepository _chatRepo = ChatRepository.instance;

  late String _convId;
  List<ChatMessage> _messages = [];
  String? _resolvedName;
  String? _resolvedRole;
  String? _resolvedPhone;
  bool _isUploadingPhoto = false;

  String? get _currentUserId {
    if (_chatRepo.client == null) return null;
    return SupabaseAuthService().currentUser?.id ??
        _chatRepo.client?.auth.currentUser?.id;
  }

  @override
  void initState() {
    super.initState();
    _resolvedName = widget.recipientName;
    _resolvedRole = widget.recipientRole;
    _resolvedPhone = widget.recipientPhone;

    final currentUid = _currentUserId;
    _convId = ChatRepository.buildConversationId(
      conversationId: widget.conversationId,
      currentUserId: currentUid,
      recipientId: widget.recipientId,
      recipientName: widget.recipientName,
    );
    _chatRepo.setActiveConversation(_convId);
    if (_chatRepo.client != null &&
        currentUid != null &&
        currentUid.isNotEmpty) {
      unawaited(_chatRepo.startRealtimeSync(currentUid));
    }
    _chatRepo.initConversation(
      conversationId: _convId,
      recipientName: widget.recipientName,
      recipientRole: widget.recipientRole,
      serviceContext: widget.serviceContext,
      isUrdu: LocalizationService.isUrdu,
    );
    _messages = _chatRepo.getMessages(_convId);
    _chatRepo.addListener(_onChatRepoChanged);
    _loadCounterpartyDetailsIfNeeded();
  }

  Future<void> _loadCounterpartyDetailsIfNeeded() async {
    final targetId = widget.recipientId;
    if (_chatRepo.client == null ||
        targetId == null ||
        targetId.trim().isEmpty) {
      return;
    }
    final profile = await _chatRepo.fetchCounterpartyProfile(targetId);
    if (!mounted || profile == null) return;
    setState(() {
      if (_resolvedName == null ||
          _resolvedName!.trim().isEmpty ||
          _resolvedName == 'Household Employer' ||
          _resolvedName == 'HomeEase User') {
        _resolvedName = profile.name;
      }
      if (_resolvedPhone == null || _resolvedPhone!.trim().isEmpty) {
        _resolvedPhone = profile.phone;
      }
      if ((_resolvedRole ?? '').trim().isEmpty || _resolvedRole == 'User') {
        _resolvedRole = profile.role;
      }
    });
  }

  void _onChatRepoChanged() {
    if (mounted) {
      setState(() {
        _messages = _chatRepo.getMessages(_convId);
      });
      _scrollToBottom();
    }
  }

  @override
  void dispose() {
    _chatRepo.setActiveConversation(null);
    _chatRepo.removeListener(_onChatRepoChanged);
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _sendMessage([String? quickText, String? attachmentUrl]) {
    final text = quickText ?? _messageController.text.trim();
    if (text.isEmpty && (attachmentUrl == null || attachmentUrl.isEmpty)) return;

    HapticFeedback.lightImpact();
    if (quickText == null) {
      _messageController.clear();
    }

    final currentUser =
        _chatRepo.client != null ? SupabaseAuthService().currentUser : null;

    _chatRepo.sendMessage(
      conversationId: _convId,
      text: text,
      isMe: true,
      senderId: _currentUserId,
      senderName: currentUser?.fullName,
      senderRole: currentUser?.role,
      recipientId: widget.recipientId,
      bookingId: widget.bookingId,
      attachmentUrl: attachmentUrl,
      autoReply: _chatRepo.client == null,
      isUrdu: LocalizationService.isUrdu,
    );
    _scrollToBottom();
  }

  void _showPhotoPicker() {
    HapticFeedback.lightImpact();
    final isUrdu = LocalizationService.isUrdu;
    showModalBottomSheet(
      context: context,
      backgroundColor: HomeEaseTheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(HomeEaseTheme.radiusCard)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                isUrdu ? 'تصویر بھیجیں' : 'Share Photo in Chat',
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                  color: HomeEaseTheme.textPrimary,
                ),
              ),
              const SizedBox(height: 14),
              ListTile(
                leading: Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: HomeEaseTheme.brand.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(HomeEaseTheme.radiusSmall),
                  ),
                  child: const Icon(HomeEaseIcons.cameraAlt,
                      color: HomeEaseTheme.brand),
                ),
                title: Text(
                  isUrdu ? 'کیمرے سے تصویر لیں' : 'Take Photo (Camera)',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickAndSendPhoto(ImageSource.camera);
                },
              ),
              const Divider(height: 10),
              ListTile(
                leading: Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: HomeEaseTheme.mintSoft,
                    borderRadius: BorderRadius.circular(HomeEaseTheme.radiusSmall),
                  ),
                  child: const Icon(HomeEaseIcons.photoLibrary,
                      color: HomeEaseTheme.brand),
                ),
                title: Text(
                  isUrdu ? 'گیلری سے منتخب کریں' : 'Choose from Gallery',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickAndSendPhoto(ImageSource.gallery);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _pickAndSendPhoto(ImageSource source) async {
    final picked =
        await HardwareInteroperability.pickImageWithBytes(source: source);
    if (picked == null || !mounted) return;

    setState(() => _isUploadingPhoto = true);
    try {
      final uploaded = await HardwareInteroperability.uploadPhotoToStorage(
        filePath: picked.path,
        bucket: 'chat-attachments',
        bytes: picked.bytes,
        strictRemote: true,
        customClient: _chatRepo.client,
      );
      if (!mounted) return;
      if (uploaded.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(LocalizationService.isUrdu
                ? 'تصویر اپ لوڈ نہیں ہو سکی۔ براہ کرم دوبارہ کوشش کریں۔'
                : 'Photo upload failed. Please check your connection and try again.'),
            backgroundColor: HomeEaseTheme.statusConflict,
          ),
        );
        return;
      }
      final caption = _messageController.text.trim();
      _messageController.clear();
      _sendMessage(caption, uploaded);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Photo upload error: $e'),
            backgroundColor: HomeEaseTheme.statusConflict,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isUploadingPhoto = false);
    }
  }

  void _handleCallTap() {
    if (widget.onCallPressed != null) {
      widget.onCallPressed!();
      return;
    }
    final phone = (_resolvedPhone ?? '').trim();
    if (phone.isNotEmpty) {
      HardwareInteroperability.dialPhone(phone);
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(LocalizationService.isUrdu
            ? 'اس صارف کا فون نمبر دستیاب نہیں ہے۔'
            : 'Phone number is not available for this user.'),
      ),
    );
  }

  void _showFullPhotoDialog(String url) {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.black,
        insetPadding: const EdgeInsets.all(16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(HomeEaseTheme.radiusTile)),
        child: Stack(
          children: [
            InteractiveViewer(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(HomeEaseTheme.radiusTile),
                child: _buildAttachmentImage(url, fit: BoxFit.contain),
              ),
            ),
            Positioned(
              top: 8,
              right: 8,
              child: IconButton(
                style: IconButton.styleFrom(backgroundColor: Colors.black54),
                icon: const Icon(HomeEaseIcons.close, color: Colors.white),
                onPressed: () => Navigator.pop(ctx),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAttachmentImage(String path, {BoxFit fit = BoxFit.cover}) {
    if (kIsWeb || path.startsWith('http://') || path.startsWith('https://')) {
      return Image.network(
        path,
        fit: fit,
        loadingBuilder: (context, child, progress) {
          if (progress == null) return child;
          return const SizedBox(
            height: 150,
            child: Center(
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: HomeEaseTheme.brand,
              ),
            ),
          );
        },
        errorBuilder: (_, __, ___) => const SizedBox(
          height: 120,
          child: Center(
            child: Icon(HomeEaseIcons.brokenImage,
                color: HomeEaseTheme.muted, size: 32),
          ),
        ),
      );
    }
    final file = File(path);
    if (file.existsSync()) {
      return Image.file(
        file,
        fit: fit,
        errorBuilder: (_, __, ___) => const SizedBox(
          height: 120,
          child: Center(
            child: Icon(HomeEaseIcons.brokenImage,
                color: HomeEaseTheme.muted, size: 32),
          ),
        ),
      );
    }
    return const SizedBox(
      height: 120,
      child: Center(
        child: Icon(HomeEaseIcons.image, color: HomeEaseTheme.muted, size: 32),
      ),
    );
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent + 60,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOutCubic,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final isUrdu = LocalizationService.isUrdu;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final screenHeight = MediaQuery.of(context).size.height;
    final displayName = _resolvedName ?? widget.recipientName;
    final displayRole = _resolvedRole ?? widget.recipientRole;

    final quickReplies = [
      isUrdu ? 'میں گھر پر موجود ہوں' : 'I am at home',
      isUrdu ? 'کتنی دیر میں پہنچیں گے؟' : 'When will you arrive?',
      isUrdu ? 'براہ کرم کال کریں' : 'Please call me',
    ];

    return Directionality(
      textDirection: LocalizationService.direction,
      child: Container(
        height: screenHeight * 0.85,
        decoration: const BoxDecoration(
          color: HomeEaseTheme.background,
          borderRadius: BorderRadius.vertical(top: Radius.circular(HomeEaseTheme.radiusSheet)),
        ),
        child: Column(
          children: [
            // Drag handle
            Center(
              child: Container(
                margin: const EdgeInsets.only(top: 12, bottom: 8),
                width: 44,
                height: 4,
                decoration: BoxDecoration(
                  color: HomeEaseTheme.hairline,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),

            // Header Bar
            Container(
              padding: const EdgeInsets.fromLTRB(18, 6, 16, 14),
              decoration: BoxDecoration(
                color: HomeEaseTheme.surface,
                border: Border(
                  bottom: BorderSide(
                      color: HomeEaseTheme.outline.withValues(alpha: 0.6)),
                ),
              ),
              child: Row(
                children: [
                  Stack(
                    children: [
                      CircleAvatar(
                        radius: 22,
                        backgroundColor: HomeEaseTheme.mintSoft,
                        child: Text(
                          displayName.isNotEmpty
                              ? displayName[0].toUpperCase()
                              : 'W',
                          style: const TextStyle(
                            color: HomeEaseTheme.textPrimary,
                            fontWeight: FontWeight.w800,
                            fontSize: 18,
                          ),
                        ),
                      ),
                      Positioned(
                        bottom: 0,
                        right: 0,
                        child: Container(
                          width: 12,
                          height: 12,
                          decoration: BoxDecoration(
                            color: HomeEaseTheme.statusVerified,
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 2),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                displayName,
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                  color: HomeEaseTheme.textPrimary,
                                  letterSpacing: -0.2,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 4),
                            const Icon(HomeEaseIcons.verified,
                                color: HomeEaseTheme.statusVerified, size: 15),
                          ],
                        ),
                        const SizedBox(height: 1),
                        Text(
                          '$displayRole • Abbottabad',
                          style: const TextStyle(
                              fontSize: 12, color: HomeEaseTheme.muted),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    constraints:
                        const BoxConstraints(minWidth: 48, minHeight: 48),
                    icon: const Icon(HomeEaseIcons.phone,
                        color: HomeEaseTheme.brand),
                    onPressed: _handleCallTap,
                    tooltip: LocalizationService.tr('callWorker'),
                  ),
                  IconButton(
                    constraints:
                        const BoxConstraints(minWidth: 48, minHeight: 48),
                    icon: const Icon(HomeEaseIcons.close,
                        color: HomeEaseTheme.muted),
                    onPressed: () => Navigator.pop(context),
                    tooltip: LocalizationService.tr('close'),
                  ),
                ],
              ),
            ),

            if (_isUploadingPhoto)
              Container(
                width: double.infinity,
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                color: HomeEaseTheme.mintSoft,
                child: Row(
                  children: [
                    const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: HomeEaseTheme.brand,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      isUrdu
                          ? 'تصویر اپ لوڈ ہو رہی ہے...'
                          : 'Uploading photo...',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: HomeEaseTheme.brand,
                      ),
                    ),
                  ],
                ),
              ),

            // Messages View
            Expanded(
              child: _messages.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          isUrdu
                              ? 'گفتگو شروع کرنے کے لیے نیچے پیغام لکھیں'
                              : 'Send a message below to start the conversation.',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: HomeEaseTheme.muted,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    )
                  : ListView.builder(
                      controller: _scrollController,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 16),
                      itemCount: _messages.length,
                      itemBuilder: (context, index) {
                        final msg = _messages[index];
                        return _buildMessageBubble(msg);
                      },
                    ),
            ),

            // Quick Action Chips
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              height: 52,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: quickReplies.length,
                separatorBuilder: (context, index) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  final reply = quickReplies[index];
                  return ActionChip(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    label: Text(
                      reply,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: HomeEaseTheme.brand,
                      ),
                    ),
                    backgroundColor: HomeEaseTheme.mintSoft,
                    side: BorderSide.none,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(HomeEaseTheme.radiusTile)),
                    onPressed: () => _sendMessage(reply),
                  );
                },
              ),
            ),

            // Input Bar with Safe Keyboard Padding
            Container(
              padding: EdgeInsets.fromLTRB(14, 8, 14, 12 + bottomInset),
              decoration: BoxDecoration(
                color: HomeEaseTheme.surface,
                border: Border(
                  top: BorderSide(
                      color: HomeEaseTheme.outline.withValues(alpha: 0.6)),
                ),
              ),
              child: SafeArea(
                top: false,
                child: Row(
                  children: [
                    Container(
                      decoration: const BoxDecoration(
                        color: HomeEaseTheme.card,
                        shape: BoxShape.circle,
                      ),
                      child: IconButton(
                        key: const Key('chat_attach_photo_button'),
                        constraints:
                            const BoxConstraints(minWidth: 48, minHeight: 48),
                        icon: const Icon(HomeEaseIcons.addPhotoAlternate,
                            color: HomeEaseTheme.brand, size: 22),
                        tooltip: isUrdu ? 'تصویر بھیجیں' : 'Attach Photo',
                        onPressed: _isUploadingPhoto ? null : _showPhotoPicker,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        decoration: BoxDecoration(
                          color: HomeEaseTheme.surfaceHigh,
                          borderRadius: BorderRadius.circular(HomeEaseTheme.radiusCard),
                        ),
                        child: TextField(
                          controller: _messageController,
                          onSubmitted: (_) => _sendMessage(),
                          decoration: InputDecoration(
                            hintText: LocalizationService.tr('typeMessage'),
                            hintStyle: const TextStyle(
                                fontSize: 13.5, color: HomeEaseTheme.muted),
                            border: InputBorder.none,
                            isDense: true,
                            contentPadding:
                                const EdgeInsets.symmetric(vertical: 12),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    AnimatedScaleTap(
                      onTap: () => _sendMessage(),
                      child: Container(
                        width: 48,
                        height: 48,
                        decoration: const BoxDecoration(
                          color: HomeEaseTheme.brand,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(HomeEaseIcons.send,
                            color: Colors.white, size: 20),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMessageBubble(ChatMessage msg) {
    final hasAttachment = (msg.attachmentUrl ?? '').trim().isNotEmpty;

    if (msg.isMe) {
      return Align(
        alignment: Alignment.centerRight,
        child: Container(
          margin: const EdgeInsets.only(bottom: 12, left: 50),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: HomeEaseTheme.brand,
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(HomeEaseTheme.radiusTile),
              topRight: Radius.circular(HomeEaseTheme.radiusTile),
              bottomLeft: Radius.circular(HomeEaseTheme.radiusTile),
              bottomRight: Radius.circular(4),
            ),
            boxShadow: [
              BoxShadow(
                color: HomeEaseTheme.brand.withValues(alpha: 0.2),
                blurRadius: 8,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (hasAttachment) ...[
                GestureDetector(
                  onTap: () => _showFullPhotoDialog(msg.attachmentUrl!),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(HomeEaseTheme.radiusSmall),
                    child: ConstrainedBox(
                      constraints:
                          const BoxConstraints(maxWidth: 220, maxHeight: 190),
                      child: _buildAttachmentImage(msg.attachmentUrl!),
                    ),
                  ),
                ),
                if (msg.text.isNotEmpty) const SizedBox(height: 8),
              ],
              if (msg.text.isNotEmpty)
                Text(
                  msg.text,
                  style: const TextStyle(
                      color: Colors.white, fontSize: 13.5, height: 1.3),
                ),
              const SizedBox(height: 3),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    msg.time,
                    style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.7),
                        fontSize: 10),
                  ),
                  const SizedBox(width: 4),
                  Icon(
                    msg.isRead ? HomeEaseIcons.doneAll : HomeEaseIcons.done,
                    color: msg.isRead
                        ? const Color(0xFF99F6E4)
                        : Colors.white.withValues(alpha: 0.7),
                    size: 14,
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    } else {
      return Align(
        alignment: Alignment.centerLeft,
        child: Container(
          margin: const EdgeInsets.only(bottom: 12, right: 50),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: HomeEaseTheme.surface,
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(HomeEaseTheme.radiusTile),
              topRight: Radius.circular(HomeEaseTheme.radiusTile),
              bottomRight: Radius.circular(HomeEaseTheme.radiusTile),
              bottomLeft: Radius.circular(4),
            ),
            border:
                Border.all(color: HomeEaseTheme.outline.withValues(alpha: 0.6)),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF0F172A).withValues(alpha: 0.04),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (hasAttachment) ...[
                GestureDetector(
                  onTap: () => _showFullPhotoDialog(msg.attachmentUrl!),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(HomeEaseTheme.radiusSmall),
                    child: ConstrainedBox(
                      constraints:
                          const BoxConstraints(maxWidth: 220, maxHeight: 190),
                      child: _buildAttachmentImage(msg.attachmentUrl!),
                    ),
                  ),
                ),
                if (msg.text.isNotEmpty) const SizedBox(height: 8),
              ],
              if (msg.text.isNotEmpty)
                Text(
                  msg.text,
                  style: const TextStyle(
                      color: HomeEaseTheme.textPrimary,
                      fontSize: 13.5,
                      height: 1.3),
                ),
              const SizedBox(height: 3),
              Text(
                msg.time,
                style:
                    const TextStyle(color: HomeEaseTheme.muted, fontSize: 10),
              ),
            ],
          ),
        ),
      );
    }
  }
}
