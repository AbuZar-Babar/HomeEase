import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/localization_service.dart';
import '../theme/home_ease_theme.dart';
import '../widgets/app_scaffold.dart';
import '../widgets/home_ease_widgets.dart';
import '../theme/home_ease_icons.dart';
import '../theme/home_ease_motion.dart';
import '../widgets/animated_scale_button.dart';
import '../widgets/ui_kit.dart';

class WorkerAvailabilityScreen extends StatefulWidget {
  const WorkerAvailabilityScreen({
    super.key,
    required this.initialStatus,
    required this.initialSlots,
    this.verificationStatus = 'Verified',
    this.onBack,
    required this.onSave,
    this.bottomNavigationBar,
    this.roleBadge,
    this.onToggleLanguage,
    this.onOpenNotifications,
    this.unreadNotificationsCount,
    this.onLogout,
  });

  final String initialStatus;
  final List<String> initialSlots; // e.g. ['Mon', 'Tue', 'Wed', 'Thu', 'Fri']
  final String verificationStatus;
  final VoidCallback? onBack;
  final Function(String status, List<String> slots) onSave;
  final Widget? bottomNavigationBar;
  final String? roleBadge;
  final VoidCallback? onToggleLanguage;
  final VoidCallback? onOpenNotifications;
  final int? unreadNotificationsCount;
  final VoidCallback? onLogout;

  @override
  State<WorkerAvailabilityScreen> createState() => _WorkerAvailabilityScreenState();
}

class _WorkerAvailabilityScreenState extends State<WorkerAvailabilityScreen> {
  late String _currentStatus;
  late Set<String> _selectedSlots;

  final List<String> _daysOfWeek = [
    'Mon',
    'Tue',
    'Wed',
    'Thu',
    'Fri',
    'Sat',
    'Sun',
  ];

  final Map<String, String> _urduDays = {
    'Mon': 'پیر',
    'Tue': 'منگل',
    'Wed': 'بدھ',
    'Thu': 'جمعرات',
    'Fri': 'جمعہ',
    'Sat': 'ہفتہ',
    'Sun': 'اتوار',
  };

  @override
  void initState() {
    super.initState();
    _currentStatus = widget.initialStatus;
    _selectedSlots = Set.from(widget.initialSlots);
  }

  void _toggleDay(String day) {
    setState(() {
      if (_selectedSlots.contains(day)) {
        _selectedSlots.remove(day);
      } else {
        _selectedSlots.add(day);
      }
    });
  }

  void _setDays(Iterable<String> days) {
    HapticFeedback.selectionClick();
    setState(() => _selectedSlots = Set.from(days));
  }

  static const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri'];

  /// "Mon–Fri", "Mon, Wed, Sat", "Every day" or "No days selected".
  String _summary(bool isUrdu) {
    final days = _daysOfWeek.where(_selectedSlots.contains).toList();
    String name(String d) => isUrdu ? (_urduDays[d] ?? d) : d;
    if (days.isEmpty) return isUrdu ? 'کوئی دن منتخب نہیں' : 'No days selected';
    if (days.length == 7) return isUrdu ? 'ہر روز دستیاب' : 'Available every day';
    final idx = days.map(_daysOfWeek.indexOf).toList();
    final consecutive = idx.length > 2 && idx.last - idx.first == idx.length - 1;
    final text = consecutive ? '${name(days.first)}–${name(days.last)}' : days.map(name).join(isUrdu ? '، ' : ', ');
    return isUrdu ? 'دستیاب: $text' : 'Available $text';
  }

  @override
  Widget build(BuildContext context) {
    final isUrdu = LocalizationService.isUrdu;
    final verified = widget.verificationStatus == 'Verified';
    final pendingReview = widget.verificationStatus == 'PendingVerification';

    final statuses = [
      (
        value: 'Available today',
        title: isUrdu ? 'آج دستیاب ہے' : 'Available Today',
        hint: isUrdu ? 'گھرانے آپ کو ڈھونڈ کر بک کر سکتے ہیں۔' : 'Households can find and book you.',
        color: HomeEaseTheme.statusVerified,
        icon: HomeEaseIcons.eventAvailable,
      ),
      (
        value: 'Busy',
        title: isUrdu ? 'مصروف / بک شدہ' : 'Busy / Booked out',
        hint: isUrdu ? 'بک ہونے تک آپ تلاش میں نظر نہیں آئیں گے۔' : 'Hidden from search while you are booked out.',
        color: HomeEaseTheme.statusPending,
        icon: HomeEaseIcons.schedule,
      ),
      (
        value: 'Away',
        title: isUrdu ? 'چھٹی پر / غیر حاضر' : 'Away / On Leave',
        hint: isUrdu ? 'واپسی تک آپ تلاش میں نظر نہیں آئیں گے۔' : 'Hidden from search until you are back.',
        color: HomeEaseTheme.onDarkMuted,
        icon: HomeEaseIcons.flightTakeoff,
      ),
    ];

    return Directionality(
      textDirection: LocalizationService.direction,
      child: AppScaffold(
        title: isUrdu ? 'دستیابی کا انتظام' : 'Availability manager',
        subtitle: isUrdu ? 'اپنی موجودگی اور کام کے دن منتخب کریں' : 'Set your status and active work days.',
        onBack: widget.onBack,
        roleBadge: widget.roleBadge,
        onToggleLanguage: widget.onToggleLanguage,
        onOpenNotifications: widget.onOpenNotifications,
        unreadNotificationsCount: widget.unreadNotificationsCount,
        onLogout: widget.onLogout,
        bottomNavigationBar: widget.bottomNavigationBar,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Only shown when there is something to do about verification.
            if (!verified) ...[
              InfoBanner(
                icon: pendingReview ? HomeEaseIcons.hourglassTop : HomeEaseIcons.warning,
                title: pendingReview
                    ? (isUrdu ? 'تصدیق کا عمل جاری ہے' : 'Verification In-Review')
                    : (isUrdu ? 'پروفائل غیر تصدیق شدہ' : 'Profile Unverified'),
                message: pendingReview
                    ? (isUrdu ? 'ایڈمن آپ کی تفصیلات کا جائزہ لے رہا ہے۔' : 'Admin is reviewing your details.')
                    : (isUrdu
                        ? 'براہ کرم تصدیق کے لیے شناختی کارڈ جمع کرائیں۔'
                        : 'Please submit documents for verification.'),
              ),
              const SizedBox(height: 24),
            ],

            SectionLabel(isUrdu ? 'عمومی حالت' : 'General Status'),
            const SizedBox(height: 12),
            for (final st in statuses) ...[
              SelectCard(
                title: st.title,
                hint: st.hint,
                color: st.color,
                icon: st.icon,
                selected: _currentStatus == st.value,
                onTap: () => setState(() => _currentStatus = st.value),
              ),
              const SizedBox(height: 10),
            ],
            const SizedBox(height: 14),

            SectionLabel(isUrdu ? 'ہفتہ وار کام کے دن' : 'Weekly Work Days'),
            const SizedBox(height: 6),
            Text(
              isUrdu
                  ? 'وہ دن منتخب کریں جب آپ بکنگ کی درخواستیں وصول کرنے کے لیے تیار ہوں۔'
                  : 'Pick the days you are open to booking requests.',
              style: const TextStyle(color: HomeEaseTheme.onDarkMuted, fontSize: 13, height: 1.4),
            ),
            const SizedBox(height: 14),
            LayoutBuilder(
              builder: (context, c) {
                const gap = 6.0;
                final size = ((c.maxWidth - gap * 6) / 7).clamp(36.0, 52.0);
                return Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    for (final day in _daysOfWeek)
                      _DayToggle(
                        key: ValueKey('day_$day'),
                        label: isUrdu ? (_urduDays[day] ?? day) : day,
                        selected: _selectedSlots.contains(day),
                        size: size,
                        onTap: () {
                          HapticFeedback.lightImpact();
                          _toggleDay(day);
                        },
                      ),
                  ],
                );
              },
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                HEChip(
                  label: isUrdu ? 'پیر تا جمعہ' : 'Weekdays',
                  selected: _selectedSlots.length == 5 && _selectedSlots.containsAll(_weekdays),
                  onTap: () => _setDays(_weekdays),
                ),
                HEChip(
                  label: isUrdu ? 'ہر روز' : 'Every day',
                  selected: _selectedSlots.length == 7,
                  onTap: () => _setDays(_daysOfWeek),
                ),
              ],
            ),
            const SizedBox(height: 24),

            // Summary of what households will see, then save.
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: HomeEaseTheme.surface,
                borderRadius: BorderRadius.circular(HomeEaseTheme.radiusCard),
              ),
              child: Row(
                children: [
                  const Icon(HomeEaseIcons.calendarMonth, color: HomeEaseTheme.coral, size: 22),
                  const SizedBox(width: 12),
                  Expanded(
                    child: AnimatedSwitcher(
                      duration: HomeEaseMotion.duration(context, HomeEaseTheme.animFast),
                      child: Text(
                        _summary(isUrdu),
                        key: ValueKey(_summary(isUrdu)),
                        style: const TextStyle(color: HomeEaseTheme.onDark, fontSize: 14.5, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            HomeEaseButton(
              label: isUrdu ? 'دستیابی محفوظ کریں' : 'Save Availability Settings',
              icon: HomeEaseIcons.check,
              onPressed: () {
                final orderedSlots = _daysOfWeek.where((day) => _selectedSlots.contains(day)).toList();
                widget.onSave(_currentStatus, orderedSlots);
              },
            ),
          ],
        ),
      ),
    );
  }
}

/// A round day toggle: outlined when off, coral when on.
class _DayToggle extends StatelessWidget {
  const _DayToggle({
    super.key,
    required this.label,
    required this.selected,
    required this.size,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final double size;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: AnimatedScaleTap(
        onTap: onTap,
        borderRadius: BorderRadius.circular(HomeEaseTheme.radiusPill),
        child: AnimatedContainer(
          duration: HomeEaseMotion.duration(context, HomeEaseTheme.animFast),
          curve: HomeEaseTheme.curveEmphasized,
          width: size,
          height: size,
          constraints: const BoxConstraints(minHeight: 36),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 4),
          decoration: BoxDecoration(
            color: selected ? HomeEaseTheme.coral : HomeEaseTheme.surface,
            shape: BoxShape.circle,
            border: Border.all(color: selected ? HomeEaseTheme.coral : HomeEaseTheme.hairline, width: 1.5),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              maxLines: 1,
              style: TextStyle(
                color: selected ? Colors.white : HomeEaseTheme.onDark,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                fontSize: 13,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
