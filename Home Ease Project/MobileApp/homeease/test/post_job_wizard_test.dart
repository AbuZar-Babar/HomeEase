import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homeease/models/worker_profile.dart';
import 'package:homeease/screens/post_job_screen.dart';
import 'package:homeease/services/localization_service.dart';
import 'package:homeease/theme/home_ease_theme.dart';
import 'package:homeease/widgets/flow_widgets.dart';
import 'package:homeease/widgets/home_ease_widgets.dart';
import 'package:homeease/widgets/ui_kit.dart';

void main() {
  tearDown(() => LocalizationService.setLanguage(LocalizationService.langEnglish));

  Future<void> settle(WidgetTester tester, [int frames = 8]) async {
    for (var i = 0; i < frames; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  HomeEaseButton buttonLabelled(WidgetTester tester, String label) =>
      tester.widget<HomeEaseButton>(find.widgetWithText(HomeEaseButton, label));

  Widget host(Widget child) => MaterialApp(theme: HomeEaseTheme.theme, home: child);

  testWidgets('POST-WIZ-01: steps are gated, review shows the gig, posting shows success then My gigs',
      (tester) async {
    tester.view.physicalSize = const Size(412, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final posted = <JobPost>[];
    await tester.pumpWidget(host(StatefulBuilder(
      builder: (context, setState) => PostJobScreen(
        existingJobs: List.of(posted),
        onJobPosted: (j) => setState(() => posted.insert(0, j)),
      ),
    )));
    await settle(tester);

    // Tabs and step 1.
    expect(find.text('Post a gig'), findsOneWidget);
    expect(find.text('My gigs (0)'), findsOneWidget);
    expect(find.text('Step 1 of 4'), findsOneWidget);
    expect(find.byType(CategoryTile), findsNWidgets(9));
    expect(buttonLabelled(tester, 'Next').onPressed, isNull, reason: 'title is required');

    await tester.tap(find.text('Cleaning'));
    await tester.enterText(find.byType(TextField).first, 'Deep clean before Eid');
    await settle(tester);
    expect(buttonLabelled(tester, 'Next').onPressed, isNotNull);

    // Step 2: where and when (always valid, defaults to tomorrow).
    await tester.tap(find.text('Next'));
    await settle(tester);
    expect(find.text('Step 2 of 4'), findsOneWidget);
    expect(find.text('Required Date: Tomorrow'), findsOneWidget);
    await tester.tap(find.text('In 2 days'));
    await settle(tester);

    // Step 3: budget and details.
    await tester.tap(find.text('Next'));
    await settle(tester);
    expect(find.text('Step 3 of 4'), findsOneWidget);
    expect(buttonLabelled(tester, 'Next').onPressed, isNull, reason: 'description is required');
    await tester.tap(find.text('Rs. 4000'));
    await tester.enterText(find.byType(TextField).last, 'Kitchen, two bathrooms and the lounge.');
    await settle(tester);

    // Step 4: review.
    await tester.tap(find.text('Next'));
    await settle(tester);
    expect(find.text('Step 4 of 4'), findsOneWidget);
    expect(find.text('Deep clean before Eid'), findsOneWidget);
    expect(find.text('PKR 4000'), findsOneWidget);

    // Edit jumps back to the step, Next returns to review.
    await tester.tap(find.text('Edit').first);
    await settle(tester);
    expect(find.text('Step 1 of 4'), findsOneWidget);
    for (var i = 0; i < 3; i++) {
      await tester.tap(find.text('Next'));
      await settle(tester);
    }
    expect(find.text('Step 4 of 4'), findsOneWidget);

    await tester.tap(find.text(LocalizationService.tr('submitPost')));
    await settle(tester, 12);

    expect(posted, hasLength(1));
    expect(posted.first.serviceCategory, 'Cleaner');
    expect(posted.first.budget, 4000);
    expect(find.byType(SuccessCheck), findsOneWidget);
    expect(find.text('Your gig is live'), findsOneWidget);
    expect(find.text('My gigs (1)'), findsOneWidget);

    await tester.tap(find.text('See my gigs'));
    await settle(tester);
    expect(find.text('Deep clean before Eid'), findsOneWidget);
    expect(find.text('OPEN'), findsOneWidget);
    expect(find.text(LocalizationService.tr('noProposalsYet')), findsOneWidget);
  });

  testWidgets('POST-WIZ-02: My gigs empty state leads back to the wizard', (tester) async {
    tester.view.physicalSize = const Size(360, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(host(PostJobScreen(onJobPosted: (_) {}, initialTab: 1)));
    await settle(tester);

    expect(find.byType(EmptyState), findsOneWidget);
    expect(find.text('No gigs yet'), findsOneWidget);
    await tester.tap(find.text('Post your first gig'));
    await settle(tester);
    expect(find.text('Step 1 of 4'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('POST-WIZ-03: Urdu wizard renders right-to-left without overflow at 360px', (tester) async {
    tester.view.physicalSize = const Size(360, 1200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    LocalizationService.setLanguage(LocalizationService.langUrdu);

    await tester.pumpWidget(host(PostJobScreen(onJobPosted: (_) {})));
    await settle(tester);

    expect(find.text('مرحلہ 1 از 4'), findsOneWidget);
    expect(find.text('کام پوسٹ کریں'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
