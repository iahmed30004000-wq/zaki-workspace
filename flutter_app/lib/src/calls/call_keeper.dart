import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// WHILE A CALL RUNS, Android must be told, or it takes the microphone away once the screen goes off or another app opens: a foreground service of the
/// microphone (and the camera when it is allowed) with its ongoing notification, «اطلع» on it (the Kotlin app's `CallService`, ported to
/// `android/app/src/main/kotlin/io/zakiai/workspace/CallService.kt`). The service is started only while the microphone or the camera is allowed (Android
/// stops an app whose foreground service has neither). A test uses a stand-in; off Android nothing happens.
abstract class CallKeeper {
  /// The notification's words come from here (the generated dictionary): the Android side writes no sentence of its own. False when nothing was
  /// started (neither the microphone nor the camera is allowed yet): the engine asks again once one of them opens.
  Future<bool> start({required String title, required String text, required String leave});
  Future<void> stop();

  /// The service also holds the screen capture while the screen is shared (Android stops a capture without it). False when no service runs.
  Future<bool> screen(bool on);

  /// «اطلع» was pressed on the notification.
  set onLeave(void Function()? f);
}

/// The real keeper: one method channel to `MainActivity`.
class AndroidCallKeeper implements CallKeeper {
  AndroidCallKeeper() {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'leave') _onLeave?.call();
      return null;
    });
  }

  static const MethodChannel _channel = MethodChannel('io.zakiai.workspace/call');
  void Function()? _onLeave;

  @override
  set onLeave(void Function()? f) => _onLeave = f;

  @override
  Future<bool> start({required String title, required String text, required String leave}) async {
    try {
      return await _channel.invokeMethod<bool>('start', <String, String>{'title': title, 'text': text, 'leave': leave}) ?? false;
    } catch (_) {
      return false; // no service: the call goes on while the app is on screen
    }
  }

  @override
  Future<bool> screen(bool on) async {
    try {
      return await _channel.invokeMethod<bool>('screen', <String, bool>{'on': on}) ?? false;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> stop() async {
    try {
      await _channel.invokeMethod<void>('stop');
    } catch (_) {
      // nothing was running
    }
  }
}

class _NoKeeper implements CallKeeper {
  @override
  set onLeave(void Function()? f) {}
  @override
  Future<bool> start({required String title, required String text, required String leave}) async => false;
  @override
  Future<void> stop() async {}
  @override
  Future<bool> screen(bool on) async => false;
}

final callKeeperProvider = Provider<CallKeeper>((ref) => Platform.isAndroid ? AndroidCallKeeper() : _NoKeeper());
