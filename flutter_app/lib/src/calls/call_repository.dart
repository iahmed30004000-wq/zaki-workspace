import '../i18n/i18n.dart';
import '../net/api_result.dart';
import '../net/workspace_api.dart';
import 'call_models.dart';

/// The call's doors on the site, typed: the same routes the website and the Kotlin app call (no door exists for the phone alone). Plain Dart over
/// [WorkspaceApi]: a test feeds it canned answers; nothing here throws.
class CallRepository {
  const CallRepository(this.api);
  final WorkspaceApi api;

  ApiResult<T> _map<T>(ApiResult<Map<String, dynamic>> r, T Function(Map<String, dynamic>) build) =>
      switch (r) { Ok(:final value) => Ok<T>(build(value)), Err(:final failure) => Err<T>(failure) };

  /// `POST /api/chat/conversations/[id]/call`: this conversation's call, started now or the one already going on. Its id. As the site's call button and
  /// the Kotlin app: a private chat always rings; a group or a topic rings everybody only when asked ([ring]), else its people see the call in it.
  Future<ApiResult<String>> start(String conversationId, {required bool video, required bool ring}) async {
    final r = await api.sendJson('POST', '/api/chat/conversations/$conversationId/call', body: <String, Object?>{'video': video, 'ring': ring});
    return switch (r) {
      Ok(:final value) => value['id'] is String && (value['id'] as String).isNotEmpty ? Ok<String>(value['id'] as String) : Err<String>(ApiFailure(tr('appshell.net.unreadable'), key: 'PARSE')),
      Err(:final failure) => Err<String>(failure),
    };
  }

  Future<ApiResult<CallDetail>> detail(String callId) async => _map(await api.getJson('/api/calls/$callId'), CallDetail.new);

  /// A pass that does not stamp «joined» yet (`prefetch`): «/joined» is said once the room is really entered, so a missed call stays missed.
  Future<ApiResult<CallPass>> pass(String callId) async => _map(await api.sendJson('POST', '/api/calls/$callId/token', body: <String, Object?>{'prefetch': true}), CallPass.new);

  Future<ApiResult<void>> joined(String callId) async => _done(await api.sendJson('POST', '/api/calls/$callId/joined'));

  /// Out of the room: a private call ends for both, a group's when the room empties.
  Future<ApiResult<void>> leave(String callId) async => _done(await api.sendJson('POST', '/api/calls/$callId/leave'));

  /// «رفض» on a ringing call: the caller stops ringing at once.
  /// This device is RINGING for the call: the caller's «عم يتصل…» becomes «عم يرن…». Best effort, said once per ring.
  Future<ApiResult<void>> ringing(String callId) async => _done(await api.sendJson('POST', '/api/calls/$callId/ringing'));

  Future<ApiResult<void>> decline(String callId) async => _done(await api.sendJson('POST', '/api/calls/$callId/decline'));

  /// «إنهاء للكل»: the host ends it for everybody.
  Future<ApiResult<void>> end(String callId) async => _done(await api.sendJson('POST', '/api/calls/$callId/end'));

  /// `GET /api/calls/[id]/minutes`: the text record's mark and the minutes, in one answer. The written lines themselves never come from here.
  Future<ApiResult<({CallRecording? recording, CallMinutes minutes})>> minutes(String callId) async {
    final r = await api.getJson('/api/calls/$callId/minutes');
    return switch (r) {
      Ok(:final value) => Ok((recording: CallRecording.of(value), minutes: CallMinutes.of(value))),
      Err(:final failure) => Err(failure),
    };
  }

  /// `POST /api/calls/[id]/minutes`: the OWNER turns the text record on or off, or sets the days the lines are kept. The new mark.
  Future<ApiResult<CallRecording>> setRecording(String callId, {bool? on, int? days}) async {
    final r = await api.sendJson('POST', '/api/calls/$callId/minutes', body: <String, Object?>{'on': ?on, 'retentionDays': ?days});
    return switch (r) {
      Ok(:final value) => switch (CallRecording.of(<String, dynamic>{'recording': value})) {
          final CallRecording rec => Ok(rec),
          null => Err(ApiFailure(tr('appshell.net.unreadable'), key: 'PARSE')),
        },
      Err(:final failure) => Err(failure),
    };
  }

  ApiResult<void> _done(ApiResult<Map<String, dynamic>> r) => switch (r) { Ok() => const Ok<void>(null), Err(:final failure) => Err<void>(failure) };
}
