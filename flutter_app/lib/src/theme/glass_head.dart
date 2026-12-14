import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../i18n/i18n.dart';
import 'glass.dart';
import 'zk_theme.dart';

/// The head of a page that was opened from another — one task, one project, one board (docs/flutter/GLASS.md): the way back in a round glass button
/// at the start, the page's name in ONE pill of glass with what it belongs to under it, and the page's own buttons in round glass at the end — the
/// conversation's header, without an app bar. What scrolls passes under its glass.
class GlassPageHead extends ConsumerWidget {
  const GlassPageHead({super.key, required this.backKey, required this.onBack, this.title, this.sub, this.identityKey, this.subKey, this.actions = const <Widget>[]});

  final Key backKey;
  final VoidCallback onBack;

  /// The page's name; null while the page is still loading — the pill is not drawn, its room is kept.
  final String? title;

  /// What the page belongs to («في لوحة المبيعات», the project of a board, the space of a project); nothing when it is empty.
  final String? sub;
  final Key? identityKey;
  final Key? subKey;

  /// Round glass buttons, after the pill.
  final List<Widget> actions;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    final name = title;
    final under = sub;
    return Row(
      children: <Widget>[
        GlassButton(key: backKey, icon: Icons.arrow_back_rounded, label: tr('chatc.back'), onPressed: onBack),
        const SizedBox(width: 6),
        Expanded(
          child: name == null
              ? const SizedBox(height: GlassSpec.button)
              : Glass(
                  key: identityKey,
                  radius: GlassSpec.button / 2,
                  child: Padding(
                    padding: const EdgeInsetsDirectional.fromSTEB(16, 4, 16, 4),
                    // at least the buttons' height, and taller with large letters: what it belongs to is never cut
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: GlassSpec.button - 8),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 15.5, height: 1.2, fontWeight: FontWeight.w600, color: c.fg)),
                          if (under != null && under.isNotEmpty)
                            Text(under, key: subKey, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, height: 1.2, color: c.fgMuted)),
                        ],
                      ),
                    ),
                  ),
                ),
        ),
        for (final action in actions) ...<Widget>[const SizedBox(width: 6), action],
      ],
    );
  }
}
