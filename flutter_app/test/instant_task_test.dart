import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zaki_workspace/src/i18n/i18n.dart';
import 'package:zaki_workspace/src/net/api_result.dart' show failureOf;

import 'work_screens_test.dart' show go, openApp, tapKey, typeInto;

Map<String, dynamic> offered({String? due}) => <String, dynamic>{
      'task': true,
      'ticket': false,
      'space': <String, dynamic>{'id': 's1', 'name': 'مساحتي'},
      'people': <Map<String, dynamic>>[
        <String, dynamic>{'id': 'u1', 'name': 'أحمد'},
        <String, dynamic>{'id': 'u2', 'name': 'سارة'},
        <String, dynamic>{'id': 'u9', 'name': 'المدير', 'request': true},
      ],
      'defaultDue': due,
    };

void main() {
  group('«+ مهمة فورية» on «مهامي» (the site\'s InstantWorkButton)', () {
    testWidgets('nothing is drawn while the site does not offer it', (tester) async {
      await openApp(tester);
      await go(tester, 'nav-tasks');
      expect(find.byKey(const Key('instant-task')), findsNothing);
    });

    testWidgets('the line, the people and the day: the send waits for a line and a person, and sends them as the site wants them', (tester) async {
      final app = await openApp(tester, setUp: (w) => w.instant = offered(due: '2026-12-17T09:00'));
      await go(tester, 'nav-tasks');
      await tapKey(tester, 'instant-task');
      expect(tester.widget<FilledButton>(find.byKey(const Key('instant-send'))).onPressed, isNull, reason: 'no line, nobody');
      // the day starts as the company\'s own default
      expect(find.text('2026-12-17  09:00'), findsOneWidget);
      await typeInto(tester, 'instant-title', 'جهّز العرض');
      expect(tester.widget<FilledButton>(find.byKey(const Key('instant-send'))).onPressed, isNull, reason: 'still nobody');
      await tapKey(tester, 'instant-people');
      await tester.tap(find.byKey(const Key('person-u2')));
      await tester.tap(find.byKey(const Key('person-u1')));
      await tester.pump();
      await tapKey(tester, 'people-save');
      expect(find.text('سارة · أحمد'), findsOneWidget, reason: 'the first picked is the task\'s own');
      await tapKey(tester, 'instant-priority');
      await tester.tap(find.byKey(const Key('pick-URGENT')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('instant-due-clear')));
      await tester.pump();
      expect(find.text(tr('today.quick.no_date')), findsWidgets);
      await tapKey(tester, 'instant-send');
      final sent = app.work.wrote('POST', '/api/instant/task').single.body! as Map;
      expect(sent['title'], 'جهّز العرض');
      expect(sent['assigneeIds'], <String>['u2', 'u1']);
      expect(sent['priority'], 'URGENT');
      expect(sent['dueDate'], isNull);
      expect(find.byKey(const Key('instant-title')), findsNothing, reason: 'the sheet closed');
      expect(find.text(tr('instant.task.sent')), findsOneWidget);
    });

    testWidgets('a person of a higher rank is only ASKED, and the word says so', (tester) async {
      await openApp(tester, setUp: (w) => w.instant = offered());
      await go(tester, 'nav-tasks');
      await tapKey(tester, 'instant-task');
      await typeInto(tester, 'instant-title', 'راجع الميزانية');
      await tapKey(tester, 'instant-people');
      await tester.tap(find.byKey(const Key('person-u9')));
      await tester.pump();
      await tapKey(tester, 'people-save');
      await tapKey(tester, 'instant-send');
      expect(find.text(tr('taskreq.created')), findsOneWidget);
    });

    testWidgets('a refusal of the site stays in the sheet with the text kept', (tester) async {
      final app = await openApp(tester, setUp: (w) => w.instant = offered());
      app.work.refuse['POST /api/instant/task'] = failureOf(403, '{"error":"forbidden","message":"instant.no_space"}');
      await go(tester, 'nav-tasks');
      await tapKey(tester, 'instant-task');
      await typeInto(tester, 'instant-title', 'مهمة');
      await tapKey(tester, 'instant-people');
      await tester.tap(find.byKey(const Key('person-u1')));
      await tester.pump();
      await tapKey(tester, 'people-save');
      await tapKey(tester, 'instant-send');
      expect(find.byKey(const Key('instant-error')), findsOneWidget);
      expect(tester.widget<TextField>(find.byKey(const Key('instant-title'))).controller!.text, 'مهمة');
    });
  });
}
