import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/supabase_auth_service.dart';
import '../models/worker_profile.dart';
import '../services/ai_recommendation_engine.dart';
import '../services/localization_service.dart';
import '../services/worker_repository.dart';
import '../theme/home_ease_theme.dart';
import '../widgets/animated_scale_button.dart';
import '../widgets/home_ease_widgets.dart';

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

  @override
  State<HomeSearchScreen> createState() => _HomeSearchScreenState();
}

class _HomeSearchScreenState extends State<HomeSearchScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _areaFilter = 'All Areas';
  String _experienceFilter = 'Any Experience';
  bool _showAllCategories = false;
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
            color: Colors.white,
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
                      fontWeight: FontWeight.w800,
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
                      fontWeight: isSelected ? FontWeight.w800 : FontWeight.w500,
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
          systemNavigationBarColor: Colors.white,
        ),
        child: Scaffold(
          backgroundColor: const Color(0xFFF8FAFC),
          bottomNavigationBar: widget.bottomNavigationBar,
          body: SingleChildScrollView(
            physics: const ClampingScrollPhysics(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Top Pine-Teal Curved Header (Reference Style)
                _buildCurvedHeader(context, isUrdu),

                // Main Content Body
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 22),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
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

                      // Service Categories Section (filters inline on dashboard)
                      _buildCategoriesHeader(isUrdu),
                      const SizedBox(height: 14),
                      _buildCategoryGrid(isUrdu),

                      const SizedBox(height: 26),

                      // Popular Services Section (opens top matching worker directly)
                      _buildTitleOnlyHeader(
                        title: isUrdu ? 'مقبول خدمات' : 'Popular Services',
                      ),
                      const SizedBox(height: 14),
                      _buildPopularServicesCarousel(isUrdu),

                      const SizedBox(height: 26),

                      // AI Recommendations Section
                      Row(
                        children: [
                          const Icon(Icons.auto_awesome_rounded, color: HomeEaseTheme.brand, size: 20),
                          const SizedBox(width: 8),
                          Text(
                            isUrdu ? 'AI اسمارٹ سفارشات' : 'AI Recommended for You',
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: HomeEaseTheme.textPrimary,
                              letterSpacing: -0.3,
                            ),
                          ),
                          const Spacer(),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                            decoration: BoxDecoration(
                              color: HomeEaseTheme.mintSoft,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.bolt_rounded, size: 13, color: HomeEaseTheme.brand),
                                SizedBox(width: 3),
                                Text(
                                  'Smart Match',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    color: HomeEaseTheme.brand,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      if (aiRecs.isEmpty)
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
                          decoration: BoxDecoration(
                            color: Colors.white,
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
              fontWeight: FontWeight.w800,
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
                fontWeight: FontWeight.w800,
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
      backgroundColor: Colors.white,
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
                  fontWeight: FontWeight.w800,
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
              color: Colors.white,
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
                  textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
                ),
              ),
            ),
        ],
      ],
    );
  }

  /// Top Deep Forest Pine-Teal Container with Curved Bottom Border
  Widget _buildCurvedHeader(BuildContext context, bool isUrdu) {
    final currentUser = SupabaseAuthService().currentUser;
    final areaDisplay = _areaFilter == 'All Areas' ? 'Abbottabad, PK' : '$_areaFilter, PK';

    return Container(
      decoration: BoxDecoration(
        color: HomeEaseTheme.brand,
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(36)),
        boxShadow: [
          BoxShadow(
            color: HomeEaseTheme.brand.withValues(alpha: 0.35),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Top Row: Location Selector | Notification Bell | User Avatar
              Row(
                children: [
                  // Location Indicator
                  Semantics(
                    button: true,
                    label: isUrdu
                        ? 'آپ کا مقام: $areaDisplay، تبدیل کرنے کے لیے ٹیپ کریں'
                        : 'Location: $areaDisplay. Tap to change area',
                    child: AnimatedScaleTap(
                      onTap: () {
                        HapticFeedback.lightImpact();
                        _showLocalitySelector();
                      },
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(7),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.16),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.location_on_outlined, color: Colors.white, size: 20),
                          ),
                          const SizedBox(width: 8),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                isUrdu ? 'آپ کا مقام' : 'Your Location',
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.75),
                                  fontSize: 11,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              const SizedBox(height: 1),
                              Row(
                                children: [
                                  Text(
                                    areaDisplay,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 15,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: -0.2,
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  const Icon(Icons.keyboard_arrow_down_rounded, color: Colors.white, size: 18),
                                ],
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),

                  const Spacer(),

                  // 1-Tap Language Switcher Pill (EN | اردو)
                  Semantics(
                    label: isUrdu ? 'Switch to English' : 'اردو میں تبدیل کریں',
                    button: true,
                    child: AnimatedScaleTap(
                      onTap: () {
                        HapticFeedback.lightImpact();
                        LocalizationService.toggleLanguage();
                        setState(() {});
                        widget.onLanguageChanged?.call();
                      },
                      child: Container(
                        height: 40,
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.28),
                            width: 1,
                          ),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          isUrdu ? 'EN' : 'اردو',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                            fontSize: 12.5,
                            letterSpacing: 0.2,
                          ),
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(width: 8),

                  // Notification Bell with Unread Badge Counter (>= 48x48dp touch target)
                  Semantics(
                    button: true,
                    label: widget.unreadNotificationsCount > 0
                        ? (isUrdu
                            ? 'اطلاعات، ${widget.unreadNotificationsCount} نئی'
                            : 'Notifications, ${widget.unreadNotificationsCount} unread')
                        : (isUrdu ? 'اطلاعات' : 'Notifications'),
                    child: AnimatedScaleTap(
                      onTap: () {
                        HapticFeedback.lightImpact();
                        widget.onOpenNotifications();
                      },
                      child: Container(
                        constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Stack(
                          alignment: Alignment.center,
                          clipBehavior: Clip.none,
                          children: [
                            const Icon(Icons.notifications_none_rounded, color: Colors.white, size: 24),
                            if (widget.unreadNotificationsCount > 0)
                              Positioned(
                                top: 4,
                                right: 4,
                                child: Container(
                                  constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
                                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: HomeEaseTheme.statusConflict,
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(color: Colors.white, width: 1.5),
                                  ),
                                  child: Center(
                                    child: Text(
                                      widget.unreadNotificationsCount > 9 ? '9+' : '${widget.unreadNotificationsCount}',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 10,
                                        fontWeight: FontWeight.w800,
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

                  const SizedBox(width: 10),

                  // User Avatar (opens profile)
                  Semantics(
                    label: LocalizationService.isUrdu ? 'میری پروفائل' : 'Open Profile',
                    button: true,
                    child: AnimatedScaleTap(
                      scaleFactor: 0.90,
                      onTap: widget.onOpenProfile,
                      child: Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white.withValues(alpha: 0.5), width: 1.5),
                          color: Colors.white.withValues(alpha: 0.2),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: (currentUser?.avatarUrl != null &&
                                currentUser!.avatarUrl!.trim().isNotEmpty &&
                                (currentUser.avatarUrl!.startsWith('http://') ||
                                    currentUser.avatarUrl!.startsWith('https://')))
                            ? Image.network(
                                currentUser.avatarUrl!.trim(),
                                width: 44,
                                height: 44,
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) => Center(
                                  child: Text(
                                    (currentUser.fullName.isNotEmpty)
                                        ? currentUser.fullName[0].toUpperCase()
                                        : 'A',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w800,
                                      fontSize: 16,
                                    ),
                                  ),
                                ),
                              )
                            : Center(
                                child: Text(
                                  (currentUser?.fullName.isNotEmpty == true)
                                      ? currentUser!.fullName[0].toUpperCase()
                                      : 'A',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 16,
                                  ),
                                ),
                              ),
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 18),

              // Search Bar Pill
              Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(28),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.08),
                      blurRadius: 14,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: TextField(
                  controller: _searchController,
                  textInputAction: TextInputAction.search,
                  onChanged: (text) {
                    setState(() {});
                  },
                  onSubmitted: (_) {
                    FocusScope.of(context).unfocus();
                    setState(() {});
                  },
                  style: const TextStyle(
                    color: HomeEaseTheme.textPrimary,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                  decoration: InputDecoration(
                    hintText: isUrdu
                        ? 'ورکر، ہنر یا علاقہ تلاش کریں..'
                        : 'Search worker, skill, or area...',
                    hintStyle: TextStyle(
                      color: HomeEaseTheme.muted.withValues(alpha: 0.75),
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
                    prefixIcon: const Icon(Icons.search_rounded, color: HomeEaseTheme.brand, size: 22),
                    suffixIcon: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (_searchController.text.isNotEmpty)
                          IconButton(
                            tooltip: isUrdu ? 'تلاش صاف کریں' : 'Clear search',
                            icon: const Icon(Icons.close_rounded, size: 18, color: HomeEaseTheme.muted),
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
                              icon: const Icon(Icons.tune_rounded, size: 20, color: HomeEaseTheme.brand),
                              onPressed: _showFilterSheet,
                            ),
                            if (_areaFilter != 'All Areas' || _experienceFilter != 'Any Experience')
                              Positioned(
                                right: 10,
                                top: 10,
                                child: Container(
                                  width: 8,
                                  height: 8,
                                  decoration: const BoxDecoration(
                                    color: HomeEaseTheme.statusConflict,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                    border: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  ),
                ),
              ),

              const SizedBox(height: 12),

              // Search Action Bar: Map View Button & Browse Workers
              Row(
                children: [
                  Expanded(
                    child: Semantics(
                      button: true,
                      label: isUrdu ? 'نقشہ دیکھیں' : 'Map View',
                      child: AnimatedScaleTap(
                        onTap: () {
                          HapticFeedback.lightImpact();
                          widget.onOpenWorkerMap?.call();
                        },
                        child: Container(
                          height: 48,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.32),
                              width: 1.2,
                            ),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(Icons.map_rounded, color: Colors.white, size: 20),
                              const SizedBox(width: 8),
                              Text(
                                isUrdu ? 'نقشہ دیکھیں' : 'Map View',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13.5,
                                  letterSpacing: 0.2,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Semantics(
                      button: true,
                      label: isUrdu ? 'تمام ورکرز' : 'All Workers',
                      child: AnimatedScaleTap(
                        onTap: () {
                          HapticFeedback.lightImpact();
                          widget.onOpenWorkers();
                        },
                        child: Container(
                          height: 48,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.32),
                              width: 1.2,
                            ),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(Icons.people_alt_rounded, color: Colors.white, size: 20),
                              const SizedBox(width: 8),
                              Text(
                                isUrdu ? 'تمام ورکرز' : 'All Workers',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13.5,
                                  letterSpacing: 0.2,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 18),

              // Hero Promo Banner Card ("YOUR SOLUTION, ONE TAP AWAY!")
              _buildHeroPromoBanner(context, isUrdu),
            ],
          ),
        ),
      ),
    );
  }

  /// Hero Promo Card inside the Pine-Teal Header (1:1 with Reference)
  Widget _buildHeroPromoBanner(BuildContext context, bool isUrdu) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.22),
          width: 1,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Left Content
          Expanded(
            flex: 6,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isUrdu ? 'آپ کا حل، ایک کلک پر!' : 'YOUR SOLUTION, ONE\nTAP AWAY!',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                    height: 1.2,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  isUrdu
                      ? 'اپنی ضرورت کے مطابق کام پوسٹ کریں اور مقامی ورکرز سے بولی حاصل کریں۔'
                      : 'Need custom help? Post a task & get bids from verified local workers.',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.88),
                    fontSize: 11.5,
                    height: 1.3,
                  ),
                ),
                const SizedBox(height: 14),
                // White "Post a Job" Pill Button (distinct from All Workers)
                AnimatedScaleTap(
                  onTap: () {
                    HapticFeedback.lightImpact();
                    if (widget.onOpenPostJob != null) {
                      widget.onOpenPostJob!();
                    } else {
                      widget.onOpenBookings();
                    }
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 9),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.14),
                          blurRadius: 8,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.post_add_rounded, color: HomeEaseTheme.brand, size: 16),
                        const SizedBox(width: 6),
                        Text(
                          isUrdu ? 'کام پوسٹ کریں' : 'Post a Job',
                          style: const TextStyle(
                            color: HomeEaseTheme.brand,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.2,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(width: 8),

          // Right Isometric Room Illustration
          Expanded(
            flex: 5,
            child: _buildIsometricVisual(),
          ),
        ],
      ),
    );
  }

  /// Stylized Isometric Visual representing domestic repair & home services
  Widget _buildIsometricVisual() {
    return ExcludeSemantics(
      child: SizedBox(
        height: 116,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Isometric Backdrop Base
          Transform(
            transform: Matrix4.identity()
              ..setEntry(3, 2, 0.001)
              ..rotateX(-0.1)
              ..rotateZ(0.05),
            alignment: Alignment.center,
            child: Container(
              width: 104,
              height: 100,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Colors.white.withValues(alpha: 0.35),
                    Colors.white.withValues(alpha: 0.1),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.white.withValues(alpha: 0.3)),
              ),
              child: Stack(
                children: [
                  Positioned(
                    top: 10,
                    right: 10,
                    child: Container(
                      width: 32,
                      height: 14,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.5),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                  Positioned(
                    bottom: 12,
                    left: 12,
                    child: Container(
                      width: 44,
                      height: 20,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.4),
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Central Floating Service Icons & Badges
          Positioned(
            top: 10,
            child: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.15),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: const Icon(
                Icons.home_repair_service_rounded,
                color: HomeEaseTheme.brand,
                size: 26,
              ),
            ),
          ),

          Positioned(
            bottom: 10,
            left: 12,
            child: Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                color: const Color(0xFFE6F4F1),
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 1.5),
              ),
              child: const Icon(
                Icons.cleaning_services_rounded,
                color: HomeEaseTheme.brand,
                size: 16,
              ),
            ),
          ),

          Positioned(
            bottom: 14,
            right: 12,
            child: Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF7ED),
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 1.5),
              ),
              child: const Icon(
                Icons.restaurant_rounded,
                color: Color(0xFFEA580C),
                size: 16,
              ),
            ),
          ),
        ],
      ),
    ),
  );
  }

  Widget _buildTitleOnlyHeader({required String title}) {
    return Text(
      title,
      style: const TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w800,
        color: HomeEaseTheme.textPrimary,
        letterSpacing: -0.3,
      ),
    );
  }

  Widget _buildCategoriesHeader(bool isUrdu) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          isUrdu ? 'خدمات کی اقسام' : 'Service Categories',
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: HomeEaseTheme.textPrimary,
            letterSpacing: -0.3,
          ),
        ),
        AnimatedScaleTap(
          onTap: () {
            HapticFeedback.lightImpact();
            setState(() {
              _showAllCategories = !_showAllCategories;
            });
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: [
                Text(
                  _showAllCategories
                      ? (isUrdu ? 'کم دکھائیں' : 'Show less')
                      : (isUrdu ? 'مزید اقسام' : 'More (9)'),
                  style: const TextStyle(
                    color: HomeEaseTheme.brand,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(width: 2),
                Icon(
                  _showAllCategories ? Icons.keyboard_arrow_up_rounded : Icons.keyboard_arrow_down_rounded,
                  color: HomeEaseTheme.brand,
                  size: 18,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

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
        color: const Color(0xFF0F594E),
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
        color: const Color(0xFFB45309),
      ),
      _CategoryItem(
        title: isUrdu ? 'بڑھئی' : 'Carpenter',
        icon: Icons.carpenter_outlined,
        filterKey: 'Carpenter',
        color: const Color(0xFF4338CA),
      ),
    ];

    final categories = _showAllCategories ? allCategories : allCategories.take(4).toList();

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final crossAxisCount = width >= 720 ? 4 : 2;
        final itemWidth = (width - ((crossAxisCount - 1) * 12)) / crossAxisCount;
        final aspectRatio = (itemWidth / 64).clamp(2.1, 3.6);

        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: categories.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: crossAxisCount,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: aspectRatio,
          ),
      itemBuilder: (context, index) {
        final item = categories[index];
        final isSelected = widget.selectedServices.contains(item.filterKey);

        return AnimatedScaleTap(
          onTap: () {
            HapticFeedback.lightImpact();
            _onCategoryTapped(item.filterKey);
          },
          borderRadius: BorderRadius.circular(18),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: isSelected ? HomeEaseTheme.brand : HomeEaseTheme.outline.withValues(alpha: 0.6),
                width: isSelected ? 1.5 : 1,
              ),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF0F172A).withValues(alpha: 0.03),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: isSelected ? HomeEaseTheme.brand : HomeEaseTheme.mintSoft,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    item.icon,
                    color: isSelected ? Colors.white : HomeEaseTheme.brand,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    item.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: isSelected ? FontWeight.w800 : FontWeight.w700,
                      color: HomeEaseTheme.textPrimary,
                    ),
                  ),
                ),
                Icon(
                  Icons.chevron_right_rounded,
                  size: 18,
                  color: isSelected ? HomeEaseTheme.brand : HomeEaseTheme.muted.withValues(alpha: 0.6),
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

  /// Popular Services Photo Carousel
  Widget _buildPopularServicesCarousel(bool isUrdu) {
    final popularList = [
      _PopularServiceItem(
        title: isUrdu ? 'گھر کی گہری صفائی' : 'Deep Home Cleaning',
        category: 'Cleaner',
        priceTag: 'PKR 2,500',
        rating: '4.9',
        imageUrl: 'https://images.unsplash.com/photo-1581578731548-c64695cc6952?auto=format&fit=crop&w=500&q=80',
        accentColor: const Color(0xFF0284C7),
      ),
      _PopularServiceItem(
        title: isUrdu ? 'دیسی کھانا اور باورچی' : 'Traditional Desi Chef',
        category: 'Cook',
        priceTag: 'PKR 3,000',
        rating: '4.8',
        imageUrl: 'https://images.unsplash.com/photo-1556910103-1c02745aae4d?auto=format&fit=crop&w=500&q=80',
        accentColor: const Color(0xFF0F594E),
      ),
      _PopularServiceItem(
        title: isUrdu ? 'بچوں کی تربیت اور آیا' : 'Childcare & Babysitting',
        category: 'Nanny',
        priceTag: 'PKR 2,800',
        rating: '4.9',
        imageUrl: 'https://images.unsplash.com/photo-1502086223501-7ea6ecd79368?auto=format&fit=crop&w=500&q=80',
        accentColor: const Color(0xFFD97706),
      ),
      _PopularServiceItem(
        title: isUrdu ? 'گھریلو مرمت اور پینٹنگ' : 'Home Repairs & Paint',
        category: 'Painter',
        priceTag: 'PKR 1,800',
        rating: '4.7',
        imageUrl: 'https://images.unsplash.com/photo-1621905251189-08b45d6a269e?auto=format&fit=crop&w=500&q=80',
        accentColor: const Color(0xFF7C3AED),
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
                color: Colors.white,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: HomeEaseTheme.outline.withValues(alpha: 0.6)),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF0F172A).withValues(alpha: 0.05),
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
                          const Icon(Icons.star_rounded, color: Color(0xFFF59E0B), size: 14),
                          const SizedBox(width: 3),
                          Text(
                            item.rating,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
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
                            fontWeight: FontWeight.w800,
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
                                color: Color(0xFF99F6E4),
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Text(
                                'Book',
                                style: TextStyle(
                                  color: HomeEaseTheme.brand,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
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
          color: Colors.white,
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
                            color: Colors.white,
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
                          fontWeight: FontWeight.w800,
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
                    border: Border.all(color: const Color(0xFF99F6E4), width: 1),
                  ),
                  child: Text(
                    '$matchPercent%',
                    style: const TextStyle(
                      color: HomeEaseTheme.brand,
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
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
                    fontWeight: FontWeight.w800,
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
                color: const Color(0xFFF1F5F9),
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
        color: Colors.white,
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
                        color: Colors.white,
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
                            fontWeight: FontWeight.w800,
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
                      Text(
                        '${worker.rating}  •  ${worker.location}  •  ${rec.distanceKm.toStringAsFixed(1)} km',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Text(
                        rateLabel,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: HomeEaseTheme.brand,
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
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Colors.white, letterSpacing: 0.1),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
