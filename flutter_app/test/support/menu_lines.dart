import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zaki_workspace/src/theme/palettes.g.dart' show defaultThemeKey, themeOf;

/// The colour the words of the open menu's line [key] are drawn in.
Color? menuLineInk(WidgetTester tester, String key) =>
    tester.renderObject<RenderParagraph>(find.descendant(of: find.byKey(Key(key)), matching: find.byType(RichText)).first).text.style?.color;

/// Step 7g: a menu's line that deletes is drawn in the danger colour of the app's theme, as the site's `tone="danger"` (`dropdown-menu.tsx`).
void expectDangerLine(WidgetTester tester, String key) =>
    expect(menuLineInk(tester, key), themeOf(defaultThemeKey).colors.danger, reason: '«$key» deletes: the danger colour, as the site\'s');
