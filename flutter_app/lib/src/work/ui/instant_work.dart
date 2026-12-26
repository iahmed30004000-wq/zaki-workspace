import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../i18n/i18n.dart';
import '../../net/api_result.dart';
import '../../theme/sheets.dart';
import '../../theme/zk_theme.dart';
import '../work_models.dart';
import '../work_state.dart';
import 'task_sheets.dart';
import 'work_widgets.dart';

/// «+ مهمة فورية» (the site's `InstantWorkButton`, the owner's ask of 2026-10-27): one small form — what is wanted, for whom (the people of the space one is
/// in), the priority and the day. Nothing is drawn while the owner's switch is off or the person may not add tasks: the site says so (`GET /api/instant`) and
/// refuses on its own anyway. [onSent] lets the list under it read itself again.
class InstantTaskButton extends ConsumerStatefulWidget {
  const InstantTaskButton({super.key, this.onSent});

  final VoidCallback? onSent;

  @override
  ConsumerState<InstantTaskButton> createState() => _InstantTaskButtonState();
}

class _InstantTaskButtonState extends ConsumerState<InstantTaskButton> {
  InstantInfo? _info;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final r = await ref.read(workRepositoryProvider).instant();
    if (!mounted) return;
    // a side note of the screen: a refusal or no network is never an error on it
    if (r case Ok(:final value)) setState(() => _info = value);
  }

  Future<void> _open(InstantInfo info) async {
    final messenger = ScaffoldMessenger.of(context);
    final said = await showZkSheet<String>(context: context, isScrollControlled: true, showDragHandle: true, builder: (_) => InstantTaskSheet(info: info));
    if (said == null) return;
    toastTo(messenger, said);
    widget.onSent?.call();
  }

  @override
  Widget build(BuildContext context) {
    final info = _info;
    if (info == null || !info.task) return const SizedBox.shrink();
    // at the start of the line, with room under it: nothing of this is drawn (not even the room) while the site does not offer the button
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: FilledButton.tonalIcon(
          key: const Key('instant-task'),
          style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
          onPressed: () => _open(info),
          icon: const Icon(Icons.add_rounded, size: 20),
          label: Text(tr('instant.task.button')),
        ),
      ),
    );
  }
}

/// The form: the line, «لمين» (one or more; the first is the task's own), the priority and the day (the company's default until changed, or none).
class InstantTaskSheet extends ConsumerStatefulWidget {
  const InstantTaskSheet({super.key, required this.info});

  final InstantInfo info;

  @override
  ConsumerState<InstantTaskSheet> createState() => _InstantTaskSheetState();
}

class _InstantTaskSheetState extends ConsumerState<InstantTaskSheet> {
  final TextEditingController _title = TextEditingController();
  final TextEditingController _details = TextEditingController();
  List<String> _people = <String>[];
  String _priority = 'NORMAL';
  late String? _due = widget.info.defaultDue;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _title.dispose();
    _details.dispose();
    super.dispose();
  }

  bool get _ready => _title.text.trim().isNotEmpty && _people.isNotEmpty;

  String _dueText(String due) => due.replaceFirst('T', '  ');

  Future<void> _pickPeople() async {
    final ids = await pickPeople(context, people: widget.info.people, selected: _people);
    if (ids != null && mounted) setState(() => _people = ids);
  }

  Future<void> _pickPriority() async {
    final c = ref.zk;
    final p = await pickOne<String>(context, title: tr('instant.field.priority'), options: <({String value, String label, bool selected, Color? color})>[
      for (final v in const <String>['URGENT', 'HIGH', 'NORMAL', 'LOW']) (value: v, label: priorityText(v), selected: _priority == v, color: priorityColor(c, v)),
    ]);
    if (p != null && mounted) setState(() => _priority = p);
  }

  Future<void> _pickDue() async {
    final now = DateTime.now();
    final parsed = _due == null ? null : DateTime.tryParse(_due!);
    final initial = parsed ?? now;
    final day = await showDatePicker(context: context, initialDate: initial, firstDate: DateTime(now.year - 1), lastDate: DateTime(now.year + 5), builder: keepPickerSize);
    if (day == null || !mounted) return;
    final time = await showTimePicker(context: context, initialTime: TimeOfDay(hour: parsed?.hour ?? 9, minute: parsed?.minute ?? 0), builder: keepPickerSize);
    if (time == null || !mounted) return;
    String two(int n) => n.toString().padLeft(2, '0');
    setState(() => _due = '${day.year}-${two(day.month)}-${two(day.day)}T${two(time.hour)}:${two(time.minute)}');
  }

  Future<void> _send() async {
    if (!_ready || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final r = await ref.read(workRepositoryProvider).instantTask(title: _title.text, assigneeIds: _people, priority: _priority, dueDate: _due, description: _details.text);
    if (!mounted) return;
    switch (r) {
      case Ok(:final value):
        // a person of a higher rank was ASKED, not assigned
        Navigator.of(context).pop(tr(value ? 'taskreq.created' : 'instant.task.sent'));
      case Err(:final failure):
        setState(() {
          _busy = false;
          _error = failure.message;
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = ref.zk;
    final people = widget.info.people;
    // in the order they were picked: the first is the task's own
    final names = <String>[for (final id in _people) for (final p in people) if (p.id == id) p.name];
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: <Widget>[
            Row(children: <Widget>[
              Icon(Icons.bolt_rounded, size: 22, color: c.accent),
              const SizedBox(width: 6),
              Text(tr('instant.task.button'), style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: c.fg)),
            ]),
            const SizedBox(height: 12),
            TextField(
              key: const Key('instant-title'),
              controller: _title,
              autofocus: true,
              maxLength: 280,
              readOnly: _busy,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(counterText: '', hintText: tr('instant.field.title')),
            ),
            const SizedBox(height: 8),
            _Field(
              key: const Key('instant-people'),
              label: tr('instant.field.people'),
              value: people.isEmpty ? tr('instant.field.nobody') : names.isEmpty ? tr('instant.pick_person') : names.join(' · '),
              icon: Icons.group_outlined,
              onTap: _busy || people.isEmpty ? null : _pickPeople,
            ),
            _Field(key: const Key('instant-priority'), label: tr('instant.field.priority'), value: priorityText(_priority), icon: Icons.flag_outlined, onTap: _busy ? null : _pickPriority),
            _Field(
              key: const Key('instant-due'),
              label: tr('instant.field.due'),
              value: _due == null ? tr('today.quick.no_date') : _dueText(_due!),
              icon: Icons.event_outlined,
              onTap: _busy ? null : _pickDue,
              trailing: _due == null ? null : IconButton(key: const Key('instant-due-clear'), tooltip: tr('today.quick.no_date'), icon: const Icon(Icons.close_rounded), onPressed: _busy ? null : () => setState(() => _due = null)),
            ),
            const SizedBox(height: 4),
            TextField(key: const Key('instant-details'), controller: _details, minLines: 2, maxLines: 4, readOnly: _busy, decoration: InputDecoration(hintText: tr('instant.field.details'))),
            if (_error != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_error!, key: const Key('instant-error'), style: TextStyle(fontSize: 13, color: c.danger))),
            const SizedBox(height: 12),
            SizedBox(height: 48, child: FilledButton(key: const Key('instant-send'), onPressed: _ready && !_busy ? _send : null, child: Text(tr('instant.send')))),
          ]),
        ),
      ),
    );
  }
}

/// A row of the form: its label, what is chosen, and a tap that changes it (44+ tall).
class _Field extends ConsumerWidget {
  const _Field({super.key, required this.label, required this.value, required this.icon, required this.onTap, this.trailing});

  final String label;
  final String value;
  final IconData icon;
  final VoidCallback? onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 52),
        child: Row(children: <Widget>[
          Icon(icon, size: 22, color: c.fgMuted),
          const SizedBox(width: 12),
          Expanded(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
              Text(label, style: TextStyle(fontSize: 12, color: c.fgMuted)),
              Text(value, style: TextStyle(fontSize: 15, height: 1.3, color: c.fg)),
            ]),
          ),
          ?trailing,
        ]),
      ),
    );
  }
}
