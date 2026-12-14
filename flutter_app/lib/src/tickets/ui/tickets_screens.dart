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
import '../../work/ui/task_sheets.dart';
import '../../work/ui/work_widgets.dart';
import '../tickets_models.dart';
import '../tickets_state.dart';
import '../../theme/glass_head.dart';

Color ticketTone(ZkColors c, String status) => switch (status) {
      'OPEN' => c.warn,
      'IN_PROGRESS' => c.info,
      'RESOLVED' => c.ok,
      _ => c.fgMuted,
    };

String ticketStatusText(String status) {
  final key = 'ticket.status_${status.toLowerCase()}';
  return hasWord(key) ? tr(key) : tr('ticket.status_open');
}

/// «تذاكري» (F6a): the tickets the person raised or holds, open ones first. A tap opens one.
class TicketsScreen extends ConsumerStatefulWidget {
  const TicketsScreen({super.key});

  @override
  ConsumerState<TicketsScreen> createState() => _TicketsScreenState();
}

class _TicketsScreenState extends ConsumerState<TicketsScreen> {
  @override
  void initState() {
    super.initState();
    unawaited(Future<void>.microtask(() => ref.read(ticketsProvider.notifier).refresh()));
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(ticketsProvider);
    final c = ref.zk;
    final items = state.data;
    final shown = items == null ? const <TicketRow>[] : applyFilter(items, ref.watch(filterProvider(ticketsSpec.key)), ticketsSpec);
    return Scaffold(
      appBar: GlassHeadBar(head: GlassListHead(backKey: const Key('tickets-back'), onBack: () => context.canPop() ? context.pop() : context.go('/me'), title: tr('nav.tickets'))),
      body: Column(children: <Widget>[
        if (items != null && items.isNotEmpty) FilterBar<TicketRow>(spec: ticketsSpec, items: items),
        if (state.failure != null && state.failure!.offline && items != null) QuietBar(state.failure!.message),
        Expanded(
          child: state.closed
              ? CenterNote(tr('section.view_denied'))
              : items == null
                  ? (state.loaded && state.failure != null ? FailedNote(title: tr('mytasks.error.load'), failure: state.failure!, onRetry: () => ref.read(ticketsProvider.notifier).refresh()) : const LoadingNote())
                  : RefreshIndicator(
                      onRefresh: () => ref.read(ticketsProvider.notifier).refresh(),
                      child: items.isEmpty
                          ? ListView(physics: const AlwaysScrollableScrollPhysics(), children: <Widget>[SizedBox(height: 320, child: CenterNote(tr('desk.noMyTickets')))])
                          : shown.isEmpty
                          ? const FilterNoResult(filterKey: 'tickets')
                          : ListView(key: const Key('tickets-list'), physics: const AlwaysScrollableScrollPhysics(), children: <Widget>[
                              for (final t in shown)
                                ListRow(
                                  key: Key('ticket-${t.id}'),
                                  title: '#${t.number} ${t.title}',
                                  sub: <String>[if (t.department != null) t.department!, if (t.assignee != null) '${tr('ticket.to')} ${t.assignee}', priorityText(t.priority), if (t.createdAt != null) fmtShort(t.createdAt!)].join(' · '),
                                  trailing: Text(ticketStatusText(t.status), style: TextStyle(fontSize: 12, color: ticketTone(c, t.status))),
                                  onTap: () => context.push('/ticket/${t.id}'),
                                ),
                            ]),
                    ),
        ),
      ]),
    );
  }
}

/// One ticket (F6a): the head, the status menu (only where the site lets it go), the comments and a box to add one.
class TicketScreen extends ConsumerStatefulWidget {
  const TicketScreen({super.key, required this.id});
  final String id;

  @override
  ConsumerState<TicketScreen> createState() => _TicketScreenState();
}

class _TicketScreenState extends ConsumerState<TicketScreen> {
  final TextEditingController _box = TextEditingController();
  bool _sending = false;

  TicketController get _ctl => ref.read(ticketProvider(widget.id).notifier);

  @override
  void dispose() {
    _box.dispose();
    super.dispose();
  }

  Future<void> _status(TicketDetail t) async {
    final to = await pickOne<String>(context, title: tr('ticket.statusLabel'), options: <({String value, String label, bool selected, Color? color})>[for (final s in nextStatuses(t.status)) (value: s, label: ticketStatusText(s), selected: false, color: ticketTone(ref.zk, s))]);
    if (to == null || !mounted) return;
    final out = await _ctl.setStatus(to);
    if (mounted && !out.ok) toastFailure(context, out.failure!);
  }

  Future<void> _send() async {
    final text = _box.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    final out = await _ctl.comment(text);
    if (!mounted) return;
    setState(() => _sending = false);
    if (out.ok) {
      _box.clear();
    } else {
      toastFailure(context, out.failure!);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(ticketProvider(widget.id));
    final c = ref.zk;
    final t = state.data;
    return Scaffold(
      appBar: GlassHeadBar(head: GlassPageHead(backKey: const Key('ticket-back'), onBack: () => context.canPop() ? context.pop() : context.go('/tickets'), title: t == null ? tr('nav.tickets') : '#${t.number}')),
      body: state.closed
          ? CenterNote(tr('ticket.not_found'))
          : t == null
              ? (state.loaded && state.failure != null ? FailedNote(title: tr('mytasks.error.load'), failure: state.failure!, onRetry: () => _ctl.refresh()) : const LoadingNote())
              : Column(children: <Widget>[
                  Expanded(
                    child: RefreshIndicator(
                      onRefresh: () => _ctl.refresh(),
                      child: ListView(key: const Key('ticket-detail'), physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.fromLTRB(16, 12, 16, 12), children: <Widget>[
                        Text(t.title, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: c.fg)),
                        const SizedBox(height: 6),
                        Row(children: <Widget>[
                          Text(ticketStatusText(t.status), key: const Key('ticket-status'), style: TextStyle(fontSize: 14, color: ticketTone(c, t.status))),
                          const SizedBox(width: 12),
                          TextButton(key: const Key('ticket-change-status'), onPressed: () => _status(t), child: Text(tr('ticket.statusLabel'))),
                        ]),
                        Text(<String>[priorityText(t.priority), if (t.department != null) t.department!, tr('approvals.card.by', <String, Object?>{'name': t.creator}), if (t.assignee != null) '${tr('ticket.to')} ${t.assignee}', if (t.createdAt != null) fmtShort(t.createdAt!)].join(' · '), style: TextStyle(fontSize: 12, color: c.fgMuted)),
                        if ((t.description ?? '').isNotEmpty) Padding(padding: const EdgeInsets.only(top: 12), child: Text(t.description!, key: const Key('ticket-description'), style: TextStyle(fontSize: 14, color: c.fg))),
                        const SizedBox(height: 16),
                        SectionHeading(tr('tkAct.comments'), count: t.comments.length),
                        if (t.comments.isEmpty) Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Text(tr('tkAct.noComments'), style: TextStyle(fontSize: 13, color: c.fgMuted))),
                        for (final cm in t.comments)
                          Container(
                            key: Key('ticket-comment-${cm.id}'),
                            decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.border, width: 0.5))),
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
                              Text(<String>[cm.author, if (cm.createdAt != null) fmtShort(cm.createdAt!)].join(' · '), style: TextStyle(fontSize: 12, color: c.fgMuted)),
                              Text(cm.body, style: TextStyle(fontSize: 14, color: c.fg)),
                            ]),
                          ),
                      ]),
                    ),
                  ),
                  SafeArea(
                    top: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
                      child: Row(children: <Widget>[
                        Expanded(child: TextField(key: const Key('ticket-comment-box'), controller: _box, minLines: 1, maxLines: 4, decoration: InputDecoration(hintText: tr('comment.placeholder'), isDense: true))),
                        IconButton(key: const Key('ticket-comment-send'), tooltip: tr('comment.submit'), icon: const Icon(Icons.send), onPressed: _sending ? null : _send),
                      ]),
                    ),
                  ),
                ]),
    );
  }
}
