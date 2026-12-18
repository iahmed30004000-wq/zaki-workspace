import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart' show MethodChannel;
import 'package:audioplayers/audioplayers.dart' as ap;
import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';
import 'package:open_filex/open_filex.dart';
import 'package:record/record.dart' as rec;

import 'local_file.dart';
import 'platform.dart';
import 'waveform.dart';

// The plugin-bound parts of the chat. Everything around them (what is done with a picked file, a recording, a playing voice) is plain Dart and tested in CI; what these classes
// do — the system gallery, the camera, the microphone, the speaker — cannot be proven on an emulator without a person: the PR says «مش مفحوص على جوال حقيقي» for them.

/// The system pickers. A picture is shrunk by the picker itself (long side 2560, quality 85) so a 12-megapixel photo is not 6 MB of upload.
class SystemMediaPicker implements MediaPicker {
  SystemMediaPicker({ImagePicker? images}) : _images = images ?? ImagePicker();
  final ImagePicker _images;

  Future<LocalFile?> _of(XFile x, {String? kind}) async {
    try {
      final size = await x.length();
      final mime = x.mimeType;
      return LocalFile(path: x.path, name: x.name.isEmpty ? x.path.split('/').last : x.name, kind: kind ?? classifyFile(mime: mime, name: x.name), size: size, mime: mime);
    } on FileSystemException {
      return null;
    }
  }

  @override
  Future<List<LocalFile>> pickGallery({required int limit}) async {
    try {
      final picked = await _images.pickMultipleMedia(limit: limit, maxWidth: 2560, maxHeight: 2560, imageQuality: 85);
      return <LocalFile>[for (final x in picked) ?await _of(x)];
    } catch (_) {
      return const <LocalFile>[];
    }
  }

  @override
  Future<LocalFile?> takePhoto() async {
    try {
      final x = await _images.pickImage(source: ImageSource.camera, maxWidth: 2560, maxHeight: 2560, imageQuality: 85);
      return x == null ? null : await _of(x, kind: 'IMAGE');
    } catch (_) {
      return null;
    }
  }

  @override
  Future<LocalFile?> takeVideo() async {
    try {
      final x = await _images.pickVideo(source: ImageSource.camera, maxDuration: const Duration(minutes: 5));
      return x == null ? null : await _of(x, kind: 'VIDEO');
    } catch (_) {
      return null;
    }
  }

  @override
  Future<LocalFile?> takeRoundVideo() async {
    try {
      final x = await _images.pickVideo(source: ImageSource.camera, preferredCameraDevice: CameraDevice.front, maxDuration: maxVideoNote);
      return x == null ? null : await _of(x, kind: 'VIDEO_NOTE');
    } catch (_) {
      return null;
    }
  }

  @override
  Future<List<LocalFile>> pickFiles({required int limit}) async {
    try {
      final picked = await FilePicker.pickFiles();
      final out = <LocalFile>[];
      for (final f in picked.take(limit)) {
        final path = f.path;
        if (path == null) continue;
        out.add(LocalFile(path: path, name: f.name, kind: classifyFile(name: f.name), size: await f.xFile.length()));
      }
      return out;
    } catch (_) {
      return const <LocalFile>[];
    }
  }
}

/// The microphone, one voice take at a time. A take is one or more PIECES: pausing stops the piece (a finished file, so what was said so far can be heard and
/// its words written) and going on records the next piece; at the end the pieces are joined into one file by the [AudioJoiner] (Android's muxer, no re-encoding).
class SystemVoiceRecorder implements VoiceRecorder {
  SystemVoiceRecorder({required this.dir, this.joiner});
  final Directory dir;
  final AudioJoiner? joiner;

  rec.AudioRecorder? _rec;
  StreamSubscription<rec.Amplitude>? _amp;
  final StreamController<int> _levels = StreamController<int>.broadcast();
  final List<int> _samples = <int>[];
  final List<({String path, int ms})> _pieces = <({String path, int ms})>[];
  DateTime? _startedAt;
  String? _path;

  @override
  Stream<int> get levels => _levels.stream;

  @override
  bool get canContinue => joiner != null;

  Future<RecordStart> _piece() async {
    final r = rec.AudioRecorder();
    try {
      // the system's window for «RECORD_AUDIO» opens the first time, at the moment of use; the finger that pressed the button is gone by the time it
      // closes, so a «yes» is answered with [RecordStart.granted] and the person presses again — as every messenger does
      if (!await r.hasPermission(request: false)) {
        final granted = await r.hasPermission();
        await r.dispose();
        return granted ? RecordStart.granted : RecordStart.denied;
      }
      if (!dir.existsSync()) dir.createSync(recursive: true);
      final path = '${dir.path}/voice-${DateTime.now().millisecondsSinceEpoch}-${_pieces.length}.m4a';
      await r.start(const rec.RecordConfig(encoder: rec.AudioEncoder.aacLc, bitRate: 64000, sampleRate: 44100, numChannels: 1), path: path);
      _rec = r;
      _path = path;
      _startedAt = DateTime.now();
      _amp = r.onAmplitudeChanged(const Duration(milliseconds: 100)).listen((a) {
        final level = peakOfDb(a.current);
        _samples.add(level);
        if (!_levels.isClosed) _levels.add(level);
      });
      return RecordStart.started;
    } catch (_) {
      await r.dispose();
      _rec = null;
      return RecordStart.unavailable;
    }
  }

  @override
  Future<RecordStart> start() async {
    if (_rec != null) return RecordStart.busy;
    await _forget();
    _samples.clear();
    return _piece();
  }

  /// Closes the piece being recorded and keeps it. False when there was none or it could not be kept.
  Future<bool> _close() async {
    final r = _rec;
    final started = _startedAt;
    if (r == null || started == null) return false;
    _rec = null;
    await _amp?.cancel();
    try {
      final path = await r.stop() ?? _path;
      await r.dispose();
      if (path == null || !File(path).existsSync()) return false;
      _pieces.add((path: path, ms: DateTime.now().difference(started).inMilliseconds));
      return true;
    } catch (_) {
      return false;
    }
  }

  /// What was recorded so far as one take: the one piece itself, or the pieces joined (and the joined file is a piece of its own from then on).
  Future<Recorded?> _take() async {
    if (_pieces.isEmpty) return null;
    var path = _pieces.first.path;
    if (_pieces.length > 1) {
      final j = joiner;
      final out = '${dir.path}/voice-${DateTime.now().millisecondsSinceEpoch}-joined.m4a';
      final ok = j != null && await j.join(<String>[for (final p in _pieces) p.path], out) && File(out).existsSync();
      if (!ok) return null;
      final ms = _pieces.fold<int>(0, (a, p) => a + p.ms);
      for (final p in _pieces) {
        try {
          File(p.path).deleteSync();
        } catch (_) {}
      }
      _pieces
        ..clear()
        ..add((path: out, ms: ms));
      path = out;
    }
    final file = File(path);
    return Recorded(path: path, durationMs: _pieces.first.ms, peaks: takePeaks(_samples), size: file.lengthSync());
  }

  @override
  Future<Recorded?> pause() async {
    if (!await _close()) return null;
    return _take();
  }

  @override
  Future<bool> resume() async {
    if (_rec != null || _pieces.isEmpty || joiner == null) return false;
    return await _piece() == RecordStart.started;
  }

  @override
  Future<Recorded?> stop() async {
    await _close();
    final take = await _take();
    // the file now belongs to whoever sends it (an upload may be retried later): the recorder lets go of it
    _pieces.clear();
    return take;
  }

  Future<void> _forget() async {
    for (final p in _pieces) {
      try {
        File(p.path).deleteSync();
      } catch (_) {}
    }
    _pieces.clear();
  }

  @override
  Future<void> cancel() async {
    final r = _rec;
    _rec = null;
    await _amp?.cancel();
    if (r != null) {
      try {
        await r.cancel();
        await r.dispose();
      } catch (_) {
        // nothing to clean
      }
    }
    await _forget();
  }

  @override
  Future<void> dispose() async {
    await cancel();
    await _levels.close();
  }
}

/// Android's muxer, through the app's own channel (`VoiceJoiner.kt`).
class SystemAudioJoiner implements AudioJoiner {
  static const MethodChannel _channel = MethodChannel('io.zakiai.workspace/voice');

  @override
  Future<bool> join(List<String> paths, String out) async {
    try {
      return await _channel.invokeMethod<bool>('join', <String, Object?>{'paths': paths, 'out': out}) ?? false;
    } catch (_) {
      return false;
    }
  }
}

/// The speaker: one `AudioPlayer`, started when the first voice is heard.
class SystemAudioPlayback implements AudioPlayback {
  ap.AudioPlayer? _player;
  String? _current;
  final StreamController<Duration> _position = StreamController<Duration>.broadcast();
  final StreamController<PlayState> _state = StreamController<PlayState>.broadcast();
  final StreamController<void> _completed = StreamController<void>.broadcast();

  ap.AudioPlayer get _p => _player ??= (ap.AudioPlayer()
    ..onPositionChanged.listen(_position.add)
    ..onPlayerComplete.listen((_) {
      _current = null;
      _completed.add(null);
    })
    ..onPlayerStateChanged.listen((s) => _state.add(switch (s) { ap.PlayerState.playing => PlayState.playing, ap.PlayerState.paused => PlayState.paused, _ => PlayState.stopped })));

  @override
  String? get current => _current;
  @override
  Stream<Duration> get position => _position.stream;
  @override
  Stream<PlayState> get state => _state.stream;
  @override
  Stream<void> get completed => _completed.stream;

  @override
  Future<void> play(String path, {Duration from = Duration.zero, double speed = 1}) async {
    final p = _p;
    await p.setPlaybackRate(speed);
    await p.play(ap.DeviceFileSource(path), position: from);
    _current = path;
  }

  @override
  Future<void> pause() async => _player?.pause();

  @override
  Future<void> stop() async {
    _current = null;
    await _player?.stop();
  }

  @override
  Future<void> setSpeed(double speed) async => _player?.setPlaybackRate(speed);

  @override
  Future<void> seek(Duration to) async => _player?.seek(to);

  @override
  Future<void> dispose() async {
    await _player?.dispose();
    await _position.close();
    await _state.close();
    await _completed.close();
  }
}

/// Hands a file to the phone's apps by its ending.
class SystemFileOpener implements FileOpener {
  @override
  Future<bool> open(String path) async {
    try {
      // the Windows app has no «open with» plugin: Windows' own file handler opens it by its ending, as a double click would
      if (Platform.isWindows) return (await Process.run('rundll32', <String>['url.dll,FileProtocolHandler', path])).exitCode == 0;
      final r = await OpenFilex.open(path);
      return r.type == ResultType.done;
    } catch (_) {
      return false;
    }
  }
}
