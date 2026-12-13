import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Scrolls a lazy list to its real end: the end a long jump lands on is an estimate until the last
/// children are laid out, so it jumps again until the end stops moving.
Future<void> scrollToEnd(WidgetTester tester, Finder list) async {
  final position = tester.state<ScrollableState>(find.descendant(of: list, matching: find.byType(Scrollable)).first).position;
  var jumps = 0;
  do {
    position.jumpTo(position.maxScrollExtent);
    await tester.pumpAndSettle();
  } while (position.pixels < position.maxScrollExtent && ++jumps < 10);
}
