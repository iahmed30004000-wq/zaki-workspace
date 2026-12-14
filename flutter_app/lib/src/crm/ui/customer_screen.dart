import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../i18n/i18n.dart';
import '../../projects/ui/projects_widgets.dart';
import '../../theme/zk_theme.dart';
import '../../work/ui/task_sheets.dart';
import '../../work/ui/work_widgets.dart';
import '../crm_models.dart';
import '../crm_state.dart';
import '../../theme/glass.dart';
import '../../theme/glass_head.dart';
import 'crm_forms.dart';
import 'crm_screen.dart';

/// One customer: contact lines, notes and the opportunities (add one, step its stage); edit and delete in the menu.
class CustomerScreen extends ConsumerStatefulWidget {
  const CustomerScreen({super.key, required this.id});
  final String id;

  @override
  ConsumerState<CustomerScreen> createState() => _CustomerScreenState();
}

class _CustomerScreenState extends ConsumerState<CustomerScreen> {
  CustomerController get _ctl => ref.read(customerProvider(widget.id).notifier);

  @override
  void initState() {
    super.initState();
    unawaited(Future<void>.microtask(() => _ctl.refresh()));
  }

  Future<void> _edit(Customer cu) async {
    final f = await askCustomer(context, existing: cu);
    if (f == null || !mounted) return;
    final out = await _ctl.update(f.name, f.company, f.email, f.phone, f.notes);
    if (mounted) toast(context, out.ok ? tr('crm.saved') : out.failure!.message);
  }

  Future<void> _delete() async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(tr('common.confirmDelete')),
        actions: <Widget>[
          TextButton(key: const Key('confirm-cancel'), onPressed: () => Navigator.of(context).pop(false), child: Text(tr('common.cancel'))),
          FilledButton(key: const Key('confirm-ok'), onPressed: () => Navigator.of(context).pop(true), child: Text(tr('common.delete'))),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    final out = await _ctl.delete();
    if (!mounted) return;
    toast(context, out.ok ? tr('crm.deleted') : out.failure!.message);
    if (out.ok) context.canPop() ? context.pop() : context.go('/crm');
  }

  Future<void> _addOpportunity() async {
    final f = await askOpportunity(context);
    if (f == null || !mounted) return;
    final raw = f.value.trim();
    final value = raw.isEmpty ? null : num.tryParse(raw);
    final out = await _ctl.addOpportunity(f.title, f.stage, value);
    if (mounted) toast(context, out.ok ? tr('crm.saved') : out.failure!.message);
  }

  Future<void> _step(Opportunity o) async {
    final c = ref.zk;
    final to = await pickOne<String>(context, title: tr('crm.stage'), options: <({String value, String label, bool selected, Color? color})>[for (final s in opportunityStages) (value: s, label: stageText(s), selected: s == o.stage, color: stageTone(c, s))]);
    if (to == null || to == o.stage || !mounted) return;
    final out = await _ctl.setStage(o.id, to);
    if (mounted && !out.ok) toastFailure(context, out.failure!);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(customerProvider(widget.id));
    final cu = state.data;
    final c = ref.zk;
    return Scaffold(
      appBar: GlassHeadBar(
        head: GlassPageHead(
          backKey: const Key('customer-back'),
          onBack: () => context.canPop() ? context.pop() : context.go('/crm'),
          title: cu?.name ?? tr('crm.customer'),
          actions: <Widget>[
            // «⋯»: edit or delete the customer — the same menu, opened from a round glass button
            if (cu != null)
              Builder(
                builder: (anchor) => GlassButton(
                  key: const Key('customer-menu'),
                  icon: Icons.more_vert_rounded,
                  label: tr('nav.tab.more'),
                  onPressed: () async {
                    final v = await showMenuAt<String>(anchor, <PopupMenuEntry<String>>[
                      PopupMenuItem<String>(key: const Key('customer-edit'), value: 'edit', child: Text(tr('common.edit'))),
                      PopupMenuItem<String>(key: const Key('customer-delete'), value: 'delete', child: Text(tr('common.delete'))),
                    ]);
                    if (v == 'edit') unawaited(_edit(cu));
                    if (v == 'delete') unawaited(_delete());
                  },
                ),
              ),
          ],
        ),
      ),
      // the round «new» button comes in still when the phone asks for less motion (D1 §5)
      floatingActionButtonAnimator: floatingMotion(context),
      floatingActionButton: cu == null
          ? null
          : GlassButton(key: const Key('opportunity-new'), icon: Icons.add_rounded, label: tr('crm.newOpportunity'), size: GlassSpec.fab, iconSize: 28, tone: GlassTone.accent, onPressed: _addOpportunity),
      body: cu == null
          ? (state.closed ? CenterNote(tr(state.failure?.status == 404 ? 'crm.not_found' : 'section.view_denied')) : state.loaded && state.failure != null ? FailedNote(title: tr('mytasks.error.load'), failure: state.failure!, onRetry: () => _ctl.refresh()) : const LoadingNote())
          : RefreshIndicator(
              onRefresh: () => _ctl.refresh(),
              child: ListView(physics: const AlwaysScrollableScrollPhysics(), children: <Widget>[
                if (cu.company != null) ListRow(key: const Key('customer-company'), title: cu.company!, sub: tr('crm.company')),
                if (cu.phone != null) ListRow(key: const Key('customer-phone'), title: cu.phone!, sub: tr('crm.phone')),
                if (cu.email != null) ListRow(key: const Key('customer-email'), title: cu.email!, sub: tr('crm.email')),
                if (cu.notes != null) ListRow(key: const Key('customer-notes'), title: cu.notes!, sub: tr('crm.notes')),
                SectionHeading(tr('crm.opportunities'), count: cu.opportunities.length),
                if (cu.opportunities.isEmpty) Padding(padding: const EdgeInsets.all(16), child: Text(tr('crm.emptyOpportunities'), style: TextStyle(color: c.fgMuted))),
                for (final o in cu.opportunities)
                  ListRow(key: Key('opp-${o.id}'), title: o.title, sub: o.value == null ? null : valueText(o.value!), trailing: Text(stageText(o.stage), key: Key('opp-stage-text-${o.id}'), style: TextStyle(fontSize: 12, color: stageTone(c, o.stage))), onTap: () => _step(o)),
                const SizedBox(height: 72),
              ]),
            ),
    );
  }
}
