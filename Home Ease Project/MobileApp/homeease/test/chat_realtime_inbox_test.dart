import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homeease/models/worker_profile.dart';
import 'package:homeease/screens/bookings_history_screen.dart';
import 'package:homeease/screens/messages_inbox_screen.dart';
import 'package:homeease/screens/service_agreement_screen.dart';
import 'package:homeease/screens/worker_dashboard_screen.dart';
import 'package:homeease/services/chat_repository.dart';
import 'package:homeease/services/localization_service.dart';
import 'package:homeease/widgets/app_scaffold.dart';
import 'package:homeease/widgets/in_app_chat_sheet.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:homeease/theme/home_ease_icons.dart';

class _CapturedHttpRequest {
  final String method;
  final Uri uri;
  final String body;

  _CapturedHttpRequest({
    required this.method,
    required this.uri,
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
  HttpClient createHttpClient(SecurityContext? context) =>
      _RecordingHttpClient(responder, recorded);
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
  Future<HttpClientRequest> openUrl(String method, Uri url) async =>
      _RecordingHttpClientRequest(method, url, responder, recorded);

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
      this.method, this.uri, this.responder, this.recorded);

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
    if (object != null) _buffer.addAll(encoding.encode(object.toString()));
  }

  @override
  Future<HttpClientResponse> close() async {
    final captured = _CapturedHttpRequest(
      method: method,
      uri: uri,
      body: utf8.decode(_buffer, allowMalformed: true),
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
  void set(String name, Object value, {bool preserveHeaderCase = false}) =>
      _values[name.toLowerCase()] = value.toString();
  @override
  void add(String name, Object value, {bool preserveHeaderCase = false}) =>
      _values[name.toLowerCase()] = value.toString();
  @override
  String? value(String name) => _values[name.toLowerCase()];
  @override
  void removeAll(String name) => _values.remove(name.toLowerCase());
  @override
  void forEach(void Function(String name, List<String> values) action) =>
      _values.forEach((k, v) => action(k, [v]));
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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const householdUuid = '06f17911-ae22-4cdb-8096-3f9750bc518d';
  const workerUuid = '11b8f542-2d72-4668-b067-92d3580cefc7';

  final sampleWorker = WorkerProfile(
    id: workerUuid,
    name: 'Hasir Painter',
    role: 'Painter',
    rating: 4.9,
    rate: 'PKR 700/hr',
    experience: '5 Years',
    availability: 'Available',
    location: 'Jinnahabad, Abbottabad',
    description: 'Experienced painter',
    highlight: 'Verified',
    phone: '+923001112233',
  );

  final sampleBooking = Booking(
    id: '3ba816d6-6193-4485-9c07-f2fca196ce7f',
    householdId: householdUuid,
    workerId: workerUuid,
    serviceCategoryId: 'Painter',
    bookingDate: DateTime(2026, 12, 18),
    startTime: const TimeOfDay(hour: 10, minute: 0),
    endTime: const TimeOfDay(hour: 12, minute: 0),
    address: 'Mandian, Abbottabad',
    notes: 'Living room painting',
    agreedAmount: 2400,
    status: 'Accepted',
    createdAt: DateTime(2026, 12, 18),
  );

  setUp(() {
    LocalizationService.setLanguage('en');
    ChatRepository.resetInstance();
  });

  tearDown(() {
    ChatRepository.resetInstance();
  });

  group('ChatRepository canonical threading, attachments & inbox sync', () {
    test('buildConversationId produces identical sorted key from both Household and Worker sides', () {
      final fromHousehold = ChatRepository.buildConversationId(
        currentUserId: householdUuid,
        recipientId: workerUuid,
      );
      final fromWorker = ChatRepository.buildConversationId(
        currentUserId: workerUuid,
        recipientId: householdUuid,
      );
      expect(fromHousehold, equals(fromWorker));
      expect(fromHousehold, equals('conv_${householdUuid}_$workerUuid'));

      // Legacy ID normalization parity
      final legacyFromH = ChatRepository.buildConversationId(
        currentUserId: 'h_1',
        recipientId: 'worker_1',
      );
      final uuidFromW = ChatRepository.buildConversationId(
        currentUserId: '00000000-0000-0000-0000-000000000010',
        recipientId: '00000000-0000-0000-0000-000000000001',
      );
      expect(legacyFromH, equals(uuidFromW));
    });

    test('sendMessage, fetchInboxThreads, and markConversationRead hit Supabase with attachment_url & is_read', () async {
      final convId = ChatRepository.buildConversationId(
        currentUserId: householdUuid,
        recipientId: workerUuid,
      );
      final overrides = _RecordingHttpOverrides((req) {
        if (req.uri.path.endsWith('/chat_messages') && req.method == 'POST') {
          return _StubHttpResponseSpec.json({
            'id': 'msg-db-1',
            'conversation_id': convId,
            'sender_id': householdUuid,
            'sender_name': 'Fatima Ali',
            'sender_role': 'household',
            'recipient_id': workerUuid,
            'message': 'Check this wall',
            'attachment_url': 'https://mock.supabase.co/storage/v1/object/public/chat-attachments/wall.jpg',
            'is_read': false,
            'created_at': '2026-12-18T11:45:00Z',
          });
        }
        if (req.uri.path.endsWith('/chat_messages') && req.method == 'GET') {
          return _StubHttpResponseSpec.json([
            {
              'id': 'msg-db-2',
              'conversation_id': convId,
              'sender_id': householdUuid,
              'sender_name': 'Fatima Ali',
              'sender_role': 'household',
              'recipient_id': workerUuid,
              'message': 'When can you come?',
              'attachment_url': 'https://mock.supabase.co/storage/v1/object/public/chat-attachments/wall.jpg',
              'is_read': false,
              'created_at': '2026-12-18T11:46:00Z',
            }
          ]);
        }
        if (req.uri.path.endsWith('/profiles') && req.method == 'GET') {
          return _StubHttpResponseSpec.json([
            {
              'id': householdUuid,
              'full_name': 'Fatima Ali',
              'role': 'household',
              'phone': '+923009876543',
            }
          ]);
        }
        if (req.uri.path.endsWith('/chat_messages') && req.method == 'PATCH') {
          return _StubHttpResponseSpec.json([]);
        }
        return _StubHttpResponseSpec.json([]);
      });

      await HttpOverrides.runZoned(() async {
        final client = SupabaseClient('https://mock.supabase.co', 'mock-anon');
        final repo = ChatRepository(client: client);

        repo.sendMessage(
          conversationId: convId,
          text: 'Check this wall',
          senderId: householdUuid,
          senderName: 'Fatima Ali',
          senderRole: 'household',
          recipientId: workerUuid,
          attachmentUrl: 'https://mock.supabase.co/storage/v1/object/public/chat-attachments/wall.jpg',
        );
        await Future<void>.delayed(const Duration(milliseconds: 50));

        final postReq = overrides.recorded.firstWhere(
            (r) => r.uri.path.endsWith('/chat_messages') && r.method == 'POST');
        expect(postReq.jsonBody?['sender_name'], equals('Fatima Ali'));
        expect(postReq.jsonBody?['sender_role'], equals('household'));
        expect(postReq.jsonBody?['attachment_url'],
            contains('/chat-attachments/wall.jpg'));
        expect(postReq.jsonBody?['is_read'], isFalse);

        final threads = await repo.fetchInboxThreads(workerUuid);
        expect(threads.length, equals(1));
        expect(threads.first.counterpartyName, equals('Fatima Ali'));
        expect(threads.first.counterpartyRole, equals('Household'));
        expect(threads.first.counterpartyPhone, equals('+923009876543'));
        expect(threads.first.unreadCount, equals(1));
        expect(threads.first.hasAttachment, isTrue);
        expect(repo.unreadTotal, equals(1));

        await repo.markConversationRead(convId, workerUuid);
        expect(repo.unreadTotal, equals(0));
        final patchReq = overrides.recorded.firstWhere(
            (r) => r.uri.path.endsWith('/chat_messages') && r.method == 'PATCH');
        expect(patchReq.jsonBody?['is_read'], isTrue);
      }, createHttpClient: overrides.createHttpClient);
    });
  });

  group('Chat UI, Inbox & Entry Points', () {
    testWidgets('InAppChatSheet renders photo attach button >= 48dp and renders photo bubble', (tester) async {
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final tempDir = Directory.systemTemp.createTempSync('homeease_chat_img');
      addTearDown(() {
        if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
      });
      final imgFile = File('${tempDir.path}/sample.png')
        ..writeAsBytesSync(const [
          0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D,
          0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
          0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4, 0x89, 0x00, 0x00, 0x00,
          0x0A, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
          0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00, 0x00, 0x00, 0x00, 0x49,
          0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82,
        ]);

      ChatRepository.instance.sendMessage(
        conversationId: 'conv_$workerUuid',
        text: 'Damage photo',
        attachmentUrl: imgFile.path,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: InAppChatSheet(
              conversationId: 'conv_$workerUuid',
              recipientId: workerUuid,
              recipientName: 'Hasir Painter',
              recipientRole: 'Painter',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final attachBtn = find.byKey(const Key('chat_attach_photo_button'));
      expect(attachBtn, findsOneWidget);
      final size = tester.getSize(attachBtn);
      expect(size.width, greaterThanOrEqualTo(48.0));
      expect(size.height, greaterThanOrEqualTo(48.0));
      expect(find.byType(Image), findsOneWidget);
      expect(find.text('Damage photo'), findsOneWidget);
    });

    testWidgets('MessagesInboxScreen renders threads and opens InAppChatSheet on tap', (tester) async {
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      ChatRepository.instance.initConversation(
        conversationId: 'conv_test_inbox',
        recipientName: 'Fatima Ali',
        serviceContext: 'Painter',
      );
      // Mark the seeded greeting unread so inbox shows unread pill
      final existing = ChatRepository.instance.getMessages('conv_test_inbox');
      expect(existing, isNotEmpty);
      ChatRepository.instance.sendMessage(
        conversationId: 'conv_test_inbox',
        text: 'Can you paint tomorrow?',
        isMe: false,
        senderName: 'Fatima Ali',
      );

      await tester.pumpWidget(
        const MaterialApp(
          home: MessagesInboxScreen(roleBadge: 'Worker'),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Messages'), findsOneWidget);
      expect(find.text('Fatima Ali'), findsOneWidget);
      expect(find.text('Can you paint tomorrow?'), findsOneWidget);

      await tester.tap(find.text('Fatima Ali'));
      await tester.pumpAndSettle();

      expect(find.byType(InAppChatSheet), findsOneWidget);
    });

    testWidgets('BookingsHistoryScreen in Worker view targets householdId instead of workerId', (tester) async {
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        MaterialApp(
          home: BookingsHistoryScreen(
            bookings: [sampleBooking],
            workers: [sampleWorker],
            roleBadge: 'Worker',
            onSelectBooking: (_) {},
            onRateBooking: (_) {},
            onRaiseDispute: (_) {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(OutlinedButton, 'Chat'));
      await tester.pumpAndSettle();

      final sheet = tester.widget<InAppChatSheet>(find.byType(InAppChatSheet));
      expect(sheet.recipientId, equals(householdUuid));
      expect(sheet.recipientRole, equals('Household'));
    });

    testWidgets('ServiceAgreementScreen & WorkerDashboardScreen render Direct Chat buttons >= 48dp', (tester) async {
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        MaterialApp(
          home: ServiceAgreementScreen(
            booking: sampleBooking,
            worker: sampleWorker,
            isWorker: true,
            onBack: () {},
            onSubmitReceipt: (_, __) {},
            onConfirmPayment: () {},
            onRaiseDispute: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      final agreeChatBtn = find.byKey(const Key('agreement_chat_button'));
      expect(agreeChatBtn, findsOneWidget);
      expect(tester.getSize(agreeChatBtn).height, greaterThanOrEqualTo(48.0));

      await tester.pumpWidget(
        MaterialApp(
          home: WorkerDashboardScreen(
            bookings: [sampleBooking],
            verificationStatus: 'Verified',
            workerName: 'Hasir',
            onAcceptBooking: (_) {},
            onRejectBooking: (_) {},
            onManageAvailability: () {},
            onOpenNotifications: () {},
            unreadNotificationsCount: 0,
            onSelectBooking: (_) {},
            onLogout: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      final dashChatBtn = find.byKey(const Key('worker_dashboard_chat_button'));
      expect(dashChatBtn, findsOneWidget);
      expect(tester.getSize(dashChatBtn).height, greaterThanOrEqualTo(48.0));
    });

    testWidgets('HomeEaseBottomNav renders Messages tab and unread badge without overflow on 360px width', (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            bottomNavigationBar: HomeEaseBottomNav(
              currentIndex: 0,
              onTap: (_) {},
              isWorker: true,
              unreadChatCount: 3,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('3'), findsOneWidget);
      expect(find.byIcon(HomeEaseIcons.chatBubble), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
