import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:image_picker/image_picker.dart';

import '../models/worker_profile.dart';
import '../services/hardware_interoperability.dart';
import '../services/localization_service.dart';
import '../theme/home_ease_theme.dart';
import '../widgets/animated_scale_button.dart';
import '../widgets/app_scaffold.dart';
import '../widgets/home_ease_widgets.dart';
import '../theme/home_ease_icons.dart';

class DisputeReportScreen extends StatefulWidget {
  const DisputeReportScreen({
    super.key,
    required this.booking,
    required this.onBack,
    required this.onSubmit,
  });

  final Booking booking;
  final VoidCallback onBack;
  final Function(String category, String desc, String proof) onSubmit;

  @override
  State<DisputeReportScreen> createState() => _DisputeReportScreenState();
}

class _DisputeReportScreenState extends State<DisputeReportScreen> {
  final TextEditingController _descController = TextEditingController();
  int _selectedCategoryIndex = 0;
  String? _evidenceDocumentPath;
  Uint8List? _evidencePreviewBytes;
  bool _isUploadingEvidence = false;
  bool _isSubmitting = false;

  final List<Map<String, dynamic>> _disputeCategories = [
    {
      'title': 'Payment Discrepancy',
      'subtitle': 'Demanded additional cash or rate disagreement',
      'icon': HomeEaseIcons.payments,
      'color': HomeEaseTheme.brand,
    },
    {
      'title': 'Incomplete / Substandard Work',
      'subtitle': 'Agreed tasks were skipped or left incomplete',
      'icon': HomeEaseIcons.cleaningServices,
      'color': HomeEaseTheme.statusPending,
    },
    {
      'title': 'Unprofessional Behavior / Late',
      'subtitle': 'Significant unannounced delay or misconduct',
      'icon': HomeEaseIcons.personOff,
      'color': Colors.deepOrange,
    },
    {
      'title': 'Property Damage / Urgent Safety',
      'subtitle': 'High priority immediate admin intervention',
      'icon': HomeEaseIcons.shield,
      'color': HomeEaseTheme.statusConflict,
    },
  ];

  @override
  void dispose() {
    _descController.dispose();
    super.dispose();
  }

  void _attachEvidence() {
    _showPhotoSourceDialog();
  }

  void _showPhotoSourceDialog() {
    HapticFeedback.lightImpact();
    final isUrdu = LocalizationService.isUrdu;
    showModalBottomSheet(
      context: context,
      backgroundColor: HomeEaseTheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(HomeEaseTheme.radiusSheet)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                isUrdu ? 'شواہد کی تصویر منسلک کریں' : 'Attach Evidence Photo',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: HomeEaseTheme.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                isUrdu
                    ? 'براہ کرم تنازعہ کے شواہد کی تصویر لیں یا گیلری سے منتخب کریں'
                    : 'Capture dispute evidence or select receipts/photos from gallery',
                style: const TextStyle(fontSize: 12, color: HomeEaseTheme.textSecondary),
              ),
              const SizedBox(height: 18),
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                leading: Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: HomeEaseTheme.brand.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(HomeEaseTheme.radiusSmall),
                  ),
                  child: const Icon(HomeEaseIcons.cameraAlt, color: HomeEaseTheme.brand),
                ),
                title: Text(
                  isUrdu ? 'کیمرے سے تصویر لیں' : 'Take Photo (Camera)',
                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                ),
                subtitle: Text(
                  isUrdu ? 'کیمرہ استعمال کریں' : 'Use camera to capture damage/issue',
                  style: const TextStyle(fontSize: 11, color: HomeEaseTheme.textSecondary),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickAndUploadEvidence(ImageSource.camera);
                },
              ),
              const Divider(height: 12),
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                leading: Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: HomeEaseTheme.mintSoft,
                    borderRadius: BorderRadius.circular(HomeEaseTheme.radiusSmall),
                  ),
                  child: const Icon(HomeEaseIcons.photoLibrary, color: HomeEaseTheme.brand),
                ),
                title: Text(
                  isUrdu ? 'گیلری سے منتخب کریں' : 'Choose from Gallery',
                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                ),
                subtitle: Text(
                  isUrdu ? 'موبائل گیلری سے منتخب کریں' : 'Select proof from photos',
                  style: const TextStyle(fontSize: 11, color: HomeEaseTheme.textSecondary),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickAndUploadEvidence(ImageSource.gallery);
                },
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _pickAndUploadEvidence(ImageSource source) async {
    final picked = await HardwareInteroperability.pickImageWithBytes(source: source);
    if (picked == null || !mounted) return;

    setState(() {
      _evidenceDocumentPath = picked.path;
      _evidencePreviewBytes = picked.bytes;
      _isUploadingEvidence = true;
    });

    try {
      final uploadedPath = await HardwareInteroperability.uploadPhotoToStorage(
        filePath: picked.path,
        bucket: 'disputes',
        bytes: picked.bytes,
        strictRemote: true,
      );
      if (!mounted) return;
      if (uploadedPath.isEmpty) {
        setState(() {
          _evidenceDocumentPath = null;
          _evidencePreviewBytes = null;
          _isUploadingEvidence = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(LocalizationService.isUrdu
                ? 'تصویر اپ لوڈ نہیں ہو سکی۔ براہ کرم انٹرنیٹ چیک کر کے دوبارہ کوشش کریں۔'
                : 'Evidence upload failed. Please check your connection and try again.'),
            backgroundColor: HomeEaseTheme.statusConflict,
          ),
        );
        return;
      }
      setState(() {
        _evidenceDocumentPath = uploadedPath;
        _isUploadingEvidence = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(LocalizationService.isUrdu
              ? 'شواہد کی تصویر اپ لوڈ ہو گئی۔'
              : 'Evidence photo uploaded successfully.'),
          duration: const Duration(seconds: 2),
        ),
      );
    } catch (e) {
      if (mounted) {
        setState(() {
          _evidenceDocumentPath = null;
          _evidencePreviewBytes = null;
          _isUploadingEvidence = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Evidence upload failed: $e'),
            backgroundColor: HomeEaseTheme.statusConflict,
          ),
        );
      }
    }
  }

  Widget _buildThumbnailPreview(String path, VoidCallback onRemove, {required bool isUrdu}) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: HomeEaseTheme.surface,
        borderRadius: BorderRadius.circular(HomeEaseTheme.radiusTile),
        border: Border.all(color: HomeEaseTheme.brand, width: 1.5),
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(HomeEaseTheme.radiusSmall),
            child: SizedBox(
              width: 56,
              height: 56,
              child: _buildImageWidget(path),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    if (_isUploadingEvidence)
                      const SizedBox(
                        width: 15,
                        height: 15,
                        child: CircularProgressIndicator(strokeWidth: 2, color: HomeEaseTheme.brand),
                      )
                    else
                      const Icon(HomeEaseIcons.checkCircle, color: HomeEaseTheme.statusVerified, size: 16),
                    const SizedBox(width: 4),
                    Text(
                      _isUploadingEvidence
                          ? (isUrdu ? 'اپ لوڈ ہو رہا ہے...' : 'Uploading Evidence...')
                          : (isUrdu ? 'شواہد منسلک ہو گئے' : 'Evidence Attached'),
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                        color: HomeEaseTheme.brand,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  path.split(RegExp(r'[/\\]')).last,
                  style: const TextStyle(fontSize: 11, color: HomeEaseTheme.textSecondary),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          IconButton(
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            icon: const Icon(HomeEaseIcons.delete, color: HomeEaseTheme.statusConflict, size: 22),
            tooltip: isUrdu ? 'تصویر ہٹائیں' : 'Remove photo',
            onPressed: onRemove,
          ),
        ],
      ),
    );
  }

  Widget _buildImageWidget(String path) {
    if (_evidencePreviewBytes != null) {
      return Image.memory(
        _evidencePreviewBytes!,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => _fallbackThumb(),
      );
    }
    if (kIsWeb || path.startsWith('http://') || path.startsWith('https://')) {
      return Image.network(
        path,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => _fallbackThumb(),
      );
    }
    final file = File(path);
    if (file.existsSync()) {
      return Image.file(
        file,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => _fallbackThumb(),
      );
    }
    return _fallbackThumb();
  }

  Widget _fallbackThumb() {
    return Container(
      color: HomeEaseTheme.brand.withValues(alpha: 0.1),
      alignment: Alignment.center,
      child: const Icon(HomeEaseIcons.shield, color: HomeEaseTheme.brand, size: 28),
    );
  }

  void _showUrgentHelplineModal() {
    HapticFeedback.lightImpact();
    showModalBottomSheet(
      context: context,
      backgroundColor: HomeEaseTheme.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(HomeEaseTheme.radiusSheet)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: SingleChildScrollView(
            padding: EdgeInsets.only(
              left: 24,
              right: 24,
              top: 24,
              bottom: 24 + MediaQuery.of(ctx).viewInsets.bottom,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      '24/7 Safety & Mediation Helpline',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: HomeEaseTheme.statusConflict),
                    ),
                    IconButton(
                      icon: const Icon(HomeEaseIcons.close),
                      tooltip: 'Close',
                      onPressed: () => Navigator.pop(ctx),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                const Text(
                  'Abbottabad Trust & Safety Team responds within 15 minutes for safety incidents.',
                  style: TextStyle(color: HomeEaseTheme.textSecondary, fontSize: 13),
                ),
                const SizedBox(height: 20),
                ListTile(
                  leading: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: HomeEaseTheme.statusConflict.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(HomeEaseTheme.radiusSmall),
                    ),
                    child: const Icon(HomeEaseIcons.phoneInTalk, color: HomeEaseTheme.statusConflict),
                  ),
                  title: const Text('Direct Safety Emergency Line', style: TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: const Text('0992-111-4663 (Abbottabad Control Center)'),
                  onTap: () {
                    Navigator.pop(ctx);
                    HardwareInteroperability.dialPhone('09921114663');
                  },
                ),
                const Divider(height: 16),
                ListTile(
                  leading: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: HomeEaseTheme.statusVerified.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(HomeEaseTheme.radiusSmall),
                    ),
                    child: const Icon(HomeEaseIcons.chat, color: HomeEaseTheme.statusVerified),
                  ),
                  title: const Text('WhatsApp Dispute Mediation Desk', style: TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: const Text('Instant live agent response: +92 300 1234567'),
                  onTap: () {
                    Navigator.pop(ctx);
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Opening WhatsApp Mediation Support Desk...')),
                    );
                  },
                ),
                const SizedBox(height: 10),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final isUrdu = LocalizationService.isUrdu;
    final selectedCategory = _disputeCategories[_selectedCategoryIndex]['title'] as String;

    return AppScaffold(
      title: isUrdu ? 'تنازعہ درج کریں' : 'Dispute Resolution',
      subtitle: isUrdu
          ? 'ایبٹ آباد کسٹمر سپورٹ فوری جائزہ لے گی'
          : 'HomeEase Abbottabad mediation & admin arbitration',
      onBack: widget.onBack,
      trailing: IconButton(
        icon: const Icon(HomeEaseIcons.supportAgent, color: HomeEaseTheme.brand),
        onPressed: _showUrgentHelplineModal,
        tooltip: 'Urgent Helpline',
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 1. Trust & SLA Banner
          HomeEaseCard(
            color: HomeEaseTheme.brand.withValues(alpha: 0.05),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: HomeEaseTheme.brand.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(HomeEaseIcons.verifiedUser, color: HomeEaseTheme.brand, size: 22),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '2-Hour Resolution Guarantee',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: HomeEaseTheme.brand,
                          fontSize: 13,
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'All reported disputes are frozen and audited under the HomeEase Community Agreement.',
                        style: TextStyle(color: HomeEaseTheme.textSecondary, fontSize: 11),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ).animate().fadeIn(duration: 250.ms),

          const SizedBox(height: 16),

          // 2. Selectable Dispute Categories
          const SectionLabel('Select Dispute Reason'),
          const SizedBox(height: 10),
          ..._disputeCategories.asMap().entries.map((entry) {
            final idx = entry.key;
            final cat = entry.value;
            final isSelected = _selectedCategoryIndex == idx;

            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: AnimatedScaleTap(
                onTap: () {
                  HapticFeedback.selectionClick();
                  setState(() => _selectedCategoryIndex = idx);
                },
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: isSelected ? HomeEaseTheme.white : HomeEaseTheme.surface,
                    borderRadius: BorderRadius.circular(HomeEaseTheme.radiusTile),
                    border: Border.all(
                      color: isSelected ? HomeEaseTheme.brand : HomeEaseTheme.outline,
                      width: isSelected ? 2 : 1,
                    ),
                    boxShadow: isSelected
                        ? [
                            BoxShadow(
                              color: HomeEaseTheme.brand.withValues(alpha: 0.08),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ]
                        : null,
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: (cat['color'] as Color).withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(HomeEaseTheme.radiusSmall),
                        ),
                        child: Icon(cat['icon'] as IconData, color: cat['color'] as Color, size: 20),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              cat['title'] as String,
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                                color: isSelected ? HomeEaseTheme.brand : HomeEaseTheme.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              cat['subtitle'] as String,
                              style: const TextStyle(fontSize: 11, color: HomeEaseTheme.textSecondary),
                            ),
                          ],
                        ),
                      ),
                      Icon(
                        isSelected ? HomeEaseIcons.radioButtonChecked : HomeEaseIcons.radioButtonUnchecked,
                        color: isSelected ? HomeEaseTheme.brand : HomeEaseTheme.outline,
                        size: 20,
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),

          const SizedBox(height: 16),

          // 3. Detailed Incident Description
          HomeEaseCard(
            color: HomeEaseTheme.white,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SectionLabel('Explain the issue in detail'),
                const SizedBox(height: 8),
                TextField(
                  controller: _descController,
                  maxLines: 4,
                  decoration: const InputDecoration(
                    hintText:
                        'Please describe what happened, times, and any monetary differences. This is shared with the arbitration officer.',
                  ),
                ),
                const SizedBox(height: 16),
                const SectionLabel('Attach Photo / Receipt Proof'),
                const SizedBox(height: 8),
                _evidenceDocumentPath != null
                    ? _buildThumbnailPreview(
                        _evidenceDocumentPath!,
                        () {
                          if (_isUploadingEvidence) return;
                          setState(() {
                            _evidenceDocumentPath = null;
                            _evidencePreviewBytes = null;
                          });
                        },
                        isUrdu: isUrdu,
                      )
                    : GestureDetector(
                        onTap: _attachEvidence,
                        child: Container(
                          height: 80,
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          decoration: BoxDecoration(
                            color: HomeEaseTheme.surface,
                            borderRadius: BorderRadius.circular(HomeEaseTheme.radiusTile),
                            border: Border.all(
                              color: HomeEaseTheme.outline,
                              width: 1.5,
                            ),
                          ),
                          alignment: Alignment.center,
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(HomeEaseIcons.addAPhoto, color: HomeEaseTheme.brand, size: 24),
                              const SizedBox(height: 4),
                              Text(
                                isUrdu ? 'تصویر لینے یا گیلری سے منتخب کرنے کے لیے ٹیپ کریں' : 'Tap to take photo or attach from gallery',
                                style: const TextStyle(fontSize: 12, color: HomeEaseTheme.textSecondary),
                              ),
                            ],
                          ),
                        ),
                      ),
                const SizedBox(height: 20),
                HomeEaseButton(
                  label: _isUploadingEvidence
                      ? (isUrdu ? 'شواہد اپ لوڈ ہو رہے ہیں...' : 'Uploading evidence...')
                      : _isSubmitting
                          ? (isUrdu ? 'تنازعہ جمع ہو رہا ہے...' : 'Submitting dispute...')
                          : (isUrdu ? 'تنازعہ جمع کروائیں' : 'Submit for Arbitration'),
                  onPressed: () async {
                    if (_isUploadingEvidence || _isSubmitting) return;
                    if (_descController.text.trim().isEmpty) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(isUrdu
                              ? 'براہ کرم مسئلے کی تفصیل درج کریں۔'
                              : 'Please enter an explanation of the issue.'),
                        ),
                      );
                      return;
                    }
                    setState(() => _isSubmitting = true);
                    try {
                      await Future.sync(() => widget.onSubmit(
                            selectedCategory,
                            _descController.text.trim(),
                            _evidenceDocumentPath ?? '',
                          ));
                    } finally {
                      if (mounted) setState(() => _isSubmitting = false);
                    }
                  },
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // 4. Quick Emergency Mediation Card
          HomeEaseCard(
            color: HomeEaseTheme.surface,
            child: Row(
              children: [
                const Icon(HomeEaseIcons.phoneForwarded, color: HomeEaseTheme.brand, size: 24),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Urgent Mediation Helpline',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: HomeEaseTheme.textPrimary),
                      ),
                      Text(
                        'Speak with a live supervisor immediately in Abbottabad.',
                        style: TextStyle(fontSize: 11, color: HomeEaseTheme.textSecondary),
                      ),
                    ],
                  ),
                ),
                TextButton(
                  onPressed: _showUrgentHelplineModal,
                  child: const Text('Call Now', style: TextStyle(fontWeight: FontWeight.bold, color: HomeEaseTheme.brand)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }
}

