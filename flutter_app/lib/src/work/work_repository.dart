import '../chat/json.dart';
import '../net/api_result.dart';
import '../net/workspace_api.dart';
import 'work_models.dart';

/// The calls of «اليوم», «مهامي» and one task, typed. Plain Dart over [WorkspaceApi]: a test feeds it canned answers; nothing here throws.
class WorkRepository {
  const WorkRepository(this.api);
  final WorkspaceApi api;

  ApiResult<T> _map<T>(ApiResult<Map<String, dynamic>> r, T Function(Map<String, dynamic>) build) =>
      switch (r) { Ok(:final value) => Ok<T>(build(value)), Err(:final failure) => Err<T>(failure) };

  ApiResult<void> _void(ApiResult<Map<String, dynamic>> r) => switch (r) { Ok() => const Ok<void>(null), Err(:final failure) => Err<void>(failure) };

  Future<ApiResult<TodayAnswer>> today() async => _map(await api.getJson('/api/today'), TodayAnswer.new);

  /// One of the six tabs (`today`, `overdue`, `upcoming`, `mine`, `created`, `completed`) with the count of every tab.
  Future<ApiResult<MyWorkAnswer>> myWork(String tab) async => _map(await api.getJson('/api/my-work', query: <String, String>{'tab': tab}), MyWorkAnswer.new);

  /// `GET /api/instant`: whether «مهمة فورية» is offered, to whom it can go, and the day the box starts with.
  Future<ApiResult<InstantInfo>> instant() async => _map(await api.getJson('/api/instant'), InstantInfo.new);

  /// `POST /api/instant/task`: a task made in one go in the space the person is in. [dueDate] is the day and hour as picked (`YYYY-MM-DDTHH:mm`, read on the
  /// COMPANY's clock by the site), or null for none. Answers whether a person of a higher rank was only ASKED (`requested`).
  Future<ApiResult<bool>> instantTask({required String title, required List<String> assigneeIds, required String priority, String? dueDate, String? description}) async {
    final r = await api.sendJson('POST', '/api/instant/task', body: <String, Object?>{
      'title': title.trim(),
      'description': description == null || description.trim().isEmpty ? null : description.trim(),
      'assigneeIds': assigneeIds,
      'priority': priority,
      'dueDate': dueDate,
    });
    return switch (r) {
      Ok(:final value) => Ok<bool>(boolOf(mapOf(value, 'task') ?? const <String, dynamic>{}, 'requested')),
      Err(:final failure) => Err<bool>(failure),
    };
  }

  Future<ApiResult<TaskSheet>> sheet(String id) async => _map(await api.getJson('/api/tasks/$id/sheet'), TaskSheet.new);

  /// Close or reopen a task through the site's own route (the board's «done» column is the site's business).
  Future<ApiResult<void>> complete(String id, bool done) async => _void(await api.sendJson('POST', '/api/tasks/$id/complete', body: <String, Object?>{'complete': done}));

  Future<ApiResult<void>> move(String id, String columnId) async => _void(await api.sendJson('POST', '/api/tasks/$id/move', body: <String, Object?>{'columnId': columnId}));

  /// `PATCH /api/tasks/[id]`: only the fields sent change (a due day is `YYYY-MM-DD` or null to clear it). The answer says whether an assign request was made instead of an assignment.
  Future<ApiResult<bool>> patch(String id, Map<String, Object?> fields) async {
    final r = await api.sendJson('PATCH', '/api/tasks/$id', body: fields);
    return switch (r) {
      Ok(:final value) => Ok<bool>(_askedInstead(value)),
      Err(:final failure) => Err<bool>(failure),
    };
  }

  /// «ثبّت»: the owner and a space's admin only (the site answers 403 to anybody else, and its sentence is shown).
  Future<ApiResult<void>> pin(String id, bool pinned) async => _void(await api.sendJson('POST', '/api/tasks/$id/pin', body: <String, Object?>{'pinned': pinned}));

  /// A new task on a board; the answer is the task's id.
  Future<ApiResult<String>> create({required String workspaceId, required String projectId, required String boardId, required String title, String? assigneeId, String? dueDate}) async {
    final r = await api.sendJson('POST', '/api/tasks', body: <String, Object?>{'workspaceId': workspaceId, 'projectId': projectId, 'boardId': boardId, 'title': title.trim(), 'assigneeId': ?assigneeId, 'dueDate': ?dueDate});
    return switch (r) { Ok(:final value) => Ok<String>(strOr(mapOf(value, 'task') ?? const <String, dynamic>{}, 'id')), Err(:final failure) => Err<String>(failure) };
  }

  Future<ApiResult<void>> addStep(String id, String title) async => _void(await api.sendJson('POST', '/api/tasks/$id/steps', body: <String, Object?>{'title': title.trim()}));

  Future<ApiResult<void>> tickStep(String id, String stepId, bool done) async => _void(await api.sendJson('PATCH', '/api/tasks/$id/steps/$stepId', body: <String, Object?>{'done': done}));

  Future<ApiResult<void>> deleteStep(String id, String stepId) async => _void(await api.sendJson('DELETE', '/api/tasks/$id/steps/$stepId'));

  Future<ApiResult<void>> comment(String id, String body) async => _void(await api.sendJson('POST', '/api/tasks/$id/comments', body: <String, Object?>{'body': body.trim()}));

  Future<ApiResult<void>> deleteComment(String id, String commentId) async => _void(await api.sendJson('DELETE', '/api/tasks/$id/comments/$commentId'));

  /// The addressee (or the owner) takes a task that was only asked of them.
  Future<ApiResult<void>> acceptRequest(String id, String requestId) async => _void(await api.sendJson('POST', '/api/tasks/$id/request/accept', body: <String, Object?>{'requestId': requestId}));

  /// …or gives it back, saying why (the reason goes to the asker).
  Future<ApiResult<void>> returnRequest(String id, String requestId, String reason) async =>
      _void(await api.sendJson('POST', '/api/tasks/$id/request/return', body: <String, Object?>{'reason': reason.trim(), 'requestId': requestId}));

  /// My reminders that are still alive (a dismissed one is not shown).
  Future<ApiResult<List<Reminder>>> reminders() async =>
      _map(await api.getJson('/api/reminders'), (json) => listOfMaps(json, 'reminders').map(Reminder.new).where((r) => r.status != 'DISMISSED').toList(growable: false));

  /// A reminder for me: [dueAt] is a full instant (the person's chosen moment, ISO); the site refuses one in the past.
  Future<ApiResult<void>> addReminder({required String title, required String dueAt, String? taskId, String? messageId}) async =>
      _void(await api.sendJson('POST', '/api/reminders', body: <String, Object?>{'title': title.length > 200 ? title.substring(0, 200) : title, 'dueAt': dueAt, 'taskId': ?taskId, 'messageId': ?messageId}));

  Future<ApiResult<void>> dismissReminder(String id) async => _void(await api.sendJson('DELETE', '/api/reminders/$id'));

  /// Did the write turn into a request to somebody of a higher rank (no assignment yet)?
  bool _askedInstead(Map<String, dynamic> answer) {
    final task = mapOf(answer, 'task') ?? const <String, dynamic>{};
    return mapOf(task, 'assignRequest') != null || listOfMaps(task, 'coRequests').isNotEmpty;
  }
}
