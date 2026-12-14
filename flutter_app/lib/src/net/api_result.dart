import 'dart:convert';

import '../i18n/i18n.dart';

/// A failure the screens show as it is: an Arabic sentence, the server's key, the status, and whether it was the network.
class ApiFailure {
  const ApiFailure(this.message, {this.key, this.status, this.offline = false, this.detail});

  final String message;
  final String? key;
  final int? status;
  final bool offline;

  /// The precise key of a refused field (`details[0].message` of a validation error).
  final String? detail;

  /// The session is gone (expired, signed out everywhere, the person suspended): back to the sign-in screen.
  bool get signedOut => status == 401;

  /// A temporary password or the transparency notice is owed first.
  bool get onboardingOwed => key == 'auth.onboarding_required';
}

sealed class ApiResult<T> {
  const ApiResult();
}

class Ok<T> extends ApiResult<T> {
  const Ok(this.value);
  final T value;
}

class Err<T> extends ApiResult<T> {
  const Err(this.failure);
  final ApiFailure failure;
}

/// The sentence of a status when the answer carried no key the app knows. Pure.
String statusSentence(int status) {
  switch (status) {
    case 400:
    case 422:
      return tr('validation.failed');
    case 401:
      return tr('auth.required');
    case 403:
      return tr('forbidden');
    case 404:
      return tr('appshell.net.not_found');
    case 409:
      return tr('appshell.net.conflict');
    case 429:
      return tr('auth.too_many_attempts');
  }
  if (status >= 500 && status <= 599) return tr('appshell.net.server_error');
  return tr('appshell.net.status', {'status': status});
}

/// The failure of an HTTP answer: the precise key wins over the kind, the status is the last resort. The site's error body is
/// `{ error, message?, details? }` (src/server/api.ts); `message` is the precise key. Pure.
ApiFailure failureOf(int status, String? rawBody) {
  Map<String, dynamic>? body;
  try {
    final decoded = rawBody == null || rawBody.isEmpty ? null : jsonDecode(rawBody);
    if (decoded is Map<String, dynamic>) body = decoded;
  } catch (_) {
    body = null;
  }
  String? text(Object? v) => v is String && v.trim().isNotEmpty ? v : null;
  final error = text(body?['error']);
  final message = text(body?['message']);
  final keyOfMessage = message != null && !message.contains(' ') ? message : null;
  final key = keyOfMessage ?? error;
  String? detail;
  final details = body?['details'];
  if (details is List && details.isNotEmpty && details.first is Map) {
    final d = text((details.first as Map)['message']);
    if (d != null && !d.contains(' ')) detail = d;
  }
  String? known(String? k) => k != null && hasWord(k) ? tr(k) : null;
  final sentence = known(detail) ?? known(message) ?? known(error) ?? statusSentence(status);
  return ApiFailure(sentence, key: key, status: status, detail: detail);
}

/// A lost connection (not a refusal): the screens draw it calm, not as an error.
ApiFailure offlineFailure(String key) => ApiFailure(tr(key), offline: true);

/// The phone could not write the file it was given (its storage): no answer of the server is behind it.
final ApiFailure diskFailure = ApiFailure(statusSentence(0), key: 'disk');

bool isConnectionFailure(ApiFailure f) => f.offline;
