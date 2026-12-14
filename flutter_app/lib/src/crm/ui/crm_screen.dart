import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../filters/filter_bar.dart';
import '../../filters/filter_state.dart';
import '../../filters/list_filter.dart';
import '../../filters/list_specs.dart';
import '../../i18n/i18n.dart';
import '../../projects/ui/projects_widgets.dart';
import '../../theme/palettes.g.dart';
import '../../theme/zk_theme.dart';
import '../../work/ui/task_sheets.dart';
import '../../work/ui/work_widgets.dart';
import '../crm_models.dart';
import '../crm_state.dart';
import '../../theme/glass.dart';
import '../../theme/glass_head.dart';
import 'crm_forms.dart';

Color stageTone(ZkColors c, String stage) => switch (stage) {
      'WON' => c.ok,
      'LOST' => c.danger,
      'LEAD' => c.fgMuted,
      _ => c.info,
    };

String stageText(String stage) => hasWord(stageWord(stage)) ? tr(stageWord(stage)) : stage;

/// The value as the site sent it, in digits only (the site has no currency on an opportunity row).
String valueText(num v) => v == v.roundToDouble() ? v.round().toString() : v.toStringAsFixed(2);

/// «العملاء» (F6b): the customers and their opportunities.
/// ⚠️ A customer is private data, so nothing of it is kept on the phone, and an opportunity's value shows only when the site sent one. 🔧 Without the prices permission the value is simply not there; the site says so when it refuses a typed one.
class CrmScreen extends ConsumerStatefulWidget {
  const CrmScreen({super.key});

  @override
  ConsumerState<CrmScreen> createState() => _CrmScreenState();
}

class _CrmScreenState extends ConsumerState<CrmScreen> {
  bool _opps = false;

  @override
  void initState() {
    super.initState();
    unawaited(Future<void>.microtask(() => ref.read(customersProvider.notifier).refresh()));
  }

  void _show(bool opps) {
    setState(() => _opps = opps);
    unawaited(opps ? ref.read(opportunitiesProvider.notifier).refresh() : ref.read(customersProvider.notifier).refresh());
  }

  Future<void> _add() async {
    final f = await askCustomer(context);
    if (f == null || !mounted) return;
    final out = await ref.read(customersProvider.notifier).create(f.name, f.company, f.email, f.phone, f.notes);
    if (!mounted) return;
    toast(context, out.ok ? tr('crm.saved') : out.failure!.message);
    if (out.ok && out.id != null && out.id!.isNotEmpty) unawaited(context.push('/customer/${out.id}'));
  }

  @override
  Widget build(BuildContext context) {
    final customers = ref.watch(customersProvider);
    return Scaffold(
      appBar: GlassHeadBar(head: GlassListHead(backKey: const Key('crm-back'), onBack: () => context.canPop() ? context.pop() : context.go('/me'), title: tr('nav.crm'))),
      // the round «new» button comes in still when the phone asks for less motion (D1 §5)
      floatingActionButtonAnimator: floatingMotion(context),
      floatingActionButton: customers.closed || _opps ? null : GlassButton(key: const Key('customer-new'), icon: Icons.add_rounded, label: tr('crm.newCustomer'), size: GlassSpec.fab, iconSize: 28, tone: GlassTone.accent, onPressed: _add),
      body: Column(children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
          child: Row(children: <Widget>[
            ChoiceChip(key: const Key('crm-tab-customers'), label: Text(tr('crm.customers')), selected: !_opps, onSelected: (_) => _show(false)),
            const SizedBox(width: 8),
            ChoiceChip(key: const Key('crm-tab-opportunities'), label: Text(tr('crm.opportunities')), selected: _opps, onSelected: (_) => _show(true)),
          ]),
        ),
        Expanded(child: _opps ? const _OpportunitiesList() : const _CustomersList()),
      ]),
    );
  }
}

class _CustomersList extends ConsumerWidget {
  const _CustomersList();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(customersProvider);
    final items = state.data;
    if (state.closed) return CenterNote(tr('section.view_denied'));
    if (items == null) return state.loaded && state.failure != null ? FailedNote(title: tr('mytasks.error.load'), failure: state.failure!, onRetry: () => ref.read(customersProvider.notifier).refresh()) : const LoadingNote();
    final shown = applyFilter(items, ref.watch(filterProvider(customersSpec.key)), customersSpec);
    return Column(children: <Widget>[
      if (items.isNotEmpty) FilterBar<Customer>(spec: customersSpec, items: items),
      Expanded(child: RefreshIndicator(
      onRefresh: () => ref.read(customersProvider.notifier).refresh(),
      child: items.isEmpty
          ? ListView(physics: const AlwaysScrollableScrollPhysics(), children: <Widget>[SizedBox(height: 320, child: CenterNote(tr('crm.emptyCustomers')))])
          : shown.isEmpty
          ? const FilterNoResult(filterKey: 'crm-customers')
          : ListView(key: const Key('customers-list'), physics: const AlwaysScrollableScrollPhysics(), children: <Widget>[
              for (final cu in shown) ListRow(key: Key('customer-${cu.id}'), title: cu.name, sub: <String>[if (cu.company != null) cu.company!, if (cu.phone != null) cu.phone!].join(' · '), trailing: const Icon(Icons.chevron_left), onTap: () => context.push('/customer/${cu.id}')),
            ]),
    )),
    ]);
  }
}

class _OpportunitiesList extends ConsumerWidget {
  const _OpportunitiesList();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(opportunitiesProvider);
    final items = state.data;
    if (state.closed) return CenterNote(tr('section.view_denied'));
    if (items == null) return state.loaded && state.failure != null ? FailedNote(title: tr('mytasks.error.load'), failure: state.failure!, onRetry: () => ref.read(opportunitiesProvider.notifier).refresh()) : const LoadingNote();
    final c = ref.zk;
    final shown = applyFilter(items, ref.watch(filterProvider(opportunitiesSpec.key)), opportunitiesSpec);
    return Column(children: <Widget>[
      if (items.isNotEmpty) FilterBar<Opportunity>(spec: opportunitiesSpec, items: items),
      Expanded(child: RefreshIndicator(
      onRefresh: () => ref.read(opportunitiesProvider.notifier).refresh(),
      child: items.isEmpty
          ? ListView(physics: const AlwaysScrollableScrollPhysics(), children: <Widget>[SizedBox(height: 320, child: CenterNote(tr('crm.emptyOpportunities')))])
          : shown.isEmpty
          ? const FilterNoResult(filterKey: 'crm-opps')
          : ListView(key: const Key('opportunities-list'), physics: const AlwaysScrollableScrollPhysics(), children: <Widget>[
              for (final o in shown)
                ListRow(
                  key: Key('opp-${o.id}'),
                  title: o.title,
                  sub: <String>[o.customerName, if (o.value != null) valueText(o.value!)].where((s) => s.isNotEmpty).join(' · '),
                  trailing: Text(stageText(o.stage), key: Key('opp-stage-text-${o.id}'), style: TextStyle(fontSize: 12, color: stageTone(c, o.stage))),
                  onTap: () async {
                    final to = await pickOne<String>(context, title: tr('crm.stage'), options: <({String value, String label, bool selected, Color? color})>[for (final s in opportunityStages) (value: s, label: stageText(s), selected: s == o.stage, color: stageTone(c, s))]);
                    if (to == null || to == o.stage || !context.mounted) return;
                    final out = await ref.read(opportunitiesProvider.notifier).setStage(o.id, to);
                    if (context.mounted && !out.ok) toastFailure(context, out.failure!);
                  },
                ),
            ]),
    )),
    ]);
  }
}
