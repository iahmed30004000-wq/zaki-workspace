import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zaki_workspace/src/account/account_models.dart';
import 'package:zaki_workspace/src/app.dart';
import 'package:zaki_workspace/src/i18n/i18n.dart';
import 'package:zaki_workspace/src/net/api_result.dart';

import 'support/chat_fixtures.dart';
import 'support/fakes.dart';

Map<String, dynamic> sessionJson(String id, {bool current = false, String ua = 'Mozilla/5.0'}) => <String, dynamic>{'id': id, 'current': current, 'createdAt': '2026-12-10T08:00:00.000Z', 'lastSeenAt': '2026-12-13T08:00:00.000Z', 'userAgent': ua};

class FakeAccountServer {
  FakeAccountServer(this.api) {
    final next = api.server;
    api.server = (method, path, query, body) async {
      if (path.startsWith('/api/me/sessions') || path == '/api/me/logout-everywhere') {
        calls.add('$method $path');
        if (refuse != null) return Err<Map<String, dynamic>>(refuse!);
        if (path == '/api/me/sessions') return Ok(<String, dynamic>{'sessions': sessions});
        if (method == 'DELETE') {
          final id = path.split('/').last;
          sessions = <Map<String, dynamic>>[for (final s in sessions) if (s['id'] != id) s];
          return Ok(<String, dynamic>{'ok': true});
        }
        return Ok(<String, dynamic>{'ok': true});
      }
      if (path == '/api/me/last-seen') {
        calls.add('$method $path');
        if (lastSeenOff) return Err<Map<String, dynamic>>(failureOf(404, '{"error":"not_found","message":"features.off"}'));
        if (method == 'PATCH') hide = (body as Map)['hide'] == true;
        return Ok(<String, dynamic>{'hide': hide});
      }
      if (next == null) return Err<Map<String, dynamic>>(offlineFailure('appshell.net.offline'));
      return next(method, path, query, body);
    };
  }

  final FakeApi api;
  ApiFailure? refuse;
  bool hide = false;
  bool lastSeenOff = false;
  final List<String> calls = <String>[];
  List<Map<String, dynamic>> sessions = <Map<String, dynamic>>[sessionJson('s1', current: true, ua: 'Dart/3.14 (dart:io)'), sessionJson('s2')];
}

Future<({FakeApi api, FakeAccountServer server})> openApp(WidgetTester tester) async {
  final api = FakeApi(signedIn: true);
  final chat = FakeChatServer(api);
  chat.rows = <Map<String, dynamic>>[row('dm1', title: 'سارة')];
  final server = FakeAccountServer(api);
  final r = rig(api: api);
  tester.view.physicalSize = const Size(800, 1600);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(overrides: r.overrides, child: const ZakiApp()));
  await tester.pumpAndSettle();
  return (api: api, server: server);
}

Future<void> tapKey(WidgetTester tester, String key) async {
  if (key == 'everywhere' && find.byKey(Key(key)).evaluate().isEmpty) {
    await tester.scrollUntilVisible(find.byKey(Key(key)), 300, scrollable: find.descendant(of: find.byKey(const Key('account-body')), matching: find.byType(Scrollable)).first);
  }
  await tester.ensureVisible(find.byKey(Key(key)));
  if (key == 'everywhere') {
    await tester.drag(find.byKey(const Key('account-body')), const Offset(0, -300));
    await tester.pump();
  }
  await tester.tap(find.byKey(Key(key)));
  await tester.pumpAndSettle();
}

Future<void> openAccount(WidgetTester tester) async {
  await tapKey(tester, 'nav-me');
  await tapKey(tester, 'home-account');
}

void main() {
  test('a device of the app is told from a browser by its hint', () {
    expect(DeviceSession(sessionJson('a', ua: 'Dart/3.14 (dart:io)')).fromApp, isTrue);
    expect(DeviceSession(sessionJson('b', ua: 'Mozilla/5.0 (Windows)')).fromApp, isFalse);
    expect(DeviceSession(<String, dynamic>{'id': 'c'}).fromApp, isFalse);
  });

  group('«حسابي»', () {
    testWidgets('who I am and the devices signed in, this one marked', (tester) async {
      await openApp(tester);
      await openAccount(tester);
      expect(find.byKey(const Key('account-me')), findsOneWidget);
      expect(find.text('أحمد'), findsWidgets);
      expect(find.descendant(of: find.byKey(const Key('session-s1')), matching: find.text(tr('settingsMe.v.sessions.current'))), findsOneWidget);
      expect(find.byKey(const Key('session-s2')), findsOneWidget);
    });

    testWidgets('ending another device goes through the site and the list is read again', (tester) async {
      final app = await openApp(tester);
      await openAccount(tester);
      await tapKey(tester, 'session-end-s2');
      expect(app.server.calls, contains('DELETE /api/me/sessions/s2'));
      expect(find.byKey(const Key('session-s2')), findsNothing);
      expect(find.byKey(const Key('session-s1')), findsOneWidget);
    });

    testWidgets('ending THIS device asks first and then signs the phone out', (tester) async {
      final app = await openApp(tester);
      await openAccount(tester);
      await tapKey(tester, 'session-end-s1');
      expect(find.text(tr('settingsMe.v.sessions.confirm')), findsOneWidget);
      await tapKey(tester, 'confirm-cancel');
      expect(app.server.calls.where((c) => c.startsWith('DELETE')), isEmpty);
      await tapKey(tester, 'session-end-s1');
      await tapKey(tester, 'confirm-ok');
      expect(app.server.calls, contains('DELETE /api/me/sessions/s1'));
      expect(app.api.calls, contains('logout'));
      expect(find.byKey(const Key('account-body')), findsNothing);
    });

    testWidgets('«اطلع من كل الأجهزة» shows the warning and its fix, asks, then signs out', (tester) async {
      final app = await openApp(tester);
      await openAccount(tester);
      expect(find.byKey(const Key('everywhere-warn')), findsOneWidget);
      expect(find.textContaining(tr('settingsMe.v.everywhere.fix')), findsOneWidget);
      await tapKey(tester, 'everywhere');
      await tapKey(tester, 'confirm-cancel');
      expect(app.server.calls.where((c) => c.contains('logout-everywhere')), isEmpty);
      await tapKey(tester, 'everywhere');
      await tapKey(tester, 'confirm-ok');
      expect(app.server.calls, contains('POST /api/me/logout-everywhere'));
      expect(app.api.calls, contains('logout'));
    });

    testWidgets('a refusal of ending a device says so and changes nothing', (tester) async {
      final app = await openApp(tester);
      await openAccount(tester);
      app.server.refuse = failureOf(404, '{"error":"not_found","message":"session.not_found"}');
      await tapKey(tester, 'session-end-s2');
      expect(find.text(tr('settingsMe.v.sessions.failed')), findsOneWidget);
    });

    testWidgets('the new password is checked here first, then the site checks the old one', (tester) async {
      final app = await openApp(tester);
      await openAccount(tester);
      await tapKey(tester, 'password-open');
      await tester.enterText(find.byKey(const Key('pw-current')), 'old-pass-1');
      await tester.enterText(find.byKey(const Key('pw-new')), 'short');
      await tester.enterText(find.byKey(const Key('pw-confirm')), 'short');
      await tapKey(tester, 'pw-save');
      expect(find.text(tr('onboarding.err_min8')), findsOneWidget);
      expect(app.api.calls.where((c) => c.startsWith('password:')), isEmpty);

      app.api.passwordAnswer = Err<void>(failureOf(400, '{"error":"validation","message":"password.wrong_current"}'));
      await tester.enterText(find.byKey(const Key('pw-new')), 'newpass123');
      await tester.enterText(find.byKey(const Key('pw-confirm')), 'newpass123');
      await tapKey(tester, 'pw-save');
      expect(find.text(tr('password.wrong_current')), findsOneWidget);

      app.api.passwordAnswer = const Ok<void>(null);
      await tapKey(tester, 'pw-save');
      expect(app.api.calls, contains('password:old-pass-1>newpass123'));
      expect(find.text(tr('profile.passwordChanged')), findsOneWidget);
      expect(find.byKey(const Key('pw-current')), findsNothing, reason: 'the form closes and forgets what was typed');
    });
  });

  group('last seen', () {
    testWidgets('the switch is the person\'s own choice, the warning and its fix are drawn with it, and it is sent to the site', (tester) async {
      final o = await openApp(tester);
      await openAccount(tester);
      expect(find.byKey(const Key('last-seen-warning')), findsOneWidget);
      expect(find.byKey(const Key('last-seen-fix')), findsOneWidget);
      await tapKey(tester, 'last-seen-hide');
      expect(o.server.hide, isTrue);
      expect(tester.widget<SwitchListTile>(find.byKey(const Key('last-seen-hide'))).value, isTrue);
      expect(find.text(tr('lastSeen.hide.saved')), findsOneWidget);
    });

    testWidgets('when the company switched the feature off nothing about it is drawn', (tester) async {
      final o = await openApp(tester);
      o.server.lastSeenOff = true;
      await openAccount(tester);
      expect(find.byKey(const Key('last-seen-hide')), findsNothing);
      expect(find.byKey(const Key('last-seen-warning')), findsNothing);
    });
  });
}
