import 'dart:async';
import 'dart:io';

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

/// The microphone: AAC in an m4a, mono 44.1 kHz at 64 kbit/s — a voice message a minute long is under half a megabyte.
class SystemVoiceRecorder implements VoiceRecorder {
  SystemVoiceRecorder({required this.dir});
  final Directory dir;

  rec.AudioRecorder? _rec;
  StreamSubscription<rec.Amplitude>? _amp;
  final StreamController<int> _levels = StreamController<int>.broadcast();
  final List<int> _samples = <int>[];
  DateTime? _startedAt;
  String? _path;

  @override
  Stream<int> get levels => _levels.stream;

  @override
  Future<RecordStart> start() async {
    if (_rec != null) return RecordStart.busy;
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
      final path = '${dir.path}/voice-${DateTime.now().millisecondsSinceEpoch}.m4a';
      await r.start(const rec.RecordConfig(encoder: rec.AudioEncoder.aacLc, bitRate: 64000, sampleRate: 44100, numChannels: 1), path: path);
      _rec = r;
      _path = path;
      _startedAt = DateTime.now();
      _samples.clear();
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
  Future<void> pause() async {
    try {
      await _rec?.pause();
    } catch (_) {
      // a recorder that cannot pause goes on: the person's next press stops it
    }
  }

  @override
  Future<void> resume() async {
    try {
      await _rec?.resume();
    } catch (_) {}
  }

  @override
  Future<Recorded?> stop() async {
    final r = _rec;
    final started = _startedAt;
    if (r == null || started == null) return null;
    _rec = null;
    await _amp?.cancel();
    try {
      final path = await r.stop() ?? _path;
      await r.dispose();
      if (path == null) return null;
      final file = File(path);
      if (!file.existsSync()) return null;
      return Recorded(path: path, durationMs: DateTime.now().difference(started).inMilliseconds, peaks: takePeaks(_samples), size: file.lengthSync());
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> cancel() async {
    final r = _rec;
    _rec = null;
    await _amp?.cancel();
    if (r == null) return;
    try {
      await r.cancel();
      await r.dispose();
    } catch (_) {
      // nothing to clean
    }
  }

  @override
  Future<void> dispose() async {
    await cancel();
    await _levels.close();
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
