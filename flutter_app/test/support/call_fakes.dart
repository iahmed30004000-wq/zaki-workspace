import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:zaki_workspace/src/calls/call_keeper.dart';
import 'package:zaki_workspace/src/calls/call_tones.dart';
import 'package:zaki_workspace/src/calls/call_media.dart';
import 'package:zaki_workspace/src/calls/call_ring.dart';
import 'package:zaki_workspace/src/net/api_result.dart';

import 'fakes.dart';

/// One attempt's room, scripted: what the engine asks of it is recorded, what the room says is said by the test ([emit]).
class FakeMedia implements CallMedia {
  FakeMedia({this.connectFails = false, this.micFails = false, this.camFails = false, this.connectGate, List<MediaPeer>? others}) : others = others ?? <MediaPeer>[];

  bool connectFails;
  bool micFails;
  bool camFails;

  /// When set, `connect` waits for it (a connection still being made).
  Completer<void>? connectGate;
  List<MediaPeer> others;
  bool meSpeaking = false;
  bool flipWorks = true;

  String? url;
  String? token;
  bool closed = false;
  bool _mic = false;
  bool _cam = false;
  bool? speaker;
  bool canShare = true;
  bool screenAllowed = true;
  bool screenFails = false;
  bool _screen = false;
  bool? flippedToBack;
  final StreamController<MediaEvent> _events = StreamController<MediaEvent>.broadcast(sync: true);

  void emit(MediaEvent e) => _events.add(e);

  @override
  Stream<MediaEvent> get events => _events.stream;

  @override
  Future<void> connect(String url, String token) async {
    this.url = url;
    this.token = token;
    final gate = connectGate;
    if (gate != null) await gate.future;
    if (connectFails) throw StateError('no room');
  }

  @override
  Future<void> close() async => closed = true;

  @override
  List<MediaPeer> peers() => <MediaPeer>[MediaPeer(id: 'u1', name: 'أحمد', isMe: true, micOn: _mic, speaking: meSpeaking, video: _cam ? 'cam-me' : null), ...others];

  @override
  bool get micOn => _mic;

  @override
  bool get camOn => _cam;

  @override
  Future<void> setMicrophone(bool on) async {
    if (on && micFails) throw StateError('the microphone was refused');
    _mic = on;
  }

  @override
  Future<void> setCamera(bool on) async {
    if (on && camFails) throw StateError('the camera was refused');
    _cam = on;
  }

  /// The capture ended under the call (the system's own «stop sharing»).
  void endScreenByItself() => _screen = false;

  @override
  bool get canShareScreen => canShare;

  @override
  bool get screenOn => _screen;

  @override
  Future<bool> requestScreenCapture() async => screenAllowed;

  @override
  Future<void> setScreenShare(bool on) async {
    if (on && screenFails) throw StateError('the capture would not start');
    _screen = on;
  }

  @override
  Future<bool> flipCamera({required bool toBack}) async {
    if (!flipWorks) return false;
    flippedToBack = toBack;
    return true;
  }

  @override
  Future<void> setSpeaker(bool on) async => speaker = on;

  /// A picture stand-in: its key says whose video and whether it is mirrored.
  @override
  Widget videoView(Object video, {required bool mirror}) => ColoredBox(key: Key('video-$video${mirror ? '-mirror' : ''}'), color: const Color(0xFF3A5068));
}

/// Every room the engine makes, in order; how the next ones behave is set here.
class FakeRooms {
  final List<FakeMedia> made = <FakeMedia>[];
  bool connectFails = false;
  bool micFails = false;
  bool camFails = false;
  Completer<void>? connectGate;
  List<MediaPeer> others = <MediaPeer>[];

  CallMedia make() {
    final m = FakeMedia(connectFails: connectFails, micFails: micFails, camFails: camFails, connectGate: connectGate, others: List<MediaPeer>.of(others));
    made.add(m);
    return m;
  }

  FakeMedia get last => made.last;
}

/// The foreground service, recorded. [answer] is whether Android started it.
class FakeKeeper implements CallKeeper {
  bool answer = true;
  final List<String> log = <String>[];
  void Function()? leave;

  @override
  set onLeave(void Function()? f) => leave = f;

  @override
  Future<bool> start({required String title, required String text, required String leave}) async {
    log.add('start:$title|$text|$leave');
    return answer;
  }

  @override
  Future<void> stop() async => log.add('stop');

  @override
  Future<bool> screen(bool on) async {
    log.add('screen:$on');
    return answer;
  }
}

/// The caller's tones, recorded: what would be heard («ringback», «busy», «stop»), and on which route.
class FakeTones implements CallTones {
  final List<String> log = <String>[];

  @override
  Future<void> ringback({required bool speaker}) async => log.add('ringback:${speaker ? 'speaker' : 'ear'}');
  @override
  Future<void> busy({required bool speaker}) async => log.add('busy:${speaker ? 'speaker' : 'ear'}');
  @override
  Future<void> speaker(bool on) async => log.add('route:${on ? 'speaker' : 'ear'}');
  @override
  Future<void> stop() async => log.add('stop');
}

/// `GET /api/calls/[id]` as the site answers it.
Map<String, dynamic> callJson({
  String id = 'k1',
  String kind = 'DM',
  bool video = false,
  bool startedByMe = true,
  String? endedAt,
  String? endedHow,
  bool canEnd = false,
  String? conversationTitle,
  String? title,
  String startedBy = 'أحمد',
  bool answered = false,
  String? ring,
  int ringSeconds = 30,
  List<Map<String, dynamic>> people = const <Map<String, dynamic>>[],
}) =>
    <String, dynamic>{
      'id': id,
      'title': title,
      'conversationId': 'dm1',
      'conversationTitle': conversationTitle,
      'spaceId': null,
      'video': video,
      'kind': kind,
      'rangCount': 0,
      'ring': ring,
      'ringSeconds': ringSeconds,
      'startedByMe': startedByMe,
      'answered': answered,
      'endedHow': endedHow,
      'startedAt': '2026-12-13T09:00:00.000Z',
      'endedAt': endedAt,
      'startedBy': <String, dynamic>{'id': startedByMe ? 'u1' : 'u2', 'name': startedBy, 'avatarUrl': null},
      'path': '/calls/$id',
      'people': people,
      'can': <String, dynamic>{'invite': false, 'end': canEnd},
      'assistant': <String, dynamic>{'available': false, 'present': false},
    };

/// The site's call doors, scripted: each answer can be replaced by a refusal, and every request is recorded (`METHOD path`, with its body).
class FakeCallServer {
  Map<String, dynamic> detail = callJson();
  ApiFailure? detailFailure;
  ApiFailure? passFailure;
  ApiFailure? endFailure;
  ApiFailure? startFailure;

  /// `GET …/minutes` as the site answers it: the text record's mark, and the minutes (null · pending · done · empty · failed). Null `recording` = the site sends none.
  Map<String, dynamic>? recording = <String, dynamic>{'on': false, 'canSet': false, 'days': 30};
  String? minutesState;
  Map<String, dynamic>? minutesBody;
  ApiFailure? minutesFailure;

  /// The id `POST …/call` answers (the call started, or the one going on).
  String startsAs = 'k1';
  final List<String> asked = <String>[];
  final List<({String path, Object? body})> sent = <({String path, Object? body})>[];

  int count(String request) => asked.where((a) => a == request).length;

  /// The answer to a call door, or null when [path] is not one (another stand-in answers it).
  Future<ApiResult<Map<String, dynamic>>>? handle(String method, String path, Object? body) {
    final start = RegExp(r'^/api/chat/conversations/([^/]+)/call$').hasMatch(path);
    if (!start && !path.startsWith('/api/calls/')) return null;
    asked.add('$method $path');
    sent.add((path: path, body: body));
    ApiResult<Map<String, dynamic>> answer() {
      if (start && method == 'POST') return startFailure != null ? Err<Map<String, dynamic>>(startFailure!) : Ok(<String, dynamic>{'id': startsAs, 'created': true});
      if (method == 'GET' && RegExp(r'^/api/calls/[^/]+$').hasMatch(path)) {
        return detailFailure != null ? Err<Map<String, dynamic>>(detailFailure!) : Ok(<String, dynamic>{...detail, 'id': path.split('/').last});
      }
      if (path.endsWith('/token')) {
        return passFailure != null ? Err<Map<String, dynamic>>(passFailure!) : const Ok(<String, dynamic>{'url': 'wss://calls.example.test', 'token': 'pass-1', 'room': 'zk-k1', 'noiseFilter': false});
      }
      if (path.endsWith('/minutes')) {
        if (minutesFailure != null) return Err<Map<String, dynamic>>(minutesFailure!);
        if (method == 'POST') {
          final b = body is Map ? body : const <String, Object?>{};
          recording = <String, dynamic>{...?recording, if (b['on'] is bool) 'on': b['on'], if (b['retentionDays'] is int) 'days': b['retentionDays']};
          return Ok(recording!);
        }
        return Ok(<String, dynamic>{if (recording != null) 'recording': recording, 'state': minutesState, 'minutes': minutesBody});
      }
      if (path.endsWith('/end')) return endFailure != null ? Err<Map<String, dynamic>>(endFailure!) : const Ok(<String, dynamic>{'ok': true});
      return const Ok(<String, dynamic>{'ok': true});
    }

    return Future<ApiResult<Map<String, dynamic>>>.value(answer());
  }

  /// [api]'s site answers the call doors first, then whatever answered before.
  void attach(FakeApi api) {
    final before = api.server;
    api.server = (method, path, query, body) =>
        handle(method, path, body) ?? (before != null ? before(method, path, query, body) : Future<ApiResult<Map<String, dynamic>>>.value(Err<Map<String, dynamic>>(const ApiFailure('not found', status: 404))));
  }
}

/// The ring's sound in a test: «ring» (the ringtone and the vibration), «buzz» (the vibration only: a call is on), «quiet».
class FakeRingTone implements RingTone {
  final List<String> log = <String>[];
  bool ringing = false;

  @override
  Future<void> start({required bool sound}) async {
    log.add(sound ? 'ring' : 'buzz');
    ringing = true;
  }

  @override
  Future<void> stop() async {
    log.add('quiet');
    ringing = false;
  }
}
