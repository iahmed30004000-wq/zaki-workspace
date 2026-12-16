import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../net/api_result.dart';
import '../net/models.dart';
import '../providers.dart';
import '../crash/crash_reporter.dart';
import '../device/device_line.dart';
import 'browser_sign_in.dart';

/// «ادخل من المتصفح» (and the session that renews itself) is the desktop program's way in: the phone keeps the e-mail and the password only.
final browserSignInAvailableProvider = Provider<bool>((ref) => Platform.isWindows);

/// The program's side of the browser sign-in: the real one opens the default browser; a test hands in a stand-in.
final browserSignInProvider = Provider<BrowserSignIn>((ref) => BrowserSignIn(api: SiteApiCalls(ref), baseUrl: ref.read(appConfigProvider).baseUrl, openBrowser: openInDefaultBrowser));

/// How often a running desktop program asks the site to push its session forward (the site keeps it for weeks; this keeps it from ever running out
/// while the program is used).
const Duration sessionRenewEvery = Duration(hours: 12);

/// Where the person stands: the session not read from the phone yet (the splash stays) · not signed in · signed in but owing the onboarding · in.
enum Gate { starting, signedOut, onboarding, inside }

class SessionState {
  const SessionState({this.gate = Gate.starting, this.me, this.endedBecause});

  final Gate gate;
  final Me? me;

  /// Why the last session ended, shown once on the sign-in screen.
  final String? endedBecause;

  SessionState copyWith({Gate? gate, Me? me, String? endedBecause, bool clearEnded = false}) =>
      SessionState(gate: gate ?? this.gate, me: me ?? this.me, endedBecause: clearEnded ? null : (endedBecause ?? this.endedBecause));
}

/// WHO IS SIGNED IN, and everything that follows from it. The session is the site's own cookie (kept encrypted by the cookie storage); the profile comes
/// from `/api/me`. Any 401 from any screen comes to [expired] and the app returns to the sign-in screen saying why. Offline at start keeps the person in:
/// the screens say so, and the app opens (F1 will show the saved copy).
class SessionController extends Notifier<SessionState> {
  @override
  SessionState build() {
    unawaited(Future<void>.microtask(_start));
    return const SessionState();
  }

  Future<void> _start() async {
    final signedIn = await ref.read(workspaceApiProvider).hasSession();
    if (!ref.mounted) return;
    // a sign-in that got there first wins
    if (state.gate != Gate.starting) return;
    state = state.copyWith(gate: signedIn ? Gate.inside : Gate.signedOut);
    if (signedIn) {
      await refresh();
      if (ref.mounted) _keepRenewing();
    }
  }

  Timer? _renewer;

  /// The desktop program stays signed in by itself: now, and every [sessionRenewEvery] while it runs, the site is asked to push the session forward.
  /// The site refuses a session that was ended (from «الأجهزة»), and that refusal is the ordinary 401 the next call turns into the sign-in screen.
  void _keepRenewing() {
    if (!ref.read(browserSignInAvailableProvider) || _renewer != null) return;
    unawaited(_renew());
    _renewer = Timer.periodic(sessionRenewEvery, (_) => unawaited(_renew()));
    ref.onDispose(() => _renewer?.cancel());
  }

  void _stopRenewing() {
    _renewer?.cancel();
    _renewer = null;
  }

  Future<void> _renew() async {
    if (state.gate != Gate.inside && state.gate != Gate.onboarding) return;
    final r = await ref.read(workspaceApiProvider).sendJson('POST', '/api/auth/app-sign-in/renew');
    if (ref.mounted && r is Err<Map<String, dynamic>> && r.failure.signedOut) await expired(r.failure);
  }

  /// «ادخل من المتصفح»: the person signs in on the site, in their own browser; this waits for the site to hand the program its session.
  Future<BrowserSignInEnd> signInWithBrowser() async {
    final end = await ref.read(browserSignInProvider).run();
    if (!ref.mounted || end != BrowserSignInEnd.signedIn) return end;
    state = state.copyWith(clearEnded: true);
    await refresh();
    if (state.gate == Gate.signedOut || state.gate == Gate.starting) state = state.copyWith(gate: Gate.inside);
    if (ref.mounted) _keepRenewing();
    return end;
  }

  /// The person gave up waiting (or typed the password after all).
  void cancelBrowserSignIn() => ref.read(browserSignInProvider).cancel();

  /// The person's theme was saved on the site: the phone follows it at once (the theme listener reads `me.theme`).
  void rememberTheme(String key) {
    final me = state.me;
    if (me != null) state = state.copyWith(me: me.withTheme(key));
  }

  /// Reads who the person is (at start and after the onboarding). Offline keeps them signed in.
  Future<ApiResult<Me>> refresh() async {
    final r = await ref.read(workspaceApiProvider).me();
    if (!ref.mounted) return r;
    switch (r) {
      case Ok(:final value):
        state = state.copyWith(me: value, gate: value.owesOnboarding ? Gate.onboarding : Gate.inside);
        unawaited(ref.read(crashReporterProvider).uploadPending());
      case Err(:final failure):
        if (failure.signedOut) await expired(failure);
    }
    return r;
  }

  Future<ApiResult<void>> signIn(String identifier, String password) async {
    final api = ref.read(workspaceApiProvider);
    final r = await api.login(identifier, password);
    switch (r) {
      case Err(:final failure):
        return Err<void>(failure);
      case Ok():
        state = state.copyWith(clearEnded: true);
        await refresh();
        if (state.gate == Gate.signedOut || state.gate == Gate.starting) state = state.copyWith(gate: Gate.inside);
        _keepRenewing();
        return const Ok<void>(null);
    }
  }

  Future<ApiResult<void>> changePassword(String current, String next) async {
    final r = await ref.read(workspaceApiProvider).changePassword(current, next);
    if (r is Ok<void>) await refresh();
    return r;
  }

  Future<ApiResult<void>> acceptNotice() async {
    final r = await ref.read(workspaceApiProvider).acceptNotice();
    if (r is Ok<void>) await refresh();
    return r;
  }

  /// Signing out on purpose: the server is told (best effort), then nothing of this person stays on the phone.
  Future<void> signOut() async {
    _stopRenewing();
    final api = ref.read(workspaceApiProvider);
    // the phone leaves the person's devices while the session still holds (best effort), and the live line stops
    await ref.read(deviceLineControllerProvider).unpair();
    await api.logout();
    await api.clearSession();
    await _forgetCache();
    state = const SessionState(gate: Gate.signedOut);
  }

  /// The server no longer honours the session (it expired, «سجّل خروج من كل مكان», the person was suspended).
  Future<void> expired(ApiFailure failure) async {
    if (state.gate == Gate.signedOut) return;
    _stopRenewing();
    await ref.read(workspaceApiProvider).clearSession();
    await ref.read(deviceLineProvider).stop();
    await _forgetCache();
    if (!ref.mounted) return;
    state = SessionState(gate: Gate.signedOut, endedBecause: failure.message);
  }

  /// Nothing of the last person stays on the phone: the kept chat list, conversations and unsent messages go with the session.
  Future<void> _forgetCache() async {
    try {
      await ref.read(kvStoreProvider).clear();
    } catch (_) {
      // a build without a store (a test of the sign-in alone): nothing to forget
    }
  }

  /// The reason is said once.
  void consumeEndedReason() => state = state.copyWith(clearEnded: true);
}

final sessionProvider = NotifierProvider<SessionController, SessionState>(SessionController.new);
