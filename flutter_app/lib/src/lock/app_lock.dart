import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../i18n/i18n.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';

import '../providers.dart';

/// A word of the lock: on Windows it speaks of Windows Hello (or the sign-in code) and the program, elsewhere of the fingerprint (or the screen lock) and the app.
String lockWord(String key) => tr(defaultTargetPlatform == TargetPlatform.windows ? 'applock.windows.$key' : 'applock.$key');

/// How long the app may stay in the background before the lock closes again (the Kotlin app's rule: five minutes).
const Duration lockAfter = Duration(minutes: 5);

/// Pure: should the lock close on coming back? [away] is how long the app was in the background (null: it never went).
bool shouldLock({required bool enabled, required Duration? away}) => enabled && away != null && away >= lockAfter;

/// The phone's fingerprint or screen lock. An interface, so the rule above and the screens are tested without a phone.
abstract class Authenticator {
  Future<bool> available();
  Future<bool> authenticate(String reason);
}

class LocalAuthenticator implements Authenticator {
  LocalAuthenticator([LocalAuthentication? auth]) : _auth = auth ?? LocalAuthentication();
  final LocalAuthentication _auth;

  @override
  Future<bool> available() async {
    try {
      return await _auth.isDeviceSupported();
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> authenticate(String reason) async {
    try {
      return await _auth.authenticate(localizedReason: reason, persistAcrossBackgrounding: true);
    } catch (_) {
      return false;
    }
  }
}

/// Whether the lock is on, kept on the phone only (the site is not asked anything).
abstract class LockStore {
  Future<bool> enabled();
  Future<void> setEnabled(bool on);
}

class SecureLockStore implements LockStore {
  SecureLockStore([FlutterSecureStorage? store]) : _store = store ?? const FlutterSecureStorage();
  static const String _key = 'zk_lock_enabled';
  final FlutterSecureStorage _store;

  @override
  Future<bool> enabled() async => (await _store.read(key: _key)) == '1';

  @override
  Future<void> setEnabled(bool on) => on ? _store.write(key: _key, value: '1') : _store.delete(key: _key);
}

class AppLockState {
  const AppLockState({this.loaded = false, this.enabled = false, this.locked = false, this.failed = false});
  final bool loaded;
  final bool enabled;
  final bool locked;

  /// the last try did not open it (said once on the lock screen)
  final bool failed;

  AppLockState copyWith({bool? loaded, bool? enabled, bool? locked, bool? failed}) =>
      AppLockState(loaded: loaded ?? this.loaded, enabled: enabled ?? this.enabled, locked: locked ?? this.locked, failed: failed ?? this.failed);
}

/// THE OPTIONAL LOCK («قفل التطبيق»), OFF until the person turns it on («المزيد»). When on, the app opens to a lock that only the phone's fingerprint (or its screen lock, or on Windows Windows Hello or the sign-in code) opens — after a cold start and
/// after [lockAfter] in the background. It is local. ⚠️ Not proven on an emulator: «مش مفحوص على جوال حقيقي» until it is tried on a real phone.
class AppLockController extends Notifier<AppLockState> {
  DateTime? _wentAt;

  @override
  AppLockState build() => const AppLockState();

  /// Reads the setting at start: when it is on, the app starts locked.
  Future<void> load() async {
    final on = await ref.read(lockStoreProvider).enabled();
    if (!ref.mounted) return;
    state = AppLockState(loaded: true, enabled: on, locked: on);
  }

  /// The person turns it on or off. Turning it on needs the phone to have a lock, and proves it works once, so nobody locks themselves out.
  Future<bool> setEnabled(bool on, {required String reason}) async {
    final auth = ref.read(authenticatorProvider);
    if (on) {
      if (!await auth.available()) return false;
      if (!await auth.authenticate(reason)) return false;
    }
    await ref.read(lockStoreProvider).setEnabled(on);
    if (!ref.mounted) return true;
    state = state.copyWith(enabled: on, locked: false, failed: false);
    return true;
  }

  Future<bool> unlock({required String reason}) async {
    final ok = await ref.read(authenticatorProvider).authenticate(reason);
    if (!ref.mounted) return ok;
    state = state.copyWith(locked: !ok, failed: !ok);
    return ok;
  }

  /// Ctrl+L: lock now (only when the person turned the lock on).
  void lockNow() {
    if (state.enabled) state = state.copyWith(locked: true, failed: false);
  }

  /// The first moment the app left the screen counts: a second «left» (Android says «hidden» and then «paused») does not push it later.
  void wentToBackground([DateTime? at]) => _wentAt ??= at ?? DateTime.now();

  void cameBack([DateTime? at]) {
    final went = _wentAt;
    _wentAt = null;
    final away = went == null ? null : (at ?? DateTime.now()).difference(went);
    if (shouldLock(enabled: state.enabled, away: away)) state = state.copyWith(locked: true, failed: false);
  }
}

final appLockProvider = NotifierProvider<AppLockController, AppLockState>(AppLockController.new);
