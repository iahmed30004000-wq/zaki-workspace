import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../i18n/i18n.dart';
import '../net/api_result.dart';
import '../providers.dart';
import 'chat_models.dart';
import 'chat_state.dart' show chatRepositoryProvider;
import 'emoji_data.dart';
import 'media_cache.dart';
import 'platform.dart';

final mediaCacheProvider = Provider<MediaCache>((ref) => MediaCache(dir: ref.watch(mediaDirProvider), api: ref.watch(workspaceApiProvider)));

/// The file of an attachment on this phone, fetched once (null: it cannot be had now — the tile says so and a tap tries again).
final attachmentFileProvider = FutureProvider.family<File?, String>((ref, url) => ref.read(mediaCacheProvider).get(url));

/// The picture of one of Zaki's stickers (a public file of the site), fetched once.
final zakiStickerProvider = FutureProvider.family<File?, String>((ref, id) => ref.read(mediaCacheProvider).get(zakiPath(id), ext: '.webp'));

/// My GIFs (kept and recently sent). Null when the list cannot be had (the panel says so and offers a retry).
final gifsProvider = FutureProvider.autoDispose<GifList?>((ref) async {
  final r = await ref.read(chatRepositoryProvider).gifs();
  return r is Ok<GifList> ? r.value : null;
});

// ── the voice being heard ────────────────────────────────────────────────────────────────────────────────────

/// The speeds a voice message is heard at: each tap on the speed chip moves to the next.
const List<double> voiceSpeeds = <double>[1, 1.5, 2];

class VoiceNow {
  const VoiceNow({this.url, this.state = PlayState.stopped, this.position = Duration.zero, this.speed = 1, this.failure});
  final String? url;
  final PlayState state;
  final Duration position;
  final double speed;

  /// Why the last try to hear [url] failed, as the sentence its tile shows in place of the time (null: it did not fail). A tap tries again.
  final String? failure;

  bool get failed => failure != null;

  bool isPlaying(String u) => url == u && state == PlayState.playing;

  VoiceNow copyWith({String? url, PlayState? state, Duration? position, double? speed}) =>
      VoiceNow(url: url ?? this.url, state: state ?? this.state, position: position ?? this.position, speed: speed ?? this.speed, failure: failure);
}

/// The sentence under a voice message that could not be fetched: what the server or the line said, never a blank «failed» (the owner's phone, 13/12:
/// one note said only «ما قدرنا نشغّل الرسالة الصوتية», with nothing to tell a lost file from a lost line). Pure.
String voiceFailureText(ApiFailure f) {
  // Drive would not give the file now (the server says so in its answer): a while later it may
  if (f.key == 'files.drive_unavailable') return tr('appshell.files.drive_unavailable');
  // the attachment door answers a bare 404 for a file it cannot give: its bytes are not on the server, or it is not this person's to read
  if (f.status == 404) return tr('chat.f.not_found');
  // the line: no internet, no answer, too slow — the sentence the failure already carries
  if (f.offline) return f.message;
  if ((f.status ?? 0) >= 500) return tr('appshell.net.server_error');
  return tr('appshell.chat.voice_failed');
}

/// ONE voice message plays at a time: pressing another stops the first. The file comes from the phone's cache (fetched once). Pure of widgets, so the tests drive it.
class VoicePlayback extends Notifier<VoiceNow> {
  StreamSubscription<Duration>? _pos;
  StreamSubscription<void>? _done;
  late final AudioPlayback _audio;

  @override
  VoiceNow build() {
    _audio = ref.read(audioPlaybackProvider);
    _pos = _audio.position.listen((p) {
      if (ref.mounted && state.url != null) state = state.copyWith(position: p);
    });
    _done = _audio.completed.listen((_) {
      if (ref.mounted) state = VoiceNow(speed: state.speed);
    });
    ref.onDispose(() {
      unawaited(_pos?.cancel());
      unawaited(_done?.cancel());
      unawaited(_audio.stop());
    });
    return const VoiceNow();
  }

  /// Play / pause the voice of [url]; another one playing stops.
  Future<void> toggle(String url) async {
    if (state.url == url && state.state == PlayState.playing) {
      await _audio.pause();
      if (ref.mounted) state = state.copyWith(state: PlayState.paused);
      return;
    }
    final resume = state.url == url && state.state == PlayState.paused;
    final from = resume ? state.position : Duration.zero;
    if (state.url != null && state.url != url) await _audio.stop();
    if (!ref.mounted) return;
    state = VoiceNow(url: url, state: PlayState.playing, position: from, speed: state.speed);
    final cache = ref.read(mediaCacheProvider);
    final got = await cache.fetch(url);
    if (!ref.mounted || state.url != url) return; // another voice was pressed while this one was coming
    final file = got.file;
    if (file == null) {
      state = VoiceNow(url: url, speed: state.speed, failure: voiceFailureText(got.failure ?? diskFailure));
      return;
    }
    try {
      await _audio.play(file.path, from: from, speed: state.speed);
    } on Object {
      // the phone's player refused the file: a broken copy is forgotten, so the next tap fetches it again; the button never stays on «pause» for nothing
      cache.forget(url);
      if (ref.mounted && state.url == url) state = VoiceNow(url: url, speed: state.speed, failure: tr('appshell.chat.voice_failed'));
    }
  }

  /// Jump to [fraction] (0..1) of a voice of [total] length: the person dragged the wave.
  Future<void> seek(String url, double fraction, Duration total) async {
    final to = Duration(milliseconds: (total.inMilliseconds * fraction.clamp(0.0, 1.0)).round());
    if (state.url != url) {
      await toggle(url);
    }
    if (!ref.mounted) return;
    await _audio.seek(to);
    if (ref.mounted) state = state.copyWith(position: to);
  }

  /// 1× → 1.5× → 2× → 1×, kept for the next voice too.
  Future<void> cycleSpeed() async {
    final next = voiceSpeeds[(voiceSpeeds.indexOf(state.speed) + 1) % voiceSpeeds.length];
    state = state.copyWith(speed: next);
    if (state.url != null) await _audio.setSpeed(next);
  }

  Future<void> stop() async {
    await _audio.stop();
    if (ref.mounted) state = VoiceNow(speed: state.speed);
  }
}

final voicePlaybackProvider = NotifierProvider<VoicePlayback, VoiceNow>(VoicePlayback.new);
