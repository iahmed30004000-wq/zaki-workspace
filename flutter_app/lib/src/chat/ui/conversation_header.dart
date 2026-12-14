import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../i18n/i18n.dart';
import '../../theme/glass.dart';
import '../../theme/glass_head.dart' show namesPage;
import '../../theme/zk_theme.dart';
import 'avatar.dart';

/// The conversation's header in glass (docs/flutter/REVIEW.md): it floats over the messages, which frost behind it. In the Kotlin app's places,
/// right to left: the round back button («→»), the picture with the name and the last seen (or the members) in one pill — a tap opens the
/// conversation's details where the app has them —, then the video and the voice call in the accent and the search, sharing one pill.
class ConversationGlassHeader extends ConsumerWidget {
  const ConversationGlassHeader({
    super.key,
    required this.title,
    this.avatarUrl,
    this.emoji,
    this.subtitle,
    required this.onBack,
    required this.onSearch,
    this.showCalls = false,
    this.onCall,
    this.onVideo,
    this.onInfo,
  });

  final String title;
  final String? avatarUrl;
  final String? emoji;
  final String? subtitle;
  final VoidCallback onBack;
  final VoidCallback onSearch;

  /// The call buttons stand here (`ConversationHeader.callable`).
  final bool showCalls;
  final VoidCallback? onCall;
  final VoidCallback? onVideo;
  final VoidCallback? onInfo;

  /// The height of the header's row (the glass buttons' 44).
  static const double height = GlassSpec.button;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    final sub = subtitle;
    return Row(children: <Widget>[
      GlassButton(key: const Key('conv-back'), icon: Icons.arrow_back_rounded, label: tr('chatc.back'), onPressed: onBack),
      const SizedBox(width: 6),
      Expanded(
        child: Glass(
          key: const Key('conv-identity'),
          radius: height / 2,
          // heard as the page's name and a heading, as the title of every other page (`namesPage`) — the name and the line under it, read as one;
          // the picture's letter is not read before the name it stands for
          child: Semantics(
            container: true,
            header: true,
            namesRoute: namesPage(context),
            child: Material(
              type: MaterialType.transparency,
              child: InkWell(
                onTap: onInfo,
                child: Padding(
                  padding: const EdgeInsetsDirectional.only(start: 4, end: 12),
                  child: SizedBox(
                    height: height,
                    child: Row(children: <Widget>[
                      ExcludeSemantics(child: ZkAvatar(name: title, url: avatarUrl, size: 36, emoji: emoji)),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
                          Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 15.5, height: 1.2, fontWeight: FontWeight.w600, color: c.fg)),
                          if (sub != null) Text(sub, key: const Key('conv-subtitle'), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, height: 1.2, color: c.fgMuted)),
                        ]),
                      ),
                    ]),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
      const SizedBox(width: 6),
      GlassPill(content: GlassContent.icons, children: <Widget>[
        if (showCalls) PillIcon(key: const Key('conv-video'), icon: Icons.videocam_rounded, label: tr('calls.video'), color: c.accent, onPressed: onVideo),
        if (showCalls) PillIcon(key: const Key('conv-call'), icon: Icons.call_rounded, label: tr('calls.audio'), color: c.accent, onPressed: onCall),
        PillIcon(key: const Key('conv-search'), icon: Icons.search_rounded, label: tr('chatc.search.open'), onPressed: onSearch),
      ]),
    ]);
  }
}

/// While messages are picked, the conversation's head is the selection's, in the glass header's place (the messages still pass under its glass):
/// the way out in round glass at the start, how many are picked in ONE pill, and what can be done with them in one glass pill at the end —
/// forward, copy, delete — the site's selection bar (`selection-bar.tsx`) in glass. The icons are the text colour: the danger colour does not
/// keep 3:1 on glass in every theme, and deleting asks first in the danger colour.
class ConversationSelectionHead extends ConsumerWidget {
  const ConversationSelectionHead({super.key, required this.count, required this.onClose, this.onForward, this.onCopy, this.onDelete});

  final int count;
  final VoidCallback onClose;

  /// Null: the action cannot be done with what is picked (its icon is quiet).
  final VoidCallback? onForward;
  final VoidCallback? onCopy;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    return Row(children: <Widget>[
      GlassButton(key: const Key('sel-close'), icon: Icons.close_rounded, label: tr('chatsel.bar.close'), onPressed: onClose),
      const SizedBox(width: 6),
      Expanded(
        child: Glass(
          key: const Key('sel-count-pill'),
          radius: GlassSpec.button / 2,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: GlassSpec.button),
            child: Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(16, 4, 16, 4),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                // how many are picked names the page while they are, as Material's bar did (`namesPage`)
                child: Semantics(
                  container: true,
                  header: true,
                  namesRoute: namesPage(context),
                  child: Text(
                    trPlural('chatsel.bar.count', count),
                    key: const Key('sel-count'),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 15.5, height: 1.2, fontWeight: FontWeight.w600, color: c.fg),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
      const SizedBox(width: 6),
      GlassPill(content: GlassContent.icons, children: <Widget>[
        PillIcon(key: const Key('sel-forward'), icon: Icons.forward_rounded, label: tr('chatsel.bar.forward'), onPressed: onForward),
        PillIcon(key: const Key('sel-copy'), icon: Icons.copy_rounded, label: tr('chatsel.bar.copy'), onPressed: onCopy),
        PillIcon(key: const Key('sel-delete'), icon: Icons.delete_outline_rounded, label: tr('chatsel.bar.delete'), onPressed: onDelete),
      ]),
    ]);
  }
}

/// While the conversation is searched, its head is the search, in the glass header's place: the way out in round glass at the start (it closes
/// the search; the conversation stays), and the field in a glass pill — the lists' search (`GlassSearchPill`), for the messages of one chat.
class ConversationSearchHead extends ConsumerWidget {
  const ConversationSearchHead({super.key, required this.controller, required this.onChanged, required this.onClose});

  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    return Row(children: <Widget>[
      GlassButton(key: const Key('conv-search-close'), icon: Icons.arrow_back_rounded, label: tr('chatc.search.close'), onPressed: onClose),
      const SizedBox(width: 6),
      Expanded(
        child: Glass(
          key: const Key('conv-search-pill'),
          radius: GlassSpec.button / 2,
          // 44 high, and taller when the letters are large, as the count's pill: the field is never cut by its pill
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: GlassSpec.button),
            child: Row(children: <Widget>[
              const SizedBox(width: 12),
              Icon(Icons.search_rounded, size: 20, color: c.fgMuted),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  key: const Key('conv-search-field'),
                  controller: controller,
                  autofocus: true,
                  textInputAction: TextInputAction.search,
                  style: TextStyle(fontSize: 16, color: c.fg),
                  decoration: InputDecoration(
                    hintText: tr('chatc.search.placeholder'),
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
              const SizedBox(width: 12),
            ]),
          ),
        ),
      ),
    ]);
  }
}
