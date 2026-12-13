import '../chat/json.dart';
import '../net/api_result.dart';
import '../net/workspace_api.dart';
import 'projects_models.dart';

/// The calls of the projects, boards and goals, typed. Plain Dart over [WorkspaceApi]: a test feeds it canned answers; nothing here throws.
class ProjectsRepository {
  const ProjectsRepository(this.api);
  final WorkspaceApi api;

  ApiResult<T> _map<T>(ApiResult<Map<String, dynamic>> r, T Function(Map<String, dynamic>) build) =>
      switch (r) { Ok(:final value) => Ok<T>(build(value)), Err(:final failure) => Err<T>(failure) };

  ApiResult<void> _void(ApiResult<Map<String, dynamic>> r) => switch (r) { Ok() => const Ok<void>(null), Err(:final failure) => Err<void>(failure) };

  Future<ApiResult<ProjectsAnswer>> projects() async => _map(await api.getJson('/api/work/projects'), ProjectsAnswer.new);

  Future<ApiResult<ProjectAnswer>> project(String id) async => _map(await api.getJson('/api/work/projects/$id'), ProjectAnswer.new);

  Future<ApiResult<BoardAnswer>> board(String id) async => _map(await api.getJson('/api/work/boards/$id'), BoardAnswer.new);

  Future<ApiResult<TimelineAnswer>> timeline(String projectId) async => _map(await api.getJson('/api/projects/$projectId/timeline'), TimelineAnswer.new);

  Future<ApiResult<List<Milestone>>> milestones(String projectId) async =>
      _map(await api.getJson('/api/projects/$projectId/milestones'), (json) => listOfMaps(json, 'milestones').map(Milestone.new).toList(growable: false));

  Future<ApiResult<GoalsAnswer>> goals() async => _map(await api.getJson('/api/goals'), GoalsAnswer.new);

  /// A new project in a space; the answer is its id.
  Future<ApiResult<String>> createProject(String workspaceId, String name) async {
    final r = await api.sendJson('POST', '/api/projects', body: <String, Object?>{'workspaceId': workspaceId, 'name': name.trim()});
    return switch (r) { Ok(:final value) => Ok<String>(strOr(mapOf(value, 'project') ?? const <String, dynamic>{}, 'id')), Err(:final failure) => Err<String>(failure) };
  }

  Future<ApiResult<String>> createBoard(String projectId, String name) async {
    final r = await api.sendJson('POST', '/api/boards', body: <String, Object?>{'projectId': projectId, 'name': name.trim()});
    return switch (r) { Ok(:final value) => Ok<String>(strOr(mapOf(value, 'board') ?? const <String, dynamic>{}, 'id')), Err(:final failure) => Err<String>(failure) };
  }

  Future<ApiResult<void>> createColumn(String boardId, String name) async => _void(await api.sendJson('POST', '/api/boards/$boardId/columns', body: <String, Object?>{'name': name.trim()}));

  /// A card added in one column of the board (the board's own «+»).
  Future<ApiResult<void>> createCard({required String workspaceId, required String projectId, required String boardId, required String columnId, required String title}) async =>
      _void(await api.sendJson('POST', '/api/tasks', body: <String, Object?>{'workspaceId': workspaceId, 'projectId': projectId, 'boardId': boardId, 'columnId': columnId, 'title': title.trim()}));

  /// A drag: the card goes into [columnId] at [index] among that column's other cards (none: the end).
  Future<ApiResult<void>> move(String taskId, String columnId, int? index) async =>
      _void(await api.sendJson('POST', '/api/tasks/$taskId/move', body: <String, Object?>{'columnId': columnId, 'index': ?index}));

  Future<ApiResult<void>> createMilestone(String projectId, String name, String? targetDate) async =>
      _void(await api.sendJson('POST', '/api/projects/$projectId/milestones', body: <String, Object?>{'name': name.trim(), 'targetDate': ?targetDate}));

  Future<ApiResult<void>> setMilestoneStatus(String id, bool done) async =>
      _void(await api.sendJson('PATCH', '/api/milestones/$id', body: <String, Object?>{'status': done ? 'COMPLETED' : 'OPEN'}));

  Future<ApiResult<void>> setGoalProgress(String id, int progress) async => _void(await api.sendJson('PATCH', '/api/goals/$id', body: <String, Object?>{'progress': progress.clamp(0, 100)}));
}
