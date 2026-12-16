import 'dart:async';
import 'dart:io' show Platform;

import 'package:audioplayers/audioplayers.dart' as ap;
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// WHAT THE CALLER HEARS while a private call goes out (Ahmad's order of 2026-12-16, as in any call app): the ringback (two soft tones, a pause) while the other
/// phone rings, and the busy tone when they are busy or declined. The tones are plain sine waves made by `scripts/make-call-tones.mjs`. They play on the
/// CALL's own audio route (communication), so they follow the loudspeaker or the earpiece the person chose, exactly as the voice does. A test uses a stand-in.
abstract class CallTones {
  /// The ringback, over and over until [stop].
  Future<void> ringback({required bool speaker});

  /// The busy tone, once through (about four seconds).
  Future<void> busy({required bool speaker});

  /// The route changed (the person pressed the loudspeaker): what is playing follows it.
  Future<void> speaker(bool on);

  Future<void> stop();
}

class PlayerCallTones implements CallTones {
  ap.AudioPlayer? _player;
  bool _speaker = false;

  Future<ap.AudioPlayer> _ready(bool speaker, {required bool loop}) async {
    final p = _player ??= ap.AudioPlayer();
    _speaker = speaker;
    await p.setAudioContext(_context(speaker));
    await p.setReleaseMode(loop ? ap.ReleaseMode.loop : ap.ReleaseMode.stop);
    return p;
  }

  ap.AudioContext _context(bool speaker) => ap.AudioContext(
        android: ap.AudioContextAndroid(
          isSpeakerphoneOn: speaker,
          audioMode: ap.AndroidAudioMode.inCommunication,
          usageType: ap.AndroidUsageType.voiceCommunication,
          contentType: ap.AndroidContentType.speech,
          audioFocus: ap.AndroidAudioFocus.gainTransientExclusive,
        ),
      );

  @override
  Future<void> ringback({required bool speaker}) async {
    try {
      final p = await _ready(speaker, loop: true);
      await p.play(ap.AssetSource('sounds/ringback.wav'));
    } catch (_) {
      // no tone is no reason to stop the call: the word under the name says where it stands
    }
  }

  @override
  Future<void> busy({required bool speaker}) async {
    try {
      final p = await _ready(speaker, loop: false);
      await p.play(ap.AssetSource('sounds/busy.wav'));
    } catch (_) {
      // see ringback
    }
  }

  @override
  Future<void> speaker(bool on) async {
    if (on == _speaker) return;
    _speaker = on;
    try {
      await _player?.setAudioContext(_context(on));
    } catch (_) {
      // the next tone starts on the right route
    }
  }

  @override
  Future<void> stop() async {
    try {
      await _player?.stop();
    } catch (_) {
      // nothing was playing
    }
  }
}

class _NoCallTones implements CallTones {
  @override
  Future<void> ringback({required bool speaker}) async {}
  @override
  Future<void> busy({required bool speaker}) async {}
  @override
  Future<void> speaker(bool on) async {}
  @override
  Future<void> stop() async {}
}

final callTonesProvider = Provider<CallTones>((ref) {
  if (Platform.isAndroid || Platform.isWindows) {
    final tones = PlayerCallTones();
    ref.onDispose(() => unawaited(tones.stop()));
    return tones;
  }
  return _NoCallTones();
});
