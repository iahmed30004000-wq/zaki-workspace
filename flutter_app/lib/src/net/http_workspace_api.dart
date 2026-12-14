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
import 'workspace_api.dart';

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
  HttpWorkspaceApi({required this.config, required this.jar, required String userAgent, HttpClientAdapter? adapter})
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
