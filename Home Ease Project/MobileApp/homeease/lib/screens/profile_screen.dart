import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../services/hardware_interoperability.dart';
import '../services/localization_service.dart';
import '../services/supabase_auth_service.dart';
import '../theme/home_ease_theme.dart';
import '../widgets/app_scaffold.dart';
import '../widgets/home_ease_widgets.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({
    super.key,
    required this.userRole,
    required this.onLogout,
    required this.onLanguageChanged,
    this.totalBookings = 0,
    this.totalPostedGigs = 0,
    this.primaryLocality,
    this.bottomNavigationBar,
    this.onOpenNotifications,
    this.unreadNotificationsCount,
    this.onBack,
    this.onProfileUpdated,
  });

  final String userRole;
  final VoidCallback onLogout;
  final VoidCallback onLanguageChanged;
  final int totalBookings;
  final int totalPostedGigs;
  final String? primaryLocality;
  final Widget? bottomNavigationBar;
  final VoidCallback? onOpenNotifications;
  final int? unreadNotificationsCount;
  final VoidCallback? onBack;
  final VoidCallback? onProfileUpdated;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  bool _isUploadingPhoto = false;
  Uint8List? _localPreviewBytes;
  String? _localPreviewPath;

  Future<void> _pickAndUploadPhoto(ImageSource source) async {
    HapticFeedback.selectionClick();
    final picked =
        await HardwareInteroperability.pickImageWithBytes(source: source);
    if (picked == null || !mounted) return;

    setState(() {
      _localPreviewBytes = picked.bytes;
      _localPreviewPath = picked.path;
      _isUploadingPhoto = true;
    });

    try {
      await SupabaseAuthService().updateProfilePhoto(
        filePath: picked.path,
        bytes: picked.bytes,
      );
      if (!mounted) return;
      setState(() {
        _isUploadingPhoto = false;
        _localPreviewBytes = null;
        _localPreviewPath = null;
      });
      widget.onProfileUpdated?.call();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            LocalizationService.isUrdu
                ? 'پروفائل تصویر کامیابی سے اپ ڈیٹ ہو گئی!'
                : 'Profile photo updated successfully!',
          ),
          backgroundColor: HomeEaseTheme.statusVerified,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isUploadingPhoto = false;
        _localPreviewBytes = null;
        _localPreviewPath = null;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            LocalizationService.isUrdu
                ? 'تصویر اپ لوڈ کرنے میں ناکامی: $e'
                : 'Failed to update profile photo: $e',
          ),
          backgroundColor: HomeEaseTheme.statusConflict,
        ),
      );
    }
  }

  Future<void> _removePhoto() async {
    setState(() => _isUploadingPhoto = true);
    try {
      await SupabaseAuthService().removeProfilePhoto();
      if (!mounted) return;
      setState(() {
        _isUploadingPhoto = false;
        _localPreviewBytes = null;
        _localPreviewPath = null;
      });
      widget.onProfileUpdated?.call();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            LocalizationService.isUrdu
                ? 'پروفائل تصویر ہٹا دی گئی۔'
                : 'Profile photo removed.',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isUploadingPhoto = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error removing photo: $e'),
          backgroundColor: HomeEaseTheme.statusConflict,
        ),
      );
    }
  }

  void _showPhotoOptionsSheet(bool hasPhoto) {
    final isUrdu = LocalizationService.isUrdu;
    showModalBottomSheet(
      context: context,
      backgroundColor: HomeEaseTheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                isUrdu ? 'پروفائل تصویر تبدیل کریں' : 'Update Profile Photo',
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: HomeEaseTheme.textPrimary,
                ),
              ),
              const SizedBox(height: 10),
              ListTile(
                leading: const CircleAvatar(
                  backgroundColor: HomeEaseTheme.mintSoft,
                  child: Icon(Icons.camera_alt_rounded,
                      color: HomeEaseTheme.brand),
                ),
                title: Text(
                    isUrdu ? 'کیمرے سے تصویر لیں' : 'Take Photo with Camera'),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickAndUploadPhoto(ImageSource.camera);
                },
              ),
              ListTile(
                leading: const CircleAvatar(
                  backgroundColor: HomeEaseTheme.mintSoft,
                  child: Icon(Icons.photo_library_rounded,
                      color: HomeEaseTheme.brand),
                ),
                title: Text(
                    isUrdu ? 'گیلری سے منتخب کریں' : 'Choose from Gallery'),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickAndUploadPhoto(ImageSource.gallery);
                },
              ),
              if (hasPhoto)
                ListTile(
                  leading: CircleAvatar(
                    backgroundColor:
                        HomeEaseTheme.statusConflict.withValues(alpha: 0.12),
                    child: const Icon(Icons.delete_outline_rounded,
                        color: HomeEaseTheme.statusConflict),
                  ),
                  title: Text(
                    isUrdu ? 'موجودہ تصویر ہٹائیں' : 'Remove Current Photo',
                    style: const TextStyle(
                        color: HomeEaseTheme.statusConflict,
                        fontWeight: FontWeight.w600),
                  ),
                  onTap: () {
                    Navigator.pop(ctx);
                    _removePhoto();
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildProfileAvatar(String userName, String? avatarUrl) {
    Widget avatarContent;
    if (_localPreviewBytes != null && _localPreviewBytes!.isNotEmpty) {
      avatarContent = Image.memory(_localPreviewBytes!,
          width: 68, height: 68, fit: BoxFit.cover);
    } else if (!kIsWeb &&
        _localPreviewPath != null &&
        _localPreviewPath!.isNotEmpty) {
      avatarContent = Image.file(File(_localPreviewPath!),
          width: 68, height: 68, fit: BoxFit.cover);
    } else if (avatarUrl != null &&
        avatarUrl.trim().isNotEmpty &&
        (avatarUrl.startsWith('http://') || avatarUrl.startsWith('https://'))) {
      avatarContent = Image.network(
        avatarUrl.trim(),
        width: 68,
        height: 68,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => _avatarInitial(userName),
      );
    } else if (!kIsWeb &&
        avatarUrl != null &&
        avatarUrl.trim().isNotEmpty &&
        File(avatarUrl).existsSync()) {
      avatarContent =
          Image.file(File(avatarUrl), width: 68, height: 68, fit: BoxFit.cover);
    } else {
      avatarContent = _avatarInitial(userName);
    }

    final hasPhoto = (avatarUrl != null && avatarUrl.trim().isNotEmpty) ||
        _localPreviewBytes != null ||
        _localPreviewPath != null;

    return GestureDetector(
      onTap: _isUploadingPhoto ? null : () => _showPhotoOptionsSheet(hasPhoto),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: 68,
            height: 68,
            decoration: BoxDecoration(
              color: HomeEaseTheme.brand,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: HomeEaseTheme.outline, width: 1.5),
            ),
            clipBehavior: Clip.antiAlias,
            child: _isUploadingPhoto
                ? const Center(
                    child: SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(
                          strokeWidth: 2.5, color: Colors.white),
                    ),
                  )
                : avatarContent,
          ),
          Positioned(
            bottom: -4,
            right: -4,
            child: Container(
              width: 26,
              height: 26,
              decoration: BoxDecoration(
                color: HomeEaseTheme.brand,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 2),
              ),
              child: const Icon(Icons.camera_alt_rounded,
                  size: 13, color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }

  Widget _avatarInitial(String userName) {
    return Container(
      width: 68,
      height: 68,
      color: HomeEaseTheme.brand,
      alignment: Alignment.center,
      child: Text(
        userName.isNotEmpty ? userName[0].toUpperCase() : 'H',
        style: const TextStyle(
          color: Colors.white,
          fontSize: 26,
          fontWeight: FontWeight.w900,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isUrdu = LocalizationService.isUrdu;
    final currentUser = SupabaseAuthService().currentUser;
    final userName =
        currentUser?.fullName ?? (isUrdu ? 'صارف' : 'HomeEase User');
    final userEmail = currentUser?.email ?? 'Not signed in';
    final userPhone = (currentUser?.phone ?? '').trim().isNotEmpty
        ? currentUser!.phone.trim()
        : 'Not provided';
    final avatarUrl = currentUser?.avatarUrl;
    final hasPhoto = (avatarUrl != null && avatarUrl.trim().isNotEmpty);

    final locality = (widget.primaryLocality ?? '').trim().isNotEmpty
        ? widget.primaryLocality!.trim()
        : (isUrdu ? 'علاقہ درج نہیں' : 'Location not set');

    final accountStatus = currentUser?.accountStatus ?? 'Active';
    final String securityStatusText;
    final Color securityStatusColor;
    final IconData securityStatusIcon;
    if (accountStatus.toLowerCase() == 'active' ||
        accountStatus.toLowerCase() == 'verified') {
      securityStatusText =
          isUrdu ? 'اکاؤنٹ تصدیق شدہ • فعال' : 'Verified Account • Active';
      securityStatusColor = HomeEaseTheme.statusVerified;
      securityStatusIcon = Icons.verified_user_outlined;
    } else if (accountStatus.toLowerCase() == 'pendingverification') {
      securityStatusText =
          isUrdu ? 'تصدیق کا عمل جاری ہے' : 'Pending Verification';
      securityStatusColor = HomeEaseTheme.statusPending;
      securityStatusIcon = Icons.pending_actions_outlined;
    } else {
      securityStatusText = isUrdu ? 'غیر تصدیق شدہ' : 'Unverified Profile';
      securityStatusColor = HomeEaseTheme.statusConflict;
      securityStatusIcon = Icons.shield_outlined;
    }

    return Directionality(
      textDirection: LocalizationService.direction,
      child: AppScaffold(
        title: isUrdu ? 'میری پروفائل' : 'My Profile',
        subtitle: isUrdu
            ? 'اکاؤنٹ کی تفصیلات اور سیٹنگز'
            : 'Manage your photo, account, and preferences',
        roleBadge: widget.userRole,
        onBack: widget.onBack,
        onToggleLanguage: () {
          LocalizationService.toggleLanguage();
          widget.onLanguageChanged();
        },
        onOpenNotifications: widget.onOpenNotifications,
        unreadNotificationsCount: widget.unreadNotificationsCount,
        onLogout: widget.onLogout,
        bottomNavigationBar: widget.bottomNavigationBar,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // User Header Card
            HomeEaseCard(
              color: Theme.of(context).colorScheme.surfaceContainerHigh,
              padding: const EdgeInsets.all(20),
              child: Row(
                children: [
                  _buildProfileAvatar(userName, avatarUrl),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          userName,
                          style: const TextStyle(
                            fontSize: 23,
                            fontWeight: FontWeight.w700,
                            color: HomeEaseTheme.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          userEmail,
                          style: const TextStyle(
                            fontSize: 12,
                            color: HomeEaseTheme.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: HomeEaseTheme.accentLight,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                '${widget.userRole} • $locality',
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: HomeEaseTheme.brand,
                                ),
                              ),
                            ),
                            OutlinedButton.icon(
                              onPressed: _isUploadingPhoto
                                  ? null
                                  : () => _showPhotoOptionsSheet(hasPhoto),
                              icon: const Icon(Icons.photo_camera_outlined,
                                  size: 18),
                              label: Text(
                                hasPhoto
                                    ? (isUrdu
                                        ? 'تصویر تبدیل کریں'
                                        : 'Change Photo')
                                    : (isUrdu
                                        ? 'تصویر شامل کریں'
                                        : 'Add Photo'),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Statistics Row
            Row(
              children: [
                Expanded(
                  child: HomeEaseCard(
                    color: HomeEaseTheme.card,
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.assignment_turned_in_rounded,
                            color: HomeEaseTheme.brand, size: 22),
                        const SizedBox(height: 8),
                        Text(
                          '${widget.totalBookings}',
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            color: HomeEaseTheme.textPrimary,
                          ),
                        ),
                        Text(
                          isUrdu ? 'کل بکنگز' : 'Total Bookings',
                          style: const TextStyle(
                              fontSize: 12, color: HomeEaseTheme.textSecondary),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: HomeEaseCard(
                    color: HomeEaseTheme.card,
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.post_add_rounded,
                            color: HomeEaseTheme.brand, size: 22),
                        const SizedBox(height: 8),
                        Text(
                          '${widget.totalPostedGigs}',
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            color: HomeEaseTheme.textPrimary,
                          ),
                        ),
                        Text(
                          isUrdu ? 'پوسٹ کردہ جابز' : 'Posted Gigs',
                          style: const TextStyle(
                              fontSize: 12, color: HomeEaseTheme.textSecondary),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),

            // Personal & Contact Info Card
            HomeEaseCard(
              color: HomeEaseTheme.white,
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SectionLabel(isUrdu ? 'رابطہ اور پتہ' : 'Contact & Address'),
                  const SizedBox(height: 12),
                  _ProfileDetailItem(
                    icon: Icons.phone_outlined,
                    label: isUrdu ? 'فون نمبر' : 'Phone Number',
                    value: userPhone,
                  ),
                  const Divider(height: 20, color: HomeEaseTheme.outline),
                  _ProfileDetailItem(
                    icon: Icons.location_on_outlined,
                    label: isUrdu ? 'بنیادی پتہ' : 'Primary Locality',
                    value: locality,
                  ),
                  const Divider(height: 20, color: HomeEaseTheme.outline),
                  _ProfileDetailItem(
                    icon: securityStatusIcon,
                    label: isUrdu ? 'حفاظتی تصدیق' : 'Security Status',
                    value: securityStatusText,
                    valueColor: securityStatusColor,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Preferences Card
            HomeEaseCard(
              color: HomeEaseTheme.white,
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SectionLabel(isUrdu ? 'ترجیحات' : 'Preferences'),
                  const SizedBox(height: 12),
                  InkWell(
                    onTap: () {
                      HapticFeedback.lightImpact();
                      LocalizationService.toggleLanguage();
                      widget.onLanguageChanged();
                    },
                    borderRadius: BorderRadius.circular(12),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: HomeEaseTheme.card,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(Icons.language_rounded,
                                color: HomeEaseTheme.brand, size: 20),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  isUrdu ? 'ایپ کی زبان' : 'App Language',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14),
                                ),
                                Text(
                                  isUrdu ? 'اردو (فعال)' : 'English (Active)',
                                  style: const TextStyle(
                                      fontSize: 12,
                                      color: HomeEaseTheme.textSecondary),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 5),
                            decoration: BoxDecoration(
                              color: HomeEaseTheme.accentLight,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              isUrdu ? 'English میں بدلیں' : 'Switch to اردو',
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: HomeEaseTheme.brand,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // Logout Button
            HomeEaseButton(
              label: isUrdu ? 'لاگ آؤٹ کریں' : 'Log Out',
              isPrimary: false,
              icon: Icons.logout_rounded,
              onPressed: () {
                showDialog(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: Text(isUrdu ? 'لاگ آؤٹ کی تصدیق' : 'Confirm Logout'),
                    content: Text(
                      isUrdu
                          ? 'کیا آپ واقعی اپنے اکاؤنٹ سے لاگ آؤٹ کرنا چاہتے ہیں؟'
                          : 'Are you sure you want to sign out of HomeEase?',
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: Text(isUrdu ? 'منسوخ' : 'Cancel'),
                      ),
                      FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: HomeEaseTheme.statusConflict,
                        ),
                        onPressed: () {
                          Navigator.pop(ctx);
                          widget.onLogout();
                        },
                        child: Text(isUrdu ? 'لاگ آؤٹ' : 'Log Out'),
                      ),
                    ],
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _ProfileDetailItem extends StatelessWidget {
  const _ProfileDetailItem({
    required this.icon,
    required this.label,
    required this.value,
    this.valueColor,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 20, color: HomeEaseTheme.brand),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label,
                  style: const TextStyle(
                      fontSize: 11, color: HomeEaseTheme.textSecondary)),
              const SizedBox(height: 2),
              Text(
                value,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: valueColor ?? HomeEaseTheme.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
