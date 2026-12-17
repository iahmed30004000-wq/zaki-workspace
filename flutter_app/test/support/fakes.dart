import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:zaki_workspace/src/calls/call_keeper.dart';
import 'package:zaki_workspace/src/calls/call_media.dart';
import 'package:zaki_workspace/src/calls/call_ring.dart';
import 'package:zaki_workspace/src/chat/platform.dart';
import 'package:zaki_workspace/src/chat/voice/speech_state.dart';
import 'package:zaki_workspace/src/config/app_config.dart';
import 'package:zaki_workspace/src/crash/crash_reporter.dart';
import 'package:zaki_workspace/src/crash/crash_store.dart';
import 'package:zaki_workspace/src/i18n/i18n.dart';
import 'package:zaki_workspace/src/lock/app_lock.dart';
import 'package:zaki_workspace/src/net/api_result.dart';
import 'package:zaki_workspace/src/net/models.dart';
import 'package:zaki_workspace/src/net/workspace_api.dart';
import 'package:zaki_workspace/src/providers.dart';
import 'package:zaki_workspace/src/shell/router.dart' show homePathProvider;
import 'package:zaki_workspace/src/store/kv_store.dart';

import 'call_fakes.dart';
import 'platform_fakes.dart';

/// A stand-in for the site: every call is recorded, every answer is set by the test.
class FakeApi implements WorkspaceApi {
  FakeApi({this.signedIn = false});

  bool signedIn;
  Me meNow = const Me(id: 'u1', name: 'أحمد', username: 'ahmad');
  ApiResult<Me>? meOverride;
  ApiResult<LoginResult> loginAnswer = const Ok(LoginResult(ok: true, next: '/'));
  ApiResult<void> passwordAnswer = const Ok<void>(null);
  ApiResult<void> noticeAnswer = const Ok<void>(null);
  ApiResult<void> clientErrorsAnswer = const Ok<void>(null);
  final List<String> calls = <String>[];

  /// The site's JSON API, scripted: set by a test that needs a feature's data. Without it every call is a lost connection.
  Future<ApiResult<Map<String, dynamic>>> Function(String method, String path, Map<String, String> query, Object? body)? server;
  Map<String, Uint8List> bytes = <String, Uint8List>{};
  final List<List<Map<String, Object?>>> sentReports = <List<Map<String, Object?>>>[];

  @override
  Future<ApiResult<LoginResult>> login(String identifier, String password) async {
    calls.add('login:$identifier');
    if (loginAnswer is Ok<LoginResult>) signedIn = true;
    return loginAnswer;
  }

  @override
  Future<ApiResult<Me>> me() async {
    calls.add('me');
    return meOverride ?? Ok(meNow);
  }

  @override
  Future<ApiResult<void>> changePassword(String currentPassword, String newPassword) async {
    calls.add('password:$currentPassword>$newPassword');
    if (passwordAnswer is Ok<void>) meNow = Me(id: meNow.id, name: meNow.name, username: meNow.username, transparencyPending: meNow.transparencyPending);
    return passwordAnswer;
  }

  @override
  Future<ApiResult<void>> acceptNotice() async {
    calls.add('notice');
    if (noticeAnswer is Ok<void>) meNow = Me(id: meNow.id, name: meNow.name, username: meNow.username, mustChangePassword: meNow.mustChangePassword);
    return noticeAnswer;
  }

  @override
  Future<ApiResult<void>> logout() async {
    calls.add('logout');
    return const Ok<void>(null);
  }

  @override
  Future<ApiResult<void>> sendClientErrors(List<Map<String, Object?>> reports) async {
    calls.add('client-errors:${reports.length}');
    sentReports.add(reports);
    return clientErrorsAnswer;
  }

  @override
  Future<ApiResult<Map<String, dynamic>>> getJson(String path, {Map<String, String>? query}) async {
    calls.add('GET $path');
    final handler = server;
    if (handler == null) return Err<Map<String, dynamic>>(offlineFailure('appshell.net.offline'));
    return handler('GET', path, query ?? const <String, String>{}, null);
  }

  @override
  Future<ApiResult<Map<String, dynamic>>> sendJson(String method, String path, {Object? body, Map<String, String>? query}) async {
    calls.add('$method $path');
    final handler = server;
    if (handler == null) return Err<Map<String, dynamic>>(offlineFailure('appshell.net.offline'));
    return handler(method, path, query ?? const <String, String>{}, body);
  }

  /// Every upload the fake received: the path, the text fields, and the file's path on the "phone".
  final List<({String path, String filePath, String fileName, Map<String, String> fields})> uploads = <({String path, String filePath, String fileName, Map<String, String> fields})>[];

  @override
  Future<ApiResult<Map<String, dynamic>>> uploadFile(String path, {required String filePath, required String fileName, Map<String, String> fields = const <String, String>{}, void Function(double progress)? onProgress}) async {
    calls.add('UPLOAD $path');
    uploads.add((path: path, filePath: filePath, fileName: fileName, fields: fields));
    final handler = server;
    if (handler == null) return Err<Map<String, dynamic>>(offlineFailure('appshell.net.offline'));
    onProgress?.call(0.5);
    final r = await handler('UPLOAD', path, fields, <String, Object?>{'filePath': filePath, 'fileName': fileName});
    if (r is Ok) onProgress?.call(1);
    return r;
  }

  @override
  Future<Uint8List?> getBytes(String path) async => bytes[path];

  /// How many downloads were asked, by path.
  final Map<String, int> downloads = <String, int>{};

  /// Answers given to the downloads of a path BEFORE its bytes, one per try, in order (a broken line, then the file). A path with no bytes and no
  /// answer left is answered as the site's attachment door answers a file it cannot give: a bare 404.
  final Map<String, List<ApiFailure>> downloadRefusals = <String, List<ApiFailure>>{};

  @override
  Future<ApiFailure?> downloadFile(String path, String savePath, {void Function(double progress)? onProgress}) async {
    downloads[path] = (downloads[path] ?? 0) + 1;
    final refusals = downloadRefusals[path];
    if (refusals != null && refusals.isNotEmpty) return refusals.removeAt(0);
    final data = bytes[path];
    if (data == null) return failureOf(404, null);
    File(savePath).writeAsBytesSync(data); // sync: a test's fake clock cannot wait for real disk IO
    onProgress?.call(1);
    return null;
  }

  /// The live line (`/api/rt`), scripted: every line the app opens is kept here, for a test to write the site's frames on and to end. While
  /// [streamRefusal] is set, an opening is refused with it instead (a 401, the network gone). A line nobody writes on stays open and silent.
  final List<FakeLine> lines = <FakeLine>[];
  ApiFailure? streamRefusal;

  /// The open line, the newest.
  FakeLine get line => lines.lastWhere((l) => !l.refused);

  @override
  Future<ApiResult<LiveStream>> openStream(String path, {Map<String, String>? query, Map<String, String>? headers}) async {
    final refusal = streamRefusal;
    final line = FakeLine(path, query ?? const <String, String>{}, headers ?? const <String, String>{}, refused: refusal != null);
    lines.add(line);
    if (refusal != null) return Err(refusal);
    return Ok(LiveStream(line.bytes, line.cancel));
  }

  @override
  Future<bool> hasSession() async => signedIn;

  @override
  Future<void> clearSession() async {
    calls.add('clear');
    signedIn = false;
  }
}

class FakeAuthenticator implements Authenticator {
  FakeAuthenticator({this.isAvailable = true, this.accepts = true});
  bool isAvailable;
  bool accepts;
  int prompts = 0;

  @override
  Future<bool> available() async => isAvailable;

  @override
  Future<bool> authenticate(String reason) async {
    prompts++;
    return accepts;
  }
}

class MemoryLockStore implements LockStore {
  MemoryLockStore([this.on = false]);
  bool on;

  @override
  Future<bool> enabled() async => on;

  @override
  Future<void> setEnabled(bool value) async => on = value;
}

class Rig {
  Rig({
    required this.api,
    required this.auth,
    required this.lock,
    required this.store,
    required this.dir,
    required this.overrides,
    required this.picker,
    required this.recorder,
    required this.speech,
    required this.playback,
    required this.opener,
    required this.media,
    required this.rooms,
    required this.keeper,
    required this.tone,
  });

  /// The call's rooms and its foreground service (F5): never the real LiveKit or Android in a test.
  final FakeRooms rooms;
  final FakeKeeper keeper;

  /// The ring's sound (F5b): what would sound, never the phone's ringtone.
  final FakeRingTone tone;
  final FakePicker picker;
  final FakeRecorder recorder;
  final FakeSpeech speech;
  final FakePlayback playback;
  final FakeOpener opener;
  final Directory media;

  final FakeApi api;
  final FakeAuthenticator auth;
  final MemoryLockStore lock;
  final CrashStore store;
  final Directory dir;
  final List<Override> overrides;
}

/// Everything a screen needs, with stand-ins. [flavor] picks `next` (the banner) or `prod`.
Rig rig({FakeApi? api, FakeAuthenticator? auth, MemoryLockStore? lock, KvStore? kv, Flavor flavor = Flavor.prod, FakePicker? picker, FakeRecorder? recorder, FakeSpeech? speech, FakePlayback? playback, FakeOpener? opener, String home = '/'}) {
  final fake = api ?? FakeApi();
  final authenticator = auth ?? FakeAuthenticator();
  final lockStore = lock ?? MemoryLockStore();
  final dir = Directory.systemTemp.createTempSync('zk-crash-');
  final media = tempMediaDir();
  final pick = picker ?? FakePicker();
  final recorderNow = recorder ?? FakeRecorder();
  final speechNow = speech ?? FakeSpeech();
  final play = playback ?? FakePlayback();
  final open = opener ?? FakeOpener();
  final store = CrashStore(dir);
  final rooms = FakeRooms();
  final keeper = FakeKeeper();
  final tone = FakeRingTone();
  return Rig(
    rooms: rooms,
    keeper: keeper,
    tone: tone,
    api: fake,
    auth: authenticator,
    lock: lockStore,
    store: store,
    dir: dir,
    picker: pick,
    recorder: recorderNow,
    speech: speechNow,
    playback: play,
    opener: open,
    media: media,
    overrides: <Override>[
      appConfigProvider.overrideWithValue(AppConfig.forFlavor(flavor)),
      homePathProvider.overrideWithValue(home),
      workspaceApiProvider.overrideWithValue(fake),
      crashStoreProvider.overrideWithValue(store),
      appInfoProvider.overrideWithValue(const AppInfo(version: '5.0.0', versionCode: 100, device: 'test', osVersion: 'test')),
      kvStoreProvider.overrideWithValue(kv ?? MemoryKvStore()),
      mediaDirProvider.overrideWithValue(media),
      mediaPickerProvider.overrideWithValue(pick),
      voiceRecorderProvider.overrideWithValue(recorderNow),
      audioPlaybackProvider.overrideWithValue(play),
      speechEngineProvider.overrideWithValue(speechNow),
      fileOpenerProvider.overrideWithValue(open),
      lockStoreProvider.overrideWithValue(lockStore),
      authenticatorProvider.overrideWithValue(authenticator),
      callMediaFactoryProvider.overrideWithValue(rooms.make),
      callKeeperProvider.overrideWithValue(keeper),
      ringToneProvider.overrideWithValue(tone),
    ],
  );
}

/// One opening of the live line in a test: what the app asked, and the site's side of it.
class FakeLine {
  FakeLine(this.path, this.query, this.headers, {this.refused = false});
  final String path;
  final Map<String, String> query;
  final Map<String, String> headers;
  final bool refused;
  final StreamController<List<int>> _out = StreamController<List<int>>();

  /// The app ended this line itself.
  bool cancelled = false;

  Stream<List<int>> get bytes => _out.stream;
  bool get open => !refused && !cancelled && !_out.isClosed;

  /// The site writes raw text (a frame ends with an empty line).
  void write(String text) {
    if (!_out.isClosed) _out.add(utf8.encode(text));
  }

  /// An event as the site's hub frames it: ids only.
  void event(Map<String, Object?> data, {String? id}) => write('${id == null ? '' : 'id: $id\n'}data: ${jsonEncode(data)}\n\n');
  void ring(String callId, {String? id}) => event(<String, Object?>{'kind': 'call.ring', 'callId': callId, 'userId': 'u2'}, id: id);
  void changed(String callId, {String? id}) => event(<String, Object?>{'kind': 'call.changed', 'callId': callId}, id: id);
  void ping() => write('event: ping\ndata: 1\n\n');
  void bye(String reason) => write('event: bye\ndata: {"reason":"$reason"}\n\n');

  /// The site (or the network) ends the line.
  void end() {
    if (!_out.isClosed) unawaited(_out.close());
  }

  void cancel() {
    cancelled = true;
    end();
  }
}

/// A Dio adapter that answers from a script and records what was asked.
class ScriptedAdapter implements HttpClientAdapter {
  ScriptedAdapter(this.respond);

  final FutureOr<ResponseBody> Function(RequestOptions options, String body) respond;
  final List<RequestOptions> requests = <RequestOptions>[];
  final List<String> bodies = <String>[];

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    requests.add(options);
    final body = options.data is String ? options.data as String : '';
    bodies.add(body);
    return respond(options, body);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody json(int status, String body, {Map<String, List<String>> headers = const <String, List<String>>{}}) =>
    ResponseBody.fromString(body, status, headers: <String, List<String>>{
      Headers.contentTypeHeader: <String>['application/json'],
      ...headers,
    });

/// Waits for the session to leave `starting` and for its first refresh to land.
Future<void> settle(ProviderContainer c) async {
  for (var i = 0; i < 20; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

String word(String key, [Map<String, Object?> vars = const <String, Object?>{}]) => tr(key, vars);
