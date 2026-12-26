import 'package:flutter/gestures.dart' show kLongPressTimeout;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zaki_workspace/src/net/api_result.dart' show Ok;

import 'support/shots.dart';
import 'support/tour.dart';

/// THE PHONE'S VOICE TAKE, AS PICTURES (Ahmad's order of 2026-12-17 00:24), state by state as the site's phone recording bar draws them: hold · locked ·
/// locked with the live words (and the language list, and the speech settings) · paused with the words of the take · thrown away.
void main() {
  for (final theme in <String>['night', 'tg-day']) {
    group('[$theme]', () {
      Future<Tour> open(WidgetTester tester, {bool live = false, bool transcribe = false}) async {
        final t = await openTour(tester, theme: theme);
        t.chat.headers['dm1']!['voiceLiveText'] = live;
        t.chat.headers['dm1']!['voiceTranscript'] = transcribe;
        t.chat.transcribeAnswer = const Ok<Map<String, dynamic>>(<String, dynamic>{'text': 'جهّزي العرض قبل الغد وابعتيه للزبون'});
        await t.push(tester, '/chat/dm1');
        return t;
      }

      screenTest('1 · hold: the dot, the time, «السحب للإلغاء ‹», the lock above the big circle', (tester) async {
        final t = await open(tester);
        final g = await tester.startGesture(tester.getCenter(find.byKey(const Key('composer-mic'))));
        await tester.pump(kLongPressTimeout + const Duration(milliseconds: 50));
        for (final l in const <int>[10, 35, 70, 90, 55]) {
          t.recorder.hear(l);
        }
        await tester.pump(const Duration(milliseconds: 250));
        await shot(tester, 'phone/$theme/voice_hold');
        await g.up();
        await tester.pump();
      });

      screenTest('2 · locked, no live words: «إلغاء», the pause above the circle that sends', (tester) async {
        final t = await open(tester);
        await tester.tap(find.byKey(const Key('composer-mic')));
        await tester.pump(const Duration(milliseconds: 300));
        t.recorder.hear(80);
        await tester.pump(const Duration(milliseconds: 250));
        await shot(tester, 'phone/$theme/voice_locked');
      });

      screenTest('3 · locked with the live words: the gear, the language, «ابعت كنص», «عم أسمع…»', (tester) async {
        await open(tester, live: true);
        await tester.tap(find.byKey(const Key('composer-mic')));
        await tester.pump(const Duration(milliseconds: 300));
        await shot(tester, 'phone/$theme/voice_live_listening');
      });

      screenTest('4 · the live words written, and the language list open', (tester) async {
        final t = await open(tester, live: true);
        await tester.tap(find.byKey(const Key('composer-mic')));
        await tester.pump(const Duration(milliseconds: 300));
        t.speech.hear('مرحبا سارة كيفك اليوم', isFinal: true);
        t.speech.hear('بدي أسألك عن العرض');
        await tester.pump();
        await tester.tap(find.byKey(const Key('live-lang')));
        await tester.pump(const Duration(milliseconds: 300));
        await shot(tester, 'phone/$theme/voice_live_languages');
      });

      screenTest('5 · the speech settings, over the recording', (tester) async {
        await open(tester, live: true, transcribe: true);
        await tester.tap(find.byKey(const Key('composer-mic')));
        await tester.pump(const Duration(milliseconds: 300));
        await tester.tap(find.byKey(const Key('live-settings')));
        await tester.pumpAndSettle();
        await shot(tester, 'phone/$theme/voice_speech_settings');
      });

      screenTest('6 · paused: the bin, the take to listen to, «go on» above the send circle, and the words the service wrote', (tester) async {
        await open(tester, transcribe: true);
        await tester.tap(find.byKey(const Key('composer-mic')));
        await tester.pump(const Duration(milliseconds: 300));
        await tester.tap(find.byKey(const Key('rec-pause')));
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pump(const Duration(milliseconds: 300));
        await shot(tester, 'phone/$theme/voice_paused_words');
      });

      screenTest('7 · thrown away: the bin\'s lid is open', (tester) async {
        await open(tester);
        await tester.tap(find.byKey(const Key('composer-mic')));
        await tester.pump(const Duration(milliseconds: 300));
        await tester.tap(find.byKey(const Key('rec-cancel')));
        await tester.pump(const Duration(milliseconds: 200));
        await shot(tester, 'phone/$theme/voice_cancelling');
        await tester.pump(const Duration(seconds: 1));
      });
    });
  }
}
