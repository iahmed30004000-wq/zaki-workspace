import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../i18n/i18n.dart';
import '../../theme/zk_theme.dart';
import '../chat_models.dart';
import 'message_sheet.dart';

/// THE MESSAGE MENU AS THE SITE'S PHONE HAS IT (`src/components/chat/v2/menu/message-overlay.tsx`, the rules in `src/lib/chat/v2/menu/phone-menu.ts`):
/// the chat dims, the pressed message stays lit, a bar of seven reactions and «⌄» grows above it and a short menu (رد · نسخ · تحويل · تثبيت · تعديل · حذف and
/// «المزيد») grows under it; «المزيد» turns the same panel into the rest of the list with «رجوع» on top and «حذف عندي» at its foot.
///
/// What is on offer is the site's registry (`src/components/chat/message/message-menu-registry.ts`, `V2_MENU_ORDER`), read by [messageMenuEntries]; this file
/// only draws it and places it ([placeOverlay] is `placeOverlay` of the site, line for line). The numbers of the motion are the site's `TG_MOTION`
/// (`src/lib/chat/v2/phone/motion.ts`; `tests/flutter-message-overlay.test.ts` fails when they differ).

/// `TG_MOTION.messageDimMs` / `messageMenuMs`: the dim fades in 140 ms, the bar and the menu grow in 150.
const int overlayDimMs = 140;
const int overlayMenuMs = 150;

/// The six + the seventh: the site's `SEVENTH` then its `QUICK_PALETTE` (the first of them that is not one of the person's six). `tests/flutter-message-overlay.test.ts`
/// fails when this list is not the site's.
const List<String> overlaySeventhPool = <String>['🙏', '👏', '😍', '💯', '🤔', '😢', '⭐', '👌', '👍', '❤️', '😂', '🎉', '🔥', '👀', '😮', '✅', '😎', '🤝', '💪', '🚀', '😅', '🙌'];

/// The site's `sevenReactions`: the person's quick reactions and a seventh that is not among them.
List<String> sevenReactions(List<String> quick) {
  for (final e in overlaySeventhPool) {
    if (!quick.contains(e)) return <String>[...quick, e];
  }
  return List<String>.of(quick);
}

/// Where a panel goes and the point it grows from (in its own box).
class PlacedPanel {
  const PlacedPanel({required this.top, required this.left, required this.originX, required this.originY, this.maxHeight = double.infinity});
  final double top;
  final double left;
  final double originX;
  final double originY;
  final double maxHeight;
}

const double _edge = 8;

/// Android keeps the menu 6 from the side of the screen (spec M-28); top and bottom keep 8.
const double _edgeX = 6;
const double _gap = 8;

double _clamp(double value, double min, double max) => math.min(math.max(value, min), math.max(min, max));

/// The site's `placeOverlay`: the bar goes above the message and the menu under it; both stay on the screen — near the top the bar stops at the edge and the menu follows
/// under it, near the bottom both move up (over the message, as Telegram's do), the bar always above the menu; a menu with no room gets `maxHeight` and scrolls.
/// [alignLeft] is the side of the bubble the panels hang from (the site: `align`).
({PlacedPanel bar, PlacedPanel menu}) placeOverlay({
  required Rect anchor,
  required Size viewport,
  required Size bar,
  required Size menu,
  required bool alignLeft,
  Offset? tap,
  double insetTop = 0,
  double insetBottom = 0,
}) {
  final minTop = _edge + insetTop;
  final maxBottom = viewport.height - _edge - insetBottom;
  double leftFor(double width) => _clamp(alignLeft ? anchor.left : anchor.left + anchor.width - width, _edgeX, viewport.width - _edgeX - width);

  // above the message, but never so low that the two do not fit between the bar and the bottom of the screen
  final barTop = _clamp(anchor.top - _gap - bar.height, minTop, maxBottom - bar.height - _gap - menu.height);
  final underBar = barTop + bar.height + _gap;
  final wanted = math.max(anchor.bottom + _gap, underBar);
  final menuTop = _clamp(math.min(wanted, maxBottom - menu.height), underBar, wanted);
  final barLeft = leftFor(bar.width);
  final menuLeft = leftFor(menu.width);
  double originX(double left, double width) => _clamp((tap != null ? tap.dx : anchor.left + anchor.width / 2) - left, 0, width);

  return (
    bar: PlacedPanel(top: barTop, left: barLeft, originX: originX(barLeft, bar.width), originY: bar.height),
    menu: PlacedPanel(top: menuTop, left: menuLeft, originX: originX(menuLeft, menu.width), originY: 0, maxHeight: math.max(maxBottom - menuTop, 0)),
  );
}

/// What this person may do here, from the conversation's header (`me`) and the screen: the same facts the site feeds its registry.
class MessageMenuOffer {
  const MessageMenuOffer({required this.canPost, required this.canModerate, required this.canForward, this.canRemind = false, this.canMustRead = false, this.isDm = false});
  final bool canPost;
  final bool canModerate;

  /// Not in silent oversight (a forward, a selection).
  final bool canForward;
  final bool canRemind;
  final bool canMustRead;

  /// A direct chat: either of its two people may pin; in a group or a topic only a moderator.
  final bool isDm;
}

/// One row of the menu.
class MenuEntry {
  const MenuEntry({required this.action, required this.key, required this.icon, required this.labelKey, this.danger = false});
  final MessageAction action;
  final String key;
  final IconData icon;
  final String labelKey;
  final bool danger;
}

/// The site's registry for the phone, split as `splitPhoneMenu` splits it: [main] is the spec's six in its order, [more] the rest in `V2_MENU_ORDER` (the «حذف عندي» row is
/// the panel's own, last).
({List<MenuEntry> main, List<MenuEntry> more}) messageMenuEntries(Message m, MessageMenuOffer o) {
  final hasText = (m.body ?? '').isNotEmpty;
  final text = m.kind == 'TEXT';
  final isGif = m.attachments.any((a) => a.isGif);
  final main = <MenuEntry>[
    if (o.canPost) const MenuEntry(action: MessageAction.reply, key: 'menu-reply', icon: Icons.reply, labelKey: 'tgmsg.menu.reply'),
    if (hasText) const MenuEntry(action: MessageAction.copy, key: 'menu-copy', icon: Icons.copy, labelKey: 'tgmsg.menu.copy'),
    if (o.canForward && m.kind != 'POLL' && m.kind != 'CHECKLIST') const MenuEntry(action: MessageAction.forward, key: 'menu-forward', icon: Icons.forward_rounded, labelKey: 'tgmsg.menu.forward'),
    if (o.isDm || o.canModerate)
      m.pinned
          ? const MenuEntry(action: MessageAction.unpin, key: 'menu-unpin', icon: Icons.push_pin_outlined, labelKey: 'tgmsg.menu.unpin')
          : const MenuEntry(action: MessageAction.pin, key: 'menu-pin', icon: Icons.push_pin, labelKey: 'tgmsg.menu.pin'),
    if (m.mine && o.canPost && text && hasText) const MenuEntry(action: MessageAction.edit, key: 'menu-edit', icon: Icons.edit, labelKey: 'tgmsg.menu.edit'),
    if (m.mine || o.canModerate) const MenuEntry(action: MessageAction.delete, key: 'menu-delete', icon: Icons.delete, labelKey: 'tgmsg.menu.delete', danger: true),
  ];
  final more = <MenuEntry>[
    const MenuEntry(action: MessageAction.copyLink, key: 'menu-copy-link', icon: Icons.link_rounded, labelKey: 'chatui.menu.copy_link'),
    if (o.canForward) const MenuEntry(action: MessageAction.select, key: 'menu-select', icon: Icons.check_circle_outline, labelKey: 'chatsel.menu.select'),
    if (isGif && o.canPost) const MenuEntry(action: MessageAction.saveGif, key: 'menu-save-gif', icon: Icons.bookmark_add_outlined, labelKey: 'gifs.menu_save'),
    if (o.canRemind) const MenuEntry(action: MessageAction.remind, key: 'menu-remind', icon: Icons.alarm_rounded, labelKey: 'chatc.menu.remind'),
    if (o.canModerate) const MenuEntry(action: MessageAction.note, key: 'menu-note', icon: Icons.sticky_note_2_outlined, labelKey: 'chatui.menu.note'),
    if (o.canMustRead && hasText && text) MenuEntry(action: MessageAction.mustRead, key: 'menu-must-read', icon: Icons.mark_chat_read_outlined, labelKey: m.mustReadOn ? 'mustread.menu.off' : 'mustread.menu.on'),
    if (m.mine && text && m.json['preview'] is Map) const MenuEntry(action: MessageAction.removePreview, key: 'menu-remove-preview', icon: Icons.link_off_rounded, labelKey: 'chatlp.menu_remove'),
  ];
  return (main: main, more: more);
}

/// The sizes of the site's overlay (a row `min-h-12` on a phone, the panel `w-56` with 8 of padding, the bar's buttons 38 with 6 around them).
const double menuRowHeight = 48;
const double menuWidth = 224;
const double _menuPad = 8;
const double _barButton = 38;
const double _barGap = 2;
const double _barPad = 6;

/// The bar's button size on a narrow phone: the eight share the width the site leaves (`max-w-[calc(100vw-1rem)]`), never under 30.
double barButtonSize(double viewportWidth) => math.max(30, math.min(_barButton, (viewportWidth - 16 - _barPad * 2 - _barGap * 7) / 8));

/// Opens the menu of [message] over the chat. [anchor] is where the bubble is on the screen, [tap] the finger. Returns what the person chose (a reaction or an action), or null.
Future<MessageChoice?> showMessageOverlay(
  BuildContext context, {
  required Message message,
  required Rect anchor,
  required MessageMenuOffer offer,
  Offset? tap,
}) {
  return Navigator.of(context).push<MessageChoice>(
    PageRouteBuilder<MessageChoice>(
      opaque: false,
      barrierDismissible: false,
      transitionDuration: const Duration(milliseconds: overlayMenuMs),
      reverseTransitionDuration: const Duration(milliseconds: overlayDimMs),
      pageBuilder: (ctx, animation, secondary) => _MessageOverlay(animation: animation, message: message, anchor: anchor, tap: tap, offer: offer),
    ),
  );
}

class _MessageOverlay extends ConsumerStatefulWidget {
  const _MessageOverlay({required this.animation, required this.message, required this.anchor, required this.tap, required this.offer});
  final Animation<double> animation;
  final Message message;
  final Rect anchor;
  final Offset? tap;
  final MessageMenuOffer offer;

  @override
  ConsumerState<_MessageOverlay> createState() => _MessageOverlayState();
}

class _MessageOverlayState extends ConsumerState<_MessageOverlay> {
  bool _more = false;

  void _pop([MessageChoice? choice]) => Navigator.of(context).pop(choice);

  @override
  Widget build(BuildContext context) {
    final c = ref.zk;
    final mq = MediaQuery.of(context);
    final reduced = mq.disableAnimations;
    final entries = messageMenuEntries(widget.message, widget.offer);
    // a person with none of the six (rare) gets the whole offer at once, never a menu of one «المزيد»
    final flat = entries.main.isEmpty;
    final hasMore = !flat;
    final showMore = flat || _more;
    final shown = flat ? entries.more : (_more ? entries.more : entries.main);
    // the panel: padding top and bottom + the rows («حذف عندي» on the flat and the «المزيد» views, «رجوع» or «المزيد» when there is a second view) + the one-pixel line under «رجوع» / over «المزيد»
    final menuHeight = _menuPad * 2 + (shown.length + (showMore ? 1 : 0) + (hasMore ? 1 : 0)) * menuRowHeight + (hasMore ? 1 : 0);

    final screen = Size(mq.size.width, mq.size.height - mq.viewInsets.bottom);
    final button = barButtonSize(screen.width);
    final seven = sevenReactions(quickReactions);
    final barSize = Size(8 * button + 7 * _barGap + _barPad * 2, button + _barPad * 2);
    // the panels hang from the outer edge of the bubble and grow toward the middle of the screen: a bubble on the left half → from its left edge, on the right half → from its right
    // edge (the site says it by who wrote it, `align: mine ? "right" : "left"`, because its own bubbles stand on the right; this app asks where the bubble really is)
    final alignLeft = widget.anchor.center.dx < screen.width / 2;
    final placed = placeOverlay(
      anchor: widget.anchor,
      viewport: screen,
      bar: barSize,
      menu: Size(menuWidth, menuHeight),
      alignLeft: alignLeft,
      tap: widget.tap,
      insetTop: mq.padding.top,
      insetBottom: mq.padding.bottom,
    );

    final dim = CurvedAnimation(parent: widget.animation, curve: Interval(0, overlayDimMs / overlayMenuMs, curve: Curves.easeOut), reverseCurve: Curves.easeIn);
    final grow = CurvedAnimation(parent: widget.animation, curve: Curves.linear);
    final mine = widget.message.reactions.where((r) => r.mine).map((r) => r.emoji).toSet();

    return Material(
      type: MaterialType.transparency,
      child: Stack(children: <Widget>[
        // the dim, with a hole where the pressed message is (it stays lit); a tap anywhere outside the panels closes
        Positioned.fill(
          child: GestureDetector(
            key: const Key('overlay-dim'),
            behavior: HitTestBehavior.opaque,
            onTap: _pop,
            child: FadeTransition(
              opacity: reduced ? const AlwaysStoppedAnimation<double>(1) : dim,
              child: CustomPaint(painter: _DimPainter(color: c.scrim.withValues(alpha: 0.35), hole: widget.anchor)),
            ),
          ),
        ),
        Positioned(
          key: const Key('overlay-bar'),
          top: placed.bar.top,
          left: placed.bar.left,
          width: barSize.width,
          height: barSize.height,
          child: _Grow(
            animation: grow,
            reduced: reduced,
            origin: Offset(placed.bar.originX, placed.bar.originY),
            size: barSize,
            overshoot: true,
            child: DecoratedBox(
              decoration: ShapeDecoration(color: c.surface1, shape: const StadiumBorder(), shadows: _shadow),
              child: Padding(
                padding: const EdgeInsets.all(_barPad),
                child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: <Widget>[
                  for (final e in seven)
                    InkResponse(
                      key: Key('react-$e'),
                      radius: button / 2 + 4,
                      onTap: () => _pop(MessageChoice.react(e)),
                      child: Container(
                        width: button,
                        height: button,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(shape: BoxShape.circle, color: mine.contains(e) ? c.accent.withValues(alpha: 0.2) : null),
                        child: Text(e, style: TextStyle(fontSize: 22 * button / _barButton, height: 1)),
                      ),
                    ),
                  InkResponse(
                    key: const Key('react-more'),
                    radius: button / 2 + 4,
                    onTap: () => _pop(const MessageChoice.action(MessageAction.reactMore)),
                    child: Container(width: button, height: button, alignment: Alignment.center, decoration: BoxDecoration(shape: BoxShape.circle, color: c.surface2), child: Icon(Icons.keyboard_arrow_down_rounded, size: 20, color: c.fgMuted)),
                  ),
                ]),
              ),
            ),
          ),
        ),
        Positioned(
          key: const Key('overlay-menu'),
          top: placed.menu.top,
          left: placed.menu.left,
          width: menuWidth,
          height: math.min(menuHeight, placed.menu.maxHeight),
          child: _Grow(
            animation: grow,
            reduced: reduced,
            origin: Offset(placed.menu.originX, placed.menu.originY),
            size: Size(menuWidth, math.min(menuHeight, placed.menu.maxHeight)),
            overshoot: false,
            child: DecoratedBox(
              decoration: ShapeDecoration(color: c.surface1, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)), shadows: _shadow),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(vertical: _menuPad),
                  child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: <Widget>[
                    if (hasMore && _more) _Row(rowKey: const Key('menu-back'), icon: Icons.chevron_right, label: tr('tgmsg.menu.back'), color: c.fgMuted, line: _Line.below, onTap: () => setState(() => _more = false)),
                    for (final e in shown)
                      _Row(rowKey: Key(e.key), icon: e.icon, label: tr(e.labelKey), color: e.danger ? c.danger : c.fg, iconColor: e.danger ? c.danger : c.fgMuted, onTap: () => _pop(MessageChoice.action(e.action))),
                    if (showMore) _Row(rowKey: const Key('menu-hide'), icon: Icons.visibility_off_outlined, label: tr('chatparity.hide.menu'), color: c.danger, iconColor: c.danger, onTap: () => _pop(const MessageChoice.action(MessageAction.hide))),
                    if (hasMore && !_more) _Row(rowKey: const Key('menu-more'), icon: Icons.more_horiz, label: tr('tgmsg.menu.more'), color: c.fg, iconColor: c.fgMuted, line: _Line.above, onTap: () => setState(() => _more = true)),
                  ]),
                ),
              ),
            ),
          ),
        ),
      ]),
    );
  }
}

/// «shadow-lg»: one soft shadow for a floating thing (D1, principle 3).
const List<BoxShadow> _shadow = <BoxShadow>[BoxShadow(color: Color(0x33000000), blurRadius: 18, offset: Offset(0, 6))];

enum _Line { none, above, below }

class _Row extends ConsumerWidget {
  const _Row({required this.rowKey, required this.icon, required this.label, required this.onTap, required this.color, this.iconColor, this.line = _Line.none});
  final Key rowKey;
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color color;
  final Color? iconColor;
  final _Line line;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    final side = BorderSide(color: c.border);
    return InkWell(
      key: rowKey,
      onTap: onTap,
      child: Container(
        height: menuRowHeight + (line == _Line.none ? 0 : 1),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(border: Border(top: line == _Line.above ? side : BorderSide.none, bottom: line == _Line.below ? side : BorderSide.none)),
        child: Row(children: <Widget>[
          Icon(icon, size: 20, color: iconColor ?? color),
          const SizedBox(width: 12),
          Expanded(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 16, color: color))),
        ]),
      ),
    );
  }
}

/// The panel grows from [origin] (the finger, or the middle of the bubble, in the panel's own box): the menu 0.7 → 1 with a fade, the bar 0.5 → 1.06 → 1
/// (it goes a little past its size and settles), as `zk-tg-menu-in` and `zk-tg-bar-in` of the site. With the system's «remove animations» it is simply there.
class _Grow extends StatelessWidget {
  const _Grow({required this.animation, required this.reduced, required this.origin, required this.size, required this.overshoot, required this.child});
  final Animation<double> animation;
  final bool reduced;
  final Offset origin;
  final Size size;
  final bool overshoot;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (reduced) return child;
    return AnimatedBuilder(
      animation: animation,
      child: child,
      builder: (context, child) {
        final t = animation.value.clamp(0.0, 1.0);
        double ease(double x) => Curves.easeOut.transform(x.clamp(0.0, 1.0));
        final double scale;
        final double opacity;
        if (overshoot) {
          // 0% scale .5, 70% scale 1.06 (fully visible), 100% scale 1
          scale = t < 0.7 ? 0.5 + (1.06 - 0.5) * ease(t / 0.7) : 1.06 - 0.06 * ease((t - 0.7) / 0.3);
          opacity = math.min(1, t / 0.7);
        } else {
          final e = ease(t);
          scale = 0.7 + 0.3 * e;
          opacity = e;
        }
        return Opacity(opacity: opacity.clamp(0.0, 1.0), child: Transform.scale(scale: scale, origin: origin - Offset(size.width / 2, size.height / 2), child: child));
      },
    );
  }
}

/// The dim over the whole screen with the pressed message cut out of it (the site's `spotlightStyle`: the hole is a little larger than the bubble and rounded like it).
class _DimPainter extends CustomPainter {
  const _DimPainter({required this.color, required this.hole});
  final Color color;
  final Rect hole;

  @override
  void paint(Canvas canvas, Size size) {
    final whole = Path()..addRect(Offset.zero & size);
    final lit = spotlightRect(hole, size);
    final path = lit == null ? whole : Path.combine(PathOperation.difference, whole, Path()..addRRect(lit));
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_DimPainter old) => old.color != color || old.hole != hole;
}

/// `SPOT_PAD_PX` and `SPOT_RADIUS_PX` of the site's `spotlight.ts`.
const double spotPad = 4;
const double spotRadius = 18;

/// The lit rounded box of the site's `spotlightSvg`; null when there is nothing to light.
RRect? spotlightRect(Rect hole, Size screen) {
  if (!(hole.width > 0) || !(hole.height > 0) || !(screen.width > 0) || !(screen.height > 0)) return null;
  final x = math.max(0.0, hole.left - spotPad);
  final y = math.max(0.0, hole.top - spotPad);
  final w = math.min(screen.width - x, hole.width + spotPad * 2);
  final h = math.min(screen.height - y, hole.height + spotPad * 2);
  if (w <= 0 || h <= 0) return null;
  final r = math.min(spotRadius, math.min(w / 2, h / 2));
  return RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), Radius.circular(r));
}
