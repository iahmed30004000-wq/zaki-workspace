import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../i18n/i18n.dart';
import '../theme/zk_theme.dart';
import 'window_controls.dart';

/// The height of the bar and the width of each button (Windows' own: 32 × 46).
const double titleBarHeight = 32;
const double titleButtonWidth = 46;

/// THE TITLE BAR of the Windows program: the system's is gone, so the window is moved, minimised, maximised (also by a double click on the bar) and
/// closed from here. The buttons sit on the right whatever the language's direction (they do on every Windows window); the name stands at the start of the
/// bar. The bar is the colour of the page under it, so it reads as one surface (Telegram Desktop's does).
class DesktopTitleBar extends ConsumerWidget {
  const DesktopTitleBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    final controls = ref.watch(windowControlsProvider);
    // the bar is left to right in every language: the buttons are on the right of EVERY Windows window, and the name stands at the left like the others'
    return Directionality(
      textDirection: TextDirection.ltr,
      child: SizedBox(
        height: titleBarHeight,
        child: ColoredBox(
          color: c.surface1,
          child: Row(
            children: <Widget>[
              Expanded(
                child: GestureDetector(
                  key: const Key('title-drag'),
                  behavior: HitTestBehavior.opaque,
                  onPanStart: (_) => controls.startDrag(),
                  onDoubleTap: controls.toggleMaximize,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(tr('appshell.name'), key: const Key('title-name'), style: TextStyle(color: c.fgMuted, fontSize: 12, fontWeight: FontWeight.w600)),
                    ),
                  ),
                ),
              ),
              _TitleButton(key: const Key('win-min'), tooltip: tr('desktop.win.minimize'), icon: Icons.remove_rounded, onTap: controls.minimize),
              ValueListenableBuilder<bool>(
                valueListenable: controls.maximized,
                builder: (context, max, _) => _TitleButton(
                  key: const Key('win-max'),
                  tooltip: tr(max ? 'desktop.win.restore' : 'desktop.win.maximize'),
                  icon: max ? Icons.filter_none_rounded : Icons.crop_square_rounded,
                  iconSize: max ? 14 : 16,
                  onTap: controls.toggleMaximize,
                ),
              ),
              _TitleButton(key: const Key('win-close'), tooltip: tr('desktop.win.close'), icon: Icons.close_rounded, onTap: controls.close, danger: true),
            ],
          ),
        ),
      ),
    );
  }
}

class _TitleButton extends ConsumerStatefulWidget {
  const _TitleButton({super.key, required this.tooltip, required this.icon, required this.onTap, this.danger = false, this.iconSize = 16});
  final String tooltip;
  final IconData icon;
  final Future<void> Function() onTap;
  final bool danger;
  final double iconSize;

  @override
  ConsumerState<_TitleButton> createState() => _TitleButtonState();
}

class _TitleButtonState extends ConsumerState<_TitleButton> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final c = ref.zk;
    final hoverFill = widget.danger ? const Color(0xFFE81123) : c.fg.withValues(alpha: 0.08);
    final fg = _hover && widget.danger ? const Color(0xFFFFFFFF) : c.fg;
    // no Tooltip: the bar sits above the app's navigator, which owns the overlay a tooltip needs; the label is the icon's own (what a screen reader says)
    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => widget.onTap(),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 90),
          width: titleButtonWidth,
          height: titleBarHeight,
          color: _hover ? hoverFill : const Color(0x00000000),
          child: Icon(widget.icon, size: widget.iconSize, color: fg, semanticLabel: widget.tooltip),
        ),
      ),
    );
  }
}
