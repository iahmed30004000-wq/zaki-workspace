import 'dart:async';
import 'dart:io' show Platform;
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart' as ap;
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// WHERE THE CHAT'S SOUNDS COME OUT: one short sound at a time over the others (a message tone, a pop), at the person's volume. An interface, so a test stands in and
/// looks at what was asked of it; the app plays through `audioplayers`.
abstract class SoundOut {
  /// A drawn tone (a WAV) once, at [volume] (0…1).
  Future<void> playWav(Uint8List wav, {required double volume});

  /// One of the app's own sound files (`assets/sounds/…`) once.
  Future<void> playAsset(String path, {required double volume});

  /// A sound that goes round and round (an incoming ring) until [stop].
  Future<void> loopWav(Uint8List wav, {required double volume});

  /// One of the app's own sound files, round and round until [stop].
  Future<void> loopAsset(String path, {required double volume});

  Future<void> stop();
}

/// A message's sound is a notification: it sits over what the person is listening to, asks for no audio focus and takes none from a call.
class PlayerSoundOut implements SoundOut {
  final List<ap.AudioPlayer> _live = <ap.AudioPlayer>[];
  ap.AudioPlayer? _loop;

  static ap.AudioContext get _context => ap.AudioContext(
        android: const ap.AudioContextAndroid(usageType: ap.AndroidUsageType.notification, contentType: ap.AndroidContentType.sonification, audioFocus: ap.AndroidAudioFocus.none),
        iOS: ap.AudioContextIOS(category: ap.AVAudioSessionCategory.ambient),
      );

  Future<void> _once(ap.Source source, double volume) async {
    try {
      final p = ap.AudioPlayer();
      _live.add(p);
      await p.setAudioContext(_context);
      await p.setReleaseMode(ap.ReleaseMode.release);
      unawaited(p.onPlayerComplete.first.then((_) async {
        _live.remove(p);
        await p.dispose();
      }));
      await p.play(source, volume: volume.clamp(0.0, 1.0));
    } catch (_) {
      // no sound is no reason to break the chat
    }
  }

  @override
  Future<void> playWav(Uint8List wav, {required double volume}) => _once(ap.BytesSource(wav, mimeType: 'audio/wav'), volume);

  @override
  Future<void> playAsset(String path, {required double volume}) => _once(ap.AssetSource(path), volume);

  @override
  Future<void> loopWav(Uint8List wav, {required double volume}) async {
    try {
      final p = _loop ??= ap.AudioPlayer();
      await p.setReleaseMode(ap.ReleaseMode.loop);
      await p.play(ap.BytesSource(wav, mimeType: 'audio/wav'), volume: volume.clamp(0.0, 1.0));
    } catch (_) {
      // see _once
    }
  }

  @override
  Future<void> loopAsset(String path, {required double volume}) async {
    try {
      final p = _loop ??= ap.AudioPlayer();
      await p.setReleaseMode(ap.ReleaseMode.loop);
      await p.play(ap.AssetSource(path), volume: volume.clamp(0.0, 1.0));
    } catch (_) {
      // see _once
    }
  }

  @override
  Future<void> stop() async {
    try {
      await _loop?.stop();
    } catch (_) {
      // nothing was playing
    }
  }

  Future<void> dispose() async {
    for (final p in List<ap.AudioPlayer>.of(_live)) {
      try {
        await p.dispose();
      } catch (_) {}
    }
    _live.clear();
    try {
      await _loop?.dispose();
    } catch (_) {}
    _loop = null;
  }
}

class _NoSoundOut implements SoundOut {
  @override
  Future<void> playWav(Uint8List wav, {required double volume}) async {}
  @override
  Future<void> playAsset(String path, {required double volume}) async {}
  @override
  Future<void> loopWav(Uint8List wav, {required double volume}) async {}
  @override
  Future<void> loopAsset(String path, {required double volume}) async {}
  @override
  Future<void> stop() async {}
}

/// The phone and the Windows program have a speaker; anything else (a test machine) stays silent unless a test overrides this.
final soundOutProvider = Provider<SoundOut>((ref) {
  if (Platform.isAndroid || Platform.isWindows || Platform.isIOS) {
    final out = PlayerSoundOut();
    ref.onDispose(() => unawaited(out.dispose()));
    return out;
  }
  return _NoSoundOut();
});
