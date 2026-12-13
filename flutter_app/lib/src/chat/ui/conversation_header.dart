import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../i18n/i18n.dart';
import '../../theme/glass.dart';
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
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              onTap: onInfo,
              child: Padding(
                padding: const EdgeInsetsDirectional.only(start: 4, end: 12),
                child: SizedBox(
                  height: height,
                  child: Row(children: <Widget>[
                    ZkAvatar(name: title, url: avatarUrl, size: 36, emoji: emoji),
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
      const SizedBox(width: 6),
      GlassPill(content: GlassContent.icons, children: <Widget>[
        if (showCalls) PillIcon(key: const Key('conv-video'), icon: Icons.videocam_rounded, label: tr('calls.video'), color: c.accent, onPressed: onVideo),
        if (showCalls) PillIcon(key: const Key('conv-call'), icon: Icons.call_rounded, label: tr('calls.audio'), color: c.accent, onPressed: onCall),
        PillIcon(key: const Key('conv-search'), icon: Icons.search_rounded, label: tr('chatc.search.open'), onPressed: onSearch),
      ]),
    ]);
  }
}
