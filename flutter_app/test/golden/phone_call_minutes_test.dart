import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zaki_workspace/src/calls/call_media.dart';

import 'support/shots.dart';
import 'support/tour.dart';

/// THE CALL'S TEXT RECORD, AS PICTURES (the audit of 2026-12-16 22:15): the red «عم يتسجّل النص» with the owner's switch on the call, and the minutes after it.
void main() {
  for (final theme in <String>['night', 'tg-day']) {
    group('[$theme]', () {
      screenTest('the call with the text record on: the red mark and the owner\'s switch', (tester) async {
        final t = await openTour(tester, theme: theme);
        t.calls.recording = <String, dynamic>{'on': true, 'canSet': true, 'days': 30};
        await t.push(tester, '/call/k1?n=${Uri.encodeQueryComponent('سارة')}');
        t.rooms.last.others = const <MediaPeer>[MediaPeer(id: 'u2', name: 'سارة', isMe: false, micOn: true, speaking: true)];
        t.rooms.last.emit(const MediaChanged());
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('recording-on')), findsOneWidget);
        await shot(tester, 'phone/$theme/call_recording');
      });

      screenTest('the minutes of the call', (tester) async {
        final t = await openTour(tester, theme: theme);
        t.calls.minutesState = 'done';
        t.calls.minutesBody = <String, dynamic>{
          'summary': 'اتفقنا على موعد إطلاق الحملة وتوزيع التصاميم على الفريق.',
          'decisions': <String>['نطلق يوم الأحد', 'الميزانية كما هي'],
          'tasks': <Map<String, dynamic>>[
            <String, dynamic>{'title': 'جهّز الصور', 'who': 'سارة'},
            <String, dynamic>{'title': 'راجع النص', 'who': null},
          ],
        };
        await t.push(tester, '/call/k1?n=${Uri.encodeQueryComponent('سارة')}');
        await tester.tap(find.byKey(const Key('call-leave')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('call-minutes')));
        await tester.pumpAndSettle();
        await shot(tester, 'phone/$theme/call_minutes');
      });
    });
  }
}
