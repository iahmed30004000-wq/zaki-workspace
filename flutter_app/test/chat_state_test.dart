
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zaki_workspace/src/auth/session.dart';
import 'package:zaki_workspace/src/chat/chat_live.dart';
import 'package:zaki_workspace/src/chat/chat_state.dart';
import 'package:zaki_workspace/src/net/api_result.dart';
import 'package:zaki_workspace/src/providers.dart';
import 'package:zaki_workspace/src/store/kv_store.dart';

import 'support/chat_fixtures.dart';
import 'support/fakes.dart';

/// A signed-in person with a scripted copy of the chat behind them.
class World {
  World({KvStore? kv}) : api = FakeApi(signedIn: true) {
    server = FakeChatServer(api);
    r = rig(api: api, kv: kv);
    container = ProviderContainer(overrides: r.overrides);
  }
  final FakeApi api;
  late final FakeChatServer server;
  late final Rig r;
  late final ProviderContainer container;
  KvStore get kv => container.read(kvStoreProvider);

  /// Starts the session (who am I) and lets every call land.
  Future<void> signIn() async {
    container.listen(sessionProvider, (_, _) {});
    await idle();
  }

  Future<void> idle([int rounds = 40]) async {
    for (var i = 0; i < rounds; i++) {
      await Future<void>.delayed(Duration.zero);
    }
  }

  void dispose() => container.dispose();
}

void main() {
  test('the list opens from what the phone kept, offline, then follows the server once it answers', () async {
    final kv = MemoryKvStore();
    await kv.write(listCacheKey, <String, dynamic>{'scope': 'all', 'rows': <Object>[row('old', title: 'محفوظة')]});
    final w = World(kv: kv);
    addTearDown(w.dispose);
    w.server.offline = true;
    await w.signIn();
    w.container.listen(chatListProvider, (_, _) {});
    await w.idle();
    var s = w.container.read(chatListProvider);
    expect(s.rows.map((r) => r.id), <String>['old'], reason: 'the kept copy is drawn while the network is down');
    expect(s.loaded, isTrue);
    expect(s.failure?.offline, isTrue);
    w.server.offline = false;
    w.server.rows = <Map<String, dynamic>>[row('fresh', title: 'جديدة')];
    await w.container.read(chatListProvider.notifier).refresh();
    s = w.container.read(chatListProvider);
    expect(s.rows.map((r) => r.id), <String>['fresh']);
    expect(s.failure, isNull);
    expect(((await kv.read(listCacheKey)) as Map)['rows'], hasLength(1), reason: 'the fresh answer is kept for the next opening');
  });

  test('a read conversation loses its badge at once, and my own pin is drawn before the server answers', () async {
    final w = World();
    addTearDown(w.dispose);
    w.server.rows = <Map<String, dynamic>>[row('a', unread: 3, mentions: 1), row('b', at: '2026-12-09T10:00:00.000Z')];
    await w.signIn();
    w.container.listen(chatListProvider, (_, _) {});
    await w.idle();
    final list = w.container.read(chatListProvider.notifier);
    list.markReadLocally('a');
    expect(w.container.read(chatListProvider).rows.first.unread, 0);
    expect(w.container.read(chatListProvider).rows.first.mentionsUnread, 0);
    list.patchRow('b', <String, dynamic>{'pinnedByMe': true});
    expect(w.container.read(chatListProvider).rows.first.id, 'b', reason: 'pins go first');
  });

  test('a conversation opens at once from the kept page, catches up from the server, and marks what it shows as read', () async {
    final kv = MemoryKvStore();
    await kv.write(windowCacheKey('c1'), <String, dynamic>{'messages': <Object>[msg('kept')], 'hasOlder': false});
    final w = World(kv: kv);
    addTearDown(w.dispose);
    w.server.offline = true;
    w.server.messages['c1'] = <Map<String, dynamic>>[msg('m1'), msg('m2', at: '2026-12-10T10:05:00.000Z')];
    w.server.header('c1');
    await w.signIn();
    w.container.listen(conversationProvider('c1'), (_, _) {});
    await w.idle();
    expect(w.container.read(conversationProvider('c1')).window.messages.map((m) => m.id), <String>['kept']);
    w.server.offline = false;
    await w.container.read(conversationProvider('c1').notifier).loadNewest();
    final s = w.container.read(conversationProvider('c1'));
    expect(s.window.messages.map((m) => m.id), containsAll(<String>['m1', 'm2']));
    expect(s.header?.title, 'سارة');
    expect(w.server.readMarks, contains('c1:m2'), reason: 'the read mark goes up to the newest message');
  });

  test('scrolling up loads the page before the oldest message; when there is nothing older it asks no more', () async {
    final w = World();
    addTearDown(w.dispose);
    w.server.messages['c1'] = <Map<String, dynamic>>[for (var i = 1; i <= 120; i++) msg('m${i.toString().padLeft(3, '0')}', at: DateTime.utc(2026, 12, 10, 0, 0, i).toIso8601String())];
    w.server.header('c1');
    await w.signIn();
    w.container.listen(conversationProvider('c1'), (_, _) {});
    await w.idle();
    final c = w.container.read(conversationProvider('c1').notifier);
    expect(w.container.read(conversationProvider('c1')).window.messages, hasLength(50));
    expect(w.container.read(conversationProvider('c1')).window.hasOlder, isTrue);
    await c.loadOlder();
    expect(w.container.read(conversationProvider('c1')).window.messages, hasLength(100));
    await c.loadOlder();
    expect(w.container.read(conversationProvider('c1')).window.messages, hasLength(120));
    final before = w.api.calls.length;
    await c.loadOlder();
    expect(w.api.calls.length, before, reason: 'no older page: no call');
  });

  test('a conversation the server refuses (403 or 404) is forgotten: its kept page and header go', () async {
    final kv = MemoryKvStore();
    await kv.write(windowCacheKey('gone'), <String, dynamic>{'messages': <Object>[msg('x')]});
    final w = World(kv: kv);
    addTearDown(w.dispose);
    await w.signIn();
    w.container.listen(conversationProvider('gone'), (_, _) {});
    await w.idle();
    final s = w.container.read(conversationProvider('gone'));
    expect(s.gone, isTrue);
    expect(s.window.messages, isEmpty);
    expect(await kv.read(windowCacheKey('gone')), isNull);
  });

  test('sending: the message is drawn as waiting at once, and the server\'s copy replaces it (same clientId)', () async {
    final w = World();
    addTearDown(w.dispose);
    w.server.messages['c1'] = <Map<String, dynamic>>[msg('m1')];
    w.server.header('c1');
    await w.signIn();
    w.container.listen(conversationProvider('c1'), (_, _) {});
    w.container.listen(outboxProvider, (_, _) {});
    await w.idle();
    w.server.offline = true;
    expect(w.container.read(outboxProvider.notifier).send('c1', '  أهلا  '), isTrue);
    await w.idle();
    final waiting = w.container.read(outboxProvider);
    expect(waiting.single.body, 'أهلا', reason: 'trimmed');
    expect(w.container.read(conversationProvider('c1')).window.messages.map((m) => m.id), <String>['m1']);
    w.server.offline = false;
    await w.container.read(outboxProvider.notifier).flush();
    await w.idle();
    expect(w.container.read(outboxProvider), isEmpty);
    final ids = w.container.read(conversationProvider('c1')).window.messages.map((m) => m.clientId).whereType<String>().toList();
    expect(ids, <String>[waiting.single.clientId]);
  });

  test('another person on the phone starts from nothing: the notifiers are built again', () async {
    final w = World();
    addTearDown(w.dispose);
    w.server.rows = <Map<String, dynamic>>[row('a')];
    await w.signIn();
    w.container.listen(chatListProvider, (_, _) {});
    await w.idle();
    expect(w.container.read(chatListProvider).rows, hasLength(1));
    await w.container.read(sessionProvider.notifier).signOut();
    await w.idle();
    expect(w.container.read(chatListProvider).rows, isEmpty);
    expect(w.container.read(chatListProvider).loaded, isFalse);
    expect(await w.kv.read(listCacheKey), isNull, reason: 'nothing of the last person stays on the phone');
  });

  group('the live line', () {
    test('the first answer only says where now is; the next brings changed rows into the list and catches up the conversation on screen', () async {
      final w = World();
      addTearDown(w.dispose);
      w.server.rows = <Map<String, dynamic>>[row('c1', unread: 0)];
      w.server.messages['c1'] = <Map<String, dynamic>>[msg('m1')];
      w.server.header('c1');
      await w.signIn();
      w.container.listen(chatListProvider, (_, _) {});
      w.container.listen(conversationProvider('c1'), (_, _) {});
      w.container.read(conversationRegistryProvider).open.add('c1');
      await w.idle();
      final live = w.container.read(chatLiveProvider);
      await live.tick();
      expect(live.cursor, '100');
      // somebody writes
      w.server.messages['c1']!.add(msg('m2', at: '2026-12-10T10:05:00.000Z'));
      w.server.nextSync = <String, dynamic>{
        'cursor': '101',
        'messages': <Object>[msg('m2', at: '2026-12-10T10:05:00.000Z')],
        'reads': <Object>[],
        'delivered': <Object>[],
        'rows': <Object>[row('c1', unread: 1, lastBody: 'جديدة', at: '2026-12-10T10:05:00.000Z')],
        'removed': <Object>[],
      };
      await live.tick();
      await w.idle();
      expect(live.cursor, '101');
      expect(w.api.calls.where((c) => c == 'GET /api/chat/sync'), hasLength(2));
      expect(w.container.read(conversationProvider('c1')).window.messages.map((m) => m.id), <String>['m1', 'm2']);
      expect(w.container.read(chatListProvider).rows.single.lastMessage?.preview, 'جديدة');
    });

    test('an edit of a message on the phone replaces it in place; a message of another conversation is not drawn here', () async {
      final w = World();
      addTearDown(w.dispose);
      w.server.messages['c1'] = <Map<String, dynamic>>[msg('m1', body: 'قبل')];
      w.server.header('c1');
      await w.signIn();
      w.container.listen(conversationProvider('c1'), (_, _) {});
      await w.idle();
      final live = w.container.read(chatLiveProvider);
      await live.tick();
      w.server.nextSync = <String, dynamic>{
        'cursor': '102',
        'messages': <Object>[msg('m1', body: 'بعد', extra: <String, dynamic>{'edited': true}), msg('elsewhere')],
        'reads': <Object>[],
        'delivered': <Object>[],
        'rows': <Object>[],
        'removed': <Object>[],
      };
      await live.tick();
      final msgs = w.container.read(conversationProvider('c1')).window.messages;
      expect(msgs.map((m) => m.id), <String>['m1']);
      expect(msgs.single.body, 'بعد');
      expect(msgs.single.edited, isTrue);
    });

    test('a conversation removed for me (left, made private) reloads and is forgotten; a reset reloads the list', () async {
      final w = World();
      addTearDown(w.dispose);
      w.server.rows = <Map<String, dynamic>>[row('a'), row('c1', kind: 'GROUP')];
      w.server.messages['c1'] = <Map<String, dynamic>>[msg('m1')];
      w.server.header('c1');
      await w.signIn();
      w.container.listen(chatListProvider, (_, _) {});
      w.container.listen(conversationProvider('c1'), (_, _) {});
      await w.idle();
      final live = w.container.read(chatLiveProvider);
      await live.tick();
      w.server.nextSync = <String, dynamic>{'cursor': '103', 'messages': <Object>[], 'reads': <Object>[], 'delivered': <Object>[], 'rows': <Object>[], 'removed': <Object>['c1']};
      await live.tick();
      await w.idle();
      expect(w.container.read(chatListProvider).rows.map((r) => r.id), <String>['a']);
      w.server.rows = <Map<String, dynamic>>[row('a'), row('z')];
      w.server.nextSync = <String, dynamic>{'cursor': '104', 'reset': true, 'messages': <Object>[], 'reads': <Object>[], 'delivered': <Object>[], 'rows': <Object>[], 'removed': <Object>[]};
      await live.tick();
      await w.idle();
      expect(w.container.read(chatListProvider).rows.map((r) => r.id), containsAll(<String>['a', 'z']));
    });

    test('a read mark of somebody else turns my messages to «read»', () async {
      final w = World();
      addTearDown(w.dispose);
      w.server.messages['c1'] = <Map<String, dynamic>>[msg('m1', mine: true, status: 'sent')];
      w.server.header('c1');
      await w.signIn();
      w.container.listen(conversationProvider('c1'), (_, _) {});
      await w.idle();
      final live = w.container.read(chatLiveProvider);
      await live.tick();
      w.server.nextSync = <String, dynamic>{
        'cursor': '105',
        'messages': <Object>[],
        'reads': <Object>[<String, dynamic>{'conversationId': 'c1', 'userId': 'u2', 'lastReadAt': '2026-12-10T12:00:00.000Z'}],
        'delivered': <Object>[],
        'rows': <Object>[],
        'removed': <Object>[],
      };
      await live.tick();
      expect(w.container.read(conversationProvider('c1')).window.messages.single.status, 'read');
    });

    test('a 401 from the line sends the person back to the sign-in screen', () async {
      final w = World();
      addTearDown(w.dispose);
      await w.signIn();
      w.api.server = (method, path, query, body) async => Err<Map<String, dynamic>>(failureOf(401, '{"error":"auth.required"}'));
      await w.container.read(chatLiveProvider).tick();
      await w.idle();
      expect(w.container.read(sessionProvider).gate, Gate.signedOut);
    });

    test('the line runs only while started: stop ends its timer', () async {
      final w = World();
      addTearDown(w.dispose);
      await w.signIn();
      final live = w.container.read(chatLiveProvider);
      live.start();
      expect(live.running, isTrue);
      await w.idle();
      live.stop();
      expect(live.running, isFalse);
    });
  });
}
