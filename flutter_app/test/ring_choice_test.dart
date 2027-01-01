import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zaki_workspace/src/app.dart';
import 'package:zaki_workspace/src/calls/call_ring.dart';
import 'package:zaki_workspace/src/i18n/i18n.dart';
import 'package:zaki_workspace/src/providers.dart';
import 'package:zaki_workspace/src/sounds/ring_choice.dart';
import 'package:zaki_workspace/src/sounds/sound_out.dart';
import 'package:zaki_workspace/src/sounds/sound_prefs.dart';
import 'package:zaki_workspace/src/sounds/sounds.g.dart';
import 'package:zaki_workspace/src/store/kv_store.dart';

import 'support/call_fakes.dart';
import 'support/chat_fixtures.dart';
import 'support/fakes.dart';
import 'support/sound_fakes.dart';

/// THE INCOMING RING THE PERSON CHOSE (the site's «نغمة المكالمات الواردة»): nothing chosen rings what the phone always rang; a choice rings over the phone's buzz.
void main() {
  group('the ring', () {
    late FakeSoundOut out;
    late FakeRingTone device;
    late ProviderContainer box;
    late RingTone tone;

    Future<void> setUp({String? ring}) async {
      out = FakeSoundOut();
      device = FakeRingTone();
      box = ProviderContainer(overrides: <Override>[
        kvStoreProvider.overrideWithValue(MemoryKvStore()),
        soundOutProvider.overrideWithValue(out),
        deviceRingToneProvider.overrideWithValue(device),
      ]);
      addTearDown(box.dispose);
      box.read(soundPrefsProvider);
      box.read(soundPrefsProvider.notifier).setRing(ring);
      tone = box.read(ringToneProvider);
    }

    test('nothing chosen: the phone rings what it always rang, and nothing is drawn', () async {
      await setUp();
      await tone.start(sound: true);
      expect(device.log, <String>['ring']);
      expect(out.log, isEmpty);
      await tone.stop();
      expect(device.log.last, 'quiet');
    });

    test('a drawn ringtone chosen: the phone only buzzes and the chosen round goes round and round', () async {
      await setUp(ring: 'soft');
      await tone.start(sound: true);
      expect(device.log, <String>['buzz']);
      expect(out.log.single, startsWith('loop:'));
      expect(out.log.single, endsWith('@1.00'));
      final wav = out.wavs.single;
      // one round is the site's period: 2.8 s of 16-bit mono
      expect(wav.length, 44 + (ringPatternPeriodMs['soft']! * 32000 / 1000).round() * 2);
    });

    test('«كلاسيك» is the recorded chirp, at the site\'s 0.8', () async {
      await setUp(ring: 'file');
      await tone.start(sound: true);
      expect(out.log.single, 'loop-asset:sounds/ring.mp3@0.80');
    });

    test('a call that is already on only buzzes, whatever was chosen', () async {
      await setUp(ring: 'bell');
      await tone.start(sound: false);
      expect(device.log, <String>['buzz']);
      expect(out.log, isEmpty);
    });

    test('the ring ends: the sound stops and so does the phone\'s buzz', () async {
      await setUp(ring: 'hop');
      await tone.start(sound: true);
      await tone.stop();
      expect(out.log.last, 'stop');
      expect(device.log.last, 'quiet');
    });

    test('answered a moment after it rang: a start that a stop overtook leaves nothing looping', () async {
      await setUp(ring: 'pearl');
      final started = tone.start(sound: true);
      final stopped = tone.stop();
      await Future.wait<void>(<Future<void>>[started, stopped]);
      // whatever order the two landed in, the last word is «stop»
      expect(out.log.last, 'stop');
    });
  });

  group('«جرّبها»', () {
    testWidgets('rings the tone for 3.5 seconds and stops by itself; another one takes over at once', (tester) async {
      final out = FakeSoundOut();
      final box = ProviderContainer(overrides: <Override>[kvStoreProvider.overrideWithValue(MemoryKvStore()), soundOutProvider.overrideWithValue(out)]);
      addTearDown(box.dispose);
      final preview = box.read(ringPreviewProvider);
      await preview.play('marimba');
      expect(out.log.last, startsWith('loop:'));
      await tester.pump(const Duration(milliseconds: 3400));
      expect(out.log.last, startsWith('loop:'), reason: 'not yet');
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump();
      expect(out.log.last, 'stop');
      await preview.play('bell');
      await preview.play('sunset');
      expect(out.log.where((l) => l == 'stop').length, greaterThanOrEqualTo(3), reason: 'each one stops the one before');
      await preview.play(null);
      expect(out.log.last, 'stop');
    });
  });

  group('«نغمة المكالمات الواردة» in «حسابي»', () {
    Future<({FakeSoundOut out, ProviderContainer box})> open(WidgetTester tester) async {
      final api = FakeApi(signedIn: true);
      final chat = FakeChatServer(api);
      chat.rows = <Map<String, dynamic>>[row('dm1', title: 'سارة')];
      final out = FakeSoundOut();
      final r = rig(api: api);
      tester.view.physicalSize = const Size(800, 6000);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(ProviderScope(overrides: <Override>[...r.overrides, soundOutProvider.overrideWithValue(out)], child: const ZakiApp()));
      await tester.pumpAndSettle();
      for (final k in <String>['nav-me', 'home-account']) {
        if (k.startsWith('home-') && find.byKey(Key(k)).evaluate().isEmpty) {
          await tester.scrollUntilVisible(find.byKey(Key(k)), 300, scrollable: find.descendant(of: find.byType(ListView).first, matching: find.byType(Scrollable)).first);
        }
        await tester.ensureVisible(find.byKey(Key(k)));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(Key(k)));
        await tester.pumpAndSettle();
      }
      return (out: out, box: ProviderScope.containerOf(tester.element(find.byType(ZakiApp))));
    }

    testWidgets('«افتراضي» and the site\'s eight, each with «جرّبها»; the warning and its fix are there together', (tester) async {
      final s = await open(tester);
      await tester.ensureVisible(find.byKey(const Key('ring-default')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('ring-default')), findsOneWidget);
      for (final id in <String>['file', 'soft', 'bell', 'marimba', 'breeze', 'pearl', 'hop', 'sunset']) {
        expect(find.byKey(Key('ring-$id')), findsOneWidget, reason: id);
        expect(find.byKey(Key('ring-try-$id')), findsOneWidget, reason: id);
      }
      expect(find.byKey(const Key('ring-try-default')), findsNothing);
      expect(find.byKey(const Key('ring-warning')), findsOneWidget);
      expect(find.byKey(const Key('ring-fix')), findsOneWidget);
      expect(s.box.read(soundPrefsProvider).ring, isNull);
    });

    testWidgets('a tap chooses a ring and tries it; «افتراضي» goes back; «جرّبها» tries without choosing', (tester) async {
      final s = await open(tester);
      await tester.ensureVisible(find.byKey(const Key('ring-breeze')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('ring-breeze')));
      await tester.pumpAndSettle();
      expect(s.box.read(soundPrefsProvider).ring, 'breeze');
      expect(s.out.log.last, startsWith('loop:'));
      await tester.ensureVisible(find.byKey(const Key('ring-try-hop')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('ring-try-hop')));
      await tester.pumpAndSettle();
      expect(s.box.read(soundPrefsProvider).ring, 'breeze', reason: 'trying is not choosing');
      await tester.ensureVisible(find.byKey(const Key('ring-default')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('ring-default')));
      await tester.pumpAndSettle();
      expect(s.box.read(soundPrefsProvider).ring, isNull);
      expect(s.out.log.last, 'stop');
      await tester.pump(ringPreviewFor);
      expect(find.text(tr('calls.tone.title')), findsOneWidget);
    });
  });
}
