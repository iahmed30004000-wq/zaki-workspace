import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/shots.dart';
import 'support/tour.dart';

/// Step 7g, as pictures: the floating things that are not glass, in the site's shape (`src/components/ui/dropdown-menu.tsx`, `dialog.tsx`,
/// `toast.tsx`) — a file's menu, the question before deleting it and the toast after — over the library, the tour's data (`support/tour.dart`).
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
    });
  }
}
