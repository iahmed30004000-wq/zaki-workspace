import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:cookie_jar/cookie_jar.dart';
import 'package:dio/dio.dart';
import 'package:dio_cookie_manager/dio_cookie_manager.dart';

import '../config/app_config.dart';
import '../i18n/i18n.dart';
import 'api_result.dart';
import 'models.dart';
import '../store/kv_store.dart';
import 'workspace_api.dart';

/// Files from this size go in pieces (the site's resumable door, `/api/uploads`); the piece size the site names when it opens one is used, this is only the fallback.
const int chunkedFrom = 1024 * 1024;
const int defaultPieceBytes = 1024 * 1024;

/// The target of the resumable door for a one-shot upload path, or null when the path has none.
String? chunkedTargetOf(String path) => switch (path) { '/api/chat/uploads' => 'chat', '/api/files' => 'library', _ => null };

/// The name of the site's session cookie (src/server/session.ts `COOKIE_NAME`).
const String sessionCookieName = 'zaki_session';

/// The headers every request carries — pure, so a test can pin them. `Origin`: the site's guard lets a write through only when it comes from the site
/// itself; the app says so, like the website's own pages do.
Map<String, String> appHeaders(AppConfig config, String userAgent) => <String, String>{
      'Origin': config.origin,
      'Accept-Language': 'ar',
      'Accept': 'application/json',
      'User-Agent': userAgent,
    };

String userAgentOf(String version, String os) => 'ZakiApp/$version (Flutter; $os)';

/// The real network: Dio with the cookie jar (encrypted on the phone in the app). Answers are read as text and decoded here, so what the app does
/// with a malformed answer is ours, not the library's.
class HttpWorkspaceApi implements WorkspaceApi {
  HttpWorkspaceApi({required this.config, required this.jar, required String userAgent, HttpClientAdapter? adapter, this.resume, this.pieceFrom = chunkedFrom})
      : _dio = Dio(BaseOptions(
          baseUrl: config.baseUrl,
          connectTimeout: const Duration(seconds: 15),
          receiveTimeout: const Duration(seconds: 30),
          sendTimeout: const Duration(seconds: 30),
          responseType: ResponseType.plain,
          validateStatus: (_) => true,
          headers: appHeaders(config, userAgent),
        )) {
    if (adapter != null) _dio.httpClientAdapter = adapter;
    _dio.interceptors.add(CookieManager(jar));
  }

  final AppConfig config;
  final CookieJar jar;
  final Dio _dio;

  /// Where an unfinished upload's id is kept (key: the file, its size and its time), so a closed app goes on from where the server holds it. Null = not kept.
  final KvStore? resume;

  /// Files from this size are sent in pieces ([uploadFile]); under it one request is cheaper.
  final int pieceFrom;

  Uri get _base => Uri.parse(config.baseUrl);

  /// Runs one request and turns every way it can fail into an [ApiFailure] with an Arabic sentence. Never throws.
  Future<ApiResult<Map<String, dynamic>>> _call(Future<Response<String>> Function() request) async {
    try {
      final res = await request();
      final status = res.statusCode ?? 0;
      if (status >= 400 || status == 0) return Err(failureOf(status, res.data));
      final raw = res.data;
      if (raw == null || raw.isEmpty) return const Ok(<String, dynamic>{});
      final decoded = jsonDecode(raw);
      return Ok(decoded is Map<String, dynamic> ? decoded : <String, dynamic>{});
    } on FormatException {
      return Err(ApiFailure(tr('appshell.net.unreadable'), key: 'PARSE'));
    } on DioException catch (e) {
      return Err(_connectionFailure(e));
    }
  }

  ApiFailure _connectionFailure(DioException e) {
    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
        return offlineFailure('appshell.net.slow');
      case DioExceptionType.connectionError:
        return offlineFailure('appshell.net.offline');
      default:
        return offlineFailure('appshell.net.no_server');
    }
  }

  Future<ApiResult<void>> _ok(Future<Response<String>> Function() request) async {
    final r = await _call(request);
    return switch (r) { Ok() => const Ok<void>(null), Err(:final failure) => Err<void>(failure) };
  }

  @override
  Future<ApiResult<LoginResult>> login(String identifier, String password) async {
    final r = await _call(() => _dio.post<String>('/api/auth/login', data: jsonEncode({'identifier': identifier.trim(), 'password': password}), options: _json));
    return switch (r) { Ok(:final value) => Ok(LoginResult.fromJson(value)), Err(:final failure) => Err(failure) };
  }

  @override
  Future<ApiResult<Me>> me() async {
    final r = await _call(() => _dio.get<String>('/api/me'));
    return switch (r) {
      Ok(:final value) => Ok(Me.fromJson((value['user'] is Map<String, dynamic>) ? value['user'] as Map<String, dynamic> : <String, dynamic>{})),
      Err(:final failure) => Err(failure),
    };
  }

  @override
  Future<ApiResult<void>> changePassword(String currentPassword, String newPassword) =>
      _ok(() => _dio.post<String>('/api/me/password', data: jsonEncode({'currentPassword': currentPassword, 'newPassword': newPassword}), options: _json));

  @override
  Future<ApiResult<void>> acceptNotice() => _ok(() => _dio.post<String>('/api/me/transparency', data: jsonEncode({'accept': true}), options: _json));

  @override
  Future<ApiResult<void>> logout() => _ok(() => _dio.post<String>('/api/auth/logout', data: jsonEncode(<String, String>{}), options: _json));

  @override
  Future<ApiResult<void>> sendClientErrors(List<Map<String, Object?>> reports) =>
      _ok(() => _dio.post<String>('/api/client-errors', data: jsonEncode({'reports': reports}), options: _json));

  @override
  Future<ApiResult<Map<String, dynamic>>> getJson(String path, {Map<String, String>? query}) =>
      _call(() => _dio.get<String>(path, queryParameters: query, options: Options(headers: _noCache)));

  @override
  Future<ApiResult<Map<String, dynamic>>> sendJson(String method, String path, {Object? body, Map<String, String>? query}) => _call(() => _dio.request<String>(
        path,
        data: body == null ? null : jsonEncode(body),
        queryParameters: query,
        options: Options(method: method.toUpperCase(), contentType: Headers.jsonContentType),
      ));

  @override
  Future<ApiResult<Map<String, dynamic>>> uploadFile(String path, {required String filePath, required String fileName, Map<String, String> fields = const <String, String>{}, void Function(double progress)? onProgress}) async {
    final target = chunkedTargetOf(path);
    if (target != null) {
      try {
        final size = await File(filePath).length();
        if (size >= pieceFrom) return await _uploadInPieces(target, filePath, fileName, fields, size, onProgress);
      } on FileSystemException {
        return Err<Map<String, dynamic>>(ApiFailure(tr('appshell.net.unreadable'), status: 404, key: 'LOCAL_FILE'));
      }
    }
    final FormData form;
    try {
      form = FormData.fromMap(<String, Object>{...fields, 'file': await MultipartFile.fromFile(filePath, filename: fileName)});
    } on FileSystemException {
      // the file is gone from the phone (cleaned cache, removed card): retrying cannot bring it back
      return Err<Map<String, dynamic>>(ApiFailure(tr('appshell.net.unreadable'), status: 404, key: 'LOCAL_FILE'));
    }
    return _call(() => _dio.post<String>(
          path,
          data: form,
          // a big video on a slow line takes minutes: the wait is for the line, not for the server
          options: Options(sendTimeout: const Duration(minutes: 30), receiveTimeout: const Duration(minutes: 2)),
          onSendProgress: onProgress == null ? null : (sent, total) => onProgress(total <= 0 ? 0 : sent / total),
        ));
  }

  /// A big file in pieces: open (or find the one the phone already opened for this very file), send each piece from where the server holds it, finish.
  /// A piece that fails is asked about once (`GET`) and sent again from the server's own count; a line that stays down leaves the id kept, so the
  /// next try — even after the app was closed — sends only what is missing. The answer is the one-shot door's own.
  Future<ApiResult<Map<String, dynamic>>> _uploadInPieces(String target, String filePath, String fileName, Map<String, String> fields, int size, void Function(double progress)? onProgress) async {
    final file = File(filePath);
    final String memo;
    try {
      memo = 'upload.$target.${(await file.lastModified()).millisecondsSinceEpoch}.$size.${Uri.encodeComponent(filePath)}';
    } on FileSystemException {
      return Err<Map<String, dynamic>>(ApiFailure(tr('appshell.net.unreadable'), status: 404, key: 'LOCAL_FILE'));
    }
    String? id;
    var piece = defaultPieceBytes;
    var held = 0;
    final kept = await resume?.read(memo);
    if (kept is Map && kept['id'] is String) {
      final st = await _call(() => _dio.get<String>('/api/uploads/${kept['id']}', options: Options(headers: _noCache)));
      if (st case Ok(:final value)) {
        id = kept['id'] as String;
        held = (value['received'] as num?)?.toInt() ?? 0;
        piece = (kept['piece'] as num?)?.toInt() ?? piece;
      } else if (st case Err(:final failure) when failure.offline) {
        return st;
      } else {
        await resume?.remove(memo); // the server forgot it (swept, finished): open a new one
      }
    }
    if (id == null) {
      final opened = await _call(() => _dio.post<String>('/api/uploads',
          data: jsonEncode(<String, Object>{'target': target, 'name': fileName, 'size': size, if (fields.isNotEmpty) 'fields': fields}), options: _json));
      if (opened case Err(:final failure)) return Err(failure);
      final v = (opened as Ok<Map<String, dynamic>>).value;
      id = v['id'] as String?;
      if (id == null) return Err(ApiFailure(tr('appshell.net.unreadable'), key: 'PARSE'));
      piece = (v['pieceBytes'] as num?)?.toInt() ?? piece;
      held = 0;
      await resume?.write(memo, <String, Object>{'id': id, 'piece': piece});
    }
    onProgress?.call(size == 0 ? 0 : held / size);
    final raf = await file.open();
    try {
      var stalls = 0;
      while (held < size) {
        final len = size - held < piece ? size - held : piece;
        await raf.setPosition(held);
        final bytes = await raf.read(len);
        if (bytes.length != len) return Err(ApiFailure(tr('appshell.net.unreadable'), status: 404, key: 'LOCAL_FILE'));
        final sent = await _call(() => _dio.put<String>('/api/uploads/$id',
            data: bytes, options: Options(contentType: 'application/octet-stream', headers: <String, String>{'X-Upload-Offset': '$held'}, sendTimeout: const Duration(minutes: 5))));
        if (sent case Ok(:final value)) {
          held = (value['received'] as num?)?.toInt() ?? held + len;
          stalls = 0;
          onProgress?.call(held / size);
          continue;
        }
        final failure = (sent as Err<Map<String, dynamic>>).failure;
        if (failure.status == 404) {
          await resume?.remove(memo);
          return sent;
        }
        // ask where the server stands; a line that is down answers nothing and the id stays kept for the next try
        final st = await _call(() => _dio.get<String>('/api/uploads/$id', options: Options(headers: _noCache)));
        if (st case Ok(:final value)) {
          final now = (value['received'] as num?)?.toInt() ?? held;
          stalls = now > held ? 0 : stalls + 1;
          held = now;
          if (stalls >= 3) return sent;
        } else {
          return sent;
        }
      }
    } on FileSystemException {
      return Err(ApiFailure(tr('appshell.net.unreadable'), status: 404, key: 'LOCAL_FILE'));
    } finally {
      await raf.close();
    }
    final done = await _call(() => _dio.post<String>('/api/uploads/$id/finish', data: jsonEncode(<String, String>{}), options: Options(contentType: Headers.jsonContentType, receiveTimeout: const Duration(minutes: 2))));
    // a refusal the person must read (too big, not allowed) ends this upload for good; a broken line keeps it
    final refused = done is Err<Map<String, dynamic>> && !done.failure.offline && done.failure.status != null && done.failure.status! < 500 && done.failure.status != 409;
    if (done is Ok || refused) await resume?.remove(memo);
    return done;
  }

  @override
  Future<Uint8List?> getBytes(String path) async {
    try {
      final res = await _dio.get<List<int>>(path, options: Options(responseType: ResponseType.bytes));
      final status = res.statusCode ?? 0;
      final data = res.data;
      if (status >= 400 || status == 0 || data == null) return null;
      return Uint8List.fromList(data);
    } on DioException {
      return null;
    }
  }

  @override
  Future<ApiFailure?> downloadFile(String path, String savePath, {void Function(double progress)? onProgress}) async {
    final part = File('$savePath.part');
    void drop() {
      try {
        if (part.existsSync()) part.deleteSync();
      } on FileSystemException {
        // gone already
      }
    }

    try {
      final res = await _dio.download(
        path,
        part.path,
        onReceiveProgress: onProgress == null ? null : (got, total) => onProgress(total <= 0 ? 0 : got / total),
        options: Options(receiveTimeout: const Duration(minutes: 10)),
      );
      final status = res.statusCode ?? 0;
      if (status >= 400 || status == 0) {
        // a refusal's body is the site's small JSON error, written where the file would have gone: read for its key, then thrown away
        String? text;
        try {
          if (part.existsSync() && part.lengthSync() <= _refusalBytes) text = part.readAsStringSync();
        } on Object {
          text = null;
        }
        drop();
        return failureOf(status, text);
      }
      part.renameSync(savePath);
      return null;
    } on DioException catch (e) {
      drop();
      return _connectionFailure(e);
    } on FileSystemException {
      drop();
      return diskFailure;
    }
  }

  /// The most of a refusal's body that is read for its key: the site's JSON error is a few hundred bytes.
  static const int _refusalBytes = 16 * 1024;

  @override
  Future<ApiResult<LiveStream>> openStream(String path, {Map<String, String>? query, Map<String, String>? headers}) async {
    final cancel = CancelToken();
    void close() {
      if (!cancel.isCancelled) cancel.cancel();
    }

    try {
      // no read timeout on the open line: the site pings every 25 s and the line itself notices a minute of silence (lib/src/live/live_line.dart)
      final res = await _dio.get<ResponseBody>(
        path,
        queryParameters: query,
        cancelToken: cancel,
        options: Options(responseType: ResponseType.stream, headers: <String, String>{..._noCache, 'Accept': 'text/event-stream', ...?headers}),
      );
      final status = res.statusCode ?? 0;
      final body = res.data;
      if (body == null) return Err(offlineFailure('appshell.net.no_server'));
      if (status != 200) {
        // a refusal's body is the site's small JSON error: read it for its key, then let the line go
        String? text;
        try {
          text = await utf8.decodeStream(body.stream).timeout(const Duration(seconds: 5));
        } on Object {
          text = null;
        }
        close();
        return Err(failureOf(status, text));
      }
      return Ok(LiveStream(body.stream, close));
    } on DioException catch (e) {
      return Err(_connectionFailure(e));
    }
  }

  @override
  Future<bool> hasSession() async => (await jar.loadForRequest(_base)).any((c) => c.name == sessionCookieName && c.value.isNotEmpty);

  @override
  Future<void> clearSession() => jar.deleteAll();

  static const Map<String, String> _noCache = <String, String>{'Cache-Control': 'no-cache'};
  static final Options _json = Options(contentType: Headers.jsonContentType);
}
