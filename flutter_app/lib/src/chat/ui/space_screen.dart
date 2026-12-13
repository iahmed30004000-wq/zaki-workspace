import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../i18n/i18n.dart';
import '../../work/ui/work_widgets.dart' show LoadingNote;
import '../../theme/zk_theme.dart';
import '../chat_state.dart';
import 'chat_row_tile.dart';

/// One space as a forum (F1c): its topics, newest activity first, each a chat row. A tap opens the topic. Asked again each time it opens.
class SpaceScreen extends ConsumerWidget {
  const SpaceScreen({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    final topics = ref.watch(spaceTopicsProvider(id));
    final name = topics.maybeWhen(data: (t) => t == null ? null : '${(t.emoji ?? '').isEmpty ? '' : '${t.emoji} '}${t.name}', orElse: () => null);
    return Scaffold(
      appBar: AppBar(
        title: Text(name ?? tr('chath.title')),
        leading: IconButton(key: const Key('space-back'), tooltip: tr('chatc.back'), icon: const Icon(Icons.arrow_back_rounded), onPressed: () => context.canPop() ? context.pop() : context.go('/')),
      ),
      body: topics.when(
        loading: () => const LoadingNote(),
        error: (_, _) => _failed(ref),
        data: (t) {
          if (t == null) return _failed(ref);
          if (t.rows.isEmpty) return Center(child: Text(tr('chath.no_topics'), style: TextStyle(color: c.fgMuted)));
          return RefreshIndicator(
            onRefresh: () async => ref.refresh(spaceTopicsProvider(id).future),
            child: ListView.builder(
              key: const Key('space-topics'),
              itemCount: t.rows.length,
              itemExtent: RowMetrics.height + RowMetrics.divider,
              itemBuilder: (context, i) {
                final row = t.rows[i];
                return ChatRowTile(key: ValueKey<String>(row.id), row: row, onTap: () => context.push('/chat/${row.id}'));
              },
            ),
          );
        },
      ),
    );
  }

  Widget _failed(WidgetRef ref) => Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: <Widget>[
          Text(tr('chath.load_failed')),
          TextButton(key: const Key('space-retry'), onPressed: () => ref.invalidate(spaceTopicsProvider(id)), child: Text(tr('chath.retry'))),
        ]),
      );
}
