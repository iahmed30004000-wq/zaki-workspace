import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../i18n/i18n.dart';
import '../../projects/ui/projects_widgets.dart';
import '../../theme/zk_theme.dart';
import '../../work/ui/work_widgets.dart';
import '../spaces_state.dart';
import '../../theme/glass_head.dart';

/// «كل المساحات» (F6k): one row per space with its numbers (open, overdue, messages waiting, people), read only. A tap opens the space's topics.
/// Arranging, archiving and deleting stay on the site: the phone only looks.
class SpacesScreen extends ConsumerStatefulWidget {
  const SpacesScreen({super.key});

  @override
  ConsumerState<SpacesScreen> createState() => _SpacesScreenState();
}

class _SpacesScreenState extends ConsumerState<SpacesScreen> {
  @override
  void initState() {
    super.initState();
    unawaited(Future<void>.microtask(() => ref.read(spacesProvider.notifier).refresh()));
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(spacesProvider);
    final c = ref.zk;
    final a = state.data;
    final cards = a?.cards ?? const <SpaceCard>[];
    return Scaffold(
      appBar: GlassHeadBar(head: GlassListHead(backKey: const Key('spaces-back'), onBack: () => context.canPop() ? context.pop() : context.go('/me'), title: tr('spaces.overview.title'))),
      body: state.closed
          ? CenterNote(tr('spaces.manage_denied'))
          : a == null
              ? (state.loaded && state.failure != null ? FailedNote(title: tr('mytasks.error.load'), failure: state.failure!, onRetry: () => ref.read(spacesProvider.notifier).refresh()) : const LoadingNote())
              : RefreshIndicator(
                  onRefresh: () => ref.read(spacesProvider.notifier).refresh(),
                  child: cards.isEmpty
                      ? ListView(physics: const AlwaysScrollableScrollPhysics(), children: <Widget>[SizedBox(height: 320, child: CenterNote(tr('shell.spaces.empty'), hint: tr('spaces.overview.empty_hint')))])
                      : ListView(key: const Key('spaces-list'), physics: const AlwaysScrollableScrollPhysics(), children: <Widget>[
                          if (state.failure != null && state.failure!.offline) QuietBar(state.failure!.message),
                          for (final s in cards)
                            ListRow(
                              key: Key('space-${s.id}'),
                              leading: CircleAvatar(radius: 18, backgroundColor: c.surface2, child: Text(s.emoji.isNotEmpty ? s.emoji : (s.name.isEmpty ? '' : s.name.characters.first), style: TextStyle(color: c.fg))),
                              title: s.name,
                              sub: '${tr('spaces.overview.open')} ${s.open} · ${tr('spaces.overview.overdue')} ${s.overdue} · ${tr('spaces.overview.unread')} ${s.unread} · ${tr('spaces.overview.members')} ${s.members}',
                              trailing: s.id == a.hereId ? Text(tr('spaces.overview.here'), key: Key('space-here-${s.id}'), style: TextStyle(fontSize: 12, color: c.accent)) : (s.overdue > 0 ? Icon(Icons.warning_amber_rounded, size: 18, color: c.warn) : null),
                              onTap: () => context.push('/space/${s.id}'),
                            ),
                        ]),
                ),
    );
  }
}
