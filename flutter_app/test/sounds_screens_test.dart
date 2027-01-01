import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zaki_workspace/src/app.dart';
import 'package:zaki_workspace/src/auth/session.dart';
import 'package:zaki_workspace/src/chat/chat_live.dart';
import 'package:zaki_workspace/src/chat/chat_state.dart';
import 'package:zaki_workspace/src/i18n/i18n.dart';
import 'package:zaki_workspace/src/net/models.dart';
import 'package:zaki_workspace/src/sounds/chat_sounds.dart';
import 'package:zaki_workspace/src/sounds/chime_rules.dart';
import 'package:zaki_workspace/src/sounds/sound_out.dart';
import 'package:zaki_workspace/src/sounds/sound_prefs.dart';

import 'support/chat_fixtures.dart';
import 'support/fakes.dart';
import 'support/sound_fakes.dart';

/// The sounds on their screens: «الإشعارات والأصوات» in «حسابي» (the site's «الإعدادات ← الإشعارات»), «صوت هالموضوع» in the conversation's «⋮», and the live line that plays.
Future<({FakeSoundOut out, ProviderContainer box, FakeApi api, FakeChatServer chat})> open(WidgetTester tester, {bool tones = true, bool toAccount = false, String kind = 'TOPIC', bool openChat = false}) async {
  final api = FakeApi(signedIn: true)..meNow = Me(id: 'u1', name: 'أحمد', username: 'ahmad', chatSounds: tones);
  final chat = FakeChatServer(api);
  chat.rows = <Map<String, dynamic>>[row('c1', title: 'المشتريات', kind: kind)];
  chat.messages['c1'] = <Map<String, dynamic>>[msg('m1', at: '2026-12-12T07:00:00.000Z')];
  chat.header('c1', kind: kind);
  final out = FakeSoundOut();
  final r = rig(api: api);
  tester.view.physicalSize = const Size(800, 4400);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(overrides: <Override>[...r.overrides, soundOutProvider.overrideWithValue(out)], child: const ZakiApp()));
  await tester.pumpAndSettle();
  final box = ProviderScope.containerOf(tester.element(find.byType(ZakiApp)));
  if (toAccount) {
    for (final k in <String>['nav-me', 'home-account']) {
      if (k.startsWith('home-') && find.byKey(Key(k)).evaluate().isEmpty) {
        await tester.scrollUntilVisible(find.byKey(Key(k)), 300, scrollable: find.descendant(of: find.byType(ListView).first, matching: find.byType(Scrollable)).first);
      }
      await tester.ensureVisible(find.byKey(Key(k)));
      await tester.tap(find.byKey(Key(k)));
      await tester.pumpAndSettle();
    }
  }
  if (openChat) {
    await tester.tap(find.byKey(const ValueKey<String>('c1')));
    await tester.pumpAndSettle();
  }
  return (out: out, box: box, api: api, chat: chat);
}

void main() {
  group('«الإشعارات والأصوات» in «حسابي»', () {
    testWidgets('the six tones in the site\'s order, the switch, the volume and «جرّب الصوت»', (tester) async {
      await open(tester, toAccount: true);
      for (final id in <String>['duo', 'bubble', 'bell', 'marimba', 'taps', 'chirp']) {
        await tester.ensureVisible(find.byKey(Key('chat-tone-$id')));
        expect(find.byKey(Key('chat-tone-$id')), findsOneWidget, reason: id);
      }
      expect(find.byKey(const Key('chat-sounds-switch')), findsOneWidget);
      expect(find.byKey(const Key('chat-volume')), findsOneWidget);
      expect(find.byKey(const Key('chat-sound-try')), findsOneWidget);
      expect(find.text(tr('settingsMe.cs.title')), findsOneWidget);
    });

    testWidgets('a tap on a tone chooses it and plays it at the chosen volume; the choice is kept', (tester) async {
      final s = await open(tester, toAccount: true);
      await tester.ensureVisible(find.byKey(const Key('chat-tone-bell')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('chat-tone-bell')));
      await tester.pumpAndSettle();
      expect(s.box.read(soundPrefsProvider).tone, 'bell');
      expect(s.out.log, hasLength(1));
      expect(s.out.log.single, startsWith('wav:'));
      expect(s.out.log.single, endsWith('@0.50'), reason: 'the default volume');
      expect(find.descendant(of: find.byKey(const Key('chat-tone-bell')), matching: find.byIcon(Icons.check_rounded)), findsOneWidget);
    });

    testWidgets('«جرّب الصوت» plays the chosen tone again; the volume is a percent', (tester) async {
      final s = await open(tester, toAccount: true);
      s.box.read(soundPrefsProvider.notifier).setVolume(0.3);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('chat-sound-try')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('chat-sound-try')));
      await tester.pumpAndSettle();
      expect(s.out.log.single, endsWith('@0.30'));
      expect(tester.widget<Text>(find.byKey(const Key('chat-volume-value'))).data, '30%');
    });

    testWidgets('«أصوات الدردشة جوا التطبيق» off is kept and silences the preview of nothing else', (tester) async {
      final s = await open(tester, toAccount: true);
      await tester.ensureVisible(find.byKey(const Key('chat-sounds-switch')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('chat-sounds-switch')));
      await tester.pumpAndSettle();
      expect(s.box.read(soundPrefsProvider).enabled, isFalse);
      s.box.read(chatSoundsProvider).sent();
      expect(s.out.log, isEmpty);
    });
  });

  group('«صوت هالموضوع» in the conversation\'s «⋮»', () {
    Future<void> menu(WidgetTester tester) async {
      await tester.tap(find.byKey(const Key('conv-more')));
      await tester.pumpAndSettle();
    }

    testWidgets('a topic, with the company\'s tones on: «كل الرسائل» or «الذكر بس», kept for this topic only', (tester) async {
      final s = await open(tester, openChat: true);
      await menu(tester);
      expect(find.byKey(const Key('conv-sound')), findsOneWidget);
      await tester.tap(find.byKey(const Key('conv-sound')));
      await tester.pumpAndSettle();
      expect(find.text(tr('chatsound.mode.hint')), findsOneWidget);
      await tester.tap(find.byKey(const Key('topic-sound-mentions')));
      await tester.pumpAndSettle();
      expect(s.box.read(soundPrefsProvider).topicMode('c1'), TopicSoundMode.mentions);
      await tester.tap(find.byKey(const Key('topic-sound-all')));
      await tester.pumpAndSettle();
      expect(s.box.read(soundPrefsProvider).topics, isEmpty);
    });

    testWidgets('no row in a private chat, and none while the company\'s tones are off', (tester) async {
      await open(tester, openChat: true, kind: 'DM');
      await menu(tester);
      expect(find.byKey(const Key('conv-sound')), findsNothing);
    });

    testWidgets('…nor while the company\'s tones are off', (tester) async {
      await open(tester, openChat: true, tones: false);
      await menu(tester);
      expect(find.byKey(const Key('conv-sound')), findsNothing);
    });
  });

  group('the sounds are played where the chat is', () {
    testWidgets('sending a message makes the soft pop', (tester) async {
      final s = await open(tester, openChat: true);
      await tester.enterText(find.byType(TextField).last, 'مرحبا');
      await tester.pump();
      await tester.tap(find.byKey(const Key('composer-send')));
      await tester.pumpAndSettle();
      expect(s.out.log, contains('asset:sounds/sent.mp3@0.60'));
    });

    test('the live line: a message in another chat sounds the chosen tone; the open chat\'s message sounds once, and the first answer of a session makes none', () async {
      final api = FakeApi(signedIn: true)..meNow = const Me(id: 'u1', name: 'أحمد', username: 'ahmad', chatSounds: true);
      final server = FakeChatServer(api);
      server.rows = <Map<String, dynamic>>[row('c1', title: 'أ', kind: 'TOPIC'), row('c2', title: 'ب', kind: 'TOPIC')];
      server.messages['c1'] = <Map<String, dynamic>>[msg('m1')];
      server.messages['c2'] = <Map<String, dynamic>>[msg('n1')];
      server.header('c1', kind: 'TOPIC');
      server.header('c2', kind: 'TOPIC');
      final out = FakeSoundOut();
      final r = rig(api: api);
      var clock = DateTime.utc(2026, 12, 10, 10, 5);
      final box = ProviderContainer(overrides: <Override>[...r.overrides, soundOutProvider.overrideWithValue(out), soundClockProvider.overrideWithValue(() => clock)]);
      addTearDown(box.dispose);
      box.listen(sessionProvider, (_, _) {});
      for (var i = 0; i < 40; i++) {
        await Future<void>.delayed(Duration.zero);
      }
      box.read(conversationRegistryProvider).open.add('c1');
      final live = box.read(chatLiveProvider);
      await live.tick(); // where is now: no sound
      expect(out.log, isEmpty);

      Map<String, dynamic> rowOf(String id, String last) => <String, dynamic>{...row(id, kind: 'TOPIC', unread: 1), 'lastMessage': <String, dynamic>{'id': last, 'kind': 'TEXT', 'preview': 'x', 'at': '2026-12-10T10:05:00.000Z', 'mine': false}};
      Map<String, dynamic> sync(String cursor, List<Map<String, dynamic>> rows, List<Map<String, dynamic>> messages) => <String, dynamic>{'cursor': cursor, 'messages': messages, 'reads': <Object>[], 'delivered': <Object>[], 'rows': rows, 'removed': <Object>[]};

      server.nextSync = sync('101', <Map<String, dynamic>>[rowOf('c2', 'n2')], <Map<String, dynamic>>[msg('n2', at: '2026-12-10T10:05:00.000Z')]);
      await live.tick();
      expect(out.log.where((l) => l.startsWith('wav:')).length, 1, reason: 'the other chat: the chosen tone');

      clock = clock.add(const Duration(seconds: 3));
      server.nextSync = sync('102', <Map<String, dynamic>>[rowOf('c1', 'm2')], <Map<String, dynamic>>[msg('m2', at: '2026-12-10T10:05:03.000Z')]);
      await live.tick();
      expect(out.log.where((l) => l.startsWith('wav:')).length, 2, reason: 'the open chat: its own arrival sound (the tone, the company\'s switch being on)');
    });
  });
}
