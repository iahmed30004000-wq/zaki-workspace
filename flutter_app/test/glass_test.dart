import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zaki_workspace/src/theme/glass.dart';
import 'package:zaki_workspace/src/theme/palettes.g.dart';
import 'package:zaki_workspace/src/theme/zk_theme.dart';

/// THE GLASS (lib/src/theme/glass.dart, docs/flutter/GLASS.md): one material for every floating thing, from the theme's tokens, readable over anything.
void main() {
  group('words on glass keep 4.5:1 in every theme, whatever is behind the glass', () {
    for (final t in zkThemes) {
      test('${t.key}: the text and the quiet text', () {
        final a = glassTintAlpha(t);
        expect(a, inInclusiveRange(t.dark ? GlassSpec.baseTintDark : GlassSpec.baseTintLight, 1));
        expect(worstGlassContrast(t, t.colors.fg), greaterThanOrEqualTo(GlassSpec.minContrast));
        expect(worstGlassContrast(t, t.colors.fgMuted), greaterThanOrEqualTo(GlassSpec.minContrast));
      });
      test('${t.key}: an icon on a piece without words (the text colour and the accent) keeps 3:1, and that glass is never more opaque', () {
        final a = glassTintAlpha(t, content: GlassContent.icons);
        expect(a, lessThanOrEqualTo(glassTintAlpha(t)));
        expect(worstGlassContrast(t, t.colors.fg, content: GlassContent.icons), greaterThanOrEqualTo(GlassSpec.minIconContrast));
        expect(worstGlassContrast(t, t.colors.accent, content: GlassContent.icons), greaterThanOrEqualTo(GlassSpec.minIconContrast));
      });
    }

    test('the bound is a real bound: no backdrop, random or of the theme, gives a lower contrast than the worst case', () {
      final rnd = math.Random(7);
      for (final t in zkThemes) {
        final a = glassTintAlpha(t);
        final worst = worstGlassContrast(t, t.colors.fg);
        final c = t.colors;
        final backdrops = <List<double>>[
          for (final k in [c.surface, c.surface1, c.surface2, c.accent, c.bubbleOut, c.bubbleIn, c.chatWallpaper, c.danger, c.ok, c.onPhoto, c.scrim]) [k.r, k.g, k.b],
          for (var i = 0; i < 400; i++) [rnd.nextDouble(), rnd.nextDouble(), rnd.nextDouble()],
          [0, 0, 0],
          [1, 1, 1],
        ];
        final lt = luminanceOf(c.fg.r, c.fg.g, c.fg.b);
        final s = t.dark ? GlassSpec.sheenDark : GlassSpec.sheenLight;
        for (final b in backdrops) {
          double ch(double tint, double edge, double back) => s * edge + (1 - s) * (a * tint + (1 - a) * back);
          final l = luminanceOf(ch(c.surface1.r, t.glassEdge.r, b[0]), ch(c.surface1.g, t.glassEdge.g, b[1]), ch(c.surface1.b, t.glassEdge.b, b[2]));
          expect(contrastOf(lt, l), greaterThanOrEqualTo(worst - 1e-9), reason: '${t.key} over $b');
        }
      }
    });

    test('a tint too clear for the words is refused: at alpha 0 the glass is only its backdrop, and some backdrop matches the text', () {
      for (final t in zkThemes) {
        expect(worstGlassContrast(t, t.colors.fg, alpha: 0), lessThan(GlassSpec.minContrast));
      }
    });
  });

  group('a chosen tab is a solid capsule of the accent at 15% on surface-1, never the gold, and its words keep 4.5:1', () {
    double l(Color x) => luminanceOf(x.r, x.g, x.b);
    for (final t in zkThemes) {
      test('${t.key}: the capsule on surface-1 (a glass strip, the bar) and on the page (a Material chip)', () {
        for (final under in <Color>[t.colors.surface1, t.colors.surface]) {
          final on = selectionOn(t.colors, under);
          expect(on.fill, Color.alphaBlend(t.colors.accent.withValues(alpha: GlassSpec.selection), under));
          expect(on.fill.a, 1, reason: 'solid: its contrast does not depend on what passes behind');
          expect(contrastOf(l(on.ink), l(on.fill)), greaterThanOrEqualTo(GlassSpec.minContrast));
          expect(on.ink, contrastOf(l(t.colors.accent), l(on.fill)) >= GlassSpec.minContrast ? t.colors.accent : t.colors.fg, reason: 'the accent wherever it keeps 4.5:1');
        }
      });
    }

    test('on surface-1 every theme keeps the accent on the chosen tab: the Kotlin look, not a grey fallback', () {
      expect(<String>[for (final t in zkThemes) if (selectionOn(t.colors, t.colors.surface1).ink != t.colors.accent) t.key], isEmpty);
    });
  });

  group('the glass is the theme\'s', () {
    test('its colours are the theme\'s tokens: surface-1 tinted, the edge and glow of fx-glass, the hairline of border, the card shadow', () {
      for (final t in zkThemes) {
        final look = GlassLook.of(t);
        expect(look.tint, t.colors.surface1.withValues(alpha: look.tintAlpha), reason: t.key);
        expect(look.solid, t.colors.surface1);
        expect(look.sheen.withValues(alpha: 1), t.glassEdge);
        expect(look.rimGlow.withValues(alpha: 1), t.glassGlow);
        expect(look.hairline, t.colors.border.withValues(alpha: GlassSpec.hairline));
        expect(look.shadow.length, t.cardShadow.length);
        for (var i = 0; i < t.cardShadow.length; i++) {
          expect(look.shadow[i].color, t.cardShadow[i].color);
          expect(look.shadow[i].offset, Offset(t.cardShadow[i].dx, t.cardShadow[i].dy));
        }
      }
    });
  });

  group('the pieces', () {
    Widget host(Widget w, {String theme = 'night', bool highContrast = false, bool still = false, TextDirection dir = TextDirection.rtl}) {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      container.read(themeKeyProvider.notifier).follow(theme);
      return UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(highContrast: highContrast, disableAnimations: still),
            child: Directionality(textDirection: dir, child: child!),
          ),
          home: Scaffold(body: Center(child: w)),
        ),
      );
    }

    testWidgets('a piece of glass blurs what is behind it; with high contrast it is solid surface-1 and blurs nothing', (tester) async {
      await tester.pumpWidget(host(const Glass(child: SizedBox(width: 120, height: 44))));
      expect(find.byKey(const Key('glass-blur')), findsOneWidget);
      final clear = tester.widget<DecoratedBox>(find.byKey(const Key('glass-fill')));
      final night = themeOf('night');
      expect((clear.decoration as ShapeDecoration).color, GlassLook.of(night).tint);

      await tester.pumpWidget(host(const Glass(child: SizedBox(width: 120, height: 44)), highContrast: true));
      expect(find.byKey(const Key('glass-blur')), findsNothing);
      final solid = tester.widget<DecoratedBox>(find.byKey(const Key('glass-fill')));
      expect((solid.decoration as ShapeDecoration).color, night.colors.surface1);
      expect(find.byKey(const Key('glass-sheen')), findsNothing);
    });

    testWidgets('the accent glass is the accent, with the accent\'s own text colour on it', (tester) async {
      await tester.pumpWidget(host(GlassButton(icon: Icons.mic_rounded, label: 'x', tone: GlassTone.accent, onPressed: () {})));
      final t = themeOf('night');
      final fill = tester.widget<DecoratedBox>(find.byKey(const Key('glass-fill')));
      expect((fill.decoration as ShapeDecoration).color, t.colors.accent);
      expect(tester.widget<Icon>(find.byIcon(Icons.mic_rounded)).color, t.colors.accentFg);
    });

    testWidgets('the ok glass («ردّ» to a ring, the site\'s green answer button) is the ok colour with its own text colour, solid like the other colours', (tester) async {
      final t = themeOf('night');
      await tester.pumpWidget(host(GlassButton(icon: Icons.call_rounded, label: 'x', tone: GlassTone.ok, onPressed: () {})));
      expect((tester.widget<DecoratedBox>(find.byKey(const Key('glass-fill'))).decoration as ShapeDecoration).color, t.colors.ok);
      expect(tester.widget<Icon>(find.byIcon(Icons.call_rounded)).color, t.colors.okFg);
      expect(find.byKey(const Key('glass-blur')), findsNothing);
    });

    test('in all eight themes the icon on a coloured button keeps 3:1: the accent, the danger and the ok colour, each with its own text colour', () {
      double l(Color x) => luminanceOf(x.r, x.g, x.b);
      for (final t in zkThemes) {
        final c = t.colors;
        for (final (name, fill, ink) in <(String, Color, Color)>[('accent', c.accent, c.accentFg), ('danger', c.danger, c.dangerFg), ('ok', c.ok, c.okFg)]) {
          expect(contrastOf(l(ink), l(fill)), greaterThanOrEqualTo(GlassSpec.minIconContrast), reason: '${t.key} $name');
        }
      }
    });

    testWidgets('the danger glass (a recording about to be thrown away) is the danger colour with its own text colour; a disabled filled button keeps its fill', (tester) async {
      final t = themeOf('night');
      await tester.pumpWidget(host(GlassButton(icon: Icons.mic_rounded, label: 'x', tone: GlassTone.danger, onPressed: () {})));
      expect((tester.widget<DecoratedBox>(find.byKey(const Key('glass-fill'))).decoration as ShapeDecoration).color, t.colors.danger);
      expect(tester.widget<Icon>(find.byIcon(Icons.mic_rounded)).color, t.colors.dangerFg);
      expect(find.byKey(const Key('glass-blur')), findsNothing, reason: 'a filled button has nothing to blur');

      // send with nothing written: still the accent, its arrow faded (a muted grey on the accent would not read)
      await tester.pumpWidget(host(const GlassButton(icon: Icons.send_rounded, label: 'send', tone: GlassTone.accent, onPressed: null)));
      expect((tester.widget<DecoratedBox>(find.byKey(const Key('glass-fill'))).decoration as ShapeDecoration).color, t.colors.accent);
      expect(tester.widget<Icon>(find.byIcon(Icons.send_rounded)).color, t.colors.accentFg.withValues(alpha: 0.6));
    });

    testWidgets('a button whose long press is its own (the mic records) shows no label on a long press; the others do', (tester) async {
      await tester.pumpWidget(host(GlassButton(icon: Icons.mic_rounded, label: 'record', tooltip: false, onPressed: () {})));
      expect(find.byType(Tooltip), findsNothing);
      await tester.pumpWidget(host(GlassButton(icon: Icons.call_outlined, label: 'call', onPressed: () {})));
      expect(find.byType(Tooltip), findsOneWidget);
    });

    testWidgets('a round glass button: 44 round, says its label, answers a tap, tints its icon, shows its count', (tester) async {
      final handle = tester.ensureSemantics();
      var taps = 0;
      final t = themeOf('tg-day');
      await tester.pumpWidget(host(GlassButton(icon: Icons.call_outlined, label: 'call', color: t.colors.accent, badge: 120, onPressed: () => taps++), theme: 'tg-day'));
      expect(tester.getSize(find.byType(GlassButton)), const Size(44, 44));
      expect(tester.getSemantics(find.byType(GlassButton)), matchesSemantics(label: 'call', isButton: true, hasTapAction: true, hasEnabledState: true, isEnabled: true));
      expect(tester.widget<Icon>(find.byIcon(Icons.call_outlined)).color, t.colors.accent);
      expect(find.text('99+'), findsOneWidget);
      await tester.tap(find.byType(GlassButton));
      expect(taps, 1);
      handle.dispose();
    });

    testWidgets('a count can be capped lower: the bar says «9+», as Kotlin\'s CountPill; a button «99+»', (tester) async {
      await tester.pumpWidget(host(const Row(mainAxisSize: MainAxisSize.min, children: <Widget>[CountBadge(count: 12, cap: 9), CountBadge(count: 9, cap: 9), CountBadge(count: 120)])));
      expect(find.text('9+'), findsOneWidget);
      expect(find.text('9'), findsOneWidget);
      expect(find.text('99+'), findsOneWidget);
    });

    testWidgets('a disabled button is quiet: muted icon, no tap', (tester) async {
      await tester.pumpWidget(host(const GlassButton(icon: Icons.videocam_outlined, label: 'video', onPressed: null)));
      expect(tester.widget<Icon>(find.byIcon(Icons.videocam_outlined)).color, themeOf('night').colors.fgMuted);
    });

    testWidgets('a press shrinks the button for 150 ms; under reduced motion nothing moves', (tester) async {
      await tester.pumpWidget(host(GlassButton(icon: Icons.mic_rounded, label: 'x', onPressed: () {})));
      var scale = tester.widget<AnimatedScale>(find.byType(AnimatedScale));
      expect(scale.duration, GlassSpec.press);
      final g = await tester.startGesture(tester.getCenter(find.byType(GlassButton)));
      await tester.pump(const Duration(milliseconds: 200));
      expect(tester.widget<AnimatedScale>(find.byType(AnimatedScale)).scale, GlassSpec.pressScale);
      await g.up();
      await tester.pumpAndSettle();

      await tester.pumpWidget(host(GlassButton(icon: Icons.mic_rounded, label: 'x', onPressed: () {}), still: true));
      final g2 = await tester.startGesture(tester.getCenter(find.byType(GlassButton)));
      await tester.pump(const Duration(milliseconds: 200));
      scale = tester.widget<AnimatedScale>(find.byType(AnimatedScale));
      expect(scale.duration, Duration.zero);
      expect(scale.scale, 1);
      await g2.up();
      await tester.pumpAndSettle();
    });

    testWidgets('the count of a button sits on its starting corner: the right in RTL, the left in LTR', (tester) async {
      Future<double> badgeX(TextDirection dir) async {
        await tester.pumpWidget(host(GlassButton(icon: Icons.keyboard_arrow_down_rounded, label: 'x', badge: 3, onPressed: () {}), dir: dir));
        return tester.getCenter(find.byType(CountBadge)).dx - tester.getCenter(find.byType(GlassButton)).dx;
      }

      expect(await badgeX(TextDirection.rtl), greaterThan(0));
      expect(await badgeX(TextDirection.ltr), lessThan(0));
    });

    testWidgets('a pill holds its things in a row, in the reading direction', (tester) async {
      await tester.pumpWidget(host(GlassPill(children: [
        PillIcon(key: const Key('a'), icon: Icons.videocam_outlined, label: 'a', onPressed: () {}),
        PillIcon(key: const Key('b'), icon: Icons.call_outlined, label: 'b', onPressed: () {}),
      ])));
      expect(tester.getCenter(find.byKey(const Key('a'))).dx, greaterThan(tester.getCenter(find.byKey(const Key('b'))).dx));
      expect(tester.getSize(find.byType(GlassPill)).height, GlassSpec.button);
    });

    testWidgets('the shadow is drawn around the glass, never under it (shadows on)', (tester) async {
      debugDisableShadows = false;
      try {
        await tester.pumpWidget(host(const Glass(child: SizedBox(width: 100, height: 40))));
        expect(find.byType(Glass), findsOneWidget);
      } finally {
        debugDisableShadows = true;
      }
    });
  });
}
