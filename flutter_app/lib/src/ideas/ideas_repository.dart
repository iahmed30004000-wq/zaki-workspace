import '../chat/json.dart';
import '../net/api_result.dart';
import '../net/workspace_api.dart';
import 'ideas_models.dart';

class IdeasRepository {
  const IdeasRepository(this.api);
  final WorkspaceApi api;

  ApiResult<void> _void(ApiResult<Map<String, dynamic>> r) => switch (r) { Ok() => const Ok<void>(null), Err(:final failure) => Err<void>(failure) };

  Future<ApiResult<List<Idea>>> list({bool mine = false}) async {
    final r = await api.getJson('/api/ideas', query: <String, String>{if (mine) 'mine': 'true'});
    return switch (r) { Ok(:final value) => Ok<List<Idea>>(listOfMaps(value, 'ideas').map(Idea.new).toList(growable: false)), Err(:final failure) => Err<List<Idea>>(failure) };
  }

  Future<ApiResult<void>> create(String title, String? description) async =>
      _void(await api.sendJson('POST', '/api/ideas', body: <String, Object?>{'title': title.trim(), if (description != null && description.trim().isNotEmpty) 'description': description.trim()}));

  /// Toggles the person's vote; the answer says where it ended up.
  Future<ApiResult<bool>> vote(String id) async {
    final r = await api.sendJson('POST', '/api/ideas/$id/vote');
    return switch (r) { Ok(:final value) => Ok<bool>(boolOf(value, 'voted')), Err(:final failure) => Err<bool>(failure) };
  }

  Future<ApiResult<void>> setStatus(String id, String status) async => _void(await api.sendJson('PATCH', '/api/ideas/$id', body: <String, Object?>{'status': status}));

  Future<ApiResult<void>> share(String id, bool shared) async => _void(await api.sendJson('POST', '/api/ideas/$id/share', body: <String, Object?>{'shared': shared}));

  Future<ApiResult<void>> delete(String id) async => _void(await api.sendJson('DELETE', '/api/ideas/$id'));
}
