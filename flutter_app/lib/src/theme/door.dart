import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../i18n/i18n.dart';
import 'glass.dart';
import 'palettes.g.dart';
import 'zk_theme.dart';

/// The numbers of the door: the site's `DoorShell` (src/components/theme/door-shell.tsx) and the card of its `AuthForm`.
abstract final class DoorLook {
  /// The column: at most the site's `max-w-sm` (the sign-in) or `max-w-md` (the onboarding), 16 from the sides.
  static const double width = 384;
  static const double wide = 448;
  static const double gutter = 16;

  /// The logo (`ZakiMark size-14`), its corners an app icon's (`rounded-[22%]`).
  static const double logo = 56;
  static const double logoCorner = 0.22;

  /// Between the brand and the card (`space-y-5`), and inside the card (`rounded-2xl p-5`).
  static const double gap = 20;
  static const double cardRadius = 16;
  static const double cardPadding = 20;

  /// The logo of «Zaki Team», cut by scripts/make-icons.mjs from the site's own file.
  static const String logoAsset = 'assets/brand/logo-192.png';
}

/// THE DOOR: the calm screen before the work — the sign-in and the onboarding (the site's `DoorShell`). The theme's decoration covers the whole screen
/// (one of the four places D1 allows it: «ليل» and «نهار» wear the site's field of gold stars, a flat theme wears nothing — the logo and the colour); over
/// it the logo and «Zaki Team», then [children] on ONE card of glass.
///
/// The site lays its form on an opaque card because words over a picture need a scrim. Here the card is the app's glass, whose tint is as dense as its
/// words need to keep 4.5:1 over ANY backdrop (`glassTintAlpha`): that tint is the scrim. Out of the card the words are `fg` and `fg-muted` only, held to
/// 4.5:1 over the stars by test/door_test.dart. Nothing moves: the site's level by default («light») is static.
class Door extends ConsumerWidget {
  const Door({super.key, required this.children, this.width = DoorLook.width});

  /// The form, from top to bottom; it fills the card's width.
  final List<Widget> children;

  /// The widest the column may be ([DoorLook.width], or [DoorLook.wide] for the onboarding's longer words).
  final double width;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.zkTheme;
    final stars = t.stars;
    return Scaffold(
      backgroundColor: t.colors.surface,
      body: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          if (stars != null)
            Positioned.fill(
              child: ExcludeSemantics(
                child: IgnorePointer(
                  child: RepaintBoundary(
                    child: CustomPaint(key: const Key('door-stars'), painter: StarField(color: t.colors.accent2.withValues(alpha: stars.ink), tile: stars.tile)),
                  ),
                ),
              ),
            ),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: DoorLook.gutter, vertical: 24),
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: width),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      const DoorBrand(),
                      const SizedBox(height: DoorLook.gap),
                      Glass(
                        key: const Key('door-card'),
                        radius: DoorLook.cardRadius,
                        padding: const EdgeInsets.all(DoorLook.cardPadding),
                        child: Theme(
                          data: _onGlass(Theme.of(context), t.colors),
                          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// The fields of the card: their label stays `fg-muted` when focused (Material would turn it the accent, which was not measured as words on glass);
  /// the accent stays on the focused border and the caret.
  static ThemeData _onGlass(ThemeData theme, ZkColors c) => theme.copyWith(
        inputDecorationTheme: theme.inputDecorationTheme.copyWith(
          labelStyle: TextStyle(color: c.fgMuted),
          floatingLabelStyle: TextStyle(color: c.fgMuted),
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: c.border)),
          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: c.accent, width: 2)),
        ),
      );
}

/// The logo and the name over the door (the site's mark and wordmark): the picture says nothing the name does not, so a reader hears «Zaki Team» once,
/// then the line under it.
class DoorBrand extends ConsumerWidget {
  const DoorBrand({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    return Column(
      children: <Widget>[
        ExcludeSemantics(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(DoorLook.logo * DoorLook.logoCorner),
            child: Image.asset(DoorLook.logoAsset, key: const Key('door-logo'), width: DoorLook.logo, height: DoorLook.logo, fit: BoxFit.cover, filterQuality: FilterQuality.medium),
          ),
        ),
        const SizedBox(height: 8),
        // the owner's name of the product (2026-12-06), written left to right as the site's door does
        Text(
          tr('appshell.name'),
          key: const Key('door-name'),
          textAlign: TextAlign.center,
          textDirection: TextDirection.ltr,
          style: TextStyle(fontFamily: bodyFont, fontSize: 24, height: 1.33, fontWeight: FontWeight.w700, letterSpacing: -0.6, color: c.fg),
        ),
        const SizedBox(height: 2),
        Text(tr('appshell.tagline'), key: const Key('door-tagline'), textAlign: TextAlign.center, style: TextStyle(fontSize: 14, color: c.fgMuted)),
      ],
    );
  }
}

/// The site's field of eight-pointed stars (`patternTileSvg`, src/lib/themes/decor.ts): on a square tile of [tile], a star of radius 0.18 of the tile in
/// its middle and a quarter star in each corner, so the tiles meet as a staggered field; laid from the top left, as the site's mask is (`0 0 / tile`).
class StarField extends CustomPainter {
  StarField({required this.color, required this.tile});

  /// `accent-2` (the star's gold) at the theme's ink.
  final Color color;
  final double tile;

  @override
  void paint(Canvas canvas, Size size) {
    final r = tile * 0.18;
    final cols = (size.width / tile).ceil();
    final rows = (size.height / tile).ceil();
    final path = Path();
    for (var j = 0; j <= rows; j++) {
      for (var i = 0; i <= cols; i++) {
        // where four tiles meet, their four quarter stars make one
        path.addPolygon(starPoints(Offset(i * tile, j * tile), r), true);
        if (i < cols && j < rows) path.addPolygon(starPoints(Offset((i + 0.5) * tile, (j + 0.5) * tile), r), true);
      }
    }
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(StarField oldDelegate) => oldDelegate.color != color || oldDelegate.tile != tile;
}

/// The 16 corners of an eight-pointed star of outer radius [r] around [centre], the first one straight up (the site's `starPoints`).
List<Offset> starPoints(Offset centre, double r) {
  final inner = r * math.cos(math.pi / 4) / math.cos(math.pi / 8);
  return <Offset>[for (var i = 0; i < 16; i++) centre + Offset.fromDirection(i * math.pi / 8 - math.pi / 2, i.isEven ? r : inner)];
}
