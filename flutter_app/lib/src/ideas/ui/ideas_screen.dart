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
import '../ideas_models.dart';
import '../ideas_state.dart';
import '../../theme/glass.dart';
import '../../theme/glass_head.dart';

Color ideaTone(ZkColors c, String status) => switch (status) {
      'ACCEPTED' || 'LAUNCHED' => c.ok,
      'REJECTED' => c.danger,
      'UNDER_REVIEW' || 'PLANNING' => c.info,
      _ => c.fgMuted,
    };

String ideaStatusText(String status) => hasWord('ideas.status.$status') ? tr('ideas.status.$status') : tr('ideas.status.NEW');

/// «الأفكار» (F6a): the space's ideas, newest change first — vote, add, filter by state; the menu steps an idea forward where the site lets the person, shares it with the company, deletes it.
class IdeasScreen extends ConsumerStatefulWidget {
  const IdeasScreen({super.key});

  @override
  ConsumerState<IdeasScreen> createState() => _IdeasScreenState();
}

class _IdeasScreenState extends ConsumerState<IdeasScreen> {
  String _filter = 'ALL';

  IdeasController get _ctl => ref.read(ideasProvider.notifier);

  @override
  void initState() {
    super.initState();
    unawaited(Future<void>.microtask(() => _ctl.refresh()));
  }

  Future<void> _add() async {
    final title = await askText(context, title: tr('ideas.add'), hint: tr('ideas.titlePlaceholder'), confirm: tr('common.add'));
    if (title == null || title.trim().isEmpty || !mounted) return;
    final desc = await askText(context, title: tr('ideas.descPlaceholder'), hint: tr('ideas.descPlaceholder'), multiline: true, confirm: tr('common.add'));
    if (desc == null || !mounted) return;
    final out = await _ctl.create(title, desc);
    if (!mounted) return;
    toast(context, out.ok ? tr('ideas.created') : out.failure!.message);
  }

  Future<void> _vote(Idea i) async {
    final out = await _ctl.vote(i.id);
    if (mounted && !out.ok) toastFailure(context, out.failure!);
  }

  Future<void> _step(Idea i) async {
    final to = await pickOne<String>(context, title: tr('ideas.setStatus'), options: <({String value, String label, bool selected, Color? color})>[for (final s in nextIdeaStatuses(i.status)) (value: s, label: ideaStatusText(s), selected: false, color: ideaTone(ref.zk, s))]);
    if (to == null || !mounted) return;
    final out = await _ctl.setStatus(i.id, to);
    if (mounted && !out.ok) toastFailure(context, out.failure!);
  }

  Future<void> _delete(Idea i) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(tr('ideas.deleteConfirm')),
        content: Text(i.title),
        actions: <Widget>[
          TextButton(key: const Key('confirm-cancel'), onPressed: () => Navigator.of(context).pop(false), child: Text(tr('task.cancel'))),
          FilledButton(key: const Key('confirm-ok'), onPressed: () => Navigator.of(context).pop(true), child: Text(tr('notif.delete'))),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    final out = await _ctl.delete(i.id);
    if (!mounted) return;
    toast(context, out.ok ? tr('ideas.deleted') : out.failure!.message);
  }

  Future<void> _act(String what, Idea i) async {
    switch (what) {
      case 'step':
        await _step(i);
      case 'share':
        final out = await _ctl.share(i.id, !i.shared);
        if (mounted) toast(context, out.ok ? tr(i.shared ? 'ideas.unsharedToast' : 'ideas.sharedToast') : out.failure!.message);
      case 'task':
        if (i.taskId != null) unawaited(context.push('/task/${i.taskId}'));
      default:
        await _delete(i);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(ideasProvider);
    final c = ref.zk;
    final all = state.data;
    final byStatus = all == null ? const <Idea>[] : <Idea>[for (final i in all) if (_filter == 'ALL' || i.status == _filter) i];
    final items = applyFilter(byStatus, ref.watch(filterProvider(ideasSpec.key)), ideasSpec);
    return Scaffold(
      appBar: GlassHeadBar(head: GlassListHead(backKey: const Key('ideas-back'), onBack: () => context.canPop() ? context.pop() : context.go('/me'), title: tr('ideas.title'))),
      // the round «new» button comes in still when the phone asks for less motion (D1 §5)
      floatingActionButtonAnimator: floatingMotion(context),
      floatingActionButton: all == null || state.closed ? null : GlassButton(key: const Key('idea-new'), icon: Icons.add_rounded, label: tr('ideas.add'), size: GlassSpec.fab, iconSize: 28, tone: GlassTone.accent, onPressed: _add),
      body: Column(children: <Widget>[
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
          child: Row(children: <Widget>[
            for (final s in <String>['ALL', ...ideaStatuses])
              Padding(padding: const EdgeInsetsDirectional.only(end: 8), child: ChoiceChip(key: Key('ideas-filter-$s'), label: Text(s == 'ALL' ? tr('ideas.filter.all') : ideaStatusText(s)), selected: _filter == s, onSelected: (_) => setState(() => _filter = s))),
          ]),
        ),
        if (all != null && all.isNotEmpty) FilterBar<Idea>(spec: ideasSpec, items: all),
        if (state.failure != null && state.failure!.offline && all != null) QuietBar(state.failure!.message),
        Expanded(
          child: state.closed
              ? CenterNote(tr('section.view_denied'))
              : all == null
                  ? (state.loaded && state.failure != null ? FailedNote(title: tr('mytasks.error.load'), failure: state.failure!, onRetry: () => _ctl.refresh()) : const LoadingNote())
                  : RefreshIndicator(
                      onRefresh: () => _ctl.refresh(),
                      child: byStatus.isEmpty
                          ? ListView(physics: const AlwaysScrollableScrollPhysics(), children: <Widget>[SizedBox(height: 320, child: CenterNote(tr('ideas.empty')))])
                          : items.isEmpty
                          ? const FilterNoResult(filterKey: 'ideas')
                          : ListView(key: const Key('ideas-list'), physics: const AlwaysScrollableScrollPhysics(), children: <Widget>[
                              for (final i in items)
                                ListRow(
                                  key: Key('idea-${i.id}'),
                                  leading: InkResponse(
                                    key: Key('idea-vote-${i.id}'),
                                    onTap: () => _vote(i),
                                    child: Column(mainAxisSize: MainAxisSize.min, children: <Widget>[
                                      Icon(i.votedByMe ? Icons.thumb_up : Icons.thumb_up_outlined, size: 20, color: i.votedByMe ? c.accent : c.fgMuted),
                                      Text('${i.votes}', key: Key('idea-votes-${i.id}'), style: TextStyle(fontSize: 12, color: c.fgMuted)),
                                    ]),
                                  ),
                                  title: i.title,
                                  sub: <String>[i.creatorName, if (i.shared) tr('ideas.shared'), if (i.spaceName != null && i.shared) tr('ideas.from_space', <String, Object?>{'space': i.spaceName}), if (i.taskId != null) tr('ideas.converted')].where((s) => s.isNotEmpty).join(' · '),
                                  trailing: Row(mainAxisSize: MainAxisSize.min, children: <Widget>[
                                    Text(ideaStatusText(i.status), style: TextStyle(fontSize: 12, color: ideaTone(c, i.status))),
                                    PopupMenuButton<String>(
                                      key: Key('idea-menu-${i.id}'),
                                      icon: Icon(Icons.more_vert, size: 20, color: c.fgMuted),
                                      onSelected: (v) => _act(v, i),
                                      itemBuilder: (context) => <PopupMenuEntry<String>>[
                                        if (nextIdeaStatuses(i.status).isNotEmpty) PopupMenuItem<String>(key: Key('idea-step-${i.id}'), value: 'step', child: Text(tr('ideas.setStatus'))),
                                        PopupMenuItem<String>(key: Key('idea-share-${i.id}'), value: 'share', child: Text(tr(i.shared ? 'ideas.unshare' : 'ideas.share'))),
                                        if (i.taskId != null) PopupMenuItem<String>(key: Key('idea-task-${i.id}'), value: 'task', child: Text(tr('ideas.converted'))),
                                        PopupMenuItem<String>(key: Key('idea-delete-${i.id}'), value: 'delete', child: Text(tr('notif.delete'))),
                                      ],
                                    ),
                                  ]),
                                ),
                            ]),
                    ),
        ),
      ]),
    );
  }
}
