import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../i18n/i18n.dart';
import '../../net/api_result.dart';
import '../../theme/palettes.g.dart' show ZkColors;
import '../../theme/zk_theme.dart';
import '../chat_models.dart';
import '../chat_state.dart';
import 'avatar.dart';
import '../../theme/sheets.dart';

/// What the person chose in the forward sheet: where, with or without the author's name, and an optional comment.
class ForwardChoice {
  const ForwardChoice({required this.targetIds, required this.withoutAuthor, required this.comment});
  final List<String> targetIds;
  final bool withoutAuthor;
  final String comment;
}

const int maxForwardTargets = 10;

/// «حوّل الرسالة»: pick up to ten conversations the person may write in (the recent ones first), search them, hide the author's name, add a comment.
/// [count] is how many messages go (the title says so).
Future<ForwardChoice?> showForwardSheet(BuildContext context, {required int count}) => showZkSheet<ForwardChoice>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => ForwardSheet(count: count),
    );

class ForwardSheet extends ConsumerStatefulWidget {
  const ForwardSheet({super.key, required this.count});
  final int count;

  @override
  ConsumerState<ForwardSheet> createState() => _ForwardSheetState();
}

class _ForwardSheetState extends ConsumerState<ForwardSheet> {
  ForwardTargets? _targets;
  bool _loading = true;
  bool _failed = false;
  String _query = '';
  bool _withoutAuthor = false;
  final List<String> _picked = <String>[];

  /// The tenth place is taken and another was tried: said inside the sheet (a toast of the page stands under a sheet that covers most of the screen).
  bool _full = false;
  final TextEditingController _comment = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    final r = await ref.read(chatRepositoryProvider).forwardTargets();
    if (!mounted) return;
    setState(() {
      _loading = false;
      if (r is Ok<ForwardTargets>) {
        _targets = r.value;
      } else {
        _failed = true;
      }
    });
  }

  void _toggle(String id) => setState(() {
        if (_picked.remove(id)) {
          _full = false;
          return;
        }
        if (_picked.length >= maxForwardTargets) {
          _full = true;
          return;
        }
        _full = false;
        _picked.add(id);
      });

  @override
  Widget build(BuildContext context) {
    final c = ref.zk;
    final viewInsets = MediaQuery.viewInsetsOf(context).bottom;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(bottom: viewInsets),
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * 0.78,
          child: Column(children: <Widget>[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Align(alignment: AlignmentDirectional.centerStart, child: Text(trPlural('chatfwd.title', widget.count), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700))),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
              child: TextField(
                key: const Key('forward-search'),
                decoration: InputDecoration(hintText: tr('chatfwd.search'), prefixIcon: const Icon(Icons.search), isDense: true),
                onChanged: (v) => setState(() => _query = v.trim()),
              ),
            ),
            Expanded(child: _list(c)),
            if (_picked.isNotEmpty) _footer(c),
          ]),
        ),
      ),
    );
  }

  Widget _list(ZkColors c) {
    if (_loading) return Center(child: Text(tr('chatfwd.loading'), style: TextStyle(color: c.fgMuted)));
    final t = _targets;
    if (_failed || t == null) {
      return Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: <Widget>[
          Text(tr('chatfwd.load_failed'), style: TextStyle(color: c.fgMuted)),
          TextButton(key: const Key('forward-retry'), onPressed: _load, child: Text(tr('chatfwd.retry'))),
        ]),
      );
    }
    final q = _query.toLowerCase();
    bool match(ForwardTarget x) => q.isEmpty || x.title.toLowerCase().contains(q) || (x.spaceName ?? '').toLowerCase().contains(q);
    final rows = <Widget>[];
    if (t.hasSaved && (q.isEmpty || tr('chatfwd.saved').contains(_query))) {
      // my saved messages: its id is null until the first use, the server makes it when the forward arrives
      final id = t.savedId ?? savedPlaceholder;
      rows.add(_tile(c, id: id, title: tr('chatfwd.saved'), subtitle: tr('chatfwd.saved_hint'), icon: Icons.bookmark));
    }
    final all = t.targets.where(match).toList(growable: false);
    final byId = <String, ForwardTarget>{for (final x in all) x.id: x};
    final recents = <ForwardTarget>[for (final id in t.recents) if (byId[id] != null) byId[id]!];
    if (q.isEmpty && recents.isNotEmpty) {
      rows.add(_header(c, tr('chatfwd.recents')));
      for (final x in recents) {
        rows.add(_target(c, x));
      }
      rows.add(_header(c, tr('chatfwd.private')));
    }
    for (final x in all) {
      if (q.isEmpty && recents.contains(x)) continue;
      rows.add(_target(c, x));
    }
    if (rows.isEmpty) return Center(child: Text(tr(t.targets.isEmpty ? 'chatfwd.empty' : 'chatfwd.none'), style: TextStyle(color: c.fgMuted)));
    return ListView(children: rows);
  }

  Widget _header(ZkColors c, String text) => Padding(padding: const EdgeInsets.fromLTRB(16, 10, 16, 4), child: Text(text, style: TextStyle(fontSize: 13, color: c.fgMuted, fontWeight: FontWeight.w600)));

  Widget _target(ZkColors c, ForwardTarget x) => _tile(
        c,
        id: x.id,
        title: x.title,
        subtitle: x.spaceName ?? tr(x.kind == 'DM' ? 'chatfwd.sub.dm' : 'chatfwd.sub.group'),
        avatar: ZkAvatar(name: x.title, url: x.avatarUrl, size: 40, emoji: x.emoji),
      );

  Widget _tile(ZkColors c, {required String id, required String title, String? subtitle, IconData? icon, Widget? avatar}) {
    final on = _picked.contains(id);
    return ListTile(
      key: Key('forward-$id'),
      leading: avatar ?? CircleAvatar(backgroundColor: c.accent, child: Icon(icon, color: c.accentFg)),
      title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: subtitle == null ? null : Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis),
      trailing: Icon(on ? Icons.check_circle : Icons.radio_button_unchecked, color: on ? c.accent : c.fgMuted),
      onTap: () => _toggle(id),
    );
  }

  Widget _footer(ZkColors c) => Material(
        color: c.surface1,
        child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 6, 12, 8),
        child: Column(mainAxisSize: MainAxisSize.min, children: <Widget>[
          // the tenth place is taken and another was tried: a live region, so a screen reader says it as the toast used to be said
          if (_full) Semantics(liveRegion: true, child: Padding(padding: const EdgeInsets.only(bottom: 4), child: Align(alignment: AlignmentDirectional.centerStart, child: Text(tr('chatfwd.max'), key: const Key('forward-max'), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.fg))))),
          TextField(key: const Key('forward-comment'), controller: _comment, maxLines: 2, minLines: 1, decoration: InputDecoration(hintText: tr('chatfwd.comment_placeholder'), isDense: true)),
          SwitchListTile(key: const Key('forward-hide-author'), contentPadding: EdgeInsets.zero, dense: true, title: Text(tr('chatfwd.hide_author')), subtitle: Text(tr('chatfwd.hide_author_hint')), value: _withoutAuthor, onChanged: (v) => setState(() => _withoutAuthor = v)),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              key: const Key('forward-send'),
              onPressed: () => Navigator.of(context).pop(ForwardChoice(targetIds: List<String>.of(_picked), withoutAuthor: _withoutAuthor, comment: _comment.text)),
              child: Text(tr('chatfwd.send')),
            ),
          ),
        ]),
        ),
      );
}
