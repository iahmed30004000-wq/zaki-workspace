import 'package:cookie_jar/cookie_jar.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// THE SESSION: the site's own cookies, kept on the phone ENCRYPTED (flutter_secure_storage: AES-GCM values, the key in the Android Keystore), so the
/// person stays signed in between launches and nobody reading the phone's files can take the session. Nothing here is backed up (the manifest turns
/// the platform's backup off).
class SecureCookieStorage implements Storage {
  SecureCookieStorage([FlutterSecureStorage? store]) : _store = store ?? const FlutterSecureStorage();

  static const String _prefix = 'zk_cookie:';
  final FlutterSecureStorage _store;

  @override
  Future<void> init(bool persistSession, bool ignoreExpires) async {}

  @override
  Future<String?> read(String key) => _store.read(key: '$_prefix$key');

  @override
  Future<void> write(String key, String value) => _store.write(key: '$_prefix$key', value: value);

  @override
  Future<void> delete(String key) => _store.delete(key: '$_prefix$key');

  @override
  Future<void> deleteAll(List<String> keys) async {
    for (final key in keys) {
      await _store.delete(key: '$_prefix$key');
    }
  }
}
