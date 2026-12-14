import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../i18n/dates.dart';
import '../../i18n/i18n.dart';
import '../../projects/ui/projects_widgets.dart';
import '../../theme/palettes.g.dart';
import '../../theme/zk_theme.dart';
import '../../work/ui/work_widgets.dart';
import '../checkins_models.dart';
import '../checkins_state.dart';
import '../../theme/glass_head.dart';

Color rosterTone(ZkColors c, String status) => switch (status) {
      'answered' => c.ok,
      'excused' => c.info,
      'missed' => c.danger,
      _ => c.fgMuted,
    };

String rosterText(String status) => hasWord('checkins.status.$status') ? tr('checkins.status.$status') : tr('checkins.status.pending');

String _dayText(String day) {
  final d = DateTime.tryParse(day);
  return d == null ? day : fmtShort(d);
}

/// «التسجيل اليومي» (F6b): today's round of the person's space — the questions, the person's own answer (edited until the round closes), «إجازة اليوم», who answered, and the teammates' answers once the person has answered; the second tab is the past days.
/// ⚠️ The owner and the space's manager read every answer. 🔧 The site's own warning and fix sit on the screen, and nothing of the answers is kept on the phone.
class CheckinsScreen extends ConsumerStatefulWidget {
  const CheckinsScreen({super.key});

  @override
  ConsumerState<CheckinsScreen> createState() => _CheckinsScreenState();
}

class _CheckinsScreenState extends ConsumerState<CheckinsScreen> {
  bool _history = false;

  @override
  void initState() {
    super.initState();
    unawaited(Future<void>.microtask(() => ref.read(checkinsProvider.notifier).refresh()));
  }

  void _show(bool history) {
    setState(() => _history = history);
    if (history) unawaited(ref.read(checkinsHistoryProvider.notifier).refresh());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: GlassHeadBar(head: GlassListHead(backKey: const Key('checkins-back'), onBack: () => context.canPop() ? context.pop() : context.go('/me'), title: tr('checkins.title'))),
      body: Column(children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
          child: Row(children: <Widget>[
            ChoiceChip(key: const Key('checkins-tab-today'), label: Text(tr('checkins.tab.today')), selected: !_history, onSelected: (_) => _show(false)),
            const SizedBox(width: 8),
            ChoiceChip(key: const Key('checkins-tab-history'), label: Text(tr('checkins.tab.history')), selected: _history, onSelected: (_) => _show(true)),
          ]),
        ),
        Expanded(child: _history ? const _HistoryView() : const _TodayView()),
      ]),
    );
  }
}

class _Warning extends ConsumerWidget {
  const _Warning();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    return Container(
      key: const Key('checkins-warning'),
      margin: const EdgeInsets.fromLTRB(12, 4, 12, 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: c.warn.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(8), border: Border.all(color: c.warn.withValues(alpha: 0.4))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
        Text(tr('checkins.warn'), style: TextStyle(fontSize: 13, color: c.fg)),
        const SizedBox(height: 6),
        Text(tr('checkins.fix'), style: TextStyle(fontSize: 13, color: c.fgMuted)),
      ]),
    );
  }
}

class _TodayView extends ConsumerWidget {
  const _TodayView();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(checkinsProvider);
    final today = state.data;
    if (state.closed) return CenterNote(tr('section.view_denied'));
    if (today == null) return state.loaded && state.failure != null ? FailedNote(title: tr('mytasks.error.load'), failure: state.failure!, onRetry: () => ref.read(checkinsProvider.notifier).refresh()) : LoadingNote(text: tr('checkins.loading'));
    final c = ref.zk;
    final days = <String>[for (final d in <int>[...today.weekdays]..sort()) tr('format.weekday_long.$d')].join(' · ');
    return RefreshIndicator(
      onRefresh: () => ref.read(checkinsProvider.notifier).refresh(),
      child: ListView(key: const Key('checkins-today'), physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.only(bottom: 32), children: <Widget>[
        if (state.failure != null && state.failure!.offline) QuietBar(state.failure!.message),
        const _Warning(),
        if (!today.enabled)
          Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[Text(tr('checkins.off.title'), key: const Key('checkins-off'), style: TextStyle(color: c.fg)), const SizedBox(height: 6), Text(today.canManage ? tr('checkins.off.manage') : tr('checkins.off.member'), style: TextStyle(color: c.fgMuted, fontSize: 13))]))
        else if (!today.hasRound)
          Padding(padding: const EdgeInsets.all(16), child: Text(today.timeOfDay == null ? tr('checkins.off.title') : tr('checkins.waiting', <String, Object?>{'time': today.timeOfDay, 'days': days}), key: const Key('checkins-waiting'), style: TextStyle(color: c.fg)))
        else ...<Widget>[
          Padding(padding: const EdgeInsets.fromLTRB(16, 4, 16, 8), child: Text(today.roundOpen ? tr('checkins.round.open', <String, Object?>{'zone': today.timeZone}) : tr('checkins.round.closed'), style: TextStyle(color: c.fgMuted, fontSize: 12))),
          if (!today.participant)
            Padding(padding: const EdgeInsets.all(16), child: Text(tr('checkins.not_participant'), key: const Key('checkins-not-participant'), style: TextStyle(color: c.fg)))
          else if (today.excused)
            _Excused(today)
          else
            _AnswerForm(key: ValueKey<String>('form-${today.day}-${today.answered}-${today.myAnswers.join('|')}'), today: today),
          SectionHeading(tr('checkins.roster.title'), key: const Key('checkins-roster-heading')),
          Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 6), child: Text(tr('checkins.roster.counts', <String, Object?>{for (final s in rosterStatuses) s: today.count(s)}), key: const Key('checkins-counts'), style: TextStyle(fontSize: 12, color: c.fgMuted))),
          for (final r in today.roster) ListRow(key: Key('roster-${r.userId}'), title: r.name, trailing: Text(rosterText(r.status), style: TextStyle(fontSize: 12, color: rosterTone(c, r.status)))),
          SectionHeading(tr('checkins.team.title')),
          if (today.team == null)
            Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 8), child: Text(tr('checkins.team.locked'), key: const Key('checkins-team-locked'), style: TextStyle(color: c.fgMuted, fontSize: 13)))
          else if (today.team!.isEmpty)
            Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 8), child: Text(tr('checkins.team.empty'), style: TextStyle(color: c.fgMuted, fontSize: 13)))
          else
            for (var i = 0; i < today.team!.length; i++) _AnswerCard(key: Key('team-answer-$i'), who: today.team![i], questions: today.questions),
        ],
      ]),
    );
  }
}

class _Excused extends ConsumerWidget {
  const _Excused(this.today);
  final CheckinsToday today;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
        Text(tr('checkins.excuse.on'), key: const Key('checkins-excused'), style: TextStyle(color: c.fg)),
        const SizedBox(height: 8),
        if (today.roundOpen)
          OutlinedButton(
            key: const Key('checkins-excuse-undo'),
            onPressed: () async {
              final out = await ref.read(checkinsProvider.notifier).excuse(false);
              if (context.mounted && !out.ok) toastFailure(context, out.failure!);
            },
            child: Text(tr('checkins.excuse.undo')),
          ),
      ]),
    );
  }
}

class _AnswerForm extends ConsumerStatefulWidget {
  const _AnswerForm({super.key, required this.today});
  final CheckinsToday today;

  @override
  ConsumerState<_AnswerForm> createState() => _AnswerFormState();
}

class _AnswerFormState extends ConsumerState<_AnswerForm> {
  late final List<TextEditingController> _fields;
  late final Set<String> _tasks;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final mine = widget.today.myAnswers;
    _fields = <TextEditingController>[for (var i = 0; i < widget.today.questions.length; i++) TextEditingController(text: i < mine.length ? mine[i] : '')];
    _tasks = <String>{...widget.today.myTaskIds};
  }

  @override
  void dispose() {
    for (final f in _fields) {
      f.dispose();
    }
    super.dispose();
  }

  Future<void> _send() async {
    if (_fields.every((f) => f.text.trim().isEmpty)) {
      toast(context, tr('checkins.e.answer_empty'));
      return;
    }
    setState(() => _busy = true);
    final out = await ref.read(checkinsProvider.notifier).answer(<String>[for (final f in _fields) f.text.trim()], <String>[..._tasks]);
    if (!mounted) return;
    setState(() => _busy = false);
    toast(context, out.ok ? tr('checkins.form.saved') : out.failure!.message);
  }

  Future<void> _excuse() async {
    final out = await ref.read(checkinsProvider.notifier).excuse(true);
    if (mounted && !out.ok) toastFailure(context, out.failure!);
  }

  @override
  Widget build(BuildContext context) {
    final c = ref.zk;
    final today = widget.today;
    final open = today.canEdit;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
        Text(tr('checkins.form.title'), style: TextStyle(fontWeight: FontWeight.w600, color: c.fg)),
        const SizedBox(height: 8),
        for (var i = 0; i < _fields.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: TextField(key: Key('ck-answer-$i'), controller: _fields[i], enabled: open && !_busy, minLines: 2, maxLines: 5, maxLength: 1000, decoration: InputDecoration(labelText: today.questions[i], border: const OutlineInputBorder())),
          ),
        if (open) ...<Widget>[
          Text(tr('checkins.form.tasks'), style: TextStyle(fontSize: 13, color: c.fgMuted)),
          const SizedBox(height: 4),
          if (today.myTasks.isEmpty)
            Text(tr('checkins.form.no_tasks'), style: TextStyle(fontSize: 12, color: c.fgMuted))
          else
            Wrap(spacing: 8, runSpacing: 4, children: <Widget>[
              for (final t in today.myTasks) FilterChip(key: Key('ck-task-${t.id}'), label: Text(t.title), selected: _tasks.contains(t.id), onSelected: (v) => setState(() => v ? _tasks.add(t.id) : _tasks.remove(t.id))),
            ]),
          const SizedBox(height: 8),
          if (today.answered) Text(tr('checkins.form.edit_hint'), style: TextStyle(fontSize: 12, color: c.fgMuted)),
          const SizedBox(height: 8),
          Wrap(spacing: 12, runSpacing: 8, children: <Widget>[
            FilledButton(key: const Key('ck-submit'), onPressed: _busy ? null : _send, child: Text(today.answered ? tr('checkins.form.update') : tr('checkins.form.submit'))),
            if (!today.answered) OutlinedButton(key: const Key('ck-excuse'), onPressed: _busy ? null : _excuse, child: Text(tr('checkins.excuse.button'))),
          ]),
          if (!today.answered) Padding(padding: const EdgeInsets.only(top: 6), child: Text(tr('checkins.excuse.hint'), style: TextStyle(fontSize: 12, color: c.fgMuted))),
        ],
      ]),
    );
  }
}

class _AnswerCard extends ConsumerWidget {
  const _AnswerCard({super.key, required this.who, required this.questions});
  final TeamAnswer who;
  final List<String> questions;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    final answers = who.answers;
    return Container(
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.border, width: 0.5))),
      padding: const EdgeInsetsDirectional.fromSTEB(16, 10, 16, 10),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
        Row(children: <Widget>[Text(who.userName, style: TextStyle(fontWeight: FontWeight.w600, color: c.fg)), if (who.edited) Padding(padding: const EdgeInsetsDirectional.only(start: 8), child: Text(tr('checkins.team.edited'), style: TextStyle(fontSize: 11, color: c.fgMuted)))]),
        for (var i = 0; i < answers.length; i++)
          if (answers[i].isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[if (i < questions.length) Text(questions[i], style: TextStyle(fontSize: 11, color: c.fgMuted)), Text(answers[i], style: TextStyle(fontSize: 14, color: c.fg))])),
        if (who.tasks.isNotEmpty) ...<Widget>[
          const SizedBox(height: 6),
          Text(tr('checkins.team.tasks'), style: TextStyle(fontSize: 11, color: c.fgMuted)),
          Wrap(spacing: 8, children: <Widget>[for (final t in who.tasks) ActionChip(key: Key('team-task-${t.id}'), label: Text(t.title), onPressed: () => context.push('/task/${t.id}'))]),
        ],
      ]),
    );
  }
}

class _HistoryView extends ConsumerWidget {
  const _HistoryView();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(checkinsHistoryProvider);
    final rounds = state.data;
    if (state.closed) return CenterNote(tr('section.view_denied'));
    if (rounds == null) return state.loaded && state.failure != null ? FailedNote(title: tr('mytasks.error.load'), failure: state.failure!, onRetry: () => ref.read(checkinsHistoryProvider.notifier).refresh()) : LoadingNote(text: tr('checkins.loading'));
    final c = ref.zk;
    return RefreshIndicator(
      onRefresh: () => ref.read(checkinsHistoryProvider.notifier).refresh(),
      child: rounds.isEmpty
          ? ListView(physics: const AlwaysScrollableScrollPhysics(), children: <Widget>[SizedBox(height: 320, child: CenterNote(tr('checkins.history.empty')))])
          : ListView(key: const Key('checkins-history'), physics: const AlwaysScrollableScrollPhysics(), children: <Widget>[
              for (final r in rounds)
                ExpansionTile(
                  key: Key('ck-round-${r.day}'),
                  title: Text(_dayText(r.day), style: TextStyle(color: c.fg)),
                  subtitle: Text(tr('checkins.roster.counts', <String, Object?>{for (final s in rosterStatuses) s: r.count(s)}), style: TextStyle(fontSize: 12, color: c.fgMuted)),
                  children: <Widget>[
                    if (!r.canSee)
                      Padding(padding: const EdgeInsets.all(16), child: Text(tr('checkins.history.locked'), style: TextStyle(color: c.fgMuted, fontSize: 13)))
                    else if (r.answers.isEmpty)
                      Padding(padding: const EdgeInsets.all(16), child: Text(tr('checkins.history.no_answers'), style: TextStyle(color: c.fgMuted, fontSize: 13)))
                    else
                      for (final a in r.answers) _AnswerCard(who: a, questions: r.questions),
                  ],
                ),
            ]),
    );
  }
}
