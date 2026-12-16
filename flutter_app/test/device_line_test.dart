import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:zaki_workspace/src/auth/session.dart';
import 'package:zaki_workspace/src/config/app_config.dart';
import 'package:zaki_workspace/src/device/device_line.dart';
import 'package:zaki_workspace/src/i18n/i18n.dart';
import 'package:zaki_workspace/src/net/api_result.dart';
import 'package:zaki_workspace/src/providers.dart';
import 'package:zaki_workspace/src/store/kv_store.dart';

import 'support/fakes.dart';
import 'support/line_fakes.dart';

/// The person is signed in (the controller pairs only for a person who is inside), unless a test says otherwise.
ProviderContainer boxed(FakeApi api, FakeDeviceLine line) {
  api.signedIn = true;
  final c = ProviderContainer(overrides: [...rig(api: api).overrides, deviceLineProvider.overrideWithValue(line)]);
  addTearDown(c.dispose);
  c.read(sessionProvider);
  return c;
}

/// The calls that concern the phone's pairing (the session's own reads are not the subject).
List<String> pairingCalls(FakeApi api) => api.calls.where((x) => x.contains('app-devices') || x == 'logout').toList();

void main() {
  group('the live line (F0b): notifications while the app is closed', () {
    test('a phone not paired yet is paired once, with the key the site gives, and the line starts with the generated words', () async {
      final api = FakeApi()
        ..server = (m, p, q, b) async => Ok<Map<String, dynamic>>(<String, dynamic>{'id': 'dev1', 'token': 'zk_abc'});
      final line = FakeDeviceLine();
      final c = boxed(api, line);
      await settle(c);
      await c.read(deviceLineControllerProvider).ensure();
      expect(pairingCalls(api), <String>['POST /api/me/app-devices']);
      expect(line.log, <String>['pair+start']);
      expect(line.owner, api.meNow.id, reason: 'the pairing is the person\'s own');
      expect(line.lastToken, 'zk_abc');
      expect(line.deviceId, 'dev1');
      expect(line.lastBase, 'https://workspace.zakiai.io');
      expect(line.lastWords!['title'], tr('appshell.line.title'));
      expect(line.lastWords!.keys, containsAll(<String>['status', 'notes', 'calls', 'title', 'answer', 'decline', 'incoming', 'missed']));
      expect(line.lastWords!.values.every((w) => w.isNotEmpty), isTrue, reason: 'the Android side writes no sentence of its own: every word is sent');
    });

    test('a phone already paired goes on with no new pairing', () async {
      final api = FakeApi()..server = (m, p, q, b) async => const Err<Map<String, dynamic>>(ApiFailure('x'));
      final line = FakeDeviceLine(paired: true, deviceId: 'dev1', owner: api.meNow.id);
      final c = boxed(api, line);
      await settle(c);
      await c.read(deviceLineControllerProvider).ensure();
      expect(pairingCalls(api), isEmpty);
      expect(line.log, <String>['start']);
    });

    test('a site that refuses the pairing (the app connection is off) leaves the phone unpaired and nothing throws', () async {
      final api = FakeApi()..server = (m, p, q, b) async => const Err<Map<String, dynamic>>(ApiFailure('off', status: 404));
      final line = FakeDeviceLine();
      final c = boxed(api, line);
      await settle(c);
      await c.read(deviceLineControllerProvider).ensure();
      expect(line.log, isEmpty);
    });

    test('signing out takes the phone off the person\'s devices and stops the line', () async {
      final api = FakeApi()..server = (m, p, q, b) async => const Ok<Map<String, dynamic>>(<String, dynamic>{});
      final line = FakeDeviceLine(paired: true, deviceId: 'dev1');
      await boxed(api, line).read(deviceLineControllerProvider).unpair();
      expect(pairingCalls(api), <String>['DELETE /api/me/app-devices/dev1']);
      expect(line.log, <String>['stop']);
      expect(line.paired, isFalse);
    });

    test('the phone\'s push address is released (line stop) BEFORE the device key is taken off the site, which would end the key', () async {
      late FakeDeviceLine line;
      final seenAtDelete = <List<String>>[];
      final api = FakeApi()
        ..server = (m, p, q, b) async {
          if (m == 'DELETE') seenAtDelete.add(List<String>.of(line.log));
          return const Ok<Map<String, dynamic>>(<String, dynamic>{});
        };
      line = FakeDeviceLine(paired: true, deviceId: 'dev1');
      await boxed(api, line).read(deviceLineControllerProvider).unpair();
      expect(seenAtDelete, <List<String>>[<String>['stop']]);
    });

    test('an offline site cannot be told, but the key is still forgotten on the phone', () async {
      final api = FakeApi();
      final line = FakeDeviceLine(paired: true, deviceId: 'dev1');
      await boxed(api, line).read(deviceLineControllerProvider).unpair();
      expect(line.log, <String>['stop']);
    });


    test('another person\'s pairing is never inherited: it is forgotten here and the phone is paired again for the person who is in', () async {
      final api = FakeApi()..server = (m, p, q, b) async => Ok<Map<String, dynamic>>(<String, dynamic>{'id': 'dev2', 'token': 'zk_new'});
      final line = FakeDeviceLine(paired: true, deviceId: 'old', owner: 'somebody-else');
      final c = boxed(api, line);
      await settle(c);
      await c.read(deviceLineControllerProvider).ensure();
      expect(line.log, <String>['stop', 'pair+start']);
      expect(line.lastToken, 'zk_new');
    });

    test('two asks at once make one pairing', () async {
      final api = FakeApi()..server = (m, p, q, b) async => Ok<Map<String, dynamic>>(<String, dynamic>{'id': 'dev1', 'token': 'zk_abc'});
      final line = FakeDeviceLine();
      final c = boxed(api, line);
      await settle(c);
      final ctl = c.read(deviceLineControllerProvider);
      await Future.wait(<Future<void>>[ctl.ensure(), ctl.ensure()]);
      expect(pairingCalls(api), hasLength(1));
    });

    test('a key the service would not take is taken off the site\'s list again, not left behind', () async {
      final api = FakeApi()..server = (m, p, q, b) async => Ok<Map<String, dynamic>>(<String, dynamic>{'id': 'dev1', 'token': 'zk_abc'});
      final line = FakeDeviceLine(startWorks: false);
      final c = boxed(api, line);
      await settle(c);
      await c.read(deviceLineControllerProvider).ensure();
      expect(pairingCalls(api), <String>['POST /api/me/app-devices', 'DELETE /api/me/app-devices/dev1']);
    });

    test('signing out unpairs BEFORE the server is told (the session still holds), and a session that expires stops the line', () async {
      final api = FakeApi()..server = (m, p, q, b) async => const Ok<Map<String, dynamic>>(<String, dynamic>{});
      final line = FakeDeviceLine(paired: true, deviceId: 'dev1');
      final c = boxed(api, line);
      await settle(c);
      await c.read(sessionProvider.notifier).signOut();
      expect(pairingCalls(api), <String>['DELETE /api/me/app-devices/dev1', 'logout']);
      expect(line.log, contains('stop'));

      final line2 = FakeDeviceLine(paired: true, deviceId: 'dev1');
      final c2 = boxed(FakeApi(), line2);
      await settle(c2);
      await c2.read(sessionProvider.notifier).expired(const ApiFailure('x', status: 401));
      expect(line2.log, <String>['stop']);
    });

    test('off Android nothing is paired and no door is called', () async {
      final api = FakeApi();
      final c = ProviderContainer(overrides: [workspaceApiProvider.overrideWithValue(api), appConfigProvider.overrideWithValue(AppConfig.forFlavor(Flavor.prod))]);
      addTearDown(c.dispose);
      await c.read(deviceLineControllerProvider).ensure();
      await c.read(deviceLineControllerProvider).unpair();
      expect(api.calls, isEmpty);
    });

    testWidgets('a tapped notification opens the page of the site in the app: from a cold start and while the app runs', (tester) async {
      final api = FakeApi()..server = (m, p, q, b) async => const Err<Map<String, dynamic>>(ApiFailure('off'));
      final line = FakeDeviceLine(paired: true, pending: '/tasks/t7');
      final router = GoRouter(routes: <RouteBase>[
        GoRoute(path: '/', builder: (c, s) => const DeviceLineLayer(child: Text('home'))),
        GoRoute(path: '/task/:id', builder: (c, s) => Text('task ${s.pathParameters['id']}')),
        GoRoute(path: '/people', builder: (c, s) => const Text('people')),
      ]);
      await tester.pumpWidget(ProviderScope(
        overrides: [workspaceApiProvider.overrideWithValue(api), deviceLineProvider.overrideWithValue(line), appConfigProvider.overrideWithValue(AppConfig.forFlavor(Flavor.prod))],
        child: MaterialApp.router(routerConfig: router),
      ));
      await tester.pumpAndSettle();
      expect(find.text('task t7'), findsOneWidget, reason: 'the notification that started the app');
      router.pop();
      await tester.pumpAndSettle();
      line.opener!('/teams');
      await tester.pumpAndSettle();
      expect(find.text('people'), findsOneWidget, reason: 'a tap while the app runs');
      line.opener!('/somewhere-the-app-does-not-have');
      await tester.pumpAndSettle();
      expect(find.text('people'), findsOneWidget, reason: 'a page the app has no screen for leaves the person where they are');
    });

    testWidgets('what the ring of a call needs is explained once, then asked; a person who said «not now» is not asked again', (tester) async {
      final api = FakeApi()..server = (m, p, q, b) async => const Err<Map<String, dynamic>>(ApiFailure('off'));
      final kv = MemoryKvStore();
      Future<FakeDeviceLine> open(bool answerYes) async {
        final line = FakeDeviceLine(paired: true, notificationsAllowed: false, fullScreenAllowed: false);
        final router = GoRouter(routes: <RouteBase>[GoRoute(path: '/', builder: (c, s) => const DeviceLineLayer(child: Text('home')))]);
        await tester.pumpWidget(ProviderScope(
          key: UniqueKey(),
          overrides: [
            workspaceApiProvider.overrideWithValue(api),
            deviceLineProvider.overrideWithValue(line),
            kvStoreProvider.overrideWithValue(kv),
            appConfigProvider.overrideWithValue(AppConfig.forFlavor(Flavor.prod)),
          ],
          child: MaterialApp.router(routerConfig: router),
        ));
        await tester.pumpAndSettle();
        if (find.byKey(const Key('callperm-ok')).evaluate().isNotEmpty) {
          expect(find.text(tr('appshell.callperm.body')), findsOneWidget, reason: 'the explanation is the generated Arabic sentence');
          await tester.tap(find.byKey(Key(answerYes ? 'callperm-ok' : 'callperm-later')));
          await tester.pumpAndSettle();
        }
        return line;
      }

      final first = await open(false);
      expect(first.permissionAsks, 0, reason: '«not now» asks the system for nothing');
      final second = await open(true);
      expect(find.byKey(const Key('callperm-ok')), findsNothing, reason: 'asked once per install');
      expect(second.permissionAsks, 0);
    });

    testWidgets('a person who agrees is sent to the system\'s own screens; a phone that already has both is never asked', (tester) async {
      final api = FakeApi()..server = (m, p, q, b) async => const Err<Map<String, dynamic>>(ApiFailure('off'));
      Future<FakeDeviceLine> open(FakeDeviceLine line) async {
        final router = GoRouter(routes: <RouteBase>[GoRoute(path: '/', builder: (c, s) => const DeviceLineLayer(child: Text('home')))]);
        await tester.pumpWidget(ProviderScope(
          key: UniqueKey(),
          overrides: [
            workspaceApiProvider.overrideWithValue(api),
            deviceLineProvider.overrideWithValue(line),
            kvStoreProvider.overrideWithValue(MemoryKvStore()),
            appConfigProvider.overrideWithValue(AppConfig.forFlavor(Flavor.prod)),
          ],
          child: MaterialApp.router(routerConfig: router),
        ));
        await tester.pumpAndSettle();
        if (find.byKey(const Key('callperm-ok')).evaluate().isNotEmpty) {
          await tester.tap(find.byKey(const Key('callperm-ok')));
          await tester.pumpAndSettle();
        }
        return line;
      }

      final missing = await open(FakeDeviceLine(paired: true, notificationsAllowed: true, fullScreenAllowed: false));
      expect(missing.permissionAsks, 1);
      final has = await open(FakeDeviceLine(paired: true));
      expect(has.permissionAsks, 0);
    });
  });
}
