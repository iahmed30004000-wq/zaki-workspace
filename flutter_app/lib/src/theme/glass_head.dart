import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../i18n/i18n.dart';
import 'glass.dart';
import 'zk_theme.dart';

/// Material's bar marked its title as the page's name on Android (TalkBack says it when the page opens, and it is a heading); the heads that took
/// its place mark theirs the same way, on the same systems.
bool? namesPage(BuildContext context) => switch (Theme.of(context).platform) {
      TargetPlatform.android || TargetPlatform.fuchsia || TargetPlatform.linux || TargetPlatform.windows => true,
      TargetPlatform.iOS || TargetPlatform.macOS => null,
    };

/// The head of a page that was opened from another — one task, one project, one board (docs/flutter/GLASS.md): the way back in a round glass button
/// at the start, the page's name in ONE pill of glass with what it belongs to under it, and the page's own buttons in round glass at the end — the
/// conversation's header, without an app bar. What scrolls passes under its glass.
class GlassPageHead extends ConsumerWidget {
  const GlassPageHead({super.key, required this.backKey, required this.onBack, this.title, this.sub, this.identityKey, this.subKey, this.actions = const <Widget>[]});

  final Key backKey;
  final VoidCallback onBack;

  /// The page's name; null while the page is still loading — the pill is not drawn, its room is kept.
  final String? title;

  /// What the page belongs to («في لوحة المبيعات», the project of a board, the space of a project); nothing when it is empty.
  final String? sub;
  final Key? identityKey;
  final Key? subKey;

  /// Round glass buttons, after the pill.
  final List<Widget> actions;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    final name = title;
    final under = sub;
    return Row(
      children: <Widget>[
        GlassButton(key: backKey, icon: Icons.arrow_back_rounded, label: tr('chatc.back'), onPressed: onBack),
        const SizedBox(width: 6),
        Expanded(
          child: name == null
              ? const SizedBox(height: GlassSpec.button)
              : Glass(
                  key: identityKey,
                  radius: GlassSpec.button / 2,
                  child: Padding(
                    padding: const EdgeInsetsDirectional.fromSTEB(16, 4, 16, 4),
                    // at least the buttons' height, and taller with large letters: what it belongs to is never cut
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: GlassSpec.button - 8),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Semantics(
                            container: true,
                            header: true,
                            namesRoute: namesPage(context),
                            child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 15.5, height: 1.2, fontWeight: FontWeight.w600, color: c.fg)),
                          ),
                          if (under != null && under.isNotEmpty)
                            Text(under, key: subKey, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, height: 1.2, color: c.fgMuted)),
                        ],
                      ),
                    ),
                  ),
                ),
        ),
        for (final action in actions) ...<Widget>[const SizedBox(width: 6), action],
      ],
    );
  }
}

/// The head of a list — the chat list's: the way back when the list was opened from another page (round glass, at the start), the title with
/// what it belongs to after a dot («المشاريع · المبيعات»), and ONE glass pill with the list's own buttons (the filter, the search, …) at the end.
/// While the list is searched its field takes the place of the title and the pill, and the way back stays where it was ([search],
/// `GlassListSearch`). Without a pill or a way back it is a place's title («المزيد»), on the same line as the others.
class GlassListHead extends ConsumerWidget {
  const GlassListHead({super.key, this.backKey, this.onBack, this.titleKey, required this.title, this.sub, this.pill = const <Widget>[], this.search});

  final Key? backKey;

  /// The way back; none on a place of the bar.
  final VoidCallback? onBack;
  final Key? titleKey;
  final String title;

  /// What the list belongs to (a space); nothing when it is empty.
  final String? sub;

  /// The list's own buttons, in one glass pill.
  final List<Widget> pill;

  /// The search field while the list is searched: in the place of the title and the pill, after the way back.
  final Widget? search;

  /// The title is never cut: it takes up to [titleLines] lines on a narrow phone («مكتبة مساحة العمل» beside the way back and the pill of a phone
  /// 320 wide), breaking between its words, and grows with the phone's letters no further than [titleScale] (`GlassSpec.titleScale`). A word
  /// wider than the line is never broken: the title is drawn a little smaller until it fits whole («الإشعارات» beside the way back and a pill
  /// of three on a phone 320 wide, [wordsFit]). A title that fills its room keeps 6 points from the pill: one that would touch it takes one more
  /// line («مكتبة مساحة» and «العمل» on a phone 360 wide). Measured with the real fonts in `test/golden/head_fit_test.dart`.
  static const int titleLines = 3;
  static const double titleScale = GlassSpec.titleScale;

  /// How small the title may be drawn so that what it belongs to (a space's name, the people's own words) stays whole, as a part of the size the
  /// person's letters give it: no smaller than three quarters of that, so a reader of large letters never gets less than the usual size. A name
  /// longer than the line even there is broken. The title's own words are never broken, at any size.
  static const double minFit = 0.75;

  /// The largest letter scale, no larger than [titleScale], at which the text engine breaks no run of [own] (the title alone), and no run of
  /// [all] (the title with what it belongs to) either unless that would take the scale below [floor]. Both are the spans the title is drawn
  /// from, with the phone's bold letters when it asks for them: [TextPainter.minIntrinsicWidth] is the widest run the engine cannot break (a
  /// hyphen breaks a name, a no-break space does not). Text grows with its size near enough in proportion: the scale found is measured again
  /// and stepped down until the widest run fits.
  static double wordsFit(BuildContext context, double width, InlineSpan own, [InlineSpan? all, double floor = minFit]) {
    if (!width.isFinite || width <= 0) return titleScale;
    final direction = Directionality.of(context);
    final locale = Localizations.maybeLocaleOf(context);
    double fitOf(InlineSpan span) {
      double widestAt(double scale) {
        final painter = TextPainter(text: span, textDirection: direction, locale: locale, textScaler: TextScaler.linear(scale))..layout();
        final widest = painter.minIntrinsicWidth;
        painter.dispose();
        return widest;
      }

      final widest = widestAt(titleScale);
      if (widest <= width) return titleScale;
      var scale = titleScale * width / widest;
      for (var step = 0; step < 8 && widestAt(scale) > width; step++) {
        scale *= 0.97;
      }
      return scale;
    }

    final alone = fitOf(own);
    return all == null ? alone : math.max(fitOf(all), math.min(floor, alone));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    final back = onBack;
    final under = sub;
    final field = search;
    final big = TextStyle(fontSize: 26, height: 1.2, fontWeight: FontWeight.w700, color: c.fg);
    final small = TextStyle(fontSize: 15, height: 1.2, color: c.fgMuted);
    // as tall as a round glass button with or without a pill: every place's title stands on the same line
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: GlassSpec.button),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          if (back != null) ...<Widget>[
            GlassButton(key: backKey, icon: Icons.arrow_back_rounded, label: tr('chatc.back'), onPressed: back),
            const SizedBox(width: 10),
          ] else if (field == null)
            // the title starts where the chat list's does; a field without a way back spans the line
            const SizedBox(width: 8),
          if (field != null)
            Expanded(child: field)
          else
            Expanded(
              // the page's name, heard as its name (`namesPage`)
              child: Semantics(container: true, header: true, namesRoute: namesPage(context), child: LayoutBuilder(
                builder: (context, room) {
                  // measured on the spans the text below is drawn from: its default style, made bold when the phone asks for bold letters
                  // (`Text` does the same), under which the title and what it belongs to keep their own styles
                  var drawn = DefaultTextStyle.of(context).style;
                  if (MediaQuery.boldTextOf(context)) drawn = drawn.merge(const TextStyle(fontWeight: FontWeight.bold));
                  final own = TextSpan(style: drawn, children: <InlineSpan>[TextSpan(text: title, style: big)]);
                  final hasSub = under != null && under.isNotEmpty;
                  // the size the person's letters give the title, up to the limit: a name is kept whole down to three quarters of it
                  final reader = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: titleScale).scale(big.fontSize!) / big.fontSize!;
                  final all = hasSub ? TextSpan(style: drawn, children: <InlineSpan>[TextSpan(children: <InlineSpan>[TextSpan(text: title, style: big), TextSpan(text: ' · $under', style: small)])]) : null;
                  final fit = wordsFit(context, room.maxWidth, own, all, minFit * reader);
                  // the title's first line stands on the line of the round buttons; a title of two or three lines goes down from there and the
                  // buttons do not move (the search, one line, opens without moving the way back)
                  final firstLine = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: fit).scale(big.fontSize!) * big.height!;
                  return Padding(
                    padding: EdgeInsets.only(top: math.max(0.0, (GlassSpec.button - firstLine) / 2)),
                    child: MediaQuery.withClampedTextScaling(
                      maxScaleFactor: fit,
                      // a plain text when nothing follows the title (what «مهامي»'s own test reads)
                      child: !hasSub
                          ? Text(title, key: titleKey, maxLines: titleLines, overflow: TextOverflow.ellipsis, style: big)
                          : Text.rich(
                              TextSpan(children: <InlineSpan>[TextSpan(text: title, style: big), TextSpan(text: ' · $under', style: small)]),
                              key: titleKey,
                              maxLines: titleLines,
                              overflow: TextOverflow.ellipsis,
                            ),
                    ),
                  );
                },
              )),
            ),
          // a breath between a title that fills its room and the pill (the way back keeps its own)
          if (field == null && pill.isNotEmpty) ...<Widget>[const SizedBox(width: 6), GlassPill(content: GlassContent.icons, children: pill)],
        ],
      ),
    );
  }
}

/// A glass head in the place of Material's app bar (step 7e): the pages opened from «المزيد» keep their `Scaffold`, its body, its refresh and its
/// floating button, and swap `AppBar` for this — [GlassListHead] on a list, [GlassPageHead] on one thing opened from a list. The head stands under
/// the phone's status bar on the page's own surface and takes the height it needs, taller with large letters; the page starts under it.
class GlassHeadBar extends StatelessWidget implements PreferredSizeWidget {
  const GlassHeadBar({super.key, required this.head});

  final Widget head;

  /// The most the head may take: `Scaffold` lays its bar out loosely up to this, and the head's own height is what the page starts under.
  @override
  Size get preferredSize => const Size.fromHeight(240);

  @override
  Widget build(BuildContext context) => SafeArea(bottom: false, child: Padding(padding: const EdgeInsets.fromLTRB(8, 6, 8, 6), child: head));
}

/// Opens [items] as a menu at [anchor] — what `PopupMenuButton` does, for a round glass button that opens a menu («⋯» of one customer): under the
/// button when the theme says so, as every menu of the app opens (step 7g). The chosen value, or null when the menu is closed without a choice.
Future<T?> showMenuAt<T>(BuildContext anchor, List<PopupMenuEntry<T>> items) {
  final button = anchor.findRenderObject()! as RenderBox;
  final overlay = Navigator.of(anchor).overlay!.context.findRenderObject()! as RenderBox;
  final down = PopupMenuTheme.of(anchor).position == PopupMenuPosition.under ? Offset(0, button.size.height) : Offset.zero;
  final at = Rect.fromPoints(button.localToGlobal(down, ancestor: overlay), button.localToGlobal(button.size.bottomRight(down), ancestor: overlay));
  return showMenu<T>(context: anchor, position: RelativeRect.fromRect(at, Offset.zero & overlay.size), items: items);
}

/// A menu's line that deletes something: its words in the danger colour, as the site's `tone="danger"` (`dropdown-menu.tsx`; 4.5:1 or more on
/// surface-1 in all eight themes, `test/floating_test.dart`; 6:1 at the lowest today).
PopupMenuItem<T> dangerMenuItem<T>({Key? key, required T value, required String label}) => PopupMenuItem<T>(
      key: key,
      value: value,
      child: Builder(builder: (context) => Text(label, style: TextStyle(color: Theme.of(context).colorScheme.error))),
    );
