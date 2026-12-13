import 'dart:math';

/// The mosaic of a message with several pictures or videos — a port of `src/lib/chat/album-layout.ts`, so a phone and the site draw the same shapes
/// (`test/album_layout_test.dart` pins numbers the site's function gives). Pure: it needs only each picture's own width and height.

const int albumMax = 10;
const int albumWidth = 320;
const int albumMaxHeight = 480;
const int albumGap = 2;

const double _fallbackAspect = 4 / 3;
const double _minAspect = 0.75;
const double _maxAspect = 1.8;
const double _minRow = 0.18;
const double _maxRow = 0.75;
const double _maxRowAlone = 1;
const int _floorWidth = 96;

class AlbumSize {
  const AlbumSize([this.width, this.height]);
  final int? width;
  final int? height;
}

class AlbumCell {
  const AlbumCell({required this.index, required this.x, required this.y, required this.width, required this.height});
  final int index;
  final int x;
  final int y;
  final int width;
  final int height;

  @override
  bool operator ==(Object other) => other is AlbumCell && other.index == index && other.x == x && other.y == y && other.width == width && other.height == height;

  @override
  int get hashCode => Object.hash(index, x, y, width, height);

  @override
  String toString() => 'AlbumCell($index, $x, $y, $width×$height)';
}

class AlbumLayout {
  const AlbumLayout({required this.width, required this.height, required this.rows, required this.cells});
  final int width;
  final int height;
  final List<int> rows;
  final List<AlbumCell> cells;
}

bool _valid(int? n) => n != null && n > 0;
double _clamp(double n, double lo, double hi) => min(hi, max(lo, n));

/// JavaScript's `Math.round`: halves go up (Dart's rounds them away from zero).
int _round(double n) => (n + 0.5).floor();

double _aspectOf(AlbumSize s) => _clamp(_valid(s.width) && _valid(s.height) ? s.width! / s.height! : _fallbackAspect, _minAspect, _maxAspect);

/// How many cells each row has, for [n] pictures (1..10).
List<int> albumPlan(int n) {
  switch (min(albumMax, max(0, n))) {
    case 0:
      return const <int>[];
    case 1:
      return const <int>[1];
    case 2:
      return const <int>[2];
    case 3:
      return const <int>[1, 2];
    case 4:
      return const <int>[2, 2];
    case 5:
      return const <int>[2, 3];
    case 6:
      return const <int>[3, 3];
    case 7:
      return const <int>[3, 2, 2];
    case 8:
      return const <int>[3, 3, 2];
    case 9:
      return const <int>[3, 3, 3];
    default:
      return const <int>[3, 3, 2, 2];
  }
}

AlbumLayout _build(List<double> aspects, List<int> plan, int width, bool equal) {
  final cells = <AlbumCell>[];
  final mean = aspects.fold<double>(0, (a, b) => a + b) / max(1, aspects.length);
  var at = 0;
  var y = 0;
  for (final count in plan) {
    final row = aspects.sublist(at, min(aspects.length, at + count));
    final inner = (width - (count - 1) * albumGap).toDouble();
    final weights = equal ? List<double>.filled(row.length, 1) : row;
    final total = weights.fold<double>(0, (a, b) => a + b);
    final natural = equal ? inner / count / _clamp(mean, 0.8, 1.5) : inner / row.fold<double>(0, (a, b) => a + b);
    final height = _round(_clamp(natural, width * _minRow, width * (count == 1 ? _maxRowAlone : _maxRow)));
    var before = 0.0;
    for (var j = 0; j < row.length; j++) {
      final start = _round(inner * before / total);
      before += weights[j];
      final end = _round(inner * before / total);
      cells.add(AlbumCell(index: at + j, x: start + j * albumGap, y: y, width: end - start, height: height));
    }
    at += count;
    y += height + albumGap;
  }
  return AlbumLayout(width: width, height: max(0, y - albumGap), rows: plan, cells: cells);
}

/// The mosaic of up to ten pictures in a box [width] wide at most. An empty list is an empty box; more than ten are cut to ten.
AlbumLayout layoutAlbum(List<AlbumSize> items, {int width = albumWidth, int maxHeight = albumMaxHeight}) {
  final list = items.take(albumMax).toList();
  if (list.isEmpty) return const AlbumLayout(width: 0, height: 0, rows: <int>[], cells: <AlbumCell>[]);
  final aspects = list.map(_aspectOf).toList();
  final plan = albumPlan(list.length);
  final equal = list.length == 4;
  final widest = max(_floorWidth, width);
  var layout = _build(aspects, plan, widest, equal);
  var w = widest;
  while (layout.height > maxHeight && w > _floorWidth) {
    w = max(_floorWidth, (w * 0.9).floor());
    layout = _build(aspects, plan, w, equal);
  }
  return layout;
}

/// A picture or a video of ours: what an album is made of (a file, a voice message... stay lines under it).
bool isAlbumMedia({required String kind, required String mime, required String url}) =>
    ((kind == 'IMAGE' && mime.startsWith('image/')) || (kind == 'VIDEO' && mime.startsWith('video/'))) && url.startsWith('/api/chat/attachments/');
