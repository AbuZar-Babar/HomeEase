import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homeease/data/sample_data.dart';
import 'package:homeease/models/booking.dart';
import 'package:homeease/screens/booking_request_screen.dart';
import 'package:homeease/services/localization_service.dart';
import 'package:homeease/theme/home_ease_theme.dart';
import 'package:homeease/widgets/flow_widgets.dart';
import 'package:homeease/widgets/home_ease_widgets.dart';

void main() {
  tearDown(() => LocalizationService.setLanguage(LocalizationService.langEnglish));

  Future<void> settle(WidgetTester tester, [int frames = 8]) async {
    for (var i = 0; i < frames; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  HomeEaseButton buttonLabelled(WidgetTester tester, String label) =>
      tester.widget<HomeEaseButton>(find.widgetWithText(HomeEaseButton, label));

  testWidgets('BOOK-WIZ-01: three steps, each gated until valid, then success', (tester) async {
    tester.view.physicalSize = const Size(412, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    Booking? submitted;
    var backs = 0;
    await tester.pumpWidget(MaterialApp(
      theme: HomeEaseTheme.theme,
      home: BookingRequestScreen(
        worker: SampleData.workers.first,
        onBack: () => backs++,
        onSubmit: (b) => submitted = b,
      ),
    ));
    await settle(tester);

    // Step 1: When. Next is disabled until a day and a slot are chosen.
    expect(find.text('Step 1 of 3'), findsOneWidget);
    expect(buttonLabelled(tester, 'Next').onPressed, isNull);
    await tester.tap(find.text('Tomorrow'));
    await settle(tester, 3);
    await tester.tap(find.text('Morning (9 AM - 12 PM)'));
    await settle(tester);
    expect(find.textContaining('Slot available'), findsOneWidget);
    expect(buttonLabelled(tester, 'Next').onPressed, isNotNull);
    await tester.tap(find.text('Next'));
    await settle(tester);

    // Step 2: Details. Address required.
    expect(find.text('Step 2 of 3'), findsOneWidget);
    expect(buttonLabelled(tester, 'Next').onPressed, isNull);
    await tester.enterText(find.byType(TextField).first, 'House 4, Lane 2, Mandian');
    await settle(tester, 2);
    expect(buttonLabelled(tester, 'Next').onPressed, isNotNull);

    // Back returns to step 1 without leaving the screen.
    await tester.tap(find.text('Back'));
    await settle(tester);
    expect(find.text('Step 1 of 3'), findsOneWidget);
    expect(backs, 0);
    await tester.tap(find.text('Next'));
    await settle(tester);
    await tester.tap(find.text('Next'));
    await settle(tester);

    // Step 3: Review shows the summary, total and submit.
    expect(find.text('Step 3 of 3'), findsOneWidget);
    expect(find.text('House 4, Lane 2, Mandian'), findsOneWidget);
    expect(find.text('Total Estimated Amount'), findsOneWidget);
    await tester.tap(find.text('Submit Booking Request'));
    await settle(tester, 10);

    // Success check, then automatic hand-off to bookings.
    expect(find.byType(SuccessCheck), findsOneWidget);
    expect(find.text('Request sent'), findsOneWidget);
    expect(submitted, isNull);
    await settle(tester, 26);
    expect(submitted, isNotNull);
    expect(submitted!.address, 'House 4, Lane 2, Mandian');
    expect(submitted!.status, 'Pending');
  });

  testWidgets('BOOK-WIZ-02: Urdu wizard renders without overflow at 360px', (tester) async {
    LocalizationService.setLanguage(LocalizationService.langUrdu);
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(MaterialApp(
      theme: HomeEaseTheme.theme,
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: BookingRequestScreen(
          worker: SampleData.workers.first,
          onBack: () {},
          onSubmit: (_) {},
        ),
      ),
    ));
    await settle(tester);
    expect(tester.takeException(), isNull);
    expect(find.text('مرحلہ 1 از 3'), findsOneWidget);
  });
}
