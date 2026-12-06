import 'dart:convert';
import 'dart:io';

/// One report as the server takes it (`POST /api/client-errors`, `reportSchema`: kind CRASH · ANR · ERROR, sizes capped).
class ClientErrorReport {
  const ClientErrorReport({
    required this.kind,
    required this.message,
    required this.appVersion,
    required this.occurredAt,
    this.stack,
    this.screen,
    this.versionCode,
    this.device,
    this.osVersion,
  });

  final String kind;
  final String message;
  final String? stack;
  final String? screen;
  final String appVersion;
  final int? versionCode;
  final String? device;
  final String? osVersion;
  final String occurredAt;

  static String _cap(String s, int n) => s.length <= n ? s : s.substring(0, n);

  Map<String, Object?> toJson() => <String, Object?>{
        'kind': kind,
        'message': _cap(message, 2000),
        if (stack != null) 'stack': _cap(stack!, 16000),
        if (screen != null) 'screen': _cap(screen!, 80),
        'appVersion': _cap(appVersion, 40),
        if (versionCode != null) 'versionCode': versionCode,
        if (device != null) 'device': _cap(device!, 120),
        if (osVersion != null) 'osVersion': _cap(osVersion!, 60),
        'occurredAt': _cap(occurredAt, 40),
      };

  factory ClientErrorReport.fromJson(Map<String, dynamic> j) => ClientErrorReport(
        kind: j['kind'] as String,
        message: j['message'] as String,
        stack: j['stack'] as String?,
        screen: j['screen'] as String?,
        appVersion: j['appVersion'] as String,
        versionCode: j['versionCode'] as int?,
        device: j['device'] as String?,
        osVersion: j['osVersion'] as String?,
        occurredAt: j['occurredAt'] as String,
      );
}

/// KEEPS WHAT WENT WRONG UNTIL IT CAN BE SENT («أعطال التطبيق»). A crash cannot make a network call, so every report is a small JSON file in the app's own
/// folder, written at once; [CrashReporter.uploadPending] sends them (20 at a time) once somebody is signed in, then deletes what the server took. At most
/// [maxFiles] are kept: a crash loop must not fill the phone. A report holds the error's class, its code frames and the screen's name only.
class CrashStore {
  CrashStore(Directory dir) : _dir = dir {
    _dir.createSync(recursive: true);
  }

  static const int maxFiles = 50;
  final Directory _dir;
  int _seq = 0;

  /// The screen the person is on, set by the navigation: the one piece of context a stack lacks.
  String? currentScreen;

  List<File> _files() => _dir.listSync().whereType<File>().where((f) => f.path.endsWith('.json')).toList()..sort((a, b) => a.path.compareTo(b.path));

  void record(ClientErrorReport report) {
    try {
      final name = '${DateTime.now().millisecondsSinceEpoch.toString().padLeft(15, '0')}-${(_seq++).toString().padLeft(4, '0')}-${report.kind.toLowerCase()}.json';
      File('${_dir.path}/$name').writeAsStringSync(jsonEncode(report.toJson()));
      _trim();
    } catch (_) {
      // reporting must never be the thing that crashes
    }
  }

  List<MapEntry<File, ClientErrorReport>> pending({int limit = 20}) {
    final out = <MapEntry<File, ClientErrorReport>>[];
    for (final f in _files()) {
      if (out.length >= limit) break;
      try {
        out.add(MapEntry(f, ClientErrorReport.fromJson(jsonDecode(f.readAsStringSync()) as Map<String, dynamic>)));
      } catch (_) {
        f.deleteSync();
      }
    }
    return out;
  }

  int count() => _files().length;

  void _trim() {
    final files = _files();
    if (files.length > maxFiles) {
      for (final f in files.take(files.length - maxFiles)) {
        f.deleteSync();
      }
    }
  }
}
