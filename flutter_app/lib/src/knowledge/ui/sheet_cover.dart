import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../chat/media_state.dart';
import '../../theme/zk_theme.dart';

/// THE PICTURE OF A PRODUCT SHEET in the list (the site's cover: the sheet's first photo unless the editor chose another): a small rounded square. Its bytes are the
/// library file `/api/files/<id>/raw`, fetched with the person's own session and kept in the phone's cache like every picture of the chat. No cover (or one that
/// cannot be fetched) is a quiet box with the product mark, never a broken picture.
class SheetCover extends ConsumerWidget {
  const SheetCover({super.key, required this.fileId, this.size = 52});

  final String? fileId;
  final double size;

  /// The address of a file's bytes on the site.
  static String urlOf(String fileId) => '/api/files/${Uri.encodeComponent(fileId)}/raw';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final id = fileId;
    Widget box(Widget? child) => ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: Container(width: size, height: size, color: c.surface2, alignment: Alignment.center, child: child),
        );
    final placeholder = box(Icon(Icons.inventory_2_outlined, size: size * 0.45, color: c.fgMuted));
    if (id == null || id.isEmpty) return placeholder;
    final file = ref.watch(attachmentFileProvider(urlOf(id)));
    return file.when(
      data: (f) => f == null
          ? placeholder
          : box(Image.file(f, width: size, height: size, fit: BoxFit.cover, cacheWidth: (size * dpr).round(), gaplessPlayback: true, errorBuilder: (_, _, _) => Icon(Icons.broken_image_outlined, size: size * 0.4, color: c.fgMuted))),
      loading: () => box(null),
      error: (_, _) => placeholder,
    );
  }
}
