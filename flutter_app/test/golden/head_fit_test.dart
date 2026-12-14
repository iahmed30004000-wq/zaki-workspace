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

/// Every word of the title stands on one line: a title breaks between its words, never inside one (the last look at step 7d found «الإشعارا» on a
/// line and «ت» alone on the next).
void expectWordsWhole(WidgetTester tester, String key, {required String at}) {
  final title = paragraphOf(tester, find.byKey(Key(key)));
  final text = title.text.toPlainText();
  for (final word in RegExp(r'\S+').allMatches(text)) {
    final lines = title.getBoxesForSelection(TextSelection(baseOffset: word.start, extentOffset: word.end)).map((b) => b.top.round()).toSet();
    expect(lines, hasLength(1), reason: '$key: «${word.group(0)}» whole on one line at $at');
  }
}

/// The letter size a title is drawn at: its own size through the letters it was given.
double drawnSize(WidgetTester tester, String key) {
  final title = paragraphOf(tester, find.byKey(Key(key)));
  final style = (title.text as TextSpan).style ?? (title.text as TextSpan).children!.first.style!;
  return title.textScaler.scale(style.fontSize!);
}

void main() {
  for (final width in <double>[320, 360, 392]) {
    testWidgets('a title of one word is never broken inside it: «الإشعارات» beside the way back and a pill of three on a phone $width wide, with the letters at 1, 1.3, 1.6 and 2', (tester) async {
      asPhone(tester, size: Size(width, 850));
      final t = await openTour(tester);
      await t.push(tester, '/notifications');
      expect(find.byKey(const Key('notifications-read-all')), findsOneWidget, reason: 'one unread: «تحديد الكل كمقروء» is the pill\'s third button');
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      for (final scale in <double>[1, 1.3, 1.6, 2]) {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        await tester.pumpAndSettle();
        expectWordsWhole(tester, 'notifications-title', at: '×$scale');
        expect(paragraphOf(tester, find.byKey(const Key('notifications-title'))).didExceedMaxLines, isFalse, reason: 'whole at ×$scale');
        expect(tester.takeException(), isNull, reason: 'nothing spills at ×$scale');
        expect(tester.getRect(find.byKey(const Key('notification-n1'))).top, greaterThanOrEqualTo(tester.getRect(find.byKey(const Key('notifications-title'))).bottom), reason: 'the list starts under the title at ×$scale');
      }
    });
  }

  for (final scale in <double>[1, 1.6, 2]) {
    testWidgets('the four places of the bar have one title, at one size on one line, with the letters at $scale', (tester) async {
      asPhone(tester);
      await openTour(tester);
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpAndSettle();
      final titles = <String, String>{'nav-chat': 'chat-list-title', 'nav-today': 'today-greeting', 'nav-tasks': 'mywork-title', 'nav-me': 'home-title'};
      final drawn = <String, (double, double)>{};
      for (final place in titles.entries) {
        await tester.tap(find.byKey(Key(place.key)));
        await tester.pumpAndSettle();
        // the bar at the bottom spills at twice the letters (its places' column, `glass_tabs.dart`): noticed in step 7d's review, for its own step
        tester.takeException();
        drawn[place.value] = (drawnSize(tester, place.value), tester.getRect(find.byKey(Key(place.value))).center.dy);
      }
      final chats = drawn['chat-list-title']!;
      for (final title in drawn.entries) {
        expect(title.value.$1, closeTo(chats.$1, 0.01), reason: '${title.key}: the chat list\'s size at ×$scale');
        expect(title.value.$2, closeTo(chats.$2, 0.5), reason: '${title.key}: the chat list\'s line at ×$scale');
      }
    });
  }

  for (final width in <double>[320, 360, 392]) {
    testWidgets('the lists\' head never cuts its title: «مكتبة مساحة العمل» stands whole on a phone $width wide, with the letters at 1, 1.3, 1.6 and 2', (tester) async {
      asPhone(tester, size: Size(width, 850));
      final t = await openTour(tester);
      await t.push(tester, '/files');
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      for (final scale in <double>[1, 1.3, 1.6, 2]) {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        await tester.pumpAndSettle();
        expectWordsWhole(tester, 'files-title', at: '×$scale');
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
