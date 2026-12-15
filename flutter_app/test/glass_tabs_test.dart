import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zaki_workspace/src/theme/glass.dart';
import 'package:zaki_workspace/src/theme/glass_tabs.dart';
import 'package:zaki_workspace/src/theme/palettes.g.dart' show themeOf;
import 'package:zaki_workspace/src/theme/zk_theme.dart';

/// The tabs of «شكل تيليجرام» in glass: the folder strip of the chat list and the floating bar of the shell.
void main() {
  Widget host(Widget w, {String theme = 'night', bool still = false, TextDirection dir = TextDirection.rtl, bool bottom = false}) {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    container.read(themeKeyProvider.notifier).follow(theme);
    return UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: still),
          child: Directionality(textDirection: dir, child: child!),
        ),
        home: bottom ? Scaffold(extendBody: true, body: const SizedBox.expand(), bottomNavigationBar: w) : Scaffold(body: Center(child: w)),
      ),
    );
  }

  List<BarPlace> places({int badge = 0}) => <BarPlace>[
        (key: const Key('p0'), label: 'a', icon: Icons.chat_bubble_outline_rounded, selectedIcon: Icons.chat_bubble_rounded, badge: badge),
        (key: const Key('p1'), label: 'b', icon: Icons.wb_sunny_outlined, selectedIcon: Icons.wb_sunny_rounded, badge: 0),
        (key: const Key('p2'), label: 'c', icon: Icons.task_alt_rounded, selectedIcon: Icons.task_alt_rounded, badge: 0),
        (key: const Key('p3'), label: 'd', icon: Icons.menu_rounded, selectedIcon: Icons.menu_rounded, badge: 0),
      ];

  void size(WidgetTester tester, Size s) {
    tester.view.physicalSize = s * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
  }

  group('the folder strip', () {
    testWidgets('ONE pill of glass at the start of the line — the right in Arabic — its tabs 40 high, in the reading direction', (tester) async {
      size(tester, const Size(400, 300));
      await tester.pumpWidget(host(SizedBox(
        width: 400,
        child: GlassTabStrip(children: <Widget>[
          GlassTab(key: const Key('t0'), label: 'all', selected: true, onTap: () {}),
          GlassTab(key: const Key('t1'), label: 'unread', selected: false, onTap: () {}, count: 3),
        ]),
      )));
      expect(find.byType(Glass), findsOneWidget);
      final pill = tester.getRect(find.byType(Glass));
      expect(pill.right, closeTo(400, 0.5), reason: 'the start of a right-to-left line');
      expect(tester.getSize(find.byKey(const Key('t0'))).height, TabSpec.stripTab);
      expect(tester.getRect(find.byKey(const Key('t0'))).center.dx, greaterThan(tester.getRect(find.byKey(const Key('t1'))).center.dx));
      expect(pill.height, TabSpec.stripTab + 2 * TabSpec.stripPadding);
      expect(find.text('3'), findsOneWidget, reason: 'a folder says how many wait in it');
    });

    testWidgets('more folders than the line holds: the pill fills the line and they scroll sideways', (tester) async {
      size(tester, const Size(360, 300));
      await tester.pumpWidget(host(SizedBox(
        width: 360,
        child: GlassTabStrip(children: <Widget>[for (var i = 0; i < 9; i++) GlassTab(key: Key('t$i'), label: 'folder $i', selected: i == 0, onTap: () {})]),
      )));
      expect(tester.getSize(find.byType(Glass)).width, closeTo(360, 0.5));
      expect(tester.getRect(find.byKey(const Key('t8'))).right, lessThan(0), reason: 'the last folder waits off the line');
      await tester.drag(find.byType(GlassTabStrip), const Offset(3000, 0));
      await tester.pumpAndSettle();
      expect(tester.getRect(find.byKey(const Key('t8'))).left, greaterThanOrEqualTo(0), reason: 'a sideways drag brings it');
    });

    testWidgets('a tap chooses: the callback runs', (tester) async {
      var taps = 0;
      await tester.pumpWidget(host(GlassTabStrip(children: <Widget>[GlassTab(key: const Key('t0'), label: 'x', selected: false, onTap: () => taps++)])));
      await tester.tap(find.byKey(const Key('t0')));
      expect(taps, 1);
    });
  });

  group('the bottom bar', () {
    testWidgets('a phone: flat, the width of the screen, on the bottom edge, four places of 56 side by side in the reading direction, a hairline over it', (tester) async {
      size(tester, const Size(400, 800));
      await tester.pumpWidget(host(GlassTabBar(places: places(), index: 0, onPick: (_) {}), bottom: true));
      expect(find.byType(Glass), findsNothing, reason: 'the site\'s bar is a flat strip, not glass');
      final bar = tester.getRect(find.byType(GlassTabBar));
      expect(bar.left, 0);
      expect(bar.right, 400);
      expect(bar.bottom, 800);
      expect(bar.height, GlassTabBar.height);
      expect(GlassTabBar.height, TabSpec.barTab + TabSpec.barBorder);
      for (final k in <String>['p0', 'p1', 'p2', 'p3']) {
        expect(tester.getSize(find.byKey(Key(k))).height, TabSpec.barTab, reason: k);
        expect(tester.getSize(find.byKey(Key(k))).width, closeTo(100, 0.5), reason: '$k: equal cells');
      }
      expect(tester.getRect(find.byKey(const Key('p0'))).center.dx, greaterThan(tester.getRect(find.byKey(const Key('p3'))).center.dx), reason: 'the first place is the right one in Arabic');
    });

    testWidgets('six places fit a phone 360 wide, each 60', (tester) async {
      size(tester, const Size(360, 800));
      final six = <BarPlace>[for (var i = 0; i < 6; i++) (key: Key('s$i'), label: 'place $i', icon: Icons.home_outlined, selectedIcon: Icons.home_outlined, badge: 0)];
      await tester.pumpWidget(host(GlassTabBar(places: six, index: 0, onPick: (_) {}), bottom: true));
      for (var i = 0; i < 6; i++) {
        expect(tester.getSize(find.byKey(Key('s$i'))).width, closeTo(60, 0.5));
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets('six long names at 360 wide and letters 1.5 times bigger: every name whole, none cut, the bar still 57 high', (tester) async {
      size(tester, const Size(360, 800));
      tester.platformDispatcher.textScaleFactorTestValue = 1.5;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final six = <BarPlace>[for (var i = 0; i < 6; i++) (key: Key('s$i'), label: 'نتفرّج سوا $i', icon: Icons.home_outlined, selectedIcon: Icons.home_outlined, badge: 0)];
      await tester.pumpWidget(host(GlassTabBar(places: six, index: 0, onPick: (_) {}), bottom: true));
      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.byType(GlassTabBar)).height, GlassTabBar.height);
      for (var i = 0; i < 6; i++) {
        final cell = tester.getRect(find.byKey(Key('s$i')));
        final name = tester.getRect(find.descendant(of: find.byKey(Key('s$i')), matching: find.byType(Text)));
        expect(name.left, greaterThanOrEqualTo(cell.left - 0.5), reason: 's$i name inside its cell');
        expect(name.right, lessThanOrEqualTo(cell.right + 0.5), reason: 's$i name inside its cell');
      }
    });

    testWidgets('a tablet: still the whole width', (tester) async {
      size(tester, const Size(1000, 700));
      await tester.pumpWidget(host(GlassTabBar(places: places(), index: 0, onPick: (_) {}), bottom: true));
      expect(tester.getSize(find.byType(GlassTabBar)).width, 1000);
    });

    testWidgets('a place says its name, that it is chosen and how many wait; a tap picks it', (tester) async {
      size(tester, const Size(400, 800));
      final picked = <int>[];
      await tester.pumpWidget(host(GlassTabBar(places: places(badge: 4), index: 0, onPick: picked.add), bottom: true));
      expect(tester.getSemantics(find.byKey(const Key('p0'))), matchesSemantics(label: 'a', value: '4', isButton: true, isSelected: true, hasSelectedState: true, hasTapAction: true));
      expect(tester.getSemantics(find.byKey(const Key('p2'))), matchesSemantics(label: 'c', isButton: true, hasSelectedState: true, hasTapAction: true));
      await tester.tap(find.byKey(const Key('p2')));
      expect(picked, <int>[2]);
    });

    testWidgets('the icon sits in a 48×28 pill — filled with the accent at 15% when chosen — the same icon either way; the count on the pill\'s top end corner', (tester) async {
      size(tester, const Size(400, 800));
      await tester.pumpWidget(host(GlassTabBar(places: places(badge: 4), index: 0, onPick: (_) {}), bottom: true));
      final pill = find.descendant(of: find.byKey(const Key('p0')), matching: find.byType(Ink));
      expect(tester.getSize(pill), const Size(TabSpec.barPillWidth, TabSpec.barPillHeight));
      final icon = tester.getRect(find.byIcon(Icons.chat_bubble_rounded));
      expect(icon.size, const Size(TabSpec.barIcon, TabSpec.barIcon));
      final badge = tester.getRect(find.byType(CountBadge));
      expect(badge.center.dx, lessThan(icon.center.dx), reason: 'the left, the end of a right-to-left line');
      expect(badge.top, closeTo(tester.getRect(pill).top, 0.5), reason: 'the site\'s top-0');
      // 4 under the pill, the name; and the cell is the 56 the content is padded by
      expect(tester.getRect(find.text('a')).top, greaterThanOrEqualTo(tester.getRect(pill).bottom + TabSpec.barGap - 0.5));
    });

    testWidgets('the chosen place: the accent on its icon, its name in the text colour semibold; the others quiet', (tester) async {
      size(tester, const Size(400, 800));
      await tester.pumpWidget(host(GlassTabBar(places: places(), index: 1, onPick: (_) {}), bottom: true));
      final c = themeOf('night').colors;
      final chosen = selectionOn(c, c.surface1);
      Icon iconOf(String key) => tester.widget<Icon>(find.descendant(of: find.byKey(Key(key)), matching: find.byType(Icon)));
      Text nameOf(String key, String text) => tester.widget<Text>(find.descendant(of: find.byKey(Key(key)), matching: find.text(text)));
      expect(iconOf('p1').color, chosen.ink);
      expect(nameOf('p1', 'b').style!.color, c.fg);
      expect(nameOf('p1', 'b').style!.fontWeight, FontWeight.w600);
      expect(iconOf('p0').color, c.fgMuted);
      expect(nameOf('p0', 'a').style!.color, c.fgMuted);
      expect((tester.widget<Ink>(find.descendant(of: find.byKey(const Key('p1')), matching: find.byType(Ink))).decoration as ShapeDecoration).color, chosen.fill);
      expect((tester.widget<Ink>(find.descendant(of: find.byKey(const Key('p0')), matching: find.byType(Ink))).decoration as ShapeDecoration).color, isNull);
    });

    testWidgets('every theme draws it: surface-1 with the hairline, the count and the words', (tester) async {
      size(tester, const Size(400, 800));
      for (final theme in <String>['night', 'day', 'islamic-epic', 'neon-coast', 'sky', 'blue-night', 'tg-night', 'tg-day']) {
        await tester.pumpWidget(host(GlassTabBar(places: places(badge: 12), index: 1, onPick: (_) {}), theme: theme, bottom: true));
        final c = themeOf(theme).colors;
        final box = tester.widget<DecoratedBox>(find.descendant(of: find.byType(GlassTabBar), matching: find.byType(DecoratedBox)).first).decoration as BoxDecoration;
        expect(box.color, c.surface1, reason: theme);
        expect((box.border! as Border).top.color, c.border, reason: theme);
        expect(find.text('9+'), findsOneWidget, reason: theme);
        expect(tester.takeException(), isNull, reason: theme);
      }
    });
  });
}
