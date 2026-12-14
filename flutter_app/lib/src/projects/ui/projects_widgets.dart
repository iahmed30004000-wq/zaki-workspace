import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../i18n/i18n.dart';
import '../../theme/palettes.g.dart';
import '../../theme/zk_theme.dart';
import '../../work/work_text.dart';

/// A status colour as the site's `PROJECT_TONE`: active is the accent, completed ok, on hold warn, at risk danger, the rest neutral.
Color statusColor(ZkColors c, String status) => switch (status) {
      'ACTIVE' => c.accent,
      'COMPLETED' => c.ok,
      'ON_HOLD' => c.warn,
      'AT_RISK' => c.danger,
      _ => c.fgMuted,
    };

String statusText(String status) => hasWord('enum.ProjectStatus.$status') ? tr('enum.ProjectStatus.$status') : tr('enum.ProjectStatus.PLANNING');

/// A column's or label's colour from the site's hex («#3b82f6»); anything unreadable is [fallback]. Pure.
Color hexColor(String? hex, Color fallback) {
  if (hex == null) return fallback;
  final h = hex.startsWith('#') ? hex.substring(1) : hex;
  final v = int.tryParse(h, radix: 16);
  if (v == null) return fallback;
  if (h.length == 6) return Color(0xFF000000 | v);
  if (h.length == 8) return Color(v);
  return fallback;
}

/// «25 كانون الأول» for a day the site sent; null for nothing or an unreadable one.
String? dayWords(String? iso) {
  final chip = dueChipOf(iso);
  return chip?.label;
}

/// A thin full-width row: a title and a line under it, with whatever [trailing] says (D1: lists, not cards).
class ListRow extends ConsumerWidget {
  const ListRow({super.key, required this.title, this.sub, this.trailing, this.leading, this.onTap, this.titleColor, this.strong = false});
  final String title;
  final String? sub;
  final Widget? trailing;
  final Widget? leading;
  final VoidCallback? onTap;
  final Color? titleColor;

  /// The title in the half-bold of a name (a board, a milestone), not the plain weight of a line.
  final bool strong;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    return Material(
      color: c.surface,
      child: InkWell(
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.border, width: 0.5))),
          padding: const EdgeInsetsDirectional.fromSTEB(16, 12, 12, 12),
          child: Row(children: <Widget>[
            if (leading != null) Padding(padding: const EdgeInsetsDirectional.only(end: 12), child: leading),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
                Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 15, fontWeight: strong ? FontWeight.w600 : null, color: titleColor ?? c.fg)),
                if (sub != null && sub!.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 2), child: Text(sub!, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: c.fgMuted))),
              ]),
            ),
            ?trailing,
          ]),
        ),
      ),
    );
  }
}

/// The mark at the start of a row (a board, a milestone, a dated task): its icon in [color] on a round `surface-2` (3:1 or more in every theme, measured
/// in `projects_glass_test.dart`).
class RowMark extends ConsumerWidget {
  const RowMark({super.key, required this.icon, required this.color, this.size = 40});
  final IconData icon;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(shape: BoxShape.circle, color: c.surface2),
      child: Icon(icon, size: 22, color: color),
    );
  }
}

/// The sign at the end of a row that opens a page: it points the way the reading goes — «‹» in Arabic. Material's `chevron_right` turns with the
/// reading direction (`matchTextDirection`), so in a right-to-left page it is drawn pointing left; `chevron_left` would point back at the start.
class RowChevron extends ConsumerWidget {
  const RowChevron({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Icon(Icons.chevron_right_rounded, size: 20, color: ref.zk.fgMuted);
}

/// The last row of a list that adds to it («لوحة جديدة», «معلم جديد»): the accent «+» in its round mark and the accent words — a row of the list,
/// not a button of its own (the task page's «إضافة خطوة»).
class AddRow extends ConsumerWidget {
  const AddRow({super.key, required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    return Material(
      color: c.surface,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(16, 10, 16, 10),
          child: Row(
            children: <Widget>[
              RowMark(icon: Icons.add_rounded, color: c.accent),
              const SizedBox(width: 12),
              Expanded(child: Text(label, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: c.accent))),
            ],
          ),
        ),
      ),
    );
  }
}

/// The back arrow of a full-screen page (RTL: it points forward), like the chat's.
Widget backButton(BuildContext context, Key key, VoidCallback onPressed) => IconButton(key: key, tooltip: tr('chatc.back'), icon: const Icon(Icons.arrow_back_rounded), onPressed: onPressed);

const Map<String, String> _columnKinds = <String, String>{'backlog': 'backlog', 'to do': 'todo', 'todo': 'todo', 'in progress': 'in_progress', 'inprogress': 'in_progress', 'doing': 'in_progress', 'wip': 'in_progress', 'review': 'review', 'in review': 'review', 'done': 'done', 'complete': 'done', 'completed': 'done', 'finished': 'done', 'blocked': 'blocked'};

/// What a board column is called on screen — the site's `columnLabel`: the well-known English defaults in Arabic, every other name exactly as it is.
String columnLabel(String? name) {
  if (name == null || name.isEmpty) return '';
  final folded = name.trim().toLowerCase().replaceAll(RegExp(r'[\s_-]+'), ' ');
  final kind = _columnKinds[folded];
  return kind != null && hasWord('column.$kind') ? tr('column.$kind') : name;
}
