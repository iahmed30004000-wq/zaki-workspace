import '../chat/json.dart';
import '../net/api_result.dart';
import '../net/workspace_api.dart';
import 'knowledge_models.dart';

class KnowledgeRepository {
  const KnowledgeRepository(this.api);
  final WorkspaceApi api;

  Future<ApiResult<SheetList>> list({String? q}) async {
    final r = await api.getJson('/api/knowledge', query: <String, String>{if (q != null && q.trim().isNotEmpty) 'q': q.trim()});
    return switch (r) { Ok(:final value) => Ok<SheetList>(SheetList(value)), Err(:final failure) => Err<SheetList>(failure) };
  }

  Future<ApiResult<Sheet>> sheet(String id) async {
    final r = await api.getJson('/api/knowledge/$id');
    return switch (r) { Ok(:final value) => Ok<Sheet>(Sheet(mapOf(value, 'sheet') ?? const <String, dynamic>{})), Err(:final failure) => Err<Sheet>(failure) };
  }
}
