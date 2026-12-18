import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homeease/screens/need_picker_screen.dart';
import 'package:homeease/services/localization_service.dart';
import 'package:homeease/theme/home_ease_theme.dart';

void main() {
  tearDown(() => LocalizationService.setLanguage(LocalizationService.langEnglish));

  // The mascot idles forever, so pumpAndSettle would never return: pump past
  // the entrance, page-snap and switcher animations instead.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<String?> pumpPicker(WidgetTester tester, {Size size = const Size(390, 844), String? name}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    String? picked;
    await tester.pumpWidget(
      MaterialApp(
        theme: HomeEaseTheme.theme,
        home: NeedPickerScreen(
          userName: name,
          onBack: () {},
          onFindMatch: (c) => picked = c,
        ),
      ),
    );
    await settle(tester);
    return picked;
  }

  Color cardColor(WidgetTester tester) {
    final box = tester.widget<Container>(find.byKey(const ValueKey('need-picker-card')));
    return (box.decoration! as BoxDecoration).color!;
  }

  testWidgets('starts on Cooking with the pine card and personalised question', (tester) async {
    await pumpPicker(tester, name: 'Ayesha Khan');
    expect(cardColor(tester), HomeEaseTheme.pine);
    expect(find.bySemanticsLabel('Ayesha, what does your home need today?'), findsOneWidget);
    expect(find.text(kNeedOptions[0].description), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('swiping changes the active option, description and lerps the card colour', (tester) async {
    await pumpPicker(tester);
    final pages = find.byKey(const ValueKey('need-picker-pages'));

    // Mid-drag: the colour sits between pine and teal.
    final gesture = await tester.startGesture(tester.getCenter(pages));
    await gesture.moveBy(const Offset(-120, 0));
    await tester.pump();
    final mid = cardColor(tester);
    expect(mid, isNot(HomeEaseTheme.pine));
    expect(mid, isNot(HomeEaseTheme.teal));
    await gesture.moveBy(const Offset(-120, 0));
    await gesture.up();
    await settle(tester);

    expect(cardColor(tester), HomeEaseTheme.teal);
    expect(find.text(kNeedOptions[1].description), findsOneWidget);
  });

  testWidgets('tapping a label jumps there and Find my match reports its category', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    String? picked;
    await tester.pumpWidget(
      MaterialApp(
        theme: HomeEaseTheme.theme,
        home: NeedPickerScreen(onBack: () {}, onFindMatch: (c) => picked = c),
      ),
    );
    await settle(tester);

    await tester.tap(find.byKey(const ValueKey('need-label-1')));
    await settle(tester);
    expect(cardColor(tester), HomeEaseTheme.teal);

    await tester.tap(find.text('Find my match'));
    await tester.pump();
    expect(picked, 'Cleaner');
  });

  for (final width in [360.0, 412.0]) {
    testWidgets('renders in Urdu RTL without overflow at ${width.toInt()}px', (tester) async {
      LocalizationService.setLanguage(LocalizationService.langUrdu);
      await pumpPicker(tester, size: Size(width, 740), name: 'Ayesha');
      expect(tester.takeException(), isNull);
      expect(find.text(kNeedOptions[0].descriptionUr), findsOneWidget);
      expect(find.text('میرا میچ تلاش کریں'), findsOneWidget);
    });
  }
}
