import 'package:flutter/material.dart';
import '../services/hardware_interoperability.dart';
import '../widgets/private_attachment_image.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../services/localization_service.dart';
import '../services/supabase_auth_service.dart';
import '../theme/home_ease_theme.dart';
import '../widgets/animated_scale_button.dart';
import '../widgets/home_ease_widgets.dart';

/// Blocking verification gate shown to workers whose profile is pending admin
/// review or has been rejected. Once an admin approves the worker, tapping
/// [onRefreshStatus] reloads their status and unlocks the Worker Dashboard.
class WorkerVerificationGateScreen extends StatefulWidget {
  const WorkerVerificationGateScreen({
    super.key,
    required this.verificationStatus,
    this.workerName,
    this.cnic,
    this.location,
    this.cnicDocUrl,
    this.rejectionReason,
    required this.onRefreshStatus,
    required this.onLogout,
  });

  final String verificationStatus;
  final String? workerName;
  final String? cnic;
  final String? location;
  final String? cnicDocUrl;
  final String? rejectionReason;
  final Future<void> Function() onRefreshStatus;
  final VoidCallback onLogout;

  @override
  State<WorkerVerificationGateScreen> createState() =>
      _WorkerVerificationGateScreenState();
}

class _WorkerVerificationGateScreenState
    extends State<WorkerVerificationGateScreen> {
  bool _isChecking = false;
  bool _isUploadingPhoto = false;

  Future<void> _attachVerificationPhoto() async {
    if (_isUploadingPhoto) return;
    setState(() => _isUploadingPhoto = true);
    try {
      final photo = await HardwareInteroperability.pickImageWithBytes(
        source: ImageSource.gallery,
      );
      if (photo == null || !mounted) return;
      await SupabaseAuthService().submitVerificationPhoto(
        filePath: photo.path,
        bytes: photo.bytes,
      );
      if (mounted) await widget.onRefreshStatus();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(LocalizationService.isUrdu
              ? 'تصویر اپ لوڈ نہیں ہو سکی۔ دوبارہ کوشش کریں۔'
              : 'Could not attach the photo. Please try again.'),
        ));
      }
    } finally {
      if (mounted) setState(() => _isUploadingPhoto = false);
    }
  }

  bool get _isRejected {
    final s = widget.verificationStatus.toLowerCase();
    return s == 'rejected' || s == 'rejectedverification';
  }

  Future<void> _handleCheckStatus() async {
    if (_isChecking) return;
    HapticFeedback.selectionClick();
    setState(() => _isChecking = true);
    try {
      await widget.onRefreshStatus();
    } finally {
      if (mounted) {
        setState(() => _isChecking = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isUrdu = LocalizationService.isUrdu;
    final rejected = _isRejected;
    final theme = Theme.of(context);
    final accentColor =
        rejected ? HomeEaseTheme.statusConflict : HomeEaseTheme.statusPending;
    final iconData =
        rejected ? Icons.cancel_outlined : Icons.hourglass_top_rounded;

    final titleText = rejected
        ? (isUrdu ? 'تصدیق مسترد کر دی گئی' : 'Verification Rejected')
        : (isUrdu
            ? 'ایڈمن کی منظوری کا انتظار ہے'
            : 'Waiting for Admin Approval');

    final bodyText = rejected
        ? (isUrdu
            ? 'ایڈمن نے آپ کے شناختی کوائف کی تصدیق مسترد کر دی ہے۔ براہ کرم درست معلومات کے ساتھ دوبارہ رابطہ کریں۔'
            : 'An administrator rejected your verification credentials. Your worker dashboard is locked until your account is approved.')
        : (isUrdu
            ? 'آپ کا اکاؤنٹ اور نادرا شناختی کارڈ ایڈمن کے جائزے کے لیے بھیج دیا گیا ہے۔ منظوری ملتے ہی آپ کا ورکر ڈیش بورڈ کھل جائے گا۔'
            : 'Your profile and NADRA CNIC have been submitted for admin review. Once approved by an administrator, your Worker Dashboard will open automatically.');

    return Directionality(
      textDirection: LocalizationService.direction,
      child: Scaffold(
        backgroundColor: HomeEaseTheme.background,
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 88,
                      height: 88,
                      decoration: BoxDecoration(
                        color: accentColor.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(
                          color: accentColor.withValues(alpha: 0.35),
                          width: 2,
                        ),
                      ),
                      child: Icon(iconData, size: 42, color: accentColor),
                    ),
                    const SizedBox(height: 24),
                    Semantics(
                      header: true,
                      child: Text(
                        titleText,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.headlineMedium,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      bodyText,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 14,
                        height: 1.5,
                        color: HomeEaseTheme.muted,
                      ),
                    ),
                    const SizedBox(height: 24),
                    AnimatedPrimaryButton(
                      label: _isChecking
                          ? (isUrdu ? 'جانچ جاری ہے...' : 'Checking Status...')
                          : (isUrdu
                              ? 'منظوری کی حیثیت چیک کریں'
                              : 'Check Approval Status'),
                      isLoading: _isChecking,
                      onPressed: _handleCheckStatus,
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: OutlinedButton.icon(
                        onPressed: widget.onLogout,
                        icon: const Icon(Icons.logout_rounded, size: 18),
                        label: Text(
                          isUrdu ? 'لاگ آؤٹ' : 'Sign Out',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: HomeEaseTheme.textPrimary,
                          side: const BorderSide(color: HomeEaseTheme.outline),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                    HomeEaseCard(
                      color: theme.colorScheme.surfaceContainer,
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (widget.workerName != null &&
                              widget.workerName!.isNotEmpty) ...[
                            Text(
                              widget.workerName!,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: HomeEaseTheme.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 6),
                          ],
                          Row(
                            children: [
                              Icon(
                                rejected
                                    ? Icons.gpp_bad_rounded
                                    : Icons.verified_user_outlined,
                                size: 18,
                                color: accentColor,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  rejected
                                      ? (isUrdu
                                          ? 'حیثیت: مسترد شدہ'
                                          : 'Status: Rejected')
                                      : (isUrdu
                                          ? 'حیثیت: زیرِ جائزہ'
                                          : 'Status: Pending Admin Review'),
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: accentColor,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (widget.cnic != null &&
                              widget.cnic!.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            Text(
                              'CNIC: ${widget.cnic}',
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: HomeEaseTheme.muted,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                          if (widget.location != null &&
                              widget.location!.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Text(
                              'Location: ${widget.location}',
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: HomeEaseTheme.muted,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                          if (rejected &&
                              widget.rejectionReason != null &&
                              widget.rejectionReason!.trim().isNotEmpty) ...[
                            const SizedBox(height: 10),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: HomeEaseTheme.statusConflict
                                    .withValues(alpha: 0.08),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: HomeEaseTheme.statusConflict
                                      .withValues(alpha: 0.25),
                                ),
                              ),
                              child: Text(
                                '${isUrdu ? "وجہ:" : "Admin Note:"} ${widget.rejectionReason!.trim()}',
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  color: HomeEaseTheme.statusConflict,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                          if (widget.cnicDocUrl != null &&
                              HardwareInteroperability.isPrivatePhoto(
                                  widget.cnicDocUrl!)) ...[
                            const SizedBox(height: 12),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: PrivateAttachmentImage(
                                reference: widget.cnicDocUrl!,
                                height: 120,
                                width: double.infinity,
                                placeholder:
                                    const Icon(Icons.broken_image_outlined),
                              ),
                            ),
                          ] else if (widget.cnicDocUrl != null &&
                              widget.cnicDocUrl!.startsWith('http')) ...[
                            const SizedBox(height: 12),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: Image.network(
                                widget.cnicDocUrl!,
                                height: 120,
                                width: double.infinity,
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) =>
                                    const SizedBox.shrink(),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    if ((widget.cnicDocUrl?.isEmpty ?? true) &&
                        SupabaseAuthService().currentSession != null) ...[
                      const SizedBox(height: 24),
                      AnimatedPrimaryButton(
                        label: isUrdu
                            ? 'شناختی کارڈ کی تصویر لگائیں'
                            : 'Attach CNIC photo',
                        isLoading: _isUploadingPhoto,
                        onPressed: _attachVerificationPhoto,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
