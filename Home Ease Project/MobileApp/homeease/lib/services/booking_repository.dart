import 'dart:math';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/worker_profile.dart';

/// Exception thrown when a requested booking time interval overlaps with an existing booking.
class BookingConflictException implements Exception {
  final String message;
  final Booking? conflictingBooking;

  const BookingConflictException(this.message, [this.conflictingBooking]);

  @override
  String toString() => 'BookingConflictException: $message';
}

/// Thrown when a Supabase backend is connected but a booking write failed or
/// was not permitted. Callers must surface this to the user instead of
/// pretending the change was saved.
class BookingSyncException implements Exception {
  final String message;
  const BookingSyncException(this.message);

  @override
  String toString() => message;
}

/// Result of submitting an arrival code.
enum ArrivalOtpResult { verified, mismatch, locked, notReady }

/// Interval overlap and scheduling conflict detection engine.
///
/// Adheres strictly to PROJECT.md § Interface Contract 3:
/// An overlap occurs between requested interval [S_req, E_req) and existing [S_exist, E_exist) iff:
/// S_req < E_exist AND E_req > S_exist
class BookingConflictEngine {
  /// Converts a TimeOfDay into total minutes from midnight.
  static int timeToMinutes(TimeOfDay time) => time.hour * 60 + time.minute;

  /// Checks if two DateTimes fall on the exact same calendar day.
  static bool isSameDate(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  /// Evaluates two time intervals for mathematical overlap.
  /// Overlap condition: S_req < E_exist AND E_req > S_exist
  static bool hasTimeOverlap({
    required TimeOfDay requestedStart,
    required TimeOfDay requestedEnd,
    required TimeOfDay existingStart,
    required TimeOfDay existingEnd,
  }) {
    final sReq = timeToMinutes(requestedStart);
    final eReq = timeToMinutes(requestedEnd);
    final sExist = timeToMinutes(existingStart);
    final eExist = timeToMinutes(existingEnd);

    return sReq < eExist && eReq > sExist;
  }

  /// Checks if a proposed booking conflicts with any existing booking for a worker.
  static bool hasConflict({
    required String workerId,
    required DateTime date,
    required TimeOfDay startTime,
    required TimeOfDay endTime,
    required List<Booking> existingBookings,
  }) {
    if (timeToMinutes(startTime) >= timeToMinutes(endTime)) {
      throw ArgumentError('Start time must be strictly before end time.');
    }

    // Only active bookings cause scheduling conflicts
    const activeStatuses = {'pending', 'accepted', 'in_progress'};

    for (final existing in existingBookings) {
      if (!IdMapping.matchesWorker(existing.workerId, workerId)) continue;
      if (!isSameDate(existing.bookingDate, date)) continue;
      final normStatus = existing.status.toLowerCase().replaceAll(' ', '_');
      if (!activeStatuses.contains(normStatus)) continue;

      if (hasTimeOverlap(
        requestedStart: startTime,
        requestedEnd: endTime,
        existingStart: existing.startTime,
        existingEnd: existing.endTime,
      )) {
        return true;
      }
    }
    return false;
  }

  /// Calculates dynamic total amount based on duration and hourly rate.
  static double calculateTotalAmount({
    required TimeOfDay start,
    required TimeOfDay end,
    required double hourlyRate,
  }) {
    final sMin = timeToMinutes(start);
    final eMin = timeToMinutes(end);
    if (eMin <= sMin) {
      throw ArgumentError('End time must be after start time.');
    }
    final durationHours = (eMin - sMin) / 60.0;
    return durationHours * hourlyRate;
  }
}

/// Repository for managing bookings and enforcing time overlap conflict prevention via Supabase.
///
/// Features:
/// - Singleton pattern with custom SupabaseClient dependency injection.
/// - Interval overlap conflict validation ($S_{req} < E_{exist} \land E_{req} > S_{exist}$).
/// - Role-based queries for households (`employer_id`) and workers (`worker_id`).
/// - Booking status state machine transitions: pending -> accepted -> completed / rejected.
/// - Graceful fallback to deterministic local dataset when offline or uninitialized.
class BookingRepository {
  static final BookingRepository _instance = BookingRepository._internal();
  static int _bookingCounter = 0;

  factory BookingRepository({SupabaseClient? client}) {
    if (client != null) {
      _instance._customClient = client;
    }
    return _instance;
  }

  BookingRepository._internal() {
    _initFallbackData();
  }

  SupabaseClient? _customClient;
  final List<Booking> _fallbackBookings = [];

  void _initFallbackData() {
    final now = DateTime.now();
    _fallbackBookings.clear();
    _fallbackBookings.addAll([
      Booking(
        id: '00000000-0000-0000-0000-000000000201',
        householdId: '00000000-0000-0000-0000-000000000001',
        workerId: '00000000-0000-0000-0000-000000000012', // Sana Gul
        serviceCategoryId: 'Cleaner',
        bookingDate: now.subtract(const Duration(days: 3)),
        startTime: const TimeOfDay(hour: 9, minute: 0),
        endTime: const TimeOfDay(hour: 12, minute: 0),
        address: 'House 14, Lane 2, Mandian, Abbottabad',
        notes: 'Deep kitchen and floor cleaning.',
        agreedAmount: 2200.0,
        status: 'Completed',
        paymentMethod: 'cash',
        paymentStatus: 'confirmed',
        createdAt: now.subtract(const Duration(days: 4)),
      ),
      Booking(
        id: '00000000-0000-0000-0000-000000000202',
        householdId: '00000000-0000-0000-0000-000000000001',
        workerId: '00000000-0000-0000-0000-000000000010', // Rabia Bibi
        serviceCategoryId: 'Cook',
        bookingDate: now.add(const Duration(days: 2)),
        startTime: const TimeOfDay(hour: 10, minute: 0),
        endTime: const TimeOfDay(hour: 14, minute: 0),
        address: 'House 14, Lane 2, Mandian, Abbottabad',
        notes: 'Traditional family dinner menu.',
        agreedAmount: 3000.0,
        status: 'Accepted',
        paymentMethod: 'easypaisa',
        paymentStatus: 'unpaid',
        createdAt: now.subtract(const Duration(days: 1)),
      ),
      Booking(
        id: '00000000-0000-0000-0000-000000000203',
        householdId: '00000000-0000-0000-0000-000000000002',
        workerId: '00000000-0000-0000-0000-000000000016', // Tariq Mehmood
        serviceCategoryId: 'Electrician',
        bookingDate: now.subtract(const Duration(days: 1)),
        startTime: const TimeOfDay(hour: 14, minute: 0),
        endTime: const TimeOfDay(hour: 16, minute: 0),
        address: 'Apartment 4B, Pine Heights, Supply Bazaar',
        notes: 'UPS backup wiring restoration.',
        agreedAmount: 1800.0,
        status: 'Completed',
        paymentMethod: 'jazzcash',
        paymentStatus: 'confirmed',
        createdAt: now.subtract(const Duration(days: 2)),
      ),
      Booking(
        id: '00000000-0000-0000-0000-000000000204',
        householdId: '00000000-0000-0000-0000-000000000003',
        workerId: '00000000-0000-0000-0000-000000000018', // Gul Zaman
        serviceCategoryId: 'Plumber',
        bookingDate: now.add(const Duration(days: 1)),
        startTime: const TimeOfDay(hour: 11, minute: 0),
        endTime: const TimeOfDay(hour: 13, minute: 0),
        address: 'House 88, Sector 1, Jhangi Syedan',
        notes: 'Geyser pilot flame inspection.',
        agreedAmount: 1500.0,
        status: 'Pending',
        paymentMethod: 'cash',
        paymentStatus: 'unpaid',
        createdAt: now,
      ),
    ]);
  }

  /// Safe accessor for SupabaseClient. Returns null if uninitialized or in unit tests.
  SupabaseClient? get client {
    if (_customClient != null) return _customClient;
    try {
      return Supabase.instance.client;
    } catch (_) {
      return null;
    }
  }

  /// Inject or override custom Supabase client (e.g. for testing).
  void setClient(SupabaseClient? client) {
    _customClient = client;
  }

  /// Reset singleton state and reload clean fallback dataset.
  void reset() {
    _customClient = null;
    _initFallbackData();
  }

  /// Validates whether a string is a standard RFC 4122 UUID.
  static bool isUuid(String? str) {
    if (str == null || str.isEmpty) return false;
    final uuidRegex = RegExp(
      r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
    );
    return uuidRegex.hasMatch(str);
  }

  static final Random _secureRandom = Random.secure();

  /// Generates a random RFC 4122 version-4 UUID.
  static String generateUuidV4() {
    final bytes = List<int>.generate(16, (_) => _secureRandom.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40; // version 4
    bytes[8] = (bytes[8] & 0x3f) | 0x80; // RFC 4122 variant
    final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-${hex.substring(12, 16)}-'
        '${hex.substring(16, 20)}-${hex.substring(20)}';
  }

  /// Formats DateTime as YYYY-MM-DD for PostgreSQL DATE column.
  static String formatDate(DateTime dt) {
    return '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';
  }

  /// Creates a new service booking after validating start/end times and verifying that
  /// no conflicting booking overlaps with the requested interval on the same date.
  ///
  /// Mathematical conflict condition:
  /// S_req < E_exist AND E_req > S_exist
  ///
  /// Throws [ArgumentError] if start time >= end time.
  /// Throws [BookingConflictException] if a conflicting booking exists.
  Future<Booking> createBooking(Booking booking) async {
    // 1. Validate time boundaries
    if (BookingConflictEngine.timeToMinutes(booking.startTime) >=
        BookingConflictEngine.timeToMinutes(booking.endTime)) {
      throw ArgumentError('Start time must be strictly before end time.');
    }

    final sb = client;
    final effectiveWorkerId = IdMapping.toWorkerUuid(booking.workerId);

    // 2. Conflict checking
    if (sb != null) {
      try {
        final dateStr = formatDate(booking.bookingDate);
        final startTimeStr =
            '${booking.startTime.hour.toString().padLeft(2, '0')}:${booking.startTime.minute.toString().padLeft(2, '0')}:00';

        // 2a. Server-side multi-tenant conflict check across ALL households via SECURITY DEFINER RPC
        bool rpcConflict = false;
        bool rpcExecuted = false;
        try {
          final rpcRes = await sb.rpc('check_worker_slot_conflict', params: {
            'p_worker_id': effectiveWorkerId,
            'p_service_date': dateStr,
            'p_start_time': startTimeStr,
            'p_duration_hours': booking.durationHours.ceil(),
          });
          if (rpcRes is bool) {
            rpcConflict = rpcRes;
            rpcExecuted = true;
          }
        } catch (re) {
          debugPrint('check_worker_slot_conflict RPC note: $re');
        }

        if (rpcConflict) {
          throw BookingConflictException(
            'The worker already has an active booking during this time slot on $dateStr.',
          );
        }

        if (!rpcExecuted) {
          final response = await sb
              .from('bookings')
              .select('*')
              .eq('worker_id', effectiveWorkerId)
              .eq('service_date', dateStr)
              .inFilter('status', ['pending', 'accepted', 'in_progress']);

          final List<dynamic> data = response as List<dynamic>;
          final existingBookings = data
              .map((item) => Booking.fromMap(item as Map<String, dynamic>))
              .toList();

          final conflict = BookingConflictEngine.hasConflict(
            workerId: effectiveWorkerId,
            date: booking.bookingDate,
            startTime: booking.startTime,
            endTime: booking.endTime,
            existingBookings: existingBookings,
          );

          if (conflict) {
            throw BookingConflictException(
              'The worker already has an active booking during this time slot on $dateStr.',
            );
          }
        }

        // 3. No conflict: Insert into Supabase
        final authUserId = sb.auth.currentUser?.id;
        final effectiveEmployerId = isUuid(booking.householdId)
            ? booking.householdId
            : (isUuid(authUserId) ? authUserId! : IdMapping.toHouseholdUuid(booking.householdId));

        final payload = booking.toMap();
        payload['employer_id'] = effectiveEmployerId;
        payload['worker_id'] = effectiveWorkerId;

        final insertResponse = await sb
            .from('bookings')
            .insert(payload)
            .select('*')
            .single();

        final created = Booking.fromMap(insertResponse);
        _fallbackBookings.insert(0, created);
        return created;
      } on BookingConflictException {
        rethrow;
      } catch (e) {
        if (e.toString().contains('23505') ||
            e.toString().toLowerCase().contains('conflict') ||
            e.toString().toLowerCase().contains('unique')) {
          throw BookingConflictException(
            'The worker already has an active booking during this time slot on ${formatDate(booking.bookingDate)}.',
          );
        }
        debugPrint('BookingRepository.createBooking error: $e');
        rethrow;
      }
    }

    // Fallback conflict check
    final conflictInFallback = BookingConflictEngine.hasConflict(
      workerId: effectiveWorkerId,
      date: booking.bookingDate,
      startTime: booking.startTime,
      endTime: booking.endTime,
      existingBookings: _fallbackBookings,
    );

    if (conflictInFallback) {
      throw BookingConflictException(
        'The worker already has an active booking during this time slot on ${formatDate(booking.bookingDate)}.',
      );
    }

    _fallbackBookings.insert(0, booking);
    return booking;
  }

  /// Synthesizes and creates a confirmed booking from an accepted job proposal.
  ///
  /// Sets agreed rate to [application.proposedRate] if > 0, else [job.budget].
  /// Sets status to 'Accepted'.
  /// Attempts morning slot (9:00 - 12:00) by default, and falls back to afternoon slot (14:00 - 17:00)
  /// if a schedule conflict is encountered.
  Future<Booking> synthesizeConfirmedBooking({
    required JobPost job,
    required JobApplication application,
    TimeOfDay? startTime,
    TimeOfDay? endTime,
  }) async {
    final start = startTime ?? const TimeOfDay(hour: 9, minute: 0);
    final end = endTime ?? const TimeOfDay(hour: 12, minute: 0);
    final agreedRate = application.proposedRate > 0 ? application.proposedRate : job.budget;

    final seq = (_bookingCounter++ % 10000).toString().padLeft(4, '0');
    // Live (UUID) jobs get a random v4 UUID; the old timestamp-based
    // '00000000-...' ids were predictable and could collide with seed rows.
    final id = isUuid(job.id)
        ? generateUuidV4()
        : 'bkg_${DateTime.now().millisecondsSinceEpoch}_$seq';

    final booking = Booking(
      id: id,
      householdId: job.householdId,
      workerId: application.workerId,
      serviceCategoryId: job.serviceCategory,
      bookingDate: job.requiredDate,
      startTime: start,
      endTime: end,
      address: job.area.isNotEmpty ? '${job.area}, ${job.city}' : job.city,
      notes: 'Marketplace task: ${job.title}. ${job.description}',
      agreedAmount: agreedRate,
      status: 'Accepted',
      paymentMethod: 'cash',
      paymentStatus: 'unpaid',
      createdAt: DateTime.now(),
    );

    // When the caller chose the time window, a clash must be reported rather
    // than silently moved to another slot.
    if (startTime != null && endTime != null) {
      return createBooking(booking);
    }

    try {
      return await createBooking(booking);
    } on BookingConflictException {
      // Afternoon slot fallback if morning slot has scheduling conflict
      final alt = booking.copyWith(
        startTime: const TimeOfDay(hour: 14, minute: 0),
        endTime: const TimeOfDay(hour: 17, minute: 0),
      );
      return await createBooking(alt);
    }
  }

  /// Fetches all bookings made by a household employer.
  Future<List<Booking>> fetchBookingsForHousehold(String householdId) async {
    final effectiveId = isUuid(householdId)
        ? householdId
        : (client?.auth.currentUser?.id ?? IdMapping.toHouseholdUuid(householdId));

    final sb = client;
    if (sb != null) {
      try {
        final response = await sb
            .from('bookings')
            .select('*')
            .eq('employer_id', effectiveId)
            .order('service_date', ascending: false);

        final List<dynamic> data = response as List<dynamic>;
        return data
            .map((item) => Booking.fromMap(item as Map<String, dynamic>))
            .toList();
      } catch (e) {
        debugPrint('BookingRepository.fetchBookingsForHousehold error: $e (Falling back to local bookings)');
      }
    }

    // In local fallback, match by IdMapping
    final list = _fallbackBookings
        .where((b) =>
            IdMapping.matchesHousehold(b.householdId, householdId) ||
            IdMapping.matchesHousehold(b.householdId, effectiveId))
        .toList();
    return list;
  }

  /// Fetches all bookings assigned to a worker.
  Future<List<Booking>> fetchBookingsForWorker(String workerId) async {
    final effectiveId = isUuid(workerId)
        ? workerId
        : (client?.auth.currentUser?.id ?? IdMapping.toWorkerUuid(workerId));

    final sb = client;
    if (sb != null) {
      try {
        final response = await sb
            .from('bookings')
            .select('*')
            .eq('worker_id', effectiveId)
            .order('service_date', ascending: false);

        final List<dynamic> data = response as List<dynamic>;
        return data
            .map((item) => Booking.fromMap(item as Map<String, dynamic>))
            .toList();
      } catch (e) {
        debugPrint('BookingRepository.fetchBookingsForWorker error: $e (Falling back to local bookings)');
      }
    }

    return _fallbackBookings
        .where((b) =>
            IdMapping.matchesWorker(b.workerId, workerId) ||
            IdMapping.matchesWorker(b.workerId, effectiveId))
        .toList();
  }

  /// Normalizes raw status string to canonical Title Case display status.
  static String formatStatus(String raw) {
    switch (raw.toLowerCase().replaceAll(' ', '_')) {
      case 'pending':
        return 'Pending';
      case 'accepted':
        return 'Accepted';
      case 'rejected':
        return 'Rejected';
      case 'in_progress':
        return 'In Progress';
      case 'completed':
        return 'Completed';
      case 'cancelled':
        return 'Cancelled';
      case 'disputed':
        return 'Disputed';
      default:
        return raw;
    }
  }

  /// Updates the status of an existing booking (e.g., 'Accepted', 'Rejected', 'Completed').
  Future<Booking> updateBookingStatus(String bookingId, String newStatus) async {
    final normalized = newStatus.toLowerCase().replaceAll(' ', '_');
    final titleStatus = formatStatus(newStatus);
    final targetUuid = IdMapping.toBookingUuid(bookingId);
    final sb = client;

    if (sb != null && isUuid(targetUuid)) {
      try {
        final response = await sb
            .from('bookings')
            .update({'status': normalized})
            .eq('id', targetUuid)
            .select('*')
            .single();

        final updated = Booking.fromMap(response);

        // Sync fallback cache
        final idx = _fallbackBookings.indexWhere((b) => IdMapping.matchesBooking(b.id, bookingId));
        if (idx != -1) {
          _fallbackBookings[idx] = updated;
        } else {
          _fallbackBookings.insert(0, updated);
        }

        return updated;
      } catch (e) {
        debugPrint('BookingRepository.updateBookingStatus error: $e');
        throw BookingSyncException('Could not update booking status: $e');
      }
    }

    // Local fallback update
    final idx = _fallbackBookings.indexWhere((b) => IdMapping.matchesBooking(b.id, bookingId));
    if (idx != -1) {
      final updated = _fallbackBookings[idx].copyWith(status: titleStatus);
      _fallbackBookings[idx] = updated;
      return updated;
    }

    // Gracefully handle ad-hoc test or dynamic bookings without crashing
    final fallbackUpdated = Booking(
      id: bookingId,
      householdId: '00000000-0000-0000-0000-000000000001',
      workerId: '00000000-0000-0000-0000-000000000010',
      serviceCategoryId: 'Domestic Service',
      bookingDate: DateTime.now(),
      startTime: const TimeOfDay(hour: 9, minute: 0),
      endTime: const TimeOfDay(hour: 11, minute: 0),
      address: 'Abbottabad',
      notes: '',
      agreedAmount: 2000.0,
      status: titleStatus,
      createdAt: DateTime.now(),
    );
    _fallbackBookings.insert(0, fallbackUpdated);
    return fallbackUpdated;
  }

  /// Completes payment for a booking and transitions its status to 'Completed'
  /// and paymentStatus to 'confirmed' across Supabase and the local fallback cache.
  Future<Booking> completeBookingPayment({
    required String bookingId,
    required String paymentMethod,
    required String txId,
    String paymentStatus = 'confirmed',
  }) async {
    final targetUuid = IdMapping.toBookingUuid(bookingId);
    final trimmedTxId = txId.trim();
    final sb = client;

    if (sb != null && isUuid(targetUuid)) {
      try {
        final updateMap = <String, dynamic>{
          'status': 'completed',
          'payment_status': paymentStatus,
          'payment_method': paymentMethod.toLowerCase(),
          if (trimmedTxId.isNotEmpty) 'transaction_id': trimmedTxId,
        };

        final response = await sb
            .from('bookings')
            .update(updateMap)
            .eq('id', targetUuid)
            .select('*')
            .maybeSingle();

        if (response != null) {
          final updated = Booking.fromMap(response);

          // Sync fallback cache
          final idx = _fallbackBookings.indexWhere((b) => IdMapping.matchesBooking(b.id, bookingId));
          if (idx != -1) {
            _fallbackBookings[idx] = updated;
          } else {
            _fallbackBookings.insert(0, updated);
          }

          return updated;
        }
      } catch (e) {
        debugPrint('BookingRepository.completeBookingPayment error: $e');
        throw BookingSyncException('Could not save payment: $e');
      }
      throw const BookingSyncException(
          'Could not save payment: booking not found or not permitted.');
    }

    // Local fallback update
    final idx = _fallbackBookings.indexWhere((b) => IdMapping.matchesBooking(b.id, bookingId));
    if (idx != -1) {
      final existing = _fallbackBookings[idx];
      final updated = existing.copyWith(
        status: 'Completed',
        paymentStatus: paymentStatus,
        paymentMethod: paymentMethod.toLowerCase(),
        transactionId: trimmedTxId.isNotEmpty ? trimmedTxId : existing.transactionId,
      );
      _fallbackBookings[idx] = updated;
      return updated;
    }

    // Fallback if not found in cache
    final fallbackUpdated = Booking(
      id: bookingId,
      householdId: '00000000-0000-0000-0000-000000000001',
      workerId: '00000000-0000-0000-0000-000000000010',
      serviceCategoryId: 'Domestic Service',
      bookingDate: DateTime.now(),
      startTime: const TimeOfDay(hour: 9, minute: 0),
      endTime: const TimeOfDay(hour: 11, minute: 0),
      address: 'Abbottabad',
      notes: 'TxID: $txId',
      agreedAmount: 2000.0,
      status: 'Completed',
      paymentMethod: paymentMethod.toLowerCase(),
      paymentStatus: paymentStatus,
      transactionId: trimmedTxId.isNotEmpty ? trimmedTxId : null,
      createdAt: DateTime.now(),
    );
    _fallbackBookings.insert(0, fallbackUpdated);
    return fallbackUpdated;
  }

  /// Updates booking when household reports payment sent in P2P escrow mode.
  /// Sets paymentStatus to 'payment_sent' (escrow hold), stores receipt and TRX ID.
  /// Supports live Supabase sync with automatic local fallback cache.
  Future<Booking> markPaymentSent({
    required String bookingId,
    required String paymentMethod,
    String? receiptPath,
    String? transactionId,
  }) async {
    final targetUuid = IdMapping.toBookingUuid(bookingId);
    final trimmedTxId = transactionId?.trim();
    final trimmedReceipt = receiptPath?.trim();
    final sb = client;

    if (sb != null && isUuid(targetUuid)) {
      try {
        final updateMap = <String, dynamic>{
          'payment_status': 'payment_sent',
          'payment_method': paymentMethod.toLowerCase(),
        };
        if (trimmedReceipt != null && trimmedReceipt.isNotEmpty) {
          updateMap['receipt_url'] = trimmedReceipt;
        }
        if (trimmedTxId != null && trimmedTxId.isNotEmpty) {
          updateMap['transaction_id'] = trimmedTxId;
        }

        final response = await sb
            .from('bookings')
            .update(updateMap)
            .eq('id', targetUuid)
            .select('*')
            .maybeSingle();

        if (response != null) {
          final updated = Booking.fromMap(response);

          final idx = _fallbackBookings.indexWhere((b) => IdMapping.matchesBooking(b.id, bookingId));
          if (idx != -1) {
            _fallbackBookings[idx] = updated;
          } else {
            _fallbackBookings.insert(0, updated);
          }

          return updated;
        }
      } catch (e) {
        debugPrint('BookingRepository.markPaymentSent error: $e');
        throw BookingSyncException('Could not submit payment receipt: $e');
      }
      throw const BookingSyncException(
          'Could not submit payment receipt: booking not found or not permitted.');
    }

    final idx = _fallbackBookings.indexWhere((b) => IdMapping.matchesBooking(b.id, bookingId));
    if (idx != -1) {
      final existing = _fallbackBookings[idx];
      final updated = existing.copyWith(
        paymentStatus: 'payment_sent',
        paymentMethod: paymentMethod.toLowerCase(),
        receiptUrl: (trimmedReceipt != null && trimmedReceipt.isNotEmpty)
            ? trimmedReceipt
            : existing.receiptUrl,
        transactionId: (trimmedTxId != null && trimmedTxId.isNotEmpty)
            ? trimmedTxId
            : existing.transactionId,
      );
      _fallbackBookings[idx] = updated;
      return updated;
    }

    final fallbackUpdated = Booking(
      id: bookingId,
      householdId: '00000000-0000-0000-0000-000000000001',
      workerId: '00000000-0000-0000-0000-000000000010',
      serviceCategoryId: 'Domestic Service',
      bookingDate: DateTime.now(),
      startTime: const TimeOfDay(hour: 9, minute: 0),
      endTime: const TimeOfDay(hour: 11, minute: 0),
      address: 'Abbottabad',
      notes: (trimmedTxId != null && trimmedTxId.isNotEmpty) ? 'TxID: $trimmedTxId' : '',
      agreedAmount: 2000.0,
      status: 'Accepted',
      paymentMethod: paymentMethod.toLowerCase(),
      paymentStatus: 'payment_sent',
      createdAt: DateTime.now(),
      receiptUrl: (trimmedReceipt != null && trimmedReceipt.isNotEmpty) ? trimmedReceipt : null,
      transactionId: (trimmedTxId != null && trimmedTxId.isNotEmpty) ? trimmedTxId : null,
    );
    _fallbackBookings.insert(0, fallbackUpdated);
    return fallbackUpdated;
  }

  /// Worker confirms receipt of P2P payment, releasing escrow.
  /// Sets status to 'Completed' and paymentStatus to 'confirmed'.
  Future<Booking> confirmPaymentReceived({
    required String bookingId,
    String? txId,
    String? paymentMethod,
  }) async {
    final effectiveTxId = (txId != null && txId.trim().isNotEmpty)
        ? txId.trim()
        : 'P2P-${DateTime.now().millisecondsSinceEpoch}';
    return completeBookingPayment(
      bookingId: bookingId,
      paymentMethod: paymentMethod ?? 'p2p_transfer',
      txId: effectiveTxId,
      paymentStatus: 'confirmed',
    );
  }

  /// Updates a booking's status and payment status following an administrative dispute adjudication.
  /// (e.g. 'resolved_refund' -> status: 'Cancelled', paymentStatus: 'refunded';
  ///       'resolved_payout' -> status: 'Completed', paymentStatus: 'confirmed';
  ///       'dismissed' -> status: 'Completed', paymentStatus: 'confirmed').
  Future<Booking?> updateBookingDisputeResolution({
    required String bookingId,
    required String resolutionStatus,
  }) async {
    final bool isRefund = resolutionStatus.toLowerCase() == 'resolved_refund';
    final String newBookingStatus = isRefund ? 'Cancelled' : 'Completed';
    final String newPaymentStatus = isRefund ? 'refunded' : 'confirmed';

    final targetUuid = IdMapping.toBookingUuid(bookingId);
    final sb = client;

    if (sb != null && isUuid(targetUuid)) {
      try {
        final response = await sb
            .from('bookings')
            .update({
              'status': newBookingStatus.toLowerCase(),
              'payment_status': newPaymentStatus,
            })
            .eq('id', targetUuid)
            .select('*')
            .single();

        final updated = Booking.fromMap(response);

        final idx = _fallbackBookings.indexWhere((b) => IdMapping.matchesBooking(b.id, bookingId));
        if (idx != -1) {
          _fallbackBookings[idx] = updated;
        } else {
          _fallbackBookings.insert(0, updated);
        }
        return updated;
      } catch (e) {
        debugPrint('BookingRepository.updateBookingDisputeResolution error: $e');
        throw BookingSyncException('Could not update booking after dispute ruling: $e');
      }
    }

    final idx = _fallbackBookings.indexWhere((b) => IdMapping.matchesBooking(b.id, bookingId));
    if (idx != -1) {
      final updated = _fallbackBookings[idx].copyWith(
        status: newBookingStatus,
        paymentStatus: newPaymentStatus,
      );
      _fallbackBookings[idx] = updated;
      return updated;
    }

    return null;
  }

  /// Pre-flight check to see if a worker has an overlapping booking for the slot.
  Future<bool> hasConflict({
    required String workerId,
    required DateTime date,
    required TimeOfDay startTime,
    required TimeOfDay endTime,
  }) async {
    final effectiveWorkerId = IdMapping.toWorkerUuid(workerId);
    final sb = client;
    if (sb != null) {
      try {
        final dateStr = formatDate(date);
        final response = await sb
            .from('bookings')
            .select('*')
            .eq('worker_id', effectiveWorkerId)
            .eq('service_date', dateStr)
            .inFilter('status', ['pending', 'accepted', 'in_progress']);

        final List<dynamic> data = response as List<dynamic>;
        final existingBookings = data
            .map((item) => Booking.fromMap(item as Map<String, dynamic>))
            .toList();

        return BookingConflictEngine.hasConflict(
          workerId: effectiveWorkerId,
          date: date,
          startTime: startTime,
          endTime: endTime,
          existingBookings: existingBookings,
        );
      } catch (e) {
        debugPrint('BookingRepository.hasConflict pre-flight error: $e');
      }
    }

    return BookingConflictEngine.hasConflict(
      workerId: effectiveWorkerId,
      date: date,
      startTime: startTime,
      endTime: endTime,
      existingBookings: _fallbackBookings,
    );
  }

  /// Returns the 4-digit arrival code for the household to share with the worker.
  ///
  /// With a backend, the code is created and stored server-side and only the
  /// booking's household may read it (`get_arrival_otp`). Without a backend
  /// (offline demo/tests) the local [Booking.arrivalOtp] is used.
  /// Returns null when the code cannot be loaded.
  Future<String?> fetchArrivalOtp(Booking booking) async {
    final sb = client;
    final targetUuid = IdMapping.toBookingUuid(booking.id);
    if (sb == null || !isUuid(targetUuid)) {
      return booking.arrivalOtp;
    }
    try {
      final res = await sb.rpc('get_arrival_otp', params: {'p_booking_id': targetUuid});
      final code = res?.toString();
      return (code != null && code.isNotEmpty) ? code : null;
    } catch (e) {
      debugPrint('BookingRepository.fetchArrivalOtp error: $e');
      return null;
    }
  }

  /// Checks the arrival code entered by the worker.
  ///
  /// With a backend, the check runs server-side (`verify_arrival_otp`), which
  /// also moves the booking to In Progress and locks after 5 wrong attempts.
  /// Throws [BookingSyncException] if the server cannot be reached.
  Future<ArrivalOtpResult> verifyArrivalOtp(Booking booking, String code) async {
    final entered = code.trim();
    final sb = client;
    final targetUuid = IdMapping.toBookingUuid(booking.id);
    if (sb == null || !isUuid(targetUuid)) {
      return entered == booking.arrivalOtp ? ArrivalOtpResult.verified : ArrivalOtpResult.mismatch;
    }
    try {
      final res = await sb.rpc('verify_arrival_otp', params: {
        'p_booking_id': targetUuid,
        'p_code': entered,
      });
      switch (res?.toString()) {
        case 'verified':
          return ArrivalOtpResult.verified;
        case 'locked':
          return ArrivalOtpResult.locked;
        case 'not_ready':
          return ArrivalOtpResult.notReady;
        default:
          return ArrivalOtpResult.mismatch;
      }
    } catch (e) {
      debugPrint('BookingRepository.verifyArrivalOtp error: $e');
      throw BookingSyncException('Could not verify arrival code: $e');
    }
  }

  /// Fetches all bookings across the platform for platform analytics.
  Future<List<Booking>> fetchAllBookings() async {
    final sb = client;
    if (sb != null) {
      try {
        final response = await sb
            .from('bookings')
            .select('*')
            .order('created_at', ascending: false);
        final List<dynamic> data = response as List<dynamic>;
        return data.map((item) => Booking.fromMap(item as Map<String, dynamic>)).toList();
      } catch (e) {
        debugPrint('BookingRepository.fetchAllBookings error: $e. Falling back to local cache.');
      }
    }
    return List.unmodifiable(_fallbackBookings);
  }
}
