import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zaki_workspace/src/i18n/i18n.dart';
import 'package:zaki_workspace/src/theme/glass.dart';
import 'package:zaki_workspace/src/theme/glass_head.dart';
import 'package:zaki_workspace/src/theme/palettes.g.dart';
import 'package:zaki_workspace/src/theme/zk_theme.dart';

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

/// The letter size a title is drawn at: the size of its first words (the title, before what it belongs to) through the letters it was given.
double drawnSize(WidgetTester tester, String key) {
  final title = paragraphOf(tester, find.byKey(Key(key)));
  double? size;
  void walk(InlineSpan span, TextStyle above) {
    final style = above.merge(span.style);
    if (span is! TextSpan) return;
    if (size == null && (span.text ?? '').isNotEmpty) size = style.fontSize;
    for (final child in span.children ?? const <InlineSpan>[]) {
      walk(child, style);
    }
  }

  walk(title.text, const TextStyle());
  return title.textScaler.scale(size!);
}

/// Every run of the title that [run] matches stands on one line (a name the text engine may break at its hyphens, or may not break at its
/// no-break spaces).
void expectRunsWhole(WidgetTester tester, String key, RegExp run, {required String at}) {
  final title = paragraphOf(tester, find.byKey(Key(key)));
  final text = title.text.toPlainText();
  for (final m in run.allMatches(text)) {
    final lines = title.getBoxesForSelection(TextSelection(baseOffset: m.start, extentOffset: m.end)).map((b) => b.top.round()).toSet();
    expect(lines, hasLength(1), reason: '$key: «${m.group(0)}» whole on one line at $at');
  }
}

/// The projects' head alone, as the projects page holds it on a phone [width] wide (8 points each side, the way back, the filter and the search
/// in the pill), with the space's name [sub], the phone's letters at [scale] and its bold letters when [bold], in [theme].
Future<void> hostHead(WidgetTester tester, {required double width, required String sub, double scale = 1, bool bold = false, String theme = 'night'}) async {
  final container = ProviderContainer();
  addTearDown(container.dispose);
  container.read(themeKeyProvider.notifier).follow(theme);
  await tester.pumpWidget(UncontrolledProviderScope(
    container: container,
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: materialThemeOf(themeOf(theme)),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale), boldText: bold),
        child: Directionality(textDirection: TextDirection.rtl, child: child!),
      ),
      home: Scaffold(
        body: SafeArea(
          child: Align(
            alignment: Alignment.topCenter,
            child: Padding(
              padding: const EdgeInsets.only(top: 6),
              child: SizedBox(
                width: width - 16,
                child: GlassListHead(
                  backKey: const Key('head-back'),
                  onBack: () {},
                  titleKey: const Key('head-title'),
                  title: tr('nav.projects'),
                  sub: sub,
                  pill: <Widget>[
                    PillIcon(icon: Icons.tune_rounded, label: tr('appshell.filter.search'), onPressed: () {}),
                    PillIcon(icon: Icons.search_rounded, label: tr('appshell.filter.search'), onPressed: () {}),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  ));
  await tester.pumpAndSettle();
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

  group('a space\'s name is measured as the text engine breaks it (the last look at #487)', () {
    testWidgets('a name of hyphens breaks at its hyphens: the title keeps its size', (tester) async {
      asPhone(tester, size: const Size(320, 850));
      await hostHead(tester, width: 320, sub: 'Marketing-and-Sales-Middle-East');
      expect(drawnSize(tester, 'head-title'), closeTo(26, 0.01), reason: 'the phone\'s own size: no run of the name is too long');
      expectRunsWhole(tester, 'head-title', RegExp(r'[^ \-]+'), at: '320 ×1');
      expect(paragraphOf(tester, find.byKey(const Key('head-title'))).didExceedMaxLines, isFalse);
    });

    testWidgets('a name joined by no-break spaces is one run: it stays whole', (tester) async {
      asPhone(tester, size: const Size(320, 850));
      await hostHead(tester, width: 320, sub: 'فريق\u00A0المبيعات\u00A0والتسويق', scale: 1.3);
      expectRunsWhole(tester, 'head-title', RegExp('[^ ]+'), at: '320 ×1.3');
      expect(paragraphOf(tester, find.byKey(const Key('head-title'))).didExceedMaxLines, isFalse);
      expect(tester.takeException(), isNull);
    });

    testWidgets('with the phone\'s bold letters the name is measured bold: it stays whole', (tester) async {
      asPhone(tester, size: const Size(320, 850));
      await hostHead(tester, width: 320, sub: 'Internationalization', scale: 1.3, bold: true);
      expectWordsWhole(tester, 'head-title', at: '320 ×1.3 bold');
      expect(paragraphOf(tester, find.byKey(const Key('head-title'))).didExceedMaxLines, isFalse);
    });

    testWidgets('a name longer than the line is broken, the title is not drawn smaller than three quarters for it', (tester) async {
      asPhone(tester, size: const Size(320, 850));
      await hostHead(tester, width: 320, sub: 'ZakiWorkspaceZakiWorkspaceZakiWorkspace');
      expect(drawnSize(tester, 'head-title'), greaterThanOrEqualTo(26 * 0.75 - 0.01));
      expectRunsWhole(tester, 'head-title', RegExp(tr('nav.projects')), at: '320 ×1');
      expect(paragraphOf(tester, find.byKey(const Key('head-title'))).didExceedMaxLines, isFalse);
      expect(tester.takeException(), isNull);
    });

    testWidgets('three quarters of the size the person\'s letters give it: at twice the letters the title is never smaller than the usual size', (tester) async {
      asPhone(tester, size: const Size(320, 850));
      await hostHead(tester, width: 320, sub: 'ZakiWorkspaceZakiWorkspaceZakiWorkspace', scale: 2);
      expect(drawnSize(tester, 'head-title'), greaterThanOrEqualTo(26 * GlassSpec.titleScale * 0.75 - 0.01), reason: 'three quarters of 34.84: no less than the 26 of the usual letters');
      expectRunsWhole(tester, 'head-title', RegExp(tr('nav.projects')), at: '320 ×2');
      expect(tester.takeException(), isNull);
    });
  });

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
