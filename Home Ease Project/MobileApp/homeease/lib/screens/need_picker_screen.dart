import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../services/localization_service.dart';
import '../theme/home_ease_theme.dart';
import '../widgets/home_ease_widgets.dart';
import '../widgets/home_mascot.dart';
import '../widgets/rich_serif_title.dart';
import '../theme/home_ease_icons.dart';

/// One choice in the picker.
class NeedOption {
  const NeedOption({
    required this.kind,
    required this.label,
    required this.labelUr,
    required this.description,
    required this.descriptionUr,
    required this.category,
    required this.color,
  });

  final MascotKind kind;
  final String label;
  final String labelUr;
  final String description;
  final String descriptionUr;

  /// Worker category opened by "Find my match".
  final String category;
  final Color color;

  String get localizedLabel => LocalizationService.isUrdu ? labelUr : label;
  String get localizedDescription => LocalizationService.isUrdu ? descriptionUr : description;
}

const List<NeedOption> kNeedOptions = [
  NeedOption(
    kind: MascotKind.cooking,
    label: 'Cooking',
    labelUr: 'کھانا پکانا',
    description: 'Fresh home-cooked meals, made to your family\'s taste.',
    descriptionUr: 'آپ کے گھر والوں کے ذائقے کے مطابق تازہ گھر کا کھانا۔',
    category: 'Cook',
    color: HomeEaseTheme.pine,
  ),
  NeedOption(
    kind: MascotKind.cleaning,
    label: 'Cleaning',
    labelUr: 'صفائی',
    description: 'A spotless home: floors, kitchen, bathrooms and more.',
    descriptionUr: 'چمکتا گھر: فرش، کچن، باتھ روم اور بہت کچھ۔',
    category: 'Cleaner',
    color: HomeEaseTheme.teal,
  ),
  NeedOption(
    kind: MascotKind.childcare,
    label: 'Childcare',
    labelUr: 'بچوں کی دیکھ بھال',
    description: 'Caring, verified nannies to look after your little ones.',
    descriptionUr: 'آپ کے بچوں کے لیے مہربان اور تصدیق شدہ آیا۔',
    category: 'Nanny',
    color: HomeEaseTheme.blue,
  ),
  NeedOption(
    kind: MascotKind.elderCare,
    label: 'Elder care',
    labelUr: 'بزرگوں کی دیکھ بھال',
    description: 'Patient caregivers for the elders in your home.',
    descriptionUr: 'آپ کے گھر کے بزرگوں کے لیے صابر نگہداشت کرنے والے۔',
    category: 'Caregiver',
    color: HomeEaseTheme.plum,
  ),
  NeedOption(
    kind: MascotKind.repairs,
    label: 'Repairs',
    labelUr: 'مرمت',
    description: 'Plumbers for leaks, blocked drains and fittings.',
    descriptionUr: 'لیکیج، بند نالیوں اور فٹنگ کے لیے پلمبر۔',
    category: 'Plumber',
    color: HomeEaseTheme.rust,
  ),
];

/// "What does your home need today?" — a swipeable card whose colour,
/// mascot, label and description follow the swipe, ending in a coral
/// "Find my match" button that opens the matching worker list.
class NeedPickerScreen extends StatefulWidget {
  const NeedPickerScreen({
    super.key,
    required this.onBack,
    required this.onFindMatch,
    this.userName,
    this.initialIndex = 0,
  });

  final VoidCallback onBack;

  /// Called with the chosen worker category, e.g. `'Cook'`.
  final ValueChanged<String> onFindMatch;
  final String? userName;
  final int initialIndex;

  @override
  State<NeedPickerScreen> createState() => _NeedPickerScreenState();
}

class _NeedPickerScreenState extends State<NeedPickerScreen> {
  late final PageController _pages = PageController(initialPage: widget.initialIndex);
  late double _page = widget.initialIndex.toDouble();

  int get _index => _page.round().clamp(0, kNeedOptions.length - 1);

  @override
  void initState() {
    super.initState();
    _pages.addListener(() {
      if (_pages.hasClients && _pages.page != null) {
        setState(() => _page = _pages.page!);
      }
    });
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  Color get _cardColor {
    final p = _page.clamp(0.0, (kNeedOptions.length - 1).toDouble());
    final a = p.floor();
    final b = (a + 1).clamp(0, kNeedOptions.length - 1);
    return Color.lerp(kNeedOptions[a].color, kNeedOptions[b].color, p - a)!;
  }

  void _goTo(int index) {
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (reduce) {
      _pages.jumpToPage(index);
    } else {
      _pages.animateToPage(index, duration: HomeEaseTheme.animPicker, curve: HomeEaseTheme.curveEmphasized);
    }
  }

  String get _question {
    final isUrdu = LocalizationService.isUrdu;
    final first = widget.userName?.trim().split(RegExp(r'\s+')).first ?? '';
    if (isUrdu) {
      return first.isEmpty ? 'آج آپ کے گھر کو *کیا* چاہیے؟' : '*$first*، آج آپ کے گھر کو *کیا* چاہیے؟';
    }
    return first.isEmpty ? 'What does your home *need* today?' : '*$first*, what does your home *need* today?';
  }

  @override
  Widget build(BuildContext context) {
    final isUrdu = LocalizationService.isUrdu;
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final option = kNeedOptions[_index];

    return Directionality(
      textDirection: LocalizationService.direction,
      child: Scaffold(
        backgroundColor: HomeEaseTheme.background,
        body: SafeArea(
          child: Column(
            children: [
              // Header: round back button, centred serif title.
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                child: SizedBox(
                  height: 48,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: Semantics(
                          label: 'Back',
                          button: true,
                          excludeSemantics: true,
                          child: Material(
                            color: HomeEaseTheme.surface,
                            shape: const CircleBorder(),
                            child: InkWell(
                              customBorder: const CircleBorder(),
                              onTap: widget.onBack,
                              child: SizedBox.square(
                                dimension: 48,
                                child: Icon(
                                  HomeEaseIcons.arrowBack,
                                  color: HomeEaseTheme.onDark,
                                  size: 20,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 56),
                        child: Text(
                          isUrdu ? 'آج کی گھریلو ضروریات' : 'Today\'s home needs',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: HomeEaseTheme.serif(size: 18, weight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // The colour-morphing card.
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Container(
                    key: const ValueKey('need-picker-card'),
                    decoration: BoxDecoration(
                      color: _cardColor,
                      borderRadius: BorderRadius.circular(HomeEaseTheme.radiusSheet),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(24, 28, 24, 0),
                          child: RichSerifTitle(
                            _question,
                            size: 28,
                            textAlign: TextAlign.center,
                          ),
                        ).animate().fadeIn(duration: reduce ? 0.ms : 400.ms).slideY(begin: 0.1, end: 0),
                        Expanded(
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              Positioned.fill(
                                child: PageView.builder(
                                  key: const ValueKey('need-picker-pages'),
                                  controller: _pages,
                                  itemCount: kNeedOptions.length,
                                  onPageChanged: (_) => HapticFeedback.selectionClick(),
                                  itemBuilder: (context, i) => Semantics(
                                    label: kNeedOptions[i].localizedLabel,
                                    child: const SizedBox.expand(),
                                  ),
                                ),
                              ),
                              IgnorePointer(
                                child: LayoutBuilder(
                                  builder: (context, c) {
                                    final side = (c.biggest.shortestSide * 0.95).clamp(0.0, 330.0);
                                    return HomeMascot(position: _page, size: side);
                                  },
                                ),
                              ),
                            ],
                          ),
                        ),
                        _LabelStrip(page: _page, onSelect: _goTo),
                        const SizedBox(height: 14),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                          child: AnimatedSwitcher(
                            duration: reduce ? Duration.zero : HomeEaseTheme.animSlow,
                            // Old text fades out in the first half, new text in the second,
                            // so the two descriptions never overlap.
                            switchInCurve: const Interval(0.5, 1.0, curve: Curves.easeOut),
                            switchOutCurve: const Interval(0.5, 1.0, curve: Curves.easeIn),
                            transitionBuilder: (child, anim) => FadeTransition(
                              opacity: anim,
                              child: SlideTransition(
                                position: Tween(begin: const Offset(0, 0.25), end: Offset.zero).animate(anim),
                                child: child,
                              ),
                            ),
                            child: Container(
                              key: ValueKey(_index),
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.18),
                                borderRadius: BorderRadius.circular(HomeEaseTheme.radiusPill),
                              ),
                              child: Text(
                                option.localizedDescription,
                                textAlign: TextAlign.center,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 14,
                                  height: 1.35,
                                  color: HomeEaseTheme.onDark,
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

              // Coral CTA slides up from the bottom.
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
                child: SizedBox(
                  width: double.infinity,
                  child: HomeEaseButton(
                    label: isUrdu ? 'میرا میچ تلاش کریں' : 'Find my match',
                    icon: HomeEaseIcons.arrowForward,
                    onPressed: () {
                      HapticFeedback.mediumImpact();
                      widget.onFindMatch(option.category);
                    },
                  ),
                ),
              )
                  .animate()
                  .slideY(
                    begin: 1.2,
                    end: 0,
                    delay: reduce ? 0.ms : 200.ms,
                    duration: reduce ? 0.ms : 500.ms,
                    curve: HomeEaseTheme.curveEmphasized,
                  )
                  .fadeIn(duration: reduce ? 0.ms : 300.ms),
            ],
          ),
        ),
      ),
    );
  }
}

/// Horizontal strip of option labels that scrolls with the swipe. The label
/// at the centre is set in bold italic serif; the others fade out.
class _LabelStrip extends StatelessWidget {
  const _LabelStrip({required this.page, required this.onSelect});

  final double page;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return SizedBox(
      width: double.infinity,
      height: 56,
      child: LayoutBuilder(
        builder: (context, c) {
          final spacing = c.maxWidth * 0.36;
          return Stack(
            clipBehavior: Clip.hardEdge,
            alignment: Alignment.center,
            children: [
              for (var i = 0; i < kNeedOptions.length; i++)
                _buildLabel(i, spacing, rtl),
            ],
          );
        },
      ),
    );
  }

  Widget _buildLabel(int i, double spacing, bool rtl) {
    final distance = i - page;
    final closeness = (1 - distance.abs()).clamp(0.0, 1.0);
    final opacity = (1 - distance.abs() * 0.45).clamp(0.0, 1.0);
    final active = distance.abs() < 0.5;
    final dx = distance * spacing * (rtl ? -1 : 1);
    final style = active
        ? HomeEaseTheme.serif(size: 22 + 2 * closeness, weight: FontWeight.w600, italic: true)
        : TextStyle(
            fontSize: 15,
            color: HomeEaseTheme.onDark.withValues(alpha: 0.7),
          );
    return Transform.translate(
      offset: Offset(dx, 0),
      child: Opacity(
        opacity: opacity,
        child: Semantics(
          button: true,
          selected: active,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => onSelect(i),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
              child: Text(
                kNeedOptions[i].localizedLabel,
                key: ValueKey('need-label-$i'),
                maxLines: 1,
                style: style,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
