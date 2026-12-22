import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/localization_service.dart';
import '../theme/home_ease_theme.dart';
import '../widgets/home_ease_widgets.dart';
import '../widgets/home_mascot.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, required this.onFinished});

  final VoidCallback onFinished;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _pageController = PageController();
  int _currentPage = 0;

  final List<OnboardData> _slides = [
    OnboardData(
      title: 'Hyper-Local Search',
      titleUrdu: 'ایبٹ آباد میں تصدیق شدہ ورکرز',
      description:
          'Discover trusted, CNIC-verified domestic cooks, maids, and caretakers in your immediate neighborhood.',
      descriptionUrdu:
          'اپنے قریبی علاقوں میں بااعتماد، نادرا تصدیق شدہ باورچی، ملازمین اور آیا آسانی سے تلاش کریں۔',
      icon: Icons.location_on_rounded,
      tag: 'Abbottabad Network',
    ),
    OnboardData(
      title: 'AI Smart Match & Trust',
      titleUrdu: 'اے آئی مطابقت اور مکمل تصدیق',
      description:
          'Content-based AI recommendations match verified skills and distance with 100% transparent pricing.',
      descriptionUrdu:
          'ہماری جدید اے آئی ٹیکنالوجی فاصلے اور مہارت کی بنیاد پر بہترین ورکرز تجویز کرتی ہے۔',
      icon: Icons.verified_user_rounded,
      tag: 'NADRA Verified',
    ),
    OnboardData(
      title: 'Conflict-Free Booking',
      titleUrdu: 'بغیر کسی الجھن کے آسان بکنگ',
      description:
          'Zero schedule overlaps, digital service agreements, and secure 4-digit arrival OTP verification.',
      descriptionUrdu:
          'وقت کے تصادم سے پاک شیڈول، باہمی معاہدہ اور آمد پر 4 ہندسوں کا سیکیورٹی پن۔',
      icon: Icons.calendar_month_rounded,
      tag: 'Zero Conflict',
    ),
  ];

  static const List<Color> _slideColors = [
    HomeEaseTheme.pine,
    HomeEaseTheme.blue,
    HomeEaseTheme.plum
  ];
  static const List<double> _mascotPoses = [1, 2, 3];
  double _page = 0;

  @override
  void initState() {
    super.initState();
    _pageController.addListener(() {
      final p = _pageController.page;
      if (p != null) setState(() => _page = p);
    });
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  double _lerpAt(List<double> values) {
    final p = _page.clamp(0.0, values.length - 1.0);
    final i = p.floor();
    final j = (i + 1).clamp(0, values.length - 1);
    return values[i] + (values[j] - values[i]) * (p - i);
  }

  Color get _cardColor {
    final p = _page.clamp(0.0, _slideColors.length - 1.0);
    final i = p.floor();
    final j = (i + 1).clamp(0, _slideColors.length - 1);
    return Color.lerp(_slideColors[i], _slideColors[j], p - i)!;
  }

  @override
  Widget build(BuildContext context) {
    final isUrdu = LocalizationService.isUrdu;
    final isLast = _currentPage == _slides.length - 1;

    return Directionality(
      textDirection: LocalizationService.direction,
      child: Scaffold(
        backgroundColor: HomeEaseTheme.background,
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Column(
                children: [
                  // Top bar: language pill and Skip.
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        OutlinedButton.icon(
                          onPressed: () {
                            HapticFeedback.lightImpact();
                            setState(LocalizationService.toggleLanguage);
                          },
                          icon: const Icon(Icons.language_rounded),
                          label: Text(isUrdu ? 'English' : 'اردو'),
                        ),
                        TextButton(
                          onPressed: widget.onFinished,
                          child: Text(
                            isUrdu ? 'چھوڑیں' : 'Skip',
                            style: const TextStyle(
                              color: HomeEaseTheme.onDarkMuted,
                              fontWeight: FontWeight.w600,
                              fontSize: 14,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Colour-morphing card with the mascot; the text pages swipe over it.
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Container(
                        decoration: BoxDecoration(
                          color: _cardColor,
                          borderRadius: BorderRadius.circular(32),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: LayoutBuilder(
                          builder: (context, c) {
                            const textArea = 210.0;
                            final mascotArea = (c.maxHeight - textArea - 56)
                                .clamp(0.0, double.infinity);
                            return Stack(
                              children: [
                                Positioned(
                                  top: 56,
                                  left: 0,
                                  right: 0,
                                  height: mascotArea,
                                  child: IgnorePointer(
                                    child: Center(
                                      child: HomeMascot(
                                        position: _lerpAt(_mascotPoses),
                                        size: (mascotArea * 0.95)
                                            .clamp(0.0, 260.0),
                                        idle: false,
                                      ),
                                    ),
                                  ),
                                ),
                                Positioned.fill(
                                  child: PageView.builder(
                                    controller: _pageController,
                                    onPageChanged: (index) {
                                      HapticFeedback.selectionClick();
                                      setState(() => _currentPage = index);
                                    },
                                    itemCount: _slides.length,
                                    itemBuilder: (context, index) {
                                      final slide = _slides[index];
                                      return Padding(
                                        padding: const EdgeInsets.fromLTRB(
                                            24, 20, 24, 24),
                                        child: LayoutBuilder(
                                          builder: (context, content) =>
                                              SingleChildScrollView(
                                            child: ConstrainedBox(
                                              constraints: BoxConstraints(
                                                  minHeight: content.maxHeight),
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Container(
                                                    padding: const EdgeInsets
                                                        .symmetric(
                                                        horizontal: 12,
                                                        vertical: 6),
                                                    decoration: BoxDecoration(
                                                      color: Colors.black
                                                          .withValues(
                                                              alpha: 0.18),
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                              HomeEaseTheme
                                                                  .radiusPill),
                                                    ),
                                                    child: Row(
                                                      mainAxisSize:
                                                          MainAxisSize.min,
                                                      children: [
                                                        Icon(slide.icon,
                                                            size: 14,
                                                            color: HomeEaseTheme
                                                                .onDark),
                                                        const SizedBox(
                                                            width: 6),
                                                        Text(
                                                          slide.tag,
                                                          style:
                                                              const TextStyle(
                                                            fontSize: 12,
                                                            fontWeight:
                                                                FontWeight.w600,
                                                            color: HomeEaseTheme
                                                                .onDark,
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                  SizedBox(
                                                      height: mascotArea + 20),
                                                  Text(
                                                    isUrdu
                                                        ? slide.titleUrdu
                                                        : slide.title,
                                                    style: HomeEaseTheme.serif(
                                                        size: 28,
                                                        weight: FontWeight.w600,
                                                        height: 1.15),
                                                  ),
                                                  const SizedBox(height: 10),
                                                  Text(
                                                    isUrdu
                                                        ? slide.descriptionUrdu
                                                        : slide.description,
                                                    style: TextStyle(
                                                      color: HomeEaseTheme
                                                          .onDark
                                                          .withValues(
                                                              alpha: 0.85),
                                                      height: 1.45,
                                                      fontSize: 14,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                      ),
                    ),
                  ),

                  // Dots and CTA.
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: List.generate(
                            _slides.length,
                            (index) => AnimatedContainer(
                              duration: HomeEaseTheme.animNormal,
                              curve: HomeEaseTheme.curveEmphasized,
                              margin: const EdgeInsets.symmetric(horizontal: 4),
                              height: 6,
                              width: _currentPage == index ? 24 : 6,
                              decoration: BoxDecoration(
                                color: _currentPage == index
                                    ? HomeEaseTheme.coral
                                    : HomeEaseTheme.hairline,
                                borderRadius: BorderRadius.circular(3),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 18),
                        SizedBox(
                          width: double.infinity,
                          child: HomeEaseButton(
                            label: isLast
                                ? (isUrdu ? 'شروع کریں' : 'Get Started')
                                : (isUrdu ? 'اگلا' : 'Continue'),
                            icon: isUrdu
                                ? Icons.arrow_back_rounded
                                : Icons.arrow_forward_rounded,
                            onPressed: () {
                              if (!isLast) {
                                _pageController.nextPage(
                                  duration: HomeEaseTheme.animPicker,
                                  curve: HomeEaseTheme.curveEmphasized,
                                );
                              } else {
                                widget.onFinished();
                              }
                            },
                          ),
                        ),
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
}

class OnboardData {
  final String title;
  final String titleUrdu;
  final String description;
  final String descriptionUrdu;
  final IconData icon;
  final String tag;

  OnboardData({
    required this.title,
    required this.titleUrdu,
    required this.description,
    required this.descriptionUrdu,
    required this.icon,
    required this.tag,
  });
}
