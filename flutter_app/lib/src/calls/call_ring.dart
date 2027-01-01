import 'dart:async';
import 'dart:io' show Platform;

import 'package:audioplayers/audioplayers.dart' as ap;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../desktop/desktop_shell.dart';
import '../net/api_result.dart';
import 'call_engine.dart';
import 'call_models.dart';
import '../sounds/ring_choice.dart';

/// A ring stops by itself after this long: the site's `RING_FOR_MS` (an unanswered private call then ends on the site by itself).
const Duration ringFor = Duration(seconds: 30);

/// THE SOUND OF A RING while the app is open: the phone's own ringtone, over and over, and the vibration of a call — the same ringtone and rhythm as
/// the Kotlin app's ring channel. The phone's mode decides: silent rings with neither, vibrate with the vibration only. [start] with `sound: false`
/// (a call is already on) only vibrates. Android does it (`android/app/src/main/kotlin/io/zakiai/workspace/Ring.kt`, through the call's channel); a
/// test uses a stand-in; off Android nothing sounds.
abstract class RingTone {
  Future<void> start({required bool sound});
  Future<void> stop();
}

class AndroidRingTone implements RingTone {
  static const MethodChannel _channel = MethodChannel('io.zakiai.workspace/call');

  @override
  Future<void> start({required bool sound}) async {
    try {
      await _channel.invokeMethod<void>('ring', <String, bool>{'sound': sound});
    } catch (_) {
      // no ringtone is no reason to miss the call: the screen still shows it
    }
  }

  @override
  Future<void> stop() async {
    try {
      await _channel.invokeMethod<void>('quiet');
    } catch (_) {
      // nothing was ringing
    }
  }
}

/// The ring of a call on the Windows program: the site's own ringtone (a short chirp with a pause, `assets/sounds/ring.mp3`) over and over until the ring ends.
/// A call that is already on only shows the ring, it does not sound over the person who is talking.
class WindowsRingTone implements RingTone {
  ap.AudioPlayer? _player;

  /// Raised by every start and stop: a start that was overtaken by a stop (answered a moment after it rang) must not leave the ring looping.
  int _turn = 0;

  @override
  Future<void> start({required bool sound}) async {
    if (!sound) return;
    final turn = ++_turn;
    try {
      final p = _player ??= ap.AudioPlayer();
      await p.setReleaseMode(ap.ReleaseMode.loop);
      if (turn != _turn) return;
      await p.play(ap.AssetSource('sounds/ring.mp3'));
      if (turn != _turn) await p.stop();
    } catch (_) {
      // no sound is no reason to miss the call: the window still shows it
    }
  }

  @override
  Future<void> stop() async {
    _turn++;
    try {
      await _player?.stop();
    } catch (_) {
      // nothing was ringing
    }
  }

  Future<void> dispose() async {
    _turn++;
    try {
      await _player?.dispose();
    } catch (_) {
      // the player goes with the program
    }
    _player = null;
  }
}

class _NoTone implements RingTone {
  @override
  Future<void> start({required bool sound}) async {}
  @override
  Future<void> stop() async {}
}

/// The phone's own ringtone, or the program's recorded one: what rings when the person chose nothing (`ChosenRingTone` puts their choice over it).
final deviceRingToneProvider = Provider<RingTone>((ref) {
  if (Platform.isAndroid) return AndroidRingTone();
  if (Platform.isWindows) {
    final tone = WindowsRingTone();
    ref.onDispose(() => unawaited(tone.dispose()));
    return tone;
  }
  return _NoTone();
});

final ringToneProvider = Provider<RingTone>((ref) => ChosenRingTone(ref, ref.watch(deviceRingToneProvider)));

/// THE INCOMING CALL while the app is open — the site's `CallRing`: somebody rang this person (a private call, a topic's call that «رنّ على الكل», or
/// «ضيف حدا»). The live line's frame carries ids only; the site's detail of the call decides, and it answers only somebody who may join: a call that
/// ended, or that this person answered on another device, does not ring. The state is the call that rings, or null.
///
/// «ردّ» ([answer]) hands the call to the call screen; «رفض» ([decline]) tells the site (a private call ends and the caller hears «رفض المكالمة»; in
/// a topic only this ring goes); [ringFor] ends it unanswered; a change of the call under it ([changed]: it ended, it was answered elsewhere) ends it
/// too; [dismiss] silences it without a word to the site (back, the app left, a sign-out). A newer ring takes the place of an older one, as on the
/// site. A call this person is already in never rings, and while another call is on a ring only vibrates.
class CallRinger extends Notifier<CallDetail?> {
  Timer? _timeout;

  /// Raised by every ring asked and every end: a late answer of the site changes nothing.
  int _asks = 0;
  bool _toning = false;
  bool _gone = false;
  late RingTone _tone;

  @override
  CallDetail? build() {
    _tone = ref.watch(ringToneProvider);
    ref.onDispose(() {
      _gone = true;
      _asks++;
      _timeout?.cancel();
      if (_toning) unawaited(_tone.stop());
      _toning = false;
    });
    return null;
  }

  Future<void> ring(String callId) async {
    if (_inCall(callId) || state?.id == callId) return;
    final ask = ++_asks;
    final r = await ref.read(callRepositoryProvider).detail(callId);
    if (ask != _asks || _inCall(callId)) return;
    if (r is! Ok<CallDetail>) return;
    final call = r.value;
    if (call.ended || call.answered) return;
    _timeout?.cancel();
    // it rings as long as the company says (a private call's `ringSeconds`), and tells the caller it is RINGING (their «عم يتصل…» becomes «عم يرن…»)
    _timeout = Timer(Duration(seconds: call.ringSeconds), _stop);
    unawaited(ref.read(callRepositoryProvider).ringing(callId));
    state = call;
    _toning = true;
    // the program may be sitting by the clock with no window: a ring brings it up in front (nothing happens off Windows)
    unawaited(ref.read(desktopShellProvider).bringToFront());
    await _tone.start(sound: !ref.read(callEngineProvider).running);
  }

  /// The live line says the call changed: asked again, the ring ends if the call is over for this person.
  Future<void> changed(String callId) async {
    if (state?.id != callId) return;
    final ask = _asks;
    final r = await ref.read(callRepositoryProvider).detail(callId);
    if (ask != _asks || state?.id != callId) return;
    if (r is Ok<CallDetail> && !r.value.ended && !r.value.answered) return;
    _stop();
  }

  /// «ردّ»: the call that rang, for the call screen to open; the ring ends.
  CallDetail? answer() {
    final call = state;
    _stop();
    return call;
  }

  /// «رفض»: the ring ends and the site is told.
  Future<void> decline() async {
    final call = state;
    if (call == null) return;
    _stop();
    await ref.read(callRepositoryProvider).decline(call.id);
  }

  /// The ring goes quietly: the call goes on for the others and stays in its conversation.
  void dismiss() {
    if (!_gone) _stop();
  }

  bool _inCall(String callId) {
    final engine = ref.read(callEngineProvider);
    return engine.callId == callId && engine.running;
  }

  void _stop() {
    _asks++;
    _timeout?.cancel();
    _timeout = null;
    if (state != null) state = null;
    if (_toning) {
      _toning = false;
      unawaited(_tone.stop());
    }
  }
}

final callRingerProvider = NotifierProvider<CallRinger, CallDetail?>(CallRinger.new);
