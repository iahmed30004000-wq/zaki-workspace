import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../i18n/i18n.dart';
import '../theme/glass.dart';
import '../theme/zk_theme.dart';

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
