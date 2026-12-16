import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../i18n/i18n.dart';
import '../../theme/glass_tabs.dart';

/// THE TABS OF THE LIBRARY PLACE, as the site draws them (`src/lib/nav/places.ts`, place «المكتبة»): «الملفات» · «المستندات» · «المنتجات». Each tab is a screen of its
/// own under the same bar at the bottom (the three paths live inside the places' shell), so the person moves between them without going through «المزيد». The
/// site shows a tab only when the person may use it (the files' box, the documents' and the product sheets' switches); here every screen says «ما عندك صلاحية» in
/// its own words when the server closes it, as it always did.
enum LibraryTab { files, documents, knowledge }

extension LibraryTabPath on LibraryTab {
  String get path => switch (this) {
        LibraryTab.files => '/files',
        LibraryTab.documents => '/documents',
        LibraryTab.knowledge => '/knowledge',
      };

  String get label => switch (this) {
        LibraryTab.files => 'appshell.libtab.files',
        LibraryTab.documents => 'appshell.libtab.documents',
        LibraryTab.knowledge => 'appshell.libtab.knowledge',
      };
}

/// The paths that are tabs of the library (the bar at the bottom reads them as that place).
const Set<String> libraryTabPaths = <String>{'/files', '/documents', '/knowledge'};

class LibraryTabs extends ConsumerWidget {
  const LibraryTabs({super.key, required this.current});

  final LibraryTab current;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Padding(
        key: const Key('library-tabs'),
        padding: const EdgeInsets.fromLTRB(8, 0, 8, 6),
        child: GlassTabStrip(children: <Widget>[
          for (final t in LibraryTab.values)
            GlassTab(
              key: Key('library-tab-${t.name}'),
              label: tr(t.label),
              selected: t == current,
              onTap: () {
                if (t != current) context.go(t.path);
              },
            ),
        ]),
      );
}
