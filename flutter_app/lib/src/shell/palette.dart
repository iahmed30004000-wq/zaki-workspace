import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../chat/json.dart';
import '../i18n/i18n.dart';
import '../net/api_result.dart';
import '../providers.dart';
import '../theme/sheets.dart';
import '../theme/zk_theme.dart';
import 'more_pages.dart';
import 'nav_shell.dart' show navPlaces;

/// Where the palette sends the person: an address and whether it replaces what is open (a place of the bar) or opens over it.
typedef PaletteTarget = ({String path, bool go});

/// «وين بدك تروح؟» (the site's command palette, `src/components/command-palette.tsx`): the places of the bar and the pages of «المزيد» by name, and, from two
/// letters, what the site's own search finds in the person's space (`GET /api/search`: tasks, projects, documents, tickets, customers, boards, topics,
/// messages — each only if the person could open it, decided on the site). A tap opens it.
Future<void> openPalette(BuildContext context, WidgetRef ref) async {
  final to = await showZkSheet<PaletteTarget>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => const PaletteSheet(),
  );
  if (to == null || !context.mounted) return;
  if (to.go) {
    context.go(to.path);
  } else {
    unawaited(context.push(to.path));
  }
}

/// One line of the palette.
typedef PaletteRow = ({String title, String? sub, IconData icon, PaletteTarget target});

/// The places and pages the words match (all of them while nothing is typed), in the order the menus have them. Pure.
List<PaletteRow> paletteLocal(String query) {
  final q = query.trim().toLowerCase();
  final seen = <String>{};
  final rows = <PaletteRow>[];
  void add(String label, IconData icon, String path, bool go) {
    if (!seen.add(path)) return;
    final title = tr(label);
    if (q.isNotEmpty && !title.toLowerCase().contains(q)) return;
    rows.add((title: title, sub: null, icon: icon, target: (path: path, go: go)));
  }

  const placeIcons = <String, IconData>{
    '/today': Icons.home_outlined,
    '/': Icons.chat_bubble_outline_rounded,
    '/tasks': Icons.checklist_rounded,
    '/files': Icons.library_books_outlined,
    '/watch': Icons.movie_creation_outlined,
    '/me': Icons.apartment_outlined,
  };
  for (final p in navPlaces) {
    add(p.label, placeIcons[p.path] ?? p.icon, p.path, true);
  }
  for (final p in morePages) {
    add(p.label, p.icon, p.path, false);
  }
  return rows;
}

/// What `GET /api/search` answered, as lines: the kind in the second line (`pal.*`), the place it opens. Pure.
List<PaletteRow> paletteFound(Map<String, dynamic> answer) {
  PaletteRow row(String title, String? sub, IconData icon, String path) => (title: title, sub: sub, icon: icon, target: (path: path, go: false));
  final out = <PaletteRow>[];
  for (final t in listOfMaps(answer, 'tasks')) {
    final key = strOr(t, 'key');
    final project = strOr(t, 'projectName');
    out.add(row(strOr(t, 'title'), <String>[if (key.isNotEmpty) key, if (project.isNotEmpty) project].join(' · '), Icons.task_alt_rounded, '/task/${strOr(t, 'id')}'));
  }
  for (final p in listOfMaps(answer, 'projects')) {
    out.add(row(strOr(p, 'name'), strOr(p, 'workspaceName'), Icons.folder_outlined, '/project/${strOr(p, 'id')}'));
  }
  for (final b in listOfMaps(answer, 'boards')) {
    out.add(row(strOr(b, 'name'), '${tr('pal.board')} · ${strOr(b, 'projectName')}', Icons.view_kanban_outlined, '/board/${strOr(b, 'id')}'));
  }
  for (final t in listOfMaps(answer, 'topics')) {
    out.add(row(strOr(t, 'title'), tr('pal.topic'), Icons.tag_rounded, '/chat/${strOr(t, 'id')}'));
  }
  for (final m in listOfMaps(answer, 'messages')) {
    final id = strOr(m, 'id');
    out.add(row(strOr(m, 'snippet'), '${strOr(m, 'conversationTitle')} · ${strOr(m, 'authorName')}', Icons.chat_bubble_outline_rounded, '/chat/${strOr(m, 'conversationId')}${id.isEmpty ? '' : '?m=$id'}'));
  }
  for (final d in listOfMaps(answer, 'documents')) {
    out.add(row(strOr(d, 'title'), tr('pal.document'), Icons.description_outlined, '/document/${strOr(d, 'id')}'));
  }
  for (final i in listOfMaps(answer, 'ideas')) {
    out.add(row(strOr(i, 'title'), tr('pal.idea'), Icons.lightbulb_outline_rounded, '/ideas'));
  }
  for (final t in listOfMaps(answer, 'tickets')) {
    out.add(row(strOr(t, 'title'), '${tr('pal.ticket')} · ${strOr(t, 'key')}', Icons.confirmation_number_outlined, '/ticket/${strOr(t, 'id')}'));
  }
  for (final cu in listOfMaps(answer, 'customers')) {
    final company = strOr(cu, 'company');
    out.add(row(strOr(cu, 'name'), company.isEmpty ? tr('pal.customer') : '${tr('pal.customer')} · $company', Icons.people_outline_rounded, '/customer/${strOr(cu, 'id')}'));
  }
  for (final f in listOfMaps(answer, 'files')) {
    out.add((title: strOr(f, 'name'), sub: tr('pal.file'), icon: Icons.insert_drive_file_outlined, target: (path: '/files', go: true)));
  }
  return out;
}

class PaletteSheet extends ConsumerStatefulWidget {
  const PaletteSheet({super.key});

  @override
  ConsumerState<PaletteSheet> createState() => _PaletteSheetState();
}

class _PaletteSheetState extends ConsumerState<PaletteSheet> {
  final TextEditingController _text = TextEditingController();
  Timer? _wait;
  int _asked = 0;
  String _query = '';
  bool _loading = false;
  bool _failed = false;
  List<PaletteRow> _found = const <PaletteRow>[];

  @override
  void dispose() {
    _wait?.cancel();
    _text.dispose();
    super.dispose();
  }

  void _typed(String value) {
    final q = value.trim();
    // an answer still on its way belongs to an older question: it is dropped whatever comes next
    _asked++;
    setState(() {
      _query = q;
      _found = const <PaletteRow>[];
      _failed = false;
      _loading = q.length >= 2;
    });
    _wait?.cancel();
    if (q.length < 2) return;
    _wait = Timer(const Duration(milliseconds: 300), () => unawaited(_search(q)));
  }

  Future<void> _search(String q) async {
    final mine = ++_asked;
    setState(() => _loading = true);
    final r = await ref.read(workspaceApiProvider).getJson('/api/search', query: <String, String>{'q': q});
    if (!mounted || mine != _asked) return;
    setState(() {
      _loading = false;
      _failed = r is! Ok<Map<String, dynamic>>;
      _found = r is Ok<Map<String, dynamic>> ? paletteFound(r.value) : const <PaletteRow>[];
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = ref.zk;
    final size = MediaQuery.sizeOf(context);
    final rows = <PaletteRow>[...paletteLocal(_query), ..._found];
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SizedBox(
        height: size.height * 0.7,
        child: Column(
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: TextField(
                key: const Key('palette-field'),
                controller: _text,
                autofocus: true,
                textInputAction: TextInputAction.search,
                onChanged: _typed,
                style: TextStyle(fontSize: 16, color: c.fg),
                decoration: InputDecoration(
                  hintText: tr('pal.placeholder'),
                  hintMaxLines: 1,
                  hintStyle: TextStyle(fontSize: 14, color: c.fgMuted),
                  prefixIcon: Icon(Icons.search_rounded, size: 20, color: c.fgMuted),
                  filled: true,
                  fillColor: c.surface1,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: c.border)),
                  enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: c.border)),
                  focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: c.accent)),
                ),
              ),
            ),
            Expanded(
              child: rows.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(_loading ? tr('common.loading') : (_failed ? tr('appshell.net.offline') : (_query.length >= 2 ? tr('common.noResults') : tr('pal.hint'))), textAlign: TextAlign.center, style: TextStyle(fontSize: 14, color: c.fgMuted)),
                      ),
                    )
                  : ListView.builder(
                      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                      itemCount: rows.length,
                      itemBuilder: (context, i) {
                        final row = rows[i];
                        return ListTile(
                          key: Key('palette-row-$i'),
                          minTileHeight: 52,
                          leading: Icon(row.icon, size: 22, color: c.fgMuted),
                          title: Text(row.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 15.5, color: c.fg)),
                          subtitle: row.sub == null || row.sub!.isEmpty ? null : Text(row.sub!, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: c.fgMuted)),
                          onTap: () => Navigator.of(context).pop(row.target),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
