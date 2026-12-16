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
      desktopTest('phase 1: the window with its own title bar (minimise · maximise · close), over the chat list', (tester) async {
        await openTour(tester, theme: theme, extra: [ownTitleBarProvider.overrideWithValue(true), desktopFrameProvider.overrideWithValue(true)]);
        expect(find.byKey(const Key('win-close')), findsOneWidget);
        await shot(tester, 'desktop/$theme/phase1_window');
      });
    });
  }
}
