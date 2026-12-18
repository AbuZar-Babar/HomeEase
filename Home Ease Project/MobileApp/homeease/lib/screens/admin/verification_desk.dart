import 'dart:io';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import '../../models/worker_profile.dart';
import '../../services/localization_service.dart';
import '../../theme/home_ease_theme.dart';
import 'admin_filter_chip.dart';
import '../../theme/home_ease_icons.dart';

class VerificationDesk extends StatefulWidget {
  const VerificationDesk({
    super.key,
    required this.workers,
    required this.isWide,
    required this.onApproveWorker,
    required this.onRejectWorker,
    this.onRejectWithReason,
    this.onRefresh,
  });

  final List<WorkerProfile> workers;
  final bool isWide;
  final Future<void> Function(WorkerProfile worker) onApproveWorker;
  final Future<void> Function(WorkerProfile worker) onRejectWorker;
  final Future<void> Function(WorkerProfile worker, String reason)?
      onRejectWithReason;
  final Future<void> Function()? onRefresh;

  @override
  State<VerificationDesk> createState() => _VerificationDeskState();
}

class _VerificationDeskState extends State<VerificationDesk> {
  String _workerFilter = 'pending'; // 'pending', 'verified', 'rejected', 'all'
  String? _processingWorkerId;

  int get _pendingWorkersCount => widget.workers
      .where((w) => w.verificationStatus.toLowerCase().contains('pending'))
      .length;

  int get _rejectedWorkersCount => widget.workers
      .where((w) => w.verificationStatus.toLowerCase().contains('reject'))
      .length;

  Future<void> _handleApprove(WorkerProfile worker) async {
    if (_processingWorkerId != null) return;
    setState(() => _processingWorkerId = worker.id);
    try {
      await widget.onApproveWorker(worker);
    } finally {
      if (mounted) setState(() => _processingWorkerId = null);
    }
  }

  Future<void> _handleReject(BuildContext context, WorkerProfile worker) async {
    if (_processingWorkerId != null) return;
    final reason = (worker.rejectionReason ?? '').trim().isNotEmpty
        ? worker.rejectionReason!.trim()
        : 'Credential mismatch / incomplete CNIC verification.';
    setState(() => _processingWorkerId = worker.id);
    try {
      if (widget.onRejectWithReason != null) {
        await widget.onRejectWithReason!(worker, reason);
      } else {
        await widget.onRejectWorker(worker);
      }
    } finally {
      if (mounted) setState(() => _processingWorkerId = null);
    }
  }

  int get _verifiedWorkersCount => widget.workers
      .where((w) => w.verificationStatus.toLowerCase() == 'verified')
      .length;

  void _showDocumentPreview(BuildContext context, WorkerProfile worker) {
    showDialog(
      context: context,
      builder: (ctx) {
        return Directionality(
          textDirection: LocalizationService.direction,
          child: AlertDialog(
            backgroundColor: HomeEaseTheme.card,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(HomeEaseTheme.radiusCard)),
            title: Row(
              children: [
                const Icon(HomeEaseIcons.badge,
                    color: HomeEaseTheme.brand, size: 24),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    LocalizationService.isUrdu
                        ? 'نادرا شناختی تصدیق — ${worker.name}'
                        : 'NADRA CNIC Document — ${worker.name}',
                    style: const TextStyle(
                        fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (worker.cnicDocUrl != null &&
                      worker.cnicDocUrl!.isNotEmpty)
                    _buildCnicImagePreview(worker.cnicDocUrl!, height: 220)
                  else
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: HomeEaseTheme.surface,
                        borderRadius: BorderRadius.circular(HomeEaseTheme.radiusSmall),
                        border: Border.all(
                            color: HomeEaseTheme.outline.withValues(alpha: 0.5)),
                      ),
                      child: Row(
                        children: [
                          const Icon(HomeEaseIcons.hideImage,
                              color: HomeEaseTheme.muted, size: 22),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              LocalizationService.isUrdu
                                  ? 'اس ورکر نے شناختی کارڈ کی تصویر اپلوڈ نہیں کی۔'
                                  : 'No CNIC document image was uploaded by this worker.',
                              style: const TextStyle(
                                  fontSize: 12.5, color: HomeEaseTheme.muted),
                            ),
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 14),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: HomeEaseTheme.surface,
                      borderRadius: BorderRadius.circular(HomeEaseTheme.radiusTile),
                      border: Border.all(
                          color: HomeEaseTheme.outline.withValues(alpha: 0.5)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'CNIC: ${worker.formattedCnic}',
                          style: const TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.4),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Name: ${worker.name}',
                          style: const TextStyle(
                              fontSize: 13, fontWeight: FontWeight.w600),
                        ),
                        if (worker.phone != null && worker.phone!.isNotEmpty)
                          Text(
                            'Phone: ${worker.phone}',
                            style: const TextStyle(
                                fontSize: 12.5, color: HomeEaseTheme.muted),
                          ),
                        Text(
                          'Locality: ${worker.location.isNotEmpty ? worker.location : worker.area}, ${worker.city}',
                          style: const TextStyle(
                              fontSize: 12.5, color: HomeEaseTheme.muted),
                        ),
                        Text(
                          'Trade: ${worker.role} • ${worker.experienceYears} Years Exp. • ${worker.rate}',
                          style: const TextStyle(
                              fontSize: 12.5, color: HomeEaseTheme.muted),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Status: ${worker.verificationStatus}',
                          style: const TextStyle(
                              fontSize: 12.5, fontWeight: FontWeight.w700),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                style: TextButton.styleFrom(
                  minimumSize: const Size(80, 48),
                  foregroundColor: HomeEaseTheme.brand,
                ),
                onPressed: () => Navigator.of(ctx).pop(),
                child: Text(LocalizationService.tr('done')),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildCnicImagePreview(String path, {double height = 190}) {
    final isRemote =
        path.startsWith('http://') || path.startsWith('https://');
    final hasLocalFile =
        !isRemote && !kIsWeb && File(path).existsSync();

    if (!isRemote && !hasLocalFile) {
      return Container(
        height: 90,
        width: double.infinity,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: HomeEaseTheme.surface,
          borderRadius: BorderRadius.circular(HomeEaseTheme.radiusSmall),
          border: Border.all(color: HomeEaseTheme.outline.withValues(alpha: 0.5)),
        ),
        child: Text(
          LocalizationService.isUrdu
              ? 'شناختی کارڈ کی تصویر دستیاب نہیں ہے'
              : 'CNIC photo not available on this device',
          style: const TextStyle(fontSize: 12, color: HomeEaseTheme.muted),
        ),
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(HomeEaseTheme.radiusSmall),
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: isRemote
            ? Image.network(
                path,
                fit: BoxFit.cover,
                loadingBuilder: (_, child, progress) {
                  if (progress == null) return child;
                  return const Center(
                    child: CircularProgressIndicator(strokeWidth: 2),
                  );
                },
                errorBuilder: (_, __, ___) => Container(
                  color: HomeEaseTheme.surface,
                  alignment: Alignment.center,
                  child: const Text(
                    'Unable to load CNIC image',
                    style: TextStyle(fontSize: 12, color: HomeEaseTheme.muted),
                  ),
                ),
              )
            : Image.file(
                File(path),
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => const SizedBox.shrink(),
              ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final filteredWorkers = widget.workers.where((w) {
      final s = w.verificationStatus.toLowerCase();
      if (_workerFilter == 'pending') {
        return s.contains('pending');
      } else if (_workerFilter == 'verified') {
        return s == 'verified';
      } else if (_workerFilter == 'rejected') {
        return s.contains('reject');
      }
      return true;
    }).toList();

    final pendingCount = _pendingWorkersCount;
    final verifiedCount = _verifiedWorkersCount;
    final rejectedCount = _rejectedWorkersCount;
    final allCount = widget.workers.length;

    final body = SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.all(widget.isWide ? 24 : 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Filter Chips (Touch targets >= 48dp)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                AdminFilterChip(
                  label:
                      '${LocalizationService.tr("pendingTab")} ($pendingCount)',
                  isSelected: _workerFilter == 'pending',
                  onTap: () => setState(() => _workerFilter = 'pending'),
                ),
                const SizedBox(width: 8),
                AdminFilterChip(
                  label:
                      '${LocalizationService.tr("verifiedTab")} ($verifiedCount)',
                  isSelected: _workerFilter == 'verified',
                  onTap: () => setState(() => _workerFilter = 'verified'),
                ),
                const SizedBox(width: 8),
                AdminFilterChip(
                  label:
                      '${LocalizationService.isUrdu ? "مسترد" : "Rejected"} ($rejectedCount)',
                  isSelected: _workerFilter == 'rejected',
                  onTap: () => setState(() => _workerFilter = 'rejected'),
                ),
                const SizedBox(width: 8),
                AdminFilterChip(
                  label: '${LocalizationService.tr("allTab")} ($allCount)',
                  isSelected: _workerFilter == 'all',
                  onTap: () => setState(() => _workerFilter = 'all'),
                ),
              ],
            ),
          ),

          const SizedBox(height: 18),

          if (filteredWorkers.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 48),
              alignment: Alignment.center,
              child: Column(
                children: [
                  const Icon(HomeEaseIcons.checkCircle,
                      size: 54, color: HomeEaseTheme.statusVerified),
                  const SizedBox(height: 12),
                  Text(
                    LocalizationService.isUrdu
                        ? 'کوئی درخواست زیرِ جائزہ نہیں ہے'
                        : 'No workers in this verification queue',
                    style: const TextStyle(
                        fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: filteredWorkers.length,
              separatorBuilder: (_, __) => const SizedBox(height: 14),
              itemBuilder: (context, index) {
                final worker = filteredWorkers[index];
                return _buildWorkerModerationCard(worker);
              },
            ),
        ],
      ),
    );
    if (widget.onRefresh != null) {
      return RefreshIndicator(
        onRefresh: widget.onRefresh!,
        color: HomeEaseTheme.brand,
        child: body,
      );
    }
    return body;
  }

  Widget _buildWorkerModerationCard(WorkerProfile worker) {
    final bool isPending =
        worker.verificationStatus.toLowerCase().contains('pending');
    final bool isVerified =
        worker.verificationStatus.toLowerCase() == 'verified';
    final bool isBusy = _processingWorkerId == worker.id;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: HomeEaseTheme.card,
        borderRadius: BorderRadius.circular(HomeEaseTheme.radiusTile),
        border: Border.all(
          color: isPending
              ? HomeEaseTheme.brand.withValues(alpha: 0.4)
              : HomeEaseTheme.outline.withValues(alpha: 0.5),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header: Avatar, Name, Category, Locality, Status Pill
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                radius: 26,
                backgroundColor: HomeEaseTheme.brand.withValues(alpha: 0.15),
                backgroundImage:
                    (worker.avatarUrl != null && worker.avatarUrl!.startsWith('http'))
                        ? NetworkImage(worker.avatarUrl!)
                        : null,
                child: (worker.avatarUrl != null && worker.avatarUrl!.startsWith('http'))
                    ? null
                    : Text(
                        worker.name.isNotEmpty ? worker.name[0].toUpperCase() : 'W',
                        style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: HomeEaseTheme.textPrimary),
                      ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      worker.name,
                      style: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 3),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: LocalizationService.getCategoryColor(worker.role)
                                .withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(HomeEaseTheme.radiusSmall),
                          ),
                          child: Text(
                            worker.role,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: LocalizationService.getCategoryColor(
                                  worker.role),
                            ),
                          ),
                        ),
                        Text(
                          '${worker.location.isNotEmpty ? worker.location : worker.area} (${worker.latitude.toStringAsFixed(4)}, ${worker.longitude.toStringAsFixed(4)})',
                          style: const TextStyle(
                              fontSize: 12,
                              color: HomeEaseTheme.muted,
                              fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                    if ((worker.phone ?? '').isNotEmpty ||
                        (worker.email ?? '').isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        [
                          if ((worker.phone ?? '').isNotEmpty) worker.phone!,
                          if ((worker.email ?? '').isNotEmpty) worker.email!,
                        ].join(' • '),
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: HomeEaseTheme.textSecondary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              // Status Badge
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: isVerified
                      ? HomeEaseTheme.statusVerified.withValues(alpha: 0.15)
                      : (isPending
                          ? const Color(0xFFF59E0B).withValues(alpha: 0.15)
                          : HomeEaseTheme.statusConflict
                              .withValues(alpha: 0.15)),
                  borderRadius: BorderRadius.circular(HomeEaseTheme.radiusSmall),
                ),
                child: Text(
                  worker.verificationStatus,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: isVerified
                        ? HomeEaseTheme.statusVerified
                        : (isPending
                            ? const Color(0xFFD97706)
                            : HomeEaseTheme.statusConflict),
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),

          // Detail Row: NADRA CNIC, Experience, Hourly Rate
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: HomeEaseTheme.surface,
              borderRadius: BorderRadius.circular(HomeEaseTheme.radiusSmall),
              border: Border.all(
                  color: HomeEaseTheme.outline.withValues(alpha: 0.4)),
            ),
            child: Wrap(
              spacing: 16,
              runSpacing: 8,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(HomeEaseIcons.badge,
                        size: 16, color: HomeEaseTheme.brand),
                    const SizedBox(width: 6),
                    Text(
                      'CNIC: ${worker.formattedCnic}',
                      style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.4),
                    ),
                  ],
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(HomeEaseIcons.workHistory,
                        size: 16, color: HomeEaseTheme.muted),
                    const SizedBox(width: 6),
                    Text(
                      '${worker.experienceYears} Years Exp.',
                      style: const TextStyle(
                          fontSize: 12.5, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(HomeEaseIcons.payments,
                        size: 16, color: HomeEaseTheme.statusVerified),
                    const SizedBox(width: 6),
                    Text(
                      worker.rate,
                      style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: HomeEaseTheme.brand),
                    ),
                  ],
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(HomeEaseIcons.eventAvailable,
                        size: 16, color: HomeEaseTheme.brand),
                    const SizedBox(width: 6),
                    Text(
                      worker.availability,
                      style: const TextStyle(
                          fontSize: 12.5, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ],
            ),
          ),

          if (worker.bio.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              worker.bio,
              style: const TextStyle(
                  fontSize: 12.5, color: HomeEaseTheme.textSecondary),
            ),
          ],

          if (worker.skillTags.length > 1) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: worker.skillTags
                  .map(
                    (skill) => Chip(
                      label: Text(skill, style: const TextStyle(fontSize: 11)),
                      visualDensity: VisualDensity.compact,
                      backgroundColor: HomeEaseTheme.surface,
                    ),
                  )
                  .toList(),
            ),
          ],

          if ((worker.rejectionReason ?? '').trim().isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: HomeEaseTheme.statusConflict.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(HomeEaseTheme.radiusSmall),
              ),
              child: Text(
                'Rejection Note: ${worker.rejectionReason}',
                style: const TextStyle(
                  fontSize: 12,
                  color: HomeEaseTheme.statusConflict,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],

          if (worker.cnicDocUrl != null && worker.cnicDocUrl!.isNotEmpty) ...[
            const SizedBox(height: 12),
            InkWell(
              onTap: () => _showDocumentPreview(context, worker),
              borderRadius: BorderRadius.circular(HomeEaseTheme.radiusSmall),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(HomeEaseIcons.verifiedUser,
                          size: 15, color: HomeEaseTheme.statusVerified),
                      const SizedBox(width: 6),
                      Text(
                        LocalizationService.isUrdu
                            ? 'اپلوڈ شدہ شناختی کارڈ دستاویز (بڑا دیکھنے کے لیے ٹیپ کریں)'
                            : 'Uploaded CNIC Document (tap to inspect)',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: HomeEaseTheme.statusVerified,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  _buildCnicImagePreview(worker.cnicDocUrl!, height: 120),
                ],
              ),
            ),
          ],

          const SizedBox(height: 14),

          // ID Attachment Preview Card & Adjudication Actions
          Wrap(
            spacing: 10,
            runSpacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              // "View ID Document" button (>= 48dp)
              Semantics(
                button: true,
                label: LocalizationService.tr('viewIdDoc'),
                child: InkWell(
                  onTap: () => _showDocumentPreview(context, worker),
                  borderRadius: BorderRadius.circular(HomeEaseTheme.radiusSmall),
                  child: Container(
                    constraints:
                        const BoxConstraints(minHeight: 48, minWidth: 140),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: HomeEaseTheme.outline.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(HomeEaseTheme.radiusSmall),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(HomeEaseIcons.description,
                            size: 18, color: HomeEaseTheme.brand),
                        const SizedBox(width: 6),
                        Text(
                          LocalizationService.tr('viewIdDoc'),
                          style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: HomeEaseTheme.brand),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              // Approve Button (>= 48dp)
              Semantics(
                button: true,
                label: LocalizationService.tr('approveVerification'),
                child: InkWell(
                  onTap: (isVerified || isBusy) ? null : () => _handleApprove(worker),
                  borderRadius: BorderRadius.circular(HomeEaseTheme.radiusSmall),
                  child: Container(
                    constraints:
                        const BoxConstraints(minHeight: 48, minWidth: 140),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 8),
                    decoration: BoxDecoration(
                      color: isVerified
                          ? HomeEaseTheme.outline.withValues(alpha: 0.3)
                          : HomeEaseTheme.statusVerified,
                      borderRadius: BorderRadius.circular(HomeEaseTheme.radiusSmall),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(HomeEaseIcons.checkCircle,
                            size: 18, color: Colors.white),
                        const SizedBox(width: 6),
                        Text(
                          LocalizationService.tr('approveVerification'),
                          style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: Colors.white),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              // Reject Button (>= 48dp)
              Semantics(
                button: true,
                label: LocalizationService.tr('rejectVerification'),
                child: InkWell(
                  onTap: isBusy ? null : () => _handleReject(context, worker),
                  borderRadius: BorderRadius.circular(HomeEaseTheme.radiusSmall),
                  child: Container(
                    constraints:
                        const BoxConstraints(minHeight: 48, minWidth: 100),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 8),
                    decoration: BoxDecoration(
                      color: HomeEaseTheme.statusConflict
                          .withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(HomeEaseTheme.radiusSmall),
                      border: Border.all(
                          color: HomeEaseTheme.statusConflict
                              .withValues(alpha: 0.4)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(HomeEaseIcons.cancel,
                            size: 18, color: HomeEaseTheme.statusConflict),
                        const SizedBox(width: 6),
                        Text(
                          LocalizationService.tr('rejectVerification'),
                          style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: HomeEaseTheme.statusConflict),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
