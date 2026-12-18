import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homeease/models/worker_profile.dart';
import 'package:homeease/services/booking_repository.dart';

/// Regression tests for the "implemented but broken" fixes:
/// stable arrival codes, chosen time windows for accepted bids,
/// random booking ids, and offline arrival-code verification.
void main() {
  late BookingRepository repo;

  setUp(() {
    repo = BookingRepository();
    repo.reset();
  });

  Booking bookingWithId(String id) => Booking(
        id: id,
        householdId: '00000000-0000-0000-0000-000000000001',
        workerId: '00000000-0000-0000-0000-000000000010',
        serviceCategoryId: 'Cleaner',
        bookingDate: DateTime(2026, 12, 20),
        startTime: const TimeOfDay(hour: 9, minute: 0),
        endTime: const TimeOfDay(hour: 12, minute: 0),
        address: 'Mandian',
        notes: '',
        agreedAmount: 2000,
        status: 'Accepted',
        createdAt: DateTime(2026, 12, 1),
      );

  JobPost job(String id, DateTime date) => JobPost(
        id: id,
        householdId: '00000000-0000-0000-0000-000000000001',
        householdName: 'Babar Khan',
        title: 'Deep clean',
        serviceCategory: 'Cleaner',
        description: 'Kitchen and lounge',
        city: 'Abbottabad',
        area: 'Mandian',
        latitude: 34.19,
        longitude: 73.23,
        budget: 2500,
        requiredDate: date,
        status: 'open',
        createdAt: DateTime(2026, 12, 1),
      );

  JobApplication application(String jobId, String id) => JobApplication(
        id: id,
        jobPostId: jobId,
        workerId: '00000000-0000-0000-0000-000000000010',
        workerName: 'Rabia Bibi',
        workerRole: 'Cleaner',
        workerRating: 4.8,
        proposedRate: 2300,
        notes: '',
        status: 'pending',
        appliedAt: DateTime(2026, 12, 2),
      );

  group('Arrival OTP', () {
    test('offline code is pinned (same value on web and native builds)', () {
      // Computed with the documented polynomial hash, independent of
      // String.hashCode, which differs between dart2js and the Dart VM.
      expect(bookingWithId('00000000-0000-0000-0000-000000000202').arrivalOtp, '7070');
    });

    test('fetchArrivalOtp offline returns the local code', () async {
      final b = bookingWithId('00000000-0000-0000-0000-000000000202');
      expect(await repo.fetchArrivalOtp(b), b.arrivalOtp);
    });

    test('verifyArrivalOtp offline accepts the right code and rejects others', () async {
      final b = bookingWithId('00000000-0000-0000-0000-000000000202');
      expect(await repo.verifyArrivalOtp(b, ' ${b.arrivalOtp} '), ArrivalOtpResult.verified);
      expect(await repo.verifyArrivalOtp(b, '0000'), ArrivalOtpResult.mismatch);
    });
  });

  group('Accepted bid bookings', () {
    test('use the time window the household chose', () async {
      final j = job('00000000-0000-0000-0000-000000000901', DateTime(2026, 12, 22));
      final booking = await repo.synthesizeConfirmedBooking(
        job: j,
        application: application(j.id, 'app_window_1'),
        startTime: const TimeOfDay(hour: 15, minute: 30),
        endTime: const TimeOfDay(hour: 18, minute: 0),
      );
      expect(booking.startTime, const TimeOfDay(hour: 15, minute: 30));
      expect(booking.endTime, const TimeOfDay(hour: 18, minute: 0));
    });

    test('a clash in the chosen window is reported, not moved to another slot', () async {
      final date = DateTime(2026, 12, 23);
      final j1 = job('00000000-0000-0000-0000-000000000902', date);
      final j2 = job('00000000-0000-0000-0000-000000000903', date);
      await repo.synthesizeConfirmedBooking(
        job: j1,
        application: application(j1.id, 'app_window_2'),
        startTime: const TimeOfDay(hour: 10, minute: 0),
        endTime: const TimeOfDay(hour: 12, minute: 0),
      );
      expect(
        () => repo.synthesizeConfirmedBooking(
          job: j2,
          application: application(j2.id, 'app_window_3'),
          startTime: const TimeOfDay(hour: 11, minute: 0),
          endTime: const TimeOfDay(hour: 13, minute: 0),
        ),
        throwsA(isA<BookingConflictException>()),
      );
    });

    test('get random v4 UUIDs, not predictable 00000000-... ids', () async {
      final j = job('00000000-0000-0000-0000-000000000904', DateTime(2026, 12, 24));
      final booking = await repo.synthesizeConfirmedBooking(
        job: j,
        application: application(j.id, 'app_uuid_1'),
      );
      expect(BookingRepository.isUuid(booking.id), isTrue);
      expect(booking.id.startsWith('00000000-0000-0000-0000-'), isFalse);
      expect(booking.id[14], '4', reason: 'UUID version nibble must be 4');
    });

    test('generateUuidV4 does not repeat', () {
      final ids = List.generate(500, (_) => BookingRepository.generateUuidV4()).toSet();
      expect(ids.length, 500);
      expect(ids.every(BookingRepository.isUuid), isTrue);
    });
  });
}
