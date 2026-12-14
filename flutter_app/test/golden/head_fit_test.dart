import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/shots.dart';
import 'support/tour.dart';

/// Measured with the app's REAL fonts (this folder's `flutter_test_config.dart`): the test font draws every letter as a square, so it cannot say
/// whether an Arabic title fits. The review of step 7d found the library's title cut and the person's initial cut by its disc; these hold them.

RenderParagraph paragraphOf(WidgetTester tester, Finder of) => tester.renderObject<RenderParagraph>(find.descendant(of: of, matching: find.byType(RichText)).first);

/// The letter fits its disc: its own height with the phone's letters (not the box the disc hands it, which is never taller than the disc — a
/// letter taller than that is drawn past the circle and cut, as the review's picture showed).
void expectInsideDisc(WidgetTester tester, String key) {
  final disc = tester.getSize(find.byKey(Key(key)));
  final letter = paragraphOf(tester, find.byKey(Key(key)));
  expect(letter.getMinIntrinsicHeight(double.infinity), lessThanOrEqualTo(disc.height), reason: '$key: the letter fits its disc');
}

void main() {
  for (final width in <double>[320, 360, 392]) {
    testWidgets('the lists\' head never cuts its title: «مكتبة مساحة العمل» stands whole on a phone $width wide, with the letters at 1, 1.3, 1.6 and 2', (tester) async {
      asPhone(tester, size: Size(width, 850));
      final t = await openTour(tester);
      await t.push(tester, '/files');
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      for (final scale in <double>[1, 1.3, 1.6, 2]) {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        await tester.pumpAndSettle();
        expect(paragraphOf(tester, find.byKey(const Key('files-title'))).didExceedMaxLines, isFalse, reason: 'whole at ×$scale');
        expect(tester.takeException(), isNull, reason: 'nothing spills at ×$scale');
        expect(tester.getRect(find.byKey(const Key('file-f1'))).top, greaterThanOrEqualTo(tester.getRect(find.byKey(const Key('files-title'))).bottom), reason: 'the list starts under the title at ×$scale');
      }
    });
  }

  testWidgets('at twice the letters, the person\'s initial stays inside its disc, on «المزيد» and on «حسابي»', (tester) async {
    asPhone(tester);
    final t = await openTour(tester);
    await t.go(tester, '/me');
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpAndSettle();
    // the bar at the bottom spills at twice the letters (its places' column, `glass_tabs.dart`): noticed in step 7d's review, for its own step
    tester.takeException();
    expectInsideDisc(tester, 'home-me-initial');
    await t.push(tester, '/account');
    expectInsideDisc(tester, 'account-initial');
  });
}
