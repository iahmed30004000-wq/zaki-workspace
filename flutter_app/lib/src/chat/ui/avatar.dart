import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../providers.dart';
import '../../theme/palettes.g.dart';
import '../../theme/zk_theme.dart';

/// The bytes of a picture the site serves behind the session (an avatar). Kept in memory for the life of the app: small, and scrolling a list never refetches.
final imageBytesProvider = FutureProvider.family<Uint8List?, String>((ref, path) => ref.read(workspaceApiProvider).getBytes(path));

/// One of the six category colours, chosen by the name: the same person is the same colour everywhere. Pure.
Color avatarColor(ZkColors c, String seed) {
  final palette = <Color>[c.cat1, c.cat2, c.cat3, c.cat4, c.cat5, c.cat6];
  var h = 0;
  for (final unit in seed.codeUnits) {
    h = (h * 31 + unit) & 0x7fffffff;
  }
  return palette[h % palette.length];
}

/// The first letter of a name (the first rune of the first word), for an avatar without a picture. Pure.
String initialOf(String name) {
  final t = name.trim();
  if (t.isEmpty) return '';
  return String.fromCharCode(t.runes.first);
}

/// A round avatar: the picture when there is one and it loads, otherwise the first letter on the person's colour (or the topic's emoji).
class ZkAvatar extends ConsumerWidget {
  const ZkAvatar({super.key, required this.name, this.url, this.size = 52, this.emoji});

  final String name;
  final String? url;
  final double size;
  final String? emoji;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    final path = url;
    Widget letter() => Container(
          width: size,
          height: size,
          alignment: Alignment.center,
          decoration: BoxDecoration(shape: BoxShape.circle, color: avatarColor(c, name)),
          child: Text(emoji ?? initialOf(name), style: TextStyle(color: c.scrim, fontSize: size * 0.42, fontWeight: FontWeight.w600)),
        );
    if (path == null || path.isEmpty) return letter();
    final bytes = ref.watch(imageBytesProvider(path));
    return bytes.when(
      data: (b) => b == null
          ? letter()
          : ClipOval(child: Image.memory(b, width: size, height: size, fit: BoxFit.cover, gaplessPlayback: true, errorBuilder: (_, _, _) => letter())),
      loading: letter,
      error: (_, _) => letter(),
    );
  }
}
