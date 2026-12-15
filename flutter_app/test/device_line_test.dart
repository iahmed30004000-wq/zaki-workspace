import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:zaki_workspace/src/config/app_config.dart';
import 'package:zaki_workspace/src/device/device_line.dart';
import 'package:zaki_workspace/src/i18n/i18n.dart';
import 'package:zaki_workspace/src/net/api_result.dart';
import 'package:zaki_workspace/src/providers.dart';

import 'support/fakes.dart';
import 'support/line_fakes.dart';

ProviderContainer boxed(FakeApi api, FakeDeviceLine line) {
  final c = ProviderContainer(overrides: [
    workspaceApiProvider.overrideWithValue(api),
    deviceLineProvider.overrideWithValue(line),
    appConfigProvider.overrideWithValue(AppConfig.forFlavor(Flavor.prod)),
  ]);
  addTearDown(c.dispose);
  return c;
}

void main() {
  group('the live line (F0b): notifications while the app is closed', () {
    test('a phone not paired yet is paired once, with the key the site gives, and the line starts with the generated words', () async {
      final api = FakeApi()
        ..server = (m, p, q, b) async => Ok<Map<String, dynamic>>(<String, dynamic>{'id': 'dev1', 'token': 'zk_abc'});
      final line = FakeDeviceLine();
      await boxed(api, line).read(deviceLineControllerProvider).ensure();
      expect(api.calls, <String>['POST /api/me/app-devices']);
      expect(line.log, <String>['pair+start']);
      expect(line.lastToken, 'zk_abc');
      expect(line.deviceId, 'dev1');
      expect(line.lastBase, 'https://workspace.zakiai.io');
      expect(line.lastWords!['title'], tr('appshell.line.title'));
      expect(line.lastWords!.keys, containsAll(<String>['status', 'notes', 'calls', 'title', 'answer', 'decline']));
      expect(line.lastWords!.values.every((w) => w.isNotEmpty), isTrue, reason: 'the Android side writes no sentence of its own: every word is sent');
    });

    test('a phone already paired goes on with no new pairing', () async {
      final api = FakeApi()..server = (m, p, q, b) async => const Err<Map<String, dynamic>>(ApiFailure('x'));
      final line = FakeDeviceLine(paired: true, deviceId: 'dev1');
      await boxed(api, line).read(deviceLineControllerProvider).ensure();
      expect(api.calls, isEmpty);
      expect(line.log, <String>['start']);
    });

    test('a site that refuses the pairing (the app connection is off) leaves the phone unpaired and nothing throws', () async {
      final api = FakeApi()..server = (m, p, q, b) async => const Err<Map<String, dynamic>>(ApiFailure('off', status: 404));
      final line = FakeDeviceLine();
      await boxed(api, line).read(deviceLineControllerProvider).ensure();
      expect(line.log, isEmpty);
    });

    test('signing out takes the phone off the person\'s devices and stops the line', () async {
      final api = FakeApi()..server = (m, p, q, b) async => const Ok<Map<String, dynamic>>(<String, dynamic>{});
      final line = FakeDeviceLine(paired: true, deviceId: 'dev1');
      await boxed(api, line).read(deviceLineControllerProvider).unpair();
      expect(api.calls, <String>['DELETE /api/me/app-devices/dev1']);
      expect(line.log, <String>['stop']);
      expect(line.paired, isFalse);
    });

    test('an offline site cannot be told, but the key is still forgotten on the phone', () async {
      final api = FakeApi();
      final line = FakeDeviceLine(paired: true, deviceId: 'dev1');
      await boxed(api, line).read(deviceLineControllerProvider).unpair();
      expect(line.log, <String>['stop']);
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
  });
}
