import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zaki_workspace/src/app.dart';

void main() {
  desktopFrameTests();
  testWidgets('the app drags its lists with the mouse and the trackpad as well as the finger (the Windows app is the phone\'s app)', (tester) async {
    const b = ZakiScrollBehavior();
    expect(b.dragDevices, containsAll(<PointerDeviceKind>[PointerDeviceKind.touch, PointerDeviceKind.mouse, PointerDeviceKind.trackpad]));

    // and a list really moves under a dragging mouse
    final c = ScrollController();
    await tester.pumpWidget(MaterialApp(
      scrollBehavior: b,
      home: ListView(controller: c, children: <Widget>[for (var i = 0; i < 40; i++) SizedBox(height: 80, child: Text('r$i'))]),
    ));
    final mouse = await tester.startGesture(tester.getCenter(find.byType(ListView)), kind: PointerDeviceKind.mouse);
    await mouse.moveBy(const Offset(0, -300));
    await mouse.up();
    await tester.pump();
    expect(c.offset, greaterThan(0));
  });
}

void desktopFrameTests() {
  testWidgets('the Windows window keeps the phone\'s width, in the middle, and tells the screens so; a phone-sized window is left alone', (tester) async {
    double? seen;
    Widget probe() => Builder(builder: (context) {
          seen = MediaQuery.sizeOf(context).width;
          return SizedBox(width: seen);
        });

    tester.view.physicalSize = const Size(1600, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: DesktopFrame(ground: const Color(0xFF000000), child: probe())));
    expect(seen, desktopFrameWidth);
    expect(tester.getSize(find.byType(SizedBox).last).width, desktopFrameWidth);
    expect(tester.getCenter(find.byType(SizedBox).last).dx, 800);

    tester.view.physicalSize = const Size(430, 900);
    await tester.pumpWidget(MaterialApp(home: DesktopFrame(ground: const Color(0xFF000000), child: probe())));
    expect(seen, 430);
  });
}
