import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../chat/media_state.dart';
import '../../chat/platform.dart';
import '../../chat/ui/attachments.dart' show extensionOf;
import '../../filters/filter_bar.dart';
import '../../filters/filter_state.dart';
import '../../filters/list_filter.dart';
import '../../filters/list_specs.dart';
import '../../i18n/dates.dart';
import '../../i18n/i18n.dart';
import '../../projects/projects_state.dart' show projectsProvider;
import '../../projects/ui/projects_widgets.dart';
import '../../theme/palettes.g.dart';
import '../../theme/zk_theme.dart';
import '../../work/ui/task_sheets.dart';
import '../../work/ui/work_widgets.dart';
import '../approvals_models.dart';
import '../../net/api_result.dart';
import '../approvals_state.dart';
import '../../theme/glass.dart';
import '../../theme/glass_head.dart';
import '../../theme/sheets.dart';

/// A status colour as the site's `statusTone`: waiting warn, approved ok, rejected danger, changes info, the rest muted.
Color approvalTone(ZkColors c, String status) => switch (status) {
      'PENDING' => c.warn,
      'APPROVED' => c.ok,
      'REJECTED' => c.danger,
      'CHANGES_REQUESTED' => c.info,
      _ => c.fgMuted,
    };

String approvalStatusText(String status) => hasWord('approvals.status.$status') ? tr('approvals.status.$status') : tr('approvals.status.PENDING');

/// «1,250.50 دولار» for an amount the person may see; null for none.
String? amountLine(ApprovalItem a) {
  final minor = a.amountMinor;
  if (minor == null) return null;
  final cur = a.currency;
  final name = cur == null ? '' : (hasWord('reward.cur.$cur') ? tr('reward.cur.$cur') : cur);
  return '${fmtMinorText(minor)} $name'.trim();
}

/// «الموافقات» (F6a): three lists — waiting for me, mine, all (the owner's and a space manager's); a tap opens the request. «طلب موافقة» asks a chain of up to three approvers.
class ApprovalsScreen extends ConsumerStatefulWidget {
  const ApprovalsScreen({super.key});

  @override
  ConsumerState<ApprovalsScreen> createState() => _ApprovalsScreenState();
}

class _ApprovalsScreenState extends ConsumerState<ApprovalsScreen> {
  String _view = 'waiting';

  Future<void> _create() async {
    final space = ref.read(projectsProvider).data?.spaceId ?? (await _spaceId());
    if (space == null || !mounted) {
      if (mounted) toast(context, tr('approvals.no_space'));
      return;
    }
    final title = await askText(context, title: tr('approvals.new.title'), hint: tr('approvals.form.title'), confirm: tr('common.add'));
    if (title == null || title.trim().isEmpty || !mounted) return;
    final details = await askText(context, title: tr('approvals.form.details'), hint: tr('approvals.form.details'), multiline: true, confirm: tr('common.add'));
    if (details == null || !mounted) return;
    final repo = ref.read(approvalsRepositoryProvider);
    final people = await repo.approvers(space);
    if (!mounted) return;
    final list = switch (people) { Ok(:final value) => value, Err() => null };
    if (list == null) {
      toast(context, (people as Err<List<Approver>>).failure.message);
      return;
    }
    final chosen = await showZkSheet<List<String>>(context: context, showDragHandle: true, isScrollControlled: true, builder: (_) => _ApproverPicker(people: list));
    if (chosen == null || chosen.isEmpty || !mounted) return;
    final made = await repo.create(workspaceId: space, title: title, details: details, approverIds: chosen);
    if (!mounted) return;
    switch (made) {
      case Ok(:final value):
        ref.invalidate(approvalsProvider);
        if (value.isNotEmpty) unawaited(context.push('/approval/$value'));
      case Err(:final failure):
        toastFailure(context, failure);
    }
  }

  Future<String?> _spaceId() async {
    await ref.read(projectsProvider.notifier).refresh();
    return ref.read(projectsProvider).data?.spaceId;
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(approvalsProvider(_view));
    final c = ref.zk;
    final all = state.data;
    final items = all == null ? null : applyFilter(all, ref.watch(filterProvider(approvalsSpec.key)), approvalsSpec);
    return Scaffold(
      appBar: GlassHeadBar(head: GlassListHead(backKey: const Key('approvals-back'), onBack: () => context.canPop() ? context.pop() : context.go('/me'), title: tr('approvals.title'))),
      // the round «new» button comes in still when the phone asks for less motion (D1 §5)
      floatingActionButtonAnimator: floatingMotion(context),
      floatingActionButton: GlassButton(key: const Key('approval-new'), icon: Icons.add_rounded, label: tr('approvals.new'), size: GlassSpec.fab, iconSize: 28, tone: GlassTone.accent, onPressed: _create),
      body: Column(children: <Widget>[
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
          child: Row(children: <Widget>[
            for (final v in approvalViews)
              Padding(padding: const EdgeInsetsDirectional.only(end: 8), child: ChoiceChip(key: Key('approvals-view-$v'), label: Text(tr('approvals.view.$v')), selected: _view == v, onSelected: (_) => setState(() => _view = v))),
          ]),
        ),
        if (all != null && all.isNotEmpty) FilterBar<ApprovalItem>(spec: approvalsSpec, items: all),
        if (state.failure != null && state.failure!.offline && all != null) QuietBar(state.failure!.message),
        Expanded(
          child: state.closed
              ? CenterNote(tr(_view == 'all' ? 'approvals.e.all_denied' : 'section.view_denied'))
              : items == null || all == null
                  ? (state.loaded && state.failure != null ? FailedNote(title: tr('mytasks.error.load'), failure: state.failure!, onRetry: () => ref.read(approvalsProvider(_view).notifier).refresh()) : const LoadingNote())
                  : RefreshIndicator(
                      onRefresh: () => ref.read(approvalsProvider(_view).notifier).refresh(),
                      child: all.isEmpty
                          ? ListView(physics: const AlwaysScrollableScrollPhysics(), children: <Widget>[SizedBox(height: 320, child: CenterNote(tr('approvals.empty.$_view.title'), hint: tr('approvals.empty.$_view.hint')))])
                          : items.isEmpty
                          ? const FilterNoResult(filterKey: 'approvals')
                          : ListView(key: const Key('approvals-list'), physics: const AlwaysScrollableScrollPhysics(), children: <Widget>[
                              for (final a in items)
                                ListRow(
                                  key: Key('approval-${a.id}'),
                                  title: a.title,
                                  sub: <String>[tr('approvals.card.by', <String, Object?>{'name': a.requester}), if (a.status == 'PENDING' && a.waitingOn != null) tr('approvals.card.waiting_on', <String, Object?>{'name': a.waitingOn}), if (amountLine(a) != null) amountLine(a)!, if (a.createdAt != null) fmtShort(a.createdAt!)].join(' · '),
                                  trailing: Text(approvalStatusText(a.status), style: TextStyle(fontSize: 12, color: approvalTone(c, a.status))),
                                  onTap: () => context.push('/approval/${a.id}'),
                                ),
                            ]),
                    ),
        ),
      ]),
    );
  }
}

/// The chain of approvers in the order they are asked (up to three): a tap adds, a tap on a chosen one removes it.
class _ApproverPicker extends ConsumerStatefulWidget {
  const _ApproverPicker({required this.people});
  final List<Approver> people;

  @override
  ConsumerState<_ApproverPicker> createState() => _ApproverPickerState();
}

class _ApproverPickerState extends ConsumerState<_ApproverPicker> {
  final List<String> _chain = <String>[];

  @override
  Widget build(BuildContext context) {
    final c = ref.zk;
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.7),
        child: Column(mainAxisSize: MainAxisSize.min, children: <Widget>[
          Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 4), child: Align(alignment: AlignmentDirectional.centerStart, child: Text(tr('approvals.form.approvers'), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16)))),
          Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 8), child: Align(alignment: AlignmentDirectional.centerStart, child: Text(_chain.isEmpty ? tr('approvals.picker.none') : tr('approvals.picker.order_hint'), style: TextStyle(fontSize: 12, color: c.fgMuted)))),
          Flexible(
            child: ListView(shrinkWrap: true, children: <Widget>[
              if (widget.people.isEmpty) Padding(padding: const EdgeInsets.all(16), child: Text(tr('approvals.picker.nobody_left'))),
              for (final p in widget.people)
                ListTile(
                  key: Key('approver-${p.id}'),
                  title: Text(p.name),
                  leading: _chain.contains(p.id) ? CircleAvatar(radius: 12, backgroundColor: c.accent, child: Text('${_chain.indexOf(p.id) + 1}', style: TextStyle(fontSize: 12, color: c.accentFg))) : const SizedBox(width: 24),
                  onTap: () => setState(() {
                    if (_chain.contains(p.id)) {
                      _chain.remove(p.id);
                    } else if (_chain.length < 3) {
                      _chain.add(p.id);
                    }
                  }),
                ),
            ]),
          ),
          Padding(padding: const EdgeInsets.all(12), child: SizedBox(width: double.infinity, child: FilledButton(key: const Key('approvers-ok'), onPressed: _chain.isEmpty ? null : () => Navigator.of(context).pop(_chain), child: Text(tr('approvals.form.send'))))),
        ]),
      ),
    );
  }
}

/// One request (F6a): what is asked, the chain and where it stands, the files, and — when it is the person's turn — «وافق» / «اطلب تعديل» / «ارفض» (the last two need a reason).
class ApprovalScreen extends ConsumerStatefulWidget {
  const ApprovalScreen({super.key, required this.id});
  final String id;

  @override
  ConsumerState<ApprovalScreen> createState() => _ApprovalScreenState();
}

class _ApprovalScreenState extends ConsumerState<ApprovalScreen> {
  ApprovalController get _ctl => ref.read(approvalProvider(widget.id).notifier);

  Future<void> _decide(String decision) async {
    String? reason;
    if (decision != 'APPROVE') {
      reason = await askText(context, title: tr('approvals.decision.$decision'), hint: tr('approvals.decision.reason'), multiline: true, confirm: tr('approvals.decision.$decision'));
      if (reason == null || !mounted) return;
      if (reason.trim().isEmpty) {
        toast(context, tr('approvals.decision.reason'));
        return;
      }
    }
    final out = await _ctl.decide(decision, reason);
    if (mounted && !out.ok) toastFailure(context, out.failure!);
  }

  Future<void> _cancel() async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(tr('approvals.cancel.confirm')),
        content: Text(tr('approvals.cancel.hint')),
        actions: <Widget>[
          TextButton(key: const Key('confirm-cancel'), onPressed: () => Navigator.of(context).pop(false), child: Text(tr('approvals.cancel.no'))),
          FilledButton(key: const Key('confirm-ok'), onPressed: () => Navigator.of(context).pop(true), child: Text(tr('approvals.cancel.yes'))),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    final out = await _ctl.cancel();
    if (mounted && !out.ok) toastFailure(context, out.failure!);
  }

  Future<void> _openFile(ApprovalFile f) async {
    final file = await ref.read(mediaCacheProvider).get(f.url, ext: extensionOf(f.name));
    final opened = file != null && mounted && await ref.read(fileOpenerProvider).open(file.path);
    if (mounted && !opened) toast(context, tr('appshell.chat.file_open_failed'));
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(approvalProvider(widget.id));
    final c = ref.zk;
    final a = state.data;
    return Scaffold(
      appBar: GlassHeadBar(head: GlassPageHead(backKey: const Key('approval-back'), onBack: () => context.canPop() ? context.pop() : context.go('/approvals'), title: a?.title ?? tr('approvals.title'))),
      body: state.closed
          ? CenterNote(tr('approvals.not_found'))
          : a == null
              ? (state.loaded && state.failure != null ? FailedNote(title: tr('mytasks.error.load'), failure: state.failure!, onRetry: () => _ctl.refresh()) : const LoadingNote())
              : RefreshIndicator(
                  onRefresh: () => _ctl.refresh(),
                  child: ListView(key: const Key('approval-detail'), physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.fromLTRB(16, 12, 16, 24), children: <Widget>[
                    Text(a.title, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: c.fg)),
                    const SizedBox(height: 4),
                    Text(approvalStatusText(a.status), key: const Key('approval-status'), style: TextStyle(fontSize: 14, color: approvalTone(c, a.status))),
                    const SizedBox(height: 4),
                    Text(<String>[tr('approvals.card.by', <String, Object?>{'name': a.requester}), a.workspaceName, if (a.version > 1) tr('approvals.card.version', <String, Object?>{'n': a.version}), if (a.createdAt != null) fmtShort(a.createdAt!)].where((s) => s.isNotEmpty).join(' · '), style: TextStyle(fontSize: 12, color: c.fgMuted)),
                    if (a.formName != null) Padding(padding: const EdgeInsets.only(top: 2), child: Text(tr('approvals.detail.from_form', <String, Object?>{'name': a.formName}), style: TextStyle(fontSize: 12, color: c.fgMuted))),
                    if (amountLine(a) != null) ...<Widget>[
                      const SizedBox(height: 12),
                      Text('${tr('approvals.detail.amount')}: ${amountLine(a)}', key: const Key('approval-amount'), style: TextStyle(fontSize: 15, color: c.fg)),
                      const SizedBox(height: 4),
                      // ⚠️ an approval only records a decision, it never pays — the site's own warning and its fix, together
                      Text(tr('approvals.money_note'), style: TextStyle(fontSize: 12, color: c.warn)),
                      Text(tr('approvals.money_fix'), style: TextStyle(fontSize: 12, color: c.fgMuted)),
                    ],
                    if (a.details.isNotEmpty) ...<Widget>[const SizedBox(height: 12), Text(a.details, key: const Key('approval-details'), style: TextStyle(fontSize: 14, color: c.fg))],
                    const SizedBox(height: 16),
                    SectionHeading(tr('approvals.detail.chain')),
                    for (final s in a.chain)
                      Container(
                        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.border, width: 0.5))),
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
                              Text(s.approver, style: TextStyle(fontSize: 14, color: c.fg)),
                              if ((s.reason ?? '').isNotEmpty) Text(tr('approvals.chain.reason', <String, Object?>{'reason': s.reason}), style: TextStyle(fontSize: 12, color: c.fgMuted)),
                            ]),
                          ),
                          Text(approvalStatusText(s.status), style: TextStyle(fontSize: 12, color: approvalTone(c, s.status))),
                        ]),
                      ),
                    if (a.files.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 12),
                      SectionHeading(tr('approvals.detail.files')),
                      for (final f in a.files) ListRow(key: Key('approval-file-${f.id}'), leading: Icon(Icons.attach_file, color: c.accent), title: f.name, sub: fmtSize(f.size), onTap: () => _openFile(f)),
                    ],
                    if (a.oversight) Padding(padding: const EdgeInsets.only(top: 16), child: Text(tr('approvals.detail.oversight'), key: const Key('approval-oversight'), style: TextStyle(fontSize: 12, color: c.fgMuted))),
                    if (a.canDecide) ...<Widget>[
                      const SizedBox(height: 16),
                      SectionHeading(tr('approvals.decision.title')),
                      Wrap(spacing: 8, runSpacing: 8, children: <Widget>[
                        FilledButton(key: const Key('decide-APPROVE'), onPressed: () => _decide('APPROVE'), child: Text(tr('approvals.decision.APPROVE'))),
                        OutlinedButton(key: const Key('decide-CHANGES'), onPressed: () => _decide('CHANGES'), child: Text(tr('approvals.decision.CHANGES'))),
                        OutlinedButton(key: const Key('decide-REJECT'), onPressed: () => _decide('REJECT'), child: Text(tr('approvals.decision.REJECT'), style: TextStyle(color: c.danger))),
                      ]),
                    ],
                    if (a.canCancel) Padding(padding: const EdgeInsets.only(top: 16), child: Align(alignment: AlignmentDirectional.centerStart, child: TextButton(key: const Key('approval-cancel'), onPressed: _cancel, child: Text(tr('approvals.cancel.button'))))),
                    if (a.canResubmit) Padding(padding: const EdgeInsets.only(top: 8), child: Text(tr('approvals.resubmit.title'), key: const Key('approval-resubmit-note'), style: TextStyle(fontSize: 12, color: c.fgMuted))),
                  ]),
                ),
    );
  }
}
