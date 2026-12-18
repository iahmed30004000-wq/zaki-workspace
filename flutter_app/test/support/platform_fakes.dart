import 'dart:async';
import 'dart:io';

import 'package:zaki_workspace/src/chat/local_file.dart';
import 'package:zaki_workspace/src/chat/voice/dictation.dart';
import 'package:zaki_workspace/src/chat/platform.dart';

/// The picker, scripted: a test puts in what the person "chooses".
class FakePicker implements MediaPicker {
  List<LocalFile> gallery = <LocalFile>[];
  LocalFile? photo;
  LocalFile? video;
  LocalFile? round;
  List<LocalFile> files = <LocalFile>[];
  final List<String> asked = <String>[];

  @override
  Future<List<LocalFile>> pickGallery({required int limit}) async {
    asked.add('gallery:$limit');
    return gallery.take(limit).toList();
  }

  @override
  Future<LocalFile?> takePhoto() async {
    asked.add('photo');
    return photo;
  }

  @override
  Future<LocalFile?> takeVideo() async {
    asked.add('video');
    return video;
  }

  @override
  Future<LocalFile?> takeRoundVideo() async {
    asked.add('round');
    return round;
  }

  @override
  Future<List<LocalFile>> pickFiles({required int limit}) async {
    asked.add('files:$limit');
    return files.take(limit).toList();
  }
}

/// The phone's speech recognition, scripted: a test says what it hears.
class FakeSpeech implements SpeechEngine {
  bool ready = true;
  final List<String> log = <String>[];
  void Function(String words, bool isFinal)? _onWords;
  void Function(DictationError? error)? _onEnd;

  @override
  Future<bool> available() async => ready;

  @override
  Future<bool> listen({required String localeId, required void Function(String words, bool isFinal) onWords, required void Function(DictationError? error) onEnd}) async {
    log.add('listen:$localeId');
    _onWords = onWords;
    _onEnd = onEnd;
    return true;
  }

  @override
  Future<void> abort() async {
    log.add('abort');
    _onWords = null;
    _onEnd = null;
  }

  void hear(String words, {bool isFinal = false}) => _onWords?.call(words, isFinal);
  void endTurn([DictationError? error]) => _onEnd?.call(error);
}

class FakeRecorder implements VoiceRecorder {
  RecordStart startAnswer = RecordStart.started;
  Recorded? result = const Recorded(path: '/cache/voice.m4a', durationMs: 3000, peaks: <int>[10, 60, 90], size: 4000);
  final List<String> log = <String>[];
  final StreamController<int> _levels = StreamController<int>.broadcast();

  @override
  Stream<int> get levels => _levels.stream;

  /// The microphone hears something at this loudness (0..100).
  void hear(int level) => _levels.add(level);

  /// Answers for the next starts, one by one (then [startAnswer]): the first press may only ask for the permission.
  final List<RecordStart> startAnswers = <RecordStart>[];

  @override
  Future<RecordStart> start() async {
    log.add('start');
    if (startAnswers.isNotEmpty) return startAnswers.removeAt(0);
    return startAnswer;
  }

  /// Can a paused take be gone on with (Android's muxer joins the pieces)? A phone can.
  @override
  bool canContinue = true;

  @override
  Future<Recorded?> pause() async {
    log.add('pause');
    return pauseAnswer ?? result;
  }

  /// What a pause answers (null: the take so far).
  Recorded? pauseAnswer;
  bool resumeAnswer = true;

  @override
  Future<bool> resume() async {
    log.add('resume');
    return resumeAnswer;
  }

  @override
  Future<Recorded?> stop() async {
    log.add('stop');
    return result;
  }

  @override
  Future<void> cancel() async => log.add('cancel');

  @override
  Future<void> dispose() async => log.add('dispose');
}

class FakePlayback implements AudioPlayback {
  final List<String> log = <String>[];
  final StreamController<Duration> positionController = StreamController<Duration>.broadcast();
  final StreamController<PlayState> stateController = StreamController<PlayState>.broadcast();
  final StreamController<void> completedController = StreamController<void>.broadcast();
  String? _current;

  @override
  String? get current => _current;
  @override
  Stream<Duration> get position => positionController.stream;
  @override
  Stream<PlayState> get state => stateController.stream;
  @override
  Stream<void> get completed => completedController.stream;

  /// The phone's player refuses every file (a format it cannot read, a broken copy): `play` throws as the plugin does.
  bool refuse = false;

  @override
  Future<void> play(String path, {Duration from = Duration.zero, double speed = 1}) async {
    if (refuse) {
      log.add('refused ${path.split('/').last}');
      throw StateError('the player refused the file');
    }
    _current = path;
    log.add('play ${path.split('/').last} from ${from.inMilliseconds} x$speed');
  }

  @override
  Future<void> pause() async => log.add('pause');

  @override
  Future<void> stop() async {
    _current = null;
    log.add('stop');
  }

  @override
  Future<void> setSpeed(double speed) async => log.add('speed $speed');

  @override
  Future<void> seek(Duration to) async => log.add('seek ${to.inMilliseconds}');

  @override
  Future<void> dispose() async {}
}

class FakeOpener implements FileOpener {
  bool answer = true;
  final List<String> opened = <String>[];

  @override
  Future<bool> open(String path) async {
    opened.add(path);
    return answer;
  }
}

/// A real folder for the downloaded attachments of one test.
Directory tempMediaDir() => Directory.systemTemp.createTempSync('zk-media-');
