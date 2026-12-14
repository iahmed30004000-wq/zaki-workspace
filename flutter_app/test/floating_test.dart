import 'dart:io';

import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zaki_workspace/src/theme/glass.dart';
import 'package:zaki_workspace/src/theme/glass_head.dart' show dangerMenuItem, showMenuAt;
import 'package:zaki_workspace/src/theme/palettes.g.dart';
import 'package:zaki_workspace/src/theme/zk_theme.dart';
import 'package:zaki_workspace/src/work/ui/work_widgets.dart' show toast;

/// Step 7g: the floating things that are not glass — a dialog, a menu and the toast — as the site draws them (`src/components/ui/dialog.tsx`,
/// `dropdown-menu.tsx`, `toast.tsx`): solid, over the scrim for a dialog, every word in them readable in all eight themes. The values are written out
/// here from the tokens, so this file says what the site draws and fails on a theme that draws Material's own.
void main() {
  double lum(Color x) => luminanceOf(x.r, x.g, x.b);
  double contrast(Color a, Color b) => contrastOf(lum(a), lum(b));

  // the toast of the site on a phone: on a light theme the text colour with the page's surface on it, on a dark one surface-2 with the text colour
  ({Color fill, Color ink}) siteToast(ZkTheme t) => t.dark ? (fill: t.colors.surface2, ink: t.colors.fg) : (fill: t.colors.fg, ink: t.colors.surface);

  group('the theme of every one of the eight', () {
    test('a dialog: solid surface-1 over the scrim at 60%, 12 round with the muted ring, the title in the headings face, the words quiet', () {
      for (final t in zkThemes) {
        final c = t.colors;
        final d = materialThemeOf(t).dialogTheme;
        expect(d.backgroundColor, c.surface1, reason: t.key);
        expect(d.surfaceTintColor, Colors.transparent, reason: '${t.key}: no Material tint over the surface');
        expect(d.barrierColor, c.scrim.withValues(alpha: 0.6), reason: '${t.key}: the site\'s bg-scrim/60');
        expect(d.shape, isA<RoundedRectangleBorder>(), reason: t.key);
        final shape = d.shape! as RoundedRectangleBorder;
        expect(shape.borderRadius, BorderRadius.circular(12), reason: '${t.key}: rounded-xl');
        expect(shape.side.color, c.muted, reason: '${t.key}: ring-muted');
        expect(shape.side.width, 1, reason: t.key);
        expect(d.insetPadding, const EdgeInsets.all(16), reason: '${t.key}: the whole width but 1rem on each side');
        expect(d.constraints, const BoxConstraints.tightFor(width: 448), reason: '${t.key}: up to the site\'s max-w-md');
        expect(d.titleTextStyle?.color, c.fg, reason: t.key);
        expect(d.titleTextStyle?.fontFamily, t.kufiHeadings ? kufiFont : bodyFont, reason: '${t.key}: an h2 of the site, in the headings face');
        expect(d.titleTextStyle?.fontSize, 16, reason: t.key);
        expect(d.titleTextStyle?.fontWeight, FontWeight.w600, reason: t.key);
        expect(d.titleTextStyle?.wordSpacing, 16 * 0.18, reason: '${t.key}: the site\'s h2 adds 0.18em between its words (`globals.css`)');
        expect(d.contentTextStyle?.color, c.fgMuted, reason: t.key);
        expect(d.contentTextStyle?.fontFamily, bodyFont, reason: t.key);
        expect(d.contentTextStyle?.fontSize, 14, reason: t.key);
      }
    });

    test('a bottom sheet: solid surface-1 over the scrim at 60%, 16 round on top with the muted ring, the grip in the muted ink', () {
      for (final t in zkThemes) {
        final c = t.colors;
        final b = materialThemeOf(t).bottomSheetTheme;
        expect(b.backgroundColor, c.surface1, reason: t.key);
        expect(b.surfaceTintColor, Colors.transparent, reason: '${t.key}: no Material tint over the surface');
        expect(b.modalBackgroundColor, c.surface1, reason: t.key);
        expect(b.modalBarrierColor, c.scrim.withValues(alpha: 0.6), reason: '${t.key}: the site\'s bg-scrim/60');
        expect(b.shape, isA<RoundedRectangleBorder>(), reason: t.key);
        final shape = b.shape! as RoundedRectangleBorder;
        expect(shape.borderRadius, const BorderRadius.vertical(top: Radius.circular(16)), reason: '${t.key}: rounded-t-2xl');
        expect(shape.side.color, c.muted, reason: '${t.key}: ring-muted');
        expect(b.dragHandleColor, c.muted, reason: t.key);
        expect(b.clipBehavior, Clip.antiAlias, reason: '${t.key}: the content follows the rounded top');
        expect(b.elevation, 6, reason: t.key);
        expect(b.modalElevation, 6, reason: t.key);
        expect(b.shadowColor, c.scrim, reason: '${t.key}: D1\'s one soft shadow');
        expect(b.showDragHandle, isNull, reason: '${t.key}: each sheet still says it');
      }
    });

    test('a menu: solid surface-1, 12 round with the border, 4 around its lines, under the button that opened it', () {
      for (final t in zkThemes) {
        final c = t.colors;
        final m = materialThemeOf(t).popupMenuTheme;
        expect(m.position, PopupMenuPosition.under, reason: '${t.key}: the site\'s opens under its button (Material\'s over it)');
        expect(m.color, c.surface1, reason: t.key);
        expect(m.surfaceTintColor, Colors.transparent, reason: t.key);
        expect(m.shape, isA<RoundedRectangleBorder>(), reason: t.key);
        final shape = m.shape! as RoundedRectangleBorder;
        expect(shape.borderRadius, BorderRadius.circular(12), reason: t.key);
        expect(shape.side.color, c.border, reason: t.key);
        expect(m.menuPadding, const EdgeInsets.all(4), reason: '${t.key}: p-1');
        // Material 3 draws a line in `labelTextStyle` alone
        final line = m.labelTextStyle?.resolve(<WidgetState>{});
        expect(line?.color, c.fg, reason: t.key);
        expect(line?.fontFamily, bodyFont, reason: t.key);
        expect(line?.fontSize, 14, reason: '${t.key}: text-sm');
        expect(line?.height, 20 / 14, reason: '${t.key}: on a line of 20');
        expect(line?.fontWeight, FontWeight.w400, reason: '${t.key}: the body\'s weight (Material\'s is medium)');
        expect(m.labelTextStyle?.resolve(<WidgetState>{WidgetState.disabled})?.color, c.fg.withValues(alpha: 0.5), reason: '${t.key}: opacity-50 when it cannot be chosen');
      }
    });

    test('the toast: a floating pill 16 round, the site\'s colours, its words in the same colour', () {
      for (final t in zkThemes) {
        final s = materialThemeOf(t).snackBarTheme;
        final want = siteToast(t);
        expect(s.behavior, SnackBarBehavior.floating, reason: t.key);
        expect(s.backgroundColor, want.fill, reason: t.key);
        expect(s.contentTextStyle?.color, want.ink, reason: t.key);
        expect(s.contentTextStyle?.fontFamily, bodyFont, reason: t.key);
        expect(s.contentTextStyle?.fontSize, 14, reason: t.key);
        expect(s.actionTextColor, want.ink, reason: '${t.key}: an action is the toast\'s own words, as the site\'s underlined one');
        expect(s.closeIconColor, want.ink, reason: '${t.key}: a close «×» in the toast\'s own ink');
        expect(s.shape, isA<RoundedRectangleBorder>(), reason: t.key);
        expect((s.shape! as RoundedRectangleBorder).borderRadius, BorderRadius.circular(16), reason: '${t.key}: rounded-2xl');
        expect(s.insetPadding?.horizontal, 32, reason: '${t.key}: 1rem from each side, as the site\'s px-4');
      }
    });

    test('every word in them keeps 4.5:1, and the dialog\'s ring 3:1 against the dialog, in all eight themes', () {
      for (final t in zkThemes) {
        final c = t.colors;
        expect(contrast(c.fg, c.surface1), greaterThanOrEqualTo(4.5), reason: '${t.key}: a title, a menu\'s line');
        expect(contrast(c.fgMuted, c.surface1), greaterThanOrEqualTo(4.5), reason: '${t.key}: a dialog\'s words');
        expect(contrast(c.accent, c.surface1), greaterThanOrEqualTo(4.5), reason: '${t.key}: a dialog\'s button in the accent');
        expect(contrast(c.danger, c.surface1), greaterThanOrEqualTo(4.5), reason: '${t.key}: «حذف» in the danger colour');
        expect(contrast(c.accentFg, c.accent), greaterThanOrEqualTo(4.5), reason: '${t.key}: a filled button of a dialog');
        expect(contrast(c.muted, c.surface1), greaterThanOrEqualTo(3), reason: '${t.key}: the ring that keeps the dialog\'s edge');
        final toastColours = siteToast(t);
        expect(contrast(toastColours.ink, toastColours.fill), greaterThanOrEqualTo(4.5), reason: '${t.key}: the toast');
      }
    });
  });

  group('drawn for real', () {
    Widget host(String theme, Widget Function(BuildContext context) page) {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      container.read(themeKeyProvider.notifier).follow(theme);
      return UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: materialThemeOf(themeOf(theme)),
          builder: (context, child) => Directionality(textDirection: TextDirection.rtl, child: child!),
          home: Scaffold(body: Center(child: Builder(builder: page))),
        ),
      );
    }

    void phone(WidgetTester tester, {double width = 392}) {
      tester.view.physicalSize = Size(width * 2, 850 * 2);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
    }

    // the card of the open menu that holds [word]: the one Material around it with the theme's border
    Material menuCard(WidgetTester tester, String word) {
      final cards = tester
          .widgetList<Material>(find.ancestor(of: find.text(word), matching: find.byType(Material)))
          .where((m) => m.shape is RoundedRectangleBorder && (m.shape! as RoundedRectangleBorder).side.style != BorderStyle.none);
      expect(cards, hasLength(1), reason: 'the menu\'s card has the border');
      return cards.single;
    }

    for (final theme in <String>['night', 'tg-day']) {
      testWidgets('[$theme] a dialog opens solid on surface-1 with the muted ring, over the scrim at 60%', (tester) async {
        final t = themeOf(theme);
        phone(tester);
        await tester.pumpWidget(host(
          theme,
          (context) => TextButton(
            key: const Key('open'),
            onPressed: () => showDialog<void>(
              context: context,
              builder: (_) => AlertDialog(title: const Text('t'), content: const Text('w'), actions: <Widget>[TextButton(onPressed: () {}, child: const Text('a'))]),
            ),
            child: const Text('o'),
          ),
        ));
        await tester.tap(find.byKey(const Key('open')));
        await tester.pumpAndSettle();
        final card = tester.widget<Material>(find.descendant(of: find.byType(AlertDialog), matching: find.byType(Material)).first);
        expect(card.color, t.colors.surface1);
        expect(card.shape, isA<RoundedRectangleBorder>());
        expect((card.shape! as RoundedRectangleBorder).side.color, t.colors.muted);
        expect((card.shape! as RoundedRectangleBorder).borderRadius, BorderRadius.circular(12));
        final barrier = tester.widgetList<ModalBarrier>(find.byType(ModalBarrier)).last;
        expect(barrier.color, t.colors.scrim.withValues(alpha: 0.6));
        // the whole width but 16 on each side, however short its words (Material's is as narrow as they are, down to 280)
        expect(tester.getRect(find.byWidget(card)).left, moreOrLessEquals(16, epsilon: 0.5));
        expect(tester.getRect(find.byWidget(card)).right, moreOrLessEquals(392 - 16, epsilon: 0.5));
        expect(tester.renderObject<RenderParagraph>(find.text('w')).text.style?.color, t.colors.fgMuted);
        expect(tester.renderObject<RenderParagraph>(find.text('t')).text.style?.wordSpacing, 16 * 0.18, reason: 'the title\'s words apart, as the site\'s');
      });

      testWidgets('[$theme] a bottom sheet opens solid on surface-1, 16 round on top with the muted ring, over the scrim at 60%, with its grip', (tester) async {
        final t = themeOf(theme);
        phone(tester);
        await tester.pumpWidget(host(
          theme,
          (context) => TextButton(
            key: const Key('open'),
            onPressed: () => showModalBottomSheet<void>(context: context, showDragHandle: true, builder: (_) => const SizedBox(width: double.infinity, height: 200, child: Text('w'))),
            child: const Text('o'),
          ),
        ));
        await tester.tap(find.byKey(const Key('open')));
        await tester.pumpAndSettle();
        final card = tester.widget<Material>(find.ancestor(of: find.text('w'), matching: find.byType(Material)).first);
        expect(card.color, t.colors.surface1);
        expect(card.surfaceTintColor, Colors.transparent);
        final shape = card.shape! as RoundedRectangleBorder;
        expect(shape.borderRadius, const BorderRadius.vertical(top: Radius.circular(16)));
        expect(shape.side.color, t.colors.muted);
        final barrier = tester.widgetList<ModalBarrier>(find.byType(ModalBarrier)).last;
        expect(barrier.color, t.colors.scrim.withValues(alpha: 0.6));
        final rect = tester.getRect(find.byWidget(card));
        expect(rect.left, 0, reason: 'the whole width');
        expect(rect.bottom, moreOrLessEquals(850, epsilon: 0.5), reason: 'pinned to the bottom');
        expect(card.clipBehavior, Clip.antiAlias);
        expect(card.elevation, 6);
        expect(card.shadowColor, t.colors.scrim);
        // the grip as drawn: the muted ink, not Material's own (the theme's colour reaching the handle)
        final grip = tester.widgetList<Container>(find.descendant(of: find.byType(BottomSheet), matching: find.byType(Container))).map((e) => e.decoration).whereType<BoxDecoration>().where((d) => d.color == t.colors.muted);
        expect(grip, isNotEmpty, reason: 'the drag handle is drawn in the muted ink');
      });

      testWidgets('[$theme] on a wide screen a dialog stops at the site\'s 448, in the middle', (tester) async {
        phone(tester, width: 1000);
        await tester.pumpWidget(host(
          theme,
          (context) => TextButton(
            key: const Key('open'),
            onPressed: () => showDialog<void>(context: context, builder: (_) => const AlertDialog(content: Text('w'))),
            child: const Text('o'),
          ),
        ));
        await tester.tap(find.byKey(const Key('open')));
        await tester.pumpAndSettle();
        final card = find.descendant(of: find.byType(AlertDialog), matching: find.byType(Material)).first;
        expect(tester.getSize(card).width, 448);
        expect(tester.getCenter(card).dx, moreOrLessEquals(500, epsilon: 0.5));
      });

      testWidgets('[$theme] a menu opens solid on surface-1, 12 round with the border, under its round button', (tester) async {
        final t = themeOf(theme);
        phone(tester);
        await tester.pumpWidget(host(
          theme,
          (context) => TextButton(
            key: const Key('open'),
            onPressed: () => showMenuAt<int>(context, <PopupMenuEntry<int>>[const PopupMenuItem<int>(value: 1, child: Text('m'))]),
            child: const Text('o'),
          ),
        ));
        await tester.tap(find.byKey(const Key('open')));
        await tester.pumpAndSettle();
        final menu = menuCard(tester, 'm');
        expect(menu.color, t.colors.surface1);
        expect((menu.shape! as RoundedRectangleBorder).side.color, t.colors.border);
        expect((menu.shape! as RoundedRectangleBorder).borderRadius, BorderRadius.circular(12));
        expect(tester.getRect(find.byWidget(menu)).top, greaterThanOrEqualTo(tester.getRect(find.byKey(const Key('open'))).bottom - 0.5),
            reason: 'under the button, never over it');
      });

      testWidgets('[$theme] a menu\'s line that deletes is in the danger colour, the others in the text colour', (tester) async {
        final t = themeOf(theme);
        phone(tester);
        await tester.pumpWidget(host(
          theme,
          (context) => PopupMenuButton<int>(
            key: const Key('open'),
            itemBuilder: (_) => <PopupMenuEntry<int>>[
              const PopupMenuItem<int>(value: 1, child: Text('m')),
              dangerMenuItem<int>(value: 2, label: 'd'),
            ],
          ),
        ));
        await tester.tap(find.byKey(const Key('open')));
        await tester.pumpAndSettle();
        expect(tester.renderObject<RenderParagraph>(find.text('d')).text.style?.color, t.colors.danger);
        expect(tester.renderObject<RenderParagraph>(find.text('m')).text.style?.color, t.colors.fg);
        // both drawn as the site's text-sm at the body's weight (Material 3 drew its own: 14 medium, spaced out, on a line of 20)
        for (final word in <String>['m', 'd']) {
          final style = tester.renderObject<RenderParagraph>(find.text(word)).text.style;
          expect(style?.fontFamily, bodyFont, reason: word);
          expect(style?.fontSize, 14, reason: word);
          expect(style?.height, 20 / 14, reason: word);
          expect(style?.fontWeight, FontWeight.w400, reason: word);
          expect(style?.letterSpacing ?? 0, 0, reason: word);
        }
      });

      testWidgets('[$theme] a menu button opens its menu under it, as the site\'s does', (tester) async {
        phone(tester);
        await tester.pumpWidget(host(
          theme,
          (context) => PopupMenuButton<int>(key: const Key('open'), itemBuilder: (_) => <PopupMenuEntry<int>>[const PopupMenuItem<int>(value: 1, child: Text('m'))]),
        ));
        await tester.tap(find.byKey(const Key('open')));
        await tester.pumpAndSettle();
        // under the dots themselves: Flutter starts it where the icon ends, inside the button's invisible padding (Material's covers the dots)
        final dots = tester.getRect(find.descendant(of: find.byKey(const Key('open')), matching: find.byType(Icon)));
        final menu = tester.getRect(find.byWidget(menuCard(tester, 'm')));
        expect(menu.top, greaterThanOrEqualTo(dots.bottom - 0.5), reason: 'under the button, never over it');
        expect(menu.top, lessThan(tester.getRect(find.byKey(const Key('open'))).bottom), reason: 'right under it');
      });

      testWidgets('[$theme] a toast floats as a pill in the site\'s colours, 16 from the sides', (tester) async {
        final t = themeOf(theme);
        final want = siteToast(t);
        phone(tester);
        await tester.pumpWidget(host(theme, (context) => TextButton(key: const Key('open'), onPressed: () => toast(context, 'x'), child: const Text('o'))));
        await tester.tap(find.byKey(const Key('open')));
        await tester.pumpAndSettle();
        final bar = tester.widget<SnackBar>(find.byType(SnackBar));
        expect(bar.behavior ?? Theme.of(tester.element(find.byType(SnackBar))).snackBarTheme.behavior, SnackBarBehavior.floating);
        final pill = tester.widget<Material>(find.descendant(of: find.byType(SnackBar), matching: find.byType(Material)).first);
        expect(pill.color, want.fill);
        expect((pill.shape! as RoundedRectangleBorder).borderRadius, BorderRadius.circular(16));
        expect(tester.renderObject<RenderParagraph>(find.text('x')).text.style?.color, want.ink);
        final screen = tester.view.physicalSize / tester.view.devicePixelRatio;
        final rect = tester.getRect(find.byWidget(pill));
        expect(rect.left, moreOrLessEquals(16, epsilon: 0.5));
        expect(rect.right, moreOrLessEquals(screen.width - 16, epsilon: 0.5));
        expect(rect.bottom, lessThan(screen.height), reason: 'it floats above the bottom, not along it');
      });

      testWidgets('[$theme] a toast\'s close «×» is drawn in the toast\'s own ink, 4.5:1 or more on its pill', (tester) async {
        final want = siteToast(themeOf(theme));
        phone(tester);
        await tester.pumpWidget(host(
          theme,
          (context) => TextButton(
            key: const Key('open'),
            onPressed: () => ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('x'), showCloseIcon: true)),
            child: const Text('o'),
          ),
        ));
        await tester.tap(find.byKey(const Key('open')));
        await tester.pumpAndSettle();
        final glyph = find.descendant(of: find.byIcon(Icons.close), matching: find.byType(RichText));
        final ink = tester.renderObject<RenderParagraph>(glyph).text.style?.color;
        expect(ink, want.ink);
        expect(contrast(ink!, want.fill), greaterThanOrEqualTo(4.5));
      });
    }
  });

  test('every picker of Material in the app keeps its own size: each one is opened with `builder: keepPickerSize`', () {
    // the site's 448 is for the app's own dialogs: a day's picker is 360 wide standing and 496 lying down, a range's the whole screen
    // (`test/task_screen_test.dart` and `test/filters_test.dart` measure two of them on their screens)
    final calls = <String>[];
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'))) {
      final s = f.readAsStringSync();
      for (final m in RegExp(r'\b(showDatePicker|showDateRangePicker|showTimePicker)\s*(<[^>]*>)?\(').allMatches(s)) {
        // the call's own words, to its closing bracket
        var depth = 0, i = m.end - 1;
        for (; i < s.length; i++) {
          if (s[i] == '(') depth++;
          if (s[i] == ')' && --depth == 0) break;
        }
        calls.add('${f.path}: ${s.substring(m.start, i + 1)}');
      }
    }
    expect(calls.length, greaterThanOrEqualTo(4), reason: 'a milestone\'s day, a task\'s due day, a task\'s later day and a list\'s days');
    for (final c in calls) {
      expect(c, contains('builder: keepPickerSize'), reason: c);
    }
  });
}
