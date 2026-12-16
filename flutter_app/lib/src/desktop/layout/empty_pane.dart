import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../i18n/i18n.dart';
import '../../theme/zk_theme.dart';

/// What the pane shows before a chat is chosen: the page's ground and one quiet pill (Telegram's «Select a chat to start messaging»).
class EmptyPane extends ConsumerWidget {
  const EmptyPane({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    return ColoredBox(
      key: const Key('empty-pane'),
      color: c.surface,
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(color: c.surface2, borderRadius: BorderRadius.circular(16)),
          child: Text(tr('desktop.pane.pick'), style: TextStyle(fontSize: 14, color: c.fgMuted)),
        ),
      ),
    );
  }
}
