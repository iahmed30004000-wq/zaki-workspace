import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../theme/zk_theme.dart';

/// The conversation's background as the site's phone chat has it: the page's own surface, plain — no pattern (the Kotlin app's tiled boxes are kept as
/// [WallpaperPainter] for the mock screens of the glass study only). It is what the glass of the header and the composer frosts as the messages pass under them.
class ChatWallpaper extends ConsumerWidget {
  const ChatWallpaper({super.key, this.child});

  final Widget? child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.zk;
    return ColoredBox(
      key: const Key('chat-wallpaper'),
      color: c.surface,
      child: child ?? const SizedBox.expand(),
    );
  }
}

/// Paints the wallpaper. Pure: the same tile everywhere, so it reads the same in RTL and LTR.
class WallpaperPainter extends CustomPainter {
  WallpaperPainter({required this.base, required this.pattern});

  final Color base;
  final Color pattern;

  static const double tile = 96;

  static Path _box(double x0, double y0, double w, double h) {
    final cx = x0 + w / 2;
    final q = h / 4;
    return Path()
      // the top face
      ..moveTo(cx, y0)
      ..lineTo(x0 + w, y0 + q)
      ..lineTo(cx, y0 + 2 * q)
      ..lineTo(x0, y0 + q)
      ..close()
      // the two sides
      ..moveTo(x0, y0 + q)
      ..lineTo(x0, y0 + 3 * q)
      ..lineTo(cx, y0 + h)
      ..lineTo(x0 + w, y0 + 3 * q)
      ..lineTo(x0 + w, y0 + q)
      ..moveTo(cx, y0 + 2 * q)
      ..lineTo(cx, y0 + h);
  }

  static final Path _motif = Path()
    ..addPath(_box(12, 14, 36, 36), Offset.zero)
    ..addPath(_box(60, 58, 28, 26), Offset.zero);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = base);
    final stroke = Paint()
      ..color = pattern
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    for (var y = 0.0; y < size.height; y += tile) {
      for (var x = 0.0; x < size.width; x += tile) {
        canvas.drawPath(_motif.shift(Offset(x, y)), stroke);
      }
    }
  }

  @override
  bool shouldRepaint(WallpaperPainter old) => old.base != base || old.pattern != pattern;
}
