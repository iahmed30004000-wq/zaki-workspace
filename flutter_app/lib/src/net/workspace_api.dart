import 'dart:typed_data';

import 'api_result.dart';
import 'models.dart';

/// The calls the app makes to the site. An interface, so a test (or a screen preview) can stand in for the network.
/// Every call returns an [ApiResult]; none throws.
abstract class WorkspaceApi {
  Future<ApiResult<LoginResult>> login(String identifier, String password);
  Future<ApiResult<Me>> me();
  Future<ApiResult<void>> changePassword(String currentPassword, String newPassword);
  Future<ApiResult<void>> acceptNotice();
  Future<ApiResult<void>> logout();

  /// `POST /api/client-errors`: up to 20 reports at once (the server's own cap). An answer of ok means the server took them all.
  Future<ApiResult<void>> sendClientErrors(List<Map<String, Object?>> reports);

  /// Any `GET` of the site's JSON API (`/api/...`): the answer's object, or the failure. The features (chat, work, files...) are built on these two calls,
  /// so a screen's data layer is plain Dart that a test feeds with canned answers.
  Future<ApiResult<Map<String, dynamic>>> getJson(String path, {Map<String, String>? query});

  /// A write (`POST` / `PUT` / `PATCH` / `DELETE`) with a JSON body. [path] starts with `/api/`.
  Future<ApiResult<Map<String, dynamic>>> sendJson(String method, String path, {Object? body, Map<String, String>? query});

  /// A multipart upload of one file from the phone's disk (`POST`, field `file` plus the text [fields]): the answer's object, or the failure. [onProgress] gets
  /// the share sent so far (0..1). The file is streamed from the disk, never read whole into memory.
  Future<ApiResult<Map<String, dynamic>>> uploadFile(String path, {required String filePath, required String fileName, Map<String, String> fields = const <String, String>{}, void Function(double progress)? onProgress});

  /// The bytes of a picture or file the site serves behind the session (an avatar, an attachment): [path] starts with `/`. Null when it cannot be had.
  Future<Uint8List?> getBytes(String path);

  /// Streams the answer of a `GET` to [savePath] (a big video never sits whole in memory). Null when the whole file was saved; otherwise WHY it was
  /// not — the server's refusal with its status and key, or the lost connection — so a screen can say it (the voice message that will not come). A
  /// partial file is never left behind.
  Future<ApiFailure?> downloadFile(String path, String savePath, {void Function(double progress)? onProgress});

  /// A `GET` the site keeps open and writes to as things happen (the live line, `/api/rt`): its bytes as they come. Ok once the answer's head says 200;
  /// otherwise the failure (a 401 is a person signed out). [headers] are added to the app's own (`Last-Event-ID`). [LiveStream.close] ends it from
  /// this side; the server ending it, or the line breaking, ends [LiveStream.bytes].
  Future<ApiResult<LiveStream>> openStream(String path, {Map<String, String>? query, Map<String, String>? headers});

  /// Is there a session cookie on this phone (it may still be refused by the server: that is learned by `me`).
  Future<bool> hasSession();

  /// Forgets every cookie: the person is signed out on this phone.
  Future<void> clearSession();
}

/// An answer that stays open: its bytes as they come, and the way to end it from this side.
class LiveStream {
  LiveStream(this.bytes, this.close);
  final Stream<List<int>> bytes;
  final void Function() close;
}
