import 'package:flutter/material.dart';

import '../models/worker_profile.dart';
import '../services/job_repository.dart';
import '../services/localization_service.dart';
import '../theme/home_ease_theme.dart';
import '../widgets/app_scaffold.dart';
import '../widgets/shimmer_loading.dart';
import '../widgets/flow_widgets.dart';
import '../widgets/home_mascot.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../theme/home_ease_icons.dart';
import '../models/service_category.dart';
import '../widgets/home_ease_widgets.dart';
import '../widgets/ui_kit.dart';

class WorkerJobFeedScreen extends StatefulWidget {
  const WorkerJobFeedScreen({
    super.key,
    required this.jobPosts,
    required this.currentWorker,
    required this.onApply,
    this.onBack,
    this.bottomNavigationBar,
    this.onToggleLanguage,
    this.onOpenNotifications,
    this.unreadNotificationsCount,
    this.onLogout,
  });

  final List<JobPost> jobPosts;
  final WorkerProfile currentWorker;
  final ValueChanged<JobApplication> onApply;
  final VoidCallback? onBack;
  final Widget? bottomNavigationBar;
  final VoidCallback? onToggleLanguage;
  final VoidCallback? onOpenNotifications;
  final int? unreadNotificationsCount;
  final VoidCallback? onLogout;

  @override
  State<WorkerJobFeedScreen> createState() => _WorkerJobFeedScreenState();
}

class _WorkerJobFeedScreenState extends State<WorkerJobFeedScreen> {
  String _selectedCategory = 'All';
  final Set<String> _appliedJobIds = {};
  List<JobPost> _liveJobs = [];
  bool _isLoading = false;
  bool _isApplying = false;

  final List<String> _filters = const [
    'All',
    'Cook',
    'Cleaner',
    'Nanny',
    'Caregiver',
    'Maid',
    'Electrician',
    'Plumber',
    'Painter',
    'Carpenter',
  ];

  @override
  void initState() {
    super.initState();
    _liveJobs = List.from(widget.jobPosts);
    _fetchLiveJobsAndApplications();
  }

  @override
  void didUpdateWidget(WorkerJobFeedScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.jobPosts != oldWidget.jobPosts) {
      _liveJobs = List.from(widget.jobPosts);
    }
  }

  Future<void> _fetchLiveJobsAndApplications() async {
    setState(() => _isLoading = true);
    try {
      final categoryFilter = _selectedCategory != 'All' ? _selectedCategory : null;
      final jobsFuture = JobRepository().fetchOpenJobs(category: categoryFilter);
      final appsFuture = JobRepository().fetchApplicationsForWorker(widget.currentWorker.id);

      final results = await Future.wait([jobsFuture, appsFuture]);
      final jobs = results[0] as List<JobPost>;
      final apps = results[1] as List<JobApplication>;

      if (mounted) {
        setState(() {
          _liveJobs = jobs;
          for (final a in apps) {
            _appliedJobIds.add(a.jobPostId);
            _appliedJobIds.add(IdMapping.toJobUuid(a.jobPostId));
          }
        });
      }
    } catch (e) {
      debugPrint('WorkerJobFeedScreen error loading jobs: $e');
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _applyOneTap(JobPost job) async {
    final alreadyApplied = _appliedJobIds.contains(job.id) ||
        _appliedJobIds.any((id) => IdMapping.matchesJob(id, job.id));
    if (alreadyApplied || _isApplying) return;

    setState(() => _isApplying = true);
    try {
      final application = JobApplication(
        id: 'app_${DateTime.now().millisecondsSinceEpoch}',
        jobPostId: job.id,
        workerId: widget.currentWorker.id,
        workerName: widget.currentWorker.name,
        workerRole: widget.currentWorker.role,
        workerRating: widget.currentWorker.rating,
        proposedRate: job.budget,
        notes: LocalizationService.isUrdu
            ? 'میں مطلوبہ تاریخ پر معیاری کام کے لیے دستیاب ہوں۔'
            : 'Available on required date with complete tools.',
        status: 'pending',
        appliedAt: DateTime.now(),
      );

      final created = await JobRepository().applyForJob(application);
      if (!mounted) return;
      setState(() {
        _appliedJobIds.add(job.id);
        _appliedJobIds.add(IdMapping.toJobUuid(job.id));
      });
      widget.onApply(created);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            LocalizationService.isUrdu
                ? '1-ٹیپ کے ذریعے درخواست کامیابی سے جمع ہو گئی!'
                : 'Applied with 1-tap! Application submitted.',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Application error: $e')),
      );
    } finally {
      if (mounted) setState(() => _isApplying = false);
    }
  }

  void _showApplyDialog(JobPost job) {
    final proposedRateController = TextEditingController(text: job.budget.toStringAsFixed(0));
    final notesController = TextEditingController();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: HomeEaseTheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(HomeEaseTheme.radiusSheet)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: SingleChildScrollView(
            padding: EdgeInsets.only(
              left: 20,
              right: 20,
              top: 24,
              bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: HomeEaseTheme.accentLight,
                      borderRadius: BorderRadius.circular(HomeEaseTheme.radiusSmall),
                    ),
                    child: Icon(
                      LocalizationService.getCategoryIcon(job.serviceCategory),
                      color: HomeEaseTheme.brand,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          job.title,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: HomeEaseTheme.textPrimary,
                          ),
                        ),
                        Text(
                          '${job.area} • PKR ${job.budget.toStringAsFixed(0)}',
                          style: const TextStyle(
                            fontSize: 13,
                            color: HomeEaseTheme.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              const Divider(color: HomeEaseTheme.outline),
              const SizedBox(height: 12),
              Text(
                LocalizationService.isUrdu ? 'آپ کا مجوزہ معاوضہ (روپے)' : 'Your Proposed Rate (PKR)',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: HomeEaseTheme.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: proposedRateController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  prefixText: 'PKR ',
                  hintText: 'e.g. 2500',
                ),
              ),
              const SizedBox(height: 14),
              Text(
                LocalizationService.isUrdu
                    ? 'مختصر پیغام یا وقت کی وضاحت (اختیاری)'
                    : 'Message or availability note (Optional)',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: HomeEaseTheme.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: notesController,
                maxLines: 2,
                decoration: InputDecoration(
                  hintText: LocalizationService.isUrdu
                      ? 'مثلاً: میں وقت پر پہنچ جاؤں گا اور تمام کام معیاری کروں گا۔'
                      : 'e.g., I am available at this time and have 4+ years experience.',
                ),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: HomeEaseTheme.brand,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(HomeEaseTheme.radiusTile)),
                  ),
                  onPressed: _isApplying
                      ? null
                      : () async {
                          final proposedRate =
                              double.tryParse(proposedRateController.text.trim()) ?? job.budget;
                          final app = JobApplication(
                            id: 'app_${DateTime.now().millisecondsSinceEpoch}',
                            jobPostId: job.id,
                            workerId: widget.currentWorker.id,
                            workerName: widget.currentWorker.name,
                            workerRole: widget.currentWorker.role,
                            workerRating: widget.currentWorker.rating,
                            proposedRate: proposedRate,
                            notes: notesController.text.trim(),
                            status: 'pending',
                            appliedAt: DateTime.now(),
                          );
                          Navigator.pop(ctx);
                          setState(() => _isApplying = true);
                          try {
                            final created = await JobRepository().applyForJob(app);
                            if (!mounted) return;
                            setState(() {
                              _appliedJobIds.add(job.id);
                              _appliedJobIds.add(IdMapping.toJobUuid(job.id));
                            });
                            widget.onApply(created);
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text(LocalizationService.tr('applySuccess'))),
                            );
                          } catch (e) {
                            if (!mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('Application error: $e')),
                            );
                          } finally {
                            if (mounted) setState(() => _isApplying = false);
                          }
                        },
                  child: Text(
                    LocalizationService.tr('applyNow'),
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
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
    final candidateJobs = _liveJobs;
    final activeJobs = candidateJobs.where((p) => p.status == 'open').toList();

    final filteredJobs = activeJobs.where((p) {
      if (_selectedCategory == 'All') return true;
      return p.serviceCategory.toLowerCase() == _selectedCategory.toLowerCase();
    }).toList();

    return Directionality(
      textDirection: LocalizationService.direction,
      child: AppScaffold(
        title: LocalizationService.tr('availableJobsTitle'),
        subtitle: isUrdu
            ? 'مقامی گھرانوں کی جانب سے شائع کردہ اوپن کام تلاش کریں'
            : 'Explore open gig requests posted by local households',
        onBack: widget.onBack,
        roleBadge: widget.onBack == null ? 'Worker' : null,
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
            RoundIconButton(
              icon: HomeEaseIcons.refresh,
              semanticLabel: 'Refresh feed',
              tooltip: 'Refresh feed',
              onTap: _fetchLiveJobsAndApplications,
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Category filters, from the shared catalogue.
            SizedBox(
              height: 48,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                clipBehavior: Clip.none,
                itemCount: _filters.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (context, i) {
                  final f = _filters[i];
                  void select() {
                    setState(() => _selectedCategory = f);
                    _fetchLiveJobsAndApplications();
                  }

                  if (f == 'All') {
                    return HEChip(
                      label: LocalizationService.tr('allWorkers'),
                      icon: HomeEaseIcons.apps,
                      selected: _selectedCategory == f,
                      onTap: select,
                    );
                  }
                  return HEChip.category(
                    ServiceCategory.of(f),
                    isUrdu: isUrdu,
                    selected: _selectedCategory == f,
                    onTap: select,
                  );
                },
              ),
            ),
            const SizedBox(height: 14),

            // Job List Feed
            if (_isLoading && _liveJobs.isEmpty)
              Column(
                children: const [
                  ShimmerJobCard(),
                  ShimmerJobCard(),
                  ShimmerJobCard(),
                ],
              )
            else if (filteredJobs.isEmpty)
              EmptyState(
                mascot: MascotKind.cleaning,
                title: LocalizationService.isUrdu ? 'ابھی کوئی کام نہیں' : 'No jobs right now',
                message: LocalizationService.tr('noJobsFound'),
                actionLabel: 'Refresh',
                onAction: _fetchLiveJobsAndApplications,
              )
            else
              ...filteredJobs.asMap().entries.map((entry) {
                final index = entry.key;
                final job = entry.value;
                final isApplied = _appliedJobIds.contains(job.id) ||
                    _appliedJobIds.any((id) => IdMapping.matchesJob(id, job.id));
                final cat = ServiceCategory.of(job.serviceCategory);
                final dateText = '${job.requiredDate.day}/${job.requiredDate.month}/${job.requiredDate.year}';

                return Container(
                  margin: const EdgeInsets.only(bottom: 14),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: HomeEaseTheme.surface,
                    borderRadius: BorderRadius.circular(HomeEaseTheme.radiusCard),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Category icon, title and meta; budget on the end.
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
                                  style: const TextStyle(
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.w700,
                                    color: HomeEaseTheme.onDark,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  cat == ServiceCategory.general
                                      ? LocalizationService.tr(job.serviceCategory.toLowerCase())
                                      : cat.label(isUrdu),
                                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: cat.color),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'PKR ${job.budget.toStringAsFixed(0)}',
                            style: HomeEaseTheme.serif(size: 18, weight: FontWeight.w600),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        job.description,
                        style: const TextStyle(fontSize: 13, color: HomeEaseTheme.onDarkMuted, height: 1.4),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 14,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          _meta(HomeEaseIcons.locationOn, job.area),
                          _meta(HomeEaseIcons.calendarToday, dateText),
                          if (isApplied)
                            StatusPill(
                              label: isUrdu ? 'درخواست بھیج دی گئی' : 'Applied',
                              color: HomeEaseTheme.statusVerified,
                              icon: HomeEaseIcons.checkCircle,
                              dense: true,
                            ),
                        ],
                      ),
                      if (!isApplied) ...[
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              flex: 1,
                              child: HomeEaseButton(
                                label: isUrdu ? '1-ٹیپ اپلائی' : '1-Tap Apply',
                                icon: HomeEaseIcons.bolt,
                                dense: true,
                                onPressed: _isApplying ? null : () => _applyOneTap(job),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              flex: 1,
                              child: HomeEaseButton(
                                label: isUrdu ? 'اپنی قیمت' : 'Custom Bid',
                                isPrimary: false,
                                dense: true,
                                onPressed: _isApplying ? null : () => _showApplyDialog(job),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ).animate().fadeIn(duration: 250.ms, delay: (index * 40).ms).slideY(begin: 0.05, end: 0, curve: Curves.easeOutCubic);
              }),
          ],
        ),
      ),
    );
  }

  Widget _meta(IconData icon, String text) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: HomeEaseTheme.onDarkMuted),
          const SizedBox(width: 4),
          Text(text, style: const TextStyle(fontSize: 12.5, color: HomeEaseTheme.onDarkMuted)),
        ],
      );
}
