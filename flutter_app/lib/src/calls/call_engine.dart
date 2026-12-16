import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../chat/chat_state.dart' show reportIfSignedOut;
import '../i18n/i18n.dart';
import '../net/api_result.dart';
import '../providers.dart';
import 'call_keeper.dart';
import 'call_tones.dart';
import 'call_media.dart';
import 'call_models.dart';
import 'call_repository.dart';
import 'call_rules.dart';

final callRepositoryProvider = Provider<CallRepository>((ref) => CallRepository(ref.watch(workspaceApiProvider)));

/// Where a call stands: being connected, in it, the network lost (rejoining quietly), over.
enum CallPhase { idle, connecting, live, lost, ended }

/// What a call is called on its screen and on its notification: a topic's title, the call's own title (a meeting), the name the conversation showed
/// (the other person of a private chat), whoever started it when that is not me, else «المكالمة». Pure.
String callTitle(CallDetail? d, String? name) {
  String? some(String? s) => (s == null || s.trim().isEmpty) ? null : s;
  return some(d?.conversationTitle) ?? some(d?.title) ?? some(name) ?? (d != null && !d.startedByMe ? some(d.startedByName) : null) ?? tr('calls.page_title');
}

/// The call as its screen draws it.
class CallUi {
  const CallUi({
    this.callId,
    this.name,
    this.detail,
    this.phase = CallPhase.idle,
    this.micOn = false,
    this.camOn = false,
    this.screenOn = false,
    this.canShareScreen = false,
    this.answeredAt,
    this.frontCamera = true,
    this.speaker = false,
    this.peers = const <MediaPeer>[],
    this.endText,
    this.notice,
  });

  final String? callId;

  /// The name the conversation showed when the call was opened (a private chat's other person).
  final String? name;
  final CallDetail? detail;
  final CallPhase phase;
  final bool micOn;
  final bool camOn;

  /// My screen is shared in this call, and whether this device can share it at all (Android, Windows).
  final bool screenOn;
  final bool canShareScreen;

  /// When the other person answered (the timer under the name counts from here); null while it goes out or rings.
  final DateTime? answeredAt;
  final bool frontCamera;
  final bool speaker;
  final List<MediaPeer> peers;

  /// Why it is over (`calls.ended`, «ما حدا ردّ», removed...), once [phase] is [CallPhase.ended].
  final String? endText;

  /// A line while the call runs: the microphone or the camera refused, «إنهاء للكل» refused. A tap clears it.
  final String? notice;

  bool get running => phase == CallPhase.connecting || phase == CallPhase.live || phase == CallPhase.lost;

  String get title => callTitle(detail, name);

  CallUi copyWith({CallDetail? detail, CallPhase? phase, bool? micOn, bool? camOn, bool? screenOn, bool? canShareScreen, DateTime? answeredAt, bool? frontCamera, bool? speaker, List<MediaPeer>? peers, String? endText, String? notice, bool clearNotice = false}) => CallUi(
        callId: callId,
        name: name,
        detail: detail ?? this.detail,
        phase: phase ?? this.phase,
        micOn: micOn ?? this.micOn,
        camOn: camOn ?? this.camOn,
        screenOn: screenOn ?? this.screenOn,
        canShareScreen: canShareScreen ?? this.canShareScreen,
        answeredAt: answeredAt ?? this.answeredAt,
        frontCamera: frontCamera ?? this.frontCamera,
        speaker: speaker ?? this.speaker,
        peers: peers ?? this.peers,
        endText: endText ?? this.endText,
        notice: clearNotice ? null : (notice ?? this.notice),
      );
}

/// THE CALL (F5, the Kotlin app's `CallEngine`): the site's own room `zk-<callId>` joined with the pass the site signs, so a call between the phone and the
/// site (or the Kotlin app) connects both ways. The site's rules: the microphone opens at once only in a private chat or for the starter, a network drop
/// rejoins quietly (6 tries, the site's backoff), a final reason ends it (left, removed, the room closed; another device of the same person took the seat).
/// It lives as long as the app: «رجوع» leaves the screen, never the call.
///
/// Every connect is one ATTEMPT: after each wait it checks it is still the current one, so «اطلع» while connecting, or another call, never brings an old
/// attempt back to life; what a room that is no longer the current one says is ignored; what the person chose (the microphone, the camera, the loudspeaker)
/// is kept apart from what a room reports, so a rejoin gives it back.
/// The clock the call's timer reads (a test sets its own).
final callNowProvider = Provider<DateTime Function()>((ref) => DateTime.now);

class CallEngine extends Notifier<CallUi> {
  late CallRepository _repo;
  late CallMediaFactory _newMedia;
  late CallKeeper _keeper;
  late CallTones _tones;

  CallMedia? _media;
  StreamSubscription<MediaEvent>? _events;
  Timer? _poll;
  Timer? _wait;
  int _attempt = 0;
  int _rejoins = 0;

  /// This attempt's drop was already handled (a failed connect is reported twice: its event, then the exception).
  bool _dropHandled = false;
  bool _disposed = false;

  /// The foreground service runs for this call; a start of it is on its way.
  bool _keeping = false;
  bool _askingKeeper = false;

  /// What the person chose, kept across rejoins (a room being torn down reports everything off).
  bool _wantMic = false;
  bool _wantCam = false;
  bool? _wantSpeaker;

  /// How often the site is asked again while the call runs (who is in it, whether it ended meanwhile).
  static const Duration recheckEvery = Duration(seconds: 15);

  /// While a private call this person started is still going out, the site is asked this often (the word under the name must move by itself).
  static const Duration ringCheckEvery = Duration(seconds: 2);

  /// After the busy tone the call is hung up by itself.
  static const Duration busyFor = Duration(seconds: 4);
  Timer? _busyHangup;
  Timer? _goingOut;
  String? _toneOf;

  @override
  CallUi build() {
    _repo = ref.watch(callRepositoryProvider);
    _newMedia = ref.watch(callMediaFactoryProvider);
    final keeper = _keeper = ref.watch(callKeeperProvider);
    final tones = _tones = ref.watch(callTonesProvider);
    keeper.onLeave = leave;
    ref.onDispose(() {
      _disposed = true;
      _attempt++;
      _poll?.cancel();
      _wait?.cancel();
      unawaited(_events?.cancel());
      unawaited(_media?.close());
      _media = null;
      keeper.onLeave = null;
      _busyHangup?.cancel();
      _goingOut?.cancel();
      unawaited(tones.stop());
      if (_keeping) unawaited(keeper.stop());
    });
    return const CallUi();
  }

  /// The sound and the picture of the current attempt, for the screen's video.
  CallMedia? get media => _media;

  /// Joins [callId]. A call already running or ended on screen is left as it is (coming back to the screen never joins again); [again] is the person's
  /// own «join» after an end. [name] is what the conversation called it (see [callTitle]).
  void join(String callId, {String? name, bool again = false}) {
    final now = state;
    if (now.callId == callId && (now.running || (now.phase == CallPhase.ended && !again))) return;
    if (now.callId != null && now.running) leave();
    _attempt++;
    _rejoins = 0;
    _wantMic = false;
    _wantCam = false;
    _wantSpeaker = null;
    if (_toneOf != null) unawaited(_tones.stop());
    _toneOf = null;
    _busyHangup?.cancel();
    _goingOut?.cancel();
    _goingOut = null;
    state = CallUi(callId: callId, name: name, phase: CallPhase.connecting);
    unawaited(_connect(callId, _attempt, first: true));
  }

  bool _alive(int my, String callId) => !_disposed && _attempt == my && state.callId == callId && state.phase != CallPhase.ended;

  Future<void> _connect(String callId, int my, {required bool first}) async {
    _dropHandled = false;
    final detailAnswer = await _repo.detail(callId);
    if (!_alive(my, callId)) return;
    final CallDetail detail;
    switch (detailAnswer) {
      case Ok(:final value):
        detail = value;
      case Err(:final failure):
        reportIfSignedOut(ref, failure);
        // offline on a rejoin is one more drop, not the end; the first connect says why it cannot
        if (!first && failure.offline) {
          _onDrop(callId, my);
        } else {
          _finish(callId, failure.offline ? tr('calls.failed') : failure.message);
        }
        return;
    }
    if (detail.ended) {
      _finish(callId, tr(CallRules.endKey(detail, removed: false)));
      return;
    }
    state = state.copyWith(detail: detail);
    _applyRing(detail);
    // a pass that does not stamp «joined» yet: «/joined» is said once the room is really entered (a missed call stays missed)
    final passAnswer = await _repo.pass(callId);
    if (!_alive(my, callId)) return;
    final CallPass pass;
    switch (passAnswer) {
      case Ok(:final value):
        pass = value;
      case Err(:final failure):
        if (failure.key == 'calls.e.not_configured') {
          _finish(callId, tr('calls.e.not_configured'));
        } else if (!first && failure.offline) {
          _onDrop(callId, my);
        } else {
          _finish(callId, failure.offline ? tr('calls.failed') : failure.message);
        }
        return;
    }
    if (!pass.usable) {
      _finish(callId, tr('calls.failed'));
      return;
    }
    final media = _newMedia();
    _media = media;
    final old = _events;
    _events = media.events.listen((e) {
      if (identical(_media, media) && _attempt == my) _onEvent(callId, my, e);
    });
    unawaited(old?.cancel());
    var connected = true;
    try {
      await media.connect(pass.url, pass.token);
    } catch (_) {
      connected = false;
    }
    if (!_alive(my, callId)) {
      unawaited(media.close());
      return;
    }
    if (!connected) {
      _onDrop(callId, my);
      return;
    }
    await _repo.joined(callId);
    if (!_alive(my, callId)) return;
    if (first) {
      _wantMic = CallRules.micOnAtJoin(detail);
      _wantCam = detail.video && CallRules.micOnAtJoin(detail);
    }
    // the phone asks for the microphone (and the camera) the first time they open; a refusal is said once, and listening goes on
    if (_wantMic && !await _set(() => media.setMicrophone(true))) _wantMic = false;
    if (!_alive(my, callId)) return;
    if (_wantCam) {
      if (await _set(() => media.setCamera(true))) {
        if (_alive(my, callId)) state = state.copyWith(frontCamera: true); // a new camera is the front one
      } else {
        _wantCam = false;
      }
    }
    if (!_alive(my, callId)) return;
    // a video call starts on the loudspeaker, an audio call on the earpiece (as a phone call does); a rejoin keeps the person's choice
    await _applySpeaker(_wantSpeaker ?? detail.video);
    if (!_alive(my, callId)) return;
    _rejoins = 0;
    state = state.copyWith(phase: CallPhase.live);
    _refresh();
    unawaited(_keep());
    _poll?.cancel();
    _poll = Timer.periodic(recheckEvery, (t) {
      if (!_alive(my, callId)) {
        t.cancel();
        return;
      }
      unawaited(_recheck(callId));
    });
    // the callee's timer counts from when they got in; the caller's from when the site says they answered
    if (state.detail?.startedByMe != true) state = state.copyWith(answeredAt: ref.read(callNowProvider)());
  }

  /// Turns the microphone or the camera; false (and the notice said) when the phone refused.
  Future<bool> _set(Future<void> Function() turn) async {
    try {
      await turn();
      return true;
    } catch (_) {
      if (!_disposed && state.running) state = state.copyWith(notice: tr('appshell.call.no_media'));
      return false;
    }
  }

  void _onEvent(String callId, int my, MediaEvent e) {
    switch (e) {
      case MediaDisconnected(:final reason):
        if (reason == 'PARTICIPANT_REMOVED') {
          _finish(callId, tr(CallRules.endKey(state.detail, removed: true)));
        } else if (reason == 'DUPLICATE_IDENTITY') {
          // the same person took the seat on another device: the call goes on there
          _finish(callId, tr('appshell.call.elsewhere'));
        } else if (CallRules.isDrop(reason)) {
          _onDrop(callId, my);
        } else {
          unawaited(() async {
            await _recheck(callId);
            _finish(callId, tr(CallRules.endKey(state.detail, removed: false)));
          }());
        }
      case MediaReconnecting():
        if (state.phase == CallPhase.live) state = state.copyWith(phase: CallPhase.lost);
      case MediaReconnected():
        if (state.phase == CallPhase.lost) state = state.copyWith(phase: CallPhase.live);
      case MediaChanged():
        if (state.phase == CallPhase.live) _refresh();
    }
  }

  void _onDrop(String callId, int my) {
    if (!_alive(my, callId) || _dropHandled) return;
    _dropHandled = true;
    _rejoins++;
    if (_rejoins > CallRules.maxRejoins) {
      _finish(callId, tr('calls.failed'));
      return;
    }
    state = state.copyWith(phase: CallPhase.lost);
    _letGoOfMedia();
    _wait?.cancel();
    _wait = Timer(CallRules.rejoinDelay(_rejoins), () {
      if (_alive(my, callId)) unawaited(_connect(callId, my, first: false));
    });
  }

  /// What the caller hears and reads while the call goes out: the ringback while it goes out and rings, the busy tone (and then the hang-up) when they are busy,
  /// nothing once they answer; the timer starts at their answer. Only for the starter of a private call (the site tells nobody else).
  void _applyRing(CallDetail d) {
    final ring = d.startedByMe ? d.ring : null;
    if (ring == null || state.phase == CallPhase.ended) return;
    if (ring == 'answered' && state.answeredAt == null) state = state.copyWith(answeredAt: ref.read(callNowProvider)());
    // while it goes out the site is asked every couple of seconds, so the word under the name moves by itself
    if (CallRules.ringGoesOut(ring)) {
      final callId = d.id;
      final my = _attempt;
      _goingOut ??= Timer.periodic(ringCheckEvery, (t) {
        if (!_alive(my, callId)) {
          t.cancel();
          _goingOut = null;
          return;
        }
        unawaited(_recheck(callId));
      });
    } else {
      _goingOut?.cancel();
      _goingOut = null;
    }
    final tone = CallRules.ringGoesOut(ring) ? 'ringback' : (ring == 'busy' ? 'busy' : null);
    if (tone == _toneOf) return;
    _toneOf = tone;
    final speaker = state.speaker;
    if (tone == 'ringback') {
      unawaited(_tones.ringback(speaker: speaker));
    } else if (tone == 'busy') {
      unawaited(_tones.busy(speaker: speaker));
      // after the busy tone the call is hung up by itself (the other person is not there to take it)
      _busyHangup?.cancel();
      _busyHangup = Timer(busyFor, () {
        if (!_disposed && state.running) leave(text: tr('appshell.call.st_busy'));
      });
    } else {
      unawaited(_tones.stop());
    }
  }

  /// The site's detail again: the people and what the person may do, and whether the call ended meanwhile.
  Future<void> _recheck(String callId) async {
    final r = await _repo.detail(callId);
    if (_disposed || state.callId != callId || state.phase == CallPhase.ended || r is! Ok<CallDetail>) return;
    state = state.copyWith(detail: r.value);
    if (r.value.ended) {
      _finish(callId, tr(CallRules.endKey(r.value, removed: false)));
    } else {
      _applyRing(r.value);
    }
  }

  /// Who is in the room now, with their camera (or screen), whether they speak, and my own microphone and camera.
  void _refresh() {
    final m = _media;
    if (m == null) return;
    // the share ended by itself (the system's own «stop» chip): the service gives the capture's kind back
    if (state.screenOn && !m.screenOn) unawaited(_keeper.screen(false));
    state = state.copyWith(peers: m.peers(), micOn: m.micOn, camOn: m.camOn, screenOn: m.screenOn, canShareScreen: m.canShareScreen);
  }

  Future<void> toggleMic() async {
    final m = _media;
    if (m == null || !state.running) return;
    final on = !state.micOn;
    if (await _set(() => m.setMicrophone(on))) {
      _wantMic = on;
      if (on) unawaited(_keep()); // allowed now: the service may keep it
    }
    if (identical(_media, m)) _refresh();
  }

  Future<void> toggleCamera() async {
    final m = _media;
    if (m == null || !state.running) return;
    final on = !state.camOn;
    if (await _set(() => m.setCamera(on))) {
      _wantCam = on;
      if (on) unawaited(_keep());
    }
    if (identical(_media, m)) _refresh();
  }

  bool _togglingScreen = false;

  /// «شارك شاشتك»: the person agrees to the capture first (Android's own box), the service takes the capture's kind, then the screen goes into the room.
  /// A refusal or a capture that could not start says its own line and leaves nothing half-open. One press at a time (the box may stay open a while), and
  /// after every wait the call is checked to be still the same one.
  Future<void> toggleScreen() async {
    final m = _media;
    if (m == null || !state.running || !m.canShareScreen || _togglingScreen) return;
    _togglingScreen = true;
    try {
      bool same() => !_disposed && identical(_media, m) && state.running;
      if (state.screenOn) {
        await _set(() => m.setScreenShare(false));
        unawaited(_keeper.screen(false));
      } else {
        if (!await _askScreen(() async {
          if (!await m.requestScreenCapture()) throw StateError('the capture was refused');
        })) {
          return;
        }
        if (!same()) return;
        await _keep();
        if (!same()) return;
        if (!await _keeper.screen(true)) {
          // no service to hold the capture (nothing allowed to keep): Android would refuse it after the box
          if (!_disposed && state.running) state = state.copyWith(notice: tr('appshell.call.no_screen'));
          return;
        }
        if (!same()) {
          unawaited(_keeper.screen(false));
          return;
        }
        if (!await _askScreen(() => m.setScreenShare(true))) unawaited(_keeper.screen(false));
      }
      if (identical(_media, m)) _refresh();
    } finally {
      _togglingScreen = false;
    }
  }

  /// Like [_set], with the screen's own line.
  Future<bool> _askScreen(Future<void> Function() turn) async {
    try {
      await turn();
      return true;
    } catch (_) {
      if (!_disposed && state.running) state = state.copyWith(notice: tr('appshell.call.no_screen'));
      return false;
    }
  }

  Future<void> flipCamera() async {
    final m = _media;
    if (m == null || !state.camOn) return;
    final toBack = state.frontCamera;
    if (await m.flipCamera(toBack: toBack) && identical(_media, m)) state = state.copyWith(frontCamera: !toBack);
  }

  Future<void> toggleSpeaker() async {
    final on = !state.speaker;
    _wantSpeaker = on;
    await _applySpeaker(on);
  }

  Future<void> _applySpeaker(bool on) async {
    final m = _media;
    if (m == null) return;
    await m.setSpeaker(on);
    if (_toneOf != null) unawaited(_tones.speaker(on));
    if (identical(_media, m) && state.running) state = state.copyWith(speaker: on);
  }

  /// «اطلع»: out of the room, and the site told (`/leave`: a private call ends for both, a group's when the room empties).
  void leave({String? text}) {
    final callId = state.callId;
    if (callId == null || !state.running) return;
    unawaited(_repo.leave(callId));
    _finish(callId, text ?? tr('calls.ended'));
  }

  /// «إنهاء للكل» (the host): the site ends it for everybody; a refusal is said and the call goes on.
  Future<void> endForAll() async {
    final callId = state.callId;
    if (callId == null || !state.running) return;
    final r = await _repo.end(callId);
    if (_disposed || state.callId != callId || !state.running) return;
    switch (r) {
      case Ok():
        _finish(callId, tr('calls.ended'));
      case Err(:final failure):
        state = state.copyWith(notice: failure.message);
    }
  }

  void consumeNotice() {
    if (!_disposed && state.notice != null) state = state.copyWith(clearNotice: true);
  }

  /// The screen was closed after the end: the call is forgotten.
  void dismiss() {
    if (!_disposed && state.phase == CallPhase.ended) state = const CallUi();
  }

  /// The foreground service, once per call, as soon as there is something to keep (the microphone or the camera allowed; Android says).
  Future<void> _keep() async {
    if (_keeping || _askingKeeper) return;
    final callId = state.callId;
    final my = _attempt;
    _askingKeeper = true;
    final started = await _keeper.start(title: tr('calls.pip_card'), text: state.title, leave: tr('calls.leave'));
    _askingKeeper = false;
    if (!started) return;
    // the call ended while Android was being asked: the service goes at once
    if (_disposed || _attempt != my || state.callId != callId || !state.running) {
      unawaited(_keeper.stop());
      return;
    }
    _keeping = true;
  }

  void _letGoOfMedia() {
    // the room goes and the capture with it: the service gives the capture's kind back, and the button no longer says «sharing»
    if (state.screenOn) {
      unawaited(_keeper.screen(false));
      state = state.copyWith(screenOn: false);
    }
    unawaited(_events?.cancel());
    _events = null;
    unawaited(_media?.close());
    _media = null;
  }

  void _finish(String callId, String text) {
    if (_disposed || state.callId != callId || state.phase == CallPhase.ended) return;
    _attempt++;
    _wait?.cancel();
    _poll?.cancel();
    _letGoOfMedia();
    if (_keeping) {
      _keeping = false;
      unawaited(_keeper.stop());
    }
    _busyHangup?.cancel();
    _goingOut?.cancel();
    _goingOut = null;
    // they were busy (or declined): the busy tone is heard as the call closes; any other end is silent
    if (state.detail?.startedByMe == true && state.detail?.ring == 'busy' && _toneOf != 'busy') {
      unawaited(_tones.busy(speaker: state.speaker));
    } else if (_toneOf != null) {
      unawaited(_tones.stop());
    }
    _toneOf = null;
    state = state.copyWith(phase: CallPhase.ended, endText: text, peers: const <MediaPeer>[], micOn: false, camOn: false);
  }
}

final callEngineProvider = NotifierProvider<CallEngine, CallUi>(CallEngine.new);
