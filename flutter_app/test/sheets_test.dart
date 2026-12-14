import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zaki_workspace/src/theme/palettes.g.dart';
import 'package:zaki_workspace/src/theme/sheets.dart';
import 'package:zaki_workspace/src/theme/zk_theme.dart';

/// Step 7k: the site's sheet on a phone is at most 85% of the screen high, and from 768 wide it is a 448 panel from the end edge, the whole height
/// (`src/components/ui/sheet.tsx`). Every sheet of the app opens through `showZkSheet`.
void main() {
  Widget host({String theme = 'night', bool scroll = false, double height = 3000, bool selfPadding = false, void Function(String? v)? done}) {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    container.read(themeKeyProvider.notifier).follow(theme);
    return UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: materialThemeOf(themeOf(theme)),
        builder: (context, child) => Directionality(textDirection: TextDirection.rtl, child: child!),
        home: Scaffold(
          body: Center(
            child: Builder(
              builder: (context) => TextButton(
                key: const Key('open'),
                onPressed: () async {
                  final v = await showZkSheet<String>(
                    context: context,
                    isScrollControlled: scroll,
                    showDragHandle: true,
                    builder: (ctx) {
                      final body = SizedBox(key: const Key('probe'), width: double.infinity, height: height, child: TextButton(key: const Key('give'), onPressed: () => Navigator.of(ctx).pop('x'), child: const Text('w')));
                      // a sheet with a field pads itself by the keyboard, as the new chat, the forward sheet and the quick add do
                      return selfPadding ? Padding(padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom), child: body) : body;
                    },
                  );
                  done?.call(v);
                },
                child: const Text('o'),
              ),
            ),
          ),
        ),
      ),
    );
  }

  void screen(WidgetTester tester, double w, double h) {
    tester.view.physicalSize = Size(w * 2, h * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
  }

  testWidgets('a tall scroll-controlled sheet on a phone is exactly 85% of the screen high, the page showing above it, and as wide as the phone', (tester) async {
    screen(tester, 392, 800);
    await tester.pumpWidget(host(scroll: true));
    await tester.tap(find.byKey(const Key('open')));
    await tester.pumpAndSettle();
    final r = tester.getRect(find.byType(BottomSheet));
    expect(r.height, moreOrLessEquals(800 * 0.85, epsilon: 0.5));
    expect(r.bottom, moreOrLessEquals(800, epsilon: 0.5));
    expect(r.width, 392, reason: 'the whole width on a phone');
  });

  testWidgets('a sheet that is not scroll controlled stays at Material\'s own 9/16, under the cap', (tester) async {
    screen(tester, 392, 800);
    await tester.pumpWidget(host());
    await tester.tap(find.byKey(const Key('open')));
    await tester.pumpAndSettle();
    expect(tester.getRect(find.byType(BottomSheet)).height, lessThanOrEqualTo(800 * 9 / 16 + 0.5));
  });

  testWidgets('with the keyboard up, the sheet that pads itself by it keeps its 85% above the keyboard (the cap goes up with the keyboard)', (tester) async {
    screen(tester, 392, 800);
    await tester.pumpWidget(host(scroll: true, selfPadding: true));
    await tester.tap(find.byKey(const Key('open')));
    await tester.pumpAndSettle();
    tester.view.viewInsets = const FakeViewPadding(bottom: 200); // 100 points
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(tester.getRect(find.byKey(const Key('probe'))).height, moreOrLessEquals(800 * 0.85 - kMinInteractiveDimension, epsilon: 0.5), reason: 'what the person sees above the keyboard: the 85% less the grip');
    expect(tester.getRect(find.byKey(const Key('probe'))).bottom, moreOrLessEquals(800 - 100, epsilon: 0.5), reason: 'it stands on the keyboard');
  });

  testWidgets('a short sheet is as high as its words (the cap is a ceiling, not a height)', (tester) async {
    screen(tester, 392, 800);
    await tester.pumpWidget(host(height: 120));
    await tester.tap(find.byKey(const Key('open')));
    await tester.pumpAndSettle();
    expect(tester.getRect(find.byType(BottomSheet)).height, lessThan(300));
  });

  for (final theme in <String>['night', 'tg-day']) {
    testWidgets('[$theme] from 768 wide it is a panel of 448 from the end edge (the left in Arabic), the whole height, solid on surface-1', (tester) async {
      screen(tester, 1000, 700);
      await tester.pumpWidget(host(theme: theme));
      await tester.tap(find.byKey(const Key('open')));
      await tester.pumpAndSettle();
      expect(find.byType(BottomSheet), findsNothing, reason: 'not a bottom sheet any more');
      final panel = tester.getRect(find.ancestor(of: find.byKey(const Key('give')), matching: find.byType(Material)).first);
      expect(panel.width, sheetPanelWidth);
      expect(panel.left, 0, reason: 'the end of the line in Arabic');
      expect(panel.top, 0);
      expect(panel.height, 700);
      final m = tester.widget<Material>(find.ancestor(of: find.byKey(const Key('give')), matching: find.byType(Material)).first);
      final t = themeOf(theme).colors;
      expect(m.color, t.surface1);
      final shape = m.shape! as RoundedRectangleBorder;
      expect(shape.side.color, t.muted);
      expect(shape.borderRadius, const BorderRadiusDirectional.horizontal(start: Radius.circular(16)));
      final barrier = tester.widgetList<ModalBarrier>(find.byType(ModalBarrier)).last;
      expect(barrier.color, t.scrim.withValues(alpha: 0.6));
    });
  }

  testWidgets('the panel hands back what it pops with, and a tap on the page closes it with null', (tester) async {
    screen(tester, 1000, 700);
    final got = <String?>[];
    await tester.pumpWidget(host(done: got.add));
    await tester.tap(find.byKey(const Key('open')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('give')));
    await tester.pumpAndSettle();
    expect(got, <String?>['x']);
    expect(find.byKey(const Key('give')), findsNothing);
    await tester.tap(find.byKey(const Key('open')));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(900, 300));
    await tester.pumpAndSettle();
    expect(got, <String?>['x', null]);
  });

  testWidgets('a phone lying down (850 wide) gets the panel too; a sheet that pads itself by the keyboard stands on it once, not twice', (tester) async {
    screen(tester, 850, 392);
    await tester.pumpWidget(host(selfPadding: true));
    await tester.tap(find.byKey(const Key('open')));
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsNothing);
    tester.view.viewInsets = const FakeViewPadding(bottom: 300); // 150 points
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(tester.getRect(find.byKey(const Key('probe'))).bottom, moreOrLessEquals(392 - 150, epsilon: 0.5), reason: 'on the keyboard, lifted once');
  });

  test('no screen of the app opens a bottom sheet on its own: every sheet goes through showZkSheet', () {
    final offenders = <String>[
      for (final f in Directory('lib').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart') && !f.path.endsWith('theme/sheets.dart')))
        if (f.readAsStringSync().contains('showModalBottomSheet')) f.path,
    ];
    expect(offenders, isEmpty, reason: 'a sheet opened with Material\'s own call would draw at any height and never as a side panel');
  });
}
