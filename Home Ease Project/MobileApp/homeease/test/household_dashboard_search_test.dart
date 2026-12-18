import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:homeease/data/sample_data.dart';
import 'package:homeease/models/worker_profile.dart';
import 'package:homeease/screens/home_search_screen.dart';
import 'package:homeease/screens/worker_list_screen.dart';
import 'package:homeease/services/localization_service.dart';

void main() {
  setUp(() {
    LocalizationService.setLanguage('en');
  });

  Widget wrap(Widget child) {
    return MaterialApp(home: child);
  }

  group('Household Dashboard Search & Non-Duplicate CTAs', () {
    testWidgets('Search matches by skill tag, locality, and multi-word query immediately', (tester) async {
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(
        wrap(
          HomeSearchScreen(
            services: SampleData.serviceFilters,
            selectedServices: const {},
            featuredWorkers: SampleData.workers,
            onToggleService: (_) {},
            onOpenWorkers: () {},
            onOpenWorker: (_) {},
            onLogout: () {},
            onOpenBookings: () {},
            onOpenNotifications: () {},
            unreadNotificationsCount: 0,
          ),
        ),
      );
      await tester.pumpAndSettle();

      final searchField = find.byType(TextField);
      expect(searchField, findsOneWidget);

      // Search by skill tag + area (multi-word)
      await tester.enterText(searchField, 'Biryani Jhangi');
      await tester.pumpAndSettle();

      expect(find.text('Search Results (1)'), findsOneWidget);
      expect(find.textContaining('Rabia Bibi'), findsWidgets);

      // Search by non-matching query shows empty state + reset option
      await tester.enterText(searchField, 'NonExistentSkillXYZ');
      await tester.pumpAndSettle();

      expect(find.text('Search Results (0)'), findsOneWidget);
      expect(find.text('Reset Filters'), findsOneWidget);
    });

    testWidgets('No duplicate CTAs route to All Workers; Post a Job, Category filter, and Popular Book work distinctly', (tester) async {
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      int openWorkersCalls = 0;
      int openPostJobCalls = 0;
      int openMapCalls = 0;
      final toggledServices = <String>[];
      final openedWorkers = <WorkerProfile>[];

      await tester.pumpWidget(
        wrap(
          HomeSearchScreen(
            services: SampleData.serviceFilters,
            selectedServices: const {},
            featuredWorkers: SampleData.workers,
            onToggleService: toggledServices.add,
            onOpenWorkers: () => openWorkersCalls++,
            onOpenWorker: openedWorkers.add,
            onOpenWorkerMap: () => openMapCalls++,
            onOpenPostJob: () => openPostJobCalls++,
            onLogout: () {},
            onOpenBookings: () {},
            onOpenNotifications: () {},
            unreadNotificationsCount: 0,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Duplicate 'Explore' and 'View all' buttons should no longer exist
      expect(find.text('Explore'), findsNothing);
      expect(find.text('View all'), findsNothing);

      // Hero CTA now opens Post a Job instead of All Workers
      await tester.tap(find.text('Post a Job'));
      await tester.pumpAndSettle();
      expect(openPostJobCalls, 1);
      expect(openWorkersCalls, 0);

      // Map View opens map
      await tester.tap(find.text('Map View'));
      await tester.pumpAndSettle();
      expect(openMapCalls, 1);
      expect(openWorkersCalls, 0);

      // Tapping a category card filters inline (does NOT navigate to All Workers)
      await tester.tap(find.text('Cooking'));
      await tester.pumpAndSettle();
      expect(toggledServices, ['Cook']);
      expect(openWorkersCalls, 0);

      // Tapping a Popular Service card opens top matching worker directly (does NOT open All Workers)
      await tester.tap(find.text('Deep Home Cleaning'));
      await tester.pumpAndSettle();
      expect(openedWorkers.length, 1);
      expect(openedWorkers.first.role, 'Cleaner');
      expect(openWorkersCalls, 0);

      // Dedicated 'All Workers' button is the single entry point to WorkerListScreen
      await tester.tap(find.text('All Workers'));
      await tester.pumpAndSettle();
      expect(openWorkersCalls, 1);
    });

    testWidgets('WorkerListScreen filters by skill tags and multi-word area query', (tester) async {
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(
        wrap(
          WorkerListScreen(
            workers: SampleData.workers,
            onBack: () {},
            onSelectWorker: (_) {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Filter by skill + area
      await tester.enterText(find.byType(TextField), 'Toddler Mandian');
      await tester.pumpAndSettle();

      expect(find.text('1 workers available'), findsOneWidget);
      expect(find.text('Amina Noor'), findsOneWidget);
    });
  });
}
