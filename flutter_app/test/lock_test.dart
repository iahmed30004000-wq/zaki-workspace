import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zaki_workspace/src/i18n/i18n.dart';
import 'package:zaki_workspace/src/lock/app_lock.dart';
import 'package:zaki_workspace/src/lock/lock_gate.dart';

import 'support/fakes.dart';

ProviderContainer container(Rig r) {
  final c = ProviderContainer(overrides: r.overrides);
  addTearDown(c.dispose);
  return c;
}

void main() {
  test('the rule: only an enabled lock closes, and only after five minutes away', () {
    expect(shouldLock(enabled: true, away: const Duration(minutes: 5)), isTrue);
    expect(shouldLock(enabled: true, away: const Duration(minutes: 4, seconds: 59)), isFalse);
    expect(shouldLock(enabled: false, away: const Duration(hours: 3)), isFalse);
    expect(shouldLock(enabled: true, away: null), isFalse);
  });

  test('off by default: the app opens unlocked', () async {
    final c = container(rig());
    await c.read(appLockProvider.notifier).load();
    final s = c.read(appLockProvider);
    expect(s.loaded, isTrue);
    expect(s.enabled, isFalse);
    expect(s.locked, isFalse);
  });

  test('on: the app starts locked, and the phone\'s prompt opens it', () async {
    final r = rig(lock: MemoryLockStore(true));
    final c = container(r);
    await c.read(appLockProvider.notifier).load();
    expect(c.read(appLockProvider).locked, isTrue);
    expect(await c.read(appLockProvider.notifier).unlock(reason: 'x'), isTrue);
    expect(c.read(appLockProvider).locked, isFalse);
  });

  test('a prompt that is not passed keeps it locked and says so', () async {
    final r = rig(lock: MemoryLockStore(true), auth: FakeAuthenticator(accepts: false));
    final c = container(r);
    await c.read(appLockProvider.notifier).load();
    expect(await c.read(appLockProvider.notifier).unlock(reason: 'x'), isFalse);
    expect(c.read(appLockProvider).locked, isTrue);
    expect(c.read(appLockProvider).failed, isTrue);
  });

  test('turning it on needs a phone that has a lock, and proves it works once (nobody locks themselves out)', () async {
    final none = rig(auth: FakeAuthenticator(isAvailable: false));
    expect(await container(none).read(appLockProvider.notifier).setEnabled(true, reason: 'x'), isFalse);
    expect(none.lock.on, isFalse);

    final failing = rig(auth: FakeAuthenticator(accepts: false));
    expect(await container(failing).read(appLockProvider.notifier).setEnabled(true, reason: 'x'), isFalse);
    expect(failing.lock.on, isFalse);

    final ok = rig();
    final c = container(ok);
    expect(await c.read(appLockProvider.notifier).setEnabled(true, reason: 'x'), isTrue);
    expect(ok.lock.on, isTrue);
    expect(c.read(appLockProvider).enabled, isTrue);
    expect(c.read(appLockProvider).locked, isFalse);
    // turning it off needs no prompt
    ok.auth.prompts = 0;
    expect(await c.read(appLockProvider.notifier).setEnabled(false, reason: 'x'), isTrue);
    expect(ok.auth.prompts, 0);
    expect(ok.lock.on, isFalse);
  });

  test('coming back after five minutes closes it; after four it does not', () async {
    final r = rig(lock: MemoryLockStore(true));
    final c = container(r);
    final lock = c.read(appLockProvider.notifier);
    await lock.load();
    await lock.unlock(reason: 'x');
    final t0 = DateTime(2026, 12, 6, 10);
    lock.wentToBackground(t0);
    lock.cameBack(t0.add(const Duration(minutes: 4)));
    expect(c.read(appLockProvider).locked, isFalse);
    lock.wentToBackground(t0);
    lock.cameBack(t0.add(const Duration(minutes: 5)));
    expect(c.read(appLockProvider).locked, isTrue);
  });

  test('the first time the app left the screen counts: a second «left» does not push it later', () async {
    final c = container(rig(lock: MemoryLockStore(true)));
    final lock = c.read(appLockProvider.notifier);
    await lock.load();
    await lock.unlock(reason: 'x');
    final t0 = DateTime(2026, 12, 16, 10);
    lock.wentToBackground(t0); // «hidden»
    lock.wentToBackground(t0.add(const Duration(minutes: 4, seconds: 30))); // «paused» a moment later
    lock.cameBack(t0.add(const Duration(minutes: 5)));
    expect(c.read(appLockProvider).locked, isTrue);
  });

  group('the lock on the Windows program', () {
    test('its words speak of Windows Hello and the program; elsewhere of the fingerprint', () {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      expect(lockWord('reason'), tr('applock.windows.reason'));
      expect(lockWord('switch_hint'), tr('applock.windows.switch_hint'));
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      expect(lockWord('reason'), tr('applock.reason'));
      expect(lockWord('unlock'), tr('applock.unlock'));
      debugDefaultTargetPlatformOverride = null;
    });

    testWidgets('a hidden window counts as going away on Windows (the program never gets «paused»), not on the phone', (tester) async {
      Future<_Counting> run(TargetPlatform platform) async {
        debugDefaultTargetPlatformOverride = platform;
        final counting = _Counting();
        await tester.pumpWidget(ProviderScope(
          key: UniqueKey(),
          overrides: <Override>[...rig().overrides, appLockProvider.overrideWith(() => counting)],
          child: const MaterialApp(home: LockGate(child: Text('app'))),
        ));
        await tester.pump();
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
        await tester.pump();
        return counting;
      }

      try {
        expect((await run(TargetPlatform.windows)).went, 1);
        expect((await run(TargetPlatform.android)).went, 0, reason: 'the phone waits for «paused»');
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });

    testWidgets('a lock that is closed while the window is hidden asks nothing until the window is back (no Windows Hello over nothing at sign-in)', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      try {
        final r = rig(lock: MemoryLockStore(true));
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
        await tester.pumpWidget(ProviderScope(overrides: r.overrides, child: const MaterialApp(home: LockGate(child: Text('app')))));
        await tester.pumpAndSettle();
        expect(r.auth.prompts, 0, reason: 'started hidden: locked, and silent');
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
        await tester.pumpAndSettle();
        expect(r.auth.prompts, 1, reason: 'shown: it asks once');
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });
  });
}

/// The lock, counting how often the app left the screen.
class _Counting extends AppLockController {
  int went = 0;

  @override
  void wentToBackground([DateTime? at]) {
    went++;
    super.wentToBackground(at);
  }
}
