import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../i18n/i18n.dart';
import '../../work/ui/work_widgets.dart' show LoadingNote;
import '../../net/api_result.dart';
import '../../theme/palettes.g.dart' show ZkColors;
import '../../theme/zk_theme.dart';
import '../chat_models.dart';
import '../chat_state.dart';
import 'avatar.dart';
import '../../theme/sheets.dart';

/// «رسالة جديدة» and «مجموعة جديدة» (F1c): the people of the chat directory, one tap opens a private chat; «مجموعة جديدة» picks several, asks for a name and creates the group.
/// Pops with the id of the conversation to open, or null. Over the whole app, above the bar (see `showFilterSheet`).
Future<String?> showNewChatSheet(BuildContext context) => showZkSheet<String>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => const NewChatSheet(),
    );

class NewChatSheet extends ConsumerStatefulWidget {
  const NewChatSheet({super.key});

  @override
  ConsumerState<NewChatSheet> createState() => _NewChatSheetState();
}

class _NewChatSheetState extends ConsumerState<NewChatSheet> {
  List<DirectoryPerson>? _people;
  bool _loading = true;
  bool _failed = false;
  bool _group = false;
  bool _busy = false;
  String? _error;
  String _query = '';
  final List<String> _picked = <String>[];
  final TextEditingController _name = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    final r = await ref.read(chatRepositoryProvider).directory();
    if (!mounted) return;
    setState(() {
      _loading = false;
      if (r is Ok<List<DirectoryPerson>>) {
        _people = r.value;
      } else {
        _failed = true;
      }
    });
  }

  Future<void> _dm(DirectoryPerson p) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final r = await ref.read(chatRepositoryProvider).startDm(p.userId);
    if (!mounted) return;
    if (r is Ok<String>) {
      Navigator.of(context).pop(r.value);
      return;
    }
    setState(() {
      _busy = false;
      _error = tr('chath.dm.open_failed');
    });
  }

  Future<void> _create() async {
    if (_busy) return;
    final name = _name.text.trim();
    if (name.length < 2) {
      setState(() => _error = tr('chath.group.name_hint'));
      return;
    }
    if (_picked.isEmpty) {
      setState(() => _error = tr('chath.group.needs_people'));
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final r = await ref.read(chatRepositoryProvider).createGroup(name, _picked);
    if (!mounted) return;
    if (r is Ok<String>) {
      Navigator.of(context).pop(r.value);
      return;
    }
    setState(() {
      _busy = false;
      _error = tr('chath.group.failed');
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = ref.zk;
    final head = <Widget>[
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Align(alignment: AlignmentDirectional.centerStart, child: Text(tr(_group ? 'chath.group.title' : 'chath.dm.title'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700))),
      ),
      if (_group)
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
          child: TextField(key: const Key('group-name'), controller: _name, maxLength: 60, decoration: InputDecoration(labelText: tr('chath.group.name'), hintText: tr('chath.group.name_hint'), isDense: true, counterText: '')),
        ),
      Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
        child: TextField(
          key: const Key('people-search'),
          decoration: InputDecoration(hintText: tr('chath.dm.search_hint'), prefixIcon: const Icon(Icons.search), isDense: true),
          onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
        ),
      ),
      if (!_group)
        ListTile(key: const Key('new-group'), leading: CircleAvatar(backgroundColor: c.accent, child: Icon(Icons.group_add, color: c.accentFg)), title: Text(tr('chath.group.new')), onTap: () => setState(() => _group = true)),
      if (_group) Padding(padding: const EdgeInsets.fromLTRB(16, 4, 16, 2), child: Align(alignment: AlignmentDirectional.centerStart, child: Text(tr('chath.group.people'), style: TextStyle(fontSize: 13, color: c.fgMuted, fontWeight: FontWeight.w600)))),
      if (_group && _picked.isNotEmpty) _chips(c),
    ];
    final tail = <Widget>[
      if (_error != null) Padding(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4), child: Text(_error!, key: const Key('new-chat-error'), style: TextStyle(color: c.danger))),
      if (_group)
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
          child: SizedBox(width: double.infinity, child: FilledButton(key: const Key('group-create'), onPressed: _busy ? null : _create, child: Text(tr('chath.group.create')))),
        ),
    ];
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * 0.78,
          // With room: the list takes what the form leaves. Without (a phone lying down, the keyboard up) the whole sheet scrolls, the list at a height
          // of its own, so the form is never squeezed to nothing and nothing overflows.
          child: LayoutBuilder(
            builder: (context, box) {
              // The three parts keep their own keys: the keyboard makes the sheet tight (the column becomes a scroll) while a field is being typed in, and a
              // part that changes parent with a GlobalKey keeps its state — the text, the focus, the list's place — (the independent review of step 7o)
              final top = KeyedSubtree(key: _headKey, child: Column(mainAxisSize: MainAxisSize.min, children: head));
              final people = KeyedSubtree(key: _listKey, child: _list(c));
              final foot = KeyedSubtree(key: _tailKey, child: Column(mainAxisSize: MainAxisSize.min, children: tail));
              return box.maxHeight >= _roomForList
                  ? Column(children: <Widget>[top, Expanded(child: people), foot])
                  : SingleChildScrollView(key: const Key('new-chat-scroll'), child: Column(children: <Widget>[top, SizedBox(height: _listWhenTight, child: people), foot]));
            },
          ),
        ),
      ),
    );
  }

  final GlobalKey _headKey = GlobalKey();
  final GlobalKey _listKey = GlobalKey();
  final GlobalKey _tailKey = GlobalKey();

  /// The least height of the sheet that holds the form and a list worth scrolling; under it the sheet scrolls as a whole.
  static const double _roomForList = 420;

  /// The list's height inside the scrolling sheet.
  static const double _listWhenTight = 240;

  Widget _chips(ZkColors c) {
    final byId = <String, DirectoryPerson>{for (final p in _people ?? const <DirectoryPerson>[]) p.userId: p};
    return SizedBox(
      height: 44,
      child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 12), children: <Widget>[
        for (final id in _picked)
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 6),
            child: InputChip(key: Key('chip-$id'), label: Text(byId[id]?.name ?? ''), onDeleted: () => setState(() => _picked.remove(id))),
          ),
      ]),
    );
  }

  Widget _list(ZkColors c) {
    if (_loading) return const LoadingNote();
    final people = _people;
    if (_failed || people == null) {
      return Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: <Widget>[
          Text(tr('chath.dm.load_failed'), style: TextStyle(color: c.fgMuted)),
          TextButton(key: const Key('people-retry'), onPressed: _load, child: Text(tr('chath.retry'))),
        ]),
      );
    }
    final shown = <DirectoryPerson>[for (final p in people) if (_query.isEmpty || p.name.toLowerCase().contains(_query) || (p.jobTitle ?? '').toLowerCase().contains(_query)) p];
    if (shown.isEmpty) return Center(child: Text(tr('chath.dm.none'), style: TextStyle(color: c.fgMuted)));
    return ListView.builder(
      itemCount: shown.length,
      itemBuilder: (context, i) {
        final p = shown[i];
        final on = _picked.contains(p.userId);
        return ListTile(
          key: Key('person-${p.userId}'),
          leading: ZkAvatar(name: p.name, url: p.avatarUrl, size: 40),
          title: Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis),
          subtitle: (p.jobTitle ?? '').isEmpty ? null : Text(p.jobTitle!, maxLines: 1, overflow: TextOverflow.ellipsis),
          trailing: _group ? Icon(on ? Icons.check_circle : Icons.radio_button_unchecked, color: on ? c.accent : c.fgMuted) : null,
          onTap: _group
              ? () => setState(() {
                    if (!_picked.remove(p.userId)) _picked.add(p.userId);
                    _error = null;
                  })
              : () => _dm(p),
        );
      },
    );
  }
}
