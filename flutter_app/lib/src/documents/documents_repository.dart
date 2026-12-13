import '../chat/json.dart';
import '../net/api_result.dart';
import '../net/workspace_api.dart';
import 'documents_models.dart';

class DocumentsRepository {
  const DocumentsRepository(this.api);
  final WorkspaceApi api;

  /// The space the person is in (the site keeps it, `currentSpaceId`), with its name; null when there is none.
  Future<ApiResult<SpaceChoice?>> currentSpace() async {
    final r = await api.getJson('/api/workspaces');
    switch (r) {
      case Err(:final failure):
        return Err<SpaceChoice?>(failure);
      case Ok(:final value):
        final id = strOf(value, 'currentSpaceId');
        if (id == null) return const Ok<SpaceChoice?>(null);
        for (final org in listOfMaps(value, 'organizations')) {
          for (final w in listOfMaps(org, 'workspaces')) {
            if (strOr(w, 'id') == id) return Ok<SpaceChoice?>(SpaceChoice(id, strOr(w, 'name')));
          }
        }
        return Ok<SpaceChoice?>(SpaceChoice(id, ''));
    }
  }

  Future<ApiResult<DocList>> list(String spaceId) async {
    final r = await api.getJson('/api/documents', query: <String, String>{'spaceId': spaceId});
    return switch (r) { Ok(:final value) => Ok<DocList>(DocList(listOfMaps(value, 'documents').map(DocListItem.new).toList(growable: false), boolOf(value, 'canCreate'), spaceId)), Err(:final failure) => Err<DocList>(failure) };
  }

  Future<ApiResult<DocFull>> read(String id) async {
    final r = await api.getJson('/api/documents/$id');
    return switch (r) { Ok(:final value) => Ok<DocFull>(DocFull(mapOf(value, 'document') ?? const <String, dynamic>{})), Err(:final failure) => Err<DocFull>(failure) };
  }

  Future<ApiResult<DocFull>> create(String spaceId, String title) async {
    final r = await api.sendJson('POST', '/api/documents', body: <String, Object?>{'spaceId': spaceId, 'title': title.trim()});
    return switch (r) { Ok(:final value) => Ok<DocFull>(DocFull(mapOf(value, 'document') ?? const <String, dynamic>{})), Err(:final failure) => Err<DocFull>(failure) };
  }

  /// [version] is the one the person started from; the site answers 409 `docs.conflict` when the document moved on (nothing is overwritten).
  Future<ApiResult<DocFull>> save(String id, int version, String title, String content) async {
    final r = await api.sendJson('PATCH', '/api/documents/$id', body: <String, Object?>{'version': version, 'title': title.trim(), 'content': content});
    return switch (r) { Ok(:final value) => Ok<DocFull>(DocFull(mapOf(value, 'document') ?? const <String, dynamic>{})), Err(:final failure) => Err<DocFull>(failure) };
  }

  Future<ApiResult<DocFull>> share(String id, bool shared) async {
    final r = await api.sendJson('POST', '/api/documents/$id/share', body: <String, Object?>{'shared': shared});
    return switch (r) { Ok(:final value) => Ok<DocFull>(DocFull(mapOf(value, 'document') ?? const <String, dynamic>{})), Err(:final failure) => Err<DocFull>(failure) };
  }

  Future<ApiResult<void>> archive(String id) async {
    final r = await api.sendJson('DELETE', '/api/documents/$id');
    return switch (r) { Ok() => const Ok<void>(null), Err(:final failure) => Err<void>(failure) };
  }
}
