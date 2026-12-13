import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show FlutterError;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// THE SCREENSHOT TESTS (`test/golden/`): every file here runs with the app's REAL fonts (IBM Plex Sans Arabic, Reem Kufi and the icon fonts of
/// FontManifest.json) instead of the test font, so a golden picture looks like the phone. Only this folder: the other tests measure widgets with the
/// test font and stay as they are.
///
/// Two machines with the same engine can still differ by a level or two of colour where a blur or an anti-aliased edge is drawn (another CPU, another
/// vector path). A pixel counts as changed only when a channel moved by more than [channelSlack]; up to [goldenTolerance] of the pixels may change. Anything
/// above fails with the usual diff pictures in `test/golden/failures/`.
const double goldenTolerance = 0.002;
const int channelSlack = 10;

Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  await _loadAppFonts();
  final current = goldenFileComparator;
  if (current is LocalFileComparator) goldenFileComparator = _SlackComparator(current.basedir.resolve('golden_test.dart'));
  await testMain();
}

Future<void> _loadAppFonts() async {
  final manifest = json.decode(await rootBundle.loadString('FontManifest.json')) as List<dynamic>;
  for (final entry in manifest.cast<Map<String, dynamic>>()) {
    final loader = FontLoader(entry['family'] as String);
    for (final font in (entry['fonts'] as List<dynamic>).cast<Map<String, dynamic>>()) {
      loader.addFont(rootBundle.load(font['asset'] as String));
    }
    await loader.load();
  }
}

class _SlackComparator extends LocalFileComparator {
  _SlackComparator(super.testFile);

  @override
  Future<bool> compare(Uint8List imageBytes, Uri golden) async {
    final expected = Uint8List.fromList(await getGoldenBytes(golden));
    if (await _closeEnough(imageBytes, expected)) return true;
    final result = await GoldenFileComparator.compareLists(imageBytes, expected);
    final error = await generateFailureOutput(result, golden, basedir);
    result.dispose();
    throw FlutterError(error);
  }

  static Future<bool> _closeEnough(Uint8List a, Uint8List b) async {
    final x = await _rgba(a);
    final y = await _rgba(b);
    if (x.width != y.width || x.height != y.height) return false;
    var changed = 0;
    for (var i = 0; i < x.bytes.length; i += 4) {
      var worst = 0;
      for (var k = 0; k < 4; k++) {
        worst = math.max(worst, (x.bytes[i + k] - y.bytes[i + k]).abs());
      }
      if (worst > channelSlack) changed++;
    }
    return changed <= (x.width * x.height * goldenTolerance).floor();
  }

  static Future<({int width, int height, Uint8List bytes})> _rgba(Uint8List png) async {
    final codec = await ui.instantiateImageCodec(png);
    final frame = await codec.getNextFrame();
    final image = frame.image;
    final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    final out = (width: image.width, height: image.height, bytes: data!.buffer.asUint8List());
    image.dispose();
    codec.dispose();
    return out;
  }
}
