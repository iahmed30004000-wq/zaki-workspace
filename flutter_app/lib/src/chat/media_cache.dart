import 'dart:async';
import 'dart:io';

import '../net/workspace_api.dart';

/// The attachments the person has looked at, kept on the phone so a picture is fetched once and a scroll never refetches. A folder the phone may clear at any time:
/// whatever is missing is simply fetched again. Bounded — [trim] removes the least recently used files past [maxBytes].
class MediaCache {
  MediaCache({required this.dir, required this.api, this.maxBytes = 300 * 1024 * 1024});

  final Directory dir;
  final WorkspaceApi api;
  final int maxBytes;
  final Map<String, Future<File?>> _inFlight = <String, Future<File?>>{};

  /// A name that is the same for the same attachment and safe on any disk: its id, from the end of its address.
  static String keyOf(String url) {
    final parts = Uri.tryParse(url)?.pathSegments.where((s) => s.isNotEmpty).toList(growable: false) ?? const <String>[];
    var tail = parts.lastOrNull ?? url;
    // a library file's bytes are `/api/files/<id>/raw`: the id, not the word «raw», is what tells two files apart
    if ((tail == 'raw' || tail == 'thumb') && parts.length > 1) tail = '${parts[parts.length - 2]}_$tail';
    return tail.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
  }

  File fileOf(String url, {String ext = ''}) => File('${dir.path}/${keyOf(url)}$ext');

  /// The file of [url] on the phone: from the cache, or downloaded now (one download per file, however many ask). Null when it cannot be had.
  Future<File?> get(String url, {String ext = '', void Function(double progress)? onProgress}) {
    final file = fileOf(url, ext: ext);
    if (file.existsSync() && file.lengthSync() > 0) {
      // touched, so the oldest-first cleaning keeps what is used
      try {
        file.setLastModifiedSync(DateTime.now());
      } on FileSystemException {
        // read-only media: it still reads
      }
      return Future<File?>.value(file);
    }
    return _inFlight[file.path] ??= _download(url, file, onProgress).whenComplete(() {
      // a block, not an arrow: `remove` returns this very future, and whenComplete would wait for it for ever
      _inFlight.remove(file.path);
    });
  }

  Future<File?> _download(String url, File file, void Function(double progress)? onProgress) async {
    try {
      if (!dir.existsSync()) dir.createSync(recursive: true);
    } on FileSystemException {
      return null;
    }
    final ok = await api.downloadFile(url, file.path, onProgress: onProgress);
    if (!ok || !file.existsSync()) return null;
    unawaited(trim());
    return file;
  }

  /// Keeps the folder under [maxBytes]: the least recently used files go first. Never throws.
  Future<void> trim() async {
    try {
      if (!dir.existsSync()) return;
      final files = <FileStat, File>{};
      var total = 0;
      for (final e in dir.listSync()) {
        if (e is! File) continue;
        if (e.path.endsWith('.part')) continue;
        final stat = e.statSync();
        files[stat] = e;
        total += stat.size;
      }
      if (total <= maxBytes) return;
      final oldestFirst = files.entries.toList()..sort((a, b) => a.key.modified.compareTo(b.key.modified));
      for (final e in oldestFirst) {
        if (total <= maxBytes) break;
        total -= e.key.size;
        try {
          e.value.deleteSync();
        } on FileSystemException {
          // gone already
        }
      }
    } on FileSystemException {
      // a folder the phone is clearing: nothing to do
    }
  }
}
