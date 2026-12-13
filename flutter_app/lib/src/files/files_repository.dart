import '../net/api_result.dart';
import '../net/workspace_api.dart';
import 'files_models.dart';

/// The calls of the library, typed. Plain Dart over [WorkspaceApi]: a test feeds it canned answers; nothing here throws.
class FilesRepository {
  const FilesRepository(this.api);
  final WorkspaceApi api;

  Future<ApiResult<FilesAnswer>> list() async {
    final r = await api.getJson('/api/files');
    return switch (r) { Ok(:final value) => Ok<FilesAnswer>(FilesAnswer(value)), Err(:final failure) => Err<FilesAnswer>(failure) };
  }

  Future<ApiResult<FileMeta>> meta(String id) async {
    final r = await api.getJson('/api/files/$id');
    return switch (r) { Ok(:final value) => Ok<FileMeta>(FileMeta(value)), Err(:final failure) => Err<FileMeta>(failure) };
  }

  /// One multipart upload into the library of the space the person is in (`POST /api/files`); the server sniffs the bytes and ignores the claimed type.
  Future<ApiResult<void>> upload({required String filePath, required String fileName, void Function(double progress)? onProgress}) async {
    final r = await api.uploadFile('/api/files', filePath: filePath, fileName: fileName, onProgress: onProgress);
    return switch (r) { Ok() => const Ok<void>(null), Err(:final failure) => Err<void>(failure) };
  }

  /// Deletes one version (the site checks that the person may).
  Future<ApiResult<void>> delete(String id) async {
    final r = await api.sendJson('DELETE', '/api/files/$id');
    return switch (r) { Ok() => const Ok<void>(null), Err(:final failure) => Err<void>(failure) };
  }
}
