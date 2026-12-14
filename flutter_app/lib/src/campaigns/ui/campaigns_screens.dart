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
import '../../theme/palettes.g.dart';
import '../../theme/zk_theme.dart';
import '../../work/ui/work_widgets.dart';
import '../campaigns_models.dart';
import '../campaigns_state.dart';
import '../../theme/glass_head.dart';

String campaignStatusText(String status) => hasWord(campaignStatusWord(status)) ? tr(campaignStatusWord(status)) : status;

Color campaignTone(ZkColors c, String status) => switch (status) {
      'RUNNING' => c.ok,
      'SCHEDULED' => c.info,
      'CANCELLED' => c.danger,
      _ => c.fgMuted,
    };

String _range(DateTime? a, DateTime? b) => <String>[if (a != null) fmtShort(a), if (b != null) fmtShort(b)].join(' ← ');

/// «حملاتي» (F6d): the campaigns the person owns, then one with its dated items (read only: the campaign's own edits stay on the site).
class CampaignsScreen extends ConsumerStatefulWidget {
  const CampaignsScreen({super.key});

  @override
  ConsumerState<CampaignsScreen> createState() => _CampaignsScreenState();
}

class _CampaignsScreenState extends ConsumerState<CampaignsScreen> {
  @override
  void initState() {
    super.initState();
    unawaited(Future<void>.microtask(() => ref.read(campaignsProvider.notifier).refresh()));
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(campaignsProvider);
    final c = ref.zk;
    final list = state.data;
    final shown = list == null ? const <CampaignRow>[] : applyFilter(list, ref.watch(filterProvider(campaignsSpec.key)), campaignsSpec);
    return Scaffold(
      appBar: GlassHeadBar(head: GlassListHead(backKey: const Key('campaigns-back'), onBack: () => context.canPop() ? context.pop() : context.go('/me'), title: tr('desk.myCampaigns'))),
      body: state.closed
          ? CenterNote(tr('section.view_denied'))
          : list == null
              ? (state.loaded && state.failure != null ? FailedNote(title: tr('mytasks.error.load'), failure: state.failure!, onRetry: () => ref.read(campaignsProvider.notifier).refresh()) : const LoadingNote())
              : Column(children: <Widget>[
                  if (list.isNotEmpty) FilterBar<CampaignRow>(spec: campaignsSpec, items: list),
                  Expanded(child: RefreshIndicator(
                  onRefresh: () => ref.read(campaignsProvider.notifier).refresh(),
                  child: list.isEmpty
                      ? ListView(physics: const AlwaysScrollableScrollPhysics(), children: <Widget>[SizedBox(height: 320, child: CenterNote(tr('desk.noMyCampaigns')))])
                      : shown.isEmpty
                          ? const FilterNoResult(filterKey: 'campaigns')
                          : ListView(key: const Key('campaigns-list'), physics: const AlwaysScrollableScrollPhysics(), children: <Widget>[
                          for (final r in shown)
                            ListRow(
                              key: Key('campaign-${r.id}'),
                              title: r.title,
                              sub: <String>[r.departmentName, _range(r.start, r.end), tr('camp.itemsLine', <String, Object?>{'n': r.itemCount})].where((s) => s.isNotEmpty).join(' · '),
                              trailing: Text(campaignStatusText(r.status), key: Key('campaign-status-${r.id}'), style: TextStyle(fontSize: 12, color: campaignTone(c, r.status))),
                              onTap: () => context.push('/campaign/${r.id}'),
                            ),
                        ]),
                )),
                ]),
    );
  }
}

class CampaignScreen extends ConsumerStatefulWidget {
  const CampaignScreen({super.key, required this.id});
  final String id;

  @override
  ConsumerState<CampaignScreen> createState() => _CampaignScreenState();
}

class _CampaignScreenState extends ConsumerState<CampaignScreen> {
  @override
  void initState() {
    super.initState();
    unawaited(Future<void>.microtask(() => ref.read(campaignProvider(widget.id).notifier).refresh()));
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(campaignProvider(widget.id));
    final d = state.data;
    final c = ref.zk;
    return Scaffold(
      appBar: GlassHeadBar(head: GlassPageHead(backKey: const Key('campaign-back'), onBack: () => context.canPop() ? context.pop() : context.go('/campaigns'), title: d?.title ?? tr('desk.myCampaigns'))),
      body: d == null
          ? (state.closed ? CenterNote(tr(state.failure?.status == 404 ? 'campaign.not_found' : 'section.view_denied')) : state.loaded && state.failure != null ? FailedNote(title: tr('mytasks.error.load'), failure: state.failure!, onRetry: () => ref.read(campaignProvider(widget.id).notifier).refresh()) : const LoadingNote())
          : RefreshIndicator(
              onRefresh: () => ref.read(campaignProvider(widget.id).notifier).refresh(),
              child: ListView(physics: const AlwaysScrollableScrollPhysics(), children: <Widget>[
                ListRow(key: const Key('campaign-head'), title: campaignStatusText(d.status), sub: <String>['${tr('camp.priority')}: ${priorityText(d.priority)}', d.departmentName, _range(d.start, d.end)].where((s) => s.isNotEmpty).join(' · '), titleColor: campaignTone(c, d.status)),
                if (d.description != null) Padding(padding: const EdgeInsets.all(16), child: Text(d.description!, style: TextStyle(color: c.fg))),
                SectionHeading(tr('camp.items'), count: d.items.length),
                for (final i in d.items)
                  ListRow(
                    key: Key('item-${i.id}'),
                    title: i.title,
                    sub: i.due == null ? null : fmtShort(i.due!),
                    leading: Icon(i.done ? Icons.check_circle : Icons.radio_button_unchecked, size: 20, color: i.done ? c.ok : c.fgMuted),
                    trailing: i.taskId == null ? null : const Icon(Icons.chevron_left),
                    onTap: i.taskId == null ? null : () => context.push('/task/${i.taskId}'),
                  ),
              ]),
            ),
    );
  }
}
