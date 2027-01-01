import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:zaki_workspace/src/chat/chat_models.dart';
import 'package:zaki_workspace/src/sounds/chat_sounds.dart';
import 'package:zaki_workspace/src/sounds/chime_rules.dart';
import 'package:zaki_workspace/src/sounds/sound_out.dart';
import 'package:zaki_workspace/src/sounds/sound_prefs.dart';
import 'package:zaki_workspace/src/sounds/sounds.g.dart';
import 'package:zaki_workspace/src/sounds/synth.dart';
import 'package:zaki_workspace/src/store/kv_store.dart';
import 'package:zaki_workspace/src/providers.dart';

import 'support/chat_fixtures.dart';
import 'support/sound_fakes.dart';

/// THE CHAT'S SOUNDS as the site has them (`src/lib/chat/chime/*`, `src/lib/chat/sounds.ts`): the drawn tones, who hears what, what a person chose, and what plays when.

double rms(Float64List x, double from, double to, {int rate = soundRate}) {
  final a = (from * rate).round().clamp(0, x.length);
  final b = (to * rate).round().clamp(0, x.length);
  if (b <= a) return 0;
  var sum = 0.0;
  for (var i = a; i < b; i++) {
    sum += x[i] * x[i];
  }
  return math.sqrt(sum / (b - a));
}

/// How many times the wave goes up through zero between [from] and [to] seconds: its pitch, in Hz × seconds.
int risings(Float64List x, double from, double to, {int rate = soundRate}) {
  final a = (from * rate).round();
  final b = math.min((to * rate).round(), x.length);
  var n = 0;
  for (var i = a + 1; i < b; i++) {
    if (x[i - 1] < 0 && x[i] >= 0) n++;
  }
  return n;
}

ChatTone one({double hz = 440, double? to, double cutoff = 20000, double dur = 1, bool triangle = false}) =>
    ChatTone(id: 't', labelKey: 'x', cutoff: cutoff, notes: <ToneNote>[ToneNote(hz: hz, to: to, at: 0, dur: dur, gain: 0.5, triangle: triangle)]);

void main() {
  group('the tones are the site\'s (generated from its lists)', () {
    test('six message tones in the site\'s order, and the default is the first', () {
      expect(chatTones.map((t) => t.id), <String>['duo', 'bubble', 'bell', 'marimba', 'taps', 'chirp']);
      expect(defaultChatTone, 'duo');
      expect(toneOf('nope').id, 'duo', reason: 'an unknown tone is the default, as the site\'s toneOf');
    });

    test('the ringtones and their order', () {
      expect(ringTones, <String>['file', 'soft', 'bell', 'marimba', 'breeze', 'pearl', 'hop', 'sunset']);
      expect(ringPatterns.keys, containsAll(<String>['soft', 'bell', 'marimba', 'breeze', 'pearl', 'hop', 'sunset']));
      for (final id in ringPatterns.keys) {
        expect(ringPatternPeriodMs[id], isNotNull, reason: id);
      }
    });
  });

  group('drawing a tone', () {
    test('a 440 Hz note is 440 Hz: the wave rises through zero 440 times a second', () {
      final x = renderToneSamples(one());
      final n = risings(x, 0.1, 0.6);
      expect(n, inInclusiveRange(218, 222), reason: 'half a second of 440 Hz');
    });

    test('a note that glides starts low and ends high', () {
      final x = renderToneSamples(one(hz: 392, to: 1245, dur: 0.5));
      final early = risings(x, 0.02, 0.1) / 0.08;
      final late = risings(x, 0.38, 0.46) / 0.08;
      expect(early, lessThan(600));
      expect(late, greaterThan(900));
    });

    test('a triangle is not a sine: same pitch, a different shape (more than the odd overtones)', () {
      final sine = renderToneSamples(one());
      final tri = renderToneSamples(one(triangle: true));
      expect(risings(tri, 0.1, 0.6), inInclusiveRange(218, 222));
      var differ = 0.0;
      for (var i = 4000; i < 8000; i++) {
        differ += (sine[i] - tri[i]).abs();
      }
      expect(differ, greaterThan(1));
    });

    test('the low-pass filter keeps the low and takes the high: the same 4 kHz note is much quieter under a 500 Hz corner', () {
      final open = renderToneSamples(one(hz: 4000, cutoff: 12000));
      final closed = renderToneSamples(one(hz: 4000, cutoff: 500));
      expect(rms(closed, 0.05, 0.3), lessThan(rms(open, 0.05, 0.3) / 10));
    });

    test('a note rises softly and falls to silence: quiet at the start and at the end, never a click', () {
      for (final t in chatTones) {
        final x = renderToneSamples(t);
        expect(x.every((v) => v.isFinite), isTrue, reason: t.id);
        expect(x.map((v) => v.abs()).reduce(math.max), lessThan(1.5), reason: '${t.id} is not wildly loud');
        expect(x.first.abs(), lessThan(0.001), reason: '${t.id} starts from silence');
        expect(rms(x, 0, 0.0005), lessThan(0.03), reason: '${t.id} rises softly (an attack of 8 ms, no click)');
        final end = x.length / soundRate;
        expect(rms(x, end - 0.01, end), lessThan(0.005), reason: '${t.id} ends in silence');
        expect(x.any((v) => v.abs() > 0.05), isTrue, reason: '${t.id} is heard');
      }
    });

    test('a mention is the same tone twice, 0.2 s apart', () {
      final t = toneOf('bubble');
      final once = renderToneSamples(t);
      final twice = renderToneSamples(t, mention: true);
      expect((twice.length - once.length - (mentionGapSeconds * soundRate)).abs(), lessThanOrEqualTo(1));
      final end = once.length / soundRate;
      expect(rms(once, end - 0.03, end), lessThan(0.005), reason: 'one tone is over by its end');
      expect(rms(twice, end - 0.03, end), greaterThan(0.01), reason: 'the second tone is still sounding where the first is over');
      expect(rms(twice, end + 0.1, end + 0.19), lessThan(0.005), reason: 'and it ends in silence');
    });

    test('one round of a ringtone is its whole period, notes then the pause', () {
      final x = renderRingSamples(ringPatterns['soft']!, ringPatternPeriodMs['soft']!);
      expect(x.length, (ringPatternPeriodMs['soft']! * soundRate / 1000).round());
      expect(rms(x, 0, 1.9), greaterThan(0.02));
      expect(rms(x, 2.2, 2.8), lessThan(0.001), reason: 'the pause');
    });

    test('a WAV is a well-formed mono 16-bit file', () {
      final x = renderToneSamples(toneOf('bell'));
      final w = wavOf(x);
      final d = ByteData.sublistView(w);
      expect(String.fromCharCodes(w.sublist(0, 4)), 'RIFF');
      expect(String.fromCharCodes(w.sublist(8, 12)), 'WAVE');
      expect(d.getUint16(20, Endian.little), 1);
      expect(d.getUint16(22, Endian.little), 1);
      expect(d.getUint32(24, Endian.little), soundRate);
      expect(d.getUint16(34, Endian.little), 16);
      expect(d.getUint32(40, Endian.little), x.length * 2);
      expect(w.length, 44 + x.length * 2);
    });
  });

  group('who hears what (the site\'s chimeFor)', () {
    ChimeFacts facts({bool mine = false, bool silent = false, bool system = false, bool deleted = false, String kind = 'TOPIC', bool muted = false, bool oversight = false, bool mention = false, TopicSoundMode mode = TopicSoundMode.all}) =>
        ChimeFacts(mine: mine, silent: silent, system: system, deleted: deleted, convKind: kind, muted: muted, oversight: oversight, mentionsMe: mention, topicMode: mode);

    test('a message of somebody else sounds once; a mention sounds twice', () {
      expect(chimeFor(facts()), ChimeKind.plain);
      expect(chimeFor(facts(mention: true)), ChimeKind.mention);
    });

    test('never my own message, a system line, a deleted one, or one sent «ابعت بدون صوت»', () {
      for (final f in <ChimeFacts>[facts(mine: true), facts(system: true), facts(deleted: true), facts(silent: true), facts(silent: true, mention: true)]) {
        expect(chimeFor(f), isNull);
      }
    });

    test('a muted chat is silent, a mention included; so is a chat the owner only watches', () {
      expect(chimeFor(facts(muted: true)), isNull);
      expect(chimeFor(facts(muted: true, mention: true)), isNull);
      expect(chimeFor(facts(oversight: true)), isNull);
    });

    test('a topic on «الذكر بس» sounds only for a mention; a private chat always sounds', () {
      expect(chimeFor(facts(mode: TopicSoundMode.mentions)), isNull);
      expect(chimeFor(facts(mode: TopicSoundMode.mentions, mention: true)), ChimeKind.mention);
      expect(chimeFor(facts(kind: 'DM', mode: TopicSoundMode.mentions)), ChimeKind.plain);
    });

    test('the gate: switch on, the app on screen, not the conversation that is open', () {
      expect(chimeGate(enabled: true, visible: true, openHere: false), isTrue);
      expect(chimeGate(enabled: false, visible: true, openHere: false), isFalse);
      expect(chimeGate(enabled: true, visible: false, openHere: false), isFalse);
      expect(chimeGate(enabled: true, visible: true, openHere: true), isFalse);
    });

    test('fresh: 30 seconds; throttled: one second', () {
      final now = DateTime.utc(2026, 12, 26, 10);
      expect(isFresh(now.subtract(const Duration(seconds: 30)), now), isTrue);
      expect(isFresh(now.subtract(const Duration(seconds: 31)), now), isFalse);
      expect(chimeThrottled(null, now), isFalse);
      expect(chimeThrottled(now.subtract(const Duration(milliseconds: 999)), now), isTrue);
      expect(chimeThrottled(now.subtract(const Duration(seconds: 1)), now), isFalse);
    });

    test('a mention is by name or «@الكل»', () {
      expect(isMentioned(<String>['u1'], 'u1'), isTrue);
      expect(isMentioned(<String>['*'], 'u9'), isTrue);
      expect(isMentioned(<String>['u2'], 'u1'), isFalse);
    });

    test('in the open conversation: received, or mention; nothing for mine, system, silent or muted', () {
      ArrivalSound? of({bool mine = false, bool system = false, bool silent = false, bool mention = false, bool muted = false}) => arrivalSoundOf(mine: mine, system: system, silent: silent, mentionsMe: mention, muted: muted);
      expect(of(), ArrivalSound.received);
      expect(of(mention: true), ArrivalSound.mention);
      expect(of(mine: true), isNull);
      expect(of(system: true), isNull);
      expect(of(silent: true, mention: true), isNull);
      expect(of(muted: true), isNull);
    });
  });

  group('what a person chose', () {
    test('read tolerantly: whatever is missing or wrong keeps its default', () {
      final p = SoundPrefs.parse(<String, Object?>{'tone': 'nope', 'volume': 7, 'topics': <String, Object?>{'a': 'mentions', 'b': 'all', '': 'mentions'}, 'ring': 'x'});
      expect(p.tone, 'duo');
      expect(p.volume, 1.0, reason: 'clamped');
      expect(p.topics.keys, <String>['a'], reason: 'only the exceptions');
      expect(p.enabled, isTrue);
      expect(p.ring, isNull, reason: 'a ring that is not one of the site\'s is «افتراضي»');
      expect(SoundPrefs.parse(<String, Object?>{'ring': 'bell'}).ring, 'bell');
      expect(SoundPrefs.parse('garbage').volume, 0.5);
    });

    test('«كل الرسائل» forgets the topic; the oldest choices go past 200', () {
      var p = const SoundPrefs().withTopicMode('t1', TopicSoundMode.mentions);
      expect(p.topicMode('t1'), TopicSoundMode.mentions);
      p = p.withTopicMode('t1', TopicSoundMode.all);
      expect(p.topics, isEmpty);
      for (var i = 0; i < 205; i++) {
        p = p.withTopicMode('c$i', TopicSoundMode.mentions);
      }
      expect(p.topics.length, maxTopicChoices);
      expect(p.topics.containsKey('c0'), isFalse);
      expect(p.topics.containsKey('c204'), isTrue);
    });

    test('kept on the phone: a choice is written and comes back at the next opening', () async {
      final kv = MemoryKvStore();
      final a = ProviderContainer(overrides: <Override>[kvStoreProvider.overrideWithValue(kv)]);
      a.read(soundPrefsProvider);
      await Future<void>.delayed(Duration.zero);
      a.read(soundPrefsProvider.notifier)
        ..setTone('bell')
        ..setVolume(0.8)
        ..setEnabled(false)
        ..setTopic('t9', TopicSoundMode.mentions);
      await Future<void>.delayed(Duration.zero);
      a.dispose();
      final b = ProviderContainer(overrides: <Override>[kvStoreProvider.overrideWithValue(kv)]);
      b.read(soundPrefsProvider);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      final p = b.read(soundPrefsProvider);
      expect(p.tone, 'bell');
      expect(p.volume, 0.8);
      expect(p.enabled, isFalse);
      expect(p.topicMode('t9'), TopicSoundMode.mentions);
      b.dispose();
    });
  });

  group('what plays when', () {
    late FakeSoundOut out;
    var clock = DateTime.utc(2026, 12, 26, 10);
    late ProviderContainer box;

    ChatSounds make({bool tones = true, SoundPrefs prefs = const SoundPrefs()}) {
      out = FakeSoundOut();
      clock = DateTime.utc(2026, 12, 26, 10);
      box = ProviderContainer(overrides: <Override>[
        kvStoreProvider.overrideWithValue(MemoryKvStore()),
        soundOutProvider.overrideWithValue(out),
        chatTonesOnProvider.overrideWithValue(tones),
        soundClockProvider.overrideWithValue(() => clock),
      ]);
      addTearDown(box.dispose);
      box.read(soundPrefsProvider);
      final n = box.read(soundPrefsProvider.notifier);
      n
        ..setTone(prefs.tone)
        ..setVolume(prefs.volume)
        ..setEnabled(prefs.enabled);
      for (final e in prefs.topics.entries) {
        n.setTopic(e.key, e.value);
      }
      return box.read(chatSoundsProvider);
    }

    Message mk(String id, {bool mine = false, List<String> mentions = const <String>[], bool silent = false, String? at}) =>
        Message(<String, dynamic>{...msg(id, mine: mine, at: at ?? clock.toIso8601String()), 'mentions': mentions, 'silent': silent});
    ChatRow rowOf(String id, String lastId, {String kind = 'TOPIC', bool muted = false}) => ChatRow(<String, dynamic>{'id': id, 'kind': kind, 'muted': muted, 'title': 't', 'lastMessage': <String, dynamic>{'id': lastId}});

    test('a message of mine going makes the pop at 0.6, and only once in 100 ms', () {
      final s = make();
      s.sent();
      s.sent();
      expect(out.log, <String>['asset:sounds/sent.mp3@0.60']);
      clock = clock.add(const Duration(milliseconds: 100));
      s.sent();
      expect(out.log.length, 2);
    });

    test('the master switch off silences everything', () {
      final s = make(prefs: const SoundPrefs(enabled: false));
      s.sent();
      s.arrival(ArrivalSound.received);
      s.onSync(rows: <ChatRow>[rowOf('c1', 'm1')], messages: <Message>[mk('m1')], open: <String>{'c1'}, meId: 'me');
      expect(out.log, isEmpty);
    });

    test('an arrival with the company\'s tones on plays the chosen tone at the chosen volume; a mention is the longer, twice-over tone', () {
      final s = make(prefs: const SoundPrefs(tone: 'bell', volume: 0.3));
      s.arrival(ArrivalSound.received);
      clock = clock.add(const Duration(seconds: 2));
      s.arrival(ArrivalSound.mention);
      expect(out.log.length, 2);
      expect(out.log[0], endsWith('@0.30'));
      expect(out.wavs[1].length, greaterThan(out.wavs[0].length));
    });

    test('an arrival with the tones off is the soft pop (twice for a mention)', () async {
      final s = make(tones: false);
      s.arrival(ArrivalSound.received);
      s.arrival(ArrivalSound.mention);
      await Future<void>.delayed(const Duration(milliseconds: 260));
      expect(out.log.where((l) => l == 'asset:sounds/received.mp3@0.60').length, 3);
      expect(out.log.any((l) => l.startsWith('wav')), isFalse);
    });

    test('two tones are never closer than a second', () {
      final s = make();
      s.arrival(ArrivalSound.received);
      clock = clock.add(const Duration(milliseconds: 500));
      s.arrival(ArrivalSound.received);
      expect(out.log.length, 1);
      clock = clock.add(const Duration(milliseconds: 600));
      s.arrival(ArrivalSound.received);
      expect(out.log.length, 2);
    });

    test('«جرّب الصوت» plays at once, whatever the last sound was, and not at volume 0', () {
      final s = make();
      s.arrival(ArrivalSound.received);
      s.preview(tone: 'chirp', volume: 0.7);
      s.preview(tone: 'chirp', volume: 0);
      expect(out.log.length, 2);
      expect(out.log.last, endsWith('@0.70'));
    });

    test('another chat: the tone sounds, once, for the newest message that is fresh and not mine', () {
      final s = make();
      s.onSync(rows: <ChatRow>[rowOf('c1', 'm1')], messages: <Message>[mk('m1')], open: <String>{}, meId: 'me');
      expect(out.log.length, 1);
      // the same message again (a replay of the line) makes nothing
      s.onSync(rows: <ChatRow>[rowOf('c1', 'm1')], messages: <Message>[mk('m1')], open: <String>{}, meId: 'me');
      expect(out.log.length, 1);
    });

    test('another chat: nothing while the company\'s tones are off (the push has its own sound)', () {
      final s = make(tones: false);
      s.onSync(rows: <ChatRow>[rowOf('c1', 'm1')], messages: <Message>[mk('m1')], open: <String>{}, meId: 'me');
      expect(out.log, isEmpty);
    });

    test('another chat: a muted chat, my own message, an old one, a silent one and a space row make none', () {
      final s = make();
      final old = clock.subtract(const Duration(seconds: 31)).toIso8601String();
      s.onSync(rows: <ChatRow>[rowOf('c1', 'm1', muted: true)], messages: <Message>[mk('m1')], open: <String>{}, meId: 'me');
      s.onSync(rows: <ChatRow>[rowOf('c2', 'm2')], messages: <Message>[mk('m2', mine: true)], open: <String>{}, meId: 'me');
      s.onSync(rows: <ChatRow>[rowOf('c3', 'm3')], messages: <Message>[mk('m3', at: old)], open: <String>{}, meId: 'me');
      s.onSync(rows: <ChatRow>[rowOf('c4', 'm4')], messages: <Message>[mk('m4', silent: true)], open: <String>{}, meId: 'me');
      s.onSync(rows: <ChatRow>[rowOf('c5', 'm5', kind: 'SPACE')], messages: <Message>[mk('m5')], open: <String>{}, meId: 'me');
      expect(out.log, isEmpty);
    });

    test('another chat: a topic on «الذكر بس» sounds only for a mention, a private chat always', () {
      final s = make(prefs: SoundPrefs(topics: <String, TopicSoundMode>{'c1': TopicSoundMode.mentions, 'c2': TopicSoundMode.mentions}));
      s.onSync(rows: <ChatRow>[rowOf('c1', 'm1')], messages: <Message>[mk('m1')], open: <String>{}, meId: 'me');
      expect(out.log, isEmpty);
      clock = clock.add(const Duration(seconds: 2));
      s.onSync(rows: <ChatRow>[rowOf('c1', 'm2')], messages: <Message>[mk('m2', mentions: <String>['me'])], open: <String>{}, meId: 'me');
      expect(out.log.length, 1);
      clock = clock.add(const Duration(seconds: 2));
      s.onSync(rows: <ChatRow>[rowOf('c2', 'm3', kind: 'DM')], messages: <Message>[mk('m3')], open: <String>{}, meId: 'me');
      expect(out.log.length, 2);
    });

    test('the open conversation makes its own arrival sound, even with the company\'s tones off, and a muted one makes none', () async {
      final s = make(tones: false);
      s.onSync(rows: <ChatRow>[rowOf('c1', 'm1')], messages: <Message>[mk('m1')], open: <String>{'c1'}, meId: 'me');
      expect(out.log, <String>['asset:sounds/received.mp3@0.60']);
      s.onSync(rows: <ChatRow>[rowOf('c1', 'm2', muted: true)], messages: <Message>[mk('m2')], open: <String>{'c1'}, meId: 'me');
      expect(out.log.length, 1);
    });
  });
}
