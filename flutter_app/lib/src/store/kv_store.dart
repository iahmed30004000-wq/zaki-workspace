import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// What the phone keeps for the next opening (the chat list, the newest page of a conversation, the outbox). JSON by key. An interface, so a test
/// stands in with memory; the app writes files ([FileKvStore]).
abstract class KvStore {
  Future<Object?> read(String key);
  Future<void> write(String key, Object? value);
  Future<void> remove(String key);

  /// Forgets everything (a sign-out): nothing of the last person stays on the phone.
  Future<void> clear();
}

class MemoryKvStore implements KvStore {
  final Map<String, String> _data = <String, String>{};

  @override
  Future<Object?> read(String key) async => _data[key] == null ? null : jsonDecode(_data[key]!);

  @override
  Future<void> write(String key, Object? value) async => _data[key] = jsonEncode(value);

  @override
  Future<void> remove(String key) async => _data.remove(key);

  @override
  Future<void> clear() async => _data.clear();
}

/// One file per key in the app's private folder. A write goes to a temporary file and is renamed over the old one, so a phone that dies in the middle of a write
/// never leaves half a file; a file that cannot be read is treated as missing (the cache is only a head start, the server is the truth).
class FileKvStore implements KvStore {
  FileKvStore(this.dir);

  final Directory dir;
  final Map<String, Future<void>> _tails = <String, Future<void>>{};

  File _file(String key) => File('${dir.path}/${Uri.encodeComponent(key)}.json');

  @override
  Future<Object?> read(String key) async {
    try {
      final f = _file(key);
      if (!await f.exists()) return null;
      return jsonDecode(await f.readAsString());
    } catch (_) {
      return null;
    }
  }

  /// Writes of one key run one after another, so the last call wins.
  Future<void> _queued(String key, Future<void> Function() job) {
    final previous = _tails[key] ?? Future<void>.value();
    final next = previous.then((_) => job()).catchError((_) {});
    _tails[key] = next;
    return next.whenComplete(() {
      if (identical(_tails[key], next)) _tails.remove(key);
    });
  }

  @override
  Future<void> write(String key, Object? value) => _queued(key, () async {
        if (!await dir.exists()) await dir.create(recursive: true);
        final target = _file(key);
        final temp = File('${target.path}.tmp');
        await temp.writeAsString(jsonEncode(value), flush: true);
        await temp.rename(target.path);
      });

  @override
  Future<void> remove(String key) => _queued(key, () async {
        final f = _file(key);
        if (await f.exists()) await f.delete();
      });

  @override
  Future<void> clear() async {
    try {
      if (await dir.exists()) await dir.delete(recursive: true);
    } catch (_) {}
  }
}
