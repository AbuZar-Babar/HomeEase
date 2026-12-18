import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../services/supabase_auth_service.dart';
import '../models/worker_profile.dart';
import '../services/ai_recommendation_engine.dart';
import '../services/localization_service.dart';
import '../services/worker_repository.dart';
import '../theme/home_ease_theme.dart';
import '../widgets/animated_scale_button.dart';
import '../widgets/home_ease_widgets.dart';
import '../widgets/home_mascot.dart';
import '../widgets/progress_ring_tile.dart';
import '../widgets/rich_serif_title.dart';

class HomeSearchScreen extends StatefulWidget {
  const HomeSearchScreen({
    super.key,
    required this.services,
    required this.selectedServices,
    required this.featuredWorkers,
    required this.onToggleService,
    required this.onOpenWorkers,
    required this.onOpenWorker,
    required this.onLogout,
    required this.onOpenBookings,
    required this.onOpenNotifications,
    required this.unreadNotificationsCount,
    this.onOpenPostJob,
    this.onOpenProfile,
    this.onOpenWorkerMap,
    this.onLanguageChanged,
    this.bottomNavigationBar,
    this.userArea,
    this.onOpenNeedPicker,
    this.activeBookingsCount,
    this.completedBookingsCount,
    this.postedJobsCount,
  });

  final List<String> services;
  final Set<String> selectedServices;
  final List<WorkerProfile> featuredWorkers;
  final ValueChanged<String> onToggleService;
  final VoidCallback onOpenWorkers;
  final ValueChanged<WorkerProfile> onOpenWorker;
  final VoidCallback onLogout;
  final VoidCallback onOpenBookings;
  final VoidCallback onOpenNotifications;
  final int unreadNotificationsCount;
  final VoidCallback? onOpenPostJob;
  final VoidCallback? onOpenProfile;
  final VoidCallback? onOpenWorkerMap;
  final VoidCallback? onLanguageChanged;
  final Widget? bottomNavigationBar;
  final String? userArea;

  /// Opens the "What does your home need today?" picker. Falls back to the
  /// worker list when not provided.
  final VoidCallback? onOpenNeedPicker;

  /// Activity ring tiles; the row is hidden when all three are null.
  final int? activeBookingsCount;
  final int? completedBookingsCount;
  final int? postedJobsCount;

  @override
  State<HomeSearchScreen> createState() => _HomeSearchScreenState();
}

class _HomeSearchScreenState extends State<HomeSearchScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _areaFilter = 'All Areas';
  String _experienceFilter = 'Any Experience';
  bool _showAllTopWorkers = false;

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

    if (_areaFilter != 'All Areas') {
      addArea(_areaFilter);
    }
    for (final w in _liveWorkers) {
      addArea(w.location.isNotEmpty ? w.location : w.area);
      addArea(w.area);
    }
    return seen.toList();
  }

  final List<String> _expRanges = ['Any Experience', '1-2 years', '3-5 years', '5+ years'];

  List<WorkerProfile> _liveWorkers = [];

  @override
  void initState() {
    super.initState();
    _liveWorkers = widget.featuredWorkers;
    if ((widget.userArea ?? '').trim().isNotEmpty) {
      _areaFilter = widget.userArea!.trim();
    }
    _fetchLiveWorkers();
  }

  @override
  void didUpdateWidget(HomeSearchScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.featuredWorkers != oldWidget.featuredWorkers &&
        (widget.featuredWorkers.isNotEmpty || _liveWorkers.isEmpty)) {
      _liveWorkers = widget.featuredWorkers;
    }
  }

  Future<void> _fetchLiveWorkers() async {
    try {
      final workers = await WorkerRepository().fetchWorkers();
      if (mounted) {
        setState(() {
          if (workers.isNotEmpty || _liveWorkers.isEmpty) {
            _liveWorkers = workers;
          }
        });
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  bool _matchesQuery(WorkerProfile worker, String rawQuery) {
    final trimmed = rawQuery.trim().toLowerCase();
    if (trimmed.isEmpty) return true;
    final terms = trimmed.split(RegExp(r'\s+')).where((t) => t.isNotEmpty).toList();
    if (terms.isEmpty) return true;

    final searchable = <String>[
      worker.name,
      worker.role,
      worker.bio,
      worker.description,
      worker.location,
      worker.area,
      worker.city,
      ...worker.skillTags,
    ].join(' ').toLowerCase();

    return terms.every(searchable.contains);
  }

  List<WorkerProfile> _getFilteredWorkers() {
    final candidatePool = _liveWorkers;
    final query = _searchController.text;
    final areaLower = _areaFilter.trim().toLowerCase();

    return candidatePool.where((worker) {
      if (widget.selectedServices.isNotEmpty) {
        final matchesService = widget.selectedServices.any((s) {
          final sLower = s.toLowerCase();
          return worker.role.toLowerCase().contains(sLower) ||
              worker.skillTags.any((t) => t.toLowerCase().contains(sLower));
        });
        if (!matchesService) return false;
      }

      if (!_matchesQuery(worker, query)) {
        return false;
      }

      if (_areaFilter != 'All Areas') {
        final matchesArea = worker.location.toLowerCase().contains(areaLower) ||
            worker.area.toLowerCase().contains(areaLower);
        if (!matchesArea) {
          return false;
        }
      }

      if (_experienceFilter != 'Any Experience') {
        final expYears = worker.experienceYears;
        if (_experienceFilter == '1-2 years' && (expYears < 1 || expYears > 2)) return false;
        if (_experienceFilter == '3-5 years' && (expYears < 3 || expYears > 5)) return false;
        if (_experienceFilter == '5+ years' && expYears < 5) return false;
      }

      return true;
    }).toList();
  }

  void _showLocalitySelector() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return Container(
          decoration: const BoxDecoration(
            color: HomeEaseTheme.surface,
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 4,
                  decoration: BoxDecoration(
                    color: HomeEaseTheme.cardDark,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  const Icon(Icons.location_on_rounded, color: HomeEaseTheme.brand, size: 22),
                  const SizedBox(width: 8),
                  Text(
                    LocalizationService.isUrdu ? 'علاقہ منتخب کریں' : 'Select Abbottabad Area',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: HomeEaseTheme.textPrimary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              ..._areas.map((area) {
                final isSelected = _areaFilter == area;
                return ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  leading: Icon(
                    isSelected ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
                    color: isSelected ? HomeEaseTheme.brand : HomeEaseTheme.muted,
                  ),
                  title: Text(
                    area,
                    style: TextStyle(
                      fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                      color: isSelected ? HomeEaseTheme.brand : HomeEaseTheme.textPrimary,
                    ),
                  ),
                  trailing: area == 'All Areas'
                      ? const Text('Abbottabad', style: TextStyle(color: HomeEaseTheme.muted, fontSize: 12))
                      : const Text('Local Zone', style: TextStyle(color: HomeEaseTheme.muted, fontSize: 12)),
                  onTap: () {
                    setState(() {
                      _areaFilter = area;
                    });
                    Navigator.pop(context);
                  },
                );
              }),
            ],
          ),
        );
      },
    );
  }

  void _showFilterSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: HomeEaseTheme.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return SafeArea(
              child: SingleChildScrollView(
                padding: EdgeInsets.only(
                  left: 22,
                  right: 22,
                  top: 16,
                  bottom: 28 + MediaQuery.of(context).viewInsets.bottom,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 44,
                        height: 4,
                        decoration: BoxDecoration(
                          color: HomeEaseTheme.cardDark,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    const Text(
                      'Advanced Filters',
                      style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: HomeEaseTheme.brand),
                    ),
                    const SizedBox(height: 18),
                    const SectionLabel('Filter by Area'),
                    const SizedBox(height: 6),
                    DropdownButtonFormField<String>(
                      initialValue: _areaFilter,
                      dropdownColor: HomeEaseTheme.surface,
                      decoration: const InputDecoration(contentPadding: EdgeInsets.symmetric(horizontal: 16)),
                      items: _areas.map((area) {
                        return DropdownMenuItem(value: area, child: Text(area, style: const TextStyle(color: HomeEaseTheme.text)));
                      }).toList(),
                      onChanged: (val) {
                        if (val != null) {
                          setModalState(() => _areaFilter = val);
                          setState(() {});
                        }
                      },
                    ),
                    const SizedBox(height: 16),
                    const SectionLabel('Experience Years'),
                    const SizedBox(height: 6),
                    DropdownButtonFormField<String>(
                      initialValue: _experienceFilter,
                      dropdownColor: HomeEaseTheme.surface,
                      decoration: const InputDecoration(contentPadding: EdgeInsets.symmetric(horizontal: 16)),
                      items: _expRanges.map((exp) {
                        return DropdownMenuItem(value: exp, child: Text(exp, style: const TextStyle(color: HomeEaseTheme.text)));
                      }).toList(),
                      onChanged: (val) {
                        if (val != null) {
                          setModalState(() => _experienceFilter = val);
                          setState(() {});
                        }
                      },
                    ),
                    const SizedBox(height: 24),
                    HomeEaseButton(
                      label: 'Apply Filters',
                      onPressed: () {
                        Navigator.pop(context);
                      },
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _onCategoryTapped(String category) {
    setState(() {
      _showAllTopWorkers = true;
    });
    widget.onToggleService(category);
  }

  void _openBestWorkerForCategory(String category) {
    final catLower = category.toLowerCase();
    var candidates = _liveWorkers.where((w) {
      return w.role.toLowerCase().contains(catLower) ||
          w.skillTags.any((t) => t.toLowerCase().contains(catLower));
    }).toList();

    if (candidates.isEmpty) {
      _onCategoryTapped(category);
      return;
    }

    if (_areaFilter != 'All Areas') {
      final areaLower = _areaFilter.toLowerCase();
      final localCandidates = candidates.where((w) {
        return w.location.toLowerCase().contains(areaLower) ||
            w.area.toLowerCase().contains(areaLower);
      }).toList();
      if (localCandidates.isNotEmpty) {
        candidates = localCandidates;
      }
    }

    final targetArea = _areaFilter != 'All Areas'
        ? _areaFilter
        : (candidates.first.location.isNotEmpty ? candidates.first.location : 'Not specified');

    final recs = AIRecommendationEngine.recommendWorkers(
      workers: candidates,
      targetCategory: category,
      targetArea: targetArea,
    );

    final selected = recs.isNotEmpty ? recs.first.worker : candidates.first;
    widget.onOpenWorker(selected);
  }

  void _resetFilters() {
    setState(() {
      _searchController.clear();
      _areaFilter = 'All Areas';
      _experienceFilter = 'Any Experience';
      _showAllTopWorkers = false;
    });
    for (final s in widget.selectedServices.toList()) {
      widget.onToggleService(s);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isUrdu = LocalizationService.isUrdu;
    final filteredList = _getFilteredWorkers();
    final hasQuery = _searchController.text.trim().isNotEmpty;
    final hasFilter = widget.selectedServices.isNotEmpty ||
        _areaFilter != 'All Areas' ||
        _experienceFilter != 'Any Experience';
    final hasActiveSearchOrFilter = hasQuery || hasFilter;

    final targetCategory = widget.selectedServices.isNotEmpty ? widget.selectedServices.first : 'All';
    final targetArea = _areaFilter != 'All Areas'
        ? _areaFilter
        : (_liveWorkers.isNotEmpty ? _liveWorkers.first.location : 'Not specified');
    final aiPool = _areaFilter != 'All Areas'
        ? _liveWorkers.where((w) {
            final areaLower = _areaFilter.toLowerCase();
            return w.location.toLowerCase().contains(areaLower) ||
                w.area.toLowerCase().contains(areaLower);
          }).toList()
        : _liveWorkers;
    final aiRecs = AIRecommendationEngine.recommendWorkers(
      workers: aiPool.isNotEmpty ? aiPool : _liveWorkers,
      targetCategory: targetCategory,
      targetArea: targetArea,
    );

    return Directionality(
      textDirection: LocalizationService.direction,
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light.copyWith(
          statusBarColor: Colors.transparent,
          systemNavigationBarColor: HomeEaseTheme.background,
        ),
        child: Scaffold(
          backgroundColor: HomeEaseTheme.background,
          bottomNavigationBar: widget.bottomNavigationBar,
          body: SafeArea(
            bottom: false,
            child: SingleChildScrollView(
              physics: const ClampingScrollPhysics(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                      _staggered(_buildWelcomeHeader(context, isUrdu), 0),
                      const SizedBox(height: 14),
                      _staggered(_buildSearchArea(context, isUrdu), 1),
                      const SizedBox(height: 20),
                      if (hasActiveSearchOrFilter) ...[
                        _buildActiveFiltersBar(isUrdu, filteredList.length),
                        const SizedBox(height: 16),
                      ],

                      if (hasQuery) ...[
                        _buildWorkersSection(
                          title: isUrdu
                              ? 'تلاش کے نتائج (${filteredList.length})'
                              : 'Search Results (${filteredList.length})',
                          workers: filteredList,
                          isUrdu: isUrdu,
                          isSearchMode: true,
                        ),
                        const SizedBox(height: 24),
                      ],

                      _staggered(_buildHeroCard(isUrdu), 2),
                      if (_buildActivityRow(isUrdu) case final activity?) ...[
                        const SizedBox(height: 26),
                        _staggered(
                          SectionLabel(isUrdu ? 'آپ کی سرگرمی' : 'Your activity'),
                          3,
                        ),
                        const SizedBox(height: 12),
                        _staggered(activity, 4),
                      ],
                      const SizedBox(height: 16),
                      _staggered(_buildPostJobCard(isUrdu), 5),
                      const SizedBox(height: 26),

                      // Service Categories Section (filters inline on dashboard)
                      _staggered(_buildCategoriesHeader(isUrdu), 6),
                      const SizedBox(height: 12),
                      _staggered(_buildCategoryGrid(isUrdu), 7),

                      const SizedBox(height: 26),

                      // Popular Services Section (opens top matching worker directly)
                      _buildTitleOnlyHeader(
                        title: isUrdu ? 'مقبول خدمات' : 'Popular Services',
                      ),
                      const SizedBox(height: 14),
                      _buildPopularServicesCarousel(isUrdu),

                      const SizedBox(height: 26),

                      // AI Recommendations Section
                      SectionLabel(isUrdu ? 'آپ کے لیے تجویز کردہ' : 'Recommended for you'),
                      const SizedBox(height: 12),
                      if (aiRecs.isEmpty)
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
                          decoration: BoxDecoration(
                            color: HomeEaseTheme.surface,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: HomeEaseTheme.outline.withValues(alpha: 0.6)),
                            boxShadow: HomeEaseTheme.cardShadow,
                          ),
                          child: Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: HomeEaseTheme.mintSoft,
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: const Icon(Icons.psychology_outlined, color: HomeEaseTheme.brand, size: 24),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Text(
                                  isUrdu
                                      ? 'نئے تصدیق شدہ ورکرز شامل ہونے پر AI سفارشات یہاں ظاہر ہوں گی۔'
                                      : 'Verified domestic workers matching your locality will appear here.',
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    color: HomeEaseTheme.muted,
                                    height: 1.35,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        )
                      else
                        SizedBox(
                          height: (174 * MediaQuery.textScalerOf(context).scale(1.0)).clamp(174.0, 220.0),
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            clipBehavior: Clip.none,
                            itemCount: aiRecs.length,
                            separatorBuilder: (context, index) => const SizedBox(width: 14),
                            itemBuilder: (context, index) {
                              final rec = aiRecs[index];
                              return _AIWorkerCard(
                                rec: rec,
                                onTap: () => widget.onOpenWorker(rec.worker),
                              );
                            },
                          ),
                        ),

                      if (!hasQuery) ...[
                        const SizedBox(height: 26),
                        _buildWorkersSection(
                          title: hasFilter
                              ? (isUrdu
                                  ? 'مطابقت رکھنے والے ورکرز (${filteredList.length})'
                                  : 'Matching Workers (${filteredList.length})')
                              : (isUrdu ? 'نمایاں ورکرز' : 'Top Verified Workers'),
                          workers: filteredList,
                          isUrdu: isUrdu,
                          isSearchMode: false,
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          ),
        ),
      ),
    );
  }

  Widget _buildActiveFiltersBar(bool isUrdu, int resultCount) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: HomeEaseTheme.mintSoft.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: HomeEaseTheme.brand.withValues(alpha: 0.25)),
      ),
      child: Wrap(
        spacing: 8,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            isUrdu ? '$resultCount نتائج' : '$resultCount matches',
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: HomeEaseTheme.brand,
            ),
          ),
          if (_searchController.text.trim().isNotEmpty)
            _buildFilterChip(
              label: '"${_searchController.text.trim()}"',
              onRemove: () {
                setState(() {
                  _searchController.clear();
                });
              },
            ),
          ...widget.selectedServices.map(
            (service) => _buildFilterChip(
              label: service,
              onRemove: () => widget.onToggleService(service),
            ),
          ),
          if (_areaFilter != 'All Areas')
            _buildFilterChip(
              label: _areaFilter,
              onRemove: () {
                setState(() {
                  _areaFilter = 'All Areas';
                });
              },
            ),
          if (_experienceFilter != 'Any Experience')
            _buildFilterChip(
              label: _experienceFilter,
              onRemove: () {
                setState(() {
                  _experienceFilter = 'Any Experience';
                });
              },
            ),
          TextButton(
            onPressed: _resetFilters,
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              minimumSize: const Size(0, 30),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Text(
              isUrdu ? 'سب صاف کریں' : 'Reset all',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: HomeEaseTheme.brand,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChip({required String label, required VoidCallback onRemove}) {
    return InputChip(
      label: Text(
        label,
        style: const TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          color: HomeEaseTheme.textPrimary,
        ),
      ),
      deleteIcon: const Icon(Icons.close_rounded, size: 15, color: HomeEaseTheme.brand),
      onDeleted: onRemove,
      backgroundColor: HomeEaseTheme.surfaceHigh,
      side: BorderSide(color: HomeEaseTheme.brand.withValues(alpha: 0.3)),
      visualDensity: VisualDensity.compact,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
    );
  }

  Widget _buildWorkersSection({
    required String title,
    required List<WorkerProfile> workers,
    required bool isUrdu,
    required bool isSearchMode,
  }) {
    final showAll = isSearchMode || _showAllTopWorkers || workers.length <= 4;
    final visibleWorkers = showAll ? workers : workers.take(4).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                title,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: HomeEaseTheme.textPrimary,
                  letterSpacing: -0.3,
                ),
              ),
            ),
            if (isSearchMode)
              TextButton.icon(
                onPressed: _resetFilters,
                icon: const Icon(Icons.close_rounded, size: 16),
                label: Text(isUrdu ? 'صاف کریں' : 'Clear'),
                style: TextButton.styleFrom(
                  foregroundColor: HomeEaseTheme.brand,
                  textStyle: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        if (workers.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
            decoration: BoxDecoration(
              color: HomeEaseTheme.surface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: HomeEaseTheme.outline.withValues(alpha: 0.6)),
            ),
            child: Column(
              children: [
                const Icon(Icons.person_search_outlined, size: 44, color: HomeEaseTheme.muted),
                const SizedBox(height: 8),
                Text(
                  isUrdu ? 'کوئی ورکر نہیں ملا۔' : 'No workers matching your search or filters.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: HomeEaseTheme.muted, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 10),
                TextButton(
                  onPressed: _resetFilters,
                  child: Text(isUrdu ? 'فلٹرز ری سیٹ کریں' : 'Reset Filters'),
                ),
              ],
            ),
          )
        else ...[
          ...visibleWorkers.map(
            (worker) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _WorkerListTile(
                worker: worker,
                onTap: () => widget.onOpenWorker(worker),
              ),
            ),
          ),
          if (!isSearchMode && workers.length > 4)
            Center(
              child: TextButton.icon(
                onPressed: () {
                  setState(() {
                    _showAllTopWorkers = !_showAllTopWorkers;
                  });
                },
                icon: Icon(
                  _showAllTopWorkers ? Icons.expand_less_rounded : Icons.expand_more_rounded,
                  size: 18,
                ),
                label: Text(
                  _showAllTopWorkers
                      ? (isUrdu ? 'کم دکھائیں' : 'Show fewer')
                      : (isUrdu
                          ? 'مزید ${workers.length - 4} ورکرز دیکھیں'
                          : 'Show ${workers.length - 4} more on dashboard'),
                ),
                style: TextButton.styleFrom(
                  foregroundColor: HomeEaseTheme.brand,
                  textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                ),
              ),
            ),
        ],
      ],
    );
  }

  /// Top Deep Forest Pine-Teal Container with Curved Bottom Border
  Widget _staggered(Widget child, int order) {
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (reduce) return child;
    return child
        .animate(delay: HomeEaseTheme.staggerStep * order)
        .fadeIn(duration: 320.ms, curve: HomeEaseTheme.curveEmphasized)
        .slideY(begin: 0.06, end: 0, duration: 320.ms, curve: HomeEaseTheme.curveEmphasized);
  }

  /// Welcome row (avatar, "Welcome back", serif name), language pill and bell.
  Widget _buildWelcomeHeader(BuildContext context, bool isUrdu) {
    final currentUser = SupabaseAuthService().currentUser;
    final name = (currentUser?.fullName.trim().isNotEmpty ?? false) ? currentUser!.fullName.trim() : (isUrdu ? 'مہمان' : 'Guest');
    final initial = name.isNotEmpty ? name[0].toUpperCase() : 'A';
    final avatarUrl = currentUser?.avatarUrl?.trim();
    final hasPhoto = avatarUrl != null && (avatarUrl.startsWith('http://') || avatarUrl.startsWith('https://'));
    final unread = widget.unreadNotificationsCount;

    Widget initialText() => Center(
          child: Text(initial, style: HomeEaseTheme.serif(size: 20, weight: FontWeight.w600)),
        );

    return Row(
      children: [
        Semantics(
          label: isUrdu ? 'میری پروفائل' : 'Open Profile',
          button: true,
          child: AnimatedScaleTap(
            scaleFactor: 0.90,
            onTap: widget.onOpenProfile,
            child: Container(
              width: 48,
              height: 48,
              decoration: const BoxDecoration(shape: BoxShape.circle, color: HomeEaseTheme.pine),
              clipBehavior: Clip.antiAlias,
              child: hasPhoto
                  ? Image.network(
                      avatarUrl,
                      width: 48,
                      height: 48,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => initialText(),
                    )
                  : initialText(),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                isUrdu ? 'خوش آمدید' : 'Welcome back',
                style: const TextStyle(fontSize: 13, color: HomeEaseTheme.onDarkMuted),
              ),
              Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: HomeEaseTheme.serif(size: 20, weight: FontWeight.w600),
              ),
            ],
          ),
        ),
        Semantics(
          label: isUrdu ? 'Switch to English' : 'اردو میں تبدیل کریں',
          button: true,
          excludeSemantics: true,
          child: PressScale(
            child: Material(
              color: HomeEaseTheme.surface,
              shape: const StadiumBorder(),
              child: InkWell(
                customBorder: const StadiumBorder(),
                onTap: () {
                  HapticFeedback.lightImpact();
                  LocalizationService.toggleLanguage();
                  widget.onLanguageChanged?.call();
                  setState(() {});
                },
                child: Container(
                  constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  alignment: Alignment.center,
                  child: Text(
                    isUrdu ? 'EN' : 'اردو',
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: HomeEaseTheme.onDark),
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Semantics(
          label: unread > 0
              ? (isUrdu ? 'اطلاعات، $unread نئی' : 'Notifications, $unread unread')
              : (isUrdu ? 'اطلاعات' : 'Notifications'),
          button: true,
          excludeSemantics: true,
          child: PressScale(
            child: Material(
              color: HomeEaseTheme.surface,
              shape: const CircleBorder(),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: () {
                  HapticFeedback.lightImpact();
                  widget.onOpenNotifications();
                },
                child: Container(
                  width: 48,
                  height: 48,
                  constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                  child: Stack(
                    alignment: Alignment.center,
                    clipBehavior: Clip.none,
                    children: [
                      const Icon(Icons.notifications_none_rounded, color: HomeEaseTheme.onDark, size: 21),
                      if (unread > 0)
                        Positioned(
                          right: 6,
                          top: 6,
                          child: Container(
                            constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
                            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                            decoration: BoxDecoration(
                              color: HomeEaseTheme.coral,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: HomeEaseTheme.surface, width: 1.5),
                            ),
                            child: Center(
                              child: Text(
                                unread > 9 ? '9+' : '$unread',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  height: 1.0,
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// Locality chip, search pill (with filters) and the Map / All workers pills.
  Widget _buildSearchArea(BuildContext context, bool isUrdu) {
    final areaDisplay = _areaFilter == 'All Areas' ? 'Abbottabad, PK' : '$_areaFilter, PK';
    final hasExtraFilters = _areaFilter != 'All Areas' || _experienceFilter != 'Any Experience';

    Widget quickPill({required IconData icon, required String label, required VoidCallback onTap}) {
      return Semantics(
        button: true,
        label: label,
        excludeSemantics: true,
        child: PressScale(
          child: Material(
            color: Colors.transparent,
            shape: const StadiumBorder(side: BorderSide(color: HomeEaseTheme.hairline)),
            child: InkWell(
              customBorder: const StadiumBorder(),
              onTap: () {
                HapticFeedback.lightImpact();
                onTap();
              },
              child: Container(
                constraints: const BoxConstraints(minHeight: 48),
                padding: const EdgeInsets.symmetric(horizontal: 14),
                alignment: Alignment.center,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(icon, size: 18, color: HomeEaseTheme.onDark),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: HomeEaseTheme.onDark),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          button: true,
          label: isUrdu ? 'مقام تبدیل کریں: $areaDisplay' : 'Change location: $areaDisplay',
          excludeSemantics: true,
          child: InkWell(
            borderRadius: BorderRadius.circular(HomeEaseTheme.radiusPill),
            onTap: () {
              HapticFeedback.selectionClick();
              _showLocalitySelector();
            },
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 40),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.location_on_outlined, size: 16, color: HomeEaseTheme.coral),
                  const SizedBox(width: 4),
                  Text(
                    areaDisplay,
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: HomeEaseTheme.onDark),
                  ),
                  const Icon(Icons.keyboard_arrow_down_rounded, size: 18, color: HomeEaseTheme.onDarkMuted),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: _searchController,
          textInputAction: TextInputAction.search,
          onChanged: (_) => setState(() {}),
          onSubmitted: (_) {
            FocusScope.of(context).unfocus();
            setState(() {});
          },
          style: const TextStyle(color: HomeEaseTheme.onDark, fontSize: 14, fontWeight: FontWeight.w500),
          decoration: InputDecoration(
            hintText: isUrdu ? 'ورکر، ہنر یا علاقہ تلاش کریں..' : 'Search worker, skill, or area...',
            prefixIcon: const Icon(Icons.search_rounded, color: HomeEaseTheme.onDarkMuted, size: 22),
            filled: true,
            fillColor: HomeEaseTheme.surface,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(HomeEaseTheme.radiusPill),
              borderSide: BorderSide.none,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(HomeEaseTheme.radiusPill),
              borderSide: BorderSide.none,
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(HomeEaseTheme.radiusPill),
              borderSide: const BorderSide(color: HomeEaseTheme.coral, width: 1.5),
            ),
            contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            suffixIcon: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_searchController.text.isNotEmpty)
                  IconButton(
                    tooltip: isUrdu ? 'تلاش صاف کریں' : 'Clear search',
                    icon: const Icon(Icons.close_rounded, size: 18, color: HomeEaseTheme.onDarkMuted),
                    onPressed: () {
                      _searchController.clear();
                      setState(() {});
                    },
                  ),
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    IconButton(
                      tooltip: isUrdu ? 'فلٹرز' : 'Filters',
                      icon: const Icon(Icons.tune_rounded, size: 20, color: HomeEaseTheme.onDark),
                      onPressed: _showFilterSheet,
                    ),
                    if (hasExtraFilters)
                      Positioned(
                        right: 10,
                        top: 10,
                        child: Container(
                          width: 8,
                          height: 8,
                          decoration: const BoxDecoration(color: HomeEaseTheme.coral, shape: BoxShape.circle),
                        ),
                      ),
                  ],
                ),
                const SizedBox(width: 4),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: quickPill(
                icon: Icons.map_rounded,
                label: isUrdu ? 'نقشہ دیکھیں' : 'Map View',
                onTap: () => widget.onOpenWorkerMap?.call(),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: quickPill(
                icon: Icons.people_alt_outlined,
                label: isUrdu ? 'تمام ورکرز' : 'All Workers',
                onTap: widget.onOpenWorkers,
              ),
            ),
          ],
        ),
      ],
    );
  }

  /// Pine hero card: "Not sure who you need today?" + white Find my match pill.
  Widget _buildHeroCard(bool isUrdu) {
    final openPicker = widget.onOpenNeedPicker ?? widget.onOpenWorkers;
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: HomeEaseTheme.pine,
        borderRadius: BorderRadius.circular(28),
      ),
      clipBehavior: Clip.antiAlias,
      padding: const EdgeInsetsDirectional.fromSTEB(22, 22, 8, 22),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                RichSerifTitle(
                  isUrdu ? 'یقین نہیں کہ آج *کس* کی *ضرورت* ہے؟' : 'Not sure *who* you need *today*?',
                  size: 25,
                ),
                const SizedBox(height: 18),
                Semantics(
                  button: true,
                  label: isUrdu ? 'میرا میچ تلاش کریں' : 'Find my match',
                  excludeSemantics: true,
                  child: PressScale(
                    child: Material(
                      color: Colors.white,
                      shape: const StadiumBorder(),
                      child: InkWell(
                        customBorder: const StadiumBorder(),
                        onTap: () {
                          HapticFeedback.lightImpact();
                          openPicker();
                        },
                        child: Container(
                          constraints: const BoxConstraints(minHeight: 48),
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Flexible(
                                child: Text(
                                  isUrdu ? 'میرا میچ تلاش کریں' : 'Find my match',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: HomeEaseTheme.ink),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Icon(
                                isUrdu ? Icons.arrow_back_rounded : Icons.arrow_forward_rounded,
                                size: 18,
                                color: HomeEaseTheme.ink,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const ExcludeSemantics(child: HomeMascot(position: 0, size: 112, idle: false)),
        ],
      ),
    );
  }

  /// Compact card that keeps the old promo's job: post a task, get bids.
  Widget _buildPostJobCard(bool isUrdu) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: HomeEaseTheme.surface,
        borderRadius: BorderRadius.circular(HomeEaseTheme.radiusCard),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: const BoxDecoration(color: HomeEaseTheme.mintSoft, shape: BoxShape.circle),
            child: const Icon(Icons.campaign_outlined, color: HomeEaseTheme.coral, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isUrdu ? 'اپنی مرضی کی مدد چاہیے؟' : 'Need custom help?',
                  style: HomeEaseTheme.serif(size: 17, weight: FontWeight.w600),
                ),
                const SizedBox(height: 2),
                Text(
                  isUrdu ? 'کام پوسٹ کریں اور تصدیق شدہ ورکرز سے بولیاں لیں۔' : 'Post a task and get bids from verified workers.',
                  style: const TextStyle(fontSize: 12.5, height: 1.35, color: HomeEaseTheme.onDarkMuted),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Semantics(
            button: true,
            child: PressScale(
              child: Material(
                color: HomeEaseTheme.coral,
                shape: const StadiumBorder(),
                child: InkWell(
                  customBorder: const StadiumBorder(),
                  onTap: () {
                    HapticFeedback.lightImpact();
                    widget.onOpenPostJob?.call();
                  },
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 44),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    alignment: Alignment.center,
                    child: Text(
                      isUrdu ? 'کام پوسٹ کریں' : 'Post a Job',
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Colors.white),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Three ring tiles summarising the household's activity.
  Widget? _buildActivityRow(bool isUrdu) {
    final active = widget.activeBookingsCount;
    final done = widget.completedBookingsCount;
    final posted = widget.postedJobsCount;
    if (active == null && done == null && posted == null) return null;
    final a = active ?? 0;
    final d = done ?? 0;
    final p = posted ?? 0;
    final total = a + d;
    double share(int n, int of) => of <= 0 ? 0 : n / of;
    return Row(
      children: [
        Expanded(
          child: ProgressRingTile(
            icon: Icons.event_available_outlined,
            value: '$a',
            unit: isUrdu ? 'فعال' : 'active',
            progress: share(a, total),
            onTap: widget.onOpenBookings,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: ProgressRingTile(
            icon: Icons.task_alt_rounded,
            value: '$d',
            unit: isUrdu ? 'مکمل' : 'done',
            progress: share(d, total),
            onTap: widget.onOpenBookings,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: ProgressRingTile(
            icon: Icons.post_add_outlined,
            value: '$p',
            unit: isUrdu ? 'پوسٹ' : 'posted',
            progress: p == 0 ? 0 : (p / (p + 2)).clamp(0.2, 1.0),
            onTap: widget.onOpenPostJob,
          ),
        ),
      ],
    );
  }

  Widget _buildTitleOnlyHeader({required String title}) => SectionLabel(title);

  Widget _buildCategoriesHeader(bool isUrdu) => SectionLabel(isUrdu ? 'خدمات کی اقسام' : 'Service Categories');

  /// Service Categories Grid (filters dashboard inline)
  Widget _buildCategoryGrid(bool isUrdu) {
    final allCategories = [
      _CategoryItem(
        title: isUrdu ? 'صفائی' : 'Cleaning',
        icon: Icons.cleaning_services_outlined,
        filterKey: 'Cleaner',
        color: const Color(0xFF0284C7),
      ),
      _CategoryItem(
        title: isUrdu ? 'کھانا پکانا' : 'Cooking',
        icon: Icons.restaurant_outlined,
        filterKey: 'Cook',
        color: HomeEaseTheme.pine,
      ),
      _CategoryItem(
        title: isUrdu ? 'آیا / دیکھ بھال' : 'Childcare',
        icon: Icons.child_care_outlined,
        filterKey: 'Nanny',
        color: const Color(0xFFD97706),
      ),
      _CategoryItem(
        title: isUrdu ? 'الیکٹریشن' : 'Electrician',
        icon: Icons.electrical_services_outlined,
        filterKey: 'Electrician',
        color: const Color(0xFF7C3AED),
      ),
      _CategoryItem(
        title: isUrdu ? 'پلمبر' : 'Plumber',
        icon: Icons.plumbing_outlined,
        filterKey: 'Plumber',
        color: const Color(0xFF0369A1),
      ),
      _CategoryItem(
        title: isUrdu ? 'گھریلو مدد' : 'Maid',
        icon: Icons.dry_cleaning_outlined,
        filterKey: 'Maid',
        color: const Color(0xFF0D9488),
      ),
      _CategoryItem(
        title: isUrdu ? 'بزرگوں کی دیکھ بھال' : 'Caregiver',
        icon: Icons.elderly_outlined,
        filterKey: 'Caregiver',
        color: const Color(0xFFBE185D),
      ),
      _CategoryItem(
        title: isUrdu ? 'پینٹر' : 'Painter',
        icon: Icons.format_paint_outlined,
        filterKey: 'Painter',
        color: HomeEaseTheme.statusPending,
      ),
      _CategoryItem(
        title: isUrdu ? 'بڑھئی' : 'Carpenter',
        icon: Icons.carpenter_outlined,
        filterKey: 'Carpenter',
        color: const Color(0xFF4338CA),
      ),
    ];

    final categories = allCategories;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, 1.4);

    return SizedBox(
      height: 108 * textScale,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        itemCount: categories.length,
        separatorBuilder: (_, __) => const SizedBox(width: 10),
        itemBuilder: (context, index) {
          final item = categories[index];
          final isSelected = widget.selectedServices.contains(item.filterKey);

          return Semantics(
            button: true,
            selected: isSelected,
            child: AnimatedScaleTap(
              onTap: () {
                HapticFeedback.lightImpact();
                _onCategoryTapped(item.filterKey);
              },
              borderRadius: BorderRadius.circular(HomeEaseTheme.radiusTile),
              child: AnimatedContainer(
                duration: HomeEaseTheme.animNormal,
                curve: HomeEaseTheme.curveEmphasized,
                width: 96 * textScale,
                padding: const EdgeInsets.fromLTRB(10, 14, 10, 10),
                decoration: BoxDecoration(
                  color: isSelected ? HomeEaseTheme.pine : HomeEaseTheme.surface,
                  borderRadius: BorderRadius.circular(HomeEaseTheme.radiusTile),
                  border: Border.all(
                    color: isSelected ? HomeEaseTheme.coral : Colors.transparent,
                    width: 1.5,
                  ),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: isSelected ? HomeEaseTheme.coral : HomeEaseTheme.surfaceHigh,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(item.icon, color: HomeEaseTheme.onDark, size: 21),
                    ),
                    Text(
                      item.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                        color: HomeEaseTheme.onDark,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  /// Popular Services Photo Carousel
  Widget _buildPopularServicesCarousel(bool isUrdu) {
    final popularList = [
      _PopularServiceItem(
        title: isUrdu ? 'گھر کی گہری صفائی' : 'Deep Home Cleaning',
        category: 'Cleaner',
        priceTag: 'PKR 2,500',
        rating: '4.9',
        imageUrl: 'https://images.unsplash.com/photo-1581578731548-c64695cc6952?auto=format&fit=crop&w=500&q=80',
        accentColor: HomeEaseTheme.teal,
      ),
      _PopularServiceItem(
        title: isUrdu ? 'دیسی کھانا اور باورچی' : 'Traditional Desi Chef',
        category: 'Cook',
        priceTag: 'PKR 3,000',
        rating: '4.8',
        imageUrl: 'https://images.unsplash.com/photo-1556910103-1c02745aae4d?auto=format&fit=crop&w=500&q=80',
        accentColor: HomeEaseTheme.pine,
      ),
      _PopularServiceItem(
        title: isUrdu ? 'بچوں کی تربیت اور آیا' : 'Childcare & Babysitting',
        category: 'Nanny',
        priceTag: 'PKR 2,800',
        rating: '4.9',
        imageUrl: 'https://images.unsplash.com/photo-1502086223501-7ea6ecd79368?auto=format&fit=crop&w=500&q=80',
        accentColor: HomeEaseTheme.blue,
      ),
      _PopularServiceItem(
        title: isUrdu ? 'گھریلو مرمت اور پینٹنگ' : 'Home Repairs & Paint',
        category: 'Painter',
        priceTag: 'PKR 1,800',
        rating: '4.7',
        imageUrl: 'https://images.unsplash.com/photo-1621905251189-08b45d6a269e?auto=format&fit=crop&w=500&q=80',
        accentColor: HomeEaseTheme.plum,
      ),
    ];

    return SizedBox(
      height: 188,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        itemCount: popularList.length,
        separatorBuilder: (context, index) => const SizedBox(width: 14),
        itemBuilder: (context, index) {
          final item = popularList[index];

          return AnimatedScaleTap(
            onTap: () {
              HapticFeedback.lightImpact();
              _openBestWorkerForCategory(item.category);
            },
            borderRadius: BorderRadius.circular(22),
            child: Container(
              width: 220,
              decoration: BoxDecoration(
                color: HomeEaseTheme.surface,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: HomeEaseTheme.outline.withValues(alpha: 0.6)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.0),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              clipBehavior: Clip.antiAlias,
              child: Stack(
                children: [
                  // Image Preview with Fallback
                  Positioned.fill(
                    child: Image.network(
                      item.imageUrl,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) {
                        return Container(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [item.accentColor, item.accentColor.withValues(alpha: 0.6)],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                          ),
                          child: Center(
                            child: Icon(Icons.home_repair_service_rounded, color: Colors.white.withValues(alpha: 0.7), size: 40),
                          ),
                        );
                      },
                    ),
                  ),

                  // Dark Gradient Overlay for Readability
                  Positioned.fill(
                    child: Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            Colors.transparent,
                            Colors.black.withValues(alpha: 0.2),
                            Colors.black.withValues(alpha: 0.8),
                          ],
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                        ),
                      ),
                    ),
                  ),

                  // Rating Badge Top-Right
                  Positioned(
                    top: 10,
                    right: 10,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.45),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.star_rounded, color: HomeEaseTheme.sun, size: 14),
                          const SizedBox(width: 3),
                          Text(
                            item.rating,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // Title and Price Tag Bottom
                  Positioned(
                    left: 14,
                    right: 14,
                    bottom: 12,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.2,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              item.priceTag,
                              style: const TextStyle(
                                color: HomeEaseTheme.brandSoft,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: HomeEaseTheme.surface,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Text(
                                'Book',
                                style: TextStyle(
                                  color: HomeEaseTheme.brand,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _CategoryItem {
  const _CategoryItem({
    required this.title,
    required this.icon,
    required this.filterKey,
    required this.color,
  });

  final String title;
  final IconData icon;
  final String filterKey;
  final Color color;
}

class _PopularServiceItem {
  const _PopularServiceItem({
    required this.title,
    required this.category,
    required this.priceTag,
    required this.rating,
    required this.imageUrl,
    required this.accentColor,
  });

  final String title;
  final String category;
  final String priceTag;
  final String rating;
  final String imageUrl;
  final Color accentColor;
}

class _AIWorkerCard extends StatelessWidget {
  const _AIWorkerCard({required this.rec, required this.onTap});

  final AIRecommendationResult rec;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final worker = rec.worker;
    final matchPercent = (rec.score * 100).toInt();
    final rateLabel = worker.hourlyRate > 0 ? 'Rs. ${worker.hourlyRate.toInt()}/hr' : 'Rate not set';

    return AnimatedScaleTap(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        width: 240,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: HomeEaseTheme.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: HomeEaseTheme.outline.withValues(alpha: 0.6)),
          boxShadow: HomeEaseTheme.cardShadow,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    WorkerAvatar(
                      circular: true,
                      size: 40,
                      imageUrl: worker.avatarUrl,
                      initials: worker.name.isNotEmpty ? worker.name[0] : 'W',
                    ),
                    if (worker.isVerified)
                      Positioned(
                        bottom: -1,
                        right: -1,
                        child: Container(
                          padding: const EdgeInsets.all(1),
                          decoration: const BoxDecoration(
                            color: HomeEaseTheme.surface,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.verified_rounded,
                            size: 13,
                            color: HomeEaseTheme.statusVerified,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        worker.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13.5,
                          color: HomeEaseTheme.textPrimary,
                          letterSpacing: -0.2,
                        ),
                      ),
                      Text(
                        worker.role,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: HomeEaseTheme.brand,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                  decoration: BoxDecoration(
                    color: HomeEaseTheme.mintSoft,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: HomeEaseTheme.brandSoft, width: 1),
                  ),
                  child: Text(
                    '$matchPercent%',
                    style: const TextStyle(
                      color: HomeEaseTheme.brand,
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                const Icon(Icons.location_on_outlined, size: 13, color: HomeEaseTheme.brand),
                const SizedBox(width: 3),
                Expanded(
                  child: Text(
                    '${worker.location} • ${rec.distanceKm.toStringAsFixed(1)} km',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11, color: HomeEaseTheme.muted),
                  ),
                ),
                Text(
                  rateLabel,
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: HomeEaseTheme.textPrimary,
                  ),
                ),
              ],
            ),
            const Spacer(),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: HomeEaseTheme.surfaceHigh,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  const Icon(Icons.auto_awesome, size: 12, color: HomeEaseTheme.brand),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Text(
                      '$matchPercent% Match • ${rec.distanceKm.toStringAsFixed(1)} km away',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: HomeEaseTheme.brand,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WorkerListTile extends StatelessWidget {
  const _WorkerListTile({required this.worker, required this.onTap});

  final WorkerProfile worker;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isUrdu = LocalizationService.isUrdu;
    final rec = AIRecommendationEngine.scoreWorker(
      worker: worker,
      targetCategory: worker.role,
      targetArea: worker.area.isNotEmpty ? worker.area : worker.location,
    );
    final matchPercent = (rec.score * 100).toInt();
    final rateLabel = worker.hourlyRate > 0 ? 'Rs. ${worker.hourlyRate.toInt()}/hr' : 'Rate not set';

    return AnimatedScaleTap(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: HomeEaseCard(
        color: HomeEaseTheme.surface,
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                WorkerAvatar(
                  circular: true,
                  size: 48,
                  imageUrl: worker.avatarUrl,
                  initials: worker.name.isNotEmpty ? worker.name[0] : 'W',
                ),
                if (worker.isVerified)
                  Positioned(
                    bottom: -1,
                    right: -1,
                    child: Container(
                      padding: const EdgeInsets.all(1),
                      decoration: const BoxDecoration(
                        color: HomeEaseTheme.surface,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.verified_rounded,
                        size: 15,
                        color: HomeEaseTheme.statusVerified,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${worker.name} • ${worker.role}',
                          style: const TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                            color: HomeEaseTheme.textPrimary,
                            letterSpacing: -0.2,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: HomeEaseTheme.mintSoft,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          '$matchPercent% Match',
                          style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: HomeEaseTheme.brand),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      const Icon(Icons.star_rounded, size: 14, color: HomeEaseTheme.starRating),
                      const SizedBox(width: 2),
                      Flexible(
                        child: Text(
                          '${worker.rating}  •  ${worker.location}  •  ${rec.distanceKm.toStringAsFixed(1)} km',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          rateLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: HomeEaseTheme.brand,
                          ),
                        ),
                      ),
                      if (rec.matchReasons.isNotEmpty) ...[
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '• ${rec.matchReasons.first}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 10, color: HomeEaseTheme.statusVerified, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: HomeEaseTheme.brand,
                borderRadius: BorderRadius.circular(12),
                boxShadow: HomeEaseTheme.brandGlow,
              ),
              child: Text(
                isUrdu ? 'بک کریں' : 'Book',
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Colors.white, letterSpacing: 0.1),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
