import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../filters/filter_bar.dart';
import '../../filters/filter_state.dart';
import '../../filters/list_filter.dart';
import '../../filters/list_specs.dart';
import '../../i18n/dates.dart';
import '../../i18n/i18n.dart';
import '../../projects/ui/projects_widgets.dart';
import '../../theme/zk_theme.dart';
import '../../work/ui/work_widgets.dart';
import '../watch_state.dart';
import '../../theme/glass_head.dart';

/// «نتفرّج سوا» (F6r): the sessions of the person's space, the live ones first. A tap goes to the session's talk (an ordinary chat). ⚠️ The video player and the shared remote are not on the phone yet;
/// 🔧 the screen says so, and the video is opened from the site. Starting and ending a session stay on the site. A person without the box, or an external partner, gets the site's «not here» note.
class WatchScreen extends ConsumerStatefulWidget {
  const WatchScreen({super.key});

  @override
  ConsumerState<WatchScreen> createState() => _WatchScreenState();
}

class _WatchScreenState extends ConsumerState<WatchScreen> {
  @override
  void initState() {
    super.initState();
    unawaited(Future<void>.microtask(() => ref.read(watchProvider.notifier).refresh()));
  }

  Widget _row(WatchSession s) {
    final c = ref.zk;
    return ListRow(
      key: Key('watch-${s.id}'),
      leading: CircleAvatar(radius: 18, backgroundColor: c.surface2, child: Icon(s.live ? Icons.play_arrow_rounded : Icons.stop_rounded, color: s.live ? c.accent : c.fgMuted)),
      title: s.title.isEmpty ? tr('watch.default_title') : s.title,
      sub: <String>[tr('watch.by', <String, Object?>{'name': s.hostName}), tr('watch.people', <String, Object?>{'n': s.people}), if (s.createdAt != null) fmtListTime(s.createdAt!)].join(' · '),
      onTap: s.conversationId.isEmpty ? null : () => context.push('/chat/${s.conversationId}'),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(watchProvider);
    final c = ref.zk;
    final all = state.data;
    final shown = all == null ? const <WatchSession>[] : applyFilter(all, ref.watch(filterProvider(watchSpec.key)), watchSpec);
    final live = <WatchSession>[for (final s in shown) if (s.live) s];
    final past = <WatchSession>[for (final s in shown) if (!s.live) s];
    return Scaffold(
      appBar: GlassHeadBar(head: GlassListHead(backKey: const Key('watch-back'), onBack: () => context.canPop() ? context.pop() : context.go('/me'), title: tr('watch.title'))),
      body: Column(children: <Widget>[
        Container(
          key: const Key('watch-note'),
          width: double.infinity,
          color: c.warn.withValues(alpha: 0.10),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: Text('⚠️ ${tr('watch.phone.warn')}\n🔧 ${tr('watch.phone.fix')}', style: TextStyle(fontSize: 12, color: c.fg)),
        ),
        if (all != null && all.isNotEmpty) FilterBar<WatchSession>(spec: watchSpec, items: all),
        if (state.failure != null && state.failure!.offline && all != null) QuietBar(state.failure!.message),
        Expanded(
          child: state.closed
              ? CenterNote(tr('section.view_denied'))
              : all == null
                  ? (state.loaded && state.failure != null ? FailedNote(title: tr('watch.error.load'), failure: state.failure!, onRetry: () => ref.read(watchProvider.notifier).refresh()) : const LoadingNote())
                  : RefreshIndicator(
                      onRefresh: () => ref.read(watchProvider.notifier).refresh(),
                      child: all.isEmpty
                          ? ListView(physics: const AlwaysScrollableScrollPhysics(), children: <Widget>[SizedBox(height: 320, child: CenterNote(tr('watch.empty')))])
                          : shown.isEmpty
                              ? const FilterNoResult(filterKey: 'watch')
                              : ListView(key: const Key('watch-list'), physics: const AlwaysScrollableScrollPhysics(), children: <Widget>[
                                  if (live.isNotEmpty) SectionHeading(tr('watch.live')),
                                  for (final s in live) _row(s),
                                  if (past.isNotEmpty) SectionHeading(tr('watch.past')),
                                  for (final s in past) _row(s),
                                ]),
                    ),
        ),
      ]),
    );
  }
}
