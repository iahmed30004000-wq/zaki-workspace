import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zaki_workspace/src/account/ui/account_screen.dart' show AccountInitial;
import 'package:zaki_workspace/src/home/home_screen.dart' show MoreLook;
import 'package:zaki_workspace/src/theme/glass.dart';
import 'package:zaki_workspace/src/theme/palettes.g.dart';
import 'package:zaki_workspace/src/work/ui/work_widgets.dart' show WarnFixNote;

/// Step 7d: what «المزيد», the library, the notifications and the account draw keeps its contrast in all eight themes — 4.5:1 for words, 3:1 for a sign.
void main() {
  double lum(Color x) => luminanceOf(x.r, x.g, x.b);
  double contrast(Color a, Color b) => contrastOf(lum(a), lum(b));

  test('the person on the accent: the name, the @name, the job on its capsule, the initial on its disc', () {
    for (final t in zkThemes) {
      final c = t.colors;
      expect(contrast(c.accentFg, c.accent), greaterThanOrEqualTo(4.5), reason: '${t.key}: the name');
      expect(contrast(Color.alphaBlend(c.accentFg.withValues(alpha: MoreLook.quiet), c.accent), c.accent), greaterThanOrEqualTo(4.5), reason: '${t.key}: the @name');
      expect(contrast(c.accentFg, Color.alphaBlend(c.accentFg.withValues(alpha: MoreLook.capsule), c.accent)), greaterThanOrEqualTo(4.5), reason: '${t.key}: the job and the initial');
    }
  });

  test('a warning and its fix on their note, and the warning\'s sign', () {
    for (final t in zkThemes) {
      final c = t.colors;
      final note = WarnFixNote.fill(c);
      expect(contrast(c.fg, note), greaterThanOrEqualTo(4.5), reason: '${t.key}: the warning');
      expect(contrast(c.fgMuted, note), greaterThanOrEqualTo(4.5), reason: '${t.key}: the fix');
      expect(contrast(c.warn, note), greaterThanOrEqualTo(3), reason: '${t.key}: the warning\'s sign');
    }
  });

  test('the account\'s initial, «تسجيل الخروج» and the quiet marks of the rows', () {
    for (final t in zkThemes) {
      final c = t.colors;
      expect(contrast(c.fg, AccountInitial.fill(c)), greaterThanOrEqualTo(4.5), reason: '${t.key}: the account\'s initial');
      expect(contrast(c.danger, c.surface), greaterThanOrEqualTo(4.5), reason: '${t.key}: «تسجيل الخروج»');
      expect(contrast(c.fgMuted, c.surface), greaterThanOrEqualTo(3), reason: '${t.key}: a place\'s icon');
      expect(contrast(c.fgMuted, c.surface2), greaterThanOrEqualTo(3), reason: '${t.key}: a file\'s mark');
    }
  });
}
