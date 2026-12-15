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
import '../../filters/filter_bar.dart';
import '../../filters/filter_state.dart';
import '../../filters/glass_search.dart';
import '../../filters/list_filter.dart';
import '../../filters/list_specs.dart';
import '../../i18n/dates.dart';
import '../../i18n/i18n.dart';
import '../../projects/ui/projects_widgets.dart';
import '../../theme/glass.dart';
import '../../theme/glass_head.dart';
import '../../theme/zk_theme.dart';
import '../../work/ui/work_widgets.dart';
import '../files_models.dart';
import '../files_state.dart';
import '../../theme/sheets.dart';

/// «مكتبة مساحة العمل» (F4): the files of the space the person is in, newest first. A tap opens one (a picture in the viewer, anything else handed to the phone's own app after
/// it is downloaded); «رفع ملف» sends picked files one after the other; the menu has the versions and the delete (the site decides who may). ⚠️ While Drive is not connected the
/// server's disk takes the files — the site's own warning and its fix sit under the title, together.
///
/// In glass (step 7d): the chat list's head — the way back, the title, the filter and the search in ONE glass pill (the search opens as a glass field
/// in the title's place) — the files as a list with a quiet mark for their kind, and «رفع ملف» the round accent button at the bottom («مشروع جديد»'s).
class LibraryScreen extends ConsumerStatefulWidget {
  const LibraryScreen({super.key});

  @override
  ConsumerState<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends ConsumerState<LibraryScreen> with GlassListSearch<LibraryScreen> {
  String? _busy;

  @override
  String get searchFilterKey => filesSpec.key;

  @override
  void initState() {
    super.initState();
    unawaited(Future<void>.microtask(() => ref.read(libraryProvider.notifier).refresh()));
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
    await showZkSheet<void>(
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
    final filter = ref.watch(filterProvider(filesSpec.key));
    followSearchWords();
    final all = a?.files ?? const <FileRow>[];
    final shown = applyFilter(all, filter, filesSpec);
    final canUpload = a != null && !state.closed;
    final bottom = MediaQuery.paddingOf(context).bottom;
    // the last row stops above «رفع ملف»
    final pad = EdgeInsets.only(bottom: bottom + (canUpload ? LibraryLook.upload + 32 : 24));
    Widget room(Widget note) => ListView(physics: const AlwaysScrollableScrollPhysics(), padding: pad, children: <Widget>[SizedBox(height: 320, child: note)]);
    return Scaffold(
      backgroundColor: c.surface,
      // «رفع ملف»: the round accent button at the bottom, at the end of the line (the left in Arabic) — «مشروع جديد»'s — in the page's floating place,
      // so a toast floats above it and it stays where it is (step 7g)
            body: SafeArea(
        bottom: false,
        child: Column(
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
              child: GlassListHead(
                search: searching ? searchPill(pillKey: const Key('files-search-pill'), closeKey: const Key('files-search-toggle')) : null,
                backKey: const Key('files-back'),
                onBack: context.canPop() ? () => context.pop() : null,
                titleKey: const Key('files-title'),
                title: tr('files.title'),
                pill: <Widget>[
                  if (all.isNotEmpty && canFilterBeyondText(filesSpec)) FilterPillButton<FileRow>(spec: filesSpec, items: all),
                  if (all.isNotEmpty) PillIcon(key: const Key('files-search-toggle'), icon: Icons.search_rounded, label: tr('appshell.filter.search'), onPressed: openSearch),
                ],
              ),
            ),
            if (filter.hidesMore) FilterOnNote(filterKey: filesSpec.key),
            if (state.failure != null && state.failure!.offline && a != null) QuietBar(state.failure!.message),
            if (a != null && a.serverReason != null)
              WarnFixNote(
                key: const Key('storage-warning'),
                warning: tr(hasWord('spacelib.warn.${a.serverReason}') ? 'spacelib.warn.${a.serverReason}' : 'spacelib.warn.not_connected'),
                fix: tr(_fixKey(a.serverReason!)),
              ),
            for (final u in lib.uploads)
              Padding(
                key: Key('upload-${u.name}'),
                padding: const EdgeInsetsDirectional.fromSTEB(16, 4, 8, 4),
                child: Row(children: <Widget>[
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
                      Text(u.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, color: c.fg)),
                      const SizedBox(height: 4),
                      if (u.failure == null)
                        ClipRRect(borderRadius: BorderRadius.circular(2), child: LinearProgressIndicator(value: u.progress <= 0 ? null : u.progress, minHeight: 3, color: c.accent, backgroundColor: c.surface2))
                      else
                        Text(u.failure!, style: TextStyle(fontSize: 12, color: c.danger)),
                    ]),
                  ),
                  if (u.failure != null) IconButton(key: Key('upload-dismiss-${u.name}'), tooltip: tr('chat.f.remove', <String, Object?>{'name': u.name}), icon: Icon(Icons.close_rounded, size: 18, color: c.fgMuted), onPressed: () => ref.read(libraryProvider.notifier).dismissUpload(u.name)),
                ]),
              ),
            Expanded(
              child: state.closed
                  ? CenterNote(tr('section.view_denied'))
                  : a == null
                      ? (state.loaded && state.failure != null
                          ? FailedNote(title: tr('mytasks.error.load'), failure: state.failure!, onRetry: () => ref.read(libraryProvider.notifier).refresh())
                          : const LoadingNote())
                      : RefreshIndicator(
                          onRefresh: () => ref.read(libraryProvider.notifier).refresh(),
                          child: shown.isEmpty
                              ? (all.isEmpty ? room(CenterNote(tr('files.empty'))) : const FilterNoResult(filterKey: 'files'))
                              : ListView(
                                  key: const Key('files-list'),
                                  physics: const AlwaysScrollableScrollPhysics(),
                                  padding: pad,
                                  children: <Widget>[
                                    for (final f in shown)
                                      ListRow(
                                        key: Key('file-${f.id}'),
                                        leading: RowMark(icon: _icon(f), color: c.fgMuted),
                                        title: f.name,
                                        sub: <String>[fmtSize(f.size), f.uploader, if (f.createdAt != null) fmtShort(f.createdAt!), if (f.versions > 1) tr('files.line', <String, Object?>{'n': f.version, 'm': f.versions})].where((s) => s.isNotEmpty).join(' · '),
                                        onTap: () => _open(f),
                                        trailing: _busy == f.id
                                            ? Padding(padding: const EdgeInsets.all(12), child: SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2, color: c.accent)))
                                            : PopupMenuButton<String>(
                                                key: Key('file-menu-${f.id}'),
                                                icon: Icon(Icons.more_vert_rounded, size: 20, color: c.fgMuted),
                                                onSelected: (v) => switch (v) { 'open' => _open(f), 'versions' => _versions(f), _ => _delete(f) },
                                                itemBuilder: (context) => <PopupMenuEntry<String>>[
                                                  PopupMenuItem<String>(key: Key('file-open-${f.id}'), value: 'open', child: Text(tr(f.previewable ? 'files.preview' : 'files.download'))),
                                                  if (f.versions > 1) PopupMenuItem<String>(key: Key('file-versions-${f.id}'), value: 'versions', child: Text(tr('files.versions'))),
                                                  dangerMenuItem<String>(key: Key('file-delete-${f.id}'), value: 'delete', label: tr('notif.delete')),
                                                ],
                                              ),
                                      ),
                                  ],
                                ),
                        ),
            ),
          ],
        ),
      ),
    );
  }
}

/// «رفع ملف»: the round accent button of the library. It stands in the floating place of the bar's frame (`NavShell`, since the library is a place of the
/// site's bar, step 8a), so a toast floats above it and the bar never covers it. Drawn while the list is there and open ([libraryCanUpload]).
class LibraryUploadButton extends ConsumerWidget {
  const LibraryUploadButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => GlassButton(
        key: const Key('file-upload'),
        icon: Icons.upload_rounded,
        label: tr('files.upload'),
        size: LibraryLook.upload,
        iconSize: 28,
        tone: GlassTone.accent,
        onPressed: () async {
          // the messenger is taken before the picker's await (the policy of step 7h): a refusal is said even if the person left the library meanwhile
          final messenger = ScaffoldMessenger.of(context);
          final notifier = ref.read(libraryProvider.notifier);
          final files = await ref.read(mediaPickerProvider).pickFiles(limit: 10);
          if (files.isEmpty) return;
          final sendable = <int>[for (var i = 0; i < files.length; i++) if (files[i].size > 0) i];
          if (sendable.length != files.length) toastTo(messenger, tr('chat.f.empty'));
          unawaited(notifier.upload(<LocalFile>[for (final i in sendable) files[i]]));
        },
      );
}

/// Whether the library offers «رفع ملف»: its list has come and is not closed to the person.
bool libraryCanUpload(LibraryState s) => s.list.data != null && !s.list.closed;

/// The measures of the library (step 7d).
abstract final class LibraryLook {
  /// «رفع ملف»: the round accent button at the bottom (the size of Material's floating button, as «مشروع جديد»).
  static const double upload = 56;
}
