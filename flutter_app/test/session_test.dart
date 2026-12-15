import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zaki_workspace/src/auth/password_rule.dart';
import 'package:zaki_workspace/src/auth/session.dart';
import 'package:zaki_workspace/src/i18n/i18n.dart';
import 'package:zaki_workspace/src/net/api_result.dart';
import 'package:zaki_workspace/src/net/models.dart';
import 'package:zaki_workspace/src/shell/router.dart';

import 'support/fakes.dart';

ProviderContainer container(Rig r) {
  final c = ProviderContainer(overrides: r.overrides);
  addTearDown(c.dispose);
  return c;
}

Future<SessionState> started(ProviderContainer c) async {
  c.read(sessionProvider);
  await settle(c);
  return c.read(sessionProvider);
}

void main() {
  group('the session at start', () {
    test('no cookie: signed out, nothing asked of the server', () async {
      final r = rig();
      final s = await started(container(r));
      expect(s.gate, Gate.signedOut);
      expect(r.api.calls, isNot(contains('me')));
    });

    test('a cookie: inside at once, then the profile is read', () async {
      final r = rig(api: FakeApi(signedIn: true));
      final s = await started(container(r));
      expect(s.gate, Gate.inside);
      expect(s.me?.name, 'أحمد');
    });

    test('a cookie but a temporary password: the onboarding comes first', () async {
      final api = FakeApi(signedIn: true)..meNow = const Me(id: 'u1', name: 'أحمد', mustChangePassword: true);
      final s = await started(container(rig(api: api)));
      expect(s.gate, Gate.onboarding);
    });

    test('offline at start keeps the person in (the app opens)', () async {
      final api = FakeApi(signedIn: true)..meOverride = Err(offlineFailure('appshell.net.offline'));
      final s = await started(container(rig(api: api)));
      expect(s.gate, Gate.inside);
      expect(s.me, isNull);
    });

    test('the server refusing the session (401) sends the person to sign in and says why, once', () async {
      final api = FakeApi(signedIn: true)..meOverride = Err(failureOf(401, '{"error":"auth.required"}'));
      final c = container(rig(api: api));
      final s = await started(c);
      expect(s.gate, Gate.signedOut);
      expect(s.endedBecause, tr('auth.required'));
      expect(api.calls, contains('clear'));
      c.read(sessionProvider.notifier).consumeEndedReason();
      expect(c.read(sessionProvider).endedBecause, isNull);
    });
  });

  group('signing in', () {
    test('a good sign-in opens the app', () async {
      final r = rig();
      final c = container(r);
      await started(c);
      final res = await c.read(sessionProvider.notifier).signIn('ahmad', 'pw');
      expect(res, isA<Ok<void>>());
      expect(c.read(sessionProvider).gate, Gate.inside);
      expect(r.api.calls, containsAllInOrder(['login:ahmad', 'me']));
    });

    test('a sign-in that owes the onboarding lands on the onboarding', () async {
      final api = FakeApi()..meNow = const Me(id: 'u1', name: 'أحمد', transparencyPending: true);
      final c = container(rig(api: api));
      await started(c);
      await c.read(sessionProvider.notifier).signIn('ahmad', 'pw');
      expect(c.read(sessionProvider).gate, Gate.onboarding);
    });

    test('a wrong password stays signed out with the server\'s sentence', () async {
      final api = FakeApi()..loginAnswer = Err(failureOf(401, '{"error":"invalid_credentials"}'));
      final c = container(rig(api: api));
      await started(c);
      final res = await c.read(sessionProvider.notifier).signIn('ahmad', 'bad');
      expect((res as Err<void>).failure.message, tr('invalid_credentials'));
      expect(c.read(sessionProvider).gate, Gate.signedOut);
    });

    test('the onboarding steps each call the site and the app opens when nothing is owed', () async {
      final api = FakeApi(signedIn: true)..meNow = const Me(id: 'u1', name: 'أحمد', mustChangePassword: true, transparencyPending: true);
      final c = container(rig(api: api));
      await started(c);
      expect(c.read(sessionProvider).gate, Gate.onboarding);
      await c.read(sessionProvider.notifier).changePassword('temp', 'New12345');
      expect(c.read(sessionProvider).gate, Gate.onboarding);
      await c.read(sessionProvider.notifier).acceptNotice();
      expect(c.read(sessionProvider).gate, Gate.inside);
    });

    test('a refused password keeps the person on the step with the sentence', () async {
      final api = FakeApi(signedIn: true)
        ..meNow = const Me(id: 'u1', name: 'أحمد', mustChangePassword: true)
        ..passwordAnswer = Err(failureOf(400, '{"error":"validation.failed","message":"validation.failed","details":[{"message":"password.wrong_current"}]}'));
      final c = container(rig(api: api));
      await started(c);
      final res = await c.read(sessionProvider.notifier).changePassword('x', 'New12345');
      expect((res as Err<void>).failure.message, tr('password.wrong_current'));
      expect(c.read(sessionProvider).gate, Gate.onboarding);
    });
  });

  test('signing out tells the server, forgets the cookie and returns to sign-in', () async {
    final r = rig(api: FakeApi(signedIn: true));
    final c = container(r);
    await started(c);
    await c.read(sessionProvider.notifier).signOut();
    expect(c.read(sessionProvider).gate, Gate.signedOut);
    expect(c.read(sessionProvider).me, isNull);
    expect(r.api.calls, containsAllInOrder(['logout', 'clear']));
  });

  group('the pages a person may stand on', () {
    test('every gate has exactly one home', () {
      expect(gateRedirect(Gate.starting, '/'), '/splash');
      expect(gateRedirect(Gate.starting, '/splash'), isNull);
      expect(gateRedirect(Gate.signedOut, '/'), '/sign-in');
      expect(gateRedirect(Gate.signedOut, '/onboarding'), '/sign-in');
      expect(gateRedirect(Gate.signedOut, '/sign-in'), isNull);
      expect(gateRedirect(Gate.onboarding, '/'), '/onboarding');
      expect(gateRedirect(Gate.onboarding, '/sign-in'), '/onboarding');
      expect(gateRedirect(Gate.onboarding, '/onboarding'), isNull);
      expect(gateRedirect(Gate.inside, '/splash'), '/today');
      expect(gateRedirect(Gate.inside, '/sign-in'), '/today');
      expect(gateRedirect(Gate.inside, '/onboarding'), '/today');
      expect(gateRedirect(Gate.inside, '/'), isNull);
    });
  });

  group('the new password rule (the server\'s own)', () {
    test('says the first thing wrong, in the site\'s words', () {
      expect(passwordProblem('old', 'Ab1', 'Ab1'), tr('onboarding.err_min8'));
      expect(passwordProblem('old', '12345678', '12345678'), tr('onboarding.err_letter'));
      expect(passwordProblem('old', 'abcdefgh', 'abcdefgh'), tr('onboarding.err_digit'));
      expect(passwordProblem('Abcdefg1', 'Abcdefg1', 'Abcdefg1'), tr('onboarding.err_same'));
      expect(passwordProblem('old', 'Abcdefg1', 'Abcdefg2'), tr('onboarding.err_mismatch'));
      expect(passwordProblem('old', 'Abcdefg1', 'Abcdefg1'), isNull);
    });
    test('an Arabic letter is not a letter for the rule (the server wants a Latin one)', () {
      expect(passwordProblem('old', 'كلمةسر123', 'كلمةسر123'), tr('onboarding.err_letter'));
    });
  });
}
