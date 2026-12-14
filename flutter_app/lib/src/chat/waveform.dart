/// The wave of a voice message (`src/lib/chat/waveform.ts`): peaks are up to 100 whole numbers of 0..100. Pure.
List<int> toPeaks(List<num> samples, {int max = 100}) {
  final clamped = <int>[for (final p in samples) p.isFinite ? p.round().clamp(0, 100) : 0];
  if (clamped.length <= max) return clamped;
  final step = clamped.length / max;
  return <int>[for (var i = 0; i < max; i++) clamped[(i * step).floor()]];
}

/// Exactly [bars] values to draw: stretched (nearest) or shrunk (average of the window), never losing the shape.
List<int> barsFor(List<int> peaks, int bars) {
  if (bars <= 0) return const <int>[];
  if (peaks.isEmpty) return List<int>.filled(bars, 0);
  if (peaks.length == bars) return peaks;
  final out = <int>[];
  for (var i = 0; i < bars; i++) {
    if (peaks.length < bars) {
      out.add(peaks[(i * peaks.length) ~/ bars]);
    } else {
      final start = (i * peaks.length) ~/ bars;
      final end = (((i + 1) * peaks.length) ~/ bars).clamp(start + 1, peaks.length);
      var sum = 0;
      for (var j = start; j < end; j++) {
        sum += peaks[j];
      }
      out.add((sum / (end - start)).round());
    }
  }
  return out;
}

/// The wave drawn against its OWN loudest bar (as Telegram draws it): a quiet recording keeps its shape instead of lying flat as a row of dots (the
/// owner's phone, 13/12). A wave with nothing measured stays all zeros — the player draws a plain line for it, never a made-up shape.
List<int> toLoudest(List<int> bars) {
  var loudest = 0;
  for (final b in bars) {
    if (b > loudest) loudest = b;
  }
  if (loudest <= 0) return List<int>.filled(bars.length, 0);
  return <int>[for (final b in bars) ((b.clamp(0, loudest) * 100) / loudest).round()];
}

/// Has the wave anything to draw (a bar above silence)?
bool hasShape(List<int> bars) => bars.any((b) => b > 0);

/// The wave a recording made on this phone is sent with: its levels cut to [max] bars, against the take's loudest moment (the Kotlin app's
/// `Peaks.of`), so the site and the other phones draw its shape whatever the microphone's level. A take where nothing was measured sends NO wave
/// (empty), never a row of zeros that would claim the note was silent.
List<int> takePeaks(List<num> samples, {int max = 100}) {
  final peaks = toLoudest(toPeaks(samples, max: max));
  return hasShape(peaks) ? peaks : const <int>[];
}

/// A level in decibels (about -60 quiet .. 0 loud) as 0..100 for the wave.
int peakOfDb(double db) {
  if (db.isNaN) return 0;
  return (((db.clamp(-60.0, 0.0) + 60) / 60) * 100).round();
}

/// «m:ss» (over an hour «h:mm:ss»): the clock of the voice player.
String formatDuration(int ms) {
  final total = (ms < 0 ? 0 : ms / 1000).round();
  final s = total % 60;
  final m = (total ~/ 60) % 60;
  final h = total ~/ 3600;
  String two(int n) => n.toString().padLeft(2, '0');
  return h > 0 ? '$h:${two(m)}:${two(s)}' : '$m:${two(s)}';
}
