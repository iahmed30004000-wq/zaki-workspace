import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'palettes.g.dart';
import 'zk_theme.dart';

/// THE GLASS OF THE APP (docs/flutter/GLASS.md). Every floating thing of a screen — the conversation's header and its round buttons, the composer, the
/// button that jumps to the newest message, the strip of folders, the tab bar — is ONE material: a frosted piece of glass over what scrolls behind it.
///
/// It is drawn from the person's theme only (never a hex value): the theme's `surface-1` is the tint, its `fx-glass-edge` is the light the edge catches
/// at the top, its `fx-glass-glow` the warm light at the bottom, its `border` the hairline and its `shadow-card` (D1's one soft shadow level) the depth.
///
/// * Words on glass keep 4.5:1 over ANY backdrop, and an icon on a piece that carries no words keeps 3:1 (WCAG's contrast for things that are not
///   text): the tint is as clear as the theme allows for what the piece carries and never clearer (`glassTintAlpha`, pinned for every theme by
///   test/glass_test.dart). So a round button is clearer glass than the pill that holds a name.
/// * With the system's high-contrast setting the glass is solid `surface-1` (no blur, no sheen).
/// * With «remove animations» (reduced motion) nothing moves: a press does not shrink. The glass itself stays: it is not a movement.
/// * It is direction-free: the light comes from the top, so a piece looks the same in RTL and LTR.

/// The numbers of the glass, the same in every theme.
abstract final class GlassSpec {
  /// How frosted the backdrop is (the blur's sigma).
  static const double blur = 18;

  /// The contrast every word on glass keeps, whatever is behind it; and every icon of a piece that carries no words.
  static const double minContrast = 4.5;
  static const double minIconContrast = 3;

  /// The clearest the tint may be: the rest is what the words (or the icons) need.
  static const double baseTintDark = 0.56;
  static const double baseTintLight = 0.40;

  /// The sheen at the top of a piece (`fx-glass-edge`), fading out by the middle.
  static const double sheenDark = 0.08;
  static const double sheenLight = 0.42;
  static const double sheenStop = 0.55;

  /// The rim: the edge's light at the top, the glow at the bottom.
  static const double rimEdgeDark = 0.30;
  static const double rimEdgeLight = 0.90;
  static const double rimGlowDark = 0.22;
  static const double rimGlowLight = 0.55;

  /// The hairline between them (`border` at 60%, as the site's floating bar).
  static const double hairline = 0.6;

  /// A press shrinks a button to this, in this time (none under reduced motion).
  static const double pressScale = 0.92;
  static const Duration press = Duration(milliseconds: 150);

  /// The round buttons of the bars (the site's and the Kotlin app's 44).
  static const double button = 44;

  /// The round «new» button at the bottom end of a list, in the accent (the size of Material's floating button; «جديد», «مشروع جديد», «رفع ملف»).
  static const double fab = 56;

  /// How far the title of a place of the bar or of a list grows with the phone's letters: the limit Material's bar put on its title, what these
  /// pages had before the glass. One limit, so the four places keep one title, at one size on one line, whatever the letters.
  static const double titleScale = 1.34;

  /// The chosen tab, folder or place (Kotlin's `PillTab` and `FloatingTabBar`, D1's one accent): the accent at this alpha under it.
  static const double selection = 0.15;
}

/// How a round button in a floating place (a page's, or the bar's frame's) comes in: Material's growing turn, or whole and at once when the phone asks for less motion
/// (D1 §5). For `Scaffold.floatingActionButtonAnimator`.
FloatingActionButtonAnimator? floatingMotion(BuildContext context) => MediaQuery.disableAnimationsOf(context) ? FloatingActionButtonAnimator.noAnimation : null;

/// The colours of the glass of one theme. Pure: everything comes from the theme.
@immutable
class GlassLook {
  const GlassLook._({required this.tint, required this.solid, required this.sheen, required this.rimEdge, required this.rimGlow, required this.hairline, required this.shadow, required this.tintAlpha});

  /// `surface-1` at the alpha that keeps the words readable over anything.
  final Color tint;

  /// `surface-1`, opaque: the glass of the high-contrast setting.
  final Color solid;

  /// The top of the sheen (`fx-glass-edge`).
  final Color sheen;
  final Color rimEdge;
  final Color rimGlow;
  final Color hairline;
  final List<BoxShadow> shadow;
  final double tintAlpha;

  factory GlassLook.of(ZkTheme t, {GlassContent content = GlassContent.words}) {
    final c = t.colors;
    final alpha = glassTintAlpha(t, content: content);
    return GlassLook._(
      tint: c.surface1.withValues(alpha: alpha),
      solid: c.surface1,
      sheen: t.glassEdge.withValues(alpha: t.dark ? GlassSpec.sheenDark : GlassSpec.sheenLight),
      rimEdge: t.glassEdge.withValues(alpha: t.dark ? GlassSpec.rimEdgeDark : GlassSpec.rimEdgeLight),
      rimGlow: t.glassGlow.withValues(alpha: t.dark ? GlassSpec.rimGlowDark : GlassSpec.rimGlowLight),
      hairline: c.border.withValues(alpha: GlassSpec.hairline),
      shadow: [for (final s in t.cardShadow) BoxShadow(color: s.color, offset: Offset(s.dx, s.dy), blurRadius: s.blur, spreadRadius: s.spread)],
      tintAlpha: alpha,
    );
  }
}

// ───────── contrast, over ANY backdrop ─────────

double _lin(double v) => v <= 0.04045 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();

/// The relative luminance (WCAG) of an opaque colour given by its sRGB channels in 0..1.
double luminanceOf(double r, double g, double b) => 0.2126 * _lin(r) + 0.7152 * _lin(g) + 0.0722 * _lin(b);

/// The WCAG contrast of two luminances.
double contrastOf(double l1, double l2) => (math.max(l1, l2) + 0.05) / (math.min(l1, l2) + 0.05);

/// The luminance of the glass of `t` at `alpha` over a backdrop whose every channel is `backdrop` (0 = black, 1 = white), with the sheen at its
/// strongest (the top edge). Blending is done on the sRGB values, as the screen does.
double glassLuminanceOver(ZkTheme t, double alpha, double backdrop) {
  final tint = t.colors.surface1;
  final edge = t.glassEdge;
  final s = t.dark ? GlassSpec.sheenDark : GlassSpec.sheenLight;
  double ch(double tintCh, double edgeCh) {
    final glass = alpha * tintCh + (1 - alpha) * backdrop;
    return s * edgeCh + (1 - s) * glass;
  }

  return luminanceOf(ch(tint.r, edge.r), ch(tint.g, edge.g), ch(tint.b, edge.b));
}

/// What a piece of glass carries: words (the text and the quiet text keep 4.5:1) or only icons (the text colour and the accent keep 3:1).
enum GlassContent { words, icons }

/// The lowest contrast `text` can have on the glass of `t` at `alpha`, whatever is behind the glass. A backdrop is a mix of channels between black and
/// white, and the glass's luminance grows with each of them, so every backdrop lands between the two ends: the worst case is one of the ends, unless the
/// text's own luminance lies between them — then some backdrop matches it and the answer is 1.
double worstGlassContrast(ZkTheme t, Color text, {double? alpha, GlassContent content = GlassContent.words}) {
  final a = alpha ?? glassTintAlpha(t, content: content);
  final lt = luminanceOf(text.r, text.g, text.b);
  final lo = glassLuminanceOver(t, a, 0);
  final hi = glassLuminanceOver(t, a, 1);
  if (lt >= lo && lt <= hi) return 1;
  return math.min(contrastOf(lt, lo), contrastOf(lt, hi));
}

/// A chosen thing (a tab, a folder, a place of the bar, a Material chip): the accent at [GlassSpec.selection] over the solid `under`, and on it the
/// accent — as Kotlin's `PillTab` draws it — where it keeps 4.5:1, else the text colour. The fill is SOLID: laid on glass, the accent over its own 15%
/// does not keep 4.5:1 against whatever may pass behind in any of the eight themes, so a chosen tab of a glass strip is a solid capsule on surface-1,
/// the glass's own tint (4.8:1 or more there, the accent in every theme). Pure.
({Color fill, Color ink}) selectionOn(ZkColors c, Color under) {
  final fill = Color.alphaBlend(c.accent.withValues(alpha: GlassSpec.selection), under);
  double l(Color x) => luminanceOf(x.r, x.g, x.b);
  return (fill: fill, ink: contrastOf(l(c.accent), l(fill)) >= GlassSpec.minContrast ? c.accent : c.fg);
}

/// The clearest tint of `t` for what a piece carries: with words, its text (`fg`) and its quiet text (`fg-muted`) keep `GlassSpec.minContrast` over
/// anything; with icons only, the text colour and the accent keep `GlassSpec.minIconContrast`. The theme's base alpha, raised a step at a time until
/// they do (opaque at worst, which is the palette's own gate). Pure.
double glassTintAlpha(ZkTheme t, {GlassContent content = GlassContent.words}) {
  final base = t.dark ? GlassSpec.baseTintDark : GlassSpec.baseTintLight;
  final inks = content == GlassContent.words ? [t.colors.fg, t.colors.fgMuted] : [t.colors.fg, t.colors.accent];
  final need = content == GlassContent.words ? GlassSpec.minContrast : GlassSpec.minIconContrast;
  for (var i = (base * 100).round(); i <= 100; i++) {
    final a = i / 100;
    if (inks.every((ink) => worstGlassContrast(t, ink, alpha: a) >= need)) return a;
  }
  return 1;
}

// ───────── the pieces ─────────

/// What a piece of glass is filled with: the clear glass, the accent (the primary round button: the mic, send), the danger colour (a recording about
/// to be thrown away, «اطلع» from a call, «رفض» a ring) or the ok colour («ردّ» to a ring, the site's green answer button). The three colours are solid:
/// no blur, their own text colour on them.
enum GlassTone { clear, accent, danger, ok }

/// A piece of glass of any shape, holding `child`. `circle` makes a round one, otherwise a rounded rectangle of `radius` (a pill when the radius is half
/// the height).
class Glass extends ConsumerWidget {
  const Glass({super.key, required this.child, this.radius = 22, this.circle = false, this.padding = EdgeInsets.zero, this.tone = GlassTone.clear, this.content = GlassContent.words});

  final Widget child;
  final double radius;
  final bool circle;
  final EdgeInsetsGeometry padding;
  final GlassTone tone;

  /// Words (the default) or icons only: how clear the glass may be.
  final GlassContent content;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.zkTheme;
    final look = GlassLook.of(t, content: content);
    final solid = MediaQuery.highContrastOf(context);
    final ShapeBorder shape = circle ? const CircleBorder() : RoundedRectangleBorder(borderRadius: BorderRadius.circular(radius));
    final accent = tone != GlassTone.clear;
    final fill = switch (tone) {
      GlassTone.accent => t.colors.accent,
      GlassTone.danger => t.colors.danger,
      GlassTone.ok => t.colors.ok,
      GlassTone.clear => solid ? look.solid : look.tint,
    };

    final sheen = accent ? look.sheen.withValues(alpha: look.sheen.a * 0.6) : look.sheen;
    Widget body = Padding(padding: padding, child: child);
    if (!solid) {
      body = DecoratedBox(
        key: const Key('glass-sheen'),
        decoration: ShapeDecoration(
          shape: shape,
          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [sheen, sheen.withValues(alpha: 0)], stops: const [0, GlassSpec.sheenStop]),
        ),
        child: body,
      );
    }
    body = DecoratedBox(key: const Key('glass-fill'), decoration: ShapeDecoration(shape: shape, color: fill), child: body);
    body = CustomPaint(foregroundPainter: _RimPainter(shape: shape, look: look, solid: solid, accent: accent, hairline: t.colors.border), child: body);
    if (!solid && !accent) {
      body = BackdropFilter(key: const Key('glass-blur'), filter: ui.ImageFilter.blur(sigmaX: GlassSpec.blur, sigmaY: GlassSpec.blur), child: body);
    }
    return CustomPaint(
      painter: _OuterShadowPainter(shape: shape, shadow: look.shadow),
      child: ClipPath(clipper: ShapeBorderClipper(shape: shape, textDirection: Directionality.maybeOf(context)), child: body),
    );
  }
}

/// The card shadow, drawn OUTSIDE the shape only, as CSS draws a box-shadow: under clear glass a shadow would darken the glass itself.
class _OuterShadowPainter extends CustomPainter {
  _OuterShadowPainter({required this.shape, required this.shadow});

  final ShapeBorder shape;
  final List<BoxShadow> shadow;

  @override
  void paint(Canvas canvas, Size size) {
    if (shadow.isEmpty) return;
    final rect = Offset.zero & size;
    final outline = shape.getOuterPath(rect);
    final reach = shadow.fold<double>(0, (m, s) => math.max(m, s.blurRadius * 2 + s.spreadRadius.abs() + s.offset.distance)) + 2;
    canvas.save();
    canvas.clipPath(Path.combine(PathOperation.difference, Path()..addRect(rect.inflate(reach)), outline));
    for (final s in shadow) {
      final path = shape.getOuterPath(rect.shift(s.offset).inflate(s.spreadRadius));
      canvas.drawPath(path, s.toPaint());
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_OuterShadowPainter old) => old.shape != shape || !listEquals(old.shadow, shadow);
}

/// The rim of a piece: the edge's light at the top, the hairline down the sides, the warm glow at the bottom.
class _RimPainter extends CustomPainter {
  _RimPainter({required this.shape, required this.look, required this.solid, required this.accent, required this.hairline});

  final ShapeBorder shape;
  final GlassLook look;
  final bool solid;
  final bool accent;
  final Color hairline;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(0.5);
    final path = shape.getOuterPath(rect);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    if (solid) {
      paint.color = hairline;
    } else {
      final top = accent ? look.rimEdge.withValues(alpha: math.min(1, look.rimEdge.a * 1.2)) : look.rimEdge;
      paint.shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [top, look.hairline, look.rimGlow],
        stops: const [0, 0.5, 1],
      ).createShader(rect);
    }
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_RimPainter old) => old.look != look || old.solid != solid || old.accent != accent || old.shape != shape;
}

/// A round glass button: a 44 circle (the bars' size) holding an icon. `label` is what a screen reader says and what a long press shows; `color` tints
/// the icon (the call buttons are the accent); `badge` is a count on its top corner (the newest-message button). A press shrinks it a little, except
/// under reduced motion.
class GlassButton extends ConsumerStatefulWidget {
  const GlassButton({super.key, required this.icon, required this.label, required this.onPressed, this.size = GlassSpec.button, this.iconSize = 22, this.color, this.tone = GlassTone.clear, this.badge = 0, this.tooltip = true});

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final double size;
  final double iconSize;
  final Color? color;
  final GlassTone tone;
  final int badge;

  /// A long press shows the label. Off for a button whose long press is its own (the mic records).
  final bool tooltip;

  @override
  ConsumerState<GlassButton> createState() => _GlassButtonState();
}

class _GlassButtonState extends ConsumerState<GlassButton> {
  bool _down = false;

  void _set(bool v) {
    if (_down != v) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    final c = ref.zkTheme.colors;
    final still = MediaQuery.disableAnimationsOf(context);
    final accent = widget.tone != GlassTone.clear;
    final enabled = widget.onPressed != null;
    final onTone = switch (widget.tone) {
      GlassTone.danger => c.dangerFg,
      GlassTone.ok => c.okFg,
      _ => c.accentFg,
    };
    final iconColor = !enabled ? (accent ? onTone.withValues(alpha: 0.6) : c.fgMuted) : (accent ? onTone : (widget.color ?? c.fg));
    final button = Glass(
      circle: true,
      tone: widget.tone,
      content: GlassContent.icons,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: widget.onPressed,
          onHighlightChanged: _set,
          splashColor: (accent ? onTone : c.fg).withValues(alpha: 0.10),
          highlightColor: (accent ? onTone : c.fg).withValues(alpha: 0.06),
          child: SizedBox.square(dimension: widget.size, child: Center(child: Icon(widget.icon, size: widget.iconSize, color: iconColor))),
        ),
      ),
    );
    final body = SizedBox.square(
      dimension: widget.size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          AnimatedScale(scale: _down && !still ? GlassSpec.pressScale : 1, duration: still ? Duration.zero : GlassSpec.press, curve: Curves.easeOut, child: button),
          if (widget.badge > 0) PositionedDirectional(top: -6, start: -4, child: CountBadge(count: widget.badge)),
        ],
      ),
    );
    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.label,
      excludeSemantics: true,
      onTap: widget.onPressed,
      child: widget.tooltip ? Tooltip(message: widget.label, excludeFromSemantics: true, child: body) : body,
    );
  }
}

/// A count: 20 high, at least 20 wide, the accent with its own text; «99+» past 99 (the Kotlin app's `CountPill`).
class CountBadge extends ConsumerWidget {
  const CountBadge({super.key, required this.count, this.muted = false, this.cap = 99});

  final int count;
  final bool muted;

  /// Past this the badge says «cap+» (the tab bar's is 9, as Kotlin's).
  final int cap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zkTheme.colors;
    return Container(
      height: 20,
      constraints: const BoxConstraints(minWidth: 20),
      padding: const EdgeInsets.symmetric(horizontal: 6),
      alignment: Alignment.center,
      decoration: BoxDecoration(color: muted ? c.surface2 : c.accent, borderRadius: BorderRadius.circular(10)),
      child: Text(count > cap ? '$cap+' : '$count', style: TextStyle(fontSize: 12, height: 1.1, fontWeight: FontWeight.w600, color: muted ? c.fgMuted : c.accentFg)),
    );
  }
}

/// A pill of glass holding a row of things (the header's picture and name; the call buttons that share one pill; the folders).
class GlassPill extends StatelessWidget {
  const GlassPill({super.key, required this.children, this.padding = const EdgeInsets.all(2), this.spacing = 0, this.height = GlassSpec.button, this.content = GlassContent.words});

  final List<Widget> children;
  final EdgeInsetsGeometry padding;
  final double spacing;
  final double height;

  /// A pill of icons only (the call buttons) may be clearer glass than one with words.
  final GlassContent content;

  @override
  Widget build(BuildContext context) => Glass(
        radius: height / 2,
        padding: padding,
        content: content,
        child: SizedBox(
          height: height - padding.vertical,
          child: Row(mainAxisSize: MainAxisSize.min, spacing: spacing, children: children),
        ),
      );
}

/// An icon inside a pill, without a glass of its own: a 40 target (the pill's 2 points around it take no tap). ⚠️ Under the 44 of a round
/// button. 🔧 Pills 48 high with 44 icons, on every screen with a pill, in a step of its own (`docs/flutter/GLASS.md`).
class PillIcon extends ConsumerWidget {
  const PillIcon({super.key, required this.icon, required this.label, required this.onPressed, this.color, this.size = 40, this.iconSize = 22});

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final Color? color;
  final double size;
  final double iconSize;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zkTheme.colors;
    return Semantics(
      button: true,
      enabled: onPressed != null,
      label: label,
      excludeSemantics: true,
      onTap: onPressed,
      child: Tooltip(
        message: label,
        excludeFromSemantics: true,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onPressed,
            splashColor: c.fg.withValues(alpha: 0.10),
            highlightColor: c.fg.withValues(alpha: 0.06),
            child: SizedBox.square(dimension: size, child: Center(child: Icon(icon, size: iconSize, color: onPressed == null ? c.fgMuted : (color ?? c.fg)))),
          ),
        ),
      ),
    );
  }
}
