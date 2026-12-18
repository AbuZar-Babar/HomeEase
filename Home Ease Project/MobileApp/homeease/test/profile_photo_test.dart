import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:homeease/data/sample_data.dart';
import 'package:homeease/models/app_user.dart';
import 'package:homeease/screens/home_search_screen.dart';
import 'package:homeease/screens/profile_screen.dart';
import 'package:homeease/screens/sign_up_screen.dart';
import 'package:homeease/services/localization_service.dart';
import 'package:homeease/services/supabase_auth_service.dart';
import 'package:homeease/theme/home_ease_icons.dart';

void main() {
  setUp(() {
    LocalizationService.setLanguage('en');
    SupabaseAuthService().resetForTesting();
  });

  group('Profile Photo Feature Tests', () {
    test('AppUser.copyWith updates and clears avatarUrl properly', () {
      final user = AppUser(
        id: 'u1',
        fullName: 'Babar Khan',
        email: 'babar@homeease.com',
        phone: '+923001234567',
        password: 'pw',
        role: 'Household',
        accountStatus: 'Active',
        createdAt: DateTime(2026),
      );
      expect(user.avatarUrl, isNull);

      final withPhoto = user.copyWith(avatarUrl: 'https://example.com/pfp.jpg');
      expect(withPhoto.avatarUrl, 'https://example.com/pfp.jpg');

      final cleared = withPhoto.copyWith(clearAvatarUrl: true);
      expect(cleared.avatarUrl, isNull);
    });

    testWidgets('SignUpScreen exposes optional Profile Photo picker and camera/gallery options', (tester) async {
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(
        MaterialApp(
          home: SignUpScreen(
            initialRole: 'Household',
            onCreateAccount: (_, __) {},
            onBack: () {},
            onSignIn: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Profile Photo (Optional)'), findsOneWidget);

      await tester.tap(find.byIcon(HomeEaseIcons.cameraAlt).first);
      await tester.pumpAndSettle();

      expect(find.text('Add Profile Photo'), findsOneWidget);
      expect(find.text('Take Photo with Camera'), findsOneWidget);
      expect(find.text('Choose from Gallery'), findsOneWidget);
    });

    testWidgets('ProfileScreen exposes photo edit controls and opens camera/gallery sheet', (tester) async {
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await SupabaseAuthService().signIn('household@homeease.com', 'password123', 'Household');

      await tester.pumpWidget(
        MaterialApp(
          home: ProfileScreen(
            userRole: 'Household',
            onLogout: () {},
            onLanguageChanged: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Add Photo'), findsOneWidget);

      await tester.tap(find.text('Add Photo'));
      await tester.pumpAndSettle();

      expect(find.text('Update Profile Photo'), findsOneWidget);
      expect(find.text('Take Photo with Camera'), findsOneWidget);
      expect(find.text('Choose from Gallery'), findsOneWidget);
    });

    testWidgets('ProfileScreen supports updateProfilePhoto & removeProfilePhoto offline', (tester) async {
      await SupabaseAuthService().signIn('household@homeease.com', 'password123', 'Household');
      final url = await SupabaseAuthService().updateProfilePhoto(filePath: '/tmp/avatar.jpg');
      expect(url, '/tmp/avatar.jpg');
      expect(SupabaseAuthService().currentUser?.avatarUrl, '/tmp/avatar.jpg');

      await SupabaseAuthService().removeProfilePhoto();
      expect(SupabaseAuthService().currentUser?.avatarUrl, isNull);
    });

    testWidgets('HomeSearchScreen top-right avatar renders Image.network when currentUser has avatarUrl', (tester) async {
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await SupabaseAuthService().signIn('household@homeease.com', 'password123', 'Household');
      await SupabaseAuthService().updateProfilePhoto(filePath: 'https://example.com/user.jpg');

      await tester.pumpWidget(
        MaterialApp(
          home: HomeSearchScreen(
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

      expect(
        find.byWidgetPredicate(
          (w) => w is Image && w.image is NetworkImage && (w.image as NetworkImage).url == 'https://example.com/user.jpg',
        ),
        findsOneWidget,
      );
    });
  });
}
