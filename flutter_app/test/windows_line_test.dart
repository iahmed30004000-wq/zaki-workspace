import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:zaki_workspace/src/desktop/desktop_shell.dart';
import 'package:zaki_workspace/src/device/windows_line.dart';

class _Store implements PairingStore {
  Map<String, String> values = <String, String>{};
  @override
  Future<Map<String, String>> read() async => Map<String, String>.of(values);
  @override
  Future<void> write(Map<String, String> v) async => values = Map<String, String>.of(v);
  @override
  Future<void> clear() async => values = <String, String>{};
}

class _Toaster implements Toaster {
  final List<({String title, String body})> shown = <({String title, String body})>[];
  void Function()? lastClick;
  @override
  Future<void> show({required String title, required String body, required void Function() onClick}) async {
    shown.add((title: title, body: body));
    lastClick = onClick;
  }
}

class _Shell implements DesktopShell {
  _Shell({this.front = false});
  bool front;
  int brought = 0;
  @override
  Future<void> start({required bool hidden}) async {}
  @override
  Future<void> bringToFront() async => brought++;
  @override
  Future<bool> inFront() async => front;
}

String frame(String event, Map<String, Object?> data) => 'event: $event\ndata: ${jsonEncode(data)}\n\n';

/// A scripted line: each opening gets the next answer; the body stays open (a line that waits for the next thing) unless it is a refusal.
class _Site {
  _Site(this.answers);
  final List<({int status, String body})> answers;
  final List<Uri> asked = <Uri>[];
  final List<String> tokens = <String>[];
  final List<StreamController<List<int>>> open = <StreamController<List<int>>>[];

  Future<({int status, Stream<List<int>> body})> connect(Uri url, String token) async {
    asked.add(url);
    tokens.add(token);
    final a = answers.length > 1 ? answers.removeAt(0) : answers.first;
    final c = StreamController<List<int>>();
    open.add(c);
    if (a.body.isNotEmpty) c.add(utf8.encode(a.body));
    if (a.status != 200) unawaited(c.close());
    return (status: a.status, body: c.stream);
  }
}

Future<void> settle() => Future<void>.delayed(const Duration(milliseconds: 60));

void main() {
  group('the Windows program\'s notifications while its window is hidden', () {
    late _Store store;
    late _Toaster toaster;

    WindowsDeviceLine make(_Site site, _Shell shell) => WindowsDeviceLine(shell: shell, store: store, toaster: toaster, connect: site.connect, firstWait: const Duration(milliseconds: 5));

    setUp(() {
      store = _Store();
      toaster = _Toaster();
    });

    test('paired: the key is kept, the line opens with it, a missed call and a note show as toasts (a tap brings the window and opens the page); a ring is not shown here', () async {
      final site = _Site(<({int status, String body})>[
        (
          status: 200,
          body: frame('hello', <String, Object?>{'at': 1}) +
              frame('ring', <String, Object?>{'title': 'سارة عم يرنّ', 'body': '', 'url': '/calls/c1', 'at': 2}) +
              frame('missed', <String, Object?>{'title': 'مكالمة فايتة من سارة', 'body': 'اضغط', 'url': '/chat/dm1', 'at': 3}) +
              frame('note', <String, Object?>{'title': 'مهمة جديدة', 'body': 'x', 'url': '/tasks/t1', 'at': 4}),
        ),
      ]);
      final shell = _Shell();
      final line = make(site, shell);
      String? opened;
      line.onOpen = (p) => opened = p;
      expect(await line.start(token: 'zk_abc', deviceId: 'd1', owner: 'u1', base: 'https://site.test', words: const <String, String>{}), isTrue);
      await settle();
      expect(store.values, <String, String>{'token': 'zk_abc', 'deviceId': 'd1', 'owner': 'u1'});
      expect(site.tokens.first, 'zk_abc');
      expect(site.asked.first.path, '/api/device/stream');
      expect(site.asked.first.queryParameters['since'], isNotNull);
      expect(toaster.shown.map((t) => t.title), <String>['مكالمة فايتة من سارة', 'مهمة جديدة'], reason: 'the ring is the program\'s own live line\'s to ring');
      toaster.lastClick!();
      await settle();
      expect(shell.brought, 1);
      expect(opened, '/tasks/t1');
      await line.stop();
    });

    test('a window that is in front shows everything itself: no toast', () async {
      final site = _Site(<({int status, String body})>[(status: 200, body: frame('note', <String, Object?>{'title': 'مهمة جديدة', 'body': 'x', 'url': '/tasks/t1', 'at': 4}))]);
      final line = make(site, _Shell(front: true));
      await line.start(token: 'zk_abc', deviceId: 'd1', owner: 'u1', base: 'https://site.test', words: const <String, String>{});
      await settle();
      expect(toaster.shown, isEmpty);
      await line.stop();
    });

    test('a key the site no longer knows (401) is forgotten and the line ends; unpaired it never opens', () async {
      final site = _Site(<({int status, String body})>[(status: 401, body: '')]);
      final line = make(site, _Shell());
      await line.start(token: 'zk_old', deviceId: 'd1', owner: 'u1', base: 'https://site.test', words: const <String, String>{});
      await settle();
      expect(site.asked, hasLength(1), reason: 'it does not ask again with a dead key');
      expect(store.values, isEmpty);
      expect((await line.status()).paired, isFalse);

      final none = make(_Site(<({int status, String body})>[(status: 200, body: '')]), _Shell());
      expect(await none.start(base: 'https://site.test', words: const <String, String>{}), isFalse);
    });

    test('a line that drops comes back, with the same key', () async {
      final site = _Site(<({int status, String body})>[(status: 500, body: ''), (status: 200, body: frame('note', <String, Object?>{'title': 'بعد القطع', 'body': '', 'url': '/x', 'at': 9}))]);
      final line = make(site, _Shell());
      await line.start(token: 'zk_abc', deviceId: 'd1', owner: 'u1', base: 'https://site.test', words: const <String, String>{});
      await settle();
      await settle();
      expect(site.tokens.toSet(), <String>{'zk_abc'});
      expect(toaster.shown.map((t) => t.title), contains('بعد القطع'));
      await line.stop();
    });

    test('signing out forgets the pairing and ends the line', () async {
      final site = _Site(<({int status, String body})>[(status: 200, body: '')]);
      final line = make(site, _Shell());
      await line.start(token: 'zk_abc', deviceId: 'd1', owner: 'u1', base: 'https://site.test', words: const <String, String>{});
      await settle();
      await line.stop();
      expect(store.values, isEmpty);
      expect((await line.status()).paired, isFalse);
    });

    test('a frame the program cannot read is skipped and the line goes on', () async {
      final site = _Site(<({int status, String body})>[(status: 200, body: 'event: note\ndata: {not json\n\n${frame('note', <String, Object?>{'title': 'سليمة', 'body': '', 'url': '/x', 'at': 5})}')]);
      final line = make(site, _Shell());
      await line.start(token: 'zk_abc', deviceId: 'd1', owner: 'u1', base: 'https://site.test', words: const <String, String>{});
      await settle();
      expect(toaster.shown.map((t) => t.title), <String>['سليمة']);
      await line.stop();
    });
  });
}
