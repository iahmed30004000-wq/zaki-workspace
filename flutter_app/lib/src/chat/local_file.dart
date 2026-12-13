// A file the person picked or recorded, still on the phone. Pure Dart: the outbox keeps it until the server has taken the bytes.
//
// The kinds and limits are the site's own (`src/lib/chat/file-kinds.ts`, `CHAT_LIMITS` in `src/server/files/sniff.ts`): the phone only decides the kind for the person's
// convenience, the server re-decides from the bytes and refuses a mismatch.

/// What `POST /api/chat/uploads` takes as `kind`.
const List<String> uploadKinds = <String>['IMAGE', 'VIDEO', 'AUDIO', 'FILE', 'VOICE', 'VIDEO_NOTE'];

/// A message holds at most this many files (`MAX_ATTACHMENTS_PER_MESSAGE`).
const int maxFilesPerMessage = 10;

/// The longest voice message (5 minutes) and the longest round video (1 minute): the site's own limits.
const Duration maxVoice = Duration(minutes: 5);
const Duration maxVideoNote = Duration(minutes: 1);

const int _mb = 1024 * 1024;

/// The most bytes of one file of [kind] (the server's `CHAT_LIMITS`).
int limitOf(String kind) => switch (kind) {
      'IMAGE' => 15 * _mb,
      'VIDEO' || 'VIDEO_NOTE' => 100 * _mb,
      'AUDIO' || 'VOICE' => 10 * _mb,
      _ => 25 * _mb,
    };

/// The dictionary key of the sentence for a file bigger than its kind allows.
String tooLargeKey(String kind) => switch (kind) {
      'IMAGE' => 'chat.f.image_too_large',
      'VIDEO' || 'VIDEO_NOTE' => 'chat.f.video_too_large',
      'AUDIO' || 'VOICE' => 'chat.f.audio_too_large',
      _ => 'chat.f.file_too_large',
    };

final RegExp _imageExt = RegExp(r'\.(jpe?g|png|webp|gif|heic|heif|avif)$', caseSensitive: false);
final RegExp _videoExt = RegExp(r'\.(mp4|webm|mov|m4v|mkv)$', caseSensitive: false);
final RegExp _audioExt = RegExp(r'\.(mp3|wav|ogg|oga|m4a|opus|aac)$', caseSensitive: false);

/// IMAGE · VIDEO · AUDIO · FILE for a picked file, from its mime type or else its name (`classifyFile` of the site).
String classifyFile({String? mime, required String name}) {
  final type = (mime ?? '').toLowerCase();
  final lower = name.toLowerCase();
  if (type.startsWith('image/')) return 'IMAGE';
  if (type.startsWith('video/')) return 'VIDEO';
  if (type.startsWith('audio/')) return 'AUDIO';
  if (_imageExt.hasMatch(lower)) return 'IMAGE';
  if (_videoExt.hasMatch(lower)) return 'VIDEO';
  if (_audioExt.hasMatch(lower)) return 'AUDIO';
  return 'FILE';
}

class LocalFile {
  const LocalFile({
    required this.path,
    required this.name,
    required this.kind,
    required this.size,
    this.mime,
    this.width,
    this.height,
    this.durationMs,
    this.peaks,
    this.uploadedId,
  });

  /// Where the bytes are on the phone.
  final String path;
  final String name;

  /// One of [uploadKinds].
  final String kind;
  final int size;
  final String? mime;
  final int? width;
  final int? height;
  final int? durationMs;

  /// The shape of a voice message wave: up to 100 bars of 0..100 (what the site records).
  final List<int>? peaks;

  /// The server's id once the bytes are there: an upload that finished is never repeated, whatever happens to the send after it.
  final String? uploadedId;

  bool get uploaded => uploadedId != null;
  bool get isVoice => kind == 'VOICE';
  bool get isRound => kind == 'VIDEO_NOTE';

  LocalFile withUploaded(String id) => LocalFile(path: path, name: name, kind: kind, size: size, mime: mime, width: width, height: height, durationMs: durationMs, peaks: peaks, uploadedId: id);

  /// The same file waiting for a new upload (its server copy is gone or was refused).
  LocalFile withoutUpload() => LocalFile(path: path, name: name, kind: kind, size: size, mime: mime, width: width, height: height, durationMs: durationMs, peaks: peaks);

  /// The dictionary key of why this file cannot go, or null when it can.
  String? problem() {
    if (size <= 0) return 'chat.f.empty';
    if (size > limitOf(kind)) return tooLargeKey(kind);
    if (isVoice && durationMs != null && durationMs! > maxVoice.inMilliseconds) return 'chat.f.voice_too_long';
    if (isRound && durationMs != null && durationMs! > maxVideoNote.inMilliseconds) return 'chat.f.video_note_long';
    return null;
  }

  /// The text fields of the multipart upload.
  Map<String, String> get fields => <String, String>{
        'kind': kind,
        if (durationMs != null) 'durationMs': '$durationMs',
        if (peaks != null && peaks!.isNotEmpty) 'peaks': '[${peaks!.join(',')}]',
      };

  Map<String, Object?> toJson() => <String, Object?>{
        'path': path,
        'name': name,
        'kind': kind,
        'size': size,
        'mime': mime,
        'width': width,
        'height': height,
        'durationMs': durationMs,
        'peaks': peaks,
        'uploadedId': uploadedId,
      };

  static LocalFile? fromJson(Object? raw) {
    if (raw is! Map<String, dynamic>) return null;
    final path = raw['path'];
    final name = raw['name'];
    final kind = raw['kind'];
    if (path is! String || name is! String || kind is! String || !uploadKinds.contains(kind)) return null;
    int? n(String k) => raw[k] is num ? (raw[k] as num).toInt() : null;
    return LocalFile(
      path: path,
      name: name,
      kind: kind,
      size: n('size') ?? 0,
      mime: raw['mime'] is String ? raw['mime'] as String : null,
      width: n('width'),
      height: n('height'),
      durationMs: n('durationMs'),
      peaks: raw['peaks'] is List ? <int>[for (final e in raw['peaks'] as List) if (e is num) e.toInt()] : null,
      uploadedId: raw['uploadedId'] is String ? raw['uploadedId'] as String : null,
    );
  }
}
