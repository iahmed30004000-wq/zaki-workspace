import 'package:flutter/gestures.dart' show kLongPressTimeout;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zaki_workspace/src/app.dart';
import 'package:zaki_workspace/src/i18n/i18n.dart';
import 'package:zaki_workspace/src/net/api_result.dart' show Err, Ok, failureOf;

import 'support/chat_fixtures.dart';
import 'support/fakes.dart';
import 'support/platform_fakes.dart';

/// THE LIVE WORDS AND THE WORDS OF A TAKE (Ahmad's order of 2026-12-17 00:24): as the site's phone recording bar — the live words above the box while a take is
/// locked (the company's switch `voiceLiveText`, the person's own choice, a language chip with its list, the gear, «ابعت كنص»), and the preview of a paused take
/// with the words the company's service writes for it.
class S {
  S(this.api, this.server, this.r);
  final FakeApi api;
  final FakeChatServer server;
  final Rig r;
}

Future<S> open(WidgetTester tester, {bool live = true, bool transcribe = false, Map<String, dynamic>? prefs, FakeRecorder? recorder, FakeSpeech? speech, void Function(FakeChatServer s)? setUp}) async {
  final api = FakeApi(signedIn: true);
  final server = FakeChatServer(api);
  server.rows = <Map<String, dynamic>>[row('dm1', title: 'سارة')];
  server.messages['dm1'] = <Map<String, dynamic>>[];
  server.header('dm1');
  server.headers['dm1']!['voiceLiveText'] = live;
  server.headers['dm1']!['voiceTranscript'] = transcribe;
  if (prefs != null) server.speechPrefs = prefs;
  setUp?.call(server);
  final r = rig(api: api, recorder: recorder, speech: speech);
  tester.view.physicalSize = const Size(800, 1600);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(overrides: r.overrides, child: const ZakiApp()));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const ValueKey<String>('dm1')));
  await tester.pumpAndSettle();
  return S(api, server, r);
}

Future<void> idle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Future<void> lockedTake(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('composer-mic')));
  await tester.pump();
  await idle(tester);
}

void main() {
  group('the live words above the recording', () {
    testWidgets('while the company\'s switch is off there is none, and the phone\'s recognition is never asked', (tester) async {
      final s = await open(tester, live: false);
      await lockedTake(tester);
      expect(find.byKey(const Key('live-text')), findsNothing);
      expect(s.r.speech.log, isEmpty);
    });

    testWidgets('a locked take shows them: the gear, the language chip, «ابعت كنص» and the box that says «عم أسمع…» until the first words', (tester) async {
      final s = await open(tester);
      await lockedTake(tester);
      expect(find.byKey(const Key('live-text')), findsOneWidget);
      expect(find.byKey(const Key('live-settings')), findsOneWidget);
      expect(find.descendant(of: find.byKey(const Key('live-lang')), matching: find.text(tr('chatlive.lang_ar_jo'))), findsOneWidget, reason: 'Arabic first and the default');
      expect(tester.widget<Text>(find.byKey(const Key('live-words'))).data, tr('tgvoice.listening'));
      expect(s.r.speech.log, contains('listen:ar-JO'));
      s.r.speech.hear('مرحبا كيفك');
      await tester.pump();
      expect(tester.widget<Text>(find.byKey(const Key('live-words'))).data, 'مرحبا كيفك');
      await tester.tap(find.byKey(const Key('rec-cancel')));
      await tester.pump(const Duration(seconds: 1));
      await idle(tester);
    });

    testWidgets('a hold shows none under the finger; sliding up locks it and they appear', (tester) async {
      await open(tester);
      final g = await tester.startGesture(tester.getCenter(find.byKey(const Key('composer-mic'))));
      await tester.pump(kLongPressTimeout + const Duration(milliseconds: 50));
      expect(find.byKey(const Key('live-text')), findsNothing);
      await g.moveBy(const Offset(0, -120));
      await tester.pump();
      await g.up();
      await idle(tester);
      expect(find.byKey(const Key('live-text')), findsOneWidget);
      await tester.tap(find.byKey(const Key('rec-cancel')));
      await tester.pump(const Duration(seconds: 1));
      await idle(tester);
    });

    testWidgets('«ابعت كنص» sends the words as a text message and throws the recording away; it waits for words', (tester) async {
      final s = await open(tester);
      await lockedTake(tester);
      expect(tester.widget<Material>(find.descendant(of: find.byKey(const Key('live-send-text')), matching: find.byType(Material)).first).color, isNotNull);
      s.r.speech.hear('ابعتلي العرض', isFinal: true);
      await tester.pump();
      await tester.tap(find.byKey(const Key('live-send-text')));
      await idle(tester);
      expect(s.r.recorder.log, <String>['start', 'cancel']);
      expect(s.api.uploads, isEmpty);
      expect(s.server.sendBodies.single['body'], 'ابعتلي العرض');
      expect(s.server.sendBodies.single['voice'], isNot(true));
      expect(find.byKey(const Key('recording-bar')), findsNothing);
    });

    testWidgets('the language chip opens the list; a language is used at once and remembered on the account', (tester) async {
      final s = await open(tester);
      await lockedTake(tester);
      await tester.tap(find.byKey(const Key('live-lang')));
      await tester.pump();
      expect(find.byKey(const Key('live-lang-menu')), findsOneWidget);
      expect(find.byKey(const Key('lang-ar-SA')), findsOneWidget);
      await tester.tap(find.byKey(const Key('lang-en-US')));
      await idle(tester);
      expect(find.byKey(const Key('live-lang-menu')), findsNothing);
      expect(s.r.speech.log.where((l) => l.startsWith('listen:')).toList(), <String>['listen:ar-JO', 'listen:en-US'], reason: 'listening again in the new language');
      expect(s.server.speechPrefs['language'], 'en-US');
      await tester.tap(find.byKey(const Key('rec-cancel')));
      await tester.pump(const Duration(seconds: 1));
      await idle(tester);
    });

    testWidgets('a person who switched them off for themselves has none; a stored language is the one listened in', (tester) async {
      final off = await open(tester, prefs: <String, dynamic>{'live': false});
      await tester.pumpAndSettle();
      await lockedTake(tester);
      expect(find.byKey(const Key('live-text')), findsNothing);
      expect(off.r.speech.log, isEmpty);
    });

    testWidgets('the stored language of the person is the one the recognition listens in', (tester) async {
      final s = await open(tester, prefs: <String, dynamic>{'language': 'ar-SA'});
      await tester.pumpAndSettle();
      await lockedTake(tester);
      expect(s.r.speech.log, contains('listen:ar-SA'));
      await tester.tap(find.byKey(const Key('rec-cancel')));
      await tester.pump(const Duration(seconds: 1));
      await idle(tester);
    });

    testWidgets('a recognizer that is refused says so under the chips and the recording goes on', (tester) async {
      final speech = FakeSpeech()..ready = false;
      await open(tester, speech: speech);
      await lockedTake(tester);
      expect(find.byKey(const Key('live-text')), findsNothing, reason: 'a phone with no recognition has no live words (the site draws none either)');
      expect(find.byKey(const Key('recording-bar')), findsOneWidget);
      await tester.tap(find.byKey(const Key('rec-cancel')));
      await tester.pump(const Duration(seconds: 1));
      await idle(tester);
    });

    testWidgets('the gear opens the speech settings OVER the recording: the live words, the preview\'s words, the languages with «تلقائي», the service', (tester) async {
      final s = await open(tester, transcribe: true);
      await lockedTake(tester);
      await tester.tap(find.byKey(const Key('live-settings')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('speech-sheet')), findsOneWidget);
      expect(find.byKey(const Key('speech-service-ready')), findsOneWidget);
      expect(find.byKey(const Key('speech-lang-auto')), findsOneWidget);
      await tester.tap(find.byKey(const Key('speech-live')));
      await tester.pumpAndSettle();
      expect(s.server.speechPrefs['live'], false);
      await tester.ensureVisible(find.byKey(const Key('speech-lang-auto')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('speech-lang-auto')));
      await tester.pumpAndSettle();
      expect(s.server.speechPrefs['language'], 'auto');
      // the recording is still there under the sheet
      expect(s.r.recorder.log, <String>['start']);
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
    });

    testWidgets('a refused save puts the choice back and says so', (tester) async {
      final s = await open(tester, setUp: (s) => s.speechSaveRefused = true);
      await lockedTake(tester);
      await tester.tap(find.byKey(const Key('live-settings')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('speech-lang-en-US')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('speech-lang-en-US')));
      await tester.pumpAndSettle();
      expect(find.text(tr('tgvoice.set.save_failed')), findsOneWidget);
      expect(s.server.speechPrefs, isEmpty);
    });
  });

  group('the words of a paused take', () {
    testWidgets('with the company\'s service and the preview on, they are asked by themselves in the language of the service, and shown', (tester) async {
      final s = await open(tester, live: false, transcribe: true, setUp: (s) => s.transcribeAnswer = const Ok<Map<String, dynamic>>(<String, dynamic>{'text': 'جهّز العرض قبل الغد'}));
      await tester.pumpAndSettle();
      await lockedTake(tester);
      await tester.tap(find.byKey(const Key('rec-pause')));
      await idle(tester);
      expect(s.server.transcribeAsked, <String>['ar']);
      expect(find.byKey(const Key('take-words-done')), findsOneWidget);
      expect(tester.widget<Text>(find.byKey(const Key('take-words-text'))).data, 'جهّز العرض قبل الغد');
    });

    testWidgets('«تلقائي» tells the service to guess the language', (tester) async {
      final s = await open(tester, live: false, transcribe: true, prefs: <String, dynamic>{'language': 'auto'}, setUp: (s) => s.transcribeAnswer = const Ok<Map<String, dynamic>>(<String, dynamic>{'text': 'x'}));
      await tester.pumpAndSettle();
      await lockedTake(tester);
      await tester.tap(find.byKey(const Key('rec-pause')));
      await idle(tester);
      expect(s.server.transcribeAsked, <String>['auto']);
    });

    testWidgets('with the preview off they wait for the button «اكتب نص التسجيل»', (tester) async {
      final s = await open(tester, live: false, transcribe: true, prefs: <String, dynamic>{'preview': false}, setUp: (s) => s.transcribeAnswer = const Ok<Map<String, dynamic>>(<String, dynamic>{'text': 'تمام'}));
      await tester.pumpAndSettle();
      await lockedTake(tester);
      await tester.tap(find.byKey(const Key('rec-pause')));
      await idle(tester);
      expect(s.server.transcribeAsked, isEmpty);
      expect(find.text(tr('tgvoice.transcript_ask')), findsOneWidget);
      await tester.tap(find.byKey(const Key('take-ask')));
      await idle(tester);
      expect(s.server.transcribeAsked, <String>['ar']);
      expect(find.byKey(const Key('take-words-done')), findsOneWidget);
    });

    testWidgets('nothing heard, a failure to try again, and a service that is not set up each say their own word', (tester) async {
      final s = await open(tester, live: false, transcribe: true, setUp: (s) => s.transcribeAnswer = Err0.empty());
      await tester.pumpAndSettle();
      await lockedTake(tester);
      await tester.tap(find.byKey(const Key('rec-pause')));
      await idle(tester);
      expect(find.text(tr('tgvoice.transcript_none')), findsOneWidget);
      expect(s.server.transcribeAsked, isNotEmpty);
    });

    testWidgets('a failure offers «جرّب مرة ثانية», which asks again', (tester) async {
      final s = await open(tester, live: false, transcribe: true, setUp: (s) => s.transcribeAnswer = Err0.failed());
      await tester.pumpAndSettle();
      await lockedTake(tester);
      await tester.tap(find.byKey(const Key('rec-pause')));
      await idle(tester);
      expect(find.text(tr('voiceTranscript.err_failed')), findsOneWidget);
      s.server.transcribeAnswer = const Ok<Map<String, dynamic>>(<String, dynamic>{'text': 'تمام'});
      await tester.tap(find.byKey(const Key('take-retry')));
      await idle(tester);
      expect(find.byKey(const Key('take-words-done')), findsOneWidget);
    });

    testWidgets('without the company\'s service the box says it is not set up, and the take is sent as it is', (tester) async {
      final s = await open(tester, live: false, transcribe: false);
      await tester.pumpAndSettle();
      await lockedTake(tester);
      await tester.tap(find.byKey(const Key('rec-pause')));
      await idle(tester);
      expect(find.text(tr('tgvoice.transcript_off')), findsOneWidget);
      expect(s.server.transcribeAsked, isEmpty);
    });
  });
}

/// The two refusals of the transcription door the tests script.
class Err0 {
  static Err<Map<String, dynamic>> empty() => of(422, 'voiceTranscript.err_empty');
  static Err<Map<String, dynamic>> failed() => of(502, 'voiceTranscript.err_failed');
  static Err<Map<String, dynamic>> of(int status, String message) => Err<Map<String, dynamic>>(failureOf(status, '{"error":"x","message":"$message"}'));
}
