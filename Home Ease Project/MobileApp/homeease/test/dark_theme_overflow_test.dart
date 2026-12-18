import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homeease/data/sample_data.dart';
import 'package:homeease/models/booking.dart';
import 'package:homeease/screens/bookings_history_screen.dart';
import 'package:homeease/screens/home_search_screen.dart';
import 'package:homeease/screens/messages_inbox_screen.dart';
import 'package:homeease/screens/need_picker_screen.dart';
import 'package:homeease/screens/onboarding_screen.dart';
import 'package:homeease/screens/post_job_screen.dart';
import 'package:homeease/screens/profile_screen.dart';
import 'package:homeease/screens/service_agreement_screen.dart';
import 'package:homeease/screens/sign_in_screen.dart';
import 'package:homeease/screens/worker_dashboard_screen.dart';
import 'package:homeease/screens/worker_detail_screen.dart';
import 'package:homeease/screens/worker_list_screen.dart';
import 'package:homeease/services/booking_repository.dart';
import 'package:homeease/services/localization_service.dart';
import 'package:homeease/theme/home_ease_theme.dart';
import 'package:homeease/widgets/app_scaffold.dart';

/// Dark-theme smoke test: every main screen renders at common phone widths,
/// in English and Urdu, without layout overflow or other exceptions.
void main() {
  final booking = Booking(
    id: '00000000-0000-0000-0000-000000000201',
    householdId: '00000000-0000-0000-0000-000000000001',
    workerId: SampleData.workers.first.id,
    serviceCategoryId: 'Cleaner',
    bookingDate: DateTime(2026, 12, 18),
    startTime: const TimeOfDay(hour: 10, minute: 0),
    endTime: const TimeOfDay(hour: 12, minute: 0),
    address: 'Mandian, Abbottabad',
    notes: 'Kitchen cleaning',
    agreedAmount: 2000,
    status: 'Accepted',
    createdAt: DateTime(2026, 12, 18),
  );

  final screens = <String, Widget Function()>{
    'Onboarding': () => OnboardingScreen(onFinished: () {}),
    'Sign in': () => SignInScreen(onSignIn: () {}, onWorkerSignIn: () {}, onAdminSignIn: () {}, onCreateAccount: (_) {}),
    'Home': () => HomeSearchScreen(
          services: SampleData.serviceFilters,
          selectedServices: const {},
          featuredWorkers: SampleData.workers,
          onToggleService: (_) {},
          onOpenWorkers: () {},
          onOpenWorker: (_) {},
          onLogout: () {},
          onOpenBookings: () {},
          onOpenNotifications: () {},
          unreadNotificationsCount: 12,
          activeBookingsCount: 12,
          completedBookingsCount: 140,
          postedJobsCount: 3,
          bottomNavigationBar: HomeEaseBottomNav(currentIndex: 0, onTap: (_) {}, isWorker: false, unreadChatCount: 12),
        ),
    'Need picker': () => NeedPickerScreen(userName: 'Muhammad Abdullah Khan', onBack: () {}, onFindMatch: (_) {}),
    'Worker list': () => WorkerListScreen(workers: SampleData.workers, onBack: () {}, onSelectWorker: (_) {}),
    'Worker detail': () => WorkerDetailScreen(worker: SampleData.workers.first, onBack: () {}, onBookNow: () {}),
    'Worker dashboard': () => WorkerDashboardScreen(
          bookings: [booking.copyWith(status: 'Pending'), booking],
          verificationStatus: 'Verified',
          workerName: 'Hasir Khan',
          onAcceptBooking: (_) {},
          onRejectBooking: (_) {},
          onManageAvailability: () {},
          onOpenNotifications: () {},
          unreadNotificationsCount: 3,
          onSelectBooking: (_) {},
          onLogout: () {},
          bottomNavigationBar: HomeEaseBottomNav(currentIndex: 0, onTap: (_) {}, isWorker: true, unreadCount: 3),
        ),
    'Bookings': () => BookingsHistoryScreen(
          bookings: [booking, booking.copyWith(id: '00000000-0000-0000-0000-000000000202', status: 'Completed')],
          workers: SampleData.workers,
          roleBadge: 'Household',
          onSelectBooking: (_) {},
          onRateBooking: (_) {},
          onRaiseDispute: (_) {},
        ),
    'Agreement': () => ServiceAgreementScreen(
          booking: booking,
          worker: SampleData.workers.first,
          isWorker: false,
          onBack: () {},
          onSubmitReceipt: (_, __) {},
          onConfirmPayment: () {},
          onRaiseDispute: () {},
        ),
    'Profile': () => ProfileScreen(userRole: 'Household', onLogout: () {}, onLanguageChanged: () {}),
    'Inbox': () => const MessagesInboxScreen(roleBadge: 'Household'),
    'Post job': () => PostJobScreen(onBack: () {}, onJobPosted: (_) {}),
  };

  setUp(() => BookingRepository().reset());
  tearDown(() => LocalizationService.setLanguage(LocalizationService.langEnglish));

  for (final lang in [LocalizationService.langEnglish, LocalizationService.langUrdu]) {
    for (final width in [360.0, 412.0]) {
      for (final entry in screens.entries) {
        testWidgets('${entry.key} renders without overflow at ${width.toInt()}px ($lang)', (tester) async {
          LocalizationService.setLanguage(lang);
          tester.view.physicalSize = Size(width, 780);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          await tester.pumpWidget(MaterialApp(theme: HomeEaseTheme.theme, home: entry.value()));
          // Some screens idle forever (the mascot), so pump past entrances
          // instead of waiting to settle.
          for (var i = 0; i < 15; i++) {
            await tester.pump(const Duration(milliseconds: 100));
          }
          expect(tester.takeException(), isNull);
          expect(Theme.of(tester.element(find.byType(Scaffold).first)).brightness, Brightness.dark);
        });
      }
    }
  }
}
