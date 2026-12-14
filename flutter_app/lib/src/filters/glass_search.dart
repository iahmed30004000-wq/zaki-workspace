import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../i18n/i18n.dart';
import '../theme/glass.dart';
import '../theme/zk_theme.dart';
import 'filter_state.dart';
import 'list_filter.dart';

/// While a list is searched, its title row is the search field, in glass, with the way out at its end (which also clears the words): «مهامي» and
/// «المشاريع» (the chat list's head). The field is the list's own filter field (`filter-search-<list>`), so its words are the filter's.
class GlassSearchPill extends ConsumerWidget {
  const GlassSearchPill({super.key, this.pillKey, required this.filterKey, required this.controller, required this.onChanged, required this.onClose, required this.closeKey});

  /// The key of the glass itself (`mywork-search-pill`, `projects-search-pill`).
  final Key? pillKey;

  /// The list whose filter the words are (`tasks`, `projects`).
  final String filterKey;
  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final VoidCallback onClose;
  final Key closeKey;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    return Glass(
      key: pillKey,
      radius: GlassSpec.button / 2,
      child: SizedBox(
        height: GlassSpec.button,
        child: Row(children: <Widget>[
          const SizedBox(width: 12),
          Icon(Icons.search_rounded, size: 20, color: c.fgMuted),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              key: Key('filter-search-$filterKey'),
              controller: controller,
              autofocus: controller.text.isEmpty,
              textInputAction: TextInputAction.search,
              style: TextStyle(fontSize: 16, color: c.fg),
              decoration: InputDecoration(
                hintText: tr('appshell.filter.search'),
                hintStyle: TextStyle(fontSize: 16, color: c.fgMuted),
                isDense: true,
                filled: false,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
              ),
              onChanged: onChanged,
            ),
          ),
          PillIcon(key: closeKey, icon: Icons.close_rounded, label: tr('chatui.search.clear'), onPressed: onClose),
        ]),
      ),
    );
  }
}

/// The search of a list with the chat list's head («مهامي», «المشاريع», the library, the notifications): the field's words are the list's filter
/// words. The field opens by itself when the filter kept words from the last visit or gets them from elsewhere («امسح الفلتر» clears them too) —
/// words that hide rows are always on screen — and its way out clears them.
mixin GlassListSearch<T extends ConsumerStatefulWidget> on ConsumerState<T> {
  /// The list whose filter the words are (`tasks`, `projects`, `files`, `notifications`).
  String get searchFilterKey;

  /// The words in the field.
  final TextEditingController searchWords = TextEditingController();

  /// The field is open, in the title's place.
  bool searching = false;

  @override
  void initState() {
    super.initState();
    final kept = ref.read(filterProvider(searchFilterKey)).query;
    if (kept.isNotEmpty) {
      searching = true;
      searchWords.text = kept;
    }
  }

  @override
  void dispose() {
    searchWords.dispose();
    super.dispose();
  }

  /// The words become the filter's.
  void searchFor(String words) {
    final ctl = ref.read(filterProvider(searchFilterKey).notifier);
    ctl.set(ref.read(filterProvider(searchFilterKey)).copyWith(query: words));
  }

  void openSearch() => setState(() => searching = true);

  /// The way out: the field closes and its words go with it.
  void closeSearch() {
    searchWords.clear();
    searchFor('');
    setState(() => searching = false);
  }

  /// Called from `build`: the field follows the filter's words when they change elsewhere, and opens for words that hide rows.
  void followSearchWords() {
    ref.listen<ListFilter>(filterProvider(searchFilterKey), (_, next) {
      if (searchWords.text != next.query) searchWords.text = next.query;
      if (next.query.isNotEmpty && !searching) setState(() => searching = true);
    });
  }

  /// The field in glass, in the title's place.
  Widget searchPill({required Key pillKey, required Key closeKey}) =>
      GlassSearchPill(pillKey: pillKey, filterKey: searchFilterKey, controller: searchWords, onChanged: searchFor, onClose: closeSearch, closeKey: closeKey);
}
