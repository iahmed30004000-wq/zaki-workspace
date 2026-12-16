import 'dart:convert';
import 'dart:io';
import 'dart:ui';

/// WHERE THE WINDOW WAS: its place and size, and whether it was maximised. Written when the person moves or resizes it, read at the next start (Telegram
/// Desktop does the same). The position is the window's own, in logical pixels.
class SavedWindow {
  const SavedWindow({required this.x, required this.y, required this.width, required this.height, this.maximized = false});

  final double x;
  final double y;
  final double width;
  final double height;
  final bool maximized;

  Rect get rect => Rect.fromLTWH(x, y, width, height);

  Map<String, Object?> toJson() => <String, Object?>{'x': x, 'y': y, 'w': width, 'h': height, 'max': maximized};

  /// Null for anything that is not a plausible window (a half-written file, a size of zero, a number that is not one).
  static SavedWindow? fromJson(Object? json) {
    if (json is! Map) return null;
    double? n(Object? v) => v is num && v.isFinite ? v.toDouble() : null;
    final x = n(json['x']), y = n(json['y']), w = n(json['w']), h = n(json['h']);
    if (x == null || y == null || w == null || h == null || w < 200 || h < 200 || w > 20000 || h > 20000) return null;
    return SavedWindow(x: x, y: y, width: w, height: h, maximized: json['max'] == true);
  }
}

/// The saved place made safe for the screens that exist NOW (a second screen unplugged, a resolution lowered): the window keeps its size as far as
/// the screen allows and is moved wholly inside the screen it mostly sits on; a window that sits on no screen at all goes back to null (the default place).
Rect? fitToDisplays(Rect saved, List<Rect> displays) {
  if (displays.isEmpty) return null;
  Rect? home;
  double best = 0;
  for (final d in displays) {
    final overlap = d.intersect(saved);
    final area = overlap.width <= 0 || overlap.height <= 0 ? 0.0 : overlap.width * overlap.height;
    if (area > best) {
      best = area;
      home = d;
    }
  }
  // less than a fifth of the window on any screen: the person could not find it again
  if (home == null || best < saved.width * saved.height * 0.2) return null;
  final w = saved.width.clamp(0.0, home.width).toDouble();
  final h = saved.height.clamp(0.0, home.height).toDouble();
  final x = saved.left.clamp(home.left, home.right - w).toDouble();
  final y = saved.top.clamp(home.top, home.bottom - h).toDouble();
  return Rect.fromLTWH(x, y, w, h);
}

/// The file the place is kept in (`window.json` in the program's own folder). Never throws: a window that cannot be remembered still works.
class WindowStateStore {
  WindowStateStore(this.dir);
  final Directory dir;

  File get _file => File('${dir.path}${Platform.pathSeparator}window.json');

  Future<SavedWindow?> read() async {
    try {
      if (!await _file.exists()) return null;
      return SavedWindow.fromJson(jsonDecode(await _file.readAsString()));
    } catch (_) {
      return null;
    }
  }

  Future<void> write(SavedWindow w) async {
    try {
      await dir.create(recursive: true);
      final tmp = File('${_file.path}.tmp');
      await tmp.writeAsString(jsonEncode(w.toJson()), flush: true);
      await tmp.rename(_file.path);
    } catch (_) {
      // not remembered this time
    }
  }
}
