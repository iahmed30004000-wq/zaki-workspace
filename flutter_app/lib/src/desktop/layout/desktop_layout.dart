import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../shell/router.dart';
import '../../theme/zk_theme.dart';
import '../../chat/chat_state.dart';
import 'chats_column.dart';
import 'conv_intent.dart';
import 'info_panel.dart';
import 'info_state.dart';
import 'columns.dart';
import 'folders_rail.dart';
import 'location.dart';
import 'pane.dart';

/// THE WINDOW'S THREE COLUMNS, as Telegram Desktop lays them (the builder of the router's shell for everything a signed-in person sees): the folders rail, the chats column (its right edge dragged to change its width; dragged to
/// the far side it becomes pictures only), and the pane with the router's page — a conversation, or a place. Narrower than the three can live in, the window is
/// one column: the phone's own screens at the window's width. [child] is the router's page.
class DesktopLayout extends ConsumerWidget {
  const DesktopLayout({super.key, required this.path, required this.child});

  /// Where the router is (the chat open in the pane is read from it).
  final String path;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mq = MediaQuery.of(context);
    final wanted = ref.watch(columnsWantedProvider);
    final openId = chatIdOfPath(path);
    final infoWanted = ref.watch(infoOpenProvider) && openId != null;
    final plan = planOf(mq.size.width, wanted: wanted, reserve: infoWanted ? infoPanelWidth : 0);
    // not the Windows program (a phone lying down is wide too), or one column: the phone's own screens (the door and the splash are outside this shell: they are never in columns)
    if (!ref.watch(desktopFrameProvider) || !plan.three) return child;
    final c = ref.zk;
    // the info panel: the person opened it, a chat is open, and the pane would still keep its room beside it (the window hides it by itself when it narrows)
    final infoShown = infoWanted && plan.paneOf(mq.size.width) - infoPanelWidth >= Cols.paneMin;
    final infoId = infoShown ? openId : null;
    final paneWidth = plan.paneOf(mq.size.width) - (infoShown ? infoPanelWidth : 0);
    // the Scaffold (its Material and its messenger) the rail's and the column's fields, menus and toasts stand on; the pane's own pages bring theirs
    return Scaffold(
      backgroundColor: const Color(0x00000000),
      resizeToAvoidBottomInset: false,
      body: Row(
      textDirection: TextDirection.ltr,
      children: <Widget>[
        // the rail and the list stand at the LEFT of the window, as Telegram's do, whatever the language's direction (the screens inside keep theirs)
        Directionality(textDirection: TextDirection.rtl, child: FoldersRail(onMenu: () => ref.read(routerProvider).go('/me'))),
        SizedBox(
          width: plan.chats,
          child: Directionality(
            textDirection: TextDirection.rtl,
            child: ChatsColumn(picturesOnly: plan.picturesOnly, openId: openId),
          ),
        ),
        _Divider(
          color: c.border,
          onDrag: (dx) => ref.read(columnsWantedProvider.notifier).drag((plan.chats + dx)),
          onEnd: () => ref.read(columnsWantedProvider.notifier).keep(),
        ),
        Expanded(
          child: Directionality(
            textDirection: TextDirection.rtl,
            child: MediaQuery(
              data: mq.copyWith(size: Size(paneWidth, mq.size.height)),
              child: ProviderScope(overrides: [inPaneProvider.overrideWithValue(true)], child: ClipRect(child: child)),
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
                      textDirection: TextDirection.rtl,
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
