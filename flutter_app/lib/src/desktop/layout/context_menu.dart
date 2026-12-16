import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:material_ui/material_ui.dart';

import '../../theme/palettes.g.dart' show ZkColors;

/// One line of a right-click menu.
class DeskEntry<T> {
  const DeskEntry({required this.key, required this.label, required this.value, this.icon, this.danger = false, this.submenu = false, this.enabled = true});
  final String key;
  final String label;
  final T value;
  final IconData? icon;
  final bool danger;

  /// A «›» at its end: choosing it opens another menu.
  final bool submenu;
  final bool enabled;
}

/// A right-click menu, where the mouse is (Telegram Desktop's): it opens at the pointer — moved to stay wholly inside the window — fades in quickly, and
/// closes by a click outside it, by Esc, or by choosing. [header] floats as its own pill ABOVE the menu (the reactions strip of a message). Null when nothing was chosen.
Future<T?> showDeskMenu<T>(
  BuildContext context, {
  required Offset at,
  required List<DeskEntry<T>> entries,
  required ZkColors colors,
  Widget Function(BuildContext context, void Function(T value) choose)? header,
  Widget? footer,
}) {
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: true,
    barrierLabel: '',
    barrierColor: const Color(0x00000000),
    transitionDuration: const Duration(milliseconds: 120),
    // the menus are laid out as Telegram's are (left to right); the words in them are Arabic
    pageBuilder: (ctx, _, _) => Directionality(textDirection: TextDirection.ltr, child: _MenuLayer<T>(at: at, entries: entries, colors: colors, header: header, footer: footer)),
    transitionBuilder: (ctx, anim, _, child) => FadeTransition(opacity: CurvedAnimation(parent: anim, curve: Curves.easeOut), child: child),
  );
}

class _MenuLayer<T> extends StatelessWidget {
  const _MenuLayer({required this.at, required this.entries, required this.colors, this.header, this.footer});
  final Offset at;
  final List<DeskEntry<T>> entries;
  final ZkColors colors;
  final Widget Function(BuildContext context, void Function(T value) choose)? header;
  final Widget? footer;

  static const double width = 232;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    void choose(T v) => Navigator.of(context).pop(v);
    final menu = Material(
      color: colors.surface2,
      elevation: 8,
      shadowColor: const Color(0x66000000),
      borderRadius: BorderRadius.circular(10),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: width, maxWidth: width + 40),
        child: IntrinsicWidth(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: <Widget>[
            const SizedBox(height: 4),
            for (final e in entries) _Line<T>(entry: e, colors: colors, onChoose: choose),
            ?footer,
            const SizedBox(height: 4),
          ]),
        ),
      ),
    );
    // the pill of reactions floats above the menu, apart from it (Telegram's)
    final pill = header == null
        ? null
        : Material(
            color: colors.surface2,
            elevation: 8,
            shadowColor: const Color(0x66000000),
            borderRadius: BorderRadius.circular(22),
            child: Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: header!(context, choose)),
          );
    final whole = Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
      ?pill,
      if (pill != null) const SizedBox(height: 6),
      menu,
    ]);
    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{const SingleActivator(LogicalKeyboardKey.escape): () => Navigator.of(context).pop()},
      child: Focus(
        autofocus: true,
        child: Stack(children: <Widget>[
          // the menu opens at the mouse; when it would leave the window it is pushed back in
          CustomSingleChildLayout(delegate: _At(at, size), child: whole),
        ]),
      ),
    );
  }
}

class _At extends SingleChildLayoutDelegate {
  _At(this.at, this.window);
  final Offset at;
  final Size window;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) => BoxConstraints.loose(Size(window.width - 16, window.height - 16));

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final x = at.dx + childSize.width + 8 > window.width ? (window.width - childSize.width - 8).clamp(0.0, window.width) : at.dx;
    final y = at.dy + childSize.height + 8 > window.height ? (window.height - childSize.height - 8).clamp(0.0, window.height) : at.dy;
    return Offset(x, y);
  }

  @override
  bool shouldRelayout(_At old) => old.at != at || old.window != window;
}

class _Line<T> extends StatefulWidget {
  const _Line({required this.entry, required this.colors, required this.onChoose});
  final DeskEntry<T> entry;
  final ZkColors colors;
  final void Function(T) onChoose;

  @override
  State<_Line<T>> createState() => _LineState<T>();
}

class _LineState<T> extends State<_Line<T>> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final e = widget.entry;
    final c = widget.colors;
    final fg = !e.enabled ? c.fgMuted : (e.danger ? c.danger : c.fg);
    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      cursor: e.enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
      child: GestureDetector(
        key: Key(e.key),
        behavior: HitTestBehavior.opaque,
        onTap: e.enabled ? () => widget.onChoose(e.value) : null,
        child: Container(
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          color: _hover && e.enabled ? c.fg.withValues(alpha: 0.08) : const Color(0x00000000),
          child: Row(children: <Widget>[
            SizedBox(width: 24, child: e.icon == null ? null : Icon(e.icon, size: 18, color: fg)),
            const SizedBox(width: 10),
            Expanded(child: Text(e.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, color: fg))),
            if (e.submenu) Icon(Icons.chevron_right_rounded, size: 18, color: c.fgMuted),
          ]),
        ),
      ),
    );
  }
}
