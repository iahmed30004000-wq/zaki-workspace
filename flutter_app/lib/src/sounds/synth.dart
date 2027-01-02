import 'dart:math' as math;
import 'dart:typed_data';

import 'sounds.g.dart';

/// THE SITE'S TONES, DRAWN ON THE PHONE. The site draws its tones with WebAudio (`src/lib/chat/chime/player.ts`: an oscillator per note and per overtone, a soft
/// attack and an exponential fall, a low-pass filter over the lot; `src/lib/calls/tones.ts` for the ringtones). No sound file, so the phone draws the SAME notes
/// (`sounds.g.dart`, generated from the site's lists) into a 16-bit wave it then plays. Pure: no audio device, so the tests can look at the numbers.

/// A sample rate that holds the brightest overtone of the site's tones (the bell's fifth, about 7 kHz) with room to spare.
const int soundRate = 32000;

/// The gap between the two tones of a mention (`MENTION_GAP_S` of the site's player).
const double mentionGapSeconds = 0.2;

/// The site's voice: a sine or a triangle of [hz] (gliding to [to] by its end), under a soft attack of [attack] seconds and an exponential fall to silence at [dur].
void _voice(Float64List out, int rate, {required double at, required double hz, double? to, required bool triangle, required double peak, required double dur, double attack = 0.008, double stopAfter = 0.03}) {
  final length = math.max(dur, 0.02);
  final start = (at * rate).round();
  final end = math.min(out.length, start + ((length + stopAfter) * rate).round());
  if (start >= out.length) return;
  var phase = 0.0;
  final floor = 0.0001;
  final top = math.max(peak, 0.0002);
  for (var i = math.max(start, 0); i < end; i++) {
    final t = (i - start) / rate;
    final double env;
    if (t < attack) {
      env = floor + (top - floor) * (t / attack);
    } else if (t < length) {
      env = top * math.pow(floor / top, (t - attack) / (length - attack)).toDouble();
    } else {
      env = 0;
    }
    final f = to == null ? hz : hz * math.pow(to / hz, math.min(t / length, 1.0)).toDouble();
    phase += f / rate;
    phase -= phase.floorToDouble();
    final wave = triangle ? 4 * (phase - 0.5).abs() - 1 : math.sin(2 * math.pi * phase);
    out[i] += wave * env;
  }
}

/// `BiquadFilterNode` of type low-pass (the RBJ cookbook, as the browser does it) over [x], in place.
void _lowpass(Float64List x, int rate, double cutoff, double q) {
  final w0 = 2 * math.pi * math.min(cutoff, rate / 2 - 1) / rate;
  final alpha = math.sin(w0) / (2 * q);
  final cosW = math.cos(w0);
  final a0 = 1 + alpha;
  final b0 = (1 - cosW) / 2 / a0;
  final b1 = (1 - cosW) / a0;
  final b2 = (1 - cosW) / 2 / a0;
  final a1 = -2 * cosW / a0;
  final a2 = (1 - alpha) / a0;
  var x1 = 0.0, x2 = 0.0, y1 = 0.0, y2 = 0.0;
  for (var i = 0; i < x.length; i++) {
    final y = b0 * x[i] + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2;
    x2 = x1;
    x1 = x[i];
    y2 = y1;
    y1 = y;
    x[i] = y;
  }
}

/// How long the tone rings, in seconds (the site's `toneLength`), and a mention is two of them, [mentionGapSeconds] apart.
double toneSeconds(ChatTone tone) => tone.notes.fold<double>(0, (end, n) => math.max(end, n.at + n.dur));

/// One message tone as samples at unit volume (the person's volume is the player's). [mention]: the same tone twice.
Float64List renderToneSamples(ChatTone tone, {bool mention = false, int rate = soundRate}) {
  final seconds = toneSeconds(tone) + 0.06 + (mention ? mentionGapSeconds : 0);
  final buffer = Float64List((seconds * rate).ceil());
  for (final at in <double>[0, if (mention) mentionGapSeconds]) {
    for (final n in tone.notes) {
      final t0 = at + n.at;
      _voice(buffer, rate, at: t0, hz: n.hz, to: n.to, triangle: n.triangle, peak: n.gain, dur: n.dur);
      for (final o in n.overtones) {
        _voice(buffer, rate, at: t0, hz: n.hz * o.ratio, triangle: false, peak: n.gain * o.gain, dur: n.dur * o.decay);
      }
    }
  }
  _lowpass(buffer, rate, tone.cutoff, 0.7);
  return buffer;
}

/// One round of a drawn ringtone (its notes and the pause after them, [periodMs] in all) as samples: played again and again it is the site's `playLoop`.
Float64List renderRingSamples(List<RingNote> notes, int periodMs, {int rate = soundRate}) {
  final buffer = Float64List((periodMs * rate / 1000).round());
  for (final n in notes) {
    // the ringtones' own envelope: an exponential rise over at most 40 ms, a long fall, no filter
    _voice(buffer, rate, at: n.at, hz: n.freq, triangle: n.triangle, peak: n.gain, dur: n.dur, attack: math.min(0.04, n.dur / 3), stopAfter: 0.02);
  }
  return buffer;
}

/// A mono 16-bit WAV of [samples] (−1…1, clipped at the ends).
Uint8List wavOf(Float64List samples, {int rate = soundRate}) {
  final data = ByteData(44 + samples.length * 2);
  void text(int at, String s) {
    for (var i = 0; i < s.length; i++) {
      data.setUint8(at + i, s.codeUnitAt(i));
    }
  }

  text(0, 'RIFF');
  data.setUint32(4, 36 + samples.length * 2, Endian.little);
  text(8, 'WAVE');
  text(12, 'fmt ');
  data.setUint32(16, 16, Endian.little);
  data.setUint16(20, 1, Endian.little); // PCM
  data.setUint16(22, 1, Endian.little); // mono
  data.setUint32(24, rate, Endian.little);
  data.setUint32(28, rate * 2, Endian.little);
  data.setUint16(32, 2, Endian.little);
  data.setUint16(34, 16, Endian.little);
  text(36, 'data');
  data.setUint32(40, samples.length * 2, Endian.little);
  for (var i = 0; i < samples.length; i++) {
    data.setInt16(44 + i * 2, (samples[i].clamp(-1.0, 1.0) * 32767).round(), Endian.little);
  }
  return data.buffer.asUint8List();
}

/// The message tone with this id as a WAV; an unknown id is the default tone (the site's `toneOf`).
ChatTone toneOf(String? id) => chatTones.firstWhere((t) => t.id == id, orElse: () => chatTones.first);

Uint8List toneWav(ChatTone tone, {bool mention = false}) => wavOf(renderToneSamples(tone, mention: mention));

Uint8List ringWav(String id) => wavOf(renderRingSamples(ringPatterns[id] ?? ringPatterns.values.first, ringPatternPeriodMs[id] ?? 2800));
