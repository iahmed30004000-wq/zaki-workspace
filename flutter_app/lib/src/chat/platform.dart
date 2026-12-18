import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'local_file.dart';

/// What only the phone can do — pick a photo, record, play, open a file. Each is an interface with a real implementation (`platform_real.dart`, started in `bootstrap.dart`)
/// and a stand-in for tests: the logic of the chat never touches a plugin, so everything but the plugin call itself is proven in CI.

/// Picks the files a message carries. Every method returns what was chosen (empty / null when the person backed out) and never throws.
abstract class MediaPicker {
  /// Photos and videos from the gallery, at most [limit].
  Future<List<LocalFile>> pickGallery({required int limit});

  /// One photo from the camera.
  Future<LocalFile?> takePhoto();

  /// One video from the camera.
  Future<LocalFile?> takeVideo();

  /// One round video message from the camera facing the person, at most [maxVideoNote] long (the site's «فيديو دايري»).
  Future<LocalFile?> takeRoundVideo();

  /// Any files, at most [limit].
  Future<List<LocalFile>> pickFiles({required int limit});
}

/// [granted]: the person was only now asked and said yes — nothing is recording yet (their finger left the button for the system's window): they press again.
enum RecordStart { started, granted, denied, unavailable, busy }

/// A finished recording: the file on the phone, how long it is, and its wave.
class Recorded {
  const Recorded({required this.path, required this.durationMs, required this.peaks, required this.size});
  final String path;
  final int durationMs;
  final List<int> peaks;
  final int size;

  LocalFile toVoice() => LocalFile(path: path, name: 'voice-${DateTime.now().millisecondsSinceEpoch}.m4a', kind: 'VOICE', size: size, mime: 'audio/mp4', durationMs: durationMs, peaks: peaks);
}

/// Records one voice message at a time.
abstract class VoiceRecorder {
  /// Asks for the microphone if needed and starts. Anything but [RecordStart.started] means nothing is recording.
  Future<RecordStart> start();

  /// The loudness of the last moments, 0..100, for the live wave while recording.
  Stream<int> get levels;

  /// Pauses the take (nothing is captured, no time counts): what was recorded so far, as a file to listen to and to write the words of (null when it could
  /// not be kept). The recorder stays open: [resume] goes on with it. The locked recording's pause button, as the site's.
  Future<Recorded?> pause();

  /// Goes on with a paused take (false: it cannot, and the take so far is all there is).
  Future<bool> resume();

  /// Can a paused take be gone on with? (On a phone the pieces are joined into one file; where they cannot be, a pause ends the take.)
  bool get canContinue;

  /// Stops and returns the recording (null when there is none).
  Future<Recorded?> stop();

  /// Stops and throws the recording away.
  Future<void> cancel();

  Future<void> dispose();
}

enum PlayState { stopped, playing, paused }

/// Plays one audio file at a time (the voice message being heard), with a position and a speed.
abstract class AudioPlayback {
  Future<void> play(String path, {Duration from = Duration.zero, double speed = 1});
  Future<void> pause();
  Future<void> stop();
  Future<void> setSpeed(double speed);
  Future<void> seek(Duration to);

  /// The file now loaded (null when nothing).
  String? get current;
  Stream<Duration> get position;
  Stream<PlayState> get state;

  /// The file reached its end.
  Stream<void> get completed;
  Future<void> dispose();
}

/// Hands a downloaded file to the phone's own apps (a PDF viewer, a spreadsheet...). True when something opened it.
abstract class FileOpener {
  Future<bool> open(String path);
}

/// Each is replaced at start with the real thing, and in tests with a stand-in; reading one that was not replaced is a programming error, loudly.
final mediaPickerProvider = Provider<MediaPicker>((ref) => throw UnimplementedError('mediaPickerProvider is overridden at start'));
/// Joins the pieces of one take into one file, in order, without re-encoding (Android's own muxer). Null path: it could not.
abstract class AudioJoiner {
  Future<bool> join(List<String> paths, String out);
}

final voiceRecorderProvider = Provider<VoiceRecorder>((ref) => throw UnimplementedError('voiceRecorderProvider is overridden at start'));
final audioPlaybackProvider = Provider<AudioPlayback>((ref) => throw UnimplementedError('audioPlaybackProvider is overridden at start'));
final fileOpenerProvider = Provider<FileOpener>((ref) => throw UnimplementedError('fileOpenerProvider is overridden at start'));

/// Does this computer play a video inside the app? The phone does; the Windows app has no video plugin, so the viewer hands the downloaded video to the
/// computer's own player (the same `FileOpener` that opens a PDF) behind one big play button.
final videoInAppProvider = Provider<bool>((ref) => !Platform.isWindows);

/// Does this computer have a camera the app can use? The phone does; the Windows app does not (the image plugin there only opens a file box), so the
/// «camera / video / round video» rows of the attach sheet are not offered rather than doing nothing. Tests run on the Linux host: they see the camera.
final cameraOfferedProvider = Provider<bool>((ref) => !Platform.isWindows);

/// Where downloaded attachments are kept: a folder the phone may clear at any time. Replaced at start (`bootstrap.dart`).
final mediaDirProvider = Provider<Directory>((ref) => throw UnimplementedError('mediaDirProvider is overridden at start'));
