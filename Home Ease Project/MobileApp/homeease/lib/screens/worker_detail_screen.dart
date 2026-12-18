import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../models/worker_profile.dart';
import '../services/hardware_interoperability.dart';
import '../services/localization_service.dart';
import '../services/worker_repository.dart';
import '../theme/home_ease_theme.dart';
import '../widgets/animated_scale_button.dart';
import '../widgets/app_scaffold.dart';
import '../widgets/home_ease_widgets.dart';
import '../widgets/in_app_chat_sheet.dart';
import '../theme/home_ease_icons.dart';

class WorkerDetailScreen extends StatefulWidget {
  const WorkerDetailScreen({
    super.key,
    required this.worker,
    required this.onBack,
    required this.onBookNow,
  });

  final WorkerProfile worker;
  final VoidCallback onBack;
  final VoidCallback onBookNow;

  @override
  State<WorkerDetailScreen> createState() => _WorkerDetailScreenState();
}

class _WorkerDetailScreenState extends State<WorkerDetailScreen> {
  bool _isBookmarked = false;
  List<Review> _liveReviews = [];
  bool _isLoadingReviews = true;

  @override
  void initState() {
    super.initState();
    _loadReviews();
  }

  Future<void> _loadReviews() async {
    try {
      final reviews =
          await WorkerRepository().getReviewsForWorker(widget.worker.id);
      if (mounted) {
        setState(() {
          _liveReviews = reviews;
          _isLoadingReviews = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoadingReviews = false);
    }
  }

  void _toggleBookmark() {
    HapticFeedback.lightImpact();
    setState(() => _isBookmarked = !_isBookmarked);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          _isBookmarked
              ? '${widget.worker.name} added to your saved workers.'
              : '${widget.worker.name} removed from saved workers.',
        ),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _showDirectContactModal() {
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
                    Text(
                      'Direct Contact',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: HomeEaseTheme.brand,
                          ),
                    ),
                    IconButton(
                      icon: const Icon(HomeEaseIcons.close),
                      tooltip: 'Close',
                      onPressed: () => Navigator.pop(ctx),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'Reach out directly to ${widget.worker.name} for schedule pre-checks or urgent inquiries in Abbottabad.',
                  style: const TextStyle(color: HomeEaseTheme.textSecondary, fontSize: 13),
                ),
                const SizedBox(height: 20),
                ListTile(
                  leading: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: HomeEaseTheme.brand.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(HomeEaseTheme.radiusSmall),
                    ),
                    child: const Icon(HomeEaseIcons.phone, color: HomeEaseTheme.brand),
                  ),
                  title: const Text('Direct Phone Call', style: TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text(
                    (widget.worker.phone ?? '').trim().isNotEmpty
                        ? widget.worker.phone!.trim()
                        : 'Phone number not provided',
                  ),
                  trailing: const Icon(HomeEaseIcons.arrowForward, color: HomeEaseTheme.brand),
                  onTap: () {
                    Navigator.pop(ctx);
                    final phone = (widget.worker.phone ?? '').trim();
                    if (phone.isNotEmpty) {
                      HardwareInteroperability.dialPhone(phone);
                    } else {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Worker phone number not provided.')),
                      );
                    }
                  },
                ),
                const Divider(height: 16),
                ListTile(
                  leading: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: HomeEaseTheme.brand.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(HomeEaseTheme.radiusSmall),
                    ),
                    child: const Icon(HomeEaseIcons.chatBubble, color: HomeEaseTheme.brand),
                  ),
                  title: const Text('In-App Direct Chat', style: TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: const Text('Real-time messaging & instant responses'),
                  trailing: const Icon(HomeEaseIcons.arrowForward, color: HomeEaseTheme.brand),
                  onTap: () {
                    Navigator.pop(ctx);
                    InAppChatSheet.show(
                      context,
                      recipientId: widget.worker.id,
                      recipientName: widget.worker.name,
                      recipientRole: widget.worker.role,
                      recipientPhone: widget.worker.phone,
                      serviceContext: widget.worker.role,
                      onCallPressed: (widget.worker.phone ?? '').trim().isNotEmpty
                          ? () => HardwareInteroperability.dialPhone(widget.worker.phone!.trim())
                          : null,
                    );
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
                  title: const Text('WhatsApp Chat', style: TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: const Text('Fast response within 15 minutes'),
                  trailing: const Icon(HomeEaseIcons.arrowForward, color: HomeEaseTheme.statusVerified),
                  onTap: () {
                    Navigator.pop(ctx);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Opening WhatsApp conversation with ${widget.worker.name}...'),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 12),
              ],
            ),
          ),
        );
      },
    );
  }

  void _shareProfile() {
    HapticFeedback.lightImpact();
    Clipboard.setData(
      ClipboardData(
        text: 'Hire ${widget.worker.name} (${widget.worker.role}) in Abbottabad on HomeEase! Rating: ${widget.worker.rating}/5.0.',
      ),
    );
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Worker profile link copied to clipboard! Share anywhere.'),
      ),
    );
  }

  Widget _buildActionBar(bool isUrdu) {
    return Container(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
            child: Row(
              children: [
                Expanded(
                  flex: 2,
                  child: OutlinedButton.icon(
                    onPressed: _showDirectContactModal,
                    icon: const Icon(HomeEaseIcons.phone, size: 18),
                    label: Text(isUrdu ? 'رابطہ' : 'Contact'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: HomeEaseTheme.brand,
                      side: const BorderSide(color: HomeEaseTheme.brand, width: 1.5),
                      minimumSize: const Size(0, 52),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(HomeEaseTheme.radiusTile)),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                AnimatedScaleTap(
                  onTap: () {
                    HapticFeedback.lightImpact();
                    InAppChatSheet.show(
                      context,
                      recipientId: widget.worker.id,
                      recipientName: widget.worker.name,
                      recipientRole: widget.worker.role,
                      recipientPhone: widget.worker.phone,
                      serviceContext: widget.worker.role,
                      onCallPressed: (widget.worker.phone ?? '').trim().isNotEmpty
                          ? () => HardwareInteroperability.dialPhone(widget.worker.phone!.trim())
                          : null,
                    );
                  },
                  child: Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      color: HomeEaseTheme.mintSoft,
                      borderRadius: BorderRadius.circular(HomeEaseTheme.radiusTile),
                      border: Border.all(color: const Color(0xFF99F6E4)),
                    ),
                    child: const Icon(HomeEaseIcons.chatBubble, color: HomeEaseTheme.brand, size: 22),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 3,
                  child: AnimatedScaleTap(
                    onTap: widget.onBookNow,
                    child: Container(
                      height: 52,
                      decoration: BoxDecoration(
                        color: HomeEaseTheme.brand,
                        borderRadius: BorderRadius.circular(HomeEaseTheme.radiusTile),
                        boxShadow: [
                          BoxShadow(
                            color: HomeEaseTheme.brand.withValues(alpha: 0.3),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      alignment: Alignment.center,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(HomeEaseIcons.calendarMonth, color: Colors.white, size: 18),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              isUrdu ? 'بکنگ کا وقت چنیں' : 'Book Appointment',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
  }

  @override
  Widget build(BuildContext context) {
    final isUrdu = LocalizationService.isUrdu;
    final worker = widget.worker;

    return AppScaffold(
      title: isUrdu ? 'ورکر پروفائل' : 'Worker Profile',
      subtitle: isUrdu
          ? 'تصدیق شدہ تفصیلات اور تجربہ'
          : 'Verified credentials and performance record',
      onBack: widget.onBack,
      // Book / contact stay pinned at the bottom while the profile scrolls.
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: HomeEaseTheme.background,
          border: Border(top: BorderSide(color: HomeEaseTheme.hairline)),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
            child: _buildActionBar(isUrdu),
          ),
        ),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            icon: Icon(
              HomeEaseIcons.bookmark,
              fill: _isBookmarked ? 1 : 0,
              color: _isBookmarked ? HomeEaseTheme.brand : HomeEaseTheme.textSecondary,
            ),
            onPressed: _toggleBookmark,
            tooltip: 'Save worker',
          ),
          IconButton(
            icon: const Icon(HomeEaseIcons.share, color: HomeEaseTheme.textSecondary),
            onPressed: _shareProfile,
            tooltip: 'Share profile',
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 1. Worker Hero Header Card
          HomeEaseCard(
            color: HomeEaseTheme.white,
            child: Column(
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Stack(
                      clipBehavior: Clip.none,
                      children: [
                        WorkerAvatar(
                          size: 76,
                          circular: true,
                          imageUrl: worker.avatarUrl,
                          initials: worker.name.isNotEmpty ? worker.name[0] : 'W',
                        ),
                        if (worker.isVerified)
                          Positioned(
                            bottom: -2,
                            right: -2,
                            child: Container(
                              padding: const EdgeInsets.all(2),
                              decoration: const BoxDecoration(
                                color: HomeEaseTheme.surface,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                HomeEaseIcons.verified,
                                size: 20,
                                color: HomeEaseTheme.statusVerified,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  worker.name,
                                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                                        color: HomeEaseTheme.textPrimary,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: -0.3,
                                      ),
                                ),
                              ),
                              if (worker.isVerified)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: HomeEaseTheme.surfaceHigh,
                                    borderRadius: BorderRadius.circular(HomeEaseTheme.radiusSmall),
                                    border: Border.all(color: const Color(0xFF99F6E4), width: 1),
                                  ),
                                  child: const Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(HomeEaseIcons.verified, size: 12, color: HomeEaseTheme.brand),
                                      SizedBox(width: 4),
                                      Text(
                                        'VERIFIED',
                                        style: TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w800,
                                          color: HomeEaseTheme.brand,
                                          letterSpacing: 0.3,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 5),
                          Row(
                            children: [
                              Icon(
                                LocalizationService.getCategoryIcon(worker.role),
                                size: 16,
                                color: LocalizationService.getCategoryColor(worker.role),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                isUrdu ? LocalizationService.tr(worker.role.toLowerCase()) : worker.role,
                                style: const TextStyle(
                                  color: HomeEaseTheme.brand,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Wrap(
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 8,
                            children: [
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(HomeEaseIcons.locationOn, size: 14, color: HomeEaseTheme.textSecondary),
                                  const SizedBox(width: 4),
                                  Text(
                                    worker.location,
                                    style: const TextStyle(color: HomeEaseTheme.textSecondary, fontSize: 12),
                                  ),
                                ],
                              ),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(HomeEaseIcons.star, fill: 1, size: 16, color: HomeEaseTheme.starRating),
                                  const SizedBox(width: 2),
                                  Flexible(
                                    child: Text(
                                      '${worker.rating} (${worker.reviewsCount} reviews)',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: HomeEaseTheme.textPrimary,
                                        fontWeight: FontWeight.w700,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const Divider(height: 28, color: HomeEaseTheme.outline),
                Row(
                  children: [
                    Expanded(
                      child: _StatBadge(
                        label: isUrdu ? 'تجربہ' : 'Experience',
                        value: worker.experience,
                        icon: HomeEaseIcons.workHistory,
                      ),
                    ),
                    Container(height: 36, width: 1, color: HomeEaseTheme.outline),
                    Expanded(
                      child: _StatBadge(
                        label: isUrdu ? 'معاوضہ' : 'Hourly Rate',
                        value: worker.rate,
                        icon: HomeEaseIcons.payments,
                      ),
                    ),
                    Container(height: 36, width: 1, color: HomeEaseTheme.outline),
                    Expanded(
                      child: _StatBadge(
                        label: isUrdu ? 'دستیابی' : 'Availability',
                        value: worker.availability,
                        icon: HomeEaseIcons.eventAvailable,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ).animate().fadeIn(duration: 250.ms).slideY(begin: 0.04, end: 0),

          const SizedBox(height: 16),

          // 2. Trust & Verification Badge Bar
          HomeEaseCard(
            color: (worker.isVerified
                    ? HomeEaseTheme.brand
                    : HomeEaseTheme.statusPending)
                .withValues(alpha: 0.06),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: (worker.isVerified
                            ? HomeEaseTheme.brand
                            : HomeEaseTheme.statusPending)
                        .withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    worker.isVerified ? HomeEaseIcons.shield : HomeEaseIcons.hourglassTop,
                    color: worker.isVerified ? HomeEaseTheme.brand : HomeEaseTheme.statusPending,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        worker.isVerified
                            ? 'Admin & NADRA CNIC Verified'
                            : 'Verification ${worker.verificationStatus}',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: worker.isVerified ? HomeEaseTheme.brand : HomeEaseTheme.statusPending,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        worker.isVerified
                            ? 'CNIC (${worker.formattedCnic}) reviewed and approved by Admin.'
                            : 'Identity credentials are currently under review.',
                        style: const TextStyle(color: HomeEaseTheme.textSecondary, fontSize: 11),
                      ),
                    ],
                  ),
                ),
                Icon(
                  worker.isVerified ? HomeEaseIcons.checkCircle : HomeEaseIcons.info,
                  color: worker.isVerified ? HomeEaseTheme.statusVerified : HomeEaseTheme.statusPending,
                  size: 20,
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // 3. About & Bio Card
          HomeEaseCard(
            color: HomeEaseTheme.white,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SectionLabel('About Worker'),
                const SizedBox(height: 8),
                Text(
                  worker.description.isNotEmpty
                      ? worker.description
                      : 'Professional domestic worker operating across Abbottabad with verified service track record, punctuality, and client satisfaction.',
                  style: const TextStyle(
                    color: HomeEaseTheme.textPrimary,
                    fontSize: 13,
                    height: 1.5,
                  ),
                ),
                if (worker.skillTags.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  const SectionLabel('Skills & Specializations'),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: worker.skillTags.map((skill) {
                      return Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: HomeEaseTheme.cardDark.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(HomeEaseTheme.radiusSmall),
                          border: Border.all(color: HomeEaseTheme.outline),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(HomeEaseIcons.check, size: 14, color: HomeEaseTheme.brand),
                            const SizedBox(width: 4),
                            Text(
                              skill,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: HomeEaseTheme.brand,
                              ),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ],
            ),
          ),

          const SizedBox(height: 16),

          // 4. Transparent Rates Breakdown & Availability Card
          HomeEaseCard(
            color: HomeEaseTheme.white,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SectionLabel('Pricing & Availability'),
                const SizedBox(height: 10),
                _PricingRow(label: 'Standard Hourly Rate', price: worker.rateStr),
                _PricingRow(
                  label: 'Full Day Estimate (8 Hours)',
                  price: worker.hourlyRate > 0
                      ? 'PKR ${(worker.hourlyRate * 8).toInt()}'
                      : 'Quoted on booking',
                ),
                _PricingRow(
                  label: 'Experience',
                  price: worker.experience,
                ),
                _PricingRow(
                  label: 'Current Status',
                  price: worker.availabilityStatus,
                  isLast: worker.availabilitySlots.isEmpty,
                ),
                if (worker.availabilitySlots.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: worker.availabilitySlots
                        .map(
                          (day) => Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 5),
                            decoration: BoxDecoration(
                              color: HomeEaseTheme.brand.withValues(alpha: 0.08),
                              borderRadius: BorderRadius.circular(HomeEaseTheme.radiusSmall),
                              border: Border.all(
                                color:
                                    HomeEaseTheme.brand.withValues(alpha: 0.25),
                              ),
                            ),
                            child: Text(
                              day,
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: HomeEaseTheme.brand,
                              ),
                            ),
                          ),
                        )
                        .toList(),
                  ),
                ],
              ],
            ),
          ),

          const SizedBox(height: 16),

          // 5. Authentic Client Reviews Section
          HomeEaseCard(
            color: HomeEaseTheme.white,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Expanded(child: SectionLabel('Client Reviews')),
                    Row(
                      children: [
                        const Icon(HomeEaseIcons.star, fill: 1, size: 16, color: HomeEaseTheme.starRating),
                        const SizedBox(width: 4),
                        Text(
                          '${worker.rating} / 5.0',
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: HomeEaseTheme.brand),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (_isLoadingReviews)
                  const Center(
                    child: Padding(
                      padding: EdgeInsets.symmetric(vertical: 16),
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  )
                else if (_liveReviews.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Text(
                      'No verified client reviews yet for this worker.',
                      style: TextStyle(fontSize: 12.5, color: HomeEaseTheme.muted),
                    ),
                  )
                else
                  ..._liveReviews.asMap().entries.map((entry) {
                    final idx = entry.key;
                    final r = entry.value;
                    final isLast = idx == _liveReviews.length - 1;
                    final dateStr =
                        '${r.createdAt.day}/${r.createdAt.month}/${r.createdAt.year}';
                    final clientShort = r.householdId.length > 6
                        ? r.householdId.substring(0, 6)
                        : r.householdId;
                    return Padding(
                      padding: EdgeInsets.only(bottom: isLast ? 0 : 14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Verified Household ($clientShort)',
                                style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 13,
                                    color: HomeEaseTheme.textPrimary),
                              ),
                              Text(
                                dateStr,
                                style: const TextStyle(
                                    fontSize: 11,
                                    color: HomeEaseTheme.textSecondary),
                              ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Row(
                            children: List.generate(
                              r.rating.clamp(1, 5),
                              (_) => const Icon(HomeEaseIcons.star, fill: 1,
                                  size: 13, color: HomeEaseTheme.starRating),
                            ),
                          ),
                          if (r.comment.trim().isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Text(
                              r.comment,
                              style: const TextStyle(
                                  fontSize: 12,
                                  color: HomeEaseTheme.text,
                                  height: 1.4),
                            ),
                          ],
                          if (!isLast)
                            const Divider(
                                height: 18, color: HomeEaseTheme.outline),
                        ],
                      ),
                    );
                  }),
              ],
            ),
          ),

          const SizedBox(height: 8),
        ],
      ),
    );
  }
}

class _StatBadge extends StatelessWidget {
  const _StatBadge({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(7),
          decoration: BoxDecoration(
            color: HomeEaseTheme.card,
            borderRadius: BorderRadius.circular(HomeEaseTheme.radiusSmall),
            border: Border.all(color: HomeEaseTheme.outline.withValues(alpha: 0.6)),
          ),
          child: Icon(icon, size: 18, color: HomeEaseTheme.brand),
        ),
        const SizedBox(height: 6),
        Text(
          value,
          textAlign: TextAlign.center,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 13,
            color: HomeEaseTheme.textPrimary,
            letterSpacing: -0.1,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: const TextStyle(
            fontSize: 11,
            color: HomeEaseTheme.textSecondary,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}

class _PricingRow extends StatelessWidget {
  const _PricingRow({
    required this.label,
    required this.price,
    this.isLast = false,
  });

  final String label;
  final String price;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: isLast ? 0 : 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Row(
              children: [
                Container(
                  width: 6,
                  height: 6,
                  decoration: const BoxDecoration(
                    color: HomeEaseTheme.brand,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    label,
                    style: const TextStyle(
                      fontSize: 13,
                      color: HomeEaseTheme.textSecondary,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            price,
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 13,
              color: HomeEaseTheme.textPrimary,
              letterSpacing: -0.1,
            ),
          ),
        ],
      ),
    );
  }
}

