import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// A back button points where the Kotlin app's does (`AutoMirrored.Filled.ArrowBack`): the back arrow, which the app's right-to-left draws «→».
void expectBackArrow(WidgetTester tester, String key) {
  final button = find.byKey(Key(key));
  final icon = tester.widget<Icon>(find.descendant(of: button, matching: find.byType(Icon)));
  expect(icon.icon, Icons.arrow_back_rounded, reason: '$key: the back arrow, not «forward»');
  expect(icon.icon!.matchTextDirection, isTrue, reason: '$key: it turns with the reading direction');
  expect(Directionality.of(tester.element(button)), TextDirection.rtl, reason: '$key: so it is drawn «→»');
}
