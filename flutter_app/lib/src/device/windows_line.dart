import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_notifier/local_notifier.dart';

import '../i18n/i18n.dart';
import '../desktop/desktop_shell.dart';
import '../live/sse.dart';
import 'device_line.dart';

/// THE WINDOWS PROGRAM'S NOTIFICATIONS WHILE ITS WINDOW IS HIDDEN (the coordinator's order of 2026-12-16). The program is paired to the person once (the same
/// `POST /api/me/app-devices` as the phone) and keeps `GET /api/device/stream` open with that key, the very line the Android service reads: a missed call or
/// a notification the site writes arrives as `event: missed|note` with its Arabic words, and shows as a Windows toast when the window is not in front. A tap on
/// the toast brings the window up on the page. A ring is not shown here (the program's own live line rings it, and brings the window up); a window that is
/// in front shows everything itself. Off Windows nothing is made. ⚠️ مش مفحوص على جهاز حقيقي.

/// What the pairing keeps on this computer (sealed by the system's own store): the key, the device's id and the person it belongs to.
abstract class PairingStore {
  Future<Map<String, String>> read();
  Future<void> write(Map<String, String> values);
  Future<void> clear();
}

class SecurePairingStore implements PairingStore {
  SecurePairingStore([FlutterSecureStorage? store]) : _store = store ?? const FlutterSecureStorage();
  static const String _key = 'zk_device_line';
  final FlutterSecureStorage _store;

  @override
  Future<Map<String, String>> read() async {
    try {
      final raw = await _store.read(key: _key);
      if (raw == null) return <String, String>{};
      final j = jsonDecode(raw);
      return j is Map ? j.map((k, v) => MapEntry('$k', '$v')) : <String, String>{};
    } catch (_) {
      return <String, String>{};
    }
  }

  @override
  Future<void> write(Map<String, String> values) => _store.write(key: _key, value: jsonEncode(values));

  @override
  Future<void> clear() => _store.delete(key: _key);
}

/// A Windows toast. A test uses a stand-in.
abstract class Toaster {
  Future<void> show({required String title, required String body, required void Function() onClick});
}

class LocalToaster implements Toaster {
  bool _ready = false;

  @override
  Future<void> show({required String title, required String body, required void Function() onClick}) async {
    try {
      if (!_ready) {
        await localNotifier.setup(appName: tr('desktop.toast.app'), shortcutPolicy: ShortcutPolicy.requireCreate);
        _ready = true;
      }
      final n = LocalNotification(title: title, body: body)..onClick = onClick;
      await n.show();
    } catch (_) {
      // no toast is no reason to stop the line: the next one is tried
    }
  }
}

/// One open line: the answer's status, its bytes, and how to end it at once. A test scripts it.
typedef LineConnect = Future<({int status, Stream<List<int>> body, void Function() close})> Function(Uri url, String token);

Future<({int status, Stream<List<int>> body, void Function() close})> _httpConnect(Uri url, String token) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
  void close() => client.close(force: true);
  try {
    final req = await client.getUrl(url);
    req.followRedirects = false;
    req.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
    req.headers.set(HttpHeaders.acceptHeader, 'text/event-stream');
    final res = await req.close().timeout(const Duration(seconds: 30));
    if (res.statusCode != 200) {
      close();
      return (status: res.statusCode, body: const Stream<List<int>>.empty(), close: close);
    }
    return (status: 200, body: res.cast<List<int>>(), close: close);
  } catch (_) {
    close();
    rethrow;
  }
}

/// A line of the stream is never longer than this, and a frame never has more lines than [maxFrameLines]: a hostile or broken answer ends the connection.
const int maxLineBytes = 64 * 1024;
const int maxFrameLines = 200;

/// Passes the bytes through and fails when a line (up to the next line break) grows past [maxLineBytes].
Stream<List<int>> _capLines(Stream<List<int>> input) async* {
  var run = 0;
  await for (final chunk in input) {
    for (final b in chunk) {
      if (b == 0x0A) {
        run = 0;
      } else if (++run > maxLineBytes) {
        throw const FormatException('a line that is too long');
      }
    }
    yield chunk;
  }
}

/// The most toasts in a minute: a flood of notes is not a flood of toasts.
const int maxToastsPerMinute = 10;

class WindowsDeviceLine implements DeviceLine {
  WindowsDeviceLine({
    required this.shell,
    required this.baseUrl,
    PairingStore? store,
    Toaster? toaster,
    LineConnect? connect,
    this.silence = const Duration(seconds: 75),
    this.firstWait = const Duration(seconds: 2),
  })  : _store = store ?? SecurePairingStore(),
        _toaster = toaster ?? LocalToaster(),
        _connect = connect ?? _httpConnect;

  final DesktopShell shell;

  /// The site this program talks to (the build's): the key is only ever sent there, and a pairing made for another site is no pairing.
  final String baseUrl;
  final PairingStore _store;
  final Toaster _toaster;
  final LineConnect _connect;

  /// The site pings every 20 s: a line silent for this long is dead.
  final Duration silence;
  final Duration firstWait;

  void Function(String path)? _onOpen;
  int _gen = 0;
  void Function()? _closeLine;
  Future<void> _turn = Future<void>.value();
  final List<DateTime> _toasts = <DateTime>[];

  /// start, stop and a dead key's forgetting take turns: none sees the store half-changed by another.
  Future<T> _exclusive<T>(Future<T> Function() f) {
    final run = _turn.then((_) => f());
    _turn = run.then((_) {}, onError: (Object _) {});
    return run;
  }

  @override
  bool get available => true;

  @override
  set onOpen(void Function(String path)? f) => _onOpen = f;

  @override
  void Function(String path)? get onOpenHandler => _onOpen;

  @override
  Future<({bool paired, String deviceId, String owner})> status() async {
    final v = await _store.read();
    final here = (v['base'] ?? '') == baseUrl;
    return (paired: here && (v['token'] ?? '').isNotEmpty, deviceId: v['deviceId'] ?? '', owner: v['owner'] ?? '');
  }

  @override
  Future<bool> start({String token = '', String deviceId = '', String owner = '', required String base, required Map<String, String> words}) => _exclusive(() async {
        // the key goes over https only, to the site this build talks to
        if (Uri.tryParse(base)?.scheme != 'https' || base != baseUrl) return false;
        if (token.isNotEmpty) {
          await _store.write(<String, String>{'token': token, 'deviceId': deviceId, 'owner': owner, 'base': base});
        }
        final v = await _store.read();
        if ((v['token'] ?? '').isEmpty || v['base'] != base) return false;
        final gen = ++_gen;
        _closeLine?.call();
        unawaited(_run(gen, v['token']!));
        return true;
      });

  @override
  Future<void> stop() => _exclusive(() async {
        _gen++;
        _closeLine?.call();
        _closeLine = null;
        await _store.clear();
      });

  @override
  Future<String?> initialPath() async => null;

  @override
  Future<({bool notifications, bool fullScreen})> callPermissions() async => (notifications: true, fullScreen: true);

  @override
  Future<void> requestCallPermissions() async {}

  bool _alive(int gen) => gen == _gen;

  Future<void> _run(int gen, String token) async {
    var wait = firstWait;
    var since = DateTime.now().millisecondsSinceEpoch;
    while (_alive(gen)) {
      var status = 0;
      try {
        final url = Uri.parse('$baseUrl/api/device/stream').replace(queryParameters: <String, String>{'since': '$since'});
        final res = await _connect(url, token);
        if (!_alive(gen)) {
          res.close();
          return;
        }
        _closeLine = res.close;
        status = res.status;
        if (status == 200) {
          wait = firstWait;
          final parser = SseParser();
          final lines = _capLines(res.body).transform(utf8.decoder).transform(const LineSplitter()).timeout(silence);
          var inFrame = 0;
          await for (final line in lines) {
            if (!_alive(gen)) return;
            final frame = parser.line(line);
            if (frame == null) {
              if (++inFrame > maxFrameLines) throw const FormatException('a frame that never ends');
              continue;
            }
            inFrame = 0;
            final at = await _handle(frame, gen);
            if (at != null && (frame.event == 'hello' || at > since)) since = at;
          }
        }
        res.close();
      } catch (_) {
        // a cut, silent or hostile line: it comes back below
      }
      if (!_alive(gen)) return;
      if (status == 401) {
        // unpaired on the site: the key is forgotten and the line ends
        await _exclusive(() async {
          if (_gen == gen) {
            _gen++;
            await _store.clear();
          }
        });
        return;
      }
      await Future<void>.delayed(status == 404 ? const Duration(minutes: 5) : wait);
      wait = wait * 2 > const Duration(seconds: 60) ? const Duration(seconds: 60) : wait * 2;
    }
  }

  /// A frame of the line. Returns the time it carries (the next look asks only for what is newer; «hello» gives the site's own clock).
  Future<int?> _handle(SseFrame f, int gen) async {
    final event = f.event;
    if (event != 'note' && event != 'missed' && event != 'hello') return null;
    try {
      final o = jsonDecode(f.data);
      if (o is! Map) return null;
      final at = o['at'] is int ? o['at'] as int : null;
      if (event == 'hello') return at;
      String cut(Object? v, int n) {
        final t = '${v ?? ''}';
        return t.length > n ? t.substring(0, n) : t;
      }

      final title = cut(o['title'], 200);
      final body = cut(o['body'], 400);
      final path = cut(o['url'], 300);
      if (title.isEmpty) return at;
      // a window that is in front shows what happened itself
      if (await shell.inFront() || !_alive(gen)) return at;
      final now = DateTime.now();
      _toasts.removeWhere((t) => now.difference(t) > const Duration(minutes: 1));
      if (_toasts.length >= maxToastsPerMinute) return at;
      _toasts.add(now);
      await _toaster.show(
        title: title,
        body: body,
        onClick: () {
          // a toast of the person who has since signed out opens nothing
          if (!_alive(gen)) return;
          unawaited(shell.bringToFront());
          if (path.isNotEmpty) _onOpen?.call(path);
        },
      );
      return at;
    } catch (_) {
      return null; // a message the program cannot read is skipped; the line goes on
    }
  }
}
