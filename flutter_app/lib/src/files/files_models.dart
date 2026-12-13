import '../chat/json.dart';

/// «مكتبة مساحة العمل» as the site's doors answer it (`GET /api/files`, `GET /api/files/[id]`). Each model keeps the server's JSON whole and reads it leniently.

class FileRow {
  FileRow(this.json);
  final Map<String, dynamic> json;

  String get id => strOr(json, 'id');
  String get name => strOr(json, 'name');
  String get mimeType => strOr(json, 'mimeType');
  int get size => intOr(json, 'size');
  int get version => intOr(json, 'version', 1);

  /// How many versions the family has (1: only this one).
  int get versions => intOr(json, 'versions', 1);
  bool get previewable => boolOf(json, 'previewable');
  String get uploader => strOr(json, 'uploader');
  String get uploaderId => strOr(json, 'uploaderId');
  DateTime? get createdAt => DateTime.tryParse(strOr(json, 'createdAt'));

  bool get isImage => mimeType.startsWith('image/');
  bool get isVideo => mimeType.startsWith('video/');
  bool get isAudio => mimeType.startsWith('audio/');

  /// The site's own path for the bytes: sniffed type, one permission check, never a Drive link.
  String get rawPath => '/api/files/$id/raw';
}

/// `GET /api/files`: the library of the space the person is in, and where a new file goes right now.
class FilesAnswer {
  FilesAnswer(this.json);
  final Map<String, dynamic> json;

  List<FileRow> get files => listOfMaps(json, 'files').map(FileRow.new).toList(growable: false);
  bool get onDrive => boolOf(json, 'onDrive');

  /// Why a new file goes to the server and not to Drive (`not_configured`, `not_connected`, `needs_reconnect`, `feature_off`, `unavailable`); null while Drive takes it.
  String? get serverReason => onDrive ? null : strOf(mapOf(json, 'storage') ?? const <String, dynamic>{}, 'reason');
  String? get spaceName => strOf(mapOf(json, 'space') ?? const <String, dynamic>{}, 'name');
}

class FileVersion {
  FileVersion(this.json);
  final Map<String, dynamic> json;

  String get id => strOr(json, 'id');
  int get version => intOr(json, 'version', 1);
  int get size => intOr(json, 'size');
  String get uploader => strOr(json, 'uploader');
  DateTime? get createdAt => DateTime.tryParse(strOr(json, 'createdAt'));
}

/// `GET /api/files/[id]`: the head and every version of it, newest first.
class FileMeta {
  FileMeta(this.json);
  final Map<String, dynamic> json;

  String get id => strOr(json, 'id');
  String get name => strOr(json, 'name');
  List<FileVersion> get versions => listOfMaps(json, 'versions').map(FileVersion.new).toList(growable: false);
}

/// One file on its way up: shown at the top of the library until it is there or failed.
class UploadItem {
  const UploadItem({required this.name, this.progress = 0, this.failure});
  final String name;
  final double progress;

  /// The Arabic sentence of why it did not go (empty: still going).
  final String? failure;

  UploadItem copyWith({double? progress, String? failure}) => UploadItem(name: name, progress: progress ?? this.progress, failure: failure ?? this.failure);
}
