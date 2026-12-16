import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../chat/chat_models.dart' show Attachment;
import '../../chat/media_state.dart';
import '../../chat/ui/media_viewer.dart';
import '../../i18n/i18n.dart';
import '../../theme/zk_theme.dart';
import '../../work/ui/work_widgets.dart' show SectionHeading;
import '../knowledge_models.dart';
import '../knowledge_state.dart';

/// THE PICTURES OF A PRODUCT SHEET, as the site's reading view draws them: the photos of the product on TOP (a strip of big pictures; a tap opens them full screen, one
/// after the other) and the customers' opinions («آراء الزباين», screenshots) at the BOTTOM (a grid of small pictures that open the same way). Reading only: adding,
/// ordering, the cover and removing are the editors' and stay on the site. Nothing is drawn while the pictures are not there (a sheet without photos reads as before).
class SheetPhotos extends ConsumerWidget {
  const SheetPhotos({super.key, required this.id, required this.name});

  final String id;
  final String name;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final media = ref.watch(sheetMediaProvider(id)).asData?.value;
    final items = media?.gallery ?? const <SheetPicture>[];
    if (items.isEmpty) return const SizedBox.shrink();
    return Padding(
      key: const Key('sheet-photos'),
      padding: const EdgeInsets.only(bottom: 12),
      child: SizedBox(
        height: 220,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: items.length,
          separatorBuilder: (_, _) => const SizedBox(width: 8),
          itemBuilder: (context, i) => _Picture(key: Key('sheet-photo-$i'), item: items[i], size: 220, label: tr('media.photo_of', <String, Object?>{'n': '${i + 1}', 'name': name}), onTap: () => openPictures(context, items, i, name)),
        ),
      ),
    );
  }
}

class SheetFeedback extends ConsumerWidget {
  const SheetFeedback({super.key, required this.id, required this.name});

  final String id;
  final String name;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final media = ref.watch(sheetMediaProvider(id)).asData?.value;
    final items = media?.feedback ?? const <SheetPicture>[];
    if (items.isEmpty) return const SizedBox.shrink();
    return Column(key: const Key('sheet-feedback'), crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
      SectionHeading(tr('knowledge.feedback_title', <String, Object?>{'n': items.length})),
      Wrap(spacing: 8, runSpacing: 8, children: <Widget>[
        for (var i = 0; i < items.length; i++)
          _Picture(key: Key('sheet-opinion-$i'), item: items[i], size: 104, label: tr('media.feedback_n', <String, Object?>{'n': '${i + 1}'}), onTap: () => openPictures(context, items, i, name)),
      ]),
    ]);
  }
}

/// Opens the pictures full screen at [index], the way the chat opens the pictures of a message.
void openPictures(BuildContext context, List<SheetPicture> items, int index, String name) {
  final shown = <Attachment>[for (final p in items) Attachment(<String, dynamic>{'id': p.id, 'kind': 'IMAGE', 'name': p.caption.isEmpty ? name : p.caption, 'url': p.url, 'mime': 'image/jpeg'})];
  Navigator.of(context).push<void>(MaterialPageRoute<void>(builder: (_) => MediaViewer(items: shown, initial: index)));
}

class _Picture extends ConsumerWidget {
  const _Picture({super.key, required this.item, required this.size, required this.label, required this.onTap});

  final SheetPicture item;
  final double size;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final file = ref.watch(attachmentFileProvider(item.url));
    Widget box(Widget? child) => ClipRRect(borderRadius: BorderRadius.circular(12), child: Container(width: size, height: size, color: c.surface2, alignment: Alignment.center, child: child));
    return Semantics(
      label: item.caption.isEmpty ? label : item.caption,
      image: true,
      button: true,
      child: GestureDetector(
        onTap: onTap,
        child: file.when(
          data: (f) => f == null ? box(Icon(Icons.broken_image_outlined, color: c.fgMuted)) : box(Image.file(f, width: size, height: size, fit: BoxFit.cover, cacheWidth: (size * dpr).round(), gaplessPlayback: true, errorBuilder: (_, _, _) => Icon(Icons.broken_image_outlined, color: c.fgMuted))),
          loading: () => box(null),
          error: (_, _) => box(Icon(Icons.broken_image_outlined, color: c.fgMuted)),
        ),
      ),
    );
  }
}
