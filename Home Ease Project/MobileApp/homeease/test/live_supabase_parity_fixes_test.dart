import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/painting.dart' as painting;
import 'package:flutter_test/flutter_test.dart';
import 'package:homeease/models/worker_profile.dart';
import 'package:homeease/screens/admin/disputes_desk.dart';
import 'package:homeease/services/booking_repository.dart';
import 'package:homeease/services/dispute_repository.dart';
import 'package:homeease/services/localization_service.dart';
import 'package:homeease/services/worker_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _CapturedHttpRequest {
  final String method;
  final Uri uri;
  final Map<String, String> headers;
  final String body;

  _CapturedHttpRequest({
    required this.method,
    required this.uri,
    required this.headers,
    required this.body,
  });

  Map<String, dynamic>? get jsonBody {
    if (body.trim().isEmpty) return null;
    final decoded = jsonDecode(body);
    return decoded is Map<String, dynamic> ? decoded : null;
  }
}

class _StubHttpResponseSpec {
  final int statusCode;
  final List<int> bodyBytes;
  final String contentType;

  _StubHttpResponseSpec({
    this.statusCode = 200,
    required this.bodyBytes,
    this.contentType = 'application/json; charset=utf-8',
  });

  factory _StubHttpResponseSpec.json(Object? data, {int statusCode = 200}) {
    return _StubHttpResponseSpec(
      statusCode: statusCode,
      bodyBytes: utf8.encode(jsonEncode(data)),
      contentType: 'application/json; charset=utf-8',
    );
  }
}

typedef _HttpResponder = _StubHttpResponseSpec Function(
    _CapturedHttpRequest request);

class _RecordingHttpOverrides extends HttpOverrides {
  final _HttpResponder responder;
  final List<_CapturedHttpRequest> recorded = [];

  _RecordingHttpOverrides(this.responder);

  @override
  HttpClient createHttpClient(SecurityContext? context) {
    return _RecordingHttpClient(responder, recorded);
  }
}

class _RecordingHttpClient implements HttpClient {
  final _HttpResponder responder;
  final List<_CapturedHttpRequest> recorded;

  _RecordingHttpClient(this.responder, this.recorded);

  @override
  bool autoUncompress = true;
  @override
  Duration? connectionTimeout;
  @override
  Duration idleTimeout = const Duration(seconds: 15);
  @override
  int? maxConnectionsPerHost;
  @override
  String? userAgent;

  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) async {
    return _RecordingHttpClientRequest(method, url, responder, recorded);
  }

  @override
  Future<HttpClientRequest> getUrl(Uri url) => openUrl('GET', url);

  @override
  Future<HttpClientRequest> postUrl(Uri url) => openUrl('POST', url);

  @override
  Future<HttpClientRequest> patchUrl(Uri url) => openUrl('PATCH', url);

  @override
  Future<HttpClientRequest> putUrl(Uri url) => openUrl('PUT', url);

  @override
  Future<HttpClientRequest> deleteUrl(Uri url) => openUrl('DELETE', url);

  @override
  void close({bool force = false}) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _RecordingHttpClientRequest implements HttpClientRequest {
  @override
  final String method;
  @override
  final Uri uri;
  final _HttpResponder responder;
  final List<_CapturedHttpRequest> recorded;

  final _RecordingHttpHeaders _headers = _RecordingHttpHeaders();
  final List<int> _buffer = [];

  _RecordingHttpClientRequest(
    this.method,
    this.uri,
    this.responder,
    this.recorded,
  );

  @override
  HttpHeaders get headers => _headers;

  @override
  Encoding encoding = utf8;

  @override
  bool followRedirects = true;

  @override
  int maxRedirects = 5;

  @override
  bool persistentConnection = true;

  @override
  int contentLength = -1;

  @override
  bool bufferOutput = true;

  @override
  void add(List<int> data) {
    _buffer.addAll(data);
  }

  @override
  Future<void> addStream(Stream<List<int>> stream) async {
    await for (final chunk in stream) {
      _buffer.addAll(chunk);
    }
  }

  @override
  void write(Object? object) {
    if (object != null) {
      _buffer.addAll(encoding.encode(object.toString()));
    }
  }

  @override
  Future<HttpClientResponse> close() async {
    final captured = _CapturedHttpRequest(
      method: method,
      uri: uri,
      headers: Map<String, String>.from(_headers._values),
      body: utf8.decode(_buffer, allowMalformed: true),
    );
    recorded.add(captured);
    final spec = responder(captured);
    return _RecordingHttpClientResponse(spec);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _RecordingHttpHeaders implements HttpHeaders {
  final Map<String, String> _values = {};

  @override
  void set(String name, Object value, {bool preserveHeaderCase = false}) {
    _values[name.toLowerCase()] = value.toString();
  }

  @override
  void add(String name, Object value, {bool preserveHeaderCase = false}) {
    _values[name.toLowerCase()] = value.toString();
  }

  @override
  String? value(String name) => _values[name.toLowerCase()];

  @override
  void removeAll(String name) {
    _values.remove(name.toLowerCase());
  }

  @override
  void forEach(void Function(String name, List<String> values) action) {
    _values.forEach((k, v) => action(k, [v]));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _RecordingHttpClientResponse extends Stream<List<int>>
    implements HttpClientResponse {
  final _StubHttpResponseSpec spec;
  final _RecordingHttpHeaders _headers = _RecordingHttpHeaders();

  _RecordingHttpClientResponse(this.spec) {
    _headers.set('content-type', spec.contentType);
  }

  @override
  int get statusCode => spec.statusCode;

  @override
  int get contentLength => spec.bodyBytes.length;

  @override
  bool get isRedirect => false;

  @override
  List<RedirectInfo> get redirects => const [];

  @override
  bool get persistentConnection => false;

  @override
  String get reasonPhrase => 'OK';

  @override
  HttpHeaders get headers => _headers;

  @override
  HttpClientResponseCompressionState get compressionState =>
      HttpClientResponseCompressionState.notCompressed;

  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int> event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) {
    return Stream<List<int>>.fromIterable([spec.bodyBytes]).listen(
      onData,
      onError: onError,
      onDone: onDone,
      cancelOnError: cancelOnError,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

// 1x1 transparent PNG bytes for testing Image.network / Image.file rendering.
const List<int> _transparentPng1x1 = <int>[
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D,
  0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
  0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4, 0x89, 0x00, 0x00, 0x00,
  0x0A, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
  0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00, 0x00, 0x00, 0x00, 0x49,
  0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82,
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    LocalizationService.setLanguage('en');
    WorkerRepository.resetInstance();
    BookingRepository().reset();
    DisputeRepository.resetInstance();
  });

  tearDown(() {
    WorkerRepository.resetInstance();
    BookingRepository().reset();
    DisputeRepository.resetInstance();
  });

  group('WorkerRepository.updateWorkerVerificationStatus Supabase parity', () {
    test(
        'returns mapped WorkerProfile and upserts into _fallbackWorkers when worker is not pre-seeded',
        () async {
      const workerUuid = '00000000-0000-0000-0000-000000000099';
      final overrides = _RecordingHttpOverrides((req) {
        return _StubHttpResponseSpec.json({
          'id': workerUuid,
          'cnic': '13101-7654321-3',
          'skills': ['Cook', 'Cleaner'],
          'experience_years': 6,
          'hourly_rate': 1800,
          'locality': 'Jinnahabad',
          'bio': 'Supabase-only worker profile',
          'rating': 4.9,
          'reviews_count': 14,
          'verified': true,
          'verification_status': 'Verified',
          'profile_visibility': true,
          'profiles': {
            'id': workerUuid,
            'full_name': 'Zainab Bibi',
            'email': 'zainab@homeease.com',
            'phone': '+923001112233',
            'avatar_url': null,
            'role': 'worker',
          },
        });
      });

      await HttpOverrides.runZoned(() async {
        final client = SupabaseClient(
          'https://mock.supabase.co',
          'mock-anon-key',
        );
        final repo = WorkerRepository(client: client);
        repo.fallbackWorkers.clear();
        expect(repo.fallbackWorkers, isEmpty);

        final updated = await repo.updateWorkerVerificationStatus(
          workerId: workerUuid,
          status: 'Verified',
        );

        expect(updated, isNotNull);
        expect(updated!.id, equals(workerUuid));
        expect(updated.name, equals('Zainab Bibi'));
        expect(updated.verificationStatus, equals('Verified'));

        // Verify select with joined profiles was requested
        final patchReq = overrides.recorded
            .firstWhere((r) => r.uri.path.endsWith('/worker_profiles'));
        expect(patchReq.method, equals('PATCH'));
        final selection = patchReq.uri.queryParameters['select']!;
        expect(selection, contains('profiles(id,full_name,avatar_url,role)'));
        expect(selection.split(','), containsAll(['id', 'verified', 'verification_status']));
        expect(selection, isNot(contains('*')));
        expect(selection, isNot(contains('cnic')));
        expect(patchReq.jsonBody?['verified'], isTrue);
        expect(patchReq.jsonBody?['verification_status'], equals('Verified'));

        // Verify worker was upserted into _fallbackWorkers
        expect(repo.fallbackWorkers.length, equals(1));
        expect(repo.fallbackWorkers.first.id, equals(workerUuid));
        expect(repo.fallbackWorkers.first.verificationStatus, equals('Verified'));
      }, createHttpClient: overrides.createHttpClient);
    });

    test('upserts into existing _fallbackWorkers entry without duplicating',
        () async {
      const existingUuid = '00000000-0000-0000-0000-000000000018';
      final overrides = _RecordingHttpOverrides((req) {
        return _StubHttpResponseSpec.json({
          'id': existingUuid,
          'skills': ['Electrician'],
          'experience_years': 4,
          'hourly_rate': 1400,
          'locality': 'Supply Bazaar',
          'bio': 'Updated bio',
          'verified': false,
          'verification_status': 'Rejected',
          'profile_visibility': true,
          'profiles': {
            'id': existingUuid,
            'full_name': 'Iqbal Masih',
            'email': 'iqbal@homeease.com',
            'phone': '+923005551234',
            'avatar_url': null,
            'role': 'worker',
          },
        });
      });

      await HttpOverrides.runZoned(() async {
        final client = SupabaseClient(
          'https://mock.supabase.co',
          'mock-anon-key',
        );
        final repo = WorkerRepository(client: client);
        final initialCount = repo.fallbackWorkers.length;

        final updated = await repo.updateWorkerVerificationStatus(
          workerId: existingUuid,
          status: 'Rejected',
        );

        expect(updated, isNotNull);
        expect(updated!.verificationStatus, equals('Rejected'));
        expect(repo.fallbackWorkers.length, equals(initialCount));
        final inCache =
            repo.fallbackWorkers.firstWhere((w) => w.id == existingUuid);
        expect(inCache.verificationStatus, equals('Rejected'));
      }, createHttpClient: overrides.createHttpClient);
    });
  });

  group('BookingRepository.completeBookingPayment transaction_id handling', () {
    test('includes transaction_id in Supabase PATCH when txId is non-empty',
        () async {
      const bookingUuid = '00000000-0000-0000-0000-000000000202';
      final overrides = _RecordingHttpOverrides((req) {
        return _StubHttpResponseSpec.json({
          'id': bookingUuid,
          'employer_id': '00000000-0000-0000-0000-000000000001',
          'worker_id': '00000000-0000-0000-0000-000000000010',
          'service_date': '2026-12-16',
          'start_time': '10:00:00',
          'duration_hours': 2.0,
          'total_amount': 3000.0,
          'status': 'completed',
          'payment_method': 'easypaisa',
          'payment_status': 'confirmed',
          'transaction_id': 'EP-998877',
          'address': 'Mandian, Abbottabad',
          'notes': 'Done',
          'created_at': '2026-12-16T08:00:00Z',
        });
      });

      await HttpOverrides.runZoned(() async {
        final client = SupabaseClient(
          'https://mock.supabase.co',
          'mock-anon-key',
        );
        final repo = BookingRepository(client: client);

        final updated = await repo.completeBookingPayment(
          bookingId: bookingUuid,
          paymentMethod: 'Easypaisa',
          txId: '  EP-998877  ',
        );

        expect(updated.status, equals('Completed'));
        expect(updated.paymentStatus, equals('confirmed'));
        expect(updated.transactionId, equals('EP-998877'));

        final patchReq = overrides.recorded
            .firstWhere((r) => r.uri.path.endsWith('/bookings'));
        expect(patchReq.method, equals('PATCH'));
        expect(patchReq.jsonBody?['transaction_id'], equals('EP-998877'));
        expect(patchReq.jsonBody?['status'], equals('completed'));
        expect(patchReq.jsonBody?['payment_status'], equals('confirmed'));
        expect(patchReq.jsonBody?['payment_method'], equals('easypaisa'));
      }, createHttpClient: overrides.createHttpClient);
    });

    test('omits transaction_id from Supabase PATCH when txId is empty',
        () async {
      const bookingUuid = '00000000-0000-0000-0000-000000000202';
      final overrides = _RecordingHttpOverrides((req) {
        return _StubHttpResponseSpec.json({
          'id': bookingUuid,
          'employer_id': '00000000-0000-0000-0000-000000000001',
          'worker_id': '00000000-0000-0000-0000-000000000010',
          'service_date': '2026-12-16',
          'start_time': '10:00:00',
          'duration_hours': 2.0,
          'total_amount': 3000.0,
          'status': 'completed',
          'payment_method': 'cash',
          'payment_status': 'confirmed',
          'address': 'Mandian, Abbottabad',
          'notes': '',
          'created_at': '2026-12-16T08:00:00Z',
        });
      });

      await HttpOverrides.runZoned(() async {
        final client = SupabaseClient(
          'https://mock.supabase.co',
          'mock-anon-key',
        );
        final repo = BookingRepository(client: client);

        final updated = await repo.completeBookingPayment(
          bookingId: bookingUuid,
          paymentMethod: 'Cash',
          txId: '   ',
        );

        expect(updated.status, equals('Completed'));
        final patchReq = overrides.recorded
            .firstWhere((r) => r.uri.path.endsWith('/bookings'));
        expect(patchReq.jsonBody?.containsKey('transaction_id'), isFalse);
      }, createHttpClient: overrides.createHttpClient);
    });

    test(
        'markPaymentSent and confirmPaymentReceived report Supabase errors instead of faking success',
        () async {
      const bookingUuid = '00000000-0000-0000-0000-000000000202';
      final overrides = _RecordingHttpOverrides((req) {
        return _StubHttpResponseSpec.json(
          {'message': 'Internal Server Error'},
          statusCode: 500,
        );
      });

      await HttpOverrides.runZoned(() async {
        final client = SupabaseClient(
          'https://mock.supabase.co',
          'mock-anon-key',
        );
        final repo = BookingRepository(client: client);

        await expectLater(
          repo.markPaymentSent(
            bookingId: bookingUuid,
            paymentMethod: 'JazzCash',
            receiptPath: 'https://example.com/receipt.jpg',
            transactionId: 'JC-555111',
          ),
          throwsA(isA<BookingSyncException>()),
        );

        await expectLater(
          repo.confirmPaymentReceived(
            bookingId: bookingUuid,
            txId: 'JC-555111',
            paymentMethod: 'JazzCash',
          ),
          throwsA(isA<BookingSyncException>()),
        );
      }, createHttpClient: overrides.createHttpClient);
    });
  });

  group('BookingRepository.updateBookingStatus error handling', () {
    test('throws BookingSyncException on Supabase error instead of inventing a booking',
        () async {
      final overrides = _RecordingHttpOverrides((req) {
        return _StubHttpResponseSpec.json(
          {'message': 'Internal Server Error'},
          statusCode: 500,
        );
      });

      await HttpOverrides.runZoned(() async {
        final client = SupabaseClient('https://mock.supabase.co', 'mock-anon-key');
        final repo = BookingRepository(client: client);
        await expectLater(
          repo.updateBookingStatus('00000000-0000-0000-0000-000000000202', 'Accepted'),
          throwsA(isA<BookingSyncException>()),
        );
      }, createHttpClient: overrides.createHttpClient);
    });
  });

  group('DisputeRepository.resolveDispute admin_id parity', () {
    test('sends trimmed admin_id String aligning with TEXT column', () async {
      const disputeUuid = '00000000-0000-0000-0000-000000000301';
      final overrides = _RecordingHttpOverrides((req) {
        return _StubHttpResponseSpec.json({
          'id': disputeUuid,
          'booking_id': '00000000-0000-0000-0000-000000000201',
          'complainant_id': '00000000-0000-0000-0000-000000000001',
          'respondent_id': '00000000-0000-0000-0000-000000000012',
          'category': 'Payment Discrepancy',
          'description': 'Test dispute',
          'status': 'resolved_refund',
          'admin_id': 'admin-uuid-1234',
          'resolution_notes': 'Refunded',
          'created_at': '2026-12-16T08:00:00Z',
          'updated_at': '2026-12-16T09:00:00Z',
        });
      });

      await HttpOverrides.runZoned(() async {
        final client = SupabaseClient(
          'https://mock.supabase.co',
          'mock-anon-key',
        );
        final repo = DisputeRepository(client: client);

        final resolved = await repo.resolveDispute(
          disputeId: disputeUuid,
          resolutionStatus: 'resolved_refund',
          resolutionNotes: 'Refunded',
          adminId: '  admin-uuid-1234  ',
        );

        expect(resolved.adminId, equals('admin-uuid-1234'));
        final patchReq = overrides.recorded
            .firstWhere((r) => r.uri.path.endsWith('/disputes'));
        expect(patchReq.jsonBody?['admin_id'], equals('admin-uuid-1234'));
        expect(patchReq.jsonBody?['admin_id'], isA<String>());
      }, createHttpClient: overrides.createHttpClient);
    });
  });

  group('DisputesDesk evidence dialog rendering', () {
    testWidgets('renders placeholder icon card for mock filename without throwing',
        (tester) async {
      final dispute = Dispute(
        id: '00000000-0000-0000-0000-000000000301',
        bookingId: '00000000-0000-0000-0000-000000000201',
        complainantId: '00000000-0000-0000-0000-000000000001',
        respondentId: '00000000-0000-0000-0000-000000000012',
        category: 'Payment Discrepancy',
        description: 'Mock evidence check',
        evidencePath: 'evidence_dispute_301.jpg',
        status: 'open',
        createdAt: DateTime.now(),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: DisputesDesk(
              disputes: [dispute],
              isWide: false,
              onAdjudicateDispute: (_, __, ___) async {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text(LocalizationService.tr('viewEvidence')));
      await tester.pumpAndSettle();

      expect(find.text('evidence_dispute_301.jpg'), findsOneWidget);
      expect(find.byIcon(Icons.receipt_long_rounded), findsOneWidget);
      expect(find.byType(Image), findsNothing);
    });

    testWidgets(
        'renders Image.network for https URL and falls back gracefully on error without throwing',
        (tester) async {
      const evidenceUrl =
          'https://mock.supabase.co/storage/v1/object/public/disputes/proof.png';
      final dispute = Dispute(
        id: '00000000-0000-0000-0000-000000000302',
        bookingId: '00000000-0000-0000-0000-000000000202',
        complainantId: '00000000-0000-0000-0000-000000000001',
        respondentId: '00000000-0000-0000-0000-000000000010',
        category: 'Service Quality',
        description: 'URL evidence check',
        evidencePath: evidenceUrl,
        status: 'open',
        createdAt: DateTime.now(),
      );

      final overrides = _RecordingHttpOverrides((req) {
        return _StubHttpResponseSpec(
          statusCode: 200,
          bodyBytes: _transparentPng1x1,
          contentType: 'image/png',
        );
      });
      painting.debugNetworkImageHttpClientProvider =
          () => overrides.createHttpClient(null);
      try {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: DisputesDesk(
                disputes: [dispute],
                isWide: true,
                onAdjudicateDispute: (_, __, ___) async {},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text(LocalizationService.tr('viewEvidence')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        final imageFinder = find.byType(Image);
        expect(imageFinder, findsOneWidget);
        final imageWidget = tester.widget<Image>(imageFinder);
        expect(imageWidget.image, isA<NetworkImage>());
        expect((imageWidget.image as NetworkImage).url, equals(evidenceUrl));
      } finally {
        painting.debugNetworkImageHttpClientProvider = null;
      }
    });

    testWidgets(
        'falls back gracefully via errorBuilder when network URL fails to load',
        (tester) async {
      const brokenUrl =
          'https://mock.supabase.co/storage/v1/object/public/disputes/missing.png';
      final dispute = Dispute(
        id: '00000000-0000-0000-0000-000000000304',
        bookingId: '00000000-0000-0000-0000-000000000204',
        complainantId: '00000000-0000-0000-0000-000000000001',
        respondentId: '00000000-0000-0000-0000-000000000010',
        category: 'Service Quality',
        description: 'Broken URL fallback check',
        evidencePath: brokenUrl,
        status: 'open',
        createdAt: DateTime.now(),
      );

      final overrides = _RecordingHttpOverrides((req) {
        return _StubHttpResponseSpec(
          statusCode: 404,
          bodyBytes: utf8.encode('Not Found'),
          contentType: 'text/plain',
        );
      });
      painting.debugNetworkImageHttpClientProvider =
          () => overrides.createHttpClient(null);
      try {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: DisputesDesk(
                disputes: [dispute],
                isWide: false,
                onAdjudicateDispute: (_, __, ___) async {},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text(LocalizationService.tr('viewEvidence')));
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pumpAndSettle();

        expect(find.byIcon(Icons.receipt_long_rounded), findsOneWidget);
        expect(find.text(brokenUrl), findsOneWidget);
      } finally {
        painting.debugNetworkImageHttpClientProvider = null;
      }
    });

    testWidgets('renders Image.file when local evidence file exists on disk',
        (tester) async {
      final tempDir = Directory.systemTemp.createTempSync('homeease_disp_test');
      addTearDown(() {
        if (tempDir.existsSync()) {
          tempDir.deleteSync(recursive: true);
        }
      });
      final localFile = File('${tempDir.path}/proof.png');
      localFile.writeAsBytesSync(_transparentPng1x1);

      final dispute = Dispute(
        id: '00000000-0000-0000-0000-000000000303',
        bookingId: '00000000-0000-0000-0000-000000000203',
        complainantId: '00000000-0000-0000-0000-000000000001',
        respondentId: '00000000-0000-0000-0000-000000000010',
        category: 'Damage Claim',
        description: 'Local file evidence check',
        evidencePath: localFile.path,
        status: 'open',
        createdAt: DateTime.now(),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: DisputesDesk(
              disputes: [dispute],
              isWide: false,
              onAdjudicateDispute: (_, __, ___) async {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text(LocalizationService.tr('viewEvidence')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      final imageFinder = find.byType(Image);
      expect(imageFinder, findsOneWidget);
      final imageWidget = tester.widget<Image>(imageFinder);
      expect(imageWidget.image, isA<FileImage>());
    });
  });
}
