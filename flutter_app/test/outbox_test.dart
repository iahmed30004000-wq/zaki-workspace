import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:zaki_workspace/src/chat/chat_models.dart';
import 'package:zaki_workspace/src/chat/chat_repository.dart';
import 'package:zaki_workspace/src/chat/outbox.dart';
import 'package:zaki_workspace/src/net/api_result.dart';
import 'package:zaki_workspace/src/store/kv_store.dart';

import 'support/chat_fixtures.dart';
import 'support/fakes.dart';

OutboxItem item(String cid, {String conv = 'c1', String body = 'مرحبا'}) => OutboxItem(clientId: cid, conversationId: conv, body: body, createdAt: DateTime.utc(2026, 12, 10, 10));

void main() {
  late FakeApi api;
  late FakeChatServer server;
  late MemoryKvStore store;
  late List<(String, Message)> sent;
  late Outbox outbox;

  setUp(() {
    api = FakeApi();
    server = FakeChatServer(api);
    server.messages['c1'] = <Map<String, dynamic>>[];
    server.messages['c2'] = <Map<String, dynamic>>[];
    store = MemoryKvStore();
    sent = <(String, Message)>[];
    outbox = Outbox(repo: ChatRepository(api), store: store, onSent: (c, m) => sent.add((c, m)));
  });
  tearDown(() => outbox.dispose());

  Future<void> idle() async {
    for (var i = 0; i < 20; i++) {
      await Future<void>.delayed(Duration.zero);
    }
  }

  test('a message goes out with its clientId and leaves the queue when the server answers', () async {
    outbox.enqueue(item('k1'));
    await idle();
    expect(outbox.items, isEmpty);
    expect(sent.single.$2.clientId, 'k1');
    expect(server.stored.single['clientId'], 'k1');
  });

  test('offline: the message STAYS, and goes when the network is back — once', () async {
    server.offline = true;
    outbox.enqueue(item('k1'));
    await idle();
    expect(outbox.items.single.clientId, 'k1');
    expect(outbox.items.single.failed, isFalse, reason: 'a lost connection is never a failure of the message');
    expect(server.stored, isEmpty);
    server.offline = false;
    await outbox.flush();
    expect(outbox.items, isEmpty);
    expect(server.stored, hasLength(1));
  });

  test('the server took it but the answer was lost: the retry carries the same clientId, so the message arrives ONCE', () async {
    server.dropAnswerOfNextSend = true;
    outbox.enqueue(item('k1'));
    await idle();
    expect(outbox.items, hasLength(1), reason: 'the phone does not know it arrived');
    expect(server.stored, hasLength(1));
    await outbox.flush();
    expect(outbox.items, isEmpty);
    expect(server.stored, hasLength(1), reason: 'the same clientId is the same message');
    expect(sent.single.$2.id, server.stored.single['id']);
  });

  test('the order inside a conversation is kept: while one waits, the ones behind it do not overtake; another conversation is not held up', () async {
    server.sendRefusal['c1'] = offlineFailure('appshell.net.offline');
    outbox.enqueue(item('a', conv: 'c1'));
    outbox.enqueue(item('b', conv: 'c1'));
    outbox.enqueue(item('x', conv: 'c2'));
    await idle();
    expect(server.stored.map((m) => m['clientId']), <String>['x']);
    expect(outbox.items.map((e) => e.clientId), <String>['a', 'b']);
    server.sendRefusal.clear();
    await outbox.flush();
    expect(server.stored.map((m) => m['clientId']), <String>['x', 'a', 'b']);
  });

  test('a message written while another is on its way is sent too, without waiting for a timer', () async {
    outbox.enqueue(item('first'));
    outbox.enqueue(item('second'));
    outbox.enqueue(item('third', conv: 'c2'));
    await idle();
    expect(server.stored.map((m) => m['clientId']), <String>['first', 'second', 'third']);
    expect(outbox.items, isEmpty);
  });

  test('a refusal that retrying cannot change keeps the message, marked, with the site\'s own reason; the person may retry it', () async {
    server.sendRefusal['c1'] = failureOf(403, '{"error":"forbidden"}');
    outbox.enqueue(item('k1'));
    await idle();
    final it = outbox.items.single;
    expect(it.failed, isTrue);
    expect(it.reason, 'outbox.reason.forbidden');
    server.sendRefusal.clear();
    outbox.retry('k1');
    await idle();
    expect(outbox.items, isEmpty);
    expect(server.stored, hasLength(1));
  });

  test('every refusal has its reason: gone, invalid, and a server that keeps failing (after a while) is «other»', () async {
    expect(permanentReason(failureOf(404, '{}')), 'outbox.reason.gone');
    expect(permanentReason(failureOf(422, '{}')), 'outbox.reason.invalid');
    expect(permanentReason(failureOf(413, '{}')), 'outbox.reason.invalid');
    expect(permanentReason(failureOf(500, '{}')), isNull, reason: 'a busy server is retried');
    expect(permanentReason(failureOf(429, '{}')), isNull, reason: 'too many messages: wait and go again');
    expect(permanentReason(failureOf(401, '{}')), isNull, reason: 'the session is being re-checked: the message waits');
    expect(permanentReason(offlineFailure('appshell.net.offline')), isNull);
  });

  test('the queue is saved after every change, and a new run of the app finds it and sends it', () async {
    server.offline = true;
    outbox.enqueue(item('k1'));
    await idle();
    expect(await store.read(Outbox.storeKey), isA<List<Object?>>());
    outbox.dispose();
    final again = Outbox(repo: ChatRepository(api), store: store, onSent: (c, m) => sent.add((c, m)));
    addTearDown(again.dispose);
    await again.load();
    expect(again.items.single.clientId, 'k1');
    server.offline = false;
    await again.flush();
    expect(again.items, isEmpty);
    expect(server.stored, hasLength(1));
  });

  test('a queue of 200 is full: the 201st is refused so the person is told (outbox.full)', () {
    server.offline = true;
    for (var i = 0; i < 200; i++) {
      expect(outbox.enqueue(item('k$i')), isTrue);
    }
    expect(outbox.isFull, isTrue);
    expect(outbox.enqueue(item('one-more')), isFalse);
  });

  test('delete takes a message out of the queue and the store', () async {
    server.offline = true;
    outbox.enqueue(item('k1'));
    await idle();
    outbox.remove('k1');
    await idle();
    expect(outbox.items, isEmpty);
    expect((await store.read(Outbox.storeKey)) as List, isEmpty);
  });

  test('a clientId is a random, well-formed id (fits the server\'s 64 characters), and two are never the same', () {
    final a = newClientId();
    expect(a.length, lessThanOrEqualTo(64));
    expect(RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$').hasMatch(a), isTrue);
    expect(newClientId(), isNot(a));
  });

  test('the retry waits longer each time and never more than a minute', () {
    expect(retryDelay(0).inSeconds, 2);
    expect(retryDelay(1).inSeconds, 4);
    expect(retryDelay(3).inSeconds, 16);
    expect(retryDelay(50).inSeconds, 60);
  });

  group('the file store', () {
    test('writes survive a new store over the same folder; a damaged file reads as missing; clear forgets everything', () async {
      final dir = Directory.systemTemp.createTempSync('zk-kv-');
      addTearDown(() {
        if (dir.existsSync()) dir.deleteSync(recursive: true);
      });
      final a = FileKvStore(dir);
      await a.write('chat-list', <String, Object?>{'rows': <Object>[1, 2]});
      expect(await FileKvStore(dir).read('chat-list'), <String, Object?>{'rows': <Object>[1, 2]});
      File('${dir.path}/${Uri.encodeComponent('broken')}.json').writeAsStringSync('{not json');
      expect(await a.read('broken'), isNull);
      expect(await a.read('missing'), isNull);
      await a.write('chat-window:abc/def', 5);
      expect(await a.read('chat-window:abc/def'), 5, reason: 'a key with a colon or a slash is a safe file name');
      await a.remove('chat-list');
      expect(await a.read('chat-list'), isNull);
      await a.clear();
      expect(dir.existsSync(), isFalse);
    });

    test('two quick writes of one key end with the last one', () async {
      final dir = Directory.systemTemp.createTempSync('zk-kv-');
      addTearDown(() {
        if (dir.existsSync()) dir.deleteSync(recursive: true);
      });
      final s = FileKvStore(dir);
      unawaited(s.write('k', 1));
      unawaited(s.write('k', 2));
      await s.write('k', 3);
      expect(await s.read('k'), 3);
    });
  });
}
