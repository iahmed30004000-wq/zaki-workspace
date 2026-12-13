import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zaki_workspace/src/app.dart';
import 'package:zaki_workspace/src/config/app_config.dart';
import 'package:zaki_workspace/src/i18n/i18n.dart';
import 'package:zaki_workspace/src/net/api_result.dart';
import 'package:zaki_workspace/src/net/models.dart';

import 'support/fakes.dart';

Future<void> open(WidgetTester tester, Rig r) async {
  tester.view.physicalSize = const Size(800, 1600);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(overrides: r.overrides, child: const ZakiApp()));
  await tester.pumpAndSettle();
}

/// F1a: the app now opens on the chat list; the F0 home (who I am, the lock, sign-out) is behind the list's menu button.
Future<void> openMe(WidgetTester tester, Rig r) async {
  await open(tester, r);
  await tester.tap(find.byKey(const Key('open-me')));
  await tester.pumpAndSettle();
}

Future<void> fill(WidgetTester tester, String key, String text) async {
  await tester.enterText(find.byKey(Key(key)), text);
  await tester.pump();
}

FilledButton buttonOf(WidgetTester tester) => tester.widget<FilledButton>(find.byType(FilledButton));

void main() {
  group('sign-in', () {
    testWidgets('a person with no session starts on the sign-in screen: Arabic, right to left, the button waits for both fields', (tester) async {
      await open(tester, rig());
      expect(find.text(tr('login.identifier')), findsOneWidget);
      expect(find.text(tr('auth.password')), findsOneWidget);
      expect(find.text(tr('appshell.enter')), findsOneWidget);
      expect(Directionality.of(tester.element(find.byKey(const Key('identifier')))), TextDirection.rtl);
      expect(buttonOf(tester).onPressed, isNull);
      await fill(tester, 'identifier', 'ahmad');
      expect(buttonOf(tester).onPressed, isNull);
      await fill(tester, 'password', 'pw');
      expect(buttonOf(tester).onPressed, isNotNull);
    });

    testWidgets('a wrong password says why and stays; the right one opens the app', (tester) async {
      final api = FakeApi()..loginAnswer = Err(failureOf(401, '{"error":"invalid_credentials"}'));
      await open(tester, rig(api: api));
      await fill(tester, 'identifier', 'ahmad');
      await fill(tester, 'password', 'bad');
      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();
      expect(find.text(tr('invalid_credentials')), findsOneWidget);
      expect(find.byKey(const Key('open-me')), findsNothing);

      api.loginAnswer = const Ok(LoginResult(ok: true, next: '/'));
      await fill(tester, 'password', 'good');
      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('chat-list-title')), findsOneWidget, reason: 'the app opens on the chat list');
      await tester.tap(find.byKey(const Key('open-me')));
      await tester.pumpAndSettle();
      expect(find.text('أحمد'), findsOneWidget);
      await tester.scrollUntilVisible(find.byKey(const Key('sign-out')), 300);
      expect(find.byKey(const Key('sign-out')), findsOneWidget);
    });

    testWidgets('the password is hidden until the eye is pressed', (tester) async {
      await open(tester, rig());
      TextField field() => tester.widget<TextField>(find.byKey(const Key('password')));
      expect(field().obscureText, isTrue);
      await tester.tap(find.byTooltip(tr('appshell.show_password')));
      await tester.pump();
      expect(field().obscureText, isFalse);
    });

    testWidgets('a session the server ended says so, once, on the sign-in screen', (tester) async {
      final api = FakeApi(signedIn: true)..meOverride = Err(failureOf(401, '{"error":"auth.required"}'));
      await open(tester, rig(api: api));
      expect(find.text(tr('auth.required')), findsOneWidget);
    });
  });

  group('the onboarding', () {
    testWidgets('a temporary password is changed first; a bad new one is refused on the phone before the server is asked', (tester) async {
      final api = FakeApi(signedIn: true)..meNow = const Me(id: 'u1', name: 'أحمد', mustChangePassword: true, transparencyPending: true);
      await open(tester, rig(api: api));
      expect(find.text(tr('onboarding.password_title')), findsOneWidget);
      expect(find.text(tr('onboarding.welcome', {'name': 'أحمد'})), findsOneWidget);
      expect(find.text(tr('onboarding.step', {'current': 1, 'total': 2})), findsOneWidget);
      await fill(tester, 'current', 'temp');
      await fill(tester, 'new', 'short');
      await fill(tester, 'confirm', 'short');
      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();
      expect(find.text(tr('onboarding.err_min8')), findsOneWidget);
      expect(api.calls.where((c) => c.startsWith('password')), isEmpty);
    });

    testWidgets('password then notice then the app, each step calling the site', (tester) async {
      final api = FakeApi(signedIn: true)..meNow = const Me(id: 'u1', name: 'أحمد', mustChangePassword: true, transparencyPending: true);
      await open(tester, rig(api: api));
      await fill(tester, 'current', 'temp');
      await fill(tester, 'new', 'Abcdefg1');
      await fill(tester, 'confirm', 'Abcdefg1');
      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();
      expect(api.calls, contains('password:temp>Abcdefg1'));
      expect(find.text(tr('onboarding.notice_title')), findsOneWidget);
      expect(find.text(tr('onboarding.step', {'current': 1, 'total': 1})), findsOneWidget);
      // the notice is long: under the door's logo and name its button is below the fold, and the person scrolls to it
      await tester.ensureVisible(find.byType(FilledButton));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();
      expect(api.calls, contains('notice'));
      expect(find.byKey(const Key('chat-list-title')), findsOneWidget);
    });

    testWidgets('the server\'s refusal of the current password is said as it is', (tester) async {
      final api = FakeApi(signedIn: true)
        ..meNow = const Me(id: 'u1', name: 'أحمد', mustChangePassword: true)
        ..passwordAnswer = Err(failureOf(400, '{"error":"validation.failed","message":"validation.failed","details":[{"message":"password.wrong_current"}]}'));
      await open(tester, rig(api: api));
      await fill(tester, 'current', 'wrong');
      await fill(tester, 'new', 'Abcdefg1');
      await fill(tester, 'confirm', 'Abcdefg1');
      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();
      expect(find.text(tr('password.wrong_current')), findsOneWidget);
    });
  });

  group('home', () {
    testWidgets('the experimental build says so; the real one does not', (tester) async {
      await openMe(tester, rig(api: FakeApi(signedIn: true), flavor: Flavor.next));
      expect(find.byKey(const Key('next-banner')), findsOneWidget);
    });

    testWidgets('the real build has no banner', (tester) async {
      await openMe(tester, rig(api: FakeApi(signedIn: true)));
      expect(find.byKey(const Key('next-banner')), findsNothing);
      await tester.scrollUntilVisible(find.text(tr('appshell.home_soon')), 300);
      expect(find.text(tr('appshell.home_soon')), findsOneWidget);
    });

    testWidgets('signing out returns to the sign-in screen', (tester) async {
      final r = rig(api: FakeApi(signedIn: true));
      await openMe(tester, r);
      await tester.scrollUntilVisible(find.byKey(const Key('sign-out')), 300);
      await tester.ensureVisible(find.byKey(const Key('sign-out')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('sign-out')));
      await tester.pumpAndSettle();
      expect(find.text(tr('login.identifier')), findsOneWidget);
      expect(r.api.calls, containsAllInOrder(['logout', 'clear']));
    });

    testWidgets('the lock switch needs a phone that has a lock; with one it turns on after one proof', (tester) async {
      final none = rig(api: FakeApi(signedIn: true), auth: FakeAuthenticator(isAvailable: false));
      await openMe(tester, none);
      await tester.scrollUntilVisible(find.byKey(const Key('lock-switch')), 300);
      await tester.drag(find.byType(ListView).first, const Offset(0, -200)); // clear of the bar at the bottom
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('lock-switch')));
      await tester.pumpAndSettle();
      expect(find.text(tr('applock.unavailable')), findsOneWidget);
      expect(none.lock.on, isFalse);
    });

    testWidgets('the lock switch turns on', (tester) async {
      final r = rig(api: FakeApi(signedIn: true));
      await openMe(tester, r);
      await tester.scrollUntilVisible(find.byKey(const Key('lock-switch')), 300);
      await tester.drag(find.byType(ListView).first, const Offset(0, -200)); // clear of the bar at the bottom
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('lock-switch')));
      await tester.pumpAndSettle();
      expect(r.lock.on, isTrue);
      expect(tester.widget<SwitchListTile>(find.byKey(const Key('lock-switch'))).value, isTrue);
    });
  });

  group('the lock', () {
    testWidgets('an app with the lock on starts behind it, asks the phone, and opens when the phone says yes', (tester) async {
      final r = rig(api: FakeApi(signedIn: true), lock: MemoryLockStore(true));
      await open(tester, r);
      expect(r.auth.prompts, 1);
      expect(find.text(tr('applock.title')), findsNothing, reason: 'the prompt passed: the app is open');
      expect(find.byKey(const Key('chat-list-title')), findsOneWidget);
    });

    testWidgets('when the phone says no the lock stays, with its sentence and a button to try again', (tester) async {
      final r = rig(api: FakeApi(signedIn: true), lock: MemoryLockStore(true), auth: FakeAuthenticator(accepts: false));
      await open(tester, r);
      expect(find.text(tr('applock.title')), findsOneWidget);
      expect(find.text(tr('applock.failed')), findsOneWidget);
      r.auth.accepts = true;
      await tester.tap(find.text(tr('applock.unlock')));
      await tester.pumpAndSettle();
      expect(find.text(tr('applock.title')), findsNothing);
    });
  });
}
