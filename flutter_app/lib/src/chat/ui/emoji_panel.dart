import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../i18n/i18n.dart';
import '../../theme/palettes.g.dart' show ZkColors;
import '../../theme/zk_theme.dart';
import '../chat_models.dart';
import '../emoji_data.dart';
import '../media_state.dart';

/// The panel under the field: the emoji, Zaki's stickers, and my GIFs. An emoji or a sticker goes into the text; a GIF is sent by a tap.
class EmojiPanel extends ConsumerStatefulWidget {
  const EmojiPanel({super.key, required this.onEmoji, required this.onGif, this.emojiOnly = false});

  /// Only the plain emoji (the reaction picker): no Zaki stickers and no GIFs, which cannot be a reaction.
  final bool emojiOnly;
  final void Function(String text) onEmoji;
  final void Function(Gif gif) onGif;

  static const double height = 280;

  @override
  ConsumerState<EmojiPanel> createState() => _EmojiPanelState();
}

class _EmojiPanelState extends ConsumerState<EmojiPanel> {
  int _tab = 0;
  int _group = 0;

  @override
  Widget build(BuildContext context) {
    final c = ref.zk;
    Widget tab(int i, String key) => Expanded(
          child: GestureDetector(
            key: Key('emoji-tab-$i'),
            behavior: HitTestBehavior.opaque,
            onTap: () => setState(() => _tab = i),
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 10),
              alignment: Alignment.center,
              decoration: BoxDecoration(border: Border(bottom: BorderSide(color: _tab == i ? c.accent : Colors.transparent, width: 2))),
              child: Text(tr(key), style: TextStyle(fontSize: 14, fontWeight: _tab == i ? FontWeight.w700 : FontWeight.w500, color: _tab == i ? c.accent : c.fgMuted)),
            ),
          ),
        );
    return Material(
      color: c.surface1,
      child: SizedBox(
        key: const Key('emoji-panel'),
        height: EmojiPanel.height,
        child: Column(children: <Widget>[
          if (!widget.emojiOnly) Row(children: <Widget>[tab(0, 'chatemoji.picker.emoji'), tab(1, 'chatemoji.picker.zaki'), tab(2, 'gifs.tab')]),
          Expanded(child: switch (widget.emojiOnly ? 0 : _tab) { 0 => _emoji(c), 1 => _zaki(), _ => _gifs(c) }),
        ]),
      ),
    );
  }

  Widget _emoji(ZkColors c) => Column(children: <Widget>[
        Expanded(
          child: GridView.builder(
            padding: const EdgeInsets.all(6),
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 46),
            itemCount: emojiGroups[_group].length,
            itemBuilder: (_, i) {
              final e = emojiGroups[_group][i];
              return InkWell(key: Key('emoji-$e'), onTap: () => widget.onEmoji(e), borderRadius: BorderRadius.circular(8), child: Center(child: Text(e, style: const TextStyle(fontSize: 26))));
            },
          ),
        ),
        SizedBox(
          height: 38,
          child: Row(children: <Widget>[
            for (var g = 0; g < emojiGroups.length; g++)
              Expanded(
                child: GestureDetector(
                  key: Key('emoji-group-$g'),
                  behavior: HitTestBehavior.opaque,
                  onTap: () => setState(() => _group = g),
                  child: Center(child: Opacity(opacity: _group == g ? 1 : 0.5, child: Text(emojiGroupIcons[g], style: const TextStyle(fontSize: 20)))),
                ),
              ),
          ]),
        ),
      ]);

  Widget _zaki() => GridView.builder(
        padding: const EdgeInsets.all(8),
        gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 78, mainAxisSpacing: 6, crossAxisSpacing: 6),
        itemCount: zakiMoodIds.length,
        itemBuilder: (_, i) {
          final id = zakiMoodIds[i];
          return InkWell(key: Key('zaki-$id'), onTap: () => widget.onEmoji(zakiCode(id)), borderRadius: BorderRadius.circular(8), child: ZakiSticker(id: id, size: 70));
        },
      );

  Widget _gifs(ZkColors c) {
    final gifs = ref.watch(gifsProvider);
    return gifs.when(
      loading: () => Center(child: Text(tr('gifs.loading'), style: TextStyle(color: c.fgMuted))),
      error: (_, _) => _gifFailed(c),
      data: (list) {
        if (list == null) return _gifFailed(c);
        final all = list.all;
        if (all.isEmpty) return Padding(padding: const EdgeInsets.all(20), child: Center(child: Text(tr('gifs.empty'), textAlign: TextAlign.center, style: TextStyle(color: c.fgMuted))));
        return GridView.builder(
          padding: const EdgeInsets.all(6),
          gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 120, mainAxisSpacing: 4, crossAxisSpacing: 4),
          itemCount: all.length,
          itemBuilder: (_, i) {
            final g = all[i];
            return GestureDetector(key: Key('gif-${g.savedId ?? g.attachmentId}'), onTap: () => widget.onGif(g), child: ClipRRect(borderRadius: BorderRadius.circular(8), child: _GifThumb(gif: g)));
          },
        );
      },
    );
  }

  Widget _gifFailed(ZkColors c) => Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: <Widget>[
          Text(tr('gifs.load_failed'), style: TextStyle(color: c.fgMuted)),
          TextButton(key: const Key('gifs-retry'), onPressed: () => ref.invalidate(gifsProvider), child: Text(tr('gifs.retry'))),
        ]),
      );
}

class _GifThumb extends ConsumerWidget {
  const _GifThumb({required this.gif});
  final Gif gif;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    final file = ref.watch(attachmentFileProvider(gif.url));
    return file.when(
      data: (f) => f == null ? Container(color: c.surface2) : Image.file(f, fit: BoxFit.cover, cacheWidth: 240, errorBuilder: (_, _, _) => Container(color: c.surface2)),
      loading: () => Container(color: c.surface2),
      error: (_, _) => Container(color: c.surface2),
    );
  }
}

/// One of Zaki's stickers, drawn from the site's picture of it.
class ZakiSticker extends ConsumerWidget {
  const ZakiSticker({super.key, required this.id, required this.size});
  final String id;
  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final file = ref.watch(zakiStickerProvider(id));
    return SizedBox(
      width: size,
      height: size,
      child: file.maybeWhen(data: (f) => f == null ? null : Image.file(f, fit: BoxFit.contain, cacheWidth: (size * 2).round(), errorBuilder: (_, _, _) => const SizedBox.shrink()), orElse: () => null),
    );
  }
}
