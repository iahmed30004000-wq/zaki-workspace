import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zaki_workspace/src/app.dart';
import 'package:zaki_workspace/src/net/api_result.dart';
import 'package:zaki_workspace/src/net/models.dart';
import 'package:zaki_workspace/src/theme/zk_theme.dart';

import 'support/chat_fixtures.dart';
import 'support/fakes.dart';

class FakeThemeServer {
  FakeThemeServer(this.api) {
    final next = api.server;
    api.server = (method, path, query, body) async {
      if (path == '/api/me/theme') {
        calls.add((body as Map)['theme'] as String);
        if (refuse != null) return Err<Map<String, dynamic>>(refuse!);
        return Ok(<String, dynamic>{'ok': true, 'theme': body['theme']});
      }
      if (next == null) return Err<Map<String, dynamic>>(offlineFailure('appshell.net.offline'));
      return next(method, path, query, body);
    };
  }

  final FakeApi api;
  ApiFailure? refuse;
  final List<String> calls = <String>[];
}

Future<({FakeThemeServer server, ProviderContainer container})> openAccount(WidgetTester tester) async {
  final api = FakeApi(signedIn: true);
  final chat = FakeChatServer(api);
  chat.rows = <Map<String, dynamic>>[row('dm1', title: 'سارة')];
  final server = FakeThemeServer(api);
  final r = rig(api: api);
  tester.view.physicalSize = const Size(800, 4400);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(overrides: r.overrides, child: const ZakiApp()));
  await tester.pumpAndSettle();
  for (final k in <String>['nav-me', 'home-account']) {
    if (k.startsWith('home-') && find.byKey(Key(k)).evaluate().isEmpty) {
      await tester.scrollUntilVisible(find.byKey(Key(k)), 300, scrollable: find.descendant(of: find.byType(ListView).first, matching: find.byType(Scrollable)).first);
    }
    await tester.ensureVisible(find.byKey(Key(k)));
    await tester.tap(find.byKey(Key(k)));
    await tester.pumpAndSettle();
  }
  return (server: server, container: ProviderScope.containerOf(tester.element(find.byType(ZakiApp))));
}

void main() {
  test('a saved theme replaces only the theme of the person', () {
    final me = const Me(id: 'u1', name: 'أحمد', theme: 'night').withTheme('day');
    expect(me.theme, 'day');
    expect(me.id, 'u1');
    expect(me.name, 'أحمد');
  });

  group('«المظهر»', () {
    testWidgets('every theme of the site is listed and the current one is marked', (tester) async {
      final app = await openAccount(tester);
      for (final k in <String>['night', 'day', 'islamic-epic', 'neon-coast', 'sky', 'blue-night', 'tg-night', 'tg-day']) {
        expect(find.byKey(Key('theme-$k')), findsOneWidget);
      }
      expect(app.container.read(themeKeyProvider), 'night');
      expect(find.byIcon(Icons.check_circle), findsOneWidget);
    });

    testWidgets('picking one saves it on the site and the app follows at once', (tester) async {
      final app = await openAccount(tester);
      await tester.tap(find.byKey(const Key('theme-day')));
      await tester.pumpAndSettle();
      expect(app.server.calls, <String>['day']);
      expect(app.container.read(themeKeyProvider), 'day');
    });

    testWidgets('a refusal keeps the theme as it was and says why', (tester) async {
      final app = await openAccount(tester);
      app.server.refuse = failureOf(500, '{"error":"server","message":"errors.generic"}');
      await tester.tap(find.byKey(const Key('theme-day')));
      await tester.pumpAndSettle();
      expect(app.container.read(themeKeyProvider), 'night');
      expect(find.byType(SnackBar), findsOneWidget);
    });
  });
}
