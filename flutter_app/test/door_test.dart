import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zaki_workspace/src/app.dart';
import 'package:zaki_workspace/src/i18n/i18n.dart';
import 'package:zaki_workspace/src/net/api_result.dart';
import 'package:zaki_workspace/src/net/models.dart';
import 'package:zaki_workspace/src/theme/door.dart';
import 'package:zaki_workspace/src/theme/glass.dart';
import 'package:zaki_workspace/src/theme/palettes.g.dart';
import 'package:zaki_workspace/src/theme/zk_theme.dart';

import 'golden/support/shots.dart';
import 'support/fakes.dart';

/// THE DOOR (the site's `DoorShell`): the sign-in and the onboarding on the theme's decoration, the logo and «Zaki Team», and the form on ONE card of
/// glass. The words out of the card keep 4.5:1 over the stars; on the card they are the text and the quiet text, the two colours the glass is measured
/// for; a refusal is a solid note.
void main() {
  double lum(Color c) => luminanceOf(c.r, c.g, c.b);
  double contrast(Color a, Color b) => contrastOf(lum(a), lum(b));

  Future<ProviderContainer> openApp(WidgetTester tester, Rig r) async {
    asPhone(tester);
    await tester.pumpWidget(ProviderScope(overrides: r.overrides, child: const ZakiApp()));
    await tester.pumpAndSettle();
    return ProviderScope.containerOf(tester.element(find.byType(ZakiApp)));
  }

  /// The door alone, in [theme] (a person who is signed in sees the onboarding in their own theme; the sign-in itself is always the default one).
  Future<void> openDoor(WidgetTester tester, String theme, {Size size = phoneSize, double width = DoorLook.width}) async {
    asPhone(tester, size: size);
    await tester.pumpWidget(
      ProviderScope(
        child: Consumer(
          builder: (context, ref, _) => MaterialApp(
            theme: materialThemeOf(themeOf(ref.watch(themeKeyProvider))),
            home: Directionality(textDirection: TextDirection.rtl, child: Door(width: width, children: const <Widget>[Text('x', key: Key('inside'))])),
          ),
        ),
      ),
    );
    ProviderScope.containerOf(tester.element(find.byType(Door))).read(themeKeyProvider.notifier).follow(theme);
    await tester.pumpAndSettle();
  }

  Color colorOf(WidgetTester tester, Finder text) => tester.renderObject<RenderParagraph>(find.descendant(of: text, matching: find.byType(RichText)).first).text.style!.color!;

  group('the stars', () {
    test('a star is the site\'s: 16 corners from straight up, the outer ones at the radius (the site\'s middle star of a 56 tile, to the hundredth)', () {
      // src/lib/themes/decor.ts, patternTileSvg(56): the middle star's points, as the site writes them
      const site = '28,17.92 30.95,20.87 35.13,20.87 35.13,25.05 38.08,28 35.13,30.95 35.13,35.13 30.95,35.13 28,38.08 25.05,35.13 20.87,35.13 20.87,30.95 '
          '17.92,28 20.87,25.05 20.87,20.87 25.05,20.87';
      String n(double v) => double.parse(v.toStringAsFixed(2)).toString().replaceAll(RegExp(r'\.0$'), '');
      final mine = starPoints(const Offset(28, 28), 56 * 0.18).map((p) => '${n(p.dx)},${n(p.dy)}').join(' ');
      expect(mine, site);
    });

    testWidgets('«ليل» and «نهار» wear the field in the star\'s gold at their ink, the site\'s tile; a flat theme wears nothing', (tester) async {
      for (final key in <String>['night', 'day', 'tg-day', 'tg-night', 'sky', 'blue-night', 'islamic-epic', 'neon-coast']) {
        await openDoor(tester, key);
        final t = themeOf(key);
        final field = find.byKey(const Key('door-stars'));
        if (t.stars == null) {
          expect(field, findsNothing, reason: key);
          continue;
        }
        expect(field, findsOneWidget, reason: key);
        final painter = tester.widget<CustomPaint>(field).painter! as StarField;
        expect(painter.tile, 56, reason: key);
        expect(painter.color, t.colors.accent2.withValues(alpha: t.stars!.ink), reason: key);
        // behind everything, over the whole screen, and nothing a reader hears or a finger catches
        expect(tester.getRect(field), const Rect.fromLTWH(0, 0, 392, 850), reason: key);
        expect(find.ancestor(of: field, matching: find.byType(IgnorePointer)), findsWidgets);
        expect(find.ancestor(of: field, matching: find.byType(ExcludeSemantics)), findsWidgets);
      }
    });

    test('the words out of the card («Zaki Team» and the line under it) keep 4.5:1 on the page and over a star, in every theme that wears them', () {
      for (final t in zkThemes) {
        final c = t.colors;
        final under = <Color>[c.surface, if (t.stars != null) Color.alphaBlend(c.accent2.withValues(alpha: t.stars!.ink), c.surface)];
        for (final ink in <Color>[c.fg, c.fgMuted]) {
          for (final back in under) {
            expect(contrast(ink, back), greaterThanOrEqualTo(GlassSpec.minContrast), reason: '${t.key}: $ink on $back');
          }
        }
      }
    });
  });

  group('the sign-in door', () {
    testWidgets('on a phone: the logo over «Zaki Team» (left to right), the line under it, then the card of glass 16 from the sides, the form on it', (tester) async {
      await openApp(tester, rig());
      final logo = find.byKey(const Key('door-logo'));
      final name = find.byKey(const Key('door-name'));
      final card = find.byKey(const Key('door-card'));
      expect(tester.getSize(logo), const Size(56, 56));
      expect(tester.getCenter(logo).dx, 196);
      expect(tester.widget<Text>(name).data, 'Zaki Team');
      expect(tester.widget<Text>(name).textDirection, TextDirection.ltr);
      expect(tester.getCenter(name).dx, closeTo(196, 1));
      expect(tester.getRect(name).top, greaterThan(tester.getRect(logo).bottom));
      expect(tester.getRect(find.byKey(const Key('door-tagline'))).top, greaterThan(tester.getRect(name).bottom));

      final box = tester.getRect(card);
      expect(box.left, 16);
      expect(box.right, 392 - 16);
      expect(box.top, greaterThan(tester.getRect(find.byKey(const Key('door-tagline'))).bottom));
      expect(tester.widget<Glass>(card).tone, GlassTone.clear);
      for (final key in <String>['door-title', 'identifier', 'password']) {
        expect(find.descendant(of: card, matching: find.byKey(Key(key))), findsOneWidget, reason: key);
      }
      expect(find.descendant(of: card, matching: find.byType(FilledButton)), findsOneWidget);
      // right to left: the title starts at the card's right, inside its 20 of padding
      expect(tester.getRect(find.byKey(const Key('door-title'))).right, closeTo(box.right - 20, 1));
    });

    testWidgets('the logo says nothing a reader would hear twice: «Zaki Team» is heard once', (tester) async {
      final handle = tester.ensureSemantics();
      await openApp(tester, rig());
      expect(find.bySemanticsLabel('Zaki Team'), findsOneWidget);
      expect(find.descendant(of: find.byType(ExcludeSemantics), matching: find.byKey(const Key('door-logo'))), findsOneWidget);
      handle.dispose();
    });

    testWidgets('every word on the card is the text or the quiet text — the two colours the glass keeps 4.5:1 — the labels too, focused or not', (tester) async {
      await openApp(tester, rig());
      final c = themeOf('night').colors;
      final card = find.byKey(const Key('door-card'));
      final words = find.descendant(of: card, matching: find.byType(Text)).evaluate().where((e) => find.ancestor(of: find.byWidget(e.widget), matching: find.byType(FilledButton)).evaluate().isEmpty);
      expect(words, isNotEmpty);
      for (final e in words) {
        final text = e.widget as Text;
        expect(<Color>[c.fg, c.fgMuted], contains(colorOf(tester, find.byWidget(text))), reason: text.data);
      }
      expect(colorOf(tester, find.byKey(const Key('door-title'))), c.fg);
      // a focused field keeps its label quiet (Material would turn it the accent, which does not keep 4.5:1 on glass in «ليل»)
      expect(worstGlassContrast(themeOf('night'), c.accent), lessThan(GlassSpec.minContrast));
      await tester.tap(find.byKey(const Key('identifier')));
      await tester.pumpAndSettle();
      expect(colorOf(tester, find.descendant(of: find.byKey(const Key('identifier')), matching: find.text(tr('login.identifier')))), c.fgMuted);
    });

    testWidgets('a refusal is a solid note under the fields: the danger colour on surface-2, heard as it appears', (tester) async {
      final handle = tester.ensureSemantics();
      final api = FakeApi()..loginAnswer = Err(failureOf(401, '{"error":"invalid_credentials"}'));
      await openApp(tester, rig(api: api));
      await tester.enterText(find.byKey(const Key('identifier')), 'ahmad');
      await tester.enterText(find.byKey(const Key('password')), 'bad');
      await tester.pump();
      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();
      final c = themeOf('night').colors;
      final note = find.byKey(const Key('error-note'));
      expect(find.descendant(of: find.byKey(const Key('door-card')), matching: note), findsOneWidget);
      expect((tester.widget<DecoratedBox>(note).decoration as BoxDecoration).color, c.surface2);
      expect(colorOf(tester, find.byKey(const Key('error-line'))), c.danger);
      expect(tester.widget<Text>(find.byKey(const Key('error-line'))).data, tr('invalid_credentials'));
      expect(tester.getSemantics(find.byKey(const Key('error-line'))), matchesSemantics(label: tr('invalid_credentials'), isLiveRegion: true));
      handle.dispose();
    });

    test('the note keeps 4.5:1 in all eight themes (the danger colour on glass would not)', () {
      for (final t in zkThemes) {
        expect(contrast(t.colors.danger, t.colors.surface2), greaterThanOrEqualTo(GlassSpec.minContrast), reason: t.key);
      }
      expect(zkThemes.where((t) => worstGlassContrast(t, t.colors.danger) < GlassSpec.minContrast), isNotEmpty);
    });
  });

  group('the onboarding door', () {
    testWidgets('a new person is on the same door, wider (the site\'s max-w-md), the step quiet as the site writes it', (tester) async {
      final api = FakeApi(signedIn: true)..meNow = const Me(id: 'u1', name: 'أحمد', mustChangePassword: true, transparencyPending: true);
      asPhone(tester, size: const Size(800, 900));
      await tester.pumpWidget(ProviderScope(overrides: rig(api: api).overrides, child: const ZakiApp()));
      await tester.pumpAndSettle();
      final card = find.byKey(const Key('door-card'));
      expect(tester.getSize(card).width, DoorLook.wide);
      expect(find.byKey(const Key('door-logo')), findsOneWidget);
      final c = themeOf('night').colors;
      expect(colorOf(tester, find.byKey(const Key('door-title'))), c.fg);
      expect(tester.widget<Text>(find.byKey(const Key('door-title'))).data, tr('onboarding.welcome', {'name': 'أحمد'}));
      final step = find.byKey(const Key('onboarding-step'));
      expect(find.descendant(of: card, matching: step), findsOneWidget);
      expect(colorOf(tester, step), c.fgMuted);
      expect(tester.widget<Text>(step).style!.fontSize, 12);
    });

    testWidgets('the onboarding is in the person\'s own theme: a flat theme wears no stars', (tester) async {
      final api = FakeApi(signedIn: true)..meNow = const Me(id: 'u1', name: 'أحمد', theme: 'tg-day', mustChangePassword: true);
      await openApp(tester, rig(api: api));
      expect(find.byKey(const Key('door-card')), findsOneWidget);
      expect(find.byKey(const Key('door-stars')), findsNothing);
      expect(tester.widget<Scaffold>(find.byType(Scaffold).first).backgroundColor, themeOf('tg-day').colors.surface);
    });
  });

  testWidgets('the card is as wide as the column allows and no wider, on a phone and on a tablet', (tester) async {
    await openDoor(tester, 'night');
    expect(tester.getSize(find.byKey(const Key('door-card'))).width, 392 - 2 * DoorLook.gutter);
    await openDoor(tester, 'night', size: const Size(800, 900));
    expect(tester.getSize(find.byKey(const Key('door-card'))).width, DoorLook.width);
    expect(find.byKey(const Key('inside')), findsOneWidget);
  });
}
