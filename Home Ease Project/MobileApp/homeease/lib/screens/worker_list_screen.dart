import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/worker_profile.dart';
import '../services/ai_recommendation_engine.dart';
import '../services/localization_service.dart';
import '../services/worker_repository.dart';
import '../theme/home_ease_theme.dart';
import '../widgets/animated_scale_button.dart';
import '../widgets/app_scaffold.dart';
import '../widgets/home_ease_widgets.dart';

/// Worker List & Search Results Screen
/// Matches Stitch Mockup 2 (Worker List & Search Results)
class WorkerListScreen extends StatefulWidget {
  const WorkerListScreen({
    super.key,
    required this.workers,
    required this.onBack,
    required this.onSelectWorker,
    this.initialCategory = 'All',
    this.initialArea = 'All Areas',
  });

  final List<WorkerProfile> workers;
  final VoidCallback onBack;
  final ValueChanged<WorkerProfile> onSelectWorker;
  final String initialCategory;
  final String initialArea;

  @override
  State<WorkerListScreen> createState() => _WorkerListScreenState();
}

class _WorkerListScreenState extends State<WorkerListScreen> {
  final TextEditingController _searchController = TextEditingController();
  late List<WorkerProfile> _displayWorkers;

  late String _selectedCategory;
  late String _selectedArea;
  String _sortBy = 'Recommended';

  final List<String> _categories = const [
    'All',
    'Cleaner',
    'Cook',
    'Nanny',
    'Caregiver',
    'Maid',
    'Electrician',
    'Plumber',
    'Painter',
    'Carpenter',
  ];

  List<String> get _areas {
    final seen = <String>{'All Areas'};
    final seenLower = <String>{'all areas'};

    void addArea(String raw) {
      final cleaned = raw.trim();
      if (cleaned.isEmpty || cleaned.toLowerCase() == 'not specified') return;
      final lower = cleaned.toLowerCase();
      if (seenLower.add(lower)) {
        seen.add(cleaned);
      }
    }

    if (widget.initialArea != 'All Areas' && widget.initialArea.trim().isNotEmpty) {
      addArea(widget.initialArea);
    }
    for (final w in _displayWorkers) {
      addArea(w.location.isNotEmpty ? w.location : w.area);
      addArea(w.area);
    }
    return seen.toList();
  }

  @override
  void initState() {
    super.initState();
    _selectedCategory = _categories.contains(widget.initialCategory) ? widget.initialCategory : 'All';
    _selectedArea = widget.initialArea.trim().isNotEmpty ? widget.initialArea.trim() : 'All Areas';
    _displayWorkers = widget.workers;
    _fetchLiveWorkers();
  }

  @override
  void didUpdateWidget(WorkerListScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.workers != oldWidget.workers &&
        (widget.workers.isNotEmpty || _displayWorkers.isEmpty)) {
      _displayWorkers = widget.workers;
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _fetchLiveWorkers() async {
    try {
      final live = await WorkerRepository().fetchWorkers();
      if (mounted) {
        setState(() {
          if (live.isNotEmpty || _displayWorkers.isEmpty) {
            _displayWorkers = live;
          }
        });
      }
    } catch (_) {}
  }

  List<WorkerProfile> _getFilteredWorkers() {
    var list = List<WorkerProfile>.from(_displayWorkers);

    if (_selectedCategory != 'All') {
      final catLower = _selectedCategory.toLowerCase();
      list = list.where((w) {
        return w.role.toLowerCase().contains(catLower) ||
            w.skillTags.any((t) => t.toLowerCase().contains(catLower));
      }).toList();
    }

    if (_selectedArea != 'All Areas') {
      final areaLower = _selectedArea.toLowerCase();
      list = list.where((w) {
        return w.location.toLowerCase().contains(areaLower) ||
            w.area.toLowerCase().contains(areaLower);
      }).toList();
    }

    final rawQuery = _searchController.text.trim().toLowerCase();
    if (rawQuery.isNotEmpty) {
      final terms = rawQuery.split(RegExp(r'\s+')).where((t) => t.isNotEmpty).toList();
      list = list.where((w) {
        final searchable = <String>[
          w.name,
          w.role,
          w.area,
          w.location,
          w.city,
          w.bio,
          w.description,
          ...w.skillTags,
        ].join(' ').toLowerCase();
        return terms.every(searchable.contains);
      }).toList();
    }

    if (_sortBy == 'Highest Rated') {
      list.sort((a, b) => b.rating.compareTo(a.rating));
    } else if (_sortBy == 'Lowest Rate') {
      list.sort((a, b) => a.hourlyRate.compareTo(b.hourlyRate));
    }

    return list;
  }

  void _showSortSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: HomeEaseTheme.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (context) {
        final options = ['Recommended', 'Highest Rated', 'Lowest Rate'];
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Sort Workers By', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: HomeEaseTheme.textPrimary)),
                const SizedBox(height: 12),
                ...options.map((opt) => ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(
                        _sortBy == opt ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
                        color: _sortBy == opt ? HomeEaseTheme.brand : HomeEaseTheme.muted,
                      ),
                      title: Text(opt, style: TextStyle(fontWeight: _sortBy == opt ? FontWeight.w800 : FontWeight.w500)),
                      onTap: () {
                        setState(() => _sortBy = opt);
                        Navigator.pop(context);
                      },
                    )),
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
    final workers = _getFilteredWorkers();

    return Directionality(
      textDirection: LocalizationService.direction,
      child: AppScaffold(
        title: isUrdu ? 'تصدیق شدہ ورکرز' : 'Verified Professionals',
        subtitle: isUrdu
            ? 'قابل اعتماد اور ہنر مند گھریلو معاونین تلاش کریں'
            : 'Explore certified domestic help in your selected area',
        onBack: widget.onBack,
        trailing: IconButton(
          icon: const Icon(Icons.sort_rounded, color: HomeEaseTheme.brand),
          tooltip: 'Sort',
          onPressed: _showSortSheet,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Search Input Pill
            Container(
              decoration: BoxDecoration(
                color: HomeEaseTheme.surface,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: HomeEaseTheme.outline.withValues(alpha: 0.8)),
                boxShadow: HomeEaseTheme.cardShadow,
              ),
              child: TextField(
                controller: _searchController,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: isUrdu ? 'نام، ہنر یا علاقہ تلاش کریں..' : 'Search by name, skill, or area...',
                  hintStyle: const TextStyle(fontSize: 13.5, color: HomeEaseTheme.muted),
                  prefixIcon: const Icon(Icons.search_rounded, color: HomeEaseTheme.brand, size: 22),
                  suffixIcon: _searchController.text.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.close_rounded, size: 18, color: HomeEaseTheme.muted),
                          onPressed: () {
                            _searchController.clear();
                            setState(() {});
                          },
                        )
                      : null,
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                ),
              ),
            ),

            const SizedBox(height: 14),

            // Horizontal Category Filter Pills
            SizedBox(
              height: 48,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _categories.length,
                separatorBuilder: (context, index) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  final cat = _categories[index];
                  final isSelected = _selectedCategory == cat;

                  return Semantics(
                    button: true,
                    selected: isSelected,
                    label: cat == 'All' ? 'All categories' : cat,
                    child: AnimatedScaleTap(
                      onTap: () {
                        HapticFeedback.lightImpact();
                        setState(() => _selectedCategory = cat);
                      },
                      borderRadius: BorderRadius.circular(20),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        decoration: BoxDecoration(
                          color: isSelected ? HomeEaseTheme.brand : Colors.transparent,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: isSelected ? HomeEaseTheme.brand : HomeEaseTheme.outline,
                          ),
                        ),
                        child: Text(
                          isUrdu ? (cat == 'All' ? 'تمام' : LocalizationService.tr(cat.toLowerCase())) : cat,
                          style: TextStyle(
                            color: isSelected ? Colors.white : HomeEaseTheme.textPrimary,
                            fontSize: 12.5,
                            fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),

            const SizedBox(height: 10),

            // Locality Pill Selector
            SizedBox(
              height: 48,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _areas.length,
                separatorBuilder: (context, index) => const SizedBox(width: 6),
                itemBuilder: (context, index) {
                  final area = _areas[index];
                  final isSelected = _selectedArea == area;

                  return AnimatedScaleTap(
                    onTap: () {
                      HapticFeedback.lightImpact();
                      setState(() => _selectedArea = area);
                    },
                    borderRadius: BorderRadius.circular(16),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: isSelected ? HomeEaseTheme.mintSoft : HomeEaseTheme.surfaceHigh,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: isSelected ? HomeEaseTheme.coral : Colors.transparent,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.location_on_outlined,
                            size: 13,
                            color: isSelected ? HomeEaseTheme.brand : HomeEaseTheme.muted,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            area,
                            style: TextStyle(
                              color: isSelected ? HomeEaseTheme.brand : HomeEaseTheme.textSecondary,
                              fontSize: 11.5,
                              fontWeight: isSelected ? FontWeight.w800 : FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),

            const SizedBox(height: 18),

            // Results count and active filter summary
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${workers.length} ${isUrdu ? 'ورکرز دستیاب' : 'workers available'}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: HomeEaseTheme.textSecondary,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    'Sorted by: $_sortBy',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.end,
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: HomeEaseTheme.brand,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 12),

            // Worker Cards List
            if (workers.isEmpty)
              _buildEmptyState(isUrdu)
            else
              ...workers.map((worker) {
                final rec = AIRecommendationEngine.scoreWorker(
                  worker: worker,
                  targetCategory: _selectedCategory != 'All' ? _selectedCategory : worker.role,
                  targetArea: _selectedArea != 'All Areas' ? _selectedArea : worker.location,
                );
                final matchPercent = (rec.score * 100).toInt();
                final rateLabel = worker.hourlyRate > 0 ? 'PKR ${worker.hourlyRate.toInt()} / hr' : 'Rate not set';

                return Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: Semantics(
                    button: true,
                    label: '${worker.name}, ${worker.role}, ${worker.isVerified ? "verified" : "registered"} professional, '
                        'Rating ${worker.rating} out of 5 from ${worker.reviewsCount} reviews, '
                        '${worker.experienceYears} years experience, in ${worker.location}, '
                        '$rateLabel',
                    child: ExcludeSemantics(
                      child: AnimatedScaleTap(
                        onTap: () => widget.onSelectWorker(worker),
                        borderRadius: BorderRadius.circular(22),
                        child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: HomeEaseTheme.surface,
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(color: HomeEaseTheme.outline.withValues(alpha: 0.6)),
                        boxShadow: HomeEaseTheme.cardShadow,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Stack(
                                clipBehavior: Clip.none,
                                children: [
                                  WorkerAvatar(
                                    size: 56,
                                    circular: true,
                                    imageUrl: worker.avatarUrl,
                                    initials: worker.name.isNotEmpty ? worker.name[0] : 'W',
                                  ),
                                  if (worker.isVerified)
                                    Positioned(
                                      bottom: -1,
                                      right: -1,
                                      child: Container(
                                        padding: const EdgeInsets.all(1.5),
                                        decoration: const BoxDecoration(
                                          color: HomeEaseTheme.surface,
                                          shape: BoxShape.circle,
                                        ),
                                        child: const Icon(
                                          Icons.verified_rounded,
                                          size: 16,
                                          color: HomeEaseTheme.statusVerified,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            worker.name,
                                            style: const TextStyle(
                                              fontSize: 15.5,
                                              fontWeight: FontWeight.w800,
                                              color: HomeEaseTheme.textPrimary,
                                              letterSpacing: -0.2,
                                            ),
                                          ),
                                        ),
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                                          decoration: BoxDecoration(
                                            color: HomeEaseTheme.mintSoft,
                                            borderRadius: BorderRadius.circular(8),
                                            border: Border.all(color: const Color(0xFF99F6E4), width: 1),
                                          ),
                                          child: Text(
                                            '$matchPercent% Match',
                                            style: const TextStyle(
                                              fontSize: 10,
                                              fontWeight: FontWeight.w800,
                                              color: HomeEaseTheme.brand,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 3),
                                    Row(
                                      children: [
                                        Flexible(
                                          child: Text(
                                            worker.role,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 12.5,
                                              color: HomeEaseTheme.brand,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Container(
                                          width: 4,
                                          height: 4,
                                          decoration: const BoxDecoration(color: HomeEaseTheme.muted, shape: BoxShape.circle),
                                        ),
                                        const SizedBox(width: 8),
                                        Text(
                                          '${worker.experienceYears} yrs exp',
                                          style: const TextStyle(fontSize: 12, color: HomeEaseTheme.muted),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Row(
                                      children: [
                                        const Icon(Icons.star_rounded, size: 15, color: HomeEaseTheme.starRating),
                                        const SizedBox(width: 2),
                                        Text(
                                          '${worker.rating} (${worker.reviewsCount})',
                                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: HomeEaseTheme.textPrimary),
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            '• ${worker.location} • ${rec.distanceKm.toStringAsFixed(1)} km',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(fontSize: 11.5, color: HomeEaseTheme.muted),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),

                          const SizedBox(height: 12),

                          // Bio Snippet
                          if (worker.bio.isNotEmpty)
                            Text(
                              worker.bio,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12,
                                color: HomeEaseTheme.muted,
                                height: 1.35,
                              ),
                            ),

                          // Skill Tags
                          if (worker.skillTags.isNotEmpty) ...[
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 6,
                              runSpacing: 5,
                              children: worker.skillTags.take(3).map((tag) {
                                return Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3.5),
                                  decoration: BoxDecoration(
                                    color: HomeEaseTheme.surfaceHigh,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    tag,
                                    style: const TextStyle(fontSize: 10.5, color: HomeEaseTheme.textSecondary, fontWeight: FontWeight.w600),
                                  ),
                                );
                              }).toList(),
                            ),
                          ],

                          const SizedBox(height: 12),
                          const Divider(height: 1, color: HomeEaseTheme.hairline),
                          const SizedBox(height: 10),

                          // Bottom Row: Rate & Action Button
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    isUrdu ? 'شرح اجرت' : 'Starting Rate',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 10, color: HomeEaseTheme.muted),
                                  ),
                                  Text(
                                    rateLabel,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w900,
                                      color: HomeEaseTheme.brand,
                                      letterSpacing: -0.2,
                                    ),
                                  ),
                                ],
                              ),
                              ),
                              const SizedBox(width: 8),
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                                    decoration: BoxDecoration(
                                      color: HomeEaseTheme.brand,
                                      borderRadius: BorderRadius.circular(14),
                                      boxShadow: HomeEaseTheme.brandGlow,
                                    ),
                                    child: Row(
                                      children: [
                                        Text(
                                          isUrdu ? 'پروفائل دیکھیں' : 'View Profile',
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontWeight: FontWeight.w800,
                                            fontSize: 12.5,
                                          ),
                                        ),
                                        const SizedBox(width: 4),
                                        const Icon(Icons.arrow_forward_rounded, color: Colors.white, size: 14),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          }),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState(bool isUrdu) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 16),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: const BoxDecoration(
                color: HomeEaseTheme.surfaceHigh,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.person_search_outlined, size: 48, color: HomeEaseTheme.muted),
            ),
            const SizedBox(height: 14),
            Text(
              isUrdu ? 'کوئی ورکر نہیں ملا' : 'No matching professionals',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: HomeEaseTheme.textPrimary),
            ),
            const SizedBox(height: 6),
            Text(
              isUrdu
                  ? 'اپنے فلٹرز کو تبدیل کر کے دوبارہ کوشش کریں۔'
                  : 'Try selecting a different category or locality in Abbottabad.',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 13, color: HomeEaseTheme.muted),
            ),
          ],
        ),
      ),
    );
  }
}
