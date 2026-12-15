import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:cookie_jar/cookie_jar.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zaki_workspace/src/config/app_config.dart';
import 'package:zaki_workspace/src/i18n/i18n.dart';
import 'package:zaki_workspace/src/net/api_result.dart';
import 'package:zaki_workspace/src/net/http_workspace_api.dart';
import 'package:zaki_workspace/src/net/workspace_api.dart';
import 'package:zaki_workspace/src/store/kv_store.dart';

import 'support/fakes.dart';

HttpWorkspaceApi api(ScriptedAdapter adapter, {CookieJar? jar}) =>
    HttpWorkspaceApi(config: AppConfig.forFlavor(Flavor.prod), jar: jar ?? CookieJar(), userAgent: userAgentOf('5.0.0', 'android'), adapter: adapter);

void main() {
  test('sign-in posts the trimmed identifier with the guard headers, keeps the session cookie, and reads where to go next', () async {
    final adapter = ScriptedAdapter((o, b) => json(200, '{"ok":true,"next":"/onboarding"}', headers: {'set-cookie': ['zaki_session=abc123; Path=/; HttpOnly; Secure']}));
    final jar = CookieJar();
    final a = api(adapter, jar: jar);
    expect(await a.hasSession(), isFalse);
    final r = await a.login('  ahmad  ', 'pw');
    expect(r, isA<Ok<dynamic>>());
    expect((r as Ok).value.next, '/onboarding');
    final sent = adapter.requests.single;
    expect(sent.path, '/api/auth/login');
    expect(sent.method, 'POST');
    expect(sent.headers['Origin'], 'https://workspace.zakiai.io');
    expect(sent.headers['Accept-Language'], 'ar');
    expect(sent.headers['User-Agent'], 'ZakiApp/5.0.0 (Flutter; android)');
    expect(adapter.bodies.single, '{"identifier":"ahmad","password":"pw"}');
    expect(await a.hasSession(), isTrue);
    // the cookie is sent back on the next call
    adapter.requests.clear();
    await a.me();
    expect(adapter.requests.single.headers['cookie'] ?? adapter.requests.single.headers['Cookie'], contains('zaki_session=abc123'));
  });

  test('a refusal is an Arabic sentence with the server key; 401 means the session is gone', () async {
    final a = api(ScriptedAdapter((o, b) => json(401, '{"error":"invalid_credentials"}')));
    final r = await a.login('x', 'y');
    final err = r as Err<dynamic>;
    expect(err.failure.message, tr('invalid_credentials'));
    expect(err.failure.signedOut, isTrue);
  });

  test('me reads the profile; a missing field has its default and a new one is ignored', () async {
    final a = api(ScriptedAdapter((o, b) => json(200, '{"user":{"id":"u1","name":"أحمد","mustChangePassword":true,"somethingNew":1}}')));
    final r = await a.me();
    final me = (r as Ok).value;
    expect(me.id, 'u1');
    expect(me.name, 'أحمد');
    expect(me.mustChangePassword, isTrue);
    expect(me.transparencyPending, isFalse);
    expect(me.owesOnboarding, isTrue);
  });

  test('the onboarding calls hit the site\'s own routes with its bodies', () async {
    final adapter = ScriptedAdapter((o, b) => json(200, '{"ok":true}'));
    final a = api(adapter);
    await a.changePassword('old', 'New12345');
    await a.acceptNotice();
    await a.logout();
    expect(adapter.requests.map((r) => r.path), ['/api/me/password', '/api/me/transparency', '/api/auth/logout']);
    expect(adapter.bodies[0], '{"currentPassword":"old","newPassword":"New12345"}');
    expect(adapter.bodies[1], '{"accept":true}');
  });

  test('crash reports go to /api/client-errors as {reports:[…]}', () async {
    final adapter = ScriptedAdapter((o, b) => json(200, '{"ok":true}'));
    await api(adapter).sendClientErrors([{'kind': 'ERROR', 'message': 'X'}]);
    expect(adapter.requests.single.path, '/api/client-errors');
    expect(adapter.bodies.single, '{"reports":[{"kind":"ERROR","message":"X"}]}');
  });

  test('a lost connection is calm (offline), never an exception; a slow server says so', () async {
    final down = api(ScriptedAdapter((o, b) => throw DioException(requestOptions: o, type: DioExceptionType.connectionError)));
    final err = (await down.me()) as Err<dynamic>;
    expect(err.failure.offline, isTrue);
    expect(err.failure.message, tr('appshell.net.offline'));
    final slow = api(ScriptedAdapter((o, b) => throw DioException(requestOptions: o, type: DioExceptionType.receiveTimeout)));
    expect(((await slow.me()) as Err).failure.message, tr('appshell.net.slow'));
  });

  test('an answer that is not JSON is «unreadable», not a crash', () async {
    final a = api(ScriptedAdapter((o, b) => json(200, '<html>oops')));
    final r = await a.me();
    expect((r as Err).failure.message, tr('appshell.net.unreadable'));
  });

  test('clearing the session forgets the cookie', () async {
    final adapter = ScriptedAdapter((o, b) => json(200, '{"ok":true,"next":"/"}', headers: {'set-cookie': ['zaki_session=abc; Path=/']}));
    final a = api(adapter);
    await a.login('x', 'y');
    expect(await a.hasSession(), isTrue);
    await a.clearSession();
    expect(await a.hasSession(), isFalse);
  });

  test('the live line opens with the session cookie, asks for an event stream (with the replay point when it has one) and hands the bytes over as they come; a refusal reads its key, a 401 is a person signed out', () async {
    final adapter = ScriptedAdapter((o, b) {
      if (o.path == '/api/rt' && o.queryParameters['tab'] == 'flutter') {
        return ResponseBody(Stream<Uint8List>.fromIterable(<Uint8List>[Uint8List.fromList(utf8.encode('retry: 3000\n\n')), Uint8List.fromList(utf8.encode(': connected\n\n'))]), 200, headers: <String, List<String>>{
          Headers.contentTypeHeader: <String>['text/event-stream; charset=utf-8'],
        });
      }
      return json(401, '{"error":"auth.required"}');
    });
    final jar = CookieJar();
    await jar.saveFromResponse(Uri.parse('https://workspace.zakiai.io/'), <Cookie>[Cookie('zaki_session', 'abc123')]);
    final a = api(adapter, jar: jar);
    final r = await a.openStream('/api/rt', query: <String, String>{'tab': 'flutter'}, headers: <String, String>{'Last-Event-ID': '41'});
    final line = (r as Ok<LiveStream>).value;
    expect(utf8.decode(await line.bytes.expand((b) => b).toList()), 'retry: 3000\n\n: connected\n\n');
    final sent = adapter.requests.single;
    expect(sent.method, 'GET');
    expect(sent.responseType, ResponseType.stream);
    expect(sent.headers['Accept'], 'text/event-stream');
    expect(sent.headers['Last-Event-ID'], '41');
    expect(sent.headers['cookie'] ?? sent.headers['Cookie'], contains('zaki_session=abc123'));

    final refused = await a.openStream('/api/rt');
    final failure = (refused as Err<LiveStream>).failure;
    expect(failure.key, 'auth.required');
    expect(failure.signedOut, isTrue);
  });

  group('a big file goes in pieces', () {
    late Directory tmp;
    late File big;
    setUp(() {
      tmp = Directory.systemTemp.createTempSync('zk-up');
      big = File('${tmp.path}/v.mp4')..writeAsBytesSync(List<int>.generate(25, (i) => i));
    });
    tearDown(() => tmp.deleteSync(recursive: true));

    HttpWorkspaceApi small(ScriptedAdapter a, {KvStore? resume}) =>
        HttpWorkspaceApi(config: AppConfig.forFlavor(Flavor.prod), jar: CookieJar(), userAgent: 't', adapter: a, resume: resume, pieceFrom: 10);

    test('opens, sends each piece from where the server holds it, finishes, and answers what the one-shot door answers', () async {
      var held = 0;
      final adapter = ScriptedAdapter((o, b) {
        if (o.path == '/api/uploads' && o.method == 'POST') return json(201, '{"id":"abc","pieceBytes":10}');
        if (o.path == '/api/uploads/abc' && o.method == 'PUT') {
          held = int.parse(o.headers['X-Upload-Offset'] as String) + (o.data as List<int>).length;
          return json(200, '{"received":$held}');
        }
        if (o.path == '/api/uploads/abc/finish') return json(201, '{"attachment":{"id":"a1"}}');
        return json(500, '{}');
      });
      final progress = <double>[];
      final r = await small(adapter).uploadFile('/api/chat/uploads', filePath: big.path, fileName: 'v.mp4', fields: {'kind': 'VIDEO'}, onProgress: progress.add);
      expect(((r as Ok<Map<String, dynamic>>).value['attachment'] as Map)['id'], 'a1');
      expect(adapter.requests.map((q) => '${q.method} ${q.path}'), ['POST /api/uploads', 'PUT /api/uploads/abc', 'PUT /api/uploads/abc', 'PUT /api/uploads/abc', 'POST /api/uploads/abc/finish']);
      expect(adapter.requests.where((q) => q.method == 'PUT').map((q) => q.headers['X-Upload-Offset']), ['0', '10', '20']);
      expect(adapter.requests.where((q) => q.method == 'PUT').map((q) => (q.data as List<int>).length), [10, 10, 5]);
      expect(adapter.bodies.first, contains('"target":"chat"'));
      expect(adapter.bodies.first, contains('"kind":"VIDEO"'));
      expect(progress.last, 1);
    });

    test('a file under the limit stays one request, and a path with no resumable door too', () async {
      final adapter = ScriptedAdapter((o, b) => json(201, '{"ok":true}'));
      final tiny = File('${tmp.path}/t.txt')..writeAsBytesSync([1, 2, 3]);
      await small(adapter).uploadFile('/api/chat/uploads', filePath: tiny.path, fileName: 't.txt');
      await small(adapter).uploadFile('/api/stories', filePath: big.path, fileName: 'v.mp4');
      expect(adapter.requests.map((q) => q.path), ['/api/chat/uploads', '/api/stories']);
    });

    test('a broken line keeps the id; the next try asks where the server stands and sends only what is missing', () async {
      final kv = MemoryKvStore();
      var held = 0;
      var down = false;
      final adapter = ScriptedAdapter((o, b) {
        if (down && o.path.startsWith('/api/uploads/')) throw DioException.connectionError(requestOptions: o, reason: 'down');
        if (o.path == '/api/uploads' && o.method == 'POST') return json(201, '{"id":"abc","pieceBytes":10}');
        if (o.path == '/api/uploads/abc' && o.method == 'GET') return json(200, '{"received":$held,"size":25,"target":"library"}');
        if (o.path == '/api/uploads/abc' && o.method == 'PUT') {
          final at = int.parse(o.headers['X-Upload-Offset'] as String);
          held = at + (o.data as List<int>).length;
          if (at == 10) down = true; // the line drops after the second piece arrives
          return json(200, '{"received":$held}');
        }
        if (o.path == '/api/uploads/abc/finish') return json(201, '{"file":{"id":"f1"}}');
        return json(500, '{}');
      });
      final a = small(adapter, resume: kv);
      final first = await a.uploadFile('/api/files', filePath: big.path, fileName: 'v.mp4');
      expect(first, isA<Err<Map<String, dynamic>>>());
      expect((first as Err<Map<String, dynamic>>).failure.offline, isTrue);
      down = false;
      adapter.requests.clear();
      final second = await a.uploadFile('/api/files', filePath: big.path, fileName: 'v.mp4');
      expect(second, isA<Ok<Map<String, dynamic>>>());
      expect(adapter.requests.map((q) => '${q.method} ${q.path} ${q.headers['X-Upload-Offset'] ?? ''}'.trim()), ['GET /api/uploads/abc', 'PUT /api/uploads/abc 20', 'POST /api/uploads/abc/finish']);
    });

    test('a refusal at the finish ends the upload for good; the next try opens a new one', () async {
      final kv = MemoryKvStore();
      var opens = 0;
      final adapter = ScriptedAdapter((o, b) {
        if (o.path == '/api/uploads' && o.method == 'POST') {
          opens++;
          return json(201, '{"id":"id$opens","pieceBytes":30}');
        }
        if (o.method == 'PUT') return json(200, '{"received":25}');
        return json(403, '{"error":"chat.f.too_large"}');
      });
      final a = small(adapter, resume: kv);
      expect(await a.uploadFile('/api/chat/uploads', filePath: big.path, fileName: 'v.mp4'), isA<Err<Map<String, dynamic>>>());
      await a.uploadFile('/api/chat/uploads', filePath: big.path, fileName: 'v.mp4');
      expect(opens, 2);
    });

    test('a file that is gone from the phone is a local failure, not a retry', () async {
      final r = await small(ScriptedAdapter((o, b) => json(500, '{}'))).uploadFile('/api/chat/uploads', filePath: '${tmp.path}/none.mp4', fileName: 'x');
      expect((r as Err<Map<String, dynamic>>).failure.key, 'LOCAL_FILE');
    });
  });
}
