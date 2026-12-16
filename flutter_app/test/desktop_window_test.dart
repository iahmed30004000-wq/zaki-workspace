import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zaki_workspace/src/desktop/title_bar.dart';
import 'package:zaki_workspace/src/desktop/window_controls.dart';
import 'package:zaki_workspace/src/desktop/window_state.dart';
import 'package:zaki_workspace/src/i18n/i18n.dart';

class _Controls implements WindowControls {
  final List<String> log = <String>[];
  @override
  final ValueNotifier<bool> maximized = ValueNotifier<bool>(false);
  @override
  Future<void> minimize() async => log.add('min');
  @override
  Future<void> toggleMaximize() async {
    log.add('toggle');
    maximized.value = !maximized.value;
  }

  @override
  Future<void> close() async => log.add('close');
  @override
  Future<void> startDrag() async => log.add('drag');
}

Finder iconLabelled(String label) => find.byWidgetPredicate((w) => w is Icon && w.semanticLabel == label);

void main() {
  group('the place the window is remembered in', () {
    test('a saved window reads back as written; anything that is not a window is nothing', () {
      const w = SavedWindow(x: 120, y: 80, width: 1100, height: 720, maximized: true);
      final back = SavedWindow.fromJson(w.toJson())!;
      expect((back.x, back.y, back.width, back.height, back.maximized), (120, 80, 1100, 720, true));
      expect(SavedWindow.fromJson(null), isNull);
      expect(SavedWindow.fromJson(<String, Object?>{'x': 'a', 'y': 1, 'w': 500, 'h': 500}), isNull);
      expect(SavedWindow.fromJson(<String, Object?>{'x': 0, 'y': 0, 'w': 0, 'h': 500}), isNull, reason: 'a window of no width');
      expect(SavedWindow.fromJson(<String, Object?>{'x': 0, 'y': 0, 'w': 99999, 'h': 500}), isNull);
    });

    final screen = const Rect.fromLTWH(0, 0, 1920, 1040);
    final second = const Rect.fromLTWH(1920, 0, 1280, 1000);

    test('a window that fits where it was stays exactly there', () {
      expect(fitToDisplays(const Rect.fromLTWH(200, 100, 1100, 720), <Rect>[screen]), const Rect.fromLTWH(200, 100, 1100, 720));
    });

    test('a window half off the screen is brought wholly in; one bigger than the screen is made to fit it', () {
      expect(fitToDisplays(const Rect.fromLTWH(1500, 600, 800, 700), <Rect>[screen]), const Rect.fromLTWH(1120, 340, 800, 700));
      expect(fitToDisplays(const Rect.fromLTWH(-300, -50, 2500, 1500), <Rect>[screen]), screen);
    });

    test('the second screen is unplugged: the window that lived there goes back to the default place (null), never off the screen', () {
      expect(fitToDisplays(const Rect.fromLTWH(2200, 100, 900, 700), <Rect>[screen]), isNull);
      expect(fitToDisplays(const Rect.fromLTWH(2200, 100, 900, 700), <Rect>[screen, second]), const Rect.fromLTWH(2200, 100, 900, 700));
      expect(fitToDisplays(const Rect.fromLTWH(0, 0, 900, 700), const <Rect>[]), isNull);
    });

    test('the file: written and read; a damaged file is nothing; a missing folder is made', () async {
      final dir = Directory.systemTemp.createTempSync('zk-win-');
      addTearDown(() => dir.deleteSync(recursive: true));
      final store = WindowStateStore(Directory('${dir.path}/deeper'));
      expect(await store.read(), isNull);
      await store.write(const SavedWindow(x: 10, y: 20, width: 900, height: 700));
      expect((await store.read())!.width, 900);
      File('${dir.path}/deeper/window.json').writeAsStringSync('{"x": 1,');
      expect(await store.read(), isNull);
    });
  });

  group('the title bar of the Windows program', () {
    Future<_Controls> open(WidgetTester tester) async {
      final c = _Controls();
      await tester.pumpWidget(ProviderScope(
        overrides: [windowControlsProvider.overrideWithValue(c)],
        child: MaterialApp(home: Directionality(textDirection: TextDirection.rtl, child: const Scaffold(body: Column(children: <Widget>[DesktopTitleBar()])))),
      ));
      await tester.pump();
      return c;
    }

    testWidgets('three buttons by Windows\' own custom — minimise, maximise, close — with the program\'s name at the start; the bar is 32 high', (tester) async {
      await open(tester);
      expect(tester.getSize(find.byType(DesktopTitleBar)).height, titleBarHeight);
      expect(find.text(tr('appshell.name')), findsOneWidget);
      final min = tester.getCenter(find.byKey(const Key('win-min'))).dx;
      final max = tester.getCenter(find.byKey(const Key('win-max'))).dx;
      final close = tester.getCenter(find.byKey(const Key('win-close'))).dx;
      expect(min < max && max < close, isTrue, reason: 'left to right, whatever the language\'s direction; close is the last');
      expect(tester.getTopRight(find.byKey(const Key('win-close'))).dx, 800, reason: 'the buttons touch the right edge');
    });

    testWidgets('each button asks the window; the middle one reads «تكبير» then «استعادة»; a double click on the bar maximises', (tester) async {
      final c = await open(tester);
      await tester.tap(find.byKey(const Key('win-min')));
      await tester.tap(find.byKey(const Key('win-close')));
      expect(c.log, <String>['min', 'close']);
      c.log.clear();
      expect(iconLabelled(tr('desktop.win.maximize')), findsOneWidget);
      await tester.tap(find.byKey(const Key('win-max')));
      await tester.pump();
      expect(c.log, <String>['toggle']);
      expect(iconLabelled(tr('desktop.win.restore')), findsOneWidget);
      c.log.clear();
      await tester.tap(find.byKey(const Key('title-drag')));
      await tester.pump(const Duration(milliseconds: 60));
      await tester.tap(find.byKey(const Key('title-drag')));
      await tester.pump(const Duration(milliseconds: 400));
      expect(c.log, <String>['toggle']);
      expect(iconLabelled(tr('desktop.win.maximize')), findsOneWidget);
    });

    testWidgets('a press that moves on the bar drags the window (the system moves it and snaps it to an edge)', (tester) async {
      final c = await open(tester);
      await tester.drag(find.byKey(const Key('title-drag')), const Offset(60, 20));
      expect(c.log, contains('drag'));
      await tester.pump(const Duration(seconds: 1));
    });
  });
}
