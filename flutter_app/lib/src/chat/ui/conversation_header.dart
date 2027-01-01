import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../i18n/i18n.dart';
import '../../theme/glass.dart';
import '../../theme/glass_head.dart' show namesPage;
import '../../sounds/ui/topic_sound_sheet.dart';
import '../../theme/zk_theme.dart';

/// The solid strip every head of the conversation stands on, as the site's `border-b border-border` header: the page's own surface with a hairline
/// under it (step 8d). The safe area above it, the pinned bar and the notes below it are the screen's.
class HeadStrip extends ConsumerWidget {
  const HeadStrip({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    return DecoratedBox(
      decoration: BoxDecoration(color: c.surface, border: Border(bottom: BorderSide(color: c.border))),
      child: Padding(padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4), child: child),
    );
  }
}

/// The conversation's header as the site's phone one draws it (`conversation-header.tsx`): flat on the page's surface with a hairline under it —
/// the way back «→» at the start, the name (the topic's emoji before it) and the line under it (the last seen, or how many are in it) — a tap on
/// them opens the conversation's details where the app has them —, then the video and the voice call, and «⋮», whose menu holds the search.
class ConversationHeaderBar extends ConsumerWidget {
  const ConversationHeaderBar({
    super.key,
    required this.title,
    this.emoji,
    this.subtitle,
    required this.onBack,
    required this.onSearch,
    this.showCalls = false,
    this.onCall,
    this.onVideo,
    this.onInfo,
    this.inPane = false,
    this.infoOpen = false,
    this.backCount = 0,
    this.soundOf,
  });

  final String title;
  final String? emoji;
  final String? subtitle;
  final VoidCallback onBack;
  final VoidCallback onSearch;

  /// The call buttons stand here (`ConversationHeader.callable`).
  final bool showCalls;
  final VoidCallback? onCall;
  final VoidCallback? onVideo;
  final VoidCallback? onInfo;

  /// Inside the Windows program's pane: no way back (the list is beside it) and the button that opens and closes the info panel.
  final bool inPane;
  final bool infoOpen;

  /// The chats waiting, on the arrow back (the narrow window: one column, the way back to the list says how many).
  final int backCount;

  /// The conversation whose «صوت هالموضوع» the menu may set (a topic or a group, where the company's message tones are on); null: no such row.
  final String? soundOf;

  /// The height of the header's row (a 44 target).
  static const double height = 44;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    final sub = subtitle;
    final mark = emoji != null && emoji!.isNotEmpty ? '${emoji!} ' : '';
    return Row(children: <Widget>[
      Stack(clipBehavior: Clip.none, children: <Widget>[
        PillIcon(key: const Key('conv-back'), icon: Icons.arrow_back_rounded, label: tr('chatc.back'), size: height, iconSize: 22, onPressed: onBack),
        if (backCount > 0)
          PositionedDirectional(
            top: 2,
            start: 2,
            child: Container(
              key: const Key('conv-back-count'),
              constraints: const BoxConstraints(minWidth: 18),
              height: 18,
              padding: const EdgeInsets.symmetric(horizontal: 5),
              alignment: Alignment.center,
              decoration: BoxDecoration(color: c.accent, borderRadius: BorderRadius.circular(9)),
              child: Text(backCount > 99 ? '99+' : '$backCount', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: c.accentFg, height: 1)),
            ),
          ),
      ]),
      Expanded(
        key: const Key('conv-identity'),
        // heard as the page's name and a heading, as the title of every other page (`namesPage`) — the name and the line under it, read as one
        child: Semantics(
          container: true,
          header: true,
          namesRoute: namesPage(context),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              onTap: onInfo,
              child: SizedBox(
                height: height,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
                    Row(children: <Widget>[
                      // the topic's emoji is a picture, not a word: it is not read before the name
                      if (mark.isNotEmpty) ExcludeSemantics(child: Text(mark, style: const TextStyle(fontSize: 16, height: 1.25))),
                      Expanded(child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 16, height: 1.25, fontWeight: FontWeight.w600, color: c.fg))),
                    ]),
                    if (sub != null) Text(sub, key: const Key('conv-subtitle'), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, height: 1.25, color: c.fgMuted)),
                  ]),
                ),
              ),
            ),
          ),
        ),
      ),
      if (showCalls) PillIcon(key: const Key('conv-video'), icon: Icons.videocam_outlined, label: tr('calls.video'), size: height, onPressed: onVideo),
      if (showCalls) PillIcon(key: const Key('conv-call'), icon: Icons.call_outlined, label: tr('calls.audio'), size: height, onPressed: onCall),
      if (inPane) PillIcon(key: const Key('conv-search-btn'), icon: Icons.search_rounded, label: tr('chatc.search.open'), size: height, onPressed: onSearch),
      if (inPane) PillIcon(key: const Key('conv-info-toggle'), icon: infoOpen ? Icons.view_sidebar : Icons.view_sidebar_outlined, label: tr('desktop.info.toggle'), size: height, onPressed: onInfo),
      _MoreMenu(onSearch: onSearch, soundOf: soundOf),
    ]);
  }
}

/// «⋮» of the header: the site's menu on a phone (`DropdownMenu`) — here the search of the conversation, the only item the app has a place for.
class _MoreMenu extends ConsumerWidget {
  const _MoreMenu({required this.onSearch, this.soundOf});
  final VoidCallback onSearch;
  final String? soundOf;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    return PopupMenuButton<String>(
      key: const Key('conv-more'),
      tooltip: tr('chatc.more'),
      icon: Icon(Icons.more_vert_rounded, size: 22, color: c.fg),
      constraints: const BoxConstraints(minWidth: 160),
      onSelected: (v) {
        if (v == 'search') onSearch();
        if (v == 'sound' && soundOf != null) unawaited(showTopicSoundSheet(context, soundOf!));
      },
      itemBuilder: (_) => <PopupMenuEntry<String>>[
        PopupMenuItem<String>(
          key: const Key('conv-search'),
          value: 'search',
          height: 48,
          child: Row(children: <Widget>[
            Icon(Icons.search_rounded, size: 20, color: c.fgMuted),
            const SizedBox(width: 10),
            Text(tr('chatc.search.open'), style: TextStyle(fontSize: 15, color: c.fg)),
          ]),
        ),
        // the site's info panel: «صوت هالموضوع» (on this phone only), drawn while the company's message tones are on
        if (soundOf != null)
          PopupMenuItem<String>(
            key: const Key('conv-sound'),
            value: 'sound',
            height: 48,
            child: Row(children: <Widget>[
              Icon(Icons.notifications_active_outlined, size: 20, color: c.fgMuted),
              const SizedBox(width: 10),
              Text(tr('chatsound.mode.title'), style: TextStyle(fontSize: 15, color: c.fg)),
            ]),
          ),
      ],
    );
  }
}

/// While messages are picked, the conversation's head is the selection's, in the header's place, on the same strip: the way out at the start, how
/// many are picked, and what can be done with them — forward, copy, delete — the site's selection bar (`selection-bar.tsx`).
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
      PillIcon(key: const Key('sel-close'), icon: Icons.close_rounded, label: tr('chatsel.bar.close'), size: ConversationHeaderBar.height, onPressed: onClose),
      Expanded(
        key: const Key('sel-count-pill'),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: ConversationHeaderBar.height),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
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
                  style: TextStyle(fontSize: 16, height: 1.25, fontWeight: FontWeight.w600, color: c.fg),
                ),
              ),
            ),
          ),
        ),
      ),
      PillIcon(key: const Key('sel-forward'), icon: Icons.forward_rounded, label: tr('chatsel.bar.forward'), size: ConversationHeaderBar.height, onPressed: onForward),
      PillIcon(key: const Key('sel-copy'), icon: Icons.copy_rounded, label: tr('chatsel.bar.copy'), size: ConversationHeaderBar.height, onPressed: onCopy),
      PillIcon(key: const Key('sel-delete'), icon: Icons.delete_outline_rounded, label: tr('chatsel.bar.delete'), size: ConversationHeaderBar.height, onPressed: onDelete),
    ]);
  }
}

/// While the conversation is searched, its head is the search, in the header's place: the way out at the start (it closes the search; the
/// conversation stays), and the field in a bordered rounded box — as the site's fields — for the messages of one chat.
class ConversationSearchHead extends ConsumerWidget {
  const ConversationSearchHead({super.key, required this.controller, required this.onChanged, required this.onClose});

  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    return Row(children: <Widget>[
      PillIcon(key: const Key('conv-search-close'), icon: Icons.arrow_back_rounded, label: tr('chatc.search.close'), size: ConversationHeaderBar.height, onPressed: onClose),
      Expanded(
        child: Container(
          key: const Key('conv-search-pill'),
          // 44 high, and taller when the letters are large: the field is never cut by its box
          constraints: const BoxConstraints(minHeight: ConversationHeaderBar.height),
          margin: const EdgeInsetsDirectional.only(end: 6),
          decoration: BoxDecoration(color: c.surface, border: Border.all(color: c.border), borderRadius: BorderRadius.circular(16)),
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
    ]);
  }
}
