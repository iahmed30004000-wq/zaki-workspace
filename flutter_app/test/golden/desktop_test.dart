import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zaki_workspace/src/app.dart';
import 'package:zaki_workspace/src/desktop/window_controls.dart';

import 'support/shots.dart';
import 'support/tour.dart';

/// THE WINDOWS PROGRAM, AS PICTURES: the window at a laptop's size (1100 × 720, density 1) with its own title bar. Each phase of the desktop layout adds its pictures
/// here (`goldens/desktop/<theme>/<phase>_<screen>.png`).
const Size desktopWindow = Size(1100, 720);

void asDesktop(WidgetTester tester, {Size size = desktopWindow}) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  tester.view.padding = FakeViewPadding.zero;
  tester.view.viewPadding = FakeViewPadding.zero;
  addTearDown(tester.view.reset);
}

void desktopTest(String description, Future<void> Function(WidgetTester tester) body) {
  testWidgets(description, (tester) async {
    asDesktop(tester);
    debugDisableShadows = false;
    try {
      await body(tester);
    } finally {
      debugDisableShadows = true;
    }
  });
}

void main() {
  for (final theme in <String>['night', 'tg-day']) {
    group('[$theme]', () {
      final on = [ownTitleBarProvider.overrideWithValue(true), desktopFrameProvider.overrideWithValue(true)];

      desktopTest('phase 1: the window with its own title bar (minimise · maximise · close)', (tester) async {
        await openTour(tester, theme: theme, extra: on);
        expect(find.byKey(const Key('win-close')), findsOneWidget);
        await shot(tester, 'desktop/$theme/phase1_window');
      });

      desktopTest('phase 2: the folders rail, the chats column and the empty pane', (tester) async {
        await openTour(tester, theme: theme, extra: on);
        await settleAssetImages(tester);
        expect(find.byKey(const Key('empty-pane')), findsOneWidget);
        await shot(tester, 'desktop/$theme/phase2_columns');
      });

      desktopTest('phase 2: a chat open in the pane, its row marked in the list', (tester) async {
        await openTour(tester, theme: theme, extra: on);
        await tester.tap(find.byKey(const ValueKey<String>('dm1')));
        await tester.pumpAndSettle();
        await settleAssetImages(tester);
        await shot(tester, 'desktop/$theme/phase2_open_chat');
      });

      testWidgets('phase 2: a narrower window — the list folds to round pictures', (tester) async {
        asDesktop(tester, size: const Size(800, 640));
        debugDisableShadows = false;
        try {
          await openTour(tester, theme: theme, extra: on);
          await tester.tap(find.byKey(const ValueKey<String>('g2')));
          await tester.pumpAndSettle();
          await settleAssetImages(tester);
          await shot(tester, 'desktop/$theme/phase2_pictures_only');
        } finally {
          debugDisableShadows = true;
        }
      });
    });
  }
}
