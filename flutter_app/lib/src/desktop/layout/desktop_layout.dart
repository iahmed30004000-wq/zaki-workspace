import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../theme/zk_theme.dart';
import '../../chat/chat_state.dart';
import 'chats_column.dart';
import 'conv_intent.dart';
import 'info_panel.dart';
import 'info_state.dart';
import 'columns.dart';
import 'folders_rail.dart';
import 'location.dart';
import 'menu_drawer.dart';
import 'pane.dart';
import 'shortcuts.dart';

/// THE WINDOW'S THREE COLUMNS, as Telegram Desktop lays them (the builder of the router's shell for everything a signed-in person sees): the folders rail, the
/// chats column (its right edge dragged to change its width; dragged to the far side it becomes pictures only), and the pane with the router's page — a
/// conversation, or a place. The chrome is laid out LEFT TO RIGHT as in the owner's pictures (rail, list and picture-at-the-left rows; mine on the right), the
/// words in it Arabic. Narrower than the three can live in, the window is ONE column beside the rail: the list while no chat is open, the chat (with its
/// way back) while one is. [child] is the router's page.
class DesktopLayout extends ConsumerWidget {
  const DesktopLayout({super.key, required this.path, required this.child});

  /// Where the router is (the chat open in the pane is read from it).
  final String path;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // not the Windows program (a phone lying down is wide too): the phone's own screens
    if (!ref.watch(desktopFrameProvider)) return child;
    final mq = MediaQuery.of(context);
    final wanted = ref.watch(columnsWantedProvider);
    final openId = chatIdOfPath(path);
    final infoWanted = ref.watch(infoOpenProvider) && openId != null;
    final plan = planOf(mq.size.width, wanted: wanted, reserve: infoWanted ? infoPanelWidth : 0);
    final c = ref.zk;
    final rail = Directionality(textDirection: TextDirection.ltr, child: FoldersRail(onMenu: () => ref.read(menuOpenProvider.notifier).open()));
    // a chat is read in Telegram's arrangement; the places (tasks, files…) keep the phone's own direction
    final paneDirection = openId != null ? TextDirection.ltr : TextDirection.rtl;

    if (!plan.three) {
      // ONE column beside the rail: the list while no chat is open, the page while one is (its arrow goes back to the list)
      final showList = path == '/';
      return DesktopShortcuts(openId: openId, child: Scaffold(
        backgroundColor: const Color(0x00000000),
        resizeToAvoidBottomInset: false,
        body: Stack(children: <Widget>[
          Positioned.fill(child: Row(textDirection: TextDirection.ltr, children: <Widget>[
          rail,
          Expanded(
            child: showList
                ? Directionality(textDirection: TextDirection.ltr, child: ChatsColumn(picturesOnly: false, openId: null))
                : Directionality(
                    textDirection: paneDirection,
                    child: MediaQuery(
                      data: mq.copyWith(size: Size(mq.size.width - Cols.rail, mq.size.height)),
                      child: ProviderScope(overrides: [inPaneProvider.overrideWithValue(true), paneSingleProvider.overrideWithValue(true)], child: _PaneFade(path: path, child: ClipRect(child: child))),
                    ),
                  ),
          ),
        ])),
          const MenuDrawer(),
        ]),
      ));
    }

    // the info panel: the person opened it, a chat is open, and the pane would still keep its room beside it (the window hides it by itself when it narrows)
    final infoShown = infoWanted && plan.paneOf(mq.size.width) - infoPanelWidth >= Cols.paneMin;
    final infoId = infoShown ? openId : null;
    final paneWidth = plan.paneOf(mq.size.width) - (infoShown ? infoPanelWidth : 0);
    // the Scaffold (its Material and its messenger) the rail's and the column's fields, menus and toasts stand on; the pane's own pages bring theirs
    return DesktopShortcuts(openId: openId, child: Scaffold(
      backgroundColor: const Color(0x00000000),
      resizeToAvoidBottomInset: false,
      body: Stack(children: <Widget>[
        Positioned.fill(child: Row(
        textDirection: TextDirection.ltr,
        children: <Widget>[
          rail,
          SizedBox(
            width: plan.chats,
            child: Directionality(textDirection: TextDirection.ltr, child: ChatsColumn(picturesOnly: plan.picturesOnly, openId: openId)),
          ),
          _Divider(
            color: c.border,
            onDrag: (dx) => ref.read(columnsWantedProvider.notifier).drag((plan.chats + dx)),
            onEnd: () => ref.read(columnsWantedProvider.notifier).keep(),
          ),
          Expanded(
            child: Directionality(
              textDirection: paneDirection,
              child: MediaQuery(
                data: mq.copyWith(size: Size(paneWidth, mq.size.height)),
                child: ProviderScope(overrides: [inPaneProvider.overrideWithValue(true)], child: _PaneFade(path: path, child: ClipRect(child: child))),
              ),
            ),
          ),
          // slides in and out in 180 ms (the width is what moves)
          AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOutCubic,
            width: infoShown ? infoPanelWidth : 0,
            decoration: BoxDecoration(border: Border(left: BorderSide(color: infoShown ? c.border : const Color(0x00000000)))),
            child: ClipRect(
              child: OverflowBox(
                alignment: Alignment.centerLeft,
                minWidth: infoPanelWidth,
                maxWidth: infoPanelWidth,
                child: infoId != null
                    ? Directionality(
                        textDirection: TextDirection.ltr,
                        child: Consumer(builder: (context, ref, _) {
                          final row = ref.watch(chatListProvider.select((s) => s.rows.where((r) => r.id == infoId).firstOrNull));
                          return InfoPanel(
                            conversationId: infoId,
                            onClose: () => ref.read(infoOpenProvider.notifier).close(),
                            onSearch: () => ref.read(convIntentProvider.notifier).send(infoId, ConvIntentKind.search),
                            onCall: () => ref.read(convIntentProvider.notifier).send(infoId, ConvIntentKind.call),
                            onMute: row == null
                                ? null
                                : (at) async {
                                    if (row.muted) {
                                      await ref.read(chatListProvider.notifier).mine(row, unmute: true);
                                    } else {
                                      await muteWithMenu(context, ref, row, at);
                                    }
                                  },
                          );
                        }),
                      )
                    : const SizedBox.shrink(),
              ),
            ),
          ),
        ],
      )),
        const MenuDrawer(),
      ]),
    ));
  }
}

class _Divider extends StatelessWidget {
  const _Divider({required this.color, required this.onDrag, required this.onEnd});
  final Color color;
  final void Function(double dx) onDrag;
  final VoidCallback onEnd;

  @override
  Widget build(BuildContext context) => MouseRegion(
        cursor: SystemMouseCursors.resizeColumn,
        child: GestureDetector(
          key: const Key('columns-divider'),
          behavior: HitTestBehavior.opaque,
          onHorizontalDragUpdate: (d) => onDrag(d.delta.dx),
          onHorizontalDragEnd: (_) => onEnd(),
          child: SizedBox(width: 5, child: Center(child: SizedBox(width: 1, child: ColoredBox(color: color, child: const SizedBox.expand())))),
        ),
      );
}

/// The pane fades in (160 ms) whenever the person opens something else in it — Telegram's quick, soft change of chat. It only changes the opacity: the page
/// under it keeps its state.
class _PaneFade extends StatefulWidget {
  const _PaneFade({required this.path, required this.child});
  final String path;
  final Widget child;

  @override
  State<_PaneFade> createState() => _PaneFadeState();
}

class _PaneFadeState extends State<_PaneFade> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 160), value: 1);

  @override
  void didUpdateWidget(_PaneFade old) {
    super.didUpdateWidget(old);
    if (old.path != widget.path) _c.forward(from: 0.3);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(opacity: CurvedAnimation(parent: _c, curve: Curves.easeOut), child: widget.child);
}
