import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../chat/local_file.dart';
import '../../chat/media_state.dart';
import '../../chat/platform.dart';
import '../../chat/chat_models.dart' show Attachment;
import '../../chat/ui/attachments.dart' show extensionOf;
import '../../chat/ui/media_viewer.dart';
import '../../net/api_result.dart';
import '../../i18n/dates.dart';
import '../../i18n/i18n.dart';
import '../../projects/ui/projects_widgets.dart';
import '../../theme/zk_theme.dart';
import '../../work/ui/work_widgets.dart';
import '../files_models.dart';
import '../files_state.dart';

/// «مكتبة مساحة العمل» (F4): the files of the space the person is in, newest first. A tap opens one (a picture in the viewer, anything else handed to the phone's own app after
/// it is downloaded); «رفع ملف» sends picked files one after the other; the menu has the versions and the delete (the site decides who may). ⚠️ While Drive is not connected the
/// server's disk takes the files — the site's own warning and its fix sit under the title, together.
class LibraryScreen extends ConsumerStatefulWidget {
  const LibraryScreen({super.key});

  @override
  ConsumerState<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends ConsumerState<LibraryScreen> {
  String _query = '';
  String? _busy;

  @override
  void initState() {
    super.initState();
    unawaited(Future<void>.microtask(() => ref.read(libraryProvider.notifier).refresh()));
  }

  Future<void> _pick() async {
    final files = await ref.read(mediaPickerProvider).pickFiles(limit: 10);
    if (files.isEmpty || !mounted) return;
    final sendable = <int>[for (var i = 0; i < files.length; i++) if (files[i].size > 0) i];
    if (sendable.length != files.length && mounted) toast(context, tr('chat.f.empty'));
    unawaited(ref.read(libraryProvider.notifier).upload(<LocalFile>[for (final i in sendable) files[i]]));
  }

  Future<void> _open(FileRow f) async {
    if (f.isImage) {
      await Navigator.of(context).push<void>(MaterialPageRoute<void>(builder: (_) => MediaViewer(items: <Attachment>[Attachment(<String, dynamic>{'id': f.id, 'kind': 'IMAGE', 'name': f.name, 'url': f.rawPath, 'mime': f.mimeType})])));
      return;
    }
    if (_busy != null) return;
    setState(() => _busy = f.id);
    final file = await ref.read(mediaCacheProvider).get(f.rawPath, ext: extensionOf(f.name));
    final opened = file != null && mounted && await ref.read(fileOpenerProvider).open(file.path);
    if (!mounted) return;
    setState(() => _busy = null);
    if (!opened) toast(context, tr(file == null ? 'appshell.files.drive_unavailable' : 'appshell.chat.file_open_failed'));
  }

  Future<void> _delete(FileRow f) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(tr('files.deleteAsk')),
        content: Text(f.name),
        actions: <Widget>[
          TextButton(key: const Key('confirm-cancel'), onPressed: () => Navigator.of(context).pop(false), child: Text(tr('task.cancel'))),
          FilledButton(key: const Key('confirm-ok'), onPressed: () => Navigator.of(context).pop(true), child: Text(tr('notif.delete'))),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    final out = await ref.read(libraryProvider.notifier).delete(f.id);
    if (!mounted) return;
    toast(context, out.ok ? tr('files.deleted') : out.failure!.message);
  }

  Future<void> _versions(FileRow f) async {
    final r = await ref.read(filesRepositoryProvider).meta(f.id);
    if (!mounted) return;
    final meta = switch (r) { Ok(:final value) => value, Err() => null };
    if (meta == null) {
      toast(context, tr('files.not_found'));
      return;
    }
    await showModalBottomSheet<void>(
      context: context,
      builder: (context) => SafeArea(
        child: ListView(key: const Key('versions-list'), shrinkWrap: true, children: <Widget>[
          Padding(padding: const EdgeInsets.all(16), child: Text(tr('files.versions'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600))),
          for (final v in meta.versions)
            ListTile(
              key: Key('version-${v.id}'),
              title: Text(tr('files.v_line', <String, Object?>{'n': v.version})),
              subtitle: Text(<String>[fmtSize(v.size), tr('files.by', <String, Object?>{'who': v.uploader}), if (v.createdAt != null) fmtShort(v.createdAt!)].join(' · ')),
              onTap: () {
                Navigator.of(context).pop();
                unawaited(_open(FileRow(<String, dynamic>{'id': v.id, 'name': meta.name, 'mimeType': f.mimeType})));
              },
            ),
        ]),
      ),
    );
  }

  /// The site's own fix for each reason; two of the site's sentences name a foreign brand, so the phone says them in its own words.
  String _fixKey(String reason) => switch (reason) { 'feature_off' => 'appshell.files.fix_feature_off', 'not_configured' => 'appshell.files.fix_not_configured', _ => hasWord('spacelib.fix.$reason') ? 'spacelib.fix.$reason' : 'spacelib.fix.not_connected' };

  IconData _icon(FileRow f) => f.isImage
      ? Icons.image_outlined
      : f.isVideo
          ? Icons.movie_outlined
          : f.isAudio
              ? Icons.audiotrack_outlined
              : f.mimeType == 'application/pdf'
                  ? Icons.picture_as_pdf_outlined
                  : Icons.insert_drive_file_outlined;

  @override
  Widget build(BuildContext context) {
    final lib = ref.watch(libraryProvider);
    final state = lib.list;
    final a = state.data;
    final c = ref.zk;
    final q = _query.trim().toLowerCase();
    final shown = a == null ? const <FileRow>[] : <FileRow>[for (final f in a.files) if (q.isEmpty || f.name.toLowerCase().contains(q)) f];
    return Scaffold(
      appBar: AppBar(leading: backButton(context, const Key('files-back'), () => context.canPop() ? context.pop() : context.go('/me')), title: Text(tr('files.title'))),
      floatingActionButton: a != null && !state.closed ? FloatingActionButton.extended(key: const Key('file-upload'), icon: const Icon(Icons.upload_file), label: Text(tr('files.upload')), onPressed: _pick) : null,
      body: state.closed
          ? CenterNote(tr('section.view_denied'))
          : a == null
              ? (state.loaded && state.failure != null ? FailedNote(title: tr('mytasks.error.load'), failure: state.failure!, onRetry: () => ref.read(libraryProvider.notifier).refresh()) : CenterNote(tr('chath.loading')))
              : Column(children: <Widget>[
                  if (state.failure != null && state.failure!.offline) QuietBar(state.failure!.message),
                  if (a.serverReason != null)
                    Container(
                      key: const Key('storage-warning'),
                      width: double.infinity,
                      color: c.warn.withValues(alpha: 0.1),
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
                        Text(tr(hasWord('spacelib.warn.${a.serverReason}') ? 'spacelib.warn.${a.serverReason}' : 'spacelib.warn.not_connected'), style: TextStyle(fontSize: 12, color: c.warn)),
                        const SizedBox(height: 2),
                        Text(tr(_fixKey(a.serverReason!)), style: TextStyle(fontSize: 12, color: c.fgMuted)),
                      ]),
                    ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
                    child: TextField(key: const Key('file-search'), onChanged: (v) => setState(() => _query = v), decoration: InputDecoration(prefixIcon: const Icon(Icons.search), hintText: tr('spacelib.search'), isDense: true)),
                  ),
                  for (final u in lib.uploads)
                    Padding(
                      key: Key('upload-${u.name}'),
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                      child: Row(children: <Widget>[
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
                            Text(u.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, color: c.fg)),
                            if (u.failure == null) LinearProgressIndicator(value: u.progress <= 0 ? null : u.progress, minHeight: 3) else Text(u.failure!, style: TextStyle(fontSize: 12, color: c.danger)),
                          ]),
                        ),
                        if (u.failure != null) IconButton(key: Key('upload-dismiss-${u.name}'), icon: const Icon(Icons.close, size: 18), onPressed: () => ref.read(libraryProvider.notifier).dismissUpload(u.name)),
                      ]),
                    ),
                  Expanded(
                    child: RefreshIndicator(
                      onRefresh: () => ref.read(libraryProvider.notifier).refresh(),
                      child: shown.isEmpty
                          ? ListView(physics: const AlwaysScrollableScrollPhysics(), children: <Widget>[SizedBox(height: 320, child: CenterNote(a.files.isEmpty ? tr('files.empty') : tr('spacelib.no_match')))])
                          : ListView(key: const Key('files-list'), physics: const AlwaysScrollableScrollPhysics(), children: <Widget>[
                              for (final f in shown)
                                ListRow(
                                  key: Key('file-${f.id}'),
                                  leading: Icon(_icon(f), color: c.accent),
                                  title: f.name,
                                  sub: <String>[fmtSize(f.size), f.uploader, if (f.createdAt != null) fmtShort(f.createdAt!), if (f.versions > 1) tr('files.line', <String, Object?>{'n': f.version, 'm': f.versions})].where((s) => s.isNotEmpty).join(' · '),
                                  onTap: () => _open(f),
                                  trailing: _busy == f.id ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2)) : PopupMenuButton<String>(
                                    key: Key('file-menu-${f.id}'),
                                    icon: Icon(Icons.more_vert, size: 20, color: c.fgMuted),
                                    onSelected: (v) => switch (v) { 'open' => _open(f), 'versions' => _versions(f), _ => _delete(f) },
                                    itemBuilder: (context) => <PopupMenuEntry<String>>[
                                      PopupMenuItem<String>(key: Key('file-open-${f.id}'), value: 'open', child: Text(tr(f.previewable ? 'files.preview' : 'files.download'))),
                                      if (f.versions > 1) PopupMenuItem<String>(key: Key('file-versions-${f.id}'), value: 'versions', child: Text(tr('files.versions'))),
                                      PopupMenuItem<String>(key: Key('file-delete-${f.id}'), value: 'delete', child: Text(tr('notif.delete'))),
                                    ],
                                  ),
                                ),
                            ]),
                    ),
                  ),
                ]),
    );
  }
}
