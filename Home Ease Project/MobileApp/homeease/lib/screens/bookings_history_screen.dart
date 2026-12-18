import 'package:flutter/material.dart';

import '../widgets/flow_widgets.dart';
import '../models/worker_profile.dart';
import '../services/booking_repository.dart';
import '../services/localization_service.dart';
import '../services/supabase_auth_service.dart';
import '../theme/home_ease_theme.dart';
import '../widgets/app_scaffold.dart';
import '../widgets/home_ease_widgets.dart';
import '../widgets/in_app_chat_sheet.dart';
import '../widgets/shimmer_loading.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../theme/home_ease_icons.dart';

class BookingsHistoryScreen extends StatefulWidget {
  const BookingsHistoryScreen({
    super.key,
    required this.bookings,
    required this.workers,
    this.onBack,
    required this.onSelectBooking,
    required this.onRateBooking,
    required this.onRaiseDispute,
    this.onRefresh,
    this.onStatusChanged,
    this.bottomNavigationBar,
    this.roleBadge,
    this.onToggleLanguage,
    this.onOpenNotifications,
    this.unreadNotificationsCount,
    this.onLogout,
  });

  final List<Booking> bookings;
  final List<WorkerProfile> workers;
  final VoidCallback? onBack;
  final ValueChanged<Booking> onSelectBooking;
  final ValueChanged<Booking> onRateBooking;
  final ValueChanged<Booking> onRaiseDispute;
  final Future<void> Function()? onRefresh;
  final ValueChanged<Booking>? onStatusChanged;
  final Widget? bottomNavigationBar;
  final String? roleBadge;
  final VoidCallback? onToggleLanguage;
  final VoidCallback? onOpenNotifications;
  final int? unreadNotificationsCount;
  final VoidCallback? onLogout;

  @override
  State<BookingsHistoryScreen> createState() => _BookingsHistoryScreenState();
}

class _BookingsHistoryScreenState extends State<BookingsHistoryScreen> {
  late List<Booking> _liveBookings;
  bool _isLoading = false;
  String _selectedFilter = 'All';

  final List<String> _filters = ['All', 'Active', 'Upcoming', 'Completed', 'Disputed'];

  @override
  void initState() {
    super.initState();
    _liveBookings = List.from(widget.bookings);
    _fetchLiveBookings();
  }

  @override
  void didUpdateWidget(BookingsHistoryScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.bookings != oldWidget.bookings) {
      _liveBookings = List.from(widget.bookings);
    }
  }

  List<Booking> get _filteredBookings {
    if (_selectedFilter == 'All') return _liveBookings;
    return _liveBookings.where((b) {
      final s = b.status.toLowerCase().replaceAll(' ', '_');
      if (_selectedFilter == 'Active') {
        return s == 'accepted' || s == 'in_progress';
      } else if (_selectedFilter == 'Upcoming') {
        return s == 'pending';
      } else if (_selectedFilter == 'Completed') {
        return s == 'completed';
      } else if (_selectedFilter == 'Disputed') {
        return s == 'disputed' || s == 'conflict';
      }
      return true;
    }).toList();
  }

  Future<void> _fetchLiveBookings() async {
    final auth = SupabaseAuthService();
    final user = auth.currentUser;
    if (user == null && widget.bookings.isNotEmpty) return;

    setState(() => _isLoading = true);
    try {
      final isWorker = (user?.role.toLowerCase() == 'worker') ||
          (widget.roleBadge?.toLowerCase() == 'worker');
      final effectiveId = user?.id ??
          (isWorker
              ? '00000000-0000-0000-0000-000000000010'
              : '00000000-0000-0000-0000-000000000001');

      final fresh = isWorker
          ? await BookingRepository().fetchBookingsForWorker(effectiveId)
          : await BookingRepository().fetchBookingsForHousehold(effectiveId);

      if (mounted && (user != null || (fresh.isNotEmpty && widget.bookings.isEmpty))) {
        setState(() {
          _liveBookings = fresh;
        });
      }
    } catch (e) {
      debugPrint('Error fetching live bookings in history screen: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _updateStatus(Booking booking, String newStatus) async {
    try {
      final updated = await BookingRepository().updateBookingStatus(booking.id, newStatus);
      if (!mounted) return;
      setState(() {
        final idx = _liveBookings.indexWhere((b) => IdMapping.matchesBooking(b.id, booking.id));
        if (idx != -1) {
          _liveBookings[idx] = updated;
        }
      });
      widget.onStatusChanged?.call(updated);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            LocalizationService.isUrdu
                ? 'بکنگ کی حیثیت $newStatus پر اپ ڈیٹ ہو گئی۔'
                : 'Booking status updated to $newStatus.',
          ),
        ),
      );
    } catch (e) {
      // The change was not saved: leave the booking as it was and say so.
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: HomeEaseTheme.statusConflict,
          content: Text(
            LocalizationService.isUrdu
                ? 'حیثیت تبدیل نہیں ہو سکی۔ براہ کرم دوبارہ کوشش کریں۔'
                : 'Could not update status to $newStatus: $e',
          ),
        ),
      );
    }
  }

  WorkerProfile _getWorker(String id, {String fallbackName = ''}) {
    return widget.workers.firstWhere(
      (w) => IdMapping.matchesWorker(w.id, id),
      orElse: () => WorkerProfile(
        id: id,
        name: fallbackName.trim().isNotEmpty ? fallbackName.trim() : 'Worker Unavailable',
        role: 'Service Worker',
        rating: 0,
        rate: 'Rate not set',
        experience: 'Not specified',
        availability: 'Unknown',
        location: 'Not specified',
        description: '',
        highlight: '',
      ),
    );
  }

  Color _getStatusColor(String status) {
    switch (status.toLowerCase().replaceAll(' ', '_')) {
      case 'pending':
        return HomeEaseTheme.statusPending;
      case 'accepted':
      case 'in_progress':
        return HomeEaseTheme.statusVerified;
      case 'completed':
        return HomeEaseTheme.statusVerified;
      case 'disputed':
      case 'conflict':
        return HomeEaseTheme.statusConflict;
      case 'cancelled':
      case 'rejected':
        return HomeEaseTheme.muted;
      default:
        return HomeEaseTheme.brand;
    }
  }

  String _formatStatus(String status) {
    if (!LocalizationService.isUrdu) return status;
    switch (status.toLowerCase().replaceAll(' ', '_')) {
      case 'pending':
        return 'زیر التواء';
      case 'accepted':
        return 'منظور شدہ';
      case 'in_progress':
        return 'جاری';
      case 'completed':
        return 'مکمل';
      case 'rejected':
        return 'مسترد';
      case 'cancelled':
        return 'منسوخ';
      case 'disputed':
      case 'conflict':
        return 'تنازعہ';
      default:
        return status;
    }
  }

  /// Position on the Requested → Accepted → Done → Paid timeline, or -1 for
  /// bookings that left the happy path (cancelled, rejected, disputed).
  int _timelineStep(Booking b) {
    final status = b.status.toLowerCase();
    final paid = const {'paid', 'released', 'confirmed'}.contains(b.paymentStatus.toLowerCase());
    return switch (status) {
      'pending' => 0,
      'accepted' || 'in_progress' || 'in progress' => 1,
      'completed' => paid ? 3 : 2,
      _ => -1,
    };
  }

  @override
  Widget build(BuildContext context) {
    final isUrdu = LocalizationService.isUrdu;
    final displayBookings = _filteredBookings;

    return AppScaffold(
      title: isUrdu ? 'آپ کی بکنگز' : 'Your bookings',
      subtitle: isUrdu
          ? 'حیثیت، معاہدے اور بکنگز دیکھیں اور سنبھالیں۔'
          : 'Track status, view agreements, and manage bookings.',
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
                child: CircularProgressIndicator(strokeWidth: 2, color: HomeEaseTheme.brand),
              ),
            ),
          IconButton(
            icon: const Icon(HomeEaseIcons.refresh, color: HomeEaseTheme.brand),
            onPressed: () async {
              await _fetchLiveBookings();
              if (widget.onRefresh != null) {
                await widget.onRefresh!();
              }
            },
            tooltip: isUrdu ? 'تازہ کریں' : 'Refresh bookings',
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Filter Tabs Segment
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: _filters.map((filter) {
                final isSelected = _selectedFilter == filter;
                return Padding(
                  padding: const EdgeInsets.only(right: 8, bottom: 12),
                  child: FilterChip(
                    selected: isSelected,
                    label: Text(
                      filter,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                        color: isSelected ? Colors.white : HomeEaseTheme.textPrimary,
                      ),
                    ),
                    backgroundColor: HomeEaseTheme.surface,
                    selectedColor: HomeEaseTheme.brand,
                    checkmarkColor: Colors.white,
                    side: BorderSide(
                      color: isSelected ? HomeEaseTheme.brand : HomeEaseTheme.outline,
                    ),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(HomeEaseTheme.radiusTile)),
                    onSelected: (bool val) {
                      setState(() => _selectedFilter = filter);
                    },
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 4),
          if (_isLoading && _liveBookings.isEmpty)
            Column(
              children: const [
                ShimmerJobCard(),
                ShimmerJobCard(),
                ShimmerJobCard(),
              ],
            )
          else if (displayBookings.isEmpty)
            Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 40),
                child: Column(
                  children: [
                    const Icon(
                      HomeEaseIcons.bookOnline,
                      size: 64,
                      color: HomeEaseTheme.cardDark,
                    ),
                    const SizedBox(height: 14),
                    Text(
                      isUrdu ? 'کوئی بکنگ نہیں ملی۔' : 'No bookings found.',
                      style: const TextStyle(
                        fontSize: 16,
                        color: HomeEaseTheme.muted,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 12),
                    ElevatedButton.icon(
                      onPressed: _fetchLiveBookings,
                      icon: const Icon(HomeEaseIcons.refresh, size: 16),
                      label: Text(isUrdu ? 'دوبارہ چیک کریں' : 'Check again'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: HomeEaseTheme.brand,
                        foregroundColor: Colors.white,
                        minimumSize: const Size(120, 48),
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            ...displayBookings.asMap().entries.map((entry) {
              final index = entry.key;
              final booking = entry.value;
              final worker = _getWorker(booking.workerId);
              final dateStr =
                  '${booking.bookingDate.day}/${booking.bookingDate.month}/${booking.bookingDate.year}';
              final timeStr =
                  '${booking.startTime.format(context)} - ${booking.endTime.format(context)}';
              final statusLower = booking.status.toLowerCase().replaceAll(' ', '_');

              return Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: HomeEaseCard(
                  color: HomeEaseTheme.white,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  worker.name,
                                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: -0.2,
                                      ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  worker.role,
                                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                        color: HomeEaseTheme.brand,
                                        fontWeight: FontWeight.w600,
                                      ),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: _getStatusColor(booking.status).withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(HomeEaseTheme.radiusSmall),
                              border: Border.all(
                                color: _getStatusColor(booking.status).withValues(alpha: 0.28),
                                width: 1,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 6,
                                  height: 6,
                                  decoration: BoxDecoration(
                                    color: _getStatusColor(booking.status),
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  _formatStatus(booking.status),
                                  style: TextStyle(
                                    color: _getStatusColor(booking.status),
                                    fontWeight: FontWeight.w800,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const Divider(height: 22, color: HomeEaseTheme.outline),
                      Wrap(
                        spacing: 18,
                        runSpacing: 6,
                        children: [
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(HomeEaseIcons.calendarToday, size: 16, color: HomeEaseTheme.muted),
                              const SizedBox(width: 8),
                              Text(dateStr, style: Theme.of(context).textTheme.bodySmall),
                            ],
                          ),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(HomeEaseIcons.accessTime, size: 16, color: HomeEaseTheme.muted),
                              const SizedBox(width: 8),
                              Text(timeStr, style: Theme.of(context).textTheme.bodySmall),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          const Icon(
                            HomeEaseIcons.locationOn,
                            size: 16,
                            color: HomeEaseTheme.muted,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              booking.address,
                              style: Theme.of(context).textTheme.bodySmall,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                      if (_timelineStep(booking) >= 0) ...[
                        const SizedBox(height: 16),
                        StatusTimeline(
                          steps: isUrdu
                              ? const ['درخواست', 'منظور', 'مکمل', 'ادا شدہ']
                              : const ['Requested', 'Accepted', 'Done', 'Paid'],
                          current: _timelineStep(booking),
                        ),
                      ],
                      if ((statusLower == 'accepted' || statusLower == 'in_progress') &&
                          widget.roleBadge?.toLowerCase() != 'worker') ...[
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(
                            color: HomeEaseTheme.brand.withValues(alpha: 0.05),
                            borderRadius: BorderRadius.circular(HomeEaseTheme.radiusSmall),
                            border: Border.all(color: HomeEaseTheme.brand.withValues(alpha: 0.18)),
                          ),
                          child: Row(
                            children: [
                              const Icon(HomeEaseIcons.security, size: 16, color: HomeEaseTheme.brand),
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  isUrdu ? 'سروس شروع OTP: ' : 'Start OTP: ',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 11, color: HomeEaseTheme.textSecondary, fontWeight: FontWeight.w600),
                                ),
                              ),
                              _ArrivalOtpText(
                                booking: booking,
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 2,
                                  color: HomeEaseTheme.brand,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  isUrdu ? 'آمد پر شیئر کریں' : 'Share on arrival',
                                  textAlign: TextAlign.end,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 10, color: HomeEaseTheme.statusVerified, fontWeight: FontWeight.w600),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 14),
                      const Divider(height: 24, color: HomeEaseTheme.outline),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Flexible(
                            child: Text(
                              isUrdu ? 'طے شدہ رقم' : 'Agreed Amount',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: HomeEaseTheme.textSecondary,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'PKR ${booking.agreedAmount.toStringAsFixed(0)}',
                            style: const TextStyle(
                              color: HomeEaseTheme.textPrimary,
                              fontWeight: FontWeight.w800,
                              fontSize: 17,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      // Action Buttons: responsive, bounded, never overflow
                      if (statusLower == 'pending') ...[
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton(
                                onPressed: () => _updateStatus(booking, 'Cancelled'),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: HomeEaseTheme.statusConflict,
                                  side: BorderSide(
                                    color: HomeEaseTheme.statusConflict.withValues(alpha: 0.4),
                                  ),
                                  backgroundColor: HomeEaseTheme.statusConflict.withValues(alpha: 0.06),
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
                                  minimumSize: const Size(0, 48),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(HomeEaseTheme.radiusSmall),
                                  ),
                                ),
                                child: Text(
                                  isUrdu ? 'منسوخ کریں' : 'Cancel',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: ElevatedButton.icon(
                                onPressed: () => widget.onSelectBooking(booking),
                                icon: const Icon(HomeEaseIcons.description, size: 16),
                                label: Text(
                                  isUrdu ? 'معاہدہ دیکھیں' : 'View Agreement',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                                ),
                                style: ElevatedButton.styleFrom(
                                  foregroundColor: Colors.white,
                                  backgroundColor: HomeEaseTheme.brand,
                                  elevation: 0,
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
                                  minimumSize: const Size(0, 48),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(HomeEaseTheme.radiusSmall),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ] else if (statusLower == 'accepted' || statusLower == 'in_progress') ...[
                        // One clear next step first, the rest as a compact secondary row.
                        if (widget.roleBadge?.toLowerCase() != 'worker') ...[
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton.icon(
                              onPressed: () => widget.onSelectBooking(booking),
                              icon: const Icon(HomeEaseIcons.verifiedUser, size: 18),
                              label: Text(
                                LocalizationService.tr('settlePayment'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5),
                              ),
                              style: ElevatedButton.styleFrom(
                                foregroundColor: Colors.white,
                                backgroundColor: HomeEaseTheme.brand,
                                elevation: 0,
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                                minimumSize: const Size(0, 48),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(HomeEaseTheme.radiusSmall),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                        ],
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                icon: const Icon(HomeEaseIcons.chatBubble, size: 16),
                                label: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                  isUrdu ? 'چیٹ' : 'Chat',
                                  maxLines: 1,
                                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
                                ),
                                ),
                                onPressed: () {
                                  final isWorkerView =
                                      (widget.roleBadge?.toLowerCase() == 'worker') ||
                                          (SupabaseAuthService().currentUser?.role.toLowerCase() == 'worker');
                                  InAppChatSheet.show(
                                    context,
                                    recipientId: isWorkerView ? booking.householdId : worker.id,
                                    bookingId: booking.id,
                                    recipientName: isWorkerView ? 'Household Employer' : worker.name,
                                    recipientRole: isWorkerView ? 'Household' : worker.role,
                                    recipientPhone: isWorkerView ? null : worker.phone,
                                    serviceContext: '${worker.role} Booking',
                                  );
                                },
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: HomeEaseTheme.brand,
                                  side: BorderSide(color: HomeEaseTheme.brand.withValues(alpha: 0.3)),
                                  backgroundColor: HomeEaseTheme.mintSoft,
                                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
                                  minimumSize: const Size(0, 48),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(HomeEaseTheme.radiusSmall),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: OutlinedButton.icon(
                                icon: const Icon(HomeEaseIcons.description, size: 16),
                                label: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                  isUrdu ? 'معاہدہ' : 'Agreement',
                                  maxLines: 1,
                                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
                                ),
                                ),
                                onPressed: () => widget.onSelectBooking(booking),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: HomeEaseTheme.brand,
                                  side: BorderSide(color: HomeEaseTheme.brand.withValues(alpha: 0.3)),
                                  backgroundColor: HomeEaseTheme.card,
                                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
                                  minimumSize: const Size(0, 48),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(HomeEaseTheme.radiusSmall),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: OutlinedButton.icon(
                            onPressed: () => widget.onRaiseDispute(booking),
                            icon: const Icon(HomeEaseIcons.reportProblem, size: 16),
                            label: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                              isUrdu ? 'تنازعہ درج کریں' : 'Dispute',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
                            ),
                            ),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: HomeEaseTheme.statusConflict,
                              side: BorderSide(color: HomeEaseTheme.statusConflict.withValues(alpha: 0.4)),
                              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
                              minimumSize: const Size(0, 48),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(HomeEaseTheme.radiusSmall),
                              ),
                            ),
                          ),
                            ),
                          ],
                        ),
                      ] else if (statusLower == 'completed') ...[
                        Row(
                          children: [
                            Expanded(
                              child: widget.roleBadge?.toLowerCase() == 'worker'
                                  ? OutlinedButton.icon(
                                      onPressed: () => widget.onSelectBooking(booking),
                                      icon: const Icon(HomeEaseIcons.description, size: 16),
                                      label: Text(
                                        isUrdu ? 'معاہدہ دیکھیں' : 'View Agreement',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                                      ),
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: HomeEaseTheme.brand,
                                        backgroundColor: HomeEaseTheme.card,
                                        side: const BorderSide(color: HomeEaseTheme.outline),
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
                                        minimumSize: const Size(0, 48),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(HomeEaseTheme.radiusSmall),
                                        ),
                                      ),
                                    )
                                  : ElevatedButton.icon(
                                      onPressed: () => widget.onRateBooking(booking),
                                      icon: const Icon(HomeEaseIcons.star, fill: 1, size: 16),
                                      label: Text(
                                        isUrdu ? 'درجہ بندی' : 'Rate',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                                      ),
                                      style: ElevatedButton.styleFrom(
                                        foregroundColor: HomeEaseTheme.brand,
                                        backgroundColor: HomeEaseTheme.accentLight,
                                        elevation: 0,
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
                                        minimumSize: const Size(0, 48),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(HomeEaseTheme.radiusSmall),
                                        ),
                                      ),
                                    ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: () => widget.onRaiseDispute(booking),
                                icon: const Icon(HomeEaseIcons.reportProblem, size: 16),
                                label: Text(
                                  isUrdu ? 'تنازعہ' : 'Dispute',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                                ),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: HomeEaseTheme.statusConflict,
                                  side: BorderSide(color: HomeEaseTheme.statusConflict.withValues(alpha: 0.4)),
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
                                  minimumSize: const Size(0, 48),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(HomeEaseTheme.radiusSmall),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ] else ...[
                        if (statusLower == 'disputed' || statusLower == 'conflict') ...[
                          Container(
                            width: double.infinity,
                            margin: const EdgeInsets.only(bottom: 10),
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            decoration: BoxDecoration(
                              color: HomeEaseTheme.statusConflict.withValues(alpha: 0.08),
                              borderRadius: BorderRadius.circular(HomeEaseTheme.radiusSmall),
                              border: Border.all(
                                color: HomeEaseTheme.statusConflict.withValues(alpha: 0.3),
                              ),
                            ),
                            child: Row(
                              children: [
                                const Icon(HomeEaseIcons.gavel,
                                    size: 16, color: HomeEaseTheme.statusConflict),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    isUrdu
                                        ? 'تنازعہ درج ہے — ایڈمن جائزہ لے رہا ہے'
                                        : 'Dispute Open — Under Admin Review',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: HomeEaseTheme.statusConflict,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            onPressed: () => widget.onSelectBooking(booking),
                            icon: const Icon(HomeEaseIcons.description, size: 16),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: HomeEaseTheme.brand,
                              backgroundColor: HomeEaseTheme.card,
                              side: const BorderSide(color: HomeEaseTheme.outline),
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                              minimumSize: const Size(0, 48),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(HomeEaseTheme.radiusSmall),
                              ),
                            ),
                            label: Text(
                              isUrdu ? 'معاہدہ دیکھیں' : 'View Agreement',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ).animate().fadeIn(duration: 250.ms, delay: (index * 40).ms).slideY(begin: 0.05, end: 0, curve: Curves.easeOutCubic);
            }),
        ],
      ),
    );
  }
}

/// Shows a booking's arrival code, loaded from the server when a backend is
/// connected (only the household may read it) or computed locally offline.
class _ArrivalOtpText extends StatefulWidget {
  const _ArrivalOtpText({required this.booking, required this.style});

  final Booking booking;
  final TextStyle style;

  @override
  State<_ArrivalOtpText> createState() => _ArrivalOtpTextState();
}

class _ArrivalOtpTextState extends State<_ArrivalOtpText> {
  String? _code;

  @override
  void initState() {
    super.initState();
    final repo = BookingRepository();
    if (repo.client == null) {
      _code = widget.booking.arrivalOtp;
    } else {
      repo.fetchArrivalOtp(widget.booking).then((code) {
        if (mounted) setState(() => _code = code ?? '----');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Text(_code ?? '····', style: widget.style);
  }
}
