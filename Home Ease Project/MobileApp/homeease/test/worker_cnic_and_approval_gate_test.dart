import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homeease/models/worker_profile.dart';
import 'package:homeease/screens/sign_up_screen.dart';
import 'package:homeease/screens/worker_verification_gate_screen.dart';
import 'package:homeease/services/localization_service.dart';
import 'package:homeease/services/worker_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _FakeRouteResponse {
  final int statusCode;
  final String body;
  const _FakeRouteResponse(this.statusCode, this.body);
}

class _FakeHttpHeaders implements HttpHeaders {
  final Map<String, List<String>> _headers = {};

  @override
  void add(String name, Object value, {bool preserveHeaderCase = false}) {
    _headers.putIfAbsent(name.toLowerCase(), () => []).add(value.toString());
  }

  @override
  void set(String name, Object value, {bool preserveHeaderCase = false}) {
    _headers[name.toLowerCase()] = [value.toString()];
  }

  @override
  List<String>? operator [](String name) => _headers[name.toLowerCase()];

  @override
  String? value(String name) => _headers[name.toLowerCase()]?.first;

  @override
  ContentType? get contentType => ContentType.json;

  @override
  set contentType(ContentType? value) {}

  @override
  void forEach(void Function(String name, List<String> values) action) {
    _headers.forEach(action);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _FakeHttpClientResponse extends Stream<List<int>>
    implements HttpClientResponse {
  final int _statusCode;
  final List<int> _bytes;
  final _headers = _FakeHttpHeaders();

  _FakeHttpClientResponse(this._statusCode, String body)
      : _bytes = utf8.encode(body);

  @override
  int get statusCode => _statusCode;

  @override
  String get reasonPhrase => 'OK';

  @override
  bool get isRedirect => false;

  @override
  List<RedirectInfo> get redirects => const [];

  @override
  bool get persistentConnection => true;

  @override
  HttpClientResponseCompressionState get compressionState =>
      HttpClientResponseCompressionState.notCompressed;

  @override
  int get contentLength => _bytes.length;

  @override
  HttpHeaders get headers => _headers;

  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int> event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) {
    return Stream<List<int>>.fromIterable([_bytes]).listen(
      onData,
      onError: onError,
      onDone: onDone,
      cancelOnError: cancelOnError,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _FakeHttpClientRequest implements HttpClientRequest {
  @override
  final Uri uri;
  @override
  final String method;
  final _FakeRouteResponse Function(String method, Uri uri) _handler;
  final _headers = _FakeHttpHeaders();

  _FakeHttpClientRequest(this.method, this.uri, this._handler);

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
  void add(List<int> data) {}

  @override
  Future<void> addStream(Stream<List<int>> stream) async {
    await stream.drain<void>();
  }

  @override
  Future<HttpClientResponse> close() async {
    final res = _handler(method, uri);
    return _FakeHttpClientResponse(res.statusCode, res.body);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeHttpClient implements HttpClient {
  final _FakeRouteResponse Function(String method, Uri uri) _handler;
  _FakeHttpClient(this._handler);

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
    return _FakeHttpClientRequest(method, url, _handler);
  }

  @override
  Future<HttpClientRequest> getUrl(Uri url) => openUrl('GET', url);

  @override
  Future<HttpClientRequest> postUrl(Uri url) => openUrl('POST', url);

  @override
  Future<HttpClientRequest> patchUrl(Uri url) => openUrl('PATCH', url);

  @override
  void close({bool force = false}) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  setUp(() {
    LocalizationService.setLanguage('en');
    WorkerRepository.resetInstance();
  });

  group('Worker CNIC & Approval Gate', () {
    test('WorkerProfile serializes and deserializes cnicDocUrl', () {
      final profile = WorkerProfile.fromMap({
        'id': '00000000-0000-0000-0000-000000000055',
        'cnic': '13101-1234567-1',
        'cnic_doc_url': 'https://example.supabase.co/storage/v1/object/public/verification-docs/cnic.jpg',
        'verified': false,
        'verification_status': 'PendingVerification',
        'locality': 'Mandian',
        'profiles': {
          'full_name': 'Nadia Bibi',
        },
      });

      expect(profile.cnic, equals('13101-1234567-1'));
      expect(
        profile.cnicDocUrl,
        equals('https://example.supabase.co/storage/v1/object/public/verification-docs/cnic.jpg'),
      );
      expect(profile.toMap()['cnic_doc_url'], equals(profile.cnicDocUrl));
    });

    test('WorkerRepository.fetchWorkerVerificationStatus reads live Supabase status', () async {
      const workerUuid = '00000000-0000-0000-0000-000000000088';

      await HttpOverrides.runZoned(() async {
        final fakeClient = SupabaseClient(
          'https://test.supabase.co',
          'test-anon-key',
          authOptions: const AuthClientOptions(autoRefreshToken: false),
        );
        final repo = WorkerRepository(client: fakeClient);

        final status = await repo.fetchWorkerVerificationStatus(workerUuid);
        expect(status, equals('Verified'));

        await fakeClient.dispose();
      }, createHttpClient: (_) {
        return _FakeHttpClient((method, uri) {
          if (uri.path.contains('/rest/v1/worker_profiles')) {
            return _FakeRouteResponse(
              200,
              jsonEncode({
                'verified': true,
                'verification_status': 'Verified',
              }),
            );
          }
          return const _FakeRouteResponse(200, '{}');
        });
      });
    });

    testWidgets('WorkerVerificationGateScreen shows pending and rejected states', (tester) async {
      bool refreshed = false;
      bool loggedOut = false;

      await tester.pumpWidget(
        MaterialApp(
          home: WorkerVerificationGateScreen(
            verificationStatus: 'PendingVerification',
            workerName: 'Nadia Bibi',
            cnic: '13101-1234567-1',
            onRefreshStatus: () async {
              refreshed = true;
            },
            onLogout: () {
              loggedOut = true;
            },
          ),
        ),
      );

      expect(find.text('Waiting for Admin Approval'), findsOneWidget);
      expect(find.text('CNIC: 13101-1234567-1'), findsOneWidget);

      await tester.ensureVisible(find.text('Check Approval Status'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Check Approval Status'));
      await tester.pumpAndSettle();
      expect(refreshed, isTrue);

      await tester.ensureVisible(find.text('Sign Out'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sign Out'));
      await tester.pump();
      expect(loggedOut, isTrue);

      await tester.pumpWidget(
        MaterialApp(
          home: WorkerVerificationGateScreen(
            verificationStatus: 'Rejected',
            workerName: 'Nadia Bibi',
            onRefreshStatus: () async {},
            onLogout: () {},
          ),
        ),
      );

      expect(find.text('Verification Rejected'), findsOneWidget);
      expect(find.text('Status: Rejected'), findsOneWidget);
    });

    testWidgets('SignUpScreen renders NADRA CNIC Number field for Worker role', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: SignUpScreen(
            initialRole: 'Worker',
            onCreateAccount: (_, __) {},
            onBack: () {},
            onSignIn: () {},
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Worker sign-up is two steps: account first, then work details (CNIC).
      expect(find.text('NADRA CNIC Number'), findsNothing);
      expect(find.text('Step 1 of 2'), findsOneWidget);

      // Next with empty fields keeps the worker on step 1.
      await tester.ensureVisible(find.text('Next: Work details'));
      await tester.tap(find.text('Next: Work details'));
      await tester.pumpAndSettle();
      expect(find.text('Please fill in all basic account details.'), findsOneWidget);
      expect(find.text('NADRA CNIC Number'), findsNothing);

      final fields = find.byType(TextField);
      await tester.enterText(fields.at(0), 'Nadia Bibi');
      await tester.enterText(fields.at(1), 'nadia@example.com');
      await tester.enterText(fields.at(2), '+92 300 1234567');
      await tester.enterText(fields.at(3), 'secret123');
      await tester.ensureVisible(find.text('Next: Work details'));
      await tester.tap(find.text('Next: Work details'));
      await tester.pumpAndSettle();

      expect(find.text('Step 2 of 2'), findsOneWidget);
      expect(find.text('NADRA CNIC Number'), findsOneWidget);
      expect(find.text('CNIC / ID Document Verification'), findsOneWidget);
      expect(find.text('Register as Worker'), findsOneWidget);
    });
  });
}
