import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../i18n/i18n.dart';
import '../../theme/glass.dart';
import '../../theme/palettes.g.dart';
import '../../theme/zk_theme.dart';
import '../work_models.dart';
import 'work_widgets.dart';

/// The numbers of «المهمّة الجاية» (the site's Today strip, src/components/today/today-hero.tsx, on a phone).
abstract final class HeroLook {
  /// The dusk scene of «ليل» and «نهار» (public/brand/hero/workspace-dusk.svg, cut by scripts/make-flutter-art.mjs) and its own proportions.
  static const String scene = 'assets/brand/dusk.png';
  static const double sceneAspect = 2;

  /// How much of the scene the glass panel covers: the road runs into it, the star stays above it.
  static const double overlap = 56;

  /// The panel's distance from the card's edges (the site's `p-3`), its corner (`rounded-xl`) and its inner padding (`px-4 py-3`).
  static const double inset = 12;
  static const double panelRadius = 12;
  static const EdgeInsets panelPadding = EdgeInsets.symmetric(horizontal: 16, vertical: 12);

  /// The ribbon «المهمّة الجاية»: skewed as the site's `.zk-ribbon` (`skewX(-14deg)`, its words straightened back).
  static const double ribbonSkew = -14 * math.pi / 180;

  /// The buttons: the site's `min-h-11` and `rounded-lg`.
  static const double button = 44;
  static const double buttonRadius = 8;
}

/// «المهمّة الجاية» — the top of «اليوم» in the shape of «نجمة وطريق»: the one task to do next, with «ابدأ المهمّة» (its page) and «خلّصتها».
/// With nothing due the card says so in the site's words.
///
/// On «ليل» and «نهار» the card wears the project's dusk scene at its own proportions across its top — the star on the horizon, the road leading to
/// it — and everything read or pressed sits on ONE glass panel that the road runs into (the site's rule: the words and the buttons are inside the
/// panel, never on the picture). The panel carries only the text and the quiet text, which glass keeps at 4.5:1 over anything; the ribbon, the
/// priority and the two buttons are solid, each in colours the palette gate measured on their own fill. The other themes are flat (D1): the same
/// card on `surface-1`, no picture and no glass. The picture is not read aloud and catches no tap.
class TodayHero extends ConsumerWidget {
  const TodayHero({super.key, required this.mission, required this.onOpen, required this.onDone, this.canAdd = false});

  final TodayTask? mission;

  /// «مهمة جديدة» stands on the screen: the empty card points to it (on the site it points to the form under the card); without it the card only
  /// says the day is free.
  final bool canAdd;
  final VoidCallback onOpen;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.zkTheme;
    final c = t.colors;
    final content = _content(context, c);
    final radius = BorderRadius.circular(t.cardRadius);
    return Container(
      key: const Key('today-mission'),
      decoration: BoxDecoration(
        color: c.surface1,
        borderRadius: radius,
        border: Border.all(color: c.border),
        boxShadow: <BoxShadow>[for (final s in t.cardShadow) BoxShadow(color: s.color, offset: Offset(s.dx, s.dy), blurRadius: s.blur, spreadRadius: s.spread)],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: !t.dusk
            ? Padding(key: const Key('mission-flat'), padding: HeroLook.panelPadding.add(const EdgeInsets.all(4)), child: content)
            : LayoutBuilder(builder: (context, box) {
                final band = box.maxWidth / HeroLook.sceneAspect;
                // passthrough: the panel takes the card's width, not its words' width
                return Stack(fit: StackFit.passthrough, children: <Widget>[
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    height: band,
                    child: ExcludeSemantics(
                      child: IgnorePointer(child: Image.asset(HeroLook.scene, key: const Key('mission-scene'), fit: BoxFit.cover, filterQuality: FilterQuality.medium)),
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.fromLTRB(HeroLook.inset, math.max(HeroLook.inset, band - HeroLook.overlap), HeroLook.inset, HeroLook.inset),
                    child: Glass(key: const Key('mission-panel'), radius: HeroLook.panelRadius, padding: HeroLook.panelPadding, child: content),
                  ),
                ]);
              }),
      ),
    );
  }

  Widget _content(BuildContext context, ZkColors c) {
    final m = mission;
    if (m == null) {
      return Text(tr(canAdd ? 'appshell.today.mission_empty' : 'today.empty.title'), key: const Key('mission-empty'), style: TextStyle(fontSize: 14, height: 1.7, color: c.fgMuted));
    }
    final where = <String>[m.projectName, m.dueLabel ?? ''].where((s) => s.isNotEmpty).join(' · ');
    // the theme's own button words (its font), at the site's size: a bare TextStyle would drop the font and draw boxes for Arabic
    final label = Theme.of(context).textTheme.labelLarge?.copyWith(fontSize: 14, fontWeight: FontWeight.w600);
    final marked = m.priority == 'URGENT' || m.priority == 'HIGH';
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
      _Ribbon(text: tr('today.mission.ribbon')),
      const SizedBox(height: 10),
      Text(
        m.title,
        key: const Key('mission-title'),
        maxLines: 3,
        overflow: TextOverflow.ellipsis,
        style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontSize: 22, height: 1.35, fontWeight: FontWeight.w700, color: c.fg),
      ),
      if (where.isNotEmpty || marked)
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: <Widget>[
            if (where.isNotEmpty) Text(where, key: const Key('mission-where'), style: TextStyle(fontSize: 14, height: 1.6, color: c.fgMuted)),
            if (marked) _PriorityMark(text: m.priorityLabel.isNotEmpty ? m.priorityLabel : priorityText(m.priority), color: m.priority == 'URGENT' ? c.danger : c.warn),
          ]),
        ),
      const SizedBox(height: 12),
      Wrap(spacing: 8, runSpacing: 8, children: <Widget>[
        FilledButton(
          key: const Key('mission-start'),
          style: FilledButton.styleFrom(
            minimumSize: const Size(0, HeroLook.button),
            padding: const EdgeInsets.symmetric(horizontal: 20),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(HeroLook.buttonRadius)),
            textStyle: label,
          ),
          onPressed: onOpen,
          child: Text(tr('today.mission.start')),
        ),
        if (m.editable)
          // the site's `aria-label`: a reader hears which task is finished, not «خلّصتها» alone. Its own node (container): without it the label
          // and the tap would melt into the card's, and the whole card would be read as one button
          Semantics(
            container: true,
            label: tr('today.mission.done_aria', <String, Object?>{'title': m.title}),
            button: true,
            enabled: true,
            excludeSemantics: true,
            onTap: onDone,
            child: OutlinedButton.icon(
              key: const Key('mission-done'),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(0, HeroLook.button),
                padding: const EdgeInsets.symmetric(horizontal: 16),
                // solid, not glass: the gold of the tick keeps 3:1 on surface-1 in every theme (the palette gate), not on glass
                backgroundColor: c.surface1,
                foregroundColor: c.fg,
                side: BorderSide(color: c.accent2),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(HeroLook.buttonRadius)),
                textStyle: label,
              ),
              onPressed: onDone,
              icon: Icon(Icons.check_rounded, size: 18, color: c.accent2),
              label: Text(tr('today.mission.done')),
            ),
          ),
      ]),
    ]);
  }
}

/// The skewed gold ribbon over the mission (`.zk-ribbon`): `accent-2` with the `scrim` colour on it (4.5:1 by the palette gate), its words upright.
class _Ribbon extends ConsumerWidget {
  const _Ribbon({required this.text});
  final String text;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    return Transform(
      key: const Key('mission-ribbon'),
      alignment: Alignment.center,
      transform: Matrix4.skewX(HeroLook.ribbonSkew),
      child: DecoratedBox(
        decoration: BoxDecoration(color: c.accent2, borderRadius: BorderRadius.circular(3)),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
          child: Transform(
            alignment: Alignment.center,
            transform: Matrix4.skewX(-HeroLook.ribbonSkew),
            child: Text(text, style: TextStyle(fontSize: 14, height: 1.5, fontWeight: FontWeight.w700, color: c.scrim)),
          ),
        ),
      ),
    );
  }
}

/// «عاجلة» / «عالية» beside the mission's place: the status colour on a solid `surface-2` capsule (5:1 or more in every theme), never on the glass.
class _PriorityMark extends ConsumerWidget {
  const _PriorityMark({required this.text, required this.color});
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    return DecoratedBox(
      key: const Key('mission-priority'),
      decoration: BoxDecoration(color: c.surface2, borderRadius: BorderRadius.circular(999), border: Border.all(color: color.withValues(alpha: 0.4))),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
        child: Text(text, style: TextStyle(fontSize: 12, height: 1.5, fontWeight: FontWeight.w500, color: color)),
      ),
    );
  }
}
