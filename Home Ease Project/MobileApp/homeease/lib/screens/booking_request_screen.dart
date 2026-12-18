import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/worker_profile.dart';
import '../services/booking_repository.dart';
import '../services/localization_service.dart';
import '../services/supabase_auth_service.dart';
import '../theme/home_ease_theme.dart';
import '../widgets/app_scaffold.dart';
import '../widgets/home_ease_widgets.dart';
import '../widgets/animated_scale_button.dart';
import '../widgets/flow_widgets.dart';
import '../theme/home_ease_motion.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../theme/home_ease_icons.dart';

class BookingRequestScreen extends StatefulWidget {
  const BookingRequestScreen({
    super.key,
    required this.worker,
    required this.onBack,
    required this.onSubmit,
    this.roleBadge,
    this.onToggleLanguage,
    this.onOpenNotifications,
    this.unreadNotificationsCount,
    this.onLogout,
  });

  final WorkerProfile worker;
  final VoidCallback onBack;
  final ValueChanged<Booking> onSubmit;
  final String? roleBadge;
  final VoidCallback? onToggleLanguage;
  final VoidCallback? onOpenNotifications;
  final int? unreadNotificationsCount;
  final VoidCallback? onLogout;

  @override
  State<BookingRequestScreen> createState() => _BookingRequestScreenState();
}

class _BookingRequestScreenState extends State<BookingRequestScreen> {
  final TextEditingController _addressController = TextEditingController();
  final TextEditingController _notesController = TextEditingController();
  DateTime? _selectedDate;
  TimeOfDay? _selectedStartTime;
  TimeOfDay? _selectedEndTime;

  bool _isSubmitting = false;
  bool _isCheckingConflict = false;
  bool? _hasConflict;
  String? _conflictMessage;

  /// Wizard state: 0 = when, 1 = details, 2 = review.
  int _step = 0;
  bool _stepForward = true;
  Booking? _created;
  bool _finished = false;
  Timer? _successTimer;

  @override
  void dispose() {
    _successTimer?.cancel();
    _addressController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  double _getHourlyRate() {
    if (widget.worker.hourlyRate > 0) return widget.worker.hourlyRate;
    final digitsOnly = widget.worker.rate.replaceAll(RegExp(r'[^0-9.]'), '');
    return double.tryParse(digitsOnly) ?? 1500.0;
  }

  double? _calculateDynamicAmount() {
    if (_selectedStartTime == null || _selectedEndTime == null) return null;
    final sMin = _selectedStartTime!.hour * 60 + _selectedStartTime!.minute;
    final eMin = _selectedEndTime!.hour * 60 + _selectedEndTime!.minute;
    if (eMin <= sMin) return null;
    return BookingConflictEngine.calculateTotalAmount(
      start: _selectedStartTime!,
      end: _selectedEndTime!,
      hourlyRate: _getHourlyRate(),
    );
  }

  Future<void> _checkSlotAvailability() async {
    if (_selectedDate == null || _selectedStartTime == null || _selectedEndTime == null) return;
    final sMin = _selectedStartTime!.hour * 60 + _selectedStartTime!.minute;
    final eMin = _selectedEndTime!.hour * 60 + _selectedEndTime!.minute;
    if (sMin >= eMin) {
      setState(() {
        _hasConflict = true;
        _conflictMessage = 'Start time must be strictly before end time.';
      });
      return;
    }

    setState(() => _isCheckingConflict = true);
    try {
      final conflict = await BookingRepository().hasConflict(
        workerId: widget.worker.id,
        date: _selectedDate!,
        startTime: _selectedStartTime!,
        endTime: _selectedEndTime!,
      );
      if (mounted) {
        setState(() {
          _hasConflict = conflict;
          _conflictMessage = conflict
              ? 'Worker already has an existing booking during this slot on ${BookingRepository.formatDate(_selectedDate!)}.'
              : null;
        });
      }
    } catch (_) {
    } finally {
      if (mounted) setState(() => _isCheckingConflict = false);
    }
  }

  Future<void> _pickDate() async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate ?? DateTime.now().add(const Duration(days: 1)),
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 30)),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.dark(
              primary: HomeEaseTheme.coral,
              onPrimary: HomeEaseTheme.white,
              surface: HomeEaseTheme.surface,
              onSurface: HomeEaseTheme.onDark,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      setState(() {
        _selectedDate = picked;
      });
      _checkSlotAvailability();
    }
  }

  Future<void> _pickTime(bool isStart) async {
    final TimeOfDay? picked = await showTimePicker(
      context: context,
      initialTime: isStart
          ? (_selectedStartTime ?? const TimeOfDay(hour: 9, minute: 0))
          : (_selectedEndTime ?? const TimeOfDay(hour: 12, minute: 0)),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.dark(
              primary: HomeEaseTheme.coral,
              onPrimary: HomeEaseTheme.white,
              surface: HomeEaseTheme.surface,
              onSurface: HomeEaseTheme.onDark,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      setState(() {
        if (isStart) {
          _selectedStartTime = picked;
        } else {
          _selectedEndTime = picked;
        }
      });
      _checkSlotAvailability();
    }
  }

  Future<void> _submitBooking() async {
    if (_isSubmitting || _created != null) return;

    final isUrdu = LocalizationService.isUrdu;
    if (_selectedDate == null ||
        _selectedStartTime == null ||
        _selectedEndTime == null ||
        _addressController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isUrdu
                ? 'براہ کرم تاریخ، اوقات اور پتہ درج کریں۔'
                : 'Please select date, time slots, and fill in the address.',
          ),
        ),
      );
      return;
    }

    final sMin = _selectedStartTime!.hour * 60 + _selectedStartTime!.minute;
    final eMin = _selectedEndTime!.hour * 60 + _selectedEndTime!.minute;
    if (sMin >= eMin) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isUrdu
                ? 'شروع کا وقت ختم ہونے سے پہلے ہونا چاہیے۔'
                : 'Start time must be strictly before end time.',
          ),
        ),
      );
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      final rateVal = _getHourlyRate();
      final dynamicTotal = BookingConflictEngine.calculateTotalAmount(
        start: _selectedStartTime!,
        end: _selectedEndTime!,
        hourlyRate: rateVal,
      );

      final auth = SupabaseAuthService();
      final householdId = auth.currentUser?.id ??
          auth.client?.auth.currentUser?.id ??
          '00000000-0000-0000-0000-000000000001';

      final newBooking = Booking(
        id: 'booking_${DateTime.now().millisecondsSinceEpoch}',
        householdId: householdId,
        workerId: widget.worker.id,
        serviceCategoryId: widget.worker.role,
        bookingDate: _selectedDate!,
        startTime: _selectedStartTime!,
        endTime: _selectedEndTime!,
        address: _addressController.text.trim(),
        notes: _notesController.text.trim(),
        agreedAmount: dynamicTotal,
        status: 'Pending',
        createdAt: DateTime.now(),
      );

      final created = await BookingRepository().createBooking(newBooking);
      if (!mounted) return;

      // Celebrate with a success check, then move on to bookings.
      setState(() => _created = created);
      _successTimer = Timer(const Duration(milliseconds: 2400), _finish);
    } on BookingConflictException catch (e) {
      if (!mounted) return;
      setState(() {
        _hasConflict = true;
        _conflictMessage = e.message;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: HomeEaseTheme.statusConflict,
          content: Row(
            children: [
              const Icon(HomeEaseIcons.warning, color: Colors.white),
              const SizedBox(width: 8),
              Expanded(child: Text(e.message)),
            ],
          ),
          duration: const Duration(seconds: 4),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Booking error: $e')),
      );
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  bool _sameDay(DateTime? a, DateTime b) =>
      a != null && a.year == b.year && a.month == b.month && a.day == b.day;

  bool get _whenValid {
    if (_selectedDate == null || _selectedStartTime == null || _selectedEndTime == null) return false;
    final sMin = _selectedStartTime!.hour * 60 + _selectedStartTime!.minute;
    final eMin = _selectedEndTime!.hour * 60 + _selectedEndTime!.minute;
    return eMin > sMin && _hasConflict != true && !_isCheckingConflict;
  }

  bool get _detailsValid => _addressController.text.trim().isNotEmpty;

  void _goToStep(int step) {
    HapticFeedback.selectionClick();
    FocusScope.of(context).unfocus();
    setState(() {
      _stepForward = step > _step;
      _step = step;
    });
  }

  void _handleBack() {
    if (_created != null) {
      _finish();
    } else if (_step > 0) {
      _goToStep(_step - 1);
    } else {
      widget.onBack();
    }
  }

  void _finish() {
    final created = _created;
    if (created == null || _finished) return;
    _finished = true;
    _successTimer?.cancel();
    widget.onSubmit(created);
  }

  Widget _choice({
    required String label,
    required bool selected,
    required VoidCallback onTap,
    IconData? icon,
  }) {
    return AnimatedScaleTap(
      onTap: () {
        HapticFeedback.lightImpact();
        onTap();
      },
      child: AnimatedContainer(
        duration: HomeEaseMotion.duration(context, HomeEaseTheme.animNormal),
        curve: HomeEaseTheme.curveEmphasized,
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: selected ? HomeEaseTheme.coral : HomeEaseTheme.surfaceHigh,
          borderRadius: BorderRadius.circular(HomeEaseTheme.radiusTile),
        ),
        alignment: Alignment.center,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 16, color: selected ? Colors.white : HomeEaseTheme.onDark),
              const SizedBox(width: 6),
            ],
            Flexible(
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: selected ? Colors.white : HomeEaseTheme.onDark,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _stepTitle(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Text(text, style: HomeEaseTheme.serif(size: 24, weight: FontWeight.w600)),
      );

  Widget _fieldLabel(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 8, top: 4),
        child: Text(
          text,
          style: const TextStyle(color: HomeEaseTheme.onDarkMuted, fontSize: 12.5, fontWeight: FontWeight.w600),
        ),
      );

  Widget _buildWhenStep(bool isUrdu, String startTimeText, String endTimeText, double? durationHours) {
    final now = DateTime.now();
    final tomorrow = now.add(const Duration(days: 1));
    final isCustom = _selectedDate != null && !_sameDay(_selectedDate, now) && !_sameDay(_selectedDate, tomorrow);
    final loc = MaterialLocalizations.of(context);
    bool slot(int s, int e) =>
        _selectedStartTime?.hour == s &&
        _selectedStartTime?.minute == 0 &&
        _selectedEndTime?.hour == e &&
        _selectedEndTime?.minute == 0;
    void setSlot(int s, int e) {
      setState(() {
        _selectedStartTime = TimeOfDay(hour: s, minute: 0);
        _selectedEndTime = TimeOfDay(hour: e, minute: 0);
      });
      _checkSlotAvailability();
    }

    return Column(
      key: const ValueKey('booking-step-when'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _stepTitle(isUrdu ? 'کب آنا ہے؟' : 'When do you need them?'),
        _fieldLabel(isUrdu ? 'دن' : 'Day'),
        Row(
          children: [
            Expanded(
              child: _choice(
                label: isUrdu ? 'آج' : 'Today',
                selected: _sameDay(_selectedDate, now),
                onTap: () {
                  setState(() => _selectedDate = now);
                  _checkSlotAvailability();
                },
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _choice(
                label: isUrdu ? 'کل' : 'Tomorrow',
                selected: _sameDay(_selectedDate, tomorrow),
                onTap: () {
                  setState(() => _selectedDate = tomorrow);
                  _checkSlotAvailability();
                },
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _choice(
                label: isCustom ? loc.formatShortMonthDay(_selectedDate!) : (isUrdu ? 'دیگر' : 'Custom'),
                icon: HomeEaseIcons.calendarMonth,
                selected: isCustom,
                onTap: _pickDate,
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        _fieldLabel(isUrdu ? 'وقت' : 'Time'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _choice(
              label: isUrdu ? 'صبح (9-12)' : 'Morning (9 AM - 12 PM)',
              selected: slot(9, 12),
              onTap: () => setSlot(9, 12),
            ),
            _choice(
              label: isUrdu ? 'دوپہر (2-5)' : 'Afternoon (2 PM - 5 PM)',
              selected: slot(14, 17),
              onTap: () => setSlot(14, 17),
            ),
            _choice(
              label: isUrdu ? 'مکمل دن (9-5)' : 'Full Day (9 AM - 5 PM)',
              selected: slot(9, 17),
              onTap: () => setSlot(9, 17),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _choice(
                label: startTimeText,
                icon: HomeEaseIcons.accessTime,
                selected: false,
                onTap: () => _pickTime(true),
              ),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 8),
              child: Icon(HomeEaseIcons.arrowForward, size: 18, color: HomeEaseTheme.onDarkMuted),
            ),
            Expanded(
              child: _choice(
                label: endTimeText,
                icon: HomeEaseIcons.accessTime,
                selected: false,
                onTap: () => _pickTime(false),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        AnimatedSize(
          duration: HomeEaseMotion.duration(context, HomeEaseTheme.animNormal),
          curve: HomeEaseTheme.curveEmphasized,
          child: _buildAvailabilityBanner(isUrdu, startTimeText, endTimeText, durationHours),
        ),
      ],
    );
  }

  Widget _buildAvailabilityBanner(bool isUrdu, String startTimeText, String endTimeText, double? durationHours) {
    if (_isCheckingConflict) {
      return Semantics(
        container: true,
        liveRegion: true,
        label: isUrdu ? 'دستیابی چیک کی جا رہی ہے' : 'Checking slot availability',
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: HomeEaseTheme.surfaceHigh,
            borderRadius: BorderRadius.circular(HomeEaseTheme.radiusSmall),
          ),
          child: Row(
            children: [
              const SizedBox(
                width: 14,
                height: 14,
                child: CircularProgressIndicator(strokeWidth: 2, color: HomeEaseTheme.coral),
              ),
              const SizedBox(width: 10),
              Text(
                isUrdu ? 'دستیابی چیک کی جا رہی ہے...' : 'Checking slot availability...',
                style: const TextStyle(fontSize: 12, color: HomeEaseTheme.onDarkMuted),
              ),
            ],
          ),
        ),
      ).animate().fadeIn(duration: 150.ms);
    }
    if (_hasConflict == true) {
      final msg = _conflictMessage ??
          (isUrdu ? 'یہ وقت پہلے سے کسی بکنگ کے ساتھ تصادم کر رہا ہے۔' : 'Time slot overlaps with an existing booking.');
      return Semantics(
        container: true,
        liveRegion: true,
        label: msg,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: HomeEaseTheme.surfaceHigh,
            borderRadius: BorderRadius.circular(HomeEaseTheme.radiusTile),
            border: Border.all(color: HomeEaseTheme.statusConflict.withValues(alpha: 0.4)),
          ),
          child: Row(
            children: [
              const Icon(HomeEaseIcons.error, color: HomeEaseTheme.statusConflict, size: 22),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  msg,
                  style: const TextStyle(fontSize: 12.5, color: HomeEaseTheme.statusConflict, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
        ),
      ).animate().fadeIn(duration: 200.ms).shake(duration: 300.ms, hz: 4);
    }
    if (_hasConflict == false && durationHours != null && durationHours > 0) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: HomeEaseTheme.surfaceHigh,
          borderRadius: BorderRadius.circular(HomeEaseTheme.radiusTile),
          border: Border.all(color: HomeEaseTheme.statusVerified.withValues(alpha: 0.4)),
        ),
        child: Row(
          children: [
            const Icon(HomeEaseIcons.checkCircle, color: HomeEaseTheme.statusVerified, size: 22),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                isUrdu
                    ? 'وقت دستیاب ہے: ${durationHours.toStringAsFixed(1)} گھنٹے ($startTimeText - $endTimeText)'
                    : 'Slot available: ${durationHours.toStringAsFixed(1)} hrs ($startTimeText - $endTimeText)',
                style: const TextStyle(fontSize: 12.5, color: HomeEaseTheme.statusVerified, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
      ).animate().fadeIn(duration: 200.ms).scale(begin: const Offset(0.96, 0.96), curve: Curves.easeOutBack);
    }
    return const SizedBox(width: double.infinity);
  }

  Widget _buildDetailsStep(bool isUrdu) {
    return Column(
      key: const ValueKey('booking-step-details'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _stepTitle(isUrdu ? 'کہاں آنا ہے؟' : 'Where should they come?'),
        _fieldLabel(isUrdu ? 'پتہ' : 'Address'),
        TextField(
          controller: _addressController,
          textInputAction: TextInputAction.next,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            hintText: isUrdu
                ? 'سروس کا پتہ (مثلاً مکان 4، گلی 2، منڈیان، ایبٹ آباد)'
                : 'Service Address (e.g. House 4, Lane 2, Mandian, Abbottabad)',
            prefixIcon: const Icon(HomeEaseIcons.locationOn, color: HomeEaseTheme.coral),
          ),
        ),
        const SizedBox(height: 16),
        _fieldLabel(isUrdu ? 'ہدایات (اختیاری)' : 'Notes (optional)'),
        TextField(
          controller: _notesController,
          maxLines: 3,
          decoration: InputDecoration(
            hintText: isUrdu
                ? 'ورکر کے لیے ہدایات یا رسائی کی تفصیلات'
                : 'Notes for worker (special instructions or access details)',
          ),
        ),
      ],
    );
  }

  Widget _reviewRow(IconData icon, String label, String value, int step) {
    return InkWell(
      borderRadius: BorderRadius.circular(HomeEaseTheme.radiusSmall),
      onTap: () => _goToStep(step),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 20, color: HomeEaseTheme.coral),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: const TextStyle(color: HomeEaseTheme.onDarkMuted, fontSize: 12)),
                  const SizedBox(height: 2),
                  Text(value, style: const TextStyle(color: HomeEaseTheme.onDark, fontSize: 14, fontWeight: FontWeight.w600)),
                ],
              ),
            ),
            const Icon(HomeEaseIcons.edit, size: 16, color: HomeEaseTheme.onDarkMuted),
          ],
        ),
      ),
    );
  }

  Widget _buildReviewStep(bool isUrdu, String startTimeText, String endTimeText, double? amount, double? hours, int hourlyRate) {
    final loc = MaterialLocalizations.of(context);
    final notes = _notesController.text.trim();
    return Column(
      key: const ValueKey('booking-step-review'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _stepTitle(isUrdu ? 'ایک نظر دیکھ لیں' : 'Check and send'),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: HomeEaseTheme.surface,
            borderRadius: BorderRadius.circular(HomeEaseTheme.radiusCard),
          ),
          child: Column(
            children: [
              _reviewRow(
                HomeEaseIcons.event,
                isUrdu ? 'تاریخ اور وقت' : 'Date & time',
                _selectedDate == null
                    ? '-'
                    : '${loc.formatMediumDate(_selectedDate!)} · $startTimeText – $endTimeText',
                0,
              ),
              const Divider(height: 1, color: HomeEaseTheme.hairline),
              _reviewRow(HomeEaseIcons.locationOn, isUrdu ? 'پتہ' : 'Address', _addressController.text.trim(), 1),
              if (notes.isNotEmpty) ...[
                const Divider(height: 1, color: HomeEaseTheme.hairline),
                _reviewRow(HomeEaseIcons.stickyNote2, isUrdu ? 'ہدایات' : 'Notes', notes, 1),
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (amount != null && hours != null && hours > 0)
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: HomeEaseTheme.pine,
              borderRadius: BorderRadius.circular(HomeEaseTheme.radiusCard),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isUrdu ? 'کل متوقع رقم' : 'Total Estimated Amount',
                        style: const TextStyle(fontSize: 12, color: Colors.white70, fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'PKR ${amount.toInt()}',
                        style: HomeEaseTheme.serif(size: 28, weight: FontWeight.w600, color: Colors.white),
                      ),
                    ],
                  ),
                ),
                Text(
                  isUrdu
                      ? '${hours.toStringAsFixed(1)} گھنٹے @ Rs. $hourlyRate/hr'
                      : '${hours.toStringAsFixed(1)} hrs @ Rs. $hourlyRate/hr',
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.white70),
                ),
              ],
            ),
          ),
        const SizedBox(height: 10),
        Text(
          isUrdu
              ? 'ورکر کے قبول کرنے تک کوئی ادائیگی نہیں ہوگی۔'
              : 'Nothing is charged until the worker accepts.',
          style: const TextStyle(color: HomeEaseTheme.onDarkMuted, fontSize: 12.5),
        ),
      ],
    );
  }

  Widget _buildSuccess(bool isUrdu) {
    return Column(
      key: const ValueKey('booking-success'),
      children: [
        const SizedBox(height: 40),
        const SuccessCheck(size: 110),
        const SizedBox(height: 22),
        Text(
          isUrdu ? 'درخواست بھیج دی گئی' : 'Request sent',
          textAlign: TextAlign.center,
          style: HomeEaseTheme.serif(size: 28, weight: FontWeight.w600),
        ),
        const SizedBox(height: 8),
        Text(
          isUrdu
              ? '${widget.worker.name} کے قبول کرنے پر ہم آپ کو مطلع کریں گے۔'
              : "We'll let you know as soon as ${widget.worker.name} accepts.",
          textAlign: TextAlign.center,
          style: const TextStyle(color: HomeEaseTheme.onDarkMuted, fontSize: 14, height: 1.4),
        ),
        const SizedBox(height: 28),
        HomeEaseButton(
          label: isUrdu ? 'میری بکنگز دیکھیں' : 'View my bookings',
          icon: HomeEaseIcons.arrowForward,
          onPressed: _finish,
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final isUrdu = LocalizationService.isUrdu;
    final worker = widget.worker;
    final startTimeText = _selectedStartTime == null
        ? (isUrdu ? 'شروع کا وقت' : 'Start time')
        : _selectedStartTime!.format(context);
    final endTimeText = _selectedEndTime == null
        ? (isUrdu ? 'ختم ہونے کا وقت' : 'End time')
        : _selectedEndTime!.format(context);

    final dynamicAmount = _calculateDynamicAmount();
    final durationHours = (_selectedStartTime != null && _selectedEndTime != null)
        ? ((_selectedEndTime!.hour * 60 + _selectedEndTime!.minute) -
                (_selectedStartTime!.hour * 60 + _selectedStartTime!.minute)) /
            60.0
        : null;
    final hourlyRate = _getHourlyRate().toInt();

    final stepLabels = isUrdu ? const ['وقت', 'پتہ', 'جائزہ'] : const ['When', 'Details', 'Review'];
    final Widget stepBody = _created != null
        ? _buildSuccess(isUrdu)
        : switch (_step) {
            0 => _buildWhenStep(isUrdu, startTimeText, endTimeText, durationHours),
            1 => _buildDetailsStep(isUrdu),
            _ => _buildReviewStep(isUrdu, startTimeText, endTimeText, dynamicAmount, durationHours, hourlyRate),
          };

    final bool canAdvance = switch (_step) {
      0 => _whenValid,
      1 => _detailsValid,
      _ => !_isSubmitting,
    };
    final String nextLabel = _step < 2
        ? (isUrdu ? 'آگے' : 'Next')
        : (_isSubmitting
            ? (isUrdu ? 'تصدیق ہو رہی ہے...' : 'Validating slot...')
            : (isUrdu ? 'بکنگ کی درخواست جمع کروائیں' : 'Submit Booking Request'));

    final rtl = Directionality.of(context) == TextDirection.rtl ? -1.0 : 1.0;
    final dx = (_stepForward ? 0.12 : -0.12) * rtl;

    return PopScope(
      canPop: _step == 0 && _created == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _handleBack();
      },
      child: AppScaffold(
        title: isUrdu ? 'بکنگ کی درخواست' : 'Request Booking',
        subtitle: isUrdu ? 'تین آسان مراحل۔' : 'Three quick steps.',
        onBack: _handleBack,
        roleBadge: widget.roleBadge,
        onToggleLanguage: widget.onToggleLanguage,
        onOpenNotifications: widget.onOpenNotifications,
        unreadNotificationsCount: widget.unreadNotificationsCount,
        onLogout: widget.onLogout,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Compact worker summary, shown on every step.
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: HomeEaseTheme.surface,
                borderRadius: BorderRadius.circular(HomeEaseTheme.radiusCard),
              ),
              child: Row(
                children: [
                  WorkerAvatar(
                    circular: true,
                    size: 44,
                    imageUrl: worker.avatarUrl,
                    initials: worker.name.isNotEmpty ? worker.name[0] : 'W',
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          worker.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: HomeEaseTheme.onDark),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          isUrdu ? '${worker.role} • Rs. $hourlyRate فی گھنٹہ' : '${worker.role} • Rs. $hourlyRate/hr',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: HomeEaseTheme.onDarkMuted, fontSize: 12.5, fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            if (_created == null) ...[
              StepProgress(current: _step, total: 3, labels: stepLabels, isUrdu: isUrdu),
              const SizedBox(height: 22),
            ],
            AnimatedSwitcher(
              duration: HomeEaseMotion.duration(context, const Duration(milliseconds: 320)),
              switchInCurve: HomeEaseTheme.curveEmphasized,
              switchOutCurve: Curves.easeIn,
              layoutBuilder: (current, previous) => Stack(
                alignment: Alignment.topCenter,
                children: [...previous, if (current != null) current],
              ),
              transitionBuilder: (child, animation) {
                final incoming = child.key == stepBody.key;
                return FadeTransition(
                  opacity: animation,
                  child: SlideTransition(
                    position: Tween<Offset>(
                      begin: Offset(incoming ? dx : -dx, 0),
                      end: Offset.zero,
                    ).animate(animation),
                    child: child,
                  ),
                );
              },
              child: stepBody,
            ),
            if (_created == null) ...[
              const SizedBox(height: 26),
              Row(
                children: [
                  if (_step > 0) ...[
                    Expanded(
                      flex: _step == 2 ? 1 : 2,
                      child: HomeEaseButton(
                        label: isUrdu ? 'واپس' : 'Back',
                        isPrimary: false,
                        onPressed: () => _goToStep(_step - 1),
                      ),
                    ),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    flex: 3,
                    child: HomeEaseButton(
                      label: nextLabel,
                      icon: _step < 2 ? HomeEaseIcons.arrowForward : HomeEaseIcons.checkCircle,
                      onPressed: canAdvance
                          ? () {
                              if (_step < 2) {
                                _goToStep(_step + 1);
                              } else {
                                _submitBooking();
                              }
                            }
                          : null,
                    ),
                  ),
                ],
              ),
              if (_step == 0 && !_whenValid && _hasConflict != true) ...[
                const SizedBox(height: 10),
                Center(
                  child: Text(
                    isUrdu ? 'آگے بڑھنے کے لیے دن اور وقت چنیں' : 'Pick a day and a time to continue',
                    style: const TextStyle(color: HomeEaseTheme.onDarkMuted, fontSize: 12.5),
                  ),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}
