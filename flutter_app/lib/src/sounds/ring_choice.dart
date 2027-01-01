import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../calls/call_ring.dart';
import 'sound_out.dart';
import 'sound_prefs.dart';
import 'sounds.g.dart';
import 'synth.dart';

/// THE INCOMING RING THE PERSON CHOSE — the site's «نغمة المكالمات الواردة» (`src/lib/calls/ring-prefs.ts`, `ring-sound.ts`): «كلاسيك» (the recorded chirp, `assets/sounds/ring.mp3`) or
/// one of seven drawn from notes (`sounds.g.dart`, the same notes as the site's `RING_PATTERNS`), round and round until the ring ends. Kept on this phone.
/// Nothing chosen («افتراضي») rings what this phone always rang: its own ringtone on Android, the recorded one on Windows.
///
/// While the app is OPEN the chosen sound rings here and the phone only buzzes (the call's own native ring is asked to vibrate and keep quiet). While the app is CLOSED the
/// call rings from the phone's own service with the phone's own ringtone: the chosen sound cannot reach it (the settings say so, with the way round).

/// How loud the recorded chirp is (the site's `RING_FILE_VOLUME`); the drawn ones carry their loudness in their notes.
const double ringFileVolume = 0.8;

/// How long «جرّبها» rings (the site's `setTimeout(…, 3500)`).
const Duration ringPreviewFor = Duration(milliseconds: 3500);

/// The sound of a ring: the wave of a drawn tone, or the recorded file.
Future<void> _startChosen(SoundOut out, String choice) async {
  if (choice == 'file') return out.loopAsset('sounds/ring.mp3', volume: ringFileVolume);
  if (!ringPatterns.containsKey(choice)) return;
  return out.loopWav(ringWav(choice), volume: 1);
}

class ChosenRingTone implements RingTone {
  ChosenRingTone(this.ref, this.inner);

  final Ref ref;
  final RingTone inner;

  /// Raised by every start and stop: a start that was overtaken by a stop (answered a moment after it rang) must not leave the ring looping.
  int _turn = 0;

  @override
  Future<void> start({required bool sound}) async {
    final choice = ref.read(soundPrefsProvider).ring;
    if (!sound || choice == null) return inner.start(sound: sound);
    final turn = ++_turn;
    // the phone still buzzes as a call does; the sound is the chosen one
    await inner.start(sound: false);
    if (turn != _turn) return;
    await _startChosen(ref.read(soundOutProvider), choice);
    if (turn != _turn) await ref.read(soundOutProvider).stop();
  }

  @override
  Future<void> stop() async {
    _turn++;
    await ref.read(soundOutProvider).stop();
    await inner.stop();
  }
}

/// «جرّبها»: one ringtone for a few seconds, then it stops by itself; another one, or the same again, takes over at once.
class RingPreview {
  RingPreview(this.ref);
  final Ref ref;
  Timer? _timer;

  /// [choice] null is «افتراضي»: what the phone always rang is not drawn here, so there is nothing to try.
  Future<void> play(String? choice) async {
    await stop();
    if (choice == null) return;
    await _startChosen(ref.read(soundOutProvider), choice);
    _timer = Timer(ringPreviewFor, () => unawaited(stop()));
  }

  Future<void> stop() async {
    _timer?.cancel();
    _timer = null;
    await ref.read(soundOutProvider).stop();
  }

  void dispose() => _timer?.cancel();
}

final ringPreviewProvider = Provider<RingPreview>((ref) {
  final p = RingPreview(ref);
  ref.onDispose(p.dispose);
  return p;
});
