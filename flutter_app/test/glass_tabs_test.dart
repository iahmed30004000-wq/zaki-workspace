import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zaki_workspace/src/theme/glass.dart';
import 'package:zaki_workspace/src/theme/glass_tabs.dart';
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

  group('the floating bar', () {
    testWidgets('a phone: 12 from the sides, 8 above the bottom, four places of 48 in the reading direction', (tester) async {
      size(tester, const Size(400, 800));
      await tester.pumpWidget(host(GlassTabBar(places: places(), index: 0, onPick: (_) {}), bottom: true));
      final pill = tester.getRect(find.byType(Glass));
      expect(pill.left, closeTo(TabSpec.barSide, 0.5));
      expect(pill.right, closeTo(400 - TabSpec.barSide, 0.5));
      expect(pill.bottom, closeTo(800 - TabSpec.barBottom, 0.5));
      expect(pill.height, TabSpec.barTab + 2 * TabSpec.barPadding);
      expect(tester.getSize(find.byType(GlassTabBar)).height, GlassTabBar.height);
      for (final k in <String>['p0', 'p1', 'p2', 'p3']) {
        expect(tester.getSize(find.byKey(Key(k))).height, TabSpec.barTab, reason: k);
      }
      expect(tester.getRect(find.byKey(const Key('p0'))).center.dx, greaterThan(tester.getRect(find.byKey(const Key('p3'))).center.dx), reason: 'the first place is the right one in Arabic');
    });

    testWidgets('a tablet: never wider than 448, in the middle', (tester) async {
      size(tester, const Size(1000, 700));
      await tester.pumpWidget(host(GlassTabBar(places: places(), index: 0, onPick: (_) {}), bottom: true));
      final pill = tester.getRect(find.byType(Glass));
      expect(pill.width, closeTo(TabSpec.barMaxWidth, 0.5));
      expect(pill.center.dx, closeTo(500, 0.5));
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

    testWidgets('the chosen place shows its filled icon; its count stands on the icon\'s top end corner — the left in Arabic', (tester) async {
      size(tester, const Size(400, 800));
      await tester.pumpWidget(host(GlassTabBar(places: places(badge: 4), index: 0, onPick: (_) {}), bottom: true));
      expect(find.byIcon(Icons.chat_bubble_rounded), findsOneWidget);
      expect(find.byIcon(Icons.chat_bubble_outline_rounded), findsNothing);
      expect(find.byIcon(Icons.wb_sunny_outlined), findsOneWidget);
      final icon = tester.getRect(find.byIcon(Icons.chat_bubble_rounded));
      final badge = tester.getRect(find.byType(CountBadge));
      expect(badge.center.dx, lessThan(icon.center.dx));
      expect(badge.center.dy, lessThan(icon.center.dy));
    });

    testWidgets('a press shrinks the place to 0.95 and lets go; under reduced motion nothing moves', (tester) async {
      size(tester, const Size(400, 800));
      double scale() => tester.widget<AnimatedScale>(find.descendant(of: find.byKey(const Key('p1')), matching: find.byType(AnimatedScale))).scale;
      await tester.pumpWidget(host(GlassTabBar(places: places(), index: 0, onPick: (_) {}), bottom: true));
      final press = await tester.startGesture(tester.getCenter(find.byKey(const Key('p1'))));
      await tester.pump(const Duration(milliseconds: 200));
      expect(scale(), TabSpec.pressScale);
      await press.up();
      await tester.pumpAndSettle();
      expect(scale(), 1);

      await tester.pumpWidget(host(GlassTabBar(places: places(), index: 0, onPick: (_) {}), bottom: true, still: true));
      final still = await tester.startGesture(tester.getCenter(find.byKey(const Key('p1'))));
      await tester.pump(const Duration(milliseconds: 200));
      expect(scale(), 1);
      await still.up();
      await tester.pumpAndSettle();
    });

    testWidgets('every theme draws it: the glass, the chosen capsule and the words', (tester) async {
      size(tester, const Size(400, 800));
      for (final theme in <String>['night', 'day', 'islamic-epic', 'neon-coast', 'sky', 'blue-night', 'tg-night', 'tg-day']) {
        await tester.pumpWidget(host(GlassTabBar(places: places(badge: 12), index: 1, onPick: (_) {}), theme: theme, bottom: true));
        expect(find.byType(Glass), findsOneWidget, reason: theme);
        expect(find.text('9+'), findsOneWidget, reason: theme);
        expect(tester.takeException(), isNull, reason: theme);
      }
    });
  });
}
