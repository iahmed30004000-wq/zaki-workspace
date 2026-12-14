import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../i18n/i18n.dart';
import '../../theme/zk_theme.dart';
import '../../work/ui/work_widgets.dart';
import '../documents_models.dart';
import '../documents_state.dart';
import '../../theme/glass.dart';
import '../../theme/glass_head.dart';

/// One document (F6c): its title and text, saved by the button (the version the person started from travels with the save). When somebody saved first the site answers 409 and nothing is overwritten:
/// the screen shows both copies — «خلّي نسختي», «خذ نسختهم», «انسخ نصي». ⚠️ There is no live co-editing (the last save that knows the newest version wins). 🔧 The site's own warning is on the screen.
class DocumentScreen extends ConsumerStatefulWidget {
  const DocumentScreen({super.key, required this.id});
  final String id;

  @override
  ConsumerState<DocumentScreen> createState() => _DocumentScreenState();
}

class _DocumentScreenState extends ConsumerState<DocumentScreen> {
  final TextEditingController _title = TextEditingController();
  final TextEditingController _body = TextEditingController();
  int _base = 1;
  String _savedTitle = '';
  String _savedBody = '';
  bool _filled = false;
  bool _busy = false;
  DocFull? _theirs;

  DocumentController get _ctl => ref.read(documentProvider(widget.id).notifier);
  bool get _dirty => _filled && (_title.text != _savedTitle || _body.text != _savedBody);

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final d = await _ctl.refresh();
    if (d != null && mounted) _fill(d);
  }

  void _fill(DocFull d) {
    setState(() {
      _title.text = d.title;
      _body.text = d.content;
      _savedTitle = d.title;
      _savedBody = d.content;
      _base = d.version;
      _filled = true;
      _theirs = null;
    });
  }

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  Future<bool> _ask(String text) async => await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          content: Text(text),
          actions: <Widget>[
            TextButton(key: const Key('confirm-cancel'), onPressed: () => Navigator.of(context).pop(false), child: Text(tr('common.cancel'))),
            FilledButton(key: const Key('confirm-ok'), onPressed: () => Navigator.of(context).pop(true), child: Text(tr('approvals.yes'))),
          ],
        ),
      ) ??
      false;

  Future<void> _leave() async {
    if (_dirty && !await _ask(tr('docs.leave'))) return;
    if (mounted) context.canPop() ? context.pop() : context.go('/documents');
  }

  Future<void> _save({int? from}) async {
    if (_title.text.trim().isEmpty) {
      toast(context, tr('docs.save.title_needed'));
      return;
    }
    setState(() => _busy = true);
    final out = await _ctl.save(from ?? _base, _title.text, _body.text);
    if (!mounted) return;
    setState(() => _busy = false);
    if (out.ok) {
      final d = ref.read(documentProvider(widget.id)).data!;
      setState(() {
        _base = d.version;
        _savedTitle = _title.text.trim();
        _savedBody = _body.text;
        _theirs = null;
      });
      toast(context, from != null ? tr('docs.conflict.kept') : tr('docs.save.saved'));
    } else if (out.failure!.key == 'docs.conflict') {
      setState(() => _theirs = ref.read(documentProvider(widget.id)).data);
    } else {
      toastFailure(context, out.failure!);
    }
  }

  Future<void> _takeTheirs() async {
    if (!await _ask(tr('docs.conflict.take_confirm')) || _theirs == null) return;
    _fill(_theirs!);
  }

  Future<void> _copyMine() async {
    await Clipboard.setData(ClipboardData(text: _body.text));
    if (mounted) toast(context, tr('docs.conflict.copied'));
  }

  Future<void> _share(DocFull d) async {
    if (!d.shared && !await _ask(tr('docs.share.confirm'))) return;
    final out = await _ctl.share(!d.shared);
    if (!mounted) return;
    out.ok ? toast(context, tr(d.shared ? 'docs.share.off_toast' : 'docs.share.on_toast')) : toastFailure(context, out.failure!);
  }

  Future<void> _archive() async {
    if (!await _ask(tr('docs.archive.confirm'))) return;
    final out = await _ctl.archive();
    if (!mounted) return;
    if (out.ok) {
      toast(context, tr('docs.archive.done'));
      context.canPop() ? context.pop() : context.go('/documents');
    } else {
      toastFailure(context, out.failure!);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(documentProvider(widget.id));
    final d = state.data;
    final c = ref.zk;
    final writable = d != null && d.canWrite && !d.archived;
    final theirs = _theirs;
    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) unawaited(_leave());
      },
      child: Scaffold(
        appBar: GlassHeadBar(
          head: GlassPageHead(
            backKey: const Key('document-back'),
            onBack: () => unawaited(_leave()),
            title: d == null || d.title.isEmpty ? tr('docs.title') : d.title,
            actions: <Widget>[
              // «حفظ»: the accent only while it can be pressed — what the page waits for; clear glass with a quiet tick while nothing changed and while
              // a save is on its way
              if (writable)
                GlassButton(
                  key: const Key('doc-save'),
                  icon: Icons.check_rounded,
                  label: tr('task.save'),
                  tone: !_busy && _dirty ? GlassTone.accent : GlassTone.clear,
                  onPressed: _busy || !_dirty ? null : () => _save(),
                ),
              if (d != null && d.canManage && !d.archived) GlassButton(key: const Key('doc-delete'), icon: Icons.delete_outline_rounded, label: tr('docs.archive'), onPressed: _archive),
            ],
          ),
        ),
        body: d == null
            ? (state.closed ? CenterNote(tr(state.failure?.status == 404 ? 'docs.not_found' : 'section.view_denied')) : state.loaded && state.failure != null ? FailedNote(title: tr('mytasks.error.load'), failure: state.failure!, onRetry: _load) : const LoadingNote())
            : ListView(padding: const EdgeInsets.all(16), children: <Widget>[
                if (theirs != null)
                  Container(
                    key: const Key('doc-conflict'),
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(color: c.warn.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(8), border: Border.all(color: c.warn.withValues(alpha: 0.4))),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
                      Text(tr('docs.conflict.title'), style: TextStyle(fontWeight: FontWeight.w600, color: c.fg)),
                      const SizedBox(height: 4),
                      Text(theirs.lastEditorName == null ? tr('docs.conflict.body_nobody', <String, Object?>{'n': theirs.version}) : tr('docs.conflict.body', <String, Object?>{'who': theirs.lastEditorName, 'n': theirs.version}), style: TextStyle(fontSize: 13, color: c.fgMuted)),
                      const SizedBox(height: 8),
                      Wrap(spacing: 8, runSpacing: 4, children: <Widget>[
                        FilledButton(key: const Key('doc-keep-mine'), onPressed: _busy ? null : () => _save(from: theirs.version), child: Text(tr('docs.conflict.keep'))),
                        OutlinedButton(key: const Key('doc-take-theirs'), onPressed: _takeTheirs, child: Text(tr('docs.conflict.take'))),
                        TextButton(key: const Key('doc-copy-mine'), onPressed: _copyMine, child: Text(tr('docs.conflict.copy'))),
                      ]),
                    ]),
                  ),
                TextField(key: const Key('doc-title'), controller: _title, enabled: writable, onChanged: (_) => setState(() {}), decoration: InputDecoration(labelText: tr('docs.title_label'), border: const OutlineInputBorder())),
                const SizedBox(height: 12),
                TextField(key: const Key('doc-body'), controller: _body, enabled: writable, onChanged: (_) => setState(() {}), minLines: 10, maxLines: null, keyboardType: TextInputType.multiline, decoration: InputDecoration(labelText: tr('docs.body_label'), hintText: tr('docs.body_ph'), alignLabelWithHint: true, border: const OutlineInputBorder())),
                const SizedBox(height: 8),
                Text(d.archived ? tr('docs.save.archived') : !d.canWrite ? tr('docs.save.readonly') : _dirty ? tr('docs.save.unsaved') : tr('docs.save.saved'), key: const Key('doc-state'), style: TextStyle(fontSize: 12, color: c.fgMuted)),
                if (writable) Padding(padding: const EdgeInsets.only(top: 8), child: Text('${tr('docs.noco.warn')}\n${tr('docs.noco.fix')}', key: const Key('doc-noco'), style: TextStyle(fontSize: 12, color: c.fgMuted))),
                if (d.canManage && !d.archived) ...<Widget>[
                  const Divider(height: 24),
                  SwitchListTile(key: const Key('doc-share'), contentPadding: EdgeInsets.zero, title: Text(tr('docs.share.label')), subtitle: Text('${tr('docs.share.warn')}\n${tr('docs.share.fix')}', style: const TextStyle(fontSize: 12)), value: d.shared, onChanged: (_) => unawaited(_share(d))),
                ],
              ]),
      ),
    );
  }
}
