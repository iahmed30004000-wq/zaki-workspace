import 'dart:typed_data';

import 'package:zaki_workspace/src/sounds/sound_out.dart';

/// What the phone was asked to play, never a speaker: `wav:<bytes>@<volume>`, `asset:<path>@<volume>`, `loop:…`, `stop`.
class FakeSoundOut implements SoundOut {
  final List<String> log = <String>[];
  final List<Uint8List> wavs = <Uint8List>[];

  String _v(double v) => v.toStringAsFixed(2);

  @override
  Future<void> playWav(Uint8List wav, {required double volume}) async {
    wavs.add(wav);
    log.add('wav:${wav.length}@${_v(volume)}');
  }

  @override
  Future<void> playAsset(String path, {required double volume}) async => log.add('asset:$path@${_v(volume)}');

  @override
  Future<void> loopWav(Uint8List wav, {required double volume}) async {
    wavs.add(wav);
    log.add('loop:${wav.length}@${_v(volume)}');
  }

  @override
  Future<void> loopAsset(String path, {required double volume}) async => log.add('loop-asset:$path@${_v(volume)}');

  @override
  Future<void> stop() async => log.add('stop');
}
