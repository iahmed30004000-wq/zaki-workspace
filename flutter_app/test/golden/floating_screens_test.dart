import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zaki_workspace/src/i18n/i18n.dart';
import 'package:zaki_workspace/src/work/ui/task_screen.dart';
import 'package:zaki_workspace/src/work/ui/work_widgets.dart' show toast;

import 'support/shots.dart';
import 'support/tour.dart';

/// Step 7g, as pictures: the floating things that are not glass, in the site's shape (`src/components/ui/dropdown-menu.tsx`, `dialog.tsx`,
/// `toast.tsx`) — a file's menu, the question before deleting it and the toast after — over the library, the tour's data (`support/tour.dart`).
/// Step 7h: on «اليوم» the toast after a tick floats above the place's round button and the bar, never over them, and so does the toast a task
/// opened from the day said, once the person is back (its independent review).
void main() {
  for (final theme in <String>['night', 'tg-day']) {
    group('[$theme]', () {
      screenTest('a file\'s menu, the question before deleting it and the toast after, over the library', (tester) async {
        final t = await openTour(tester, theme: theme);
        await t.push(tester, '/files');
        await tester.tap(find.byKey(const Key('file-menu-f1')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('file-delete-f1')), findsOneWidget);
        await shot(tester, '$theme/floating_menu');
        await tester.tap(find.byKey(const Key('file-delete-f1')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('confirm-ok')), findsOneWidget);
        await shot(tester, '$theme/floating_dialog');
        await tester.tap(find.byKey(const Key('confirm-ok')));
        await tester.pumpAndSettle();
        expect(find.byType(SnackBar), findsOneWidget);
        await shot(tester, '$theme/floating_toast');
      });

      screenTest('«اليوم» after a tick: the toast floats above «مهمة جديدة» and the bar (step 7h)', (tester) async {
        final t = await openTour(tester, theme: theme);
        await t.go(tester, '/today');
        await settleAssetImages(tester);
        await tester.tap(find.byKey(const Key('tick-w2')));
        await tester.pumpAndSettle();
        expect(find.byType(SnackBar), findsOneWidget);
        await shot(tester, '$theme/today_toast');
      });

      screenTest('«اليوم» back from a task that said something: that toast floats above «مهمة جديدة» too (the review of step 7h)', (tester) async {
        final t = await openTour(tester, theme: theme);
        await t.go(tester, '/today');
        await settleAssetImages(tester);
        await t.push(tester, '/task/w2');
        // what the task page says after a change (`task_screen.dart`), then the way back
        toast(tester.element(find.byType(TaskScreen)), tr('task.updated'));
        await tester.pumpAndSettle();
        t.router.pop();
        await tester.pumpAndSettle();
        await settleAssetImages(tester);
        expect(find.byType(TaskScreen), findsNothing);
        expect(find.byType(SnackBar), findsOneWidget);
        await shot(tester, '$theme/today_toast_back');
      });
    });
  }
}
