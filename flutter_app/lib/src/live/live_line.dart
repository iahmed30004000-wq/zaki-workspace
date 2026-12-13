import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../calls/call_ring.dart';
import '../chat/chat_state.dart' show reportIfSignedOut;
import '../i18n/i18n.dart';
import '../net/api_result.dart';
import '../net/workspace_api.dart';
import '../providers.dart';
import 'sse.dart';

/// THE SITE'S LIVE LINE WHILE THE APP IS ON SCREEN — the same stream the website and the Kotlin app hear (`GET /api/rt`, the session cookie). Its
/// frames carry ids only. Today it brings the ring of a call to this phone (F5b): `call.ring` and `call.changed` go to [CallRinger]. The chat keeps
/// asking `GET /api/chat/sync` on its own rhythm ([ChatLive]); the other frames are not read yet.
///
/// The site pings every 25 s: a line silent for a minute is dead and comes back. A line that ends comes back after a second; one that cannot open
/// waits 1, 2, 5, 10, then 30 s (the Kotlin app's `LiveLine`). «bye: evicted» (the person has too many lines open) waits a minute instead of pushing
/// their own browser tabs out; «bye: signed_out» and a 401 end the session. A ring is only worth hearing live, so the line asks the site to replay what
/// it missed (`Last-Event-ID`) only after a short drop, never after a ring's life ([ringFor]) and never after the app was left: an old ring never
/// rings again. Runs between [start] and [stop] (the chat's lifecycle: the app on screen and somebody signed in).
class LiveLine {
  LiveLine(
    this.ref, {
    this.silence = const Duration(seconds: 60),
    this.evictedWait = const Duration(seconds: 60),
    this.replayWithin = ringFor,
  });

  final Ref ref;

  /// No byte for this long (the site pings every 25 s): the line is dead.
  final Duration silence;
  final Duration evictedWait;

  /// A drop shorter than this is replayed (`Last-Event-ID`); a longer one starts from «now».
  final Duration replayWithin;

  bool _running = false;

  /// Raised by [stop] and by every line that ends: an answer or a byte of an older line changes nothing.
  int _gen = 0;
  int _failures = 0;
  String? _lastId;
  LiveStream? _stream;
  StreamSubscription<String>? _sub;
  Timer? _retry;
  Timer? _watchdog;
  Timer? _forget;

  /// A line is open and the site has written on it.
  bool connected = false;

  bool get running => _running;

  void start() {
    if (_running) return;
    _running = true;
    _failures = 0;
    unawaited(_open());
  }

  void stop() {
    _running = false;
    _gen++;
    _close();
    _retry?.cancel();
    _retry = null;
    _forget?.cancel();
    _forget = null;
    // the app was left: what rang meanwhile is not replayed when it comes back
    _lastId = null;
  }

  void _close() {
    connected = false;
    _watchdog?.cancel();
    _watchdog = null;
    unawaited(_sub?.cancel());
    _sub = null;
    _stream?.close();
    _stream = null;
  }

  Future<void> _open() async {
    if (!_running) return;
    final gen = ++_gen;
    final id = _lastId;
    final r = await ref.read(workspaceApiProvider).openStream(
      '/api/rt',
      query: const <String, String>{'tab': 'flutter'},
      headers: id == null ? null : <String, String>{'Last-Event-ID': id},
    );
    if (gen != _gen || !_running) {
      if (r is Ok<LiveStream>) r.value.close();
      return;
    }
    switch (r) {
      case Ok(:final value):
        // the line is back: what it missed is replayed now or never (a refused opening leaves the forgetting running)
        _forget?.cancel();
        _forget = null;
        _listen(value, gen);
      case Err(:final failure):
        if (failure.signedOut) {
          reportIfSignedOut(ref, failure);
          _again(const Duration(seconds: 5));
          return;
        }
        _again(backoff(++_failures));
    }
  }

  void _listen(LiveStream stream, int gen) {
    _stream = stream;
    final parser = SseParser();
    _watch(gen);
    _sub = stream.bytes.transform(const Utf8Decoder(allowMalformed: true)).transform(const LineSplitter()).listen(
      (line) {
        if (gen != _gen) return;
        _heard(gen);
        final frame = parser.line(line);
        if (frame != null) _frame(frame, gen);
      },
      onError: (Object _) => _ended(gen),
      onDone: () => _ended(gen),
      cancelOnError: true,
    );
  }

  /// A line was heard: the line is up (the site writes one at once), and the silence starts again.
  void _heard(int gen) {
    connected = true;
    _watch(gen);
  }

  void _watch(int gen) {
    _watchdog?.cancel();
    _watchdog = Timer(silence, () => _ended(gen));
  }

  void _frame(SseFrame frame, int gen) {
    switch (frame.event) {
      case null:
        break;
      case 'bye':
        if (frame.data.contains('signed_out')) {
          _ended(gen, wait: const Duration(seconds: 5));
          reportIfSignedOut(ref, ApiFailure(tr('auth.required'), key: 'auth.required', status: 401));
        } else if (frame.data.contains('evicted')) {
          _ended(gen, wait: evictedWait);
        } else {
          _ended(gen);
        }
        return;
      default:
        return; // ping (the line is alive), reload (the chat asks the site on its own rhythm)
    }
    final id = frame.id;
    if (id != null) _lastId = id;
    final Object? data;
    try {
      data = jsonDecode(frame.data);
    } on FormatException {
      return;
    }
    if (data is! Map<String, dynamic>) return;
    final kind = data['kind'];
    final callId = data['callId'];
    if (callId is! String || callId.isEmpty) return;
    if (kind == 'call.ring') unawaited(ref.read(callRingerProvider.notifier).ring(callId));
    if (kind == 'call.changed') unawaited(ref.read(callRingerProvider.notifier).changed(callId));
  }

  /// The line ended (the site closed it, it broke, it went silent, «bye»): it comes back after [wait]; after a second if the site had written on it,
  /// otherwise after the next wait of [backoff]. What it missed is replayed if it comes back within [replayWithin].
  void _ended(int gen, {Duration? wait}) {
    if (gen != _gen) return;
    _gen++;
    final opened = connected;
    _close();
    if (!_running) return;
    if (opened) _failures = 0;
    _forget?.cancel();
    _forget = Timer(replayWithin, () => _lastId = null);
    _again(wait ?? (opened ? const Duration(seconds: 1) : backoff(++_failures)));
  }

  void _again(Duration wait) {
    _retry?.cancel();
    _retry = Timer(wait, () {
      _retry = null;
      unawaited(_open());
    });
  }

  /// 1 s, 2 s, 5 s, 10 s, then every 30 s (the Kotlin app's).
  static Duration backoff(int failures) => switch (failures) {
        0 || 1 => const Duration(seconds: 1),
        2 => const Duration(seconds: 2),
        3 => const Duration(seconds: 5),
        4 => const Duration(seconds: 10),
        _ => const Duration(seconds: 30),
      };
}

final liveLineProvider = Provider<LiveLine>((ref) {
  final line = LiveLine(ref);
  ref.onDispose(line.stop);
  return line;
});
