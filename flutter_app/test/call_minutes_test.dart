import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zaki_workspace/src/calls/ui/recording_mark.dart';
import 'package:zaki_workspace/src/i18n/i18n.dart';
import 'package:zaki_workspace/src/net/api_result.dart';

import 'support/call_app.dart';
import 'support/call_fakes.dart';

void main() {
  group('the call\'s text record (the site\'s «عم يتسجّل النص») and its minutes', () {
    testWidgets('the owner sees «سجّل النص» while it is off; a press turns it on, tells so, and the red mark appears', (tester) async {
      final a = await boot(tester, setUp: (s, _) => s.recording = <String, dynamic>{'on': false, 'canSet': true, 'days': 30});
      await a.push(tester, '/call/k1?n=سارة');
      expect(find.byKey(const Key('recording-on')), findsNothing);
      expect(find.descendant(of: find.byKey(const Key('recording-toggle')), matching: find.text(tr('calls.minutes.start'))), findsOneWidget);
      await tester.tap(find.byKey(const Key('recording-toggle')));
      await tester.pumpAndSettle();
      expect(a.calls.sent.where((s) => s.path == '/api/calls/k1/minutes' && s.body is Map && (s.body! as Map)['on'] == true), isNotEmpty);
      expect(find.byKey(const Key('recording-on')), findsOneWidget);
      expect(find.text(tr('calls.minutes.mark')), findsOneWidget);
      expect(find.text(tr('calls.minutes.started')), findsOneWidget, reason: 'the toast says it began');
      expect(find.descendant(of: find.byKey(const Key('recording-toggle')), matching: find.text(tr('calls.minutes.stop'))), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
      // and off again
      await tester.tap(find.byKey(const Key('recording-toggle')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('recording-on')), findsNothing);
      expect(find.text(tr('calls.minutes.stopped')), findsOneWidget);
    });

    testWidgets('anybody else sees the red mark while it is on, with no switch; and nothing at all while it is off', (tester) async {
      final on = await boot(tester, setUp: (s, _) => s.recording = <String, dynamic>{'on': true, 'canSet': false, 'days': 14});
      await on.push(tester, '/call/k1?n=سارة');
      expect(find.byKey(const Key('recording-on')), findsOneWidget);
      expect(find.byKey(const Key('recording-toggle')), findsNothing);
      expect(find.byKey(const Key('recording-days')), findsNothing);
    });

    testWidgets('nothing is drawn while it is off and I cannot turn it on, or when the site sends no mark', (tester) async {
      final off = await boot(tester, setUp: (s, _) => s.recording = <String, dynamic>{'on': false, 'canSet': false, 'days': 30});
      await off.push(tester, '/call/k1?n=سارة');
      expect(find.byKey(const Key('recording-mark-off')), findsNothing);
      expect(find.byKey(const Key('recording-mark-on')), findsNothing);
    });

    testWidgets('a refusal of the site is said, and the mark stays as it was', (tester) async {
      final a = await boot(tester, setUp: (s, _) => s.recording = <String, dynamic>{'on': false, 'canSet': true, 'days': 30});
      await a.push(tester, '/call/k1?n=سارة');
      a.calls.minutesFailure = const ApiFailure('ما بتقدر تسجّل', status: 403);
      await tester.tap(find.byKey(const Key('recording-toggle')));
      await tester.pumpAndSettle();
      expect(find.text('ما بتقدر تسجّل'), findsOneWidget);
      expect(find.byKey(const Key('recording-on')), findsNothing);
    });

    testWidgets('the days the lines are kept: the sheet takes 1..365 and sends them', (tester) async {
      final a = await boot(tester, setUp: (s, _) => s.recording = <String, dynamic>{'on': true, 'canSet': true, 'days': 30});
      await a.push(tester, '/call/k1?n=سارة');
      await tester.tap(find.byKey(const Key('recording-days')));
      await tester.pumpAndSettle();
      expect(find.text(tr('calls.minutes.promise', <String, Object?>{'days': 30})), findsOneWidget);
      await tester.enterText(find.byKey(const Key('recording-days-field')), '0');
      await tester.pump();
      expect(tester.widget<FilledButton>(find.byKey(const Key('recording-days-save'))).onPressed, isNull, reason: '0 days is refused');
      await tester.enterText(find.byKey(const Key('recording-days-field')), '400');
      await tester.pump();
      expect(tester.widget<FilledButton>(find.byKey(const Key('recording-days-save'))).onPressed, isNull, reason: 'over 365 is refused');
      await tester.enterText(find.byKey(const Key('recording-days-field')), '45');
      await tester.pump();
      await tester.tap(find.byKey(const Key('recording-days-save')));
      await tester.pumpAndSettle();
      expect(a.calls.sent.where((s) => s.body is Map && (s.body! as Map)['retentionDays'] == 45), isNotEmpty);
      expect(find.text(tr('calls.minutes.days_saved')), findsOneWidget);
    });

    testWidgets('after the call: «محضر الاجتماع» opens the summary, the decisions and the tasks that wait for the owner', (tester) async {
      final a = await boot(tester, setUp: (s, _) {
        s.minutesState = 'done';
        s.minutesBody = <String, dynamic>{
          'summary': 'اتفقنا على موعد الإطلاق',
          'decisions': <String>['نطلق يوم الأحد'],
          'tasks': <Map<String, dynamic>>[
            <String, dynamic>{'title': 'جهّز الصور', 'who': 'سارة'},
          ],
          'proposals': <String>[],
          'at': null,
        };
      });
      await a.push(tester, '/call/k1?n=سارة');
      await tester.tap(find.byKey(const Key('call-leave')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('call-minutes')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('minutes-sheet')), findsOneWidget);
      expect(find.text('اتفقنا على موعد الإطلاق'), findsOneWidget);
      expect(find.text('نطلق يوم الأحد'), findsOneWidget);
      expect(find.text('جهّز الصور (سارة)'), findsOneWidget);
      expect(find.text(tr('calls.minutes.tasks_note')), findsOneWidget);
    });

    testWidgets('minutes still being written say so; nobody without a right to them sees a button', (tester) async {
      final a = await boot(tester, setUp: (s, _) => s.minutesState = 'pending');
      await a.push(tester, '/call/k1?n=سارة');
      await tester.tap(find.byKey(const Key('call-leave')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('call-minutes')));
      await tester.pumpAndSettle();
      expect(tester.widget<Text>(find.byKey(const Key('minutes-note'))).data, tr('calls.minutes.pending'));
      expect(find.byType(MinutesSheet), findsOneWidget);
    });

    testWidgets('no right to the minutes (the site sends no state): no button', (tester) async {
      final a = await boot(tester);
      await a.push(tester, '/call/k1?n=سارة');
      await tester.tap(find.byKey(const Key('call-leave')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('call-minutes')), findsNothing);
      expect(find.byKey(const Key('call-done')), findsOneWidget);
    });
  });
}
