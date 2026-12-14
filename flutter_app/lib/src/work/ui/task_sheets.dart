import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../i18n/i18n.dart';
import '../../theme/zk_theme.dart';
import '../work_models.dart';
import '../work_text.dart';
import '../../theme/sheets.dart';

/// A line of text asked of the person (a title, a reason, a description). Null when they cancelled.
Future<String?> askText(BuildContext context, {required String title, String initial = '', String? hint, bool multiline = false, String? confirm}) {
  return showDialog<String>(
    context: context,
    builder: (context) => _AskText(title: title, initial: initial, hint: hint, multiline: multiline, confirm: confirm ?? tr('task.save')),
  );
}

class _AskText extends StatefulWidget {
  const _AskText({required this.title, required this.initial, required this.hint, required this.multiline, required this.confirm});
  final String title;
  final String initial;
  final String? hint;
  final bool multiline;
  final String confirm;

  @override
  State<_AskText> createState() => _AskTextState();
}

class _AskTextState extends State<_AskText> {
  late final TextEditingController _c = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(widget.title),
        content: TextField(key: const Key('ask-text'), controller: _c, autofocus: true, minLines: widget.multiline ? 3 : 1, maxLines: widget.multiline ? 8 : 1, decoration: InputDecoration(hintText: widget.hint)),
        actions: <Widget>[
          TextButton(key: const Key('ask-cancel'), onPressed: () => Navigator.of(context).pop(), child: Text(tr('task.cancel'))),
          FilledButton(key: const Key('ask-ok'), onPressed: () => Navigator.of(context).pop(_c.text), child: Text(widget.confirm)),
        ],
      );
}

/// One choice out of a few (a priority, a column). Null when the person closed it.
Future<T?> pickOne<T>(BuildContext context, {required String title, required List<({T value, String label, bool selected, Color? color})> options}) {
  return showZkSheet<T>(
    context: context,
    showDragHandle: true,
    builder: (context) => SafeArea(
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: <Widget>[
          Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 8), child: Align(alignment: AlignmentDirectional.centerStart, child: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)))),
          for (final o in options)
            ListTile(
              key: Key('pick-${o.value}'),
              leading: Icon(o.selected ? Icons.radio_button_checked : Icons.radio_button_unchecked, color: o.color),
              title: Text(o.label),
              onTap: () => Navigator.of(context).pop(o.value),
            ),
        ]),
      ),
    ),
  );
}

/// «لمين»: the people of the task's space, several at a time; the first ticked is the primary. A person of a higher rank carries «طلب»: giving them the task is only asking.
Future<List<String>?> pickPeople(BuildContext context, {required List<SheetPerson> people, required List<String> selected}) {
  return showZkSheet<List<String>>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (context) => _People(people: people, selected: selected),
  );
}

class _People extends ConsumerStatefulWidget {
  const _People({required this.people, required this.selected});
  final List<SheetPerson> people;
  final List<String> selected;

  @override
  ConsumerState<_People> createState() => _PeopleState();
}

class _PeopleState extends ConsumerState<_People> {
  late final List<String> _ids = <String>[...widget.selected];

  @override
  Widget build(BuildContext context) {
    final c = ref.zk;
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.7),
        child: Column(mainAxisSize: MainAxisSize.min, children: <Widget>[
          Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 4), child: Align(alignment: AlignmentDirectional.centerStart, child: Text(tr('task.assignee'), style: const TextStyle(fontWeight: FontWeight.w600)))),
          Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 8), child: Align(alignment: AlignmentDirectional.centerStart, child: Text(tr('task.assigneesHint'), style: TextStyle(fontSize: 12, color: c.fgMuted)))),
          Flexible(
            child: ListView(shrinkWrap: true, children: <Widget>[
              for (final p in widget.people)
                CheckboxListTile(
                  key: Key('person-${p.id}'),
                  value: _ids.contains(p.id),
                  title: Text(p.name),
                  subtitle: p.request ? Text('${tr('taskreq.tag')} · ${tr('taskreq.hint')}', style: TextStyle(fontSize: 12, color: c.warn)) : null,
                  onChanged: (on) => setState(() => on == true ? _ids.add(p.id) : _ids.remove(p.id)),
                ),
            ]),
          ),
          Padding(padding: const EdgeInsets.all(12), child: FilledButton(key: const Key('people-save'), onPressed: () => Navigator.of(context).pop(_ids), child: Text(tr('task.save')))),
        ]),
      ),
    );
  }
}

/// «ذكّرني»: three quick moments or a day of the person's choice at nine. Null when closed; else the moment (on the phone's clock).
Future<DateTime?> pickReminder(BuildContext context, {DateTime? now}) {
  final at = now ?? DateTime.now();
  final moments = quickMoments(at);
  return showZkSheet<DateTime>(
    context: context,
    showDragHandle: true,
    builder: (context) => SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, children: <Widget>[
        Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 8), child: Align(alignment: AlignmentDirectional.centerStart, child: Text(tr('reminder.dialog_task'), style: const TextStyle(fontWeight: FontWeight.w600)))),
        for (var i = 0; i < moments.length; i++) ListTile(key: Key('remind-$i'), leading: const Icon(Icons.alarm), title: Text(moments[i].label), onTap: () => Navigator.of(context).pop(moments[i].at)),
        ListTile(
          key: const Key('remind-pick'),
          leading: const Icon(Icons.event),
          title: Text(tr('reminder.field.when')),
          onTap: () async {
            final navigator = Navigator.of(context);
            final day = await showDatePicker(context: context, initialDate: at.add(const Duration(days: 1)), firstDate: at, lastDate: at.add(const Duration(days: 365 * 2)), builder: keepPickerSize);
            if (day != null) navigator.pop(DateTime(day.year, day.month, day.day, 9));
          },
        ),
      ]),
    ),
  );
}
