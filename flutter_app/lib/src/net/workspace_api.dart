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

  /// Is there a session cookie on this phone (it may still be refused by the server: that is learned by `me`).
  Future<bool> hasSession();

  /// Forgets every cookie: the person is signed out on this phone.
  Future<void> clearSession();
}
