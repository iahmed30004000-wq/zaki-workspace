import 'dart:async';

import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../auth/session.dart' show sessionProvider, Gate;
import '../../chat/chat_models.dart';
import '../../chat/chat_state.dart';
import '../../chat/merge.dart';
import '../../chat/ui/chat_list_screen.dart' show tabsOf;
import '../../chat/ui/new_chat_sheet.dart';
import '../../lock/app_lock.dart';
import '../../net/api_result.dart';
import '../../shell/router.dart';
import '../desktop_shell.dart';
import '../window_controls.dart';
import 'conv_intent.dart';
import 'folders_rail.dart';
import 'info_state.dart';
import 'menu_drawer.dart';

/// Ctrl+9: the archive is shown in the chats column (Telegram's «Archived chats»).
class ArchiveOpen extends Notifier<bool> {
  @override
  bool build() => false;
  void set(bool v) => state = v;
  void toggle() => state = !state;
}

final archiveOpenProvider = NotifierProvider<ArchiveOpen, bool>(ArchiveOpen.new);

/// Ctrl+F with no chat open: the chats column's search field takes the keyboard (a count, so asking twice asks twice).
class SearchFocusRequest extends Notifier<int> {
  @override
  int build() => 0;
  void ask() => state++;
}

final searchFocusRequestProvider = NotifierProvider<SearchFocusRequest, int>(SearchFocusRequest.new);

/// The chats the column shows now, in its order (the folder on screen, or the archive), without any typed search: what Ctrl+PgUp/PgDown walk through.
List<ChatRow> visibleChats(List<ChatRow> rows, ListTab tab) => <ChatRow>[for (final r in ChatFilter.of(rows, tab)) if (r.kind != 'SPACE') r];

/// The chat after [openId] in [ids] (wrapping round), by [step] (+1 next, −1 previous); the first when none is open. Null for an empty list. Pure.
String? chatAround(List<String> ids, String? openId, int step) {
  if (ids.isEmpty) return null;
  final i = openId == null ? -1 : ids.indexOf(openId);
  if (i < 0) return step > 0 ? ids.first : ids.last;
  final n = ids.length;
  return ids[((i + step) % n + n) % n];
}

/// The folder after [current] in [tabs] (wrapping), by [step]. Pure.
ListTab folderAround(List<ListTab> tabs, ListTab current, int step) {
  final i = tabs.indexOf(current);
  final from = i < 0 ? 0 : i;
  return tabs[((from + step) % tabs.length + tabs.length) % tabs.length];
}

/// TELEGRAM DESKTOP'S KEYBOARD (the owner's pictures 50–54), for the keys that have a door here: Ctrl+W / Ctrl+F4 close (to the icon by the clock) · Ctrl+M minimise ·
/// Ctrl+Q quit · Ctrl+L lock · Ctrl+F search (in the chat when one is open) · Esc back (the panel first, then the chat) · Ctrl+PgUp/PgDown and Alt+↑/↓ the
/// previous/next chat · Ctrl+Alt+Home/End the first/last · Ctrl+0 «محفوظاتي» · Ctrl+1 all chats, Ctrl+2…7 the folders, Ctrl+8 the last folder · Ctrl+Shift+↑/↓
/// the previous/next folder · Ctrl+9 the archive · Ctrl+J a new chat · Ctrl+R mark the chat as read. (↑ edits the last message and Ctrl+↑ replies: in the conversation.)
class DesktopShortcuts extends ConsumerWidget {
  const DesktopShortcuts({super.key, required this.child, required this.openId});
  final Widget child;
  final String? openId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.read(routerProvider);
    SingleActivator ctrl(LogicalKeyboardKey k, {bool shift = false, bool alt = false}) => SingleActivator(k, control: true, shift: shift, alt: alt);

    void goChat(String? id) {
      if (id != null) router.go('/chat/$id');
    }

    void step(int by) {
      final state = ref.read(chatListProvider);
      final tab = ref.read(archiveOpenProvider) ? ListTab.archive : _tabOf(ref);
      goChat(chatAround(<String>[for (final r in visibleChats(state.rows, tab)) r.id], openId, by));
    }

    void chatAt(bool first) {
      final state = ref.read(chatListProvider);
      final tab = ref.read(archiveOpenProvider) ? ListTab.archive : _tabOf(ref);
      final ids = <String>[for (final r in visibleChats(state.rows, tab)) r.id];
      if (ids.isNotEmpty) goChat(first ? ids.first : ids.last);
    }

    void folder(int n) {
      final state = ref.read(chatListProvider);
      final tabs = tabsOf(state.folders, state.rows);
      ref.read(archiveOpenProvider.notifier).set(false);
      // Ctrl+1 is «all»; Ctrl+8 the last; the ones between are the folders in order
      final ListTab t = n == 8 ? tabs.last : (n - 1 < tabs.length ? tabs[n - 1] : tabs.last);
      ref.read(folderChoiceProvider.notifier).choose(t);
    }

    void nextFolder(int by) {
      final state = ref.read(chatListProvider);
      final tabs = tabsOf(state.folders, state.rows);
      ref.read(archiveOpenProvider.notifier).set(false);
      ref.read(folderChoiceProvider.notifier).choose(folderAround(tabs, _tabOf(ref), by));
    }

    Future<void> saved() async {
      final r = await ref.read(chatRepositoryProvider).openSaved();
      if (r is Ok<String>) router.go('/chat/${r.value}');
    }

    void escape() {
      if (ref.read(menuOpenProvider)) {
        ref.read(menuOpenProvider.notifier).close();
      } else if (ref.read(infoOpenProvider)) {
        ref.read(infoOpenProvider.notifier).close();
      } else if (ref.read(archiveOpenProvider)) {
        ref.read(archiveOpenProvider.notifier).set(false);
      } else if (openId != null) {
        router.go('/');
      }
    }

    void find() {
      if (openId != null) {
        ref.read(convIntentProvider.notifier).send(openId!, ConvIntentKind.search);
      } else {
        ref.read(searchFocusRequestProvider.notifier).ask();
      }
    }

    void markRead() {
      final row = ref.read(chatListProvider).rows.where((r) => r.id == openId).firstOrNull;
      if (row != null && row.hasUnread) unawaited(ref.read(chatListProvider.notifier).mine(row, markedUnread: false));
    }

    final signedIn = ref.watch(sessionProvider.select((s) => s.gate == Gate.inside));
    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        if (signedIn) ...<ShortcutActivator, VoidCallback>{
          ctrl(LogicalKeyboardKey.keyW): () => unawaited(ref.read(windowControlsProvider).close()),
          ctrl(LogicalKeyboardKey.f4): () => unawaited(ref.read(windowControlsProvider).close()),
          ctrl(LogicalKeyboardKey.keyM): () => unawaited(ref.read(windowControlsProvider).minimize()),
          ctrl(LogicalKeyboardKey.keyQ): () => unawaited(ref.read(desktopShellProvider).quit()),
          ctrl(LogicalKeyboardKey.keyL): () => ref.read(appLockProvider.notifier).lockNow(),
          ctrl(LogicalKeyboardKey.keyF): find,
          const SingleActivator(LogicalKeyboardKey.escape): escape,
          ctrl(LogicalKeyboardKey.pageUp): () => step(-1),
          ctrl(LogicalKeyboardKey.pageDown): () => step(1),
          const SingleActivator(LogicalKeyboardKey.arrowUp, alt: true): () => step(-1),
          const SingleActivator(LogicalKeyboardKey.arrowDown, alt: true): () => step(1),
          ctrl(LogicalKeyboardKey.home, alt: true): () => chatAt(true),
          ctrl(LogicalKeyboardKey.end, alt: true): () => chatAt(false),
          ctrl(LogicalKeyboardKey.digit0): () => unawaited(saved()),
          ctrl(LogicalKeyboardKey.digit1): () => folder(1),
          ctrl(LogicalKeyboardKey.digit2): () => folder(2),
          ctrl(LogicalKeyboardKey.digit3): () => folder(3),
          ctrl(LogicalKeyboardKey.digit4): () => folder(4),
          ctrl(LogicalKeyboardKey.digit5): () => folder(5),
          ctrl(LogicalKeyboardKey.digit6): () => folder(6),
          ctrl(LogicalKeyboardKey.digit7): () => folder(7),
          ctrl(LogicalKeyboardKey.digit8): () => folder(8),
          ctrl(LogicalKeyboardKey.arrowDown, shift: true): () => nextFolder(1),
          ctrl(LogicalKeyboardKey.arrowUp, shift: true): () => nextFolder(-1),
          ctrl(LogicalKeyboardKey.digit9): () => ref.read(archiveOpenProvider.notifier).toggle(),
          ctrl(LogicalKeyboardKey.keyJ): () => unawaited(showNewChatSheet(context).then((id) {
                if (id != null) router.go('/chat/$id');
              })),
          ctrl(LogicalKeyboardKey.keyR): markRead,
        },
      },
      // holds the keyboard while nothing else (a text field) has it, so the keys work on an empty screen too
      child: Focus(autofocus: true, skipTraversal: true, child: child),
    );
  }

  ListTab _tabOf(WidgetRef ref) {
    final state = ref.read(chatListProvider);
    final tabs = tabsOf(state.folders, state.rows);
    final chosen = ref.read(folderChoiceProvider);
    return tabs.contains(chosen) ? chosen : ListTab.all;
  }
}
