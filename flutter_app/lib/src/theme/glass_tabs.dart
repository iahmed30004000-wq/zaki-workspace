import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'glass.dart';
import 'zk_theme.dart';

/// The numbers of the tabs: Kotlin's `PillStrip` / `PillTab` and `FloatingTabBar`, measured from the site (px → dp 1:1).
abstract final class TabSpec {
  /// A tab of the strip: its height, the pill's padding around the tabs and the gap between them.
  static const double stripTab = 40;
  static const double stripPadding = 3;
  static const double stripGap = 2;

  /// A place of the bottom bar (the site's `bottom-nav.tsx`, 360 and up): its cell 56 high, the icon's pill 48×28 (the accent at 15% when chosen), the
  /// icon 20, the name 12 under it 4 below; the bar is a flat strip the width of the screen on `surface-1`, a 1 hairline over it, no corner, no gap.
  static const double barTab = 56;
  static const double barBorder = 1;
  static const double barPillWidth = 48;
  static const double barPillHeight = 28;
  static const double barIcon = 20;
  static const double barGap = 4;

  /// The most the bar's names grow with the person's letters: 28 + 4 + 12 × 1.2 × this fit the cell's 56.
  static const double barLabelScale = 1.5;
}

/// The folder strip of «شكل تيليجرام» in glass (Kotlin's `PillStrip`): ONE pill of glass at the start of the line holding the tabs, scrolling
/// sideways when they do not fit.
class GlassTabStrip extends StatelessWidget {
  const GlassTabStrip({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Align(
        alignment: AlignmentDirectional.centerStart,
        child: Glass(
          radius: (TabSpec.stripTab + 2 * TabSpec.stripPadding) / 2,
          padding: const EdgeInsets.all(TabSpec.stripPadding),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(mainAxisSize: MainAxisSize.min, spacing: TabSpec.stripGap, children: children),
          ),
        ),
      );
}

/// One tab of the strip: 14 high words; the chosen one is a solid capsule of the accent at 15% with the accent's own words ([selectionOn] on
/// surface-1), the others the quiet text on the glass; a count beside the words (the accent on the chosen tab, quiet on the others).
class GlassTab extends ConsumerWidget {
  const GlassTab({super.key, required this.label, required this.selected, required this.onTap, this.count = 0});

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final int count;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    final chosen = selectionOn(c, c.surface1);
    final ink = selected ? chosen.ink : c.fgMuted;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          splashColor: c.fg.withValues(alpha: 0.10),
          highlightColor: c.fg.withValues(alpha: 0.06),
          child: Ink(
            decoration: ShapeDecoration(shape: const StadiumBorder(), color: selected ? chosen.fill : null),
            child: SizedBox(
              height: TabSpec.stripTab,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(mainAxisSize: MainAxisSize.min, spacing: 6, children: <Widget>[
                  Text(label, maxLines: 1, style: TextStyle(fontSize: 14, height: 1.2, fontWeight: selected ? FontWeight.w600 : FontWeight.w400, color: ink)),
                  if (count > 0) CountBadge(count: count, muted: !selected),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// One place of the bottom bar.
typedef BarPlace = ({Key key, String label, IconData icon, IconData selectedIcon, int badge});

/// The bottom bar as the site draws it on a phone (`src/components/shell/bottom-nav.tsx`): a flat strip the width of the screen on `surface-1` with a
/// hairline over it, the places side by side and equal, each 56 high — an icon in a 48×28 pill over its name; the chosen one has the pill filled with
/// the accent at 15% and the accent on the icon, and its name in the text colour, semibold; the others the quiet colour; a count on the pill's top end
/// corner, «9+» past nine. The system's own bar is added under it (the bar is as tall as [height] plus that).
class GlassTabBar extends ConsumerWidget {
  const GlassTabBar({super.key, required this.places, required this.index, required this.onPick});

  final List<BarPlace> places;
  final int index;
  final ValueChanged<int> onPick;

  /// The height the bar takes above the system's own bar.
  static const double height = TabSpec.barTab + TabSpec.barBorder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    // a Container, not a DecoratedBox: the border takes its 1 of the bar's height, as the site's `border-t` does
    return Container(
      decoration: BoxDecoration(color: c.surface1, border: Border(top: BorderSide(color: c.border, width: TabSpec.barBorder))),
      child: SafeArea(
        top: false,
        child: Row(children: <Widget>[
          for (var i = 0; i < places.length; i++) Expanded(child: _BarTab(place: places[i], selected: i == index, onTap: () => onPick(i))),
        ]),
      ),
    );
  }
}

class _BarTab extends ConsumerWidget {
  const _BarTab({required this.place, required this.selected, required this.onTap});

  final BarPlace place;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    final chosen = selectionOn(c, c.surface1);
    return Semantics(
      key: place.key,
      button: true,
      selected: selected,
      label: place.label,
      value: place.badge > 0 ? '${place.badge}' : null,
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          splashColor: c.fg.withValues(alpha: 0.08),
          highlightColor: Colors.transparent,
          child: SizedBox(
            height: TabSpec.barTab,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: <Widget>[
                Ink(
                  width: TabSpec.barPillWidth,
                  height: TabSpec.barPillHeight,
                  decoration: ShapeDecoration(shape: const StadiumBorder(), color: selected ? chosen.fill : null),
                  child: Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: <Widget>[
                    Icon(selected ? place.selectedIcon : place.icon, size: TabSpec.barIcon, color: selected ? chosen.ink : c.fgMuted),
                    if (place.badge > 0) PositionedDirectional(top: 0, end: 4, child: CountBadge(count: place.badge, cap: 9)),
                  ]),
                ),
                const SizedBox(height: TabSpec.barGap),
                // the cell is a fixed 56 (the content is padded by it): the name grows with the person's letters only as far as it fits under the pill
                MediaQuery.withClampedTextScaling(
                  maxScaleFactor: TabSpec.barLabelScale,
                  // a name wider than its cell shrinks to fit it, never cut with dots
                  child: FittedBox(fit: BoxFit.scaleDown, child: Text(place.label, maxLines: 1, style: TextStyle(fontSize: 12, height: 1.2, fontWeight: selected ? FontWeight.w600 : FontWeight.w400, color: selected ? c.fg : c.fgMuted))),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
