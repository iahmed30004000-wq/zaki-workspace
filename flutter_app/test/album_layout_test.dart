import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:zaki_workspace/src/chat/album_layout.dart';
import 'package:zaki_workspace/src/chat/waveform.dart';

void main() {
  final cases = (jsonDecode(File('test/fixtures/album_site.json').readAsStringSync()) as List).cast<Map<String, dynamic>>();

  group('the album mosaic is the site\'s (the same numbers, for every case of the fixture)', () {
    for (final c in cases) {
      test(c['name'] as String, () {
        final sizes = <AlbumSize>[for (final s in (c['sizes'] as List).cast<Map<String, dynamic>>()) AlbumSize(s['width'] as int?, s['height'] as int?)];
        final l = c['width'] == null ? layoutAlbum(sizes) : layoutAlbum(sizes, width: c['width'] as int);
        expect(l.width, c['w']);
        expect(l.height, c['h']);
        expect(<List<int>>[for (final x in l.cells) <int>[x.index, x.x, x.y, x.width, x.height]], (c['cells'] as List).map((e) => (e as List).cast<int>()).toList());
      });
    }
  });

  test('an empty list is an empty box and more than ten are cut to ten', () {
    expect(layoutAlbum(const <AlbumSize>[]).cells, isEmpty);
    expect(layoutAlbum(List<AlbumSize>.filled(12, const AlbumSize(800, 600))).cells, hasLength(10));
  });

  test('only our own pictures and videos make an album', () {
    expect(isAlbumMedia(kind: 'IMAGE', mime: 'image/png', url: '/api/chat/attachments/a'), isTrue);
    expect(isAlbumMedia(kind: 'VIDEO', mime: 'video/mp4', url: '/api/chat/attachments/a'), isTrue);
    expect(isAlbumMedia(kind: 'IMAGE', mime: 'image/png', url: 'https://elsewhere.example/a.png'), isFalse, reason: 'a message cannot point the app at a remote file');
    expect(isAlbumMedia(kind: 'FILE', mime: 'application/pdf', url: '/api/chat/attachments/a'), isFalse);
    expect(isAlbumMedia(kind: 'AUDIO', mime: 'audio/mp4', url: '/api/chat/attachments/a'), isFalse);
  });

  group('waveform', () {
    test('toPeaks clamps to 0..100 and keeps the shape when cut', () {
      expect(toPeaks(<num>[-5, 50.4, 120, double.nan]), <int>[0, 50, 100, 0]);
      final cut = toPeaks(List<num>.generate(250, (i) => i % 100));
      expect(cut, hasLength(100));
      expect(cut.first, 0);
    });
    // the owner's phone, 13/12: his own voice note showed only dots
    test('a wave is drawn against its own loudest bar: a quiet note keeps its shape', () {
      expect(toLoudest(<int>[2, 4, 8, 4]), <int>[25, 50, 100, 50]);
      expect(toLoudest(<int>[50, 100]), <int>[50, 100], reason: 'a loud note is drawn as it was');
      expect(toLoudest(<int>[0, 0, 0]), <int>[0, 0, 0], reason: 'nothing measured stays nothing: no made-up shape');
      expect(toLoudest(const <int>[]), isEmpty);
      expect(hasShape(<int>[0, 0]), isFalse);
      expect(hasShape(<int>[0, 1]), isTrue);
    });

    test('a take of this phone is sent against its loudest moment; a take where nothing was measured sends no wave', () {
      expect(takePeaks(<num>[10, 20, 5]), <int>[50, 100, 25]);
      expect(takePeaks(<num>[0, 0, 0]), isEmpty, reason: 'never a row of zeros that claims the note was silent');
      expect(takePeaks(const <num>[]), isEmpty);
      final long = takePeaks(List<num>.generate(250, (i) => 1 + (i % 5)));
      expect(long.length, 100);
      expect(long.reduce((a, b) => a > b ? a : b), 100);
    });

    test('barsFor stretches and shrinks to exactly the bars asked', () {
      expect(barsFor(<int>[10, 20], 4), <int>[10, 10, 20, 20]);
      expect(barsFor(<int>[10, 20, 30, 40], 2), <int>[15, 35]);
      expect(barsFor(const <int>[], 3), <int>[0, 0, 0]);
      expect(barsFor(<int>[1, 2], 0), isEmpty);
      expect(barsFor(<int>[5, 6], 2), <int>[5, 6]);
    });
    test('the level of the microphone becomes a bar', () {
      expect(peakOfDb(-60), 0);
      expect(peakOfDb(0), 100);
      expect(peakOfDb(-30), 50);
      expect(peakOfDb(-200), 0);
      expect(peakOfDb(double.nan), 0);
    });
    test('the clock of a voice message', () {
      expect(formatDuration(0), '0:00');
      expect(formatDuration(4200), '0:04');
      expect(formatDuration(65000), '1:05');
      expect(formatDuration(3725000), '1:02:05');
      expect(formatDuration(-5), '0:00');
    });
  });
}
