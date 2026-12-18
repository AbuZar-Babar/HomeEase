import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homeease/screens/worker_availability_screen.dart';
import 'package:homeease/services/localization_service.dart';
import 'package:homeease/theme/home_ease_theme.dart';
import 'package:homeease/widgets/ui_kit.dart';

void main() {
  tearDown(() => LocalizationService.setLanguage(LocalizationService.langEnglish));

  Future<void> pumpScreen(WidgetTester tester, {required void Function(String, List<String>) onSave, String verification = 'Verified'}) async {
    await tester.pumpWidget(MaterialApp(
      theme: HomeEaseTheme.theme,
      home: WorkerAvailabilityScreen(
        initialStatus: 'Available today',
        initialSlots: const ['Mon', 'Wed'],
        verificationStatus: verification,
        onSave: onSave,
      ),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('AVAIL-01: status cards, day toggles, presets and summary feed onSave', (tester) async {
    tester.view.physicalSize = const Size(412, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    String? status;
    List<String>? slots;
    await pumpScreen(tester, onSave: (s, d) {
      status = s;
      slots = d;
    });

    // Verified workers get no badge card or banner.
    expect(find.byType(InfoBanner), findsNothing);
    expect(find.byType(SelectCard), findsNWidgets(3));
    expect(find.text('Available Mon, Wed'), findsOneWidget);

    await tester.tap(find.text('Away / On Leave'));
    await tester.pumpAndSettle();
    final away = tester.widget<SelectCard>(find.widgetWithText(SelectCard, 'Away / On Leave'));
    expect(away.selected, isTrue);

    await tester.tap(find.text('Weekdays'));
    await tester.pumpAndSettle();
    expect(find.text('Available Mon–Fri'), findsOneWidget);

    await tester.tap(find.text('Every day'));
    await tester.pumpAndSettle();
    expect(find.text('Available every day'), findsOneWidget);

    await tester.tap(find.text('Sun'));
    await tester.pumpAndSettle();
    expect(find.text('Available Mon–Sat'), findsOneWidget);

    await tester.ensureVisible(find.text('Save Availability Settings'));
    await tester.tap(find.text('Save Availability Settings'));
    await tester.pumpAndSettle();
    expect(status, 'Away');
    expect(slots, ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat']);
  });

  testWidgets('AVAIL-02: unverified worker sees a slim banner; Urdu fits at 360px', (tester) async {
    tester.view.physicalSize = const Size(360, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    LocalizationService.setLanguage(LocalizationService.langUrdu);

    await pumpScreen(tester, onSave: (_, __) {}, verification: 'PendingVerification');
    expect(find.byType(InfoBanner), findsOneWidget);
    expect(find.text('تصدیق کا عمل جاری ہے'), findsOneWidget);
    expect(find.text('جمعرات'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
