import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../i18n/i18n.dart';
import '../../net/api_result.dart';
import '../../theme/palettes.g.dart';
import '../../theme/zk_theme.dart';
import '../work_text.dart';

/// A one-line message at the bottom (a refusal of the site, in the site's own words).
void toast(BuildContext context, String text) => toastTo(ScaffoldMessenger.of(context), text);

/// [toast] through a messenger taken before an await. The app keeps one, above every page (step 7h), so the word is said even when what asked
/// is gone by the answer: «مهمة جديدة» once the day stops offering the quick add, «المزيد» once the person is elsewhere.
void toastTo(ScaffoldMessengerState messenger, String text) {
  if (!messenger.mounted) return;
  // the newest word replaces the one still on screen (two ticks in a row must not queue)
  messenger.clearSnackBars();
  messenger.showSnackBar(SnackBar(content: Text(text)));
}

/// The site's refusal as the person should read it: its Arabic sentence, and when it is a plain connection loss the calm one.
void toastFailure(BuildContext context, ApiFailure failure) => toast(context, failure.message);

/// «عاجلة» red, «عالية» amber, the rest muted: a priority is a status colour, not decoration.
Color priorityColor(ZkColors c, String priority) => switch (priority) {
      'URGENT' => c.danger,
      'HIGH' => c.warn,
      'LOW' => c.fgMuted,
      _ => c.info,
    };

String priorityText(String priority) => hasWord('priority.$priority') ? tr('priority.$priority') : tr('priority.NORMAL');

/// One task as a row of a list: the tick, the title, a line of where it is, and the due day when there is one. Full width, thin divider below (D1: lists, not cards).
class TaskTile extends ConsumerWidget {
  const TaskTile({
    super.key,
    required this.title,
    required this.done,
    required this.priority,
    this.meta,
    this.summary,
    this.due,
    this.dueLabel,
    this.late = false,
    this.canTick = true,
    this.pinned = false,
    this.private = false,
    this.onTick,
    this.onTap,
    this.tickKey,
  });

  final String title;
  final bool done;
  final String priority;
  final String? meta;

  /// A short line of the task's description, under the title (one line, cut with «…»).
  final String? summary;

  /// A due day as a chip (the phone's words) or, when the site already wrote it in Arabic, [dueLabel].
  final DueChip? due;
  final String? dueLabel;
  final bool late;
  final bool canTick;
  final bool pinned;
  final bool private;
  final VoidCallback? onTick;
  final VoidCallback? onTap;
  final Key? tickKey;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    final chipText = due?.label ?? dueLabel;
    final isLate = due?.late ?? late;
    return Material(
      color: c.surface,
      child: InkWell(
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.border, width: 0.5))),
          padding: const EdgeInsetsDirectional.fromSTEB(4, 6, 12, 6),
          child: Row(children: <Widget>[
            IconButton(
              key: tickKey,
              tooltip: done ? tr('task.reopen') : tr('task.complete'),
              onPressed: canTick ? onTick : null,
              icon: Icon(done ? Icons.check_circle : Icons.radio_button_unchecked, color: done ? c.ok : priorityColor(c, priority)),
            ),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
                Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 15, color: done ? c.fgMuted : c.fg, decoration: done ? TextDecoration.lineThrough : null)),
                if (summary != null && summary!.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 2), child: Text(summary!, key: const Key('task-summary'), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, color: c.fgMuted))),
                if (meta != null && meta!.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 2), child: Text(meta!, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: c.fgMuted))),
              ]),
            ),
            if (pinned) Padding(padding: const EdgeInsetsDirectional.only(start: 6), child: Icon(Icons.push_pin, size: 14, color: c.fgMuted)),
            if (private) Padding(padding: const EdgeInsetsDirectional.only(start: 6), child: Icon(Icons.lock_outline, size: 14, color: c.fgMuted)),
            if (chipText != null && chipText.isNotEmpty)
              Padding(padding: const EdgeInsetsDirectional.only(start: 8), child: Text(chipText, style: TextStyle(fontSize: 12, color: isLate ? c.danger : (due?.today ?? false) ? c.accent : c.fgMuted))),
          ]),
        ),
      ),
    );
  }
}

/// The small heading over a group of rows.
class SectionHeading extends ConsumerWidget {
  const SectionHeading(this.text, {super.key, this.count, this.color});
  final String text;
  final int? count;
  final Color? color;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(16, 16, 16, 6),
      child: Row(children: <Widget>[
        Flexible(child: Text(text, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: color ?? c.fgMuted))),
        if (count != null && count! > 0) Padding(padding: const EdgeInsetsDirectional.only(start: 6), child: Text('$count', style: TextStyle(fontSize: 12, color: c.fgMuted))),
      ]),
    );
  }
}

/// A calm line in the middle of a screen (nothing here, loading…).
class CenterNote extends ConsumerWidget {
  const CenterNote(this.text, {super.key, this.hint});
  final String text;
  final String? hint;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(mainAxisSize: MainAxisSize.min, children: <Widget>[
          Text(text, textAlign: TextAlign.center, style: TextStyle(color: c.fg, fontSize: 15)),
          if (hint != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(hint!, textAlign: TextAlign.center, style: TextStyle(color: c.fgMuted, fontSize: 13))),
        ]),
      ),
    );
  }
}

/// What every screen shows while its first answer is on the way: a calm spinner and the word. It never blocks the back button, and the first slow answer is never mistaken for an empty list.
class LoadingNote extends ConsumerWidget {
  const LoadingNote({super.key, this.text});

  /// Defaults to «جارٍ التحميل…».
  final String? text;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    return Center(
      key: const Key('loading-note'),
      child: Column(mainAxisSize: MainAxisSize.min, children: <Widget>[
        SizedBox(width: 26, height: 26, child: CircularProgressIndicator(strokeWidth: 2.5, color: c.accent)),
        const SizedBox(height: 12),
        Text(text ?? tr('chath.loading'), style: TextStyle(color: c.fgMuted, fontSize: 14)),
      ]),
    );
  }
}

/// A refusal with its way out: what the site said, and «جرّب مرة ثانية». A lost connection says so in the site's words and keeps the button within reach.
class FailedNote extends ConsumerWidget {
  const FailedNote({super.key, required this.title, required this.failure, required this.onRetry});
  final String title;
  final ApiFailure failure;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(mainAxisSize: MainAxisSize.min, children: <Widget>[
          Icon(failure.offline ? Icons.cloud_off_outlined : Icons.error_outline, size: 36, color: failure.offline ? c.fgMuted : c.danger),
          const SizedBox(height: 10),
          Text(title, textAlign: TextAlign.center, style: TextStyle(color: c.fg, fontSize: 15, fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          Text(failure.message, textAlign: TextAlign.center, style: TextStyle(color: c.fgMuted, fontSize: 13)),
          const SizedBox(height: 14),
          FilledButton(key: const Key('work-retry'), onPressed: onRetry, child: Text(tr('mytasks.error.retry'))),
        ]),
      ),
    );
  }
}

/// The words of a warning or of its fix without the sign the site writes at their start («⚠️ …», «🔧 …»): on the phone the sign is drawn, in the
/// note's colours, and a screen reader says it («تنبيه», «الحل») — [WarnFixNote].
String withoutSign(String text) => text.replaceFirst(RegExp('^\\s*(?:\u26A0|\u{1F527})\uFE0F?\\s*', unicode: true), '');

/// ⚠️ A risk and 🔧 its fix, together, in a quiet note (AGENTS.md: the warning and its fix are visible together): the warning in the text colour beside
/// the warning's sign, the fix in the quiet colour beside the fix's, on the warning's colour faint over the page — both lines keep 4.5:1 on it in
/// every theme (measured in `more_contrast_test.dart`). The library's Drive warning, «آخر ظهور», «اطلع من كل الأجهزة». The site's words carry the
/// sign in their text; here it is drawn, once ([withoutSign]).
class WarnFixNote extends ConsumerWidget {
  const WarnFixNote({super.key, required this.warning, required this.fix, this.warningKey, this.fixKey, this.margin = const EdgeInsets.fromLTRB(12, 0, 12, 6)});
  final String warning;
  final String fix;
  final Key? warningKey;
  final Key? fixKey;
  final EdgeInsetsGeometry margin;

  /// The note's fill: the warning's colour, faint, over the page.
  static Color fill(ZkColors c) => Color.alphaBlend(c.warn.withValues(alpha: 0.1), c.surface);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    // the drawn sign is spoken («تنبيه», «الحل»: what the site's ⚠️ and 🔧 were read as), and each line is read as one
    Widget line(IconData icon, Color mark, String sign, String text, Color ink, Key? key, {FontWeight? weight}) => MergeSemantics(
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
            Padding(padding: const EdgeInsets.only(top: 1), child: Icon(icon, size: 16, color: mark, semanticLabel: sign)),
            const SizedBox(width: 8),
            Expanded(child: Text(text, key: key, style: TextStyle(fontSize: 12.5, height: 1.4, fontWeight: weight, color: ink))),
          ]),
        );
    return Container(
      width: double.infinity,
      margin: margin,
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(color: fill(c), borderRadius: BorderRadius.circular(14), border: Border.all(color: c.warn.withValues(alpha: 0.4))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
        line(Icons.warning_amber_rounded, c.warn, tr('guide.article.warn'), withoutSign(warning), c.fg, warningKey, weight: FontWeight.w600),
        const SizedBox(height: 4),
        line(Icons.build_rounded, c.fgMuted, tr('guide.article.fix'), withoutSign(fix), c.fgMuted, fixKey),
      ]),
    );
  }
}

/// A quiet bar on top of a list while the network is down (what is on screen is the phone's last copy).
class QuietBar extends ConsumerWidget {
  const QuietBar(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    return Container(key: const Key('work-offline'), width: double.infinity, color: c.surface2, padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6), child: Text(text, style: TextStyle(fontSize: 12, color: c.fgMuted)));
  }
}

/// Tap feedback for a tick: a light click.
void tickFeedback() => HapticFeedback.selectionClick();

/// A status, a priority or a day — under a task's title, beside a project's name (the Kotlin app's `StatusPill`): the colour of what it says on a solid `surface-2` capsule —
/// 5:1 or more in every theme, measured in `task_screen_test.dart` — never on glass.
class StateCapsule extends ConsumerWidget {
  const StateCapsule({super.key, required this.text, required this.color});
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: c.surface2,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
        child: Text(
          text,
          style: TextStyle(fontSize: 13, height: 1.4, fontWeight: FontWeight.w600, color: color),
        ),
      ),
    );
  }
}
