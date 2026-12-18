import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/sample_data.dart';
import '../models/service_category.dart';
import '../models/worker_profile.dart';
import '../services/job_repository.dart';
import '../services/localization_service.dart';
import '../services/supabase_auth_service.dart';
import '../theme/home_ease_icons.dart';
import '../theme/home_ease_motion.dart';
import '../theme/home_ease_theme.dart';
import '../widgets/animated_scale_button.dart';
import '../widgets/app_scaffold.dart';
import '../widgets/flow_widgets.dart';
import '../widgets/home_ease_widgets.dart';
import '../widgets/home_mascot.dart';
import '../widgets/in_app_chat_sheet.dart';
import '../widgets/ui_kit.dart';

/// Post a Job: two tabs.
///
/// **Post a gig** is a short wizard (What → Where & when → Budget → Review),
/// then a success state. **My gigs** lists the household's gigs with the
/// proposals workers sent, and lets them chat with or accept an applicant.
class PostJobScreen extends StatefulWidget {
  const PostJobScreen({
    super.key,
    required this.onJobPosted,
    this.onBack,
    this.existingJobs = const [],
    this.applications = const [],
    this.onAcceptApplication,
    this.bottomNavigationBar,
    this.onToggleLanguage,
    this.onOpenNotifications,
    this.unreadNotificationsCount,
    this.onLogout,
    this.initialTab = 0,
  });

  final ValueChanged<JobPost> onJobPosted;
  final VoidCallback? onBack;
  final List<JobPost> existingJobs;
  final List<JobApplication> applications;
  final ValueChanged<JobApplication>? onAcceptApplication;
  final Widget? bottomNavigationBar;
  final VoidCallback? onToggleLanguage;
  final VoidCallback? onOpenNotifications;
  final int? unreadNotificationsCount;
  final VoidCallback? onLogout;

  /// 0 = Post a gig, 1 = My gigs.
  final int initialTab;

  @override
  State<PostJobScreen> createState() => _PostJobScreenState();
}

class _PostJobScreenState extends State<PostJobScreen> {
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _budgetController = TextEditingController(text: '2500');

  late int _tab = widget.initialTab;
  int _step = 0;
  bool _stepForward = true;
  JobPost? _posted;

  String _selectedCategory = 'Cook';
  String _selectedArea = 'Mandian';
  DateTime _selectedDate = DateTime.now().add(const Duration(days: 1));
  bool _isSubmitting = false;

  final List<String> _areas = SampleData.abbottabadAreas;
  final List<double> _presetBudgets = [1500, 2500, 4000, 6000];

  @override
  void initState() {
    super.initState();
    for (final c in [_titleController, _descriptionController, _budgetController]) {
      c.addListener(_onFieldChanged);
    }
  }

  void _onFieldChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _budgetController.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // Wizard state
  // ---------------------------------------------------------------------------

  double? get _budget {
    final v = double.tryParse(_budgetController.text.trim());
    return (v == null || v <= 0) ? null : v;
  }

  bool get _whatValid => _titleController.text.trim().isNotEmpty;
  bool get _budgetValid => _budget != null && _descriptionController.text.trim().isNotEmpty;

  bool _canAdvance(int step) => switch (step) {
        0 => _whatValid,
        1 => true,
        2 => _budgetValid,
        _ => !_isSubmitting && _whatValid && _budgetValid,
      };

  void _goToStep(int step) {
    HapticFeedback.selectionClick();
    FocusScope.of(context).unfocus();
    setState(() {
      _stepForward = step > _step;
      _step = step;
    });
  }

  void _setTab(int tab) {
    FocusScope.of(context).unfocus();
    setState(() => _tab = tab);
  }

  void _startNewGig() {
    _titleController.clear();
    _descriptionController.clear();
    _budgetController.text = '2500';
    setState(() {
      _posted = null;
      _step = 0;
      _stepForward = false;
      _tab = 0;
    });
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 30)),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.dark(
              primary: HomeEaseTheme.coral,
              onPrimary: Colors.white,
              surface: HomeEaseTheme.surface,
              onSurface: HomeEaseTheme.onDark,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) setState(() => _selectedDate = picked);
  }

  Future<void> _submit() async {
    if (_isSubmitting || !_whatValid || !_budgetValid) return;
    setState(() => _isSubmitting = true);
    try {
      final budgetVal = _budget ?? 2500.0;
      final coords = SampleData.localityCoordinates[_selectedArea] ?? {'lat': 34.1983, 'lon': 73.2425};
      final user = SupabaseAuthService().currentUser;
      final authClient = SupabaseAuthService().client;
      final authId = authClient?.auth.currentUser?.id;
      final effectiveHouseholdId = user?.id ?? authId ?? '00000000-0000-0000-0000-000000000001';

      final newPost = JobPost(
        id: 'job_${DateTime.now().millisecondsSinceEpoch}',
        householdId: effectiveHouseholdId,
        householdName: user?.fullName ?? 'Household Employer',
        title: _titleController.text.trim(),
        serviceCategory: _selectedCategory,
        description: _descriptionController.text.trim(),
        city: 'Abbottabad',
        area: _selectedArea,
        latitude: coords['lat']!,
        longitude: coords['lon']!,
        budget: budgetVal,
        requiredDate: _selectedDate,
        status: 'open',
        createdAt: DateTime.now(),
      );

      final created = await JobRepository().createJob(newPost);
      if (!mounted) return;
      HapticFeedback.mediumImpact();
      setState(() => _posted = created);
      widget.onJobPosted(created);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error creating job: $e')),
      );
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  String _formatDate(DateTime d, bool isUrdu) {
    final today = DateUtils.dateOnly(DateTime.now());
    final day = DateUtils.dateOnly(d);
    final diff = day.difference(today).inDays;
    if (diff == 0) return isUrdu ? 'آج' : 'Today';
    if (diff == 1) return isUrdu ? 'کل' : 'Tomorrow';
    return '${d.day}/${d.month}/${d.year}';
  }

  // ---------------------------------------------------------------------------
  // Build
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final isUrdu = LocalizationService.isUrdu;
    final gigCount = widget.existingJobs.length;
    final tabs = isUrdu
        ? ['کام پوسٹ کریں', 'میرے کام ($gigCount)']
        : ['Post a gig', 'My gigs ($gigCount)'];

    return Directionality(
      textDirection: LocalizationService.direction,
      child: PopScope(
        canPop: _tab == 1 || (_step == 0 && _posted == null),
        onPopInvokedWithResult: (didPop, _) {
          if (didPop) return;
          if (_posted != null) {
            _setTab(1);
          } else if (_step > 0) {
            _goToStep(_step - 1);
          }
        },
        child: AppScaffold(
          title: LocalizationService.tr('postGigTitle'),
          subtitle: _tab == 0
              ? (isUrdu ? 'قریبی تصدیق شدہ ورکرز فوراً دیکھیں گے۔' : 'Verified workers nearby see it right away.')
              : (isUrdu ? 'آپ کے کام اور ورکرز کی تجاویز۔' : 'Your gigs and the proposals workers sent.'),
          onBack: widget.onBack,
          roleBadge: widget.onBack == null ? 'Household' : null,
          onToggleLanguage: widget.onToggleLanguage,
          onOpenNotifications: widget.onOpenNotifications,
          unreadNotificationsCount: widget.unreadNotificationsCount,
          onLogout: widget.onLogout,
          bottomNavigationBar: widget.bottomNavigationBar,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SegmentedTabs(labels: tabs, index: _tab, onChanged: _setTab),
              const SizedBox(height: 22),
              AnimatedSwitcher(
                duration: HomeEaseMotion.duration(context, HomeEaseTheme.animNormal),
                switchInCurve: HomeEaseTheme.curveEmphasized,
                layoutBuilder: (current, previous) => Stack(
                  alignment: Alignment.topCenter,
                  children: [...previous, if (current != null) current],
                ),
                child: _tab == 0
                    ? KeyedSubtree(key: const ValueKey('post-tab'), child: _buildPostTab(isUrdu))
                    : KeyedSubtree(key: const ValueKey('gigs-tab'), child: _buildMyGigsTab(isUrdu)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Post a gig tab
  // ---------------------------------------------------------------------------

  Widget _buildPostTab(bool isUrdu) {
    if (_posted != null) return _buildSuccess(isUrdu);

    final stepLabels = isUrdu
        ? const ['کیا کام', 'کہاں اور کب', 'بجٹ', 'جائزہ']
        : const ['What', 'Where & when', 'Budget & details', 'Review'];
    final Widget body = switch (_step) {
      0 => _buildWhatStep(isUrdu),
      1 => _buildWhereStep(isUrdu),
      2 => _buildBudgetStep(isUrdu),
      _ => _buildReviewStep(isUrdu),
    };
    final isReview = _step == 3;
    final canAdvance = _canAdvance(_step);
    final nextLabel = isReview
        ? (_isSubmitting ? (isUrdu ? 'شائع ہو رہا ہے...' : 'Publishing...') : LocalizationService.tr('submitPost'))
        : (isUrdu ? 'آگے' : 'Next');

    final rtl = Directionality.of(context) == TextDirection.rtl ? -1.0 : 1.0;
    final dx = (_stepForward ? 0.12 : -0.12) * rtl;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        StepProgress(current: _step, total: 4, labels: stepLabels, isUrdu: isUrdu),
        const SizedBox(height: 22),
        AnimatedSwitcher(
          duration: HomeEaseMotion.duration(context, const Duration(milliseconds: 320)),
          switchInCurve: HomeEaseTheme.curveEmphasized,
          switchOutCurve: Curves.easeIn,
          layoutBuilder: (current, previous) => Stack(
            alignment: Alignment.topCenter,
            children: [...previous, if (current != null) current],
          ),
          transitionBuilder: (child, animation) {
            final incoming = child.key == body.key;
            return FadeTransition(
              opacity: animation,
              child: SlideTransition(
                position: Tween<Offset>(begin: Offset(incoming ? dx : -dx, 0), end: Offset.zero).animate(animation),
                child: child,
              ),
            );
          },
          child: body,
        ),
        const SizedBox(height: 26),
        Row(
          children: [
            if (_step > 0) ...[
              Expanded(
                flex: isReview ? 1 : 2,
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
                icon: isReview ? HomeEaseIcons.send : HomeEaseIcons.arrowForward,
                onPressed: canAdvance ? () => isReview ? _submit() : _goToStep(_step + 1) : null,
              ),
            ),
          ],
        ),
        if (!canAdvance && !isReview) ...[
          const SizedBox(height: 10),
          Center(
            child: Text(
              _step == 0
                  ? (isUrdu ? 'آگے بڑھنے کے لیے عنوان لکھیں' : 'Add a title to continue')
                  : (isUrdu ? 'بجٹ اور تفصیل لکھیں' : 'Add a budget and a short description'),
              style: const TextStyle(color: HomeEaseTheme.onDarkMuted, fontSize: 12.5),
            ),
          ),
        ],
      ],
    );
  }

  Widget _fieldLabel(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(
          text,
          style: const TextStyle(color: HomeEaseTheme.onDarkMuted, fontSize: 13, fontWeight: FontWeight.w600),
        ),
      );

  Widget _buildWhatStep(bool isUrdu) {
    return Column(
      key: const ValueKey('step-what'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionLabel(isUrdu ? 'آپ کو کس کی ضرورت ہے؟' : 'What do you need?'),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, c) {
            const gap = 10.0;
            final w = (c.maxWidth - gap * 2) / 3;
            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [
                for (final cat in ServiceCategory.all)
                  CategoryTile(
                    category: cat,
                    isUrdu: isUrdu,
                    width: w,
                    selected: _selectedCategory == cat.key,
                    onTap: () => setState(() => _selectedCategory = cat.key),
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: 22),
        _fieldLabel(LocalizationService.tr('jobTitle')),
        TextField(
          controller: _titleController,
          textInputAction: TextInputAction.done,
          decoration: InputDecoration(
            hintText: isUrdu ? 'مثلاً: فیملی ڈنر کے لیے باورچی درکار ہے' : 'e.g., Dinner Cook Needed for Family',
            prefixIcon: const Icon(HomeEaseIcons.title, color: HomeEaseTheme.onDarkMuted),
          ),
        ),
      ],
    );
  }

  Widget _buildWhereStep(bool isUrdu) {
    final tomorrow = DateUtils.dateOnly(DateTime.now().add(const Duration(days: 1)));
    final dayAfter = DateUtils.dateOnly(DateTime.now().add(const Duration(days: 2)));
    final selected = DateUtils.dateOnly(_selectedDate);
    final isCustom = selected != tomorrow && selected != dayAfter;

    return Column(
      key: const ValueKey('step-where'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionLabel(isUrdu ? 'کہاں؟' : 'Where?'),
        const SizedBox(height: 12),
        _fieldLabel(LocalizationService.tr('selectArea')),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          decoration: BoxDecoration(
            color: HomeEaseTheme.surface,
            borderRadius: BorderRadius.circular(HomeEaseTheme.radiusTile),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: _selectedArea,
              isExpanded: true,
              dropdownColor: HomeEaseTheme.surfaceHigh,
              borderRadius: BorderRadius.circular(HomeEaseTheme.radiusTile),
              icon: const Icon(HomeEaseIcons.keyboardArrowDown, color: HomeEaseTheme.onDarkMuted),
              items: _areas.map((a) {
                return DropdownMenuItem(
                  value: a,
                  child: Row(
                    children: [
                      const Icon(HomeEaseIcons.locationOn, size: 18, color: HomeEaseTheme.coral),
                      const SizedBox(width: 10),
                      Flexible(
                        child: Text(
                          a,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: HomeEaseTheme.onDark),
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
              onChanged: (val) {
                if (val != null) setState(() => _selectedArea = val);
              },
            ),
          ),
        ),
        const SizedBox(height: 24),
        SectionLabel(isUrdu ? 'کب؟' : 'When?'),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            HEChip(
              label: isUrdu ? 'کل' : 'Tomorrow',
              icon: HomeEaseIcons.today,
              selected: selected == tomorrow,
              onTap: () => setState(() => _selectedDate = tomorrow),
            ),
            HEChip(
              label: isUrdu ? 'پرسوں' : 'In 2 days',
              icon: HomeEaseIcons.event,
              selected: selected == dayAfter,
              onTap: () => setState(() => _selectedDate = dayAfter),
            ),
            HEChip(
              label: isCustom ? _formatDate(_selectedDate, isUrdu) : (isUrdu ? 'تاریخ چنیں' : 'Pick a date'),
              icon: HomeEaseIcons.calendarMonth,
              selected: isCustom,
              onTap: _pickDate,
            ),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          isUrdu ? 'مطلوبہ تاریخ: ${_formatDate(_selectedDate, true)}' : 'Required Date: ${_formatDate(_selectedDate, false)}',
          style: const TextStyle(color: HomeEaseTheme.onDarkMuted, fontSize: 12.5),
        ),
      ],
    );
  }

  Widget _buildBudgetStep(bool isUrdu) {
    return Column(
      key: const ValueKey('step-budget'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionLabel(isUrdu ? 'بجٹ اور تفصیل' : 'Budget & details'),
        const SizedBox(height: 12),
        _fieldLabel(LocalizationService.tr('budget')),
        TextField(
          controller: _budgetController,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: const InputDecoration(
            prefixText: 'PKR ',
            hintText: 'e.g., 2500',
            prefixIcon: Icon(HomeEaseIcons.payments, color: HomeEaseTheme.onDarkMuted),
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: _presetBudgets.map((b) {
            final isSelected = _budgetController.text == b.toInt().toString();
            return AnimatedScaleTap(
              scaleFactor: 0.94,
              borderRadius: BorderRadius.circular(HomeEaseTheme.radiusPill),
              onTap: () => _budgetController.text = b.toInt().toString(),
              child: AnimatedContainer(
                duration: HomeEaseMotion.duration(context, HomeEaseTheme.animFast),
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                decoration: BoxDecoration(
                  color: isSelected ? HomeEaseTheme.coral : HomeEaseTheme.surface,
                  borderRadius: BorderRadius.circular(HomeEaseTheme.radiusPill),
                ),
                child: Text(
                  'Rs. ${b.toInt()}',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                    color: isSelected ? Colors.white : HomeEaseTheme.onDark,
                  ),
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 22),
        _fieldLabel(isUrdu ? 'کام کی تفصیل اور تقاضے' : 'Task Scope & Instructions'),
        TextField(
          controller: _descriptionController,
          maxLines: 4,
          minLines: 3,
          decoration: InputDecoration(
            hintText: isUrdu
                ? 'تفصیل لکھیں جیسے کچن کی صفائی، برتن دھونا، یا مخصوص ڈشز وغیرہ'
                : 'Describe specific tasks (e.g., deep kitchen cleanup, dishes, or specific dishes to cook)',
          ),
        ),
      ],
    );
  }

  Widget _buildReviewStep(bool isUrdu) {
    final cat = ServiceCategory.of(_selectedCategory);
    Widget row(IconData icon, String label, String value, int editStep) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 20, color: HomeEaseTheme.onDarkMuted),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: const TextStyle(color: HomeEaseTheme.onDarkMuted, fontSize: 12)),
                  const SizedBox(height: 2),
                  Text(
                    value,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: HomeEaseTheme.onDark, fontSize: 14.5, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
            HomeEaseTextAction(label: isUrdu ? 'تبدیل' : 'Edit', onTap: () => _goToStep(editStep)),
          ],
        ),
      );
    }

    return Column(
      key: const ValueKey('step-review'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
          decoration: BoxDecoration(
            color: HomeEaseTheme.surface,
            borderRadius: BorderRadius.circular(HomeEaseTheme.radiusCard),
          ),
          child: Column(
            children: [
              row(cat.icon, cat.label(isUrdu), _titleController.text.trim(), 0),
              const Divider(height: 1, color: HomeEaseTheme.hairline),
              row(HomeEaseIcons.locationOn, isUrdu ? 'علاقہ اور تاریخ' : 'Area & date',
                  '$_selectedArea • ${_formatDate(_selectedDate, isUrdu)}', 1),
              const Divider(height: 1, color: HomeEaseTheme.hairline),
              row(HomeEaseIcons.notes, isUrdu ? 'تفصیل' : 'Details', _descriptionController.text.trim(), 2),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: HomeEaseTheme.pine,
            borderRadius: BorderRadius.circular(HomeEaseTheme.radiusCard),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  isUrdu ? 'آپ کا بجٹ' : 'Your budget',
                  style: const TextStyle(color: HomeEaseTheme.onDark, fontSize: 14, fontWeight: FontWeight.w600),
                ),
              ),
              Text(
                'PKR ${(_budget ?? 0).toStringAsFixed(0)}',
                style: HomeEaseTheme.serif(size: 24, weight: FontWeight.w600),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Text(
          isUrdu
              ? 'ورکرز اپنی تجاویز بھیجیں گے۔ آپ "میرے کام" میں انہیں دیکھ کر قبول کر سکتے ہیں۔'
              : 'Workers send proposals. You review and accept one in My gigs.',
          style: const TextStyle(color: HomeEaseTheme.onDarkMuted, fontSize: 12.5, height: 1.4),
        ),
      ],
    );
  }

  Widget _buildSuccess(bool isUrdu) {
    return Column(
      key: const ValueKey('post-success'),
      children: [
        const SizedBox(height: 24),
        const SuccessCheck(size: 104),
        const SizedBox(height: 20),
        Text(
          isUrdu ? 'آپ کا کام شائع ہو گیا' : 'Your gig is live',
          textAlign: TextAlign.center,
          style: HomeEaseTheme.serif(size: 28, weight: FontWeight.w600),
        ),
        const SizedBox(height: 8),
        Text(
          isUrdu
              ? 'قریبی ورکرز کی تجاویز آتے ہی ہم آپ کو بتائیں گے۔'
              : "We'll let you know when workers nearby send proposals.",
          textAlign: TextAlign.center,
          style: const TextStyle(color: HomeEaseTheme.onDarkMuted, fontSize: 14, height: 1.4),
        ),
        const SizedBox(height: 26),
        HomeEaseButton(
          label: isUrdu ? 'میرے کام دیکھیں' : 'See my gigs',
          icon: HomeEaseIcons.arrowForward,
          onPressed: () => _setTab(1),
        ),
        const SizedBox(height: 10),
        HomeEaseButton(
          label: isUrdu ? 'ایک اور کام پوسٹ کریں' : 'Post another gig',
          isPrimary: false,
          onPressed: _startNewGig,
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // My gigs tab
  // ---------------------------------------------------------------------------

  Widget _buildMyGigsTab(bool isUrdu) {
    if (widget.existingJobs.isEmpty) {
      return EmptyState(
        title: isUrdu ? 'ابھی کوئی کام نہیں' : 'No gigs yet',
        message: isUrdu
            ? 'ایک کام پوسٹ کریں اور قریبی ورکرز اپنی تجاویز بھیجیں گے۔'
            : 'Post a gig and workers nearby will send you proposals.',
        actionLabel: isUrdu ? 'اپنا پہلا کام پوسٹ کریں' : 'Post your first gig',
        onAction: _startNewGig,
        mascot: MascotKind.cooking,
      );
    }
    final jobs = widget.existingJobs.take(10).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < jobs.length; i++)
          HomeEaseMotion.entrance(
            context,
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: _GigCard(
                job: jobs[i],
                applications:
                    widget.applications.where((a) => IdMapping.matchesJob(a.jobPostId, jobs[i].id)).toList(),
                isUrdu: isUrdu,
                onAccept: widget.onAcceptApplication,
                dateLabel: _formatDate(jobs[i].requiredDate, isUrdu),
              ),
            ),
            i,
          ),
      ],
    );
  }
}

/// One posted gig with the proposals workers sent.
class _GigCard extends StatelessWidget {
  const _GigCard({
    required this.job,
    required this.applications,
    required this.isUrdu,
    required this.onAccept,
    required this.dateLabel,
  });

  final JobPost job;
  final List<JobApplication> applications;
  final bool isUrdu;
  final ValueChanged<JobApplication>? onAccept;
  final String dateLabel;

  @override
  Widget build(BuildContext context) {
    final cat = ServiceCategory.of(job.serviceCategory);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: HomeEaseTheme.surface,
        borderRadius: BorderRadius.circular(HomeEaseTheme.radiusCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(color: cat.tint, shape: BoxShape.circle),
                child: Icon(cat.icon, color: cat.color, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      job.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: HomeEaseTheme.onDark),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      job.area,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12.5, color: HomeEaseTheme.onDarkMuted),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'PKR ${job.budget.toStringAsFixed(0)} • $dateLabel',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: HomeEaseTheme.onDark),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              StatusPill.status(job.status, label: job.status.toUpperCase(), dense: true),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              const Icon(HomeEaseIcons.group, size: 17, color: HomeEaseTheme.onDarkMuted),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  '${LocalizationService.tr('proposalsReceived')} (${applications.length})',
                  style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: HomeEaseTheme.onDarkMuted),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (applications.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              decoration: BoxDecoration(
                color: HomeEaseTheme.surfaceHigh.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(HomeEaseTheme.radiusTile),
              ),
              child: Row(
                children: [
                  const Icon(HomeEaseIcons.hourglassTop, size: 16, color: HomeEaseTheme.onDarkMuted),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      LocalizationService.tr('noProposalsYet'),
                      style: const TextStyle(fontSize: 12.5, color: HomeEaseTheme.onDarkMuted),
                    ),
                  ),
                ],
              ),
            )
          else
            ...applications.map((app) => _ApplicantRow(job: job, app: app, onAccept: onAccept)),
        ],
      ),
    );
  }
}

class _ApplicantRow extends StatelessWidget {
  const _ApplicantRow({required this.job, required this.app, required this.onAccept});

  final JobPost job;
  final JobApplication app;
  final ValueChanged<JobApplication>? onAccept;

  @override
  Widget build(BuildContext context) {
    final pending = app.status.toLowerCase() == 'pending';
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
      decoration: BoxDecoration(
        color: HomeEaseTheme.surfaceHigh,
        borderRadius: BorderRadius.circular(HomeEaseTheme.radiusTile),
      ),
      child: Row(
        children: [
          WorkerAvatar(circular: true, size: 38, initials: app.workerName.isNotEmpty ? app.workerName[0] : 'W'),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  app.workerName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, color: HomeEaseTheme.onDark),
                ),
                Text(
                  '${LocalizationService.tr('bidAmount')} ${app.proposedRate.toStringAsFixed(0)}',
                  style: const TextStyle(fontSize: 12, color: HomeEaseTheme.coral, fontWeight: FontWeight.w700),
                ),
                if (app.notes.isNotEmpty)
                  Text(
                    '"${app.notes}"',
                    style: const TextStyle(fontSize: 11.5, color: HomeEaseTheme.onDarkMuted),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(HomeEaseIcons.chatBubble, size: 20, color: HomeEaseTheme.onDark),
            tooltip: LocalizationService.tr('chatWithApplicant'),
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            onPressed: () {
              InAppChatSheet.show(
                context,
                recipientId: app.workerId,
                recipientName: app.workerName,
                recipientRole: 'Worker',
                serviceContext: job.title,
              );
            },
          ),
          if (onAccept != null && pending)
            ElevatedButton(
              onPressed: () {
                HapticFeedback.lightImpact();
                onAccept!(app);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: HomeEaseTheme.coral,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                minimumSize: const Size(80, 48),
                elevation: 0,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(HomeEaseTheme.radiusPill)),
              ),
              child: Text(
                LocalizationService.tr('acceptProposal'),
                style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
              ),
            )
          else
            StatusPill.status(app.status, label: app.status.toUpperCase(), dense: true),
        ],
      ),
    );
  }
}
