import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../chat/ui/chat_list_screen.dart';
import 'empty_pane.dart';
import 'pane.dart';

/// The route `/`: the chat list on a phone; in the Windows program's pane the list is the column beside it, so the pane shows its empty state.
class ChatsHome extends ConsumerWidget {
  const ChatsHome({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => ref.watch(inPaneProvider) ? const EmptyPane() : const ChatListScreen();
}
