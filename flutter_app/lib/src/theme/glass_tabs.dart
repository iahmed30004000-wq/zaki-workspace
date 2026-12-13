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

  /// A place of the floating bar: its height and corner, the bar's corner and padding, its distance from the screen's edges, its widest.
  static const double barTab = 48;
  static const double barTabRadius = 16;
  static const double barRadius = 24;
  static const double barPadding = 4;
  static const double barSide = 12;
  static const double barBottom = 8;
  static const double barMaxWidth = 448;

  /// A press shrinks a place to this (none under reduced motion).
  static const double pressScale = 0.95;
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

/// One place of the floating bar.
typedef BarPlace = ({Key key, String label, IconData icon, IconData selectedIcon, int badge});

/// The floating tab bar of «شكل تيليجرام» in glass (Kotlin's `FloatingTabBar`, the site's `telegram-tab-bar.tsx`): one pill of glass above the system's
/// bar — 12 from the sides, 8 from the bottom, at most 448 wide — with what scrolls behind it frosted. Each place is 48 high: its icon over its name; the
/// chosen one is a solid capsule of the accent at 15% with the accent on it; a count on the icon's top end corner, «9+» past nine; a press shrinks a
/// place a little.
class GlassTabBar extends StatelessWidget {
  const GlassTabBar({super.key, required this.places, required this.index, required this.onPick});

  final List<BarPlace> places;
  final int index;
  final ValueChanged<int> onPick;

  /// The height the bar takes above the system's own bar.
  static const double height = TabSpec.barTab + 2 * TabSpec.barPadding + TabSpec.barBottom;

  @override
  Widget build(BuildContext context) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(TabSpec.barSide, 0, TabSpec.barSide, TabSpec.barBottom),
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: TabSpec.barMaxWidth),
              child: Glass(
                radius: TabSpec.barRadius,
                padding: const EdgeInsets.all(TabSpec.barPadding),
                child: Row(spacing: 2, children: <Widget>[
                  for (var i = 0; i < places.length; i++) Expanded(child: _BarTab(place: places[i], selected: i == index, onTap: () => onPick(i))),
                ]),
              ),
            ),
          ),
        ),
      );
}

class _BarTab extends ConsumerStatefulWidget {
  const _BarTab({required this.place, required this.selected, required this.onTap});

  final BarPlace place;
  final bool selected;
  final VoidCallback onTap;

  @override
  ConsumerState<_BarTab> createState() => _BarTabState();
}

class _BarTabState extends ConsumerState<_BarTab> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final c = ref.zk;
    final p = widget.place;
    final selected = widget.selected;
    final chosen = selectionOn(c, c.surface1);
    final ink = selected ? chosen.ink : c.fgMuted;
    final still = MediaQuery.disableAnimationsOf(context);
    final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(TabSpec.barTabRadius));
    return Semantics(
      key: p.key,
      button: true,
      selected: selected,
      label: p.label,
      value: p.badge > 0 ? '${p.badge}' : null,
      excludeSemantics: true,
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _down && !still ? TabSpec.pressScale : 1,
        duration: still ? Duration.zero : GlassSpec.press,
        curve: Curves.easeOut,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            customBorder: shape,
            onTap: widget.onTap,
            onHighlightChanged: (down) => setState(() => _down = down),
            splashColor: c.fg.withValues(alpha: 0.08),
            highlightColor: Colors.transparent,
            child: Ink(
              decoration: ShapeDecoration(shape: shape, color: selected ? chosen.fill : null),
              child: SizedBox(
                height: TabSpec.barTab,
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: <Widget>[
                  SizedBox(
                    width: 40,
                    height: 24,
                    child: Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: <Widget>[
                      Icon(selected ? p.selectedIcon : p.icon, size: 22, color: ink),
                      if (p.badge > 0) PositionedDirectional(top: -4, end: -6, child: CountBadge(count: p.badge, cap: 9)),
                    ]),
                  ),
                  const SizedBox(height: 2),
                  Text(p.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, height: 1.2, fontWeight: selected ? FontWeight.w600 : FontWeight.w400, color: ink)),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
