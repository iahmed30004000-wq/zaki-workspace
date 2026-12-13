import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// The phone every screenshot is taken on: a common Android size in logical pixels, drawn at twice the density, with a status bar on top and the gesture
/// bar at the bottom (so SafeArea and the insets behave as on a real phone).
const Size phoneSize = Size(392, 850);
const double phoneDensity = 2;
const double statusBar = 28;
const double gestureBar = 16;

/// A screenshot test: the phone's size and insets, and the shadows drawn as on a phone (the test binding switches them off; a picture without them is
/// not the app the owner sees). The switch is put back inside the test, before the binding checks it.
void screenTest(String description, Future<void> Function(WidgetTester tester) body) {
  testWidgets(description, (tester) async {
    asPhone(tester);
    debugDisableShadows = false;
    try {
      await body(tester);
    } finally {
      debugDisableShadows = true;
    }
  });
}

void asPhone(WidgetTester tester, {Size size = phoneSize}) {
  tester.view.physicalSize = Size(size.width * phoneDensity, size.height * phoneDensity);
  tester.view.devicePixelRatio = phoneDensity;
  tester.view.padding = const FakeViewPadding(top: statusBar * phoneDensity, bottom: gestureBar * phoneDensity);
  tester.view.viewPadding = const FakeViewPadding(top: statusBar * phoneDensity, bottom: gestureBar * phoneDensity);
  addTearDown(tester.view.reset);
}

/// One picture of what is on the screen now: `goldens/<name>.png` beside the test (`flutter test --update-goldens` writes them).
Future<void> shot(WidgetTester tester, String name, {Finder? of}) async {
  await expectLater(of ?? find.byType(WidgetsApp).first, matchesGoldenFile('goldens/$name.png'));
}

/// The pictures of the app's own assets on screen (the door's logo) are decoded off the test's clock: decode every one before a picture is taken, or
/// the picture has a hole where the logo is. A picture from the network is left alone (a test has none).
Future<void> settleAssetImages(WidgetTester tester) async {
  final elements = find.byType(Image).evaluate().where((e) => (e.widget as Image).image is AssetBundleImageProvider).toList();
  if (elements.isEmpty) return;
  await tester.runAsync(() async {
    for (final e in elements) {
      await precacheImage((e.widget as Image).image, e);
    }
  });
  await tester.pump();
}
