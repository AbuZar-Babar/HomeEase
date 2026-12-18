import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/localization_service.dart';
import '../theme/home_ease_theme.dart';
import '../widgets/home_ease_widgets.dart';
import '../theme/home_ease_icons.dart';
import '../widgets/flow_widgets.dart';
import '../widgets/home_mascot.dart';
import '../widgets/ui_kit.dart';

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
    final accentColor =
        rejected ? HomeEaseTheme.statusConflict : HomeEaseTheme.statusPending;
    final iconData =
        rejected ? HomeEaseIcons.cancel : HomeEaseIcons.hourglassTop;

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

    Widget infoRow(IconData icon, String text) => Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Row(
            children: [
              Icon(icon, size: 17, color: HomeEaseTheme.onDarkMuted),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  text,
                  style: const TextStyle(
                      fontSize: 13,
                      color: HomeEaseTheme.onDarkMuted,
                      fontWeight: FontWeight.w500),
                ),
              ),
            ],
          ),
        );

    return Directionality(
      textDirection: LocalizationService.direction,
      child: Scaffold(
        backgroundColor: HomeEaseTheme.background,
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    PageHeader.root(caption: isUrdu ? 'ورکر' : 'Worker'),
                    const SizedBox(height: 20),
                    // Illustration: the mascot on a tinted disc with a status badge.
                    Center(
                      child: SizedBox(
                        width: 168,
                        height: 168,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            Container(
                              decoration: BoxDecoration(
                                color: accentColor.withValues(alpha: 0.12),
                                shape: BoxShape.circle,
                              ),
                            ),
                            HomeMascot.kind(MascotKind.cleaning,
                                size: 128, idle: false),
                            PositionedDirectional(
                              end: 8,
                              bottom: 8,
                              child: Container(
                                width: 44,
                                height: 44,
                                decoration: BoxDecoration(
                                  color: accentColor,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                      color: HomeEaseTheme.background,
                                      width: 3),
                                ),
                                child: Icon(iconData,
                                    size: 22,
                                    color: HomeEaseTheme.ink,
                                    fill: 1),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      titleText,
                      textAlign: TextAlign.center,
                      style: HomeEaseTheme.serif(
                          size: 26, weight: FontWeight.w600),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      bodyText,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                          fontSize: 14,
                          height: 1.5,
                          color: HomeEaseTheme.onDarkMuted),
                    ),
                    const SizedBox(height: 22),
                    if (!rejected) ...[
                      StatusTimeline(
                        steps: isUrdu
                            ? const ['جمع شدہ', 'زیرِ جائزہ', 'منظور']
                            : const ['Submitted', 'In review', 'Approved'],
                        current: 1,
                        color: HomeEaseTheme.statusPending,
                      ),
                      const SizedBox(height: 22),
                    ],
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: HomeEaseTheme.surface,
                        borderRadius:
                            BorderRadius.circular(HomeEaseTheme.radiusCard),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            (widget.workerName != null &&
                                    widget.workerName!.isNotEmpty)
                                ? widget.workerName!
                                : (isUrdu ? 'آپ کی پروفائل' : 'Your profile'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: HomeEaseTheme.onDark),
                          ),
                          const SizedBox(height: 8),
                          StatusPill(
                            label: rejected
                                ? (isUrdu
                                    ? 'حیثیت: مسترد شدہ'
                                    : 'Status: Rejected')
                                : (isUrdu
                                    ? 'حیثیت: زیرِ جائزہ'
                                    : 'Status: Pending Admin Review'),
                            color: accentColor,
                            icon: rejected
                                ? HomeEaseIcons.gppBad
                                : HomeEaseIcons.verifiedUser,
                            dense: true,
                          ),
                          if (widget.cnic != null && widget.cnic!.isNotEmpty)
                            infoRow(
                                HomeEaseIcons.badge, 'CNIC: ${widget.cnic}'),
                          if (widget.location != null &&
                              widget.location!.isNotEmpty)
                            infoRow(HomeEaseIcons.locationOn,
                                'Location: ${widget.location}'),
                          if (rejected &&
                              widget.rejectionReason != null &&
                              widget.rejectionReason!.trim().isNotEmpty) ...[
                            const SizedBox(height: 12),
                            InfoBanner(
                              icon: HomeEaseIcons.info,
                              color: HomeEaseTheme.statusConflict,
                              message:
                                  '${isUrdu ? "وجہ:" : "Admin Note:"} ${widget.rejectionReason!.trim()}',
                            ),
                          ],
                          if (widget.cnicDocUrl != null &&
                              widget.cnicDocUrl!.startsWith('http')) ...[
                            const SizedBox(height: 12),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(
                                  HomeEaseTheme.radiusTile),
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
                    const SizedBox(height: 24),
                    HomeEaseButton(
                      label: _isChecking
                          ? (isUrdu ? 'جانچ جاری ہے...' : 'Checking Status...')
                          : (isUrdu
                              ? 'منظوری کی حیثیت چیک کریں'
                              : 'Check Approval Status'),
                      icon: HomeEaseIcons.refresh,
                      onPressed: _isChecking ? null : _handleCheckStatus,
                    ),
                    const SizedBox(height: 10),
                    HomeEaseButton(
                      label: isUrdu ? 'لاگ آؤٹ' : 'Sign Out',
                      icon: HomeEaseIcons.logout,
                      isPrimary: false,
                      onPressed: widget.onLogout,
                    ),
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
