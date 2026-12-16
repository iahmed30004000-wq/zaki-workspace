import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zaki_workspace/src/app.dart';
import 'package:zaki_workspace/src/auth/browser_sign_in.dart';
import 'package:zaki_workspace/src/auth/session.dart';
import 'package:zaki_workspace/src/i18n/i18n.dart';
import 'package:zaki_workspace/src/net/api_result.dart';

import 'golden/support/shots.dart';
import 'support/fakes.dart';

/// «ادخل من المتصفح» on the desktop program: the site hands the program a one-time code at a loopback address, and PKCE ties it to this program.
class _Site implements WorkspaceApiCalls {
  final List<Map<String, Object?>> exchanges = <Map<String, Object?>>[];
  ApiResult<Map<String, dynamic>> answer = const Ok<Map<String, dynamic>>(<String, dynamic>{'ok': true});

  @override
  Future<ApiResult<Map<String, dynamic>>> exchange(Map<String, Object?> body) async {
    exchanges.add(body);
    return answer;
  }
}

/// The "browser": reads the address the program opened, as the site's page would, and sends the person back to the program's own address.
Future<bool> Function(String) browserThat(Future<void> Function(Uri asked) then) => (String url) async {
      unawaited(then(Uri.parse(url)));
      return true;
    };

Future<int> get(String url, {Map<String, String>? headers}) async {
  final c = HttpClient();
  try {
    final r = await (await c.getUrl(Uri.parse(url))).close();
    await r.drain<void>();
    return r.statusCode;
  } finally {
    c.close(force: true);
  }
}

/// A stand-in for the program's wait: the test says when and how it ends.
class _Waiting implements BrowserSignIn {
  Completer<BrowserSignInEnd> end = Completer<BrowserSignInEnd>();
  Completer<BrowserSignInEnd>? next;

  @override
  Future<BrowserSignInEnd> run() {
    final n = next;
    if (n != null) {
      end = n;
      next = null;
    }
    return end.future;
  }

  @override
  void cancel() {
    if (!end.isCompleted) end.complete(BrowserSignInEnd.cancelled);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  // the test binding answers every HttpClient with a canned 400; the loopback is a real socket on this machine, so this file talks to it for real
  setUpAll(() => HttpOverrides.global = null);

  group('the program asks the site to sign the person in', () {
    test('the address the browser opens carries only the challenge, a state and the loopback address — never the verifier', () async {
      Uri? asked;
      final site = _Site();
      final s = BrowserSignIn(api: site, baseUrl: 'https://workspace.example', openBrowser: browserThat((u) async {
        asked = u;
        await get('${u.queryParameters['redirect']}?error=access_denied&state=${u.queryParameters['state']}');
      }));
      expect(await s.run(), BrowserSignInEnd.denied);
      expect(asked!.origin, 'https://workspace.example');
      expect(asked!.path, '/app-sign-in');
      expect(asked!.queryParameters['client'], 'windows');
      expect(asked!.queryParameters['challenge'], matches(RegExp(r'^[A-Za-z0-9_-]{43}$')));
      expect(asked!.queryParameters['state'], matches(RegExp(r'^[A-Za-z0-9_-]{16,128}$')));
      expect(asked!.queryParameters['redirect'], matches(RegExp(r'^http://127\.0\.0\.1:\d{4,5}/callback$')));
      expect(asked!.queryParameters.keys.toSet(), <String>{'challenge', 'redirect', 'state', 'client'});
      expect(site.exchanges, isEmpty);
    });

    test('the code comes back with the state: the program trades it, showing the verifier whose SHA-256 is the challenge, and is signed in', () async {
      final site = _Site();
      Uri? asked;
      final s = BrowserSignIn(api: site, baseUrl: 'https://workspace.example', openBrowser: browserThat((u) async {
        asked = u;
        expect(await get('${u.queryParameters['redirect']}?code=ONE-TIME-CODE&state=${u.queryParameters['state']}'), 200);
      }));
      expect(await s.run(), BrowserSignInEnd.signedIn);
      expect(site.exchanges, hasLength(1));
      final body = site.exchanges.single;
      expect(body['code'], 'ONE-TIME-CODE');
      expect(body['redirect'], asked!.queryParameters['redirect']);
      expect(BrowserSignIn.challengeOf(body['verifier']! as String), asked!.queryParameters['challenge']);
      expect(body['verifier'], isNot(asked!.queryParameters['challenge']));
    });

    test('a callback with the wrong state, the wrong path or from a wrong Host trades nothing; the page of a good one speaks in the app\'s words', () async {
      final site = _Site();
      final s = BrowserSignIn(api: site, baseUrl: 'https://workspace.example', openBrowser: browserThat((u) async {
        final base = u.queryParameters['redirect']!;
        expect(await get('$base?code=EVIL&state=another-state-0000000000'), 404);
        expect(await get('${base.replaceFirst('/callback', '/other')}?code=EVIL&state=${u.queryParameters['state']}'), 404);
        expect(await get('$base?state=${u.queryParameters['state']}'), 400);
        // the right one, and its page
        final c = HttpClient();
        final r = await (await c.getUrl(Uri.parse('$base?code=GOOD&state=${u.queryParameters['state']}'))).close();
        final html = await utf8.decodeStream(r);
        c.close(force: true);
        expect(r.statusCode, 200);
        expect(html, contains(tr('appsignin.done')));
        expect(r.headers.value('cache-control'), 'no-store');
      }));
      expect(await s.run(), BrowserSignInEnd.signedIn);
      expect(site.exchanges.map((e) => e['code']), <Object?>['GOOD']);
    });

    test('«رفض الموقع الرمز»: a refused trade is a failure, never a sign-in', () async {
      final site = _Site()..answer = Err<Map<String, dynamic>>(offlineFailure('appshell.net.offline'));
      final s = BrowserSignIn(api: site, baseUrl: 'https://workspace.example', openBrowser: browserThat((u) async {
        await get('${u.queryParameters['redirect']}?code=C&state=${u.queryParameters['state']}');
      }));
      expect(await s.run(), BrowserSignInEnd.failed);
    });

    test('no browser: said at once; nobody comes back: it times out; «إلغاء» ends the wait — and the port is closed after every end', () async {
      final site = _Site();
      expect(await BrowserSignIn(api: site, baseUrl: 'https://workspace.example', openBrowser: (_) async => false).run(), BrowserSignInEnd.noBrowser);
      expect(await BrowserSignIn(api: site, baseUrl: 'https://workspace.example', openBrowser: (_) async => true, wait: const Duration(milliseconds: 80)).run(), BrowserSignInEnd.timedOut);
      late BrowserSignIn s;
      String? redirect;
      s = BrowserSignIn(api: site, baseUrl: 'https://workspace.example', openBrowser: browserThat((u) async {
        redirect = u.queryParameters['redirect'];
        s.cancel();
      }));
      expect(await s.run(), BrowserSignInEnd.cancelled);
      await expectLater(get('${redirect!}?code=C&state=x'), throwsA(isA<SocketException>()));
      expect(site.exchanges, isEmpty);
    });
  });

  group('the sign-in screen of the desktop program', () {
    Future<(Rig, ProviderContainer)> open(WidgetTester tester, {required bool desktop, BrowserSignIn? via, FakeApi? api}) async {
      final r = rig(api: api);
      asPhone(tester);
      await tester.pumpWidget(ProviderScope(
        overrides: [...r.overrides, browserSignInAvailableProvider.overrideWithValue(desktop), if (via != null) browserSignInProvider.overrideWithValue(via)],
        child: const ZakiApp(),
      ));
      await tester.pumpAndSettle();
      return (r, ProviderScope.containerOf(tester.element(find.byType(ZakiApp))));
    }

    testWidgets('the phone shows only the e-mail and the password; the desktop shows «ادخل من المتصفح» first and keeps the old way under it', (tester) async {
      await open(tester, desktop: false);
      expect(find.byKey(const Key('browser-sign-in')), findsNothing);
      expect(find.byKey(const Key('identifier')), findsOneWidget);
      await open(tester, desktop: true);
      expect(find.byKey(const Key('browser-sign-in')), findsOneWidget);
      expect(find.text(tr('appsignin.app.button')), findsOneWidget);
      expect(find.text(tr('appsignin.app.or')), findsOneWidget);
      expect(find.byKey(const Key('identifier')), findsOneWidget, reason: 'the e-mail and the password stay as the way back');
    });

    testWidgets('pressing it waits for the browser (with «إلغاء»); the site handing the session over opens the app', (tester) async {
      final api = FakeApi();
      final via = _Waiting();
      await open(tester, desktop: true, via: via, api: api);
      await tester.tap(find.byKey(const Key('browser-sign-in')));
      await tester.pump();
      expect(find.byKey(const Key('browser-waiting')), findsOneWidget);
      expect(find.text(tr('appsignin.app.waiting')), findsOneWidget);
      expect(find.byKey(const Key('browser-cancel')), findsOneWidget);
      api.signedIn = true;
      via.end.complete(BrowserSignInEnd.signedIn);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('door-title')), findsNothing, reason: 'signed in: the door is gone');
      expect(api.calls, contains('me'));
    });

    testWidgets('«إلغاء» stops the wait and brings the button back; a refusal or a timeout is said in words', (tester) async {
      final via = _Waiting();
      await open(tester, desktop: true, via: via);
      await tester.tap(find.byKey(const Key('browser-sign-in')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('browser-cancel')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('browser-sign-in')), findsOneWidget);
      expect(find.byKey(const Key('browser-waiting')), findsNothing);
      via.next = Completer<BrowserSignInEnd>();
      await tester.tap(find.byKey(const Key('browser-sign-in')));
      await tester.pump();
      via.end.complete(BrowserSignInEnd.timedOut);
      await tester.pumpAndSettle();
      expect(find.text(tr('appsignin.app.timeout')), findsOneWidget);
    });
  });

  group('the program stays signed in by itself', () {
    test('at start the site is asked to push the session forward (desktop only), and a refusal returns the person to the sign-in', () async {
      final api = FakeApi(signedIn: true)
        ..server = (method, path, query, body) async {
          if (path == '/api/auth/app-sign-in/renew') return Err<Map<String, dynamic>>(failureOf(401, '{"error":"auth.required"}'));
          return const Ok<Map<String, dynamic>>(<String, dynamic>{});
        };
      final r = rig(api: api);
      final c = ProviderContainer(overrides: [...r.overrides, browserSignInAvailableProvider.overrideWithValue(true)]);
      addTearDown(c.dispose);
      c.read(sessionProvider);
      await settle(c);
      await settle(c);
      expect(api.calls, contains('POST /api/auth/app-sign-in/renew'));
      expect(c.read(sessionProvider).gate, Gate.signedOut);
    });

    test('a phone never asks', () async {
      final api = FakeApi(signedIn: true);
      final c = ProviderContainer(overrides: [...rig(api: api).overrides, browserSignInAvailableProvider.overrideWithValue(false)]);
      addTearDown(c.dispose);
      c.read(sessionProvider);
      await settle(c);
      expect(api.calls.where((x) => x.contains('app-sign-in')), isEmpty);
    });
  });
}
