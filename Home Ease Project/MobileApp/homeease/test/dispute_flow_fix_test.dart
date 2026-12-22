import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homeease/models/worker_profile.dart';
import 'package:homeease/screens/admin/disputes_desk.dart';
import 'package:homeease/screens/bookings_history_screen.dart';
import 'package:homeease/screens/dispute_report_screen.dart';
import 'package:homeease/screens/service_agreement_screen.dart';
import 'package:homeease/services/booking_repository.dart';
import 'package:homeease/services/dispute_repository.dart';
import 'package:homeease/services/hardware_interoperability.dart';
import 'package:homeease/services/localization_service.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _CapturedHttpRequest {
  final String method;
  final Uri uri;
  final Map<String, String> headers;
  final List<int> bodyBytes;

  _CapturedHttpRequest({
    required this.method,
    required this.uri,
    required this.headers,
    required this.bodyBytes,
  });
}

class _StubHttpResponseSpec {
  final int statusCode;
  final List<int> bodyBytes;
  final String contentType;

  _StubHttpResponseSpec({
    this.statusCode = 200,
    required this.bodyBytes,
  }) : contentType = 'application/json; charset=utf-8';

  factory _StubHttpResponseSpec.json(Object? data, {int statusCode = 200}) {
    return _StubHttpResponseSpec(
      statusCode: statusCode,
      bodyBytes: utf8.encode(jsonEncode(data)),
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
  void add(List<int> data) => _buffer.addAll(data);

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
      bodyBytes: List<int>.from(_buffer),
    );
    recorded.add(captured);
    return _RecordingHttpClientResponse(responder(captured));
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
  void removeAll(String name) => _values.remove(name.toLowerCase());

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

class _MockImagePickerPlatform extends Fake
    with MockPlatformInterfaceMixin
    implements ImagePickerPlatform {
  XFile? pickedFile;

  @override
  Future<XFile?> getImageFromSource({
    required ImageSource source,
    ImagePickerOptions? options,
  }) async {
    return pickedFile;
  }
}

const List<int> _png1x1 = <int>[
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D,
  0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
  0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4, 0x89, 0x00, 0x00, 0x00,
  0x0A, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
  0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00, 0x00, 0x00, 0x00, 0x49,
  0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82,
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final sampleWorker = WorkerProfile(
    id: '00000000-0000-0000-0000-000000000010',
    name: 'Rabia Bibi',
    role: 'Cleaner',
    rating: 4.8,
    rate: 'PKR 500/hr',
    experience: '4 Years',
    availability: 'Available',
    location: 'Mandian, Abbottabad',
    description: 'Reliable cleaner',
    highlight: 'Verified',
  );

  final sampleBooking = Booking(
    id: '00000000-0000-0000-0000-000000000201',
    householdId: '00000000-0000-0000-0000-000000000001',
    workerId: '00000000-0000-0000-0000-000000000010',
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

  setUp(() {
    LocalizationService.setLanguage('en');
    BookingRepository().reset();
    DisputeRepository.resetInstance();
  });

  group('HardwareInteroperability.uploadPhotoToStorage MIME & extension fix', () {
    test('appends .png and sets image/png contentType for extensionless blob URL', () async {
      final overrides = _RecordingHttpOverrides((req) {
        return _StubHttpResponseSpec.json({'Key': 'disputes/test.png'});
      });

      await HttpOverrides.runZoned(() async {
        const userId = '00000000-0000-0000-0000-000000000101';
        final client = SupabaseClient('https://mock.supabase.co', 'mock-anon');
        addTearDown(client.dispose);
        await client.auth.recoverSession(jsonEncode({
          'access_token': 'mock-test-session',
          'token_type': 'bearer',
          'user': {'id': userId},
        }));
        final reference = await HardwareInteroperability.uploadPhotoToStorage(
          filePath: 'blob:http://localhost:3000/3ed8c2dc-131f-4710-8d59-e471fa887497',
          bucket: 'disputes',
          bytes: Uint8List.fromList(_png1x1),
          strictRemote: true,
          customClient: client,
        );

        expect(reference, startsWith('disputes/$userId/'));
        expect(reference, endsWith('.png'));

        final uploadReq = overrides.recorded.first;
        expect(uploadReq.uri.path, '/storage/v1/object/$reference');
        final multipartBody = utf8.decode(uploadReq.bodyBytes, allowMalformed: true);
        expect(multipartBody.toLowerCase(), contains('image/png'));
      }, createHttpClient: overrides.createHttpClient);
    });
  });

  group('Dispute buttons across BookingsHistoryScreen & ServiceAgreementScreen', () {
    testWidgets('BookingsHistoryScreen shows Dispute button for Accepted & Completed bookings', (tester) async {
      tester.view.physicalSize = const Size(800, 1800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      Booking? disputedBooking;
      final completedBooking = sampleBooking.copyWith(
        id: '00000000-0000-0000-0000-000000000202',
        status: 'Completed',
      );

      await tester.pumpWidget(
        MaterialApp(
          home: BookingsHistoryScreen(
            bookings: [sampleBooking, completedBooking],
            workers: [sampleWorker],
            roleBadge: 'Household',
            onSelectBooking: (_) {},
            onRateBooking: (_) {},
            onRaiseDispute: (b) => disputedBooking = b,
          ),
        ),
      );
      await tester.pumpAndSettle();

      final disputeButtons = find.widgetWithText(OutlinedButton, 'Dispute');
      expect(disputeButtons, findsNWidgets(2));

      await tester.tap(disputeButtons.first);
      await tester.pumpAndSettle();
      expect(disputedBooking?.id, equals(sampleBooking.id));
    });

    testWidgets('ServiceAgreementScreen exposes Report Dispute for Household (Accepted & Completed) and Worker (Completed)', (tester) async {
      tester.view.physicalSize = const Size(800, 1800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      int raiseCount = 0;

      // Household on Accepted booking
      await tester.pumpWidget(
        MaterialApp(
          home: ServiceAgreementScreen(
            booking: sampleBooking,
            worker: sampleWorker,
            isWorker: false,
            onBack: () {},
            onSubmitReceipt: (_, __) {},
            onConfirmPayment: () {},
            onRaiseDispute: () => raiseCount++,
          ),
        ),
      );
      await tester.pumpAndSettle();

      final householdBtn = find.byKey(const Key('household_report_dispute_button'));
      expect(householdBtn, findsOneWidget);
      await tester.ensureVisible(householdBtn);
      await tester.tap(householdBtn);
      await tester.pumpAndSettle();
      expect(raiseCount, equals(1));

      // Worker on Completed booking
      await tester.pumpWidget(
        MaterialApp(
          home: ServiceAgreementScreen(
            booking: sampleBooking.copyWith(status: 'Completed'),
            worker: sampleWorker,
            isWorker: true,
            onBack: () {},
            onSubmitReceipt: (_, __) {},
            onConfirmPayment: () {},
            onRaiseDispute: () => raiseCount++,
          ),
        ),
      );
      await tester.pumpAndSettle();

      final workerCompletedBtn = find.byKey(const Key('worker_completed_dispute_button'));
      expect(workerCompletedBtn, findsOneWidget);
      await tester.ensureVisible(workerCompletedBtn);
      await tester.tap(workerCompletedBtn);
      await tester.pumpAndSettle();
      expect(raiseCount, equals(2));
    });

    testWidgets('ServiceAgreementScreen uses onPaymentDisputeSubmitted instead of re-opening DisputeReportScreen', (tester) async {
      tester.view.physicalSize = const Size(800, 1800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      bool openedDisputeForm = false;
      bool handledPaymentDispute = false;

      await tester.pumpWidget(
        MaterialApp(
          home: ServiceAgreementScreen(
            booking: sampleBooking.copyWith(paymentStatus: 'payment_sent'),
            worker: sampleWorker,
            isWorker: true,
            onBack: () {},
            onSubmitReceipt: (_, __) {},
            onConfirmPayment: () {},
            onRaiseDispute: () => openedDisputeForm = true,
            onPaymentDisputeSubmitted: () => handledPaymentDispute = true,
          ),
        ),
      );
      await tester.pumpAndSettle();

      final notReceivedBtn = find.byKey(const Key('worker_payment_not_received_button'));
      await tester.ensureVisible(notReceivedBtn);
      await tester.tap(notReceivedBtn);
      await tester.pumpAndSettle();

      expect(handledPaymentDispute, isTrue);
      expect(openedDisputeForm, isFalse);
    });
  });

  group('DisputeReportScreen camera/gallery upload failure handling & Admin DisputesDesk', () {
    testWidgets('DisputeReportScreen renders instant memory preview when picking photo', (tester) async {
      tester.view.physicalSize = const Size(800, 1800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final mockPicker = _MockImagePickerPlatform();
      final tempDir = Directory.systemTemp.createTempSync('homeease_disp_pick');
      addTearDown(() {
        if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
      });
      final imgFile = File('${tempDir.path}/camera_proof.png')..writeAsBytesSync(_png1x1);
      mockPicker.pickedFile = XFile(imgFile.path);
      ImagePickerPlatform.instance = mockPicker;

      await tester.pumpWidget(
        MaterialApp(
          home: DisputeReportScreen(
            booking: sampleBooking,
            onBack: () {},
            onSubmit: (_, __, ___) {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Tap to take photo or attach from gallery'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Take Photo (Camera)'));
      await tester.pumpAndSettle();

      expect(find.text('Evidence Attached'), findsOneWidget);
      expect(find.byType(Image), findsOneWidget);
    });

    testWidgets('DisputesDesk shows Photo Evidence Attached badge and resolved party names', (tester) async {
      final dispute = Dispute(
        id: '00000000-0000-0000-0000-000000000399',
        bookingId: sampleBooking.id,
        complainantId: '06f17911-ae22-4cdb-8096-3f9750bc518d',
        respondentId: '11b8f542-2d72-4668-b067-92d3580cefc7',
        category: 'Property Damage / Urgent Safety',
        description: 'Broken vase during service',
        evidencePath: 'https://mock.supabase.co/storage/v1/object/public/disputes/proof.png',
        status: 'open',
        createdAt: DateTime(2026, 12, 18),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: DisputesDesk(
              disputes: [dispute],
              isWide: true,
              userNamesById: const {
                '06f17911-ae22-4cdb-8096-3f9750bc518d': 'fatima ali',
                '11b8f542-2d72-4668-b067-92d3580cefc7': 'hasir',
              },
              onAdjudicateDispute: (_, __, ___) async {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Photo Evidence Attached'), findsOneWidget);
      expect(find.textContaining('fatima ali'), findsOneWidget);
      expect(find.textContaining('hasir'), findsOneWidget);
    });
  });
}
