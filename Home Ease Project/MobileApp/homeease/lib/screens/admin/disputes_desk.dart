import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../models/worker_profile.dart';
import '../../services/localization_service.dart';
import '../../theme/home_ease_theme.dart';
import 'admin_filter_chip.dart';
import '../../theme/home_ease_icons.dart';

class DisputesDesk extends StatefulWidget {
  const DisputesDesk({
    super.key,
    required this.disputes,
    required this.isWide,
    required this.onAdjudicateDispute,
    this.userNamesById = const {},
    this.onRefresh,
  });

  final List<Dispute> disputes;
  final bool isWide;
  final Future<void> Function(
      Dispute dispute, String resolutionStatus, String notes) onAdjudicateDispute;
  final Map<String, String> userNamesById;
  final Future<void> Function()? onRefresh;

  @override
  State<DisputesDesk> createState() => _DisputesDeskState();
}

class _DisputesDeskState extends State<DisputesDesk> {
  String _disputeFilter = 'all'; // 'all', 'open', 'under_review', 'resolved', 'dismissed'
  bool _isAdjudicating = false;

  String _resolvePartyLabel(String userId) {
    final name = widget.userNamesById[userId];
    if (name != null && name.trim().isNotEmpty) return name.trim();
    return userId.length > 8 ? 'User #${userId.substring(0, 8)}' : userId;
  }

  Future<void> _runAdjudication(
    Dispute dispute,
    String resolutionStatus,
    String note,
  ) async {
    if (_isAdjudicating) return;
    setState(() => _isAdjudicating = true);
    try {
      await widget.onAdjudicateDispute(dispute, resolutionStatus, note);
    } finally {
      if (mounted) setState(() => _isAdjudicating = false);
    }
  }

  Widget _buildEvidencePlaceholder(String displayLabel) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(HomeEaseIcons.receiptLong,
                size: 44, color: HomeEaseTheme.brand),
            const SizedBox(height: 8),
            Text(
              displayLabel,
              style:
                  const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 4),
            const Text(
              'Photographic verification proof attached by complainant',
              style: TextStyle(fontSize: 11, color: HomeEaseTheme.muted),
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEvidenceContent(String? rawPath, {BoxFit fit = BoxFit.cover}) {
    final path = (rawPath ?? '').trim();
    final displayLabel =
        path.isNotEmpty ? path : 'No evidence photo attached by complainant';

    if (path.startsWith('http://') || path.startsWith('https://')) {
      return Image.network(
        path,
        width: 340,
        height: 240,
        fit: fit,
        loadingBuilder: (context, child, loadingProgress) {
          if (loadingProgress == null) return child;
          return const Center(
            child: CircularProgressIndicator(
              strokeWidth: 2.5,
              color: HomeEaseTheme.brand,
            ),
          );
        },
        errorBuilder: (_, __, ___) => _buildEvidencePlaceholder(displayLabel),
      );
    }

    if (!kIsWeb && path.isNotEmpty && File(path).existsSync()) {
      return Image.file(
        File(path),
        width: 340,
        height: 240,
        fit: fit,
        errorBuilder: (_, __, ___) => _buildEvidencePlaceholder(displayLabel),
      );
    }

    return _buildEvidencePlaceholder(displayLabel);
  }

  void _showEvidenceDialog(BuildContext context, Dispute dispute) {
    final shortId =
        dispute.id.length > 8 ? dispute.id.substring(0, 8) : dispute.id;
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
                const Icon(HomeEaseIcons.imageSearch,
                    color: HomeEaseTheme.brand, size: 24),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    LocalizationService.isUrdu
                        ? 'ثبوت کی تصویر — شکایت #$shortId'
                        : 'Evidence Attachment — Dispute #$shortId',
                    style: const TextStyle(
                        fontSize: 15, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    height: 240,
                    width: 340,
                    decoration: BoxDecoration(
                      color: HomeEaseTheme.outline.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(HomeEaseTheme.radiusTile),
                      border: Border.all(
                          color: HomeEaseTheme.outline.withValues(alpha: 0.5)),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(HomeEaseTheme.radiusTile),
                      child: _buildEvidenceContent(
                        dispute.evidencePath,
                        fit: BoxFit.contain,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Category: ${dispute.category}',
                    style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: HomeEaseTheme.brand),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Complainant: ${_resolvePartyLabel(dispute.complainantId)}  •  Respondent: ${_resolvePartyLabel(dispute.respondentId)}',
                    style: const TextStyle(
                        fontSize: 11.5, color: HomeEaseTheme.textSecondary),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Description: ${dispute.description}',
                    style: const TextStyle(
                        fontSize: 13, fontWeight: FontWeight.w500),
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

  @override
  Widget build(BuildContext context) {
    final filteredDisputes = widget.disputes.where((d) {
      final s = d.status.toLowerCase();
      if (_disputeFilter == 'open') {
        return s == 'open';
      } else if (_disputeFilter == 'under_review') {
        return s == 'under_review';
      } else if (_disputeFilter == 'resolved') {
        return s.contains('resolved');
      } else if (_disputeFilter == 'dismissed') {
        return s == 'dismissed';
      }
      return true;
    }).toList();

    final allDisputesCount = widget.disputes.length;
    final openDisputesCount =
        widget.disputes.where((d) => d.status.toLowerCase() == 'open').length;
    final underReviewCount = widget.disputes
        .where((d) => d.status.toLowerCase() == 'under_review')
        .length;
    final resolvedDisputesCount = widget.disputes
        .where((d) => d.status.toLowerCase().contains('resolved'))
        .length;
    final dismissedDisputesCount = widget.disputes
        .where((d) => d.status.toLowerCase() == 'dismissed')
        .length;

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
                      '${LocalizationService.tr("allTab")} ($allDisputesCount)',
                  isSelected: _disputeFilter == 'all',
                  onTap: () => setState(() => _disputeFilter = 'all'),
                ),
                const SizedBox(width: 8),
                AdminFilterChip(
                  label:
                      '${LocalizationService.tr("openTab")} ($openDisputesCount)',
                  isSelected: _disputeFilter == 'open',
                  onTap: () => setState(() => _disputeFilter = 'open'),
                ),
                const SizedBox(width: 8),
                AdminFilterChip(
                  label: 'Under Review ($underReviewCount)',
                  isSelected: _disputeFilter == 'under_review',
                  onTap: () => setState(() => _disputeFilter = 'under_review'),
                ),
                const SizedBox(width: 8),
                AdminFilterChip(
                  label:
                      '${LocalizationService.tr("resolvedTab")} ($resolvedDisputesCount)',
                  isSelected: _disputeFilter == 'resolved',
                  onTap: () => setState(() => _disputeFilter = 'resolved'),
                ),
                const SizedBox(width: 8),
                AdminFilterChip(
                  label:
                      '${LocalizationService.tr("dismissedTab")} ($dismissedDisputesCount)',
                  isSelected: _disputeFilter == 'dismissed',
                  onTap: () => setState(() => _disputeFilter = 'dismissed'),
                ),
              ],
            ),
          ),

          const SizedBox(height: 18),

          if (filteredDisputes.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 48),
              alignment: Alignment.center,
              child: Column(
                children: [
                  const Icon(HomeEaseIcons.doneAll,
                      size: 54, color: HomeEaseTheme.statusVerified),
                  const SizedBox(height: 12),
                  Text(LocalizationService.tr('noDisputesFound'),
                      style: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.w700)),
                ],
              ),
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: filteredDisputes.length,
              separatorBuilder: (_, __) => const SizedBox(height: 14),
              itemBuilder: (context, index) {
                final dispute = filteredDisputes[index];
                return _buildDisputeCard(context, dispute);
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

  Widget _buildDisputeCard(BuildContext context, Dispute dispute) {
    final isOpen = dispute.status.toLowerCase() == 'open' ||
        dispute.status.toLowerCase() == 'under_review';
    final isRefund = dispute.status.toLowerCase() == 'resolved_refund';
    final isPayout = dispute.status.toLowerCase() == 'resolved_payout';
    final isDismissed = dispute.status.toLowerCase() == 'dismissed';

    Color statusColor = const Color(0xFFD97706);
    if (isRefund) statusColor = const Color(0xFF0284C7);
    if (isPayout) statusColor = HomeEaseTheme.statusVerified;
    if (isDismissed) statusColor = HomeEaseTheme.muted;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: HomeEaseTheme.card,
        borderRadius: BorderRadius.circular(HomeEaseTheme.radiusTile),
        border: Border.all(
          color: isOpen
              ? HomeEaseTheme.statusConflict.withValues(alpha: 0.5)
              : HomeEaseTheme.outline.withValues(alpha: 0.5),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header: Dispute ID, Category, Status Pill
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            alignment: WrapAlignment.spaceBetween,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: HomeEaseTheme.brand.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(HomeEaseTheme.radiusSmall),
                    ),
                    child: Text(
                      '#DISP-${dispute.id.length > 8 ? dispute.id.substring(0, 8) : dispute.id}',
                      style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: HomeEaseTheme.brand),
                    ),
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: HomeEaseTheme.outline.withValues(alpha: 0.3),
                      borderRadius: BorderRadius.circular(HomeEaseTheme.radiusSmall),
                    ),
                    child: Text(
                      dispute.category,
                      style: const TextStyle(
                          fontSize: 12, fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(HomeEaseTheme.radiusSmall),
                ),
                child: Text(
                  dispute.status,
                  style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: statusColor),
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),

          // Complainant & Respondent info
          Wrap(
            spacing: 16,
            runSpacing: 4,
            children: [
              Text(
                '${LocalizationService.tr("complainantLabel")}: ${_resolvePartyLabel(dispute.complainantId)}',
                style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: HomeEaseTheme.textSecondary),
              ),
              Text(
                '${LocalizationService.tr("respondentLabel")}: ${_resolvePartyLabel(dispute.respondentId)}',
                style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: HomeEaseTheme.textSecondary),
              ),
              Text(
                '${LocalizationService.tr("bookingLabel")}: #${dispute.bookingId.length > 10 ? dispute.bookingId.substring(0, 10) : dispute.bookingId}',
                style:
                    const TextStyle(fontSize: 12, color: HomeEaseTheme.muted),
              ),
            ],
          ),

          const SizedBox(height: 10),

          // Complaint Narrative
          Text(
            dispute.description,
            style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w500,
                color: HomeEaseTheme.text),
          ),

          if ((dispute.evidencePath ?? '').trim().isNotEmpty) ...[
            const SizedBox(height: 8),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(HomeEaseIcons.photoCamera,
                    size: 15, color: HomeEaseTheme.statusVerified),
                const SizedBox(width: 5),
                Text(
                  LocalizationService.isUrdu
                      ? 'شواہد کی تصویر منسلک ہے'
                      : 'Photo Evidence Attached',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: HomeEaseTheme.statusVerified,
                  ),
                ),
              ],
            ),
          ],

          if (dispute.resolutionNotes != null &&
              dispute.resolutionNotes!.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: statusColor.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(HomeEaseTheme.radiusSmall),
                border: Border.all(color: statusColor.withValues(alpha: 0.2)),
              ),
              child: Text(
                '${LocalizationService.tr("adjudicationRemarks")}: ${dispute.resolutionNotes}',
                style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: statusColor),
              ),
            ),
          ],

          const SizedBox(height: 14),

          // Actions Row: Evidence Thumbnail + Adjudication Buttons
          Wrap(
            spacing: 10,
            runSpacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              // Evidence Photo Thumbnail Preview
              Semantics(
                button: true,
                label: LocalizationService.tr('evidencePhoto'),
                child: InkWell(
                  onTap: () => _showEvidenceDialog(context, dispute),
                  borderRadius: BorderRadius.circular(HomeEaseTheme.radiusSmall),
                  child: Container(
                    constraints:
                        const BoxConstraints(minHeight: 48, minWidth: 130),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    decoration: BoxDecoration(
                      color: HomeEaseTheme.surface,
                      borderRadius: BorderRadius.circular(HomeEaseTheme.radiusSmall),
                      border: Border.all(
                          color: HomeEaseTheme.outline.withValues(alpha: 0.5)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(HomeEaseIcons.photoLibrary,
                            size: 18, color: HomeEaseTheme.brand),
                        const SizedBox(width: 6),
                        Text(
                          LocalizationService.tr('viewEvidence'),
                          style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: HomeEaseTheme.brand),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              if (isOpen) ...[
                // Refund Household Button (>= 48dp)
                Semantics(
                  button: true,
                  label: LocalizationService.tr('refundHousehold'),
                  child: InkWell(
                    onTap: _isAdjudicating
                        ? null
                        : () => _runAdjudication(
                              dispute,
                              'resolved_refund',
                              'Full refund authorized to household escrow wallet.',
                            ),
                    borderRadius: BorderRadius.circular(HomeEaseTheme.radiusSmall),
                    child: Container(
                      constraints:
                          const BoxConstraints(minHeight: 48, minWidth: 140),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0284C7),
                        borderRadius: BorderRadius.circular(HomeEaseTheme.radiusSmall),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(HomeEaseIcons.undo,
                              size: 16, color: Colors.white),
                          const SizedBox(width: 6),
                          Text(
                            LocalizationService.tr('refundHousehold'),
                            style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800,
                                color: Colors.white),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                // Release to Worker Button (>= 48dp)
                Semantics(
                  button: true,
                  label: LocalizationService.tr('releaseToWorker'),
                  child: InkWell(
                    onTap: _isAdjudicating
                        ? null
                        : () => _runAdjudication(
                              dispute,
                              'resolved_payout',
                              'Payment release authorized to worker payout balance.',
                            ),
                    borderRadius: BorderRadius.circular(HomeEaseTheme.radiusSmall),
                    child: Container(
                      constraints:
                          const BoxConstraints(minHeight: 48, minWidth: 140),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: HomeEaseTheme.statusVerified,
                        borderRadius: BorderRadius.circular(HomeEaseTheme.radiusSmall),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(HomeEaseIcons.checkCircle,
                              size: 16, color: Colors.white),
                          const SizedBox(width: 6),
                          Text(
                            LocalizationService.tr('releaseToWorker'),
                            style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800,
                                color: Colors.white),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                // Dismiss Button (>= 48dp)
                Semantics(
                  button: true,
                  label: LocalizationService.tr('dismissDispute'),
                  child: InkWell(
                    onTap: _isAdjudicating
                        ? null
                        : () => _runAdjudication(
                              dispute,
                              'dismissed',
                              'Dispute dismissed after administrative review.',
                            ),
                    borderRadius: BorderRadius.circular(HomeEaseTheme.radiusSmall),
                    child: Container(
                      constraints:
                          const BoxConstraints(minHeight: 48, minWidth: 110),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: HomeEaseTheme.outline.withValues(alpha: 0.25),
                        borderRadius: BorderRadius.circular(HomeEaseTheme.radiusSmall),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(HomeEaseIcons.close,
                              size: 16, color: HomeEaseTheme.textSecondary),
                          const SizedBox(width: 4),
                          Text(
                            LocalizationService.tr('dismissDispute'),
                            style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: HomeEaseTheme.text),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
