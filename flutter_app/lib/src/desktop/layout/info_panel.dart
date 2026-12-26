import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../chat/chat_state.dart';
import '../../chat/ui/avatar.dart';
import '../../i18n/dates.dart';
import '../../i18n/i18n.dart';
import '../../theme/zk_theme.dart';
import 'info_state.dart';

/// The width of the panel on the right (Telegram Desktop's is about this).
const double infoPanelWidth = 340;

/// THE INFO PANEL (Telegram Desktop's right column): it opens beside the conversation and closes with its ×. A big round picture, the name and the line under
/// it (last seen, or how many members), the quick actions (search · call · mute), and what the conversation holds with a number each — pictures, videos,
/// files, sounds, links, voice notes, GIFs — as the site's info panel counts them. The window hides it by itself when it narrows (`DesktopLayout`).
class InfoPanel extends ConsumerWidget {
  const InfoPanel({super.key, required this.conversationId, required this.onClose, this.onSearch, this.onCall, this.onMute});
  final String conversationId;
  final VoidCallback onClose;
  final VoidCallback? onSearch;
  final VoidCallback? onCall;

  /// Mute (or unmute): where the button was pressed, for the menu of presets.
  final void Function(Offset at)? onMute;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    final header = ref.watch(conversationProvider(conversationId).select((s) => s.header));
    final row = ref.watch(chatListProvider.select((s) => s.rows.where((r) => r.id == conversationId).firstOrNull));
    final counts = ref.watch(mediaCountsProvider(conversationId)).asData?.value;
    final kind = header?.kind ?? row?.kind;
    final title = header?.title ?? row?.title ?? '';
    final String? status = kind == 'DM'
        ? (header != null && header.json.containsKey('peerLastSeenAt') ? lastSeenText(header.peerLastSeenAt) : null)
        : ((header?.memberCount ?? 0) > 0 ? trPlural('chatc.members', header!.memberCount) : null);
    return ColoredBox(
      key: const Key('info-panel'),
      color: c.surface1,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: <Widget>[
        // the × at the top right (picture 07); the panel has no title of its own
        SizedBox(
          height: 44,
          child: Align(
            alignment: Alignment.centerRight,
            child: GestureDetector(
              key: const Key('info-close'),
              behavior: HitTestBehavior.opaque,
              onTap: onClose,
              child: MouseRegion(cursor: SystemMouseCursors.click, child: SizedBox(width: 48, height: 44, child: Icon(Icons.close_rounded, size: 22, color: c.fgMuted, semanticLabel: tr('desktop.info.close')))),
            ),
          ),
        ),
        Expanded(
          child: ListView(padding: const EdgeInsets.only(bottom: 16), children: <Widget>[
            Center(child: ZkAvatar(name: title, url: header?.peerAvatarUrl ?? row?.avatarUrl, size: 96, emoji: header?.emoji ?? row?.emoji)),
            const SizedBox(height: 10),
            Padding(padding: const EdgeInsets.symmetric(horizontal: 20), child: Text(title, key: const Key('info-title'), textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: c.fg))),
            if (status != null) Padding(padding: const EdgeInsets.only(top: 2), child: Text(status, key: const Key('info-status'), textAlign: TextAlign.center, style: TextStyle(fontSize: 13, color: c.fgMuted))),
            const SizedBox(height: 14),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(children: <Widget>[
                Expanded(child: _Action(key: const Key('info-search'), icon: Icons.search_rounded, label: tr('chatc.search.open'), onTap: onSearch == null ? null : (_) => onSearch!())),
                if (header?.callable ?? false) ...<Widget>[const SizedBox(width: 8), Expanded(child: _Action(key: const Key('info-call'), icon: Icons.call_outlined, label: tr('calls.audio'), onTap: onCall == null ? null : (_) => onCall!()))],
                const SizedBox(width: 8),
                Expanded(child: _Action(key: const Key('info-mute'), icon: (row?.muted ?? false) ? Icons.notifications_active_outlined : Icons.notifications_off_outlined, label: tr((row?.muted ?? false) ? 'chatps.unmute' : 'chatps.mute_label'), onTap: onMute == null ? null : (at) => onMute!(at))),
              ]),
            ),
            const SizedBox(height: 12),
            Container(height: 8, color: c.surface),
            if (counts != null) ...<Widget>[
              _Count(key: const Key('info-photos'), icon: Icons.photo_outlined, label: tr('desktop.info.photos'), n: counts.photos),
              _Count(key: const Key('info-videos'), icon: Icons.videocam_outlined, label: tr('desktop.info.videos'), n: counts.videos),
              _Count(key: const Key('info-files'), icon: Icons.insert_drive_file_outlined, label: tr('desktop.info.files'), n: counts.files),
              _Count(key: const Key('info-audio'), icon: Icons.headphones_outlined, label: tr('desktop.info.audio'), n: counts.audio),
              _Count(key: const Key('info-links'), icon: Icons.link_rounded, label: tr('desktop.info.links'), n: counts.links),
              _Count(key: const Key('info-voice'), icon: Icons.mic_none_rounded, label: tr('desktop.info.voice'), n: counts.voice),
              _Count(key: const Key('info-gifs'), icon: Icons.gif_box_outlined, label: tr('desktop.info.gifs'), n: counts.gifs),
            ],
          ]),
        ),
      ]),
    );
  }
}

class _Action extends ConsumerWidget {
  const _Action({super.key, required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final void Function(Offset at)? onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapUp: onTap == null ? null : (d) => onTap!(d.globalPosition),
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: SizedBox(
          height: 62,
          child: DecoratedBox(
            decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(10)),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: <Widget>[
              Icon(icon, size: 22, color: c.fg),
              const SizedBox(height: 4),
              Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: c.fgMuted)),
            ]),
          ),
        ),
      ),
    );
  }
}

class _Count extends ConsumerWidget {
  const _Count({super.key, required this.icon, required this.label, required this.n});
  final IconData icon;
  final String label;
  final int n;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    return SizedBox(
      height: 44,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Row(children: <Widget>[
          Icon(icon, size: 22, color: c.fgMuted),
          const SizedBox(width: 16),
          // «34 صور»: the number first, then what it counts (Telegram's line)
          Expanded(child: Text('$n $label', key: const Key('count'), textDirection: TextDirection.ltr, style: TextStyle(fontSize: 15, color: c.fg))),
        ]),
      ),
    );
  }
}
