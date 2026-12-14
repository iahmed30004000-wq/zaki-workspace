import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../i18n/dates.dart';
import '../../i18n/i18n.dart';
import '../../projects/ui/projects_widgets.dart';
import '../../theme/zk_theme.dart';
import '../../work/ui/work_widgets.dart';
import '../requests_state.dart';
import '../../theme/glass_head.dart';

/// «الطلبات» (F6q): everything that waits for the person's decision in one place («بانتظاري»), and what they asked that still waits («طلباتي»): approvals, task assignments, tickets, product sheets
/// and cards. A tap opens the row's own screen, where the site's rules decide who may act; a row the phone has no screen for stays a plain line. External partners and a switched-off feature get the site's «not here» note.
class RequestsScreen extends ConsumerStatefulWidget {
  const RequestsScreen({super.key});

  @override
  ConsumerState<RequestsScreen> createState() => _RequestsScreenState();
}

class _RequestsScreenState extends ConsumerState<RequestsScreen> {
  @override
  void initState() {
    super.initState();
    unawaited(Future<void>.microtask(() => ref.read(requestsProvider.notifier).open()));
  }

  String _sectionTitle(String key, String tab) => hasWord('workreq.section.$key${tab == 'mine' ? '.mine' : ''}') ? tr('workreq.section.$key${tab == 'mine' ? '.mine' : ''}') : tr('workreq.section.$key');

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(requestsProvider);
    final tab = ref.read(requestsProvider.notifier).tab;
    final c = ref.zk;
    final a = state.data;
    final sections = a == null ? const <RequestSection>[] : <RequestSection>[for (final s in a.sections) if (s.rows.isNotEmpty) s];
    return Scaffold(
      appBar: GlassHeadBar(head: GlassListHead(backKey: const Key('requests-back'), onBack: () => context.canPop() ? context.pop() : context.go('/me'), title: tr('workreq.title'))),
      body: Column(children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
          child: Row(children: <Widget>[
            for (final t in requestTabs)
              Padding(padding: const EdgeInsetsDirectional.only(end: 8), child: ChoiceChip(key: Key('requests-tab-$t'), label: Text(tr('workreq.tab.$t')), selected: tab == t, onSelected: (_) => unawaited(ref.read(requestsProvider.notifier).open(tab: t)))),
          ]),
        ),
        if (state.failure != null && state.failure!.offline && a != null) QuietBar(state.failure!.message),
        Expanded(
          child: state.closed
              ? CenterNote(tr('section.view_denied'))
              : a == null
                  ? (state.loaded && state.failure != null ? FailedNote(title: tr('workreq.error.load'), failure: state.failure!, onRetry: () => ref.read(requestsProvider.notifier).open()) : const LoadingNote())
                  : RefreshIndicator(
                      onRefresh: () => ref.read(requestsProvider.notifier).open(),
                      child: sections.isEmpty
                          ? ListView(physics: const AlwaysScrollableScrollPhysics(), children: <Widget>[SizedBox(height: 320, child: CenterNote(tr('workreq.empty.$tab.title'), hint: tr('workreq.empty.$tab.hint')))])
                          : ListView(key: const Key('requests-list'), physics: const AlwaysScrollableScrollPhysics(), children: <Widget>[
                              for (final s in sections) ...<Widget>[
                                SectionHeading('${_sectionTitle(s.key, tab)} · ${tr('workreq.count', <String, Object?>{'n': s.total})}'),
                                for (final r in s.rows)
                                  ListRow(
                                    key: Key('request-${r.kind}-${r.id}'),
                                    title: r.title,
                                    sub: <String>[
                                      if ((r.byName ?? '').isNotEmpty) tr('workreq.row.by', <String, Object?>{'name': r.byName}),
                                      if ((r.place ?? '').isNotEmpty) r.place!,
                                      if (r.at != null) fmtListTime(r.at!),
                                    ].join(' · '),
                                    trailing: r.canAct ? Icon(Icons.circle, size: 10, color: c.accent) : null,
                                    onTap: r.route == null ? null : () => context.push(r.route!),
                                  ),
                                if (s.total > s.rows.length) Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 8), child: Text(tr('workreq.more', <String, Object?>{'n': s.total - s.rows.length}), style: TextStyle(fontSize: 12, color: c.fgMuted))),
                              ],
                            ]),
                    ),
        ),
      ]),
    );
  }
}
