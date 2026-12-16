import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/shots.dart';
import 'support/tour.dart';

/// «+ مهمة فورية» ON «مهامي», AS PICTURES (the audit of 2026-12-16 22:15): the button where the site has it, and its form.
void main() {
  for (final theme in <String>['night', 'tg-day']) {
    group('[$theme]', () {
      screenTest('«مهامي» with «+ مهمة فورية»', (tester) async {
        final t = await openTour(tester, theme: theme);
        t.work.instant = <String, dynamic>{
          'task': true,
          'ticket': false,
          'space': <String, dynamic>{'id': 's1', 'name': 'مساحتي'},
          'people': <Map<String, dynamic>>[
            <String, dynamic>{'id': 'u1', 'name': 'أحمد'},
            <String, dynamic>{'id': 'u2', 'name': 'سارة'},
          ],
          'defaultDue': '2026-12-17T09:00',
        };
        await t.go(tester, '/tasks');
        await shot(tester, 'phone/$theme/my_tasks_instant');
        await tester.tap(find.byKey(const Key('instant-task')));
        await tester.pumpAndSettle();
        await tester.enterText(find.byKey(const Key('instant-title')), 'جهّز عرض الأسعار');
        await tester.pumpAndSettle();
        await shot(tester, 'phone/$theme/instant_form');
      });
    });
  }
}
