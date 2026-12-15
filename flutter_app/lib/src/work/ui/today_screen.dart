import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../auth/session.dart';
import '../../i18n/i18n.dart';
import '../../theme/glass.dart';
import '../../theme/palettes.g.dart';
import '../../theme/zk_theme.dart';
import '../company_panel.dart';
import '../work_models.dart';
import '../work_state.dart';
import '../work_text.dart';
import 'today_hero.dart';
import 'work_widgets.dart';
import '../../theme/sheets.dart';

/// The numbers of «اليوم» around its card: the title where the chat list has its own (so the title does not jump between the places of the bar),
/// and «مهمة جديدة» where the chat list has «جديد».
abstract final class TodayLook {
  /// The greeting is the place's title: the chat list's size, in a row of the bars' height, 16 from the start.
  static const double title = 26;
  static const double titleRow = GlassSpec.button;

  /// «مهمة جديدة»: a round accent button of 56 at the bottom end, 16 above the bar (Kotlin's `RoundFab`, the chat list's «جديد»), and the room the
  /// last line keeps above it.
  static const double fab = 56;
  static const double fabRoom = fab + 16 + 8;
}

/// The day's quick add when the person may add to it, or none: never over «ما إلك صلاحية» (a day kept from before does not open the form to a person
/// the site now refuses), nor with no space or no project to add to. «مهمة جديدة» stands by it, and the day keeps room at its foot by it. Pure.
QuickAdd? todayQuickAdd(TodayState state) {
  final answer = state.answer;
  final quick = answer?.quickAdd;
  return !state.closed && answer != null && answer.hasSpaces && quick != null && quick.targets.isNotEmpty ? quick : null;
}

/// «مهمة جديدة»: «اليوم»'s round accent button at the bottom END (the left in Arabic), 16 above the bar (Kotlin's `RoundFab`, the chat list's
/// «جديد»). The bar's frame stands it in its floating place while the day is on screen, so a toast floats above it and never over it (step 7h,
/// `NavShell`). It opens the quick add in a sheet (the site's inline form, Kotlin's dialog), which closes on success, and the day says where the
/// task landed. The sheet opens over the whole app (the root navigator), so it stands above the keyboard and the phone's own bar: inside the shell
/// both are taken out of the screen's measures, and the form slid under them (the review of step 7a).
class TodayNewTaskButton extends StatelessWidget {
  const TodayNewTaskButton({super.key, required this.quick});
  final QuickAdd quick;

  @override
  Widget build(BuildContext context) => GlassButton(
        key: const Key('today-new-task'),
        icon: Icons.add_rounded,
        label: tr('task.new'),
        size: TodayLook.fab,
        iconSize: 28,
        tone: GlassTone.accent,
        onPressed: () => openQuickAdd(context, quick),
      );
}

/// Opens the quick add in a sheet over the whole app and says where the task landed. Shared by «مهمة جديدة» and the top bar's «جديد». The app's messenger is
/// taken now: the button leaves when the day stops offering the quick add while the sheet is open, and the word of where the task landed is still said
/// (the last look at step 7h).
Future<void> openQuickAdd(BuildContext context, QuickAdd quick) async {
  final messenger = ScaffoldMessenger.of(context);
  final landed = await showZkSheet<String>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => QuickAddSheet(quick: quick),
  );
  if (landed != null) toastTo(messenger, tr('today.quick.added_in', <String, Object?>{'name': landed}));
}

/// «اليوم» (F2): the person's day in the space they are in — the greeting, «المهمّة الجاية», what is late, what is today, what waits for them, what
/// they were mentioned in, their reminders — and «مهمة جديدة». It opens at once from what the phone kept and says calmly when the network is down.
class TodayScreen extends ConsumerStatefulWidget {
  const TodayScreen({super.key});

  @override
  ConsumerState<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends ConsumerState<TodayScreen> {
  bool _showRest = false;

  @override
  void initState() {
    super.initState();
    // opening the tab reads the day again (a task changed on its own screen shows here at once)
    unawaited(Future<void>.microtask(() => ref.read(todayProvider.notifier).refresh()));
  }

  Future<void> _open(String taskId) async {
    await context.push('/task/$taskId');
    if (mounted) unawaited(ref.read(todayProvider.notifier).refresh());
  }

  Future<void> _tick(String taskId) async {
    tickFeedback();
    final failure = await ref.read(todayProvider.notifier).complete(taskId);
    if (!mounted) return;
    toast(context, failure == null ? tr('today.done_toast') : (hasWord(failure.key ?? '') ? failure.message : tr('today.done_failed')));
  }

  /// Pulled down: the day, and the owner's numbers and who is online with it.
  Future<void> _refreshAll() {
    ref
      ..invalidate(companyNumbersProvider)
      ..invalidate(presenceProvider);
    return ref.read(todayProvider.notifier).refresh();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(todayProvider);
    final c = ref.zk;
    final answer = state.answer;
    final failure = state.failure;
    // the day keeps room at its foot for «مهمة جديدة» by the rule the bar's frame stands the button by
    final canAdd = todayQuickAdd(state) != null;
    final bottom = MediaQuery.paddingOf(context).bottom;
    return Scaffold(
      backgroundColor: c.surface,
      body: Stack(children: <Widget>[
        Positioned.fill(
          child: SafeArea(
            bottom: false,
            child: Column(children: <Widget>[
              if (failure != null && failure.offline && answer != null) QuietBar(failure.message),
              Expanded(
                child: !state.loaded && answer == null
                    ? const LoadingNote()
                    : state.closed
                        ? CenterNote(tr('section.view_denied'))
                        : answer == null
                            ? FailedNote(title: tr('mytasks.error.load'), failure: failure!, onRetry: () => ref.read(todayProvider.notifier).refresh())
                            : RefreshIndicator(onRefresh: _refreshAll, child: _body(answer, state, c, bottom: bottom, roomForNew: canAdd)),
              ),
            ]),
          ),
        ),
      ]),
    );
  }

  Widget _body(TodayAnswer a, TodayState state, ZkColors c, {required double bottom, required bool roomForNew}) {
    final me = ref.watch(sessionProvider).me;
    final greeting = greetingOf(a.period, a.firstName, me?.name ?? '');
    final head = _Head(greeting: greeting, line: <String>[a.dateLabel, a.spaceName ?? ''].where((s) => s.isNotEmpty).join(' · '));
    if (!a.hasSpaces) {
      return ListView(physics: const AlwaysScrollableScrollPhysics(), children: <Widget>[
        head,
        SizedBox(height: 320, child: CenterNote(tr('today.empty.no_space_title'), hint: tr('today.empty.no_space_hint'))),
      ]);
    }
    final counts = a.counts;
    final total = counts.doneToday + counts.overdue + counts.today;
    final later = _showRest ? a.later : a.later.take(5).toList(growable: false);
    final nothingDueButLater = a.overdue.isEmpty && a.today.isEmpty && a.later.isNotEmpty;
    final quick = a.quickAdd;
    // the floating bar of the shell stands at the bottom (MediaQuery holds it): the day ends above it, and above «مهمة جديدة»
    return ListView(key: const Key('today-list'), physics: const AlwaysScrollableScrollPhysics(), padding: EdgeInsets.only(bottom: bottom + (roomForNew ? TodayLook.fabRoom : 24)), children: <Widget>[
      head,
      const _PresenceLine(),
      const _CompanyCard(),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
        child: TodayHero(mission: a.mission, canAdd: roomForNew, onOpen: () => _open(a.mission!.id), onDone: () => _tick(a.mission!.id)),
      ),
      if (total > 0) _Progress(done: counts.doneToday, total: total),
      if (a.overdue.isNotEmpty) ...<Widget>[
        SectionHeading(tr('mytasks.due.overdue'), count: a.overdue.length, color: c.danger),
        for (final t in a.overdue) _row(t),
      ],
      // nothing due but later work: the day's heading says so, as the site's «اليوم» group does (the card above says there is no mission)
      if (a.today.isNotEmpty || nothingDueButLater) ...<Widget>[
        SectionHeading(tr('today.tasks.title'), count: a.today.length),
        for (final t in a.today) _row(t),
        if (a.today.isEmpty)
          Padding(padding: const EdgeInsets.fromLTRB(16, 4, 16, 8), child: Text(tr('today.tasks.nothing_today'), key: const Key('today-nothing'), style: TextStyle(fontSize: 14, color: c.fgMuted))),
      ],
      if (a.later.isNotEmpty) ...<Widget>[
        SectionHeading(tr('today.tasks.later'), count: a.later.length),
        for (final t in later) _row(t),
        if (!_showRest && a.later.length > later.length)
          TextButton(key: const Key('today-show-rest'), onPressed: () => setState(() => _showRest = true), child: Text(tr('today.tasks.show_rest', <String, Object?>{'n': a.later.length - later.length}))),
      ],
      // nowhere to add a task: said where the inline form used to be (the button is not offered)
      if (quick != null && quick.targets.isEmpty)
        Padding(padding: const EdgeInsets.fromLTRB(16, 16, 16, 0), child: Text(tr('today.quick.no_target_title'), key: const Key('quick-no-target'), style: TextStyle(fontSize: 13, color: c.fgMuted))),
      if ((a.waiting?.total ?? 0) > 0) ...<Widget>[
        SectionHeading(tr('appshell.work.waiting'), count: a.waiting!.total),
        for (final r in a.waiting!.rows) _InboxTile(row: r),
      ],
      if ((a.mentions?.total ?? 0) > 0) ...<Widget>[
        SectionHeading(tr('today.mentions.title'), count: a.mentions!.total),
        for (final r in a.mentions!.rows) _InboxTile(row: r, count: r.count),
      ],
      if (a.followUps.isNotEmpty) ...<Widget>[
        SectionHeading(tr('today.follow.title'), count: a.followUps.length),
        for (final f in a.followUps) _Plain(title: f.title, trailing: f.dueLabel, late: f.late),
      ],
      if (state.reminders.isNotEmpty) ...<Widget>[
        SectionHeading(tr('reminder.title'), count: state.reminders.length),
        for (final r in state.reminders) _ReminderTile(reminder: r, onDone: () => ref.read(todayProvider.notifier).dismissReminder(r.id), onOpen: r.taskId == null ? null : () => _open(r.taskId!)),
      ],
      if (a.pinned.isNotEmpty) ...<Widget>[
        SectionHeading(tr('pin.card.title'), count: a.pinned.length),
        for (final p in a.pinned) TaskTile(key: Key('pinned-${p.id}'), title: p.title, done: p.completed, priority: 'NORMAL', meta: p.projectName, pinned: true, canTick: false, onTap: () => _open(p.id)),
      ],
      if (a.projects.isNotEmpty) ...<Widget>[
        SectionHeading(tr('today.projects.title'), count: a.projects.length),
        for (final p in a.projects) _Plain(title: p.name, trailing: tr('today.projects.open', <String, Object?>{'n': p.openTasks}), sub: p.statusLabel),
      ],
      if (a.hasWeek) _Week(done: a.weekDone, total: a.weekTotal),
      if (a.unreadChat > 0) _Plain(title: tr('today.dash.unread'), trailing: '${a.unreadChat}', onTap: () => context.go('/')),
    ]);
  }

  Widget _row(TodayTask t) => TaskTile(
        key: Key('today-task-${t.id}'),
        tickKey: Key('tick-${t.id}'),
        title: t.title,
        done: false,
        priority: t.priority,
        meta: t.projectName,
        dueLabel: t.dueLabel,
        late: ref.read(todayProvider).answer?.overdue.any((o) => o.id == t.id) ?? false,
        canTick: t.editable,
        onTick: () => _tick(t.id),
        onTap: () => _open(t.id),
      );
}

/// The top of the day: the greeting as the place's title (where the chat list has «الدردشة»), the date and the space under it.
class _Head extends ConsumerWidget {
  const _Head({required this.greeting, required this.line});
  final String greeting;
  final String line;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: TodayLook.titleRow),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            // the title of every place of the bar grows with the phone's letters as far as the others do (`GlassSpec.titleScale`)
            child: MediaQuery.withClampedTextScaling(
              maxScaleFactor: GlassSpec.titleScale,
              child: Text(greeting, key: const Key('today-greeting'), style: TextStyle(fontSize: TodayLook.title, height: 1.2, fontWeight: FontWeight.w700, color: c.fg)),
            ),
          ),
        ),
        if (line.isNotEmpty) Text(line, key: const Key('today-date'), style: TextStyle(fontSize: 14, height: 1.5, color: c.fgMuted)),
      ]),
    );
  }
}

class _Progress extends ConsumerWidget {
  const _Progress({required this.done, required this.total});
  final int done;
  final int total;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
        Text(tr('today.tasks.progress', <String, Object?>{'done': done, 'total': total}), key: const Key('today-progress'), style: TextStyle(fontSize: 12, color: c.fgMuted)),
        const SizedBox(height: 4),
        LinearProgressIndicator(value: total == 0 ? 0 : done / total, minHeight: 4, backgroundColor: c.surface2, color: c.accent, borderRadius: BorderRadius.circular(2)),
      ]),
    );
  }
}

class _Week extends ConsumerWidget {
  const _Week({required this.done, required this.total});
  final int done;
  final int total;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
        Text(tr('today.dash.week'), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: c.fgMuted)),
        const SizedBox(height: 4),
        Text(tr('today.dash.week_of', <String, Object?>{'done': done, 'total': total}), style: TextStyle(fontSize: 13, color: c.fg)),
        const SizedBox(height: 4),
        LinearProgressIndicator(value: total == 0 ? 0 : done / total, minHeight: 4, backgroundColor: c.surface2, color: c.ok),
      ]),
    );
  }
}

/// A line that says something and leads nowhere (or somewhere, when [onTap] is given).
class _Plain extends ConsumerWidget {
  const _Plain({required this.title, this.trailing, this.sub, this.late = false, this.onTap});
  final String title;
  final String? trailing;
  final String? sub;
  final bool late;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    return Material(
      color: c.surface,
      child: InkWell(
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.border, width: 0.5))),
          padding: const EdgeInsetsDirectional.fromSTEB(16, 10, 16, 10),
          child: Row(children: <Widget>[
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
                Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, color: c.fg)),
                if (sub != null && sub!.isNotEmpty) Text(sub!, style: TextStyle(fontSize: 12, color: c.fgMuted)),
              ]),
            ),
            if (trailing != null && trailing!.isNotEmpty) Text(trailing!, style: TextStyle(fontSize: 12, color: late ? c.danger : c.fgMuted)),
          ]),
        ),
      ),
    );
  }
}

class _InboxTile extends StatelessWidget {
  const _InboxTile({required this.row, this.count});
  final InboxRow row;
  final int? count;

  @override
  Widget build(BuildContext context) {
    final route = appRouteOf(row.href);
    return _Plain(title: row.title, sub: row.place, trailing: count != null && count! > 0 ? '$count' : null, onTap: route == null ? null : () => unawaited(context.push(route)));
  }
}

class _ReminderTile extends ConsumerWidget {
  const _ReminderTile({required this.reminder, required this.onDone, this.onOpen});
  final Reminder reminder;
  final VoidCallback onDone;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    final when = DateTime.tryParse(reminder.dueAt);
    return Material(
      color: c.surface,
      child: InkWell(
        onTap: onOpen,
        child: Container(
          decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.border, width: 0.5))),
          padding: const EdgeInsetsDirectional.fromSTEB(16, 4, 4, 4),
          child: Row(children: <Widget>[
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
                Text(reminder.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, color: c.fg)),
                if (when != null) Text(reminder.fired ? tr('reminder.fired') : (dueChipOf(reminder.dueAt)?.label ?? ''), style: TextStyle(fontSize: 12, color: reminder.fired ? c.warn : c.fgMuted)),
              ]),
            ),
            TextButton(key: Key('reminder-done-${reminder.id}'), onPressed: onDone, child: Text(tr('reminder.done'))),
          ]),
        ),
      ),
    );
  }
}

/// «مهمة جديدة» in a sheet: a line, a due day (none, today, tomorrow) and, when the site offers more than one project, where it lands. It closes with
/// the name of the space the task landed in; a refusal stays in the sheet, in the site's words, with the text kept.
class QuickAddSheet extends ConsumerStatefulWidget {
  const QuickAddSheet({super.key, required this.quick});
  final QuickAdd quick;

  @override
  ConsumerState<QuickAddSheet> createState() => _QuickAddSheetState();
}

class _QuickAddSheetState extends ConsumerState<QuickAddSheet> {
  final TextEditingController _text = TextEditingController();
  String _day = 'none';
  int _target = 0;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    final title = _text.text.trim();
    final targets = widget.quick.targets;
    if (title.isEmpty || targets.isEmpty || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final target = targets[_target.clamp(0, targets.length - 1)];
    final due = switch (_day) { 'today' => widget.quick.dueToday, 'tomorrow' => widget.quick.dueTomorrow, _ => null };
    final failure = await ref.read(todayProvider.notifier).quickAdd(title, target, dueDate: due);
    if (!mounted) return;
    if (failure != null) {
      setState(() {
        _busy = false;
        _error = failure.message;
      });
      return;
    }
    // the sheet's OWN route closes, whatever stands above it by now (the ring of a call): a plain pop would close that one instead
    final route = ModalRoute.of(context);
    if (route == null) return;
    if (route.isCurrent) {
      Navigator.of(context).pop(target.workspaceName);
    } else {
      Navigator.of(context).removeRoute(route, target.workspaceName);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = ref.zk;
    final targets = widget.quick.targets;
    // above the keyboard, inside the phone's own bar, and scrolling when the room left is shorter than the form (a small phone, large text)
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          key: const Key('quick-add-scroll'),
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: _form(c, targets),
        ),
      ),
    );
  }

  Widget _form(ZkColors c, List<QuickTarget> targets) {
    // while the task is on its way nothing changes under it: the choices it was sent with are the ones on screen, and no list of projects opens
    // over the sheet as it closes
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: <Widget>[
        Text(tr('task.new'), key: const Key('quick-add-title'), style: TextStyle(fontSize: 18, height: 1.4, fontWeight: FontWeight.w700, color: c.fg)),
        const SizedBox(height: 12),
        TextField(
          key: const Key('quick-add-field'),
          controller: _text,
          autofocus: true,
          readOnly: _busy,
          textInputAction: TextInputAction.done,
          maxLength: 280,
          onSubmitted: (_) => _add(),
          decoration: InputDecoration(counterText: '', hintText: tr('today.quick.inline_placeholder')),
        ),
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 8, children: <Widget>[
          for (final d in const <String>['none', 'today', 'tomorrow'])
            ChoiceChip(
              key: Key('quick-day-$d'),
              label: Text(switch (d) { 'today' => tr('time.today'), 'tomorrow' => tr('time.tomorrow'), _ => tr('today.quick.no_date') }),
              selected: _day == d,
              onSelected: _busy ? null : (_) => setState(() => _day = d),
            ),
        ]),
        if (targets.length > 1)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: DropdownButton<int>(
              key: const Key('quick-target'),
              isExpanded: true,
              value: _target.clamp(0, targets.length - 1),
              hint: Text(tr('today.quick.choose_space')),
              items: <DropdownMenuItem<int>>[for (var i = 0; i < targets.length; i++) DropdownMenuItem<int>(value: i, child: Text(<String>[targets[i].workspaceName, targets[i].projectName].where((s) => s.isNotEmpty).join(' · ')))],
              onChanged: _busy ? null : (i) => setState(() => _target = i ?? 0),
            ),
          ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Semantics(
              liveRegion: true,
              child: DecoratedBox(
                key: const Key('quick-add-error'),
                decoration: BoxDecoration(color: c.surface2, borderRadius: BorderRadius.circular(10)),
                child: Padding(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10), child: Text(_error!, style: TextStyle(fontSize: 14, color: c.danger))),
              ),
            ),
          ),
        const SizedBox(height: 16),
        FilledButton(
          key: const Key('quick-add-send'),
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(HeroLook.buttonRadius))),
          onPressed: _busy ? null : _add,
          child: Text(tr('today.quick.submit')),
        ),
      ]);
  }
}

/// «واحد متصل»: a small line under the greeting saying how many are at their screen now, with a green dot. Nothing when the site sends no one.
class _PresenceLine extends ConsumerWidget {
  const _PresenceLine();

  /// The site's own forms of the number: one, two, a few (3–10), many.
  static String _words(int n) => switch (n) {
        1 => tr('shell.dock.online.one'),
        2 => tr('shell.dock.online.two'),
        >= 3 && <= 10 => tr('shell.dock.online.few', <String, Object?>{'n': n}),
        _ => tr('shell.dock.online.many', <String, Object?>{'n': n}),
      };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final n = ref.watch(presenceProvider).value?.online ?? 0;
    if (n <= 0) return const SizedBox.shrink();
    final c = ref.zk;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
      child: Row(children: <Widget>[
        DecoratedBox(decoration: BoxDecoration(color: c.ok, shape: BoxShape.circle), child: const SizedBox(width: 8, height: 8)),
        const SizedBox(width: 8),
        Text(_words(n), key: const Key('today-presence'), style: TextStyle(fontSize: 13, color: c.fgMuted)),
      ]),
    );
  }
}

/// «أرقام اليوم» of the company, for the owner only (the site answers nobody else): late, done today, kept deadlines, and who was active. A missing
/// rate is «—», never a zero.
class _CompanyCard extends ConsumerWidget {
  const _CompanyCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final n = ref.watch(companyNumbersProvider).value;
    if (n == null) return const SizedBox.shrink();
    final c = ref.zk;
    Widget tile(String key, String label, String value, {Color? color}) => Expanded(
          child: Column(key: Key(key), crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
            Text(value, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: color ?? c.fg)),
            const SizedBox(height: 2),
            Text(label, style: TextStyle(fontSize: 12, color: c.fgMuted)),
          ]),
        );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: DecoratedBox(
        key: const Key('today-company'),
        decoration: BoxDecoration(color: c.surface2, borderRadius: BorderRadius.circular(12), border: Border.all(color: c.border, width: 0.5)),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
            Text(tr('cp.kpi.title'), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: c.fgMuted)),
            const SizedBox(height: 10),
            Row(children: <Widget>[
              tile('company-overdue', tr('cp.kpi.overdue'), '${n.overdue}', color: n.overdue > 0 ? c.danger : null),
              tile('company-done', tr('cp.kpi.done_today'), '${n.doneToday}'),
            ]),
            const SizedBox(height: 12),
            Row(children: <Widget>[
              tile('company-ontime', tr('cp.kpi.on_time'), n.onTimeRate == null ? '—' : '${n.onTimeRate}%'),
              tile('company-active', tr('cp.kpi.active'), tr('cp.kpi.active_value', <String, Object?>{'n': n.active, 'total': n.staff})),
            ]),
          ]),
        ),
      ),
    );
  }
}
