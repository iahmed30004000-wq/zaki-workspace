import 'package:flutter_test/flutter_test.dart';
import 'package:zaki_workspace/src/chat/chat_models.dart';
import 'package:zaki_workspace/src/chat/chat_repository.dart';
import 'package:zaki_workspace/src/chat/local_file.dart';
import 'package:zaki_workspace/src/chat/outbox.dart';
import 'package:zaki_workspace/src/net/api_result.dart';
import 'package:zaki_workspace/src/store/kv_store.dart';

import 'support/chat_fixtures.dart';
import 'support/fakes.dart';

LocalFile photo(String name, {int size = 1000}) => LocalFile(path: '/cache/$name', name: name, kind: 'IMAGE', size: size, mime: 'image/jpeg', width: 800, height: 600);

OutboxItem withFiles(String cid, List<LocalFile> files, {String body = ''}) =>
    OutboxItem(clientId: cid, conversationId: 'c1', body: body, createdAt: DateTime.utc(2026, 12, 13, 10), files: files);

void main() {
  late FakeApi api;
  late FakeChatServer server;
  late MemoryKvStore store;
  late List<(String, Message)> sent;
  late List<(String, double)> progress;
  late Outbox outbox;

  Outbox build() => Outbox(repo: ChatRepository(api), store: store, onSent: (c, m) => sent.add((c, m)), onProgress: (id, p) => progress.add((id, p)));

  setUp(() {
    api = FakeApi();
    server = FakeChatServer(api);
    server.messages['c1'] = <Map<String, dynamic>>[];
    store = MemoryKvStore();
    sent = <(String, Message)>[];
    progress = <(String, double)>[];
    outbox = build();
  });
  tearDown(() => outbox.dispose());

  Future<void> idle() async {
    for (var i = 0; i < 30; i++) {
      await Future<void>.delayed(Duration.zero);
    }
  }

  test('the files go up first, then ONE message claims them all, in the order picked', () async {
    outbox.enqueue(withFiles('k1', <LocalFile>[photo('a.jpg'), photo('b.jpg')], body: 'شوفي'));
    await idle();
    expect(outbox.items, isEmpty);
    expect(api.uploads.map((u) => u.fileName), <String>['a.jpg', 'b.jpg']);
    expect(api.uploads.first.fields['kind'], 'IMAGE');
    expect(server.sendBodies.single['attachmentIds'], <String>['up1', 'up2']);
    expect(server.sendBodies.single['body'], 'شوفي');
    expect(sent.single.$2.attachments.map((a) => a.id), <String>['up1', 'up2']);
    expect(progress, isNotEmpty, reason: 'the bubble shows how much is sent');
  });

  test('a voice message sends voice: true, with its duration and wave', () async {
    const voice = LocalFile(path: '/cache/v.m4a', name: 'v.m4a', kind: 'VOICE', size: 5000, durationMs: 4200, peaks: <int>[3, 80, 255]);
    outbox.enqueue(withFiles('k1', <LocalFile>[voice]));
    await idle();
    expect(api.uploads.single.fields, <String, String>{'kind': 'VOICE', 'durationMs': '4200', 'peaks': '[3,80,255]'});
    expect(server.sendBodies.single['voice'], true);
    expect(sent.single.$2.kind, 'VOICE');
  });

  test('the line is lost in the middle: what already went up is NOT uploaded again when the line is back', () async {
    server.failUploads = 0;
    // first file goes, the second meets a dead line
    var calls = 0;
    final real = api.server!;
    api.server = (m, p, q, b) {
      if (m == 'UPLOAD' && ++calls == 2) return Future.value(Err<Map<String, dynamic>>(offlineFailure('appshell.net.slow')));
      return real(m, p, q, b);
    };
    outbox.enqueue(withFiles('k1', <LocalFile>[photo('a.jpg'), photo('b.jpg'), photo('c.jpg')]));
    await idle();
    expect(outbox.items.single.failed, isFalse, reason: 'a lost line never fails the message');
    expect(outbox.items.single.files.map((f) => f.uploaded), <bool>[true, false, false]);
    expect(server.stored, isEmpty, reason: 'no half message');

    await outbox.flush();
    expect(outbox.items, isEmpty);
    expect(api.uploads.map((u) => u.fileName), <String>['a.jpg', 'b.jpg', 'b.jpg', 'c.jpg'], reason: 'only the interrupted file was sent twice');
    expect(server.sendBodies.single['attachmentIds'], <String>['up1', 'up2', 'up3']);
    expect(server.stored, hasLength(1));
  });

  test('the progress of the upload survives a closed app: the queue is read back with its finished uploads', () async {
    server.offline = true;
    outbox.enqueue(withFiles('k1', <LocalFile>[photo('a.jpg')]));
    await idle();
    outbox.dispose();

    server.offline = false;
    final again = build();
    addTearDown(again.dispose);
    await again.load();
    expect(again.items.single.files.single.path, '/cache/a.jpg');
    await again.flush();
    expect(again.items, isEmpty);
    expect(server.stored, hasLength(1));
  });

  test('a finished upload is saved with the queue (the app may close right after it)', () async {
    var calls = 0;
    final real = api.server!;
    api.server = (m, p, q, b) {
      if (m == 'UPLOAD' && ++calls == 2) return Future.value(Err<Map<String, dynamic>>(offlineFailure('appshell.net.slow')));
      return real(m, p, q, b);
    };
    outbox.enqueue(withFiles('k1', <LocalFile>[photo('a.jpg'), photo('b.jpg')]));
    await idle();
    final saved = OutboxItem.fromJson((await store.read(Outbox.storeKey) as List).single)!;
    expect(saved.files.map((f) => f.uploadedId), <String?>['up1', null]);
  });

  test('the answer of the send is lost after the upload: the retry sends the SAME ids and the server makes one message', () async {
    server.dropAnswerOfNextSend = true;
    outbox.enqueue(withFiles('k1', <LocalFile>[photo('a.jpg')]));
    await idle();
    expect(outbox.items, hasLength(1));
    await outbox.flush();
    expect(outbox.items, isEmpty);
    expect(api.uploads, hasLength(1), reason: 'the file is not uploaded a second time');
    expect(server.stored, hasLength(1));
  });

  test('a file the server refuses stays marked with the site\'s own sentence, and "retry" tries again', () async {
    server.uploadRefusal = failureOf(403, '{"error":"forbidden","message":"chat.f.too_large"}');
    outbox.enqueue(withFiles('k1', <LocalFile>[photo('a.jpg')]));
    await idle();
    expect(outbox.items.single.failed, isTrue);
    expect(outbox.items.single.reason, 'chat.f.too_large');
    expect(server.stored, isEmpty);
    server.uploadRefusal = null;
    outbox.retry('k1');
    await idle();
    expect(outbox.items, isEmpty);
  });

  test('a file the phone lost (cache cleaned) is marked, not retried for ever', () async {
    final real = api.server!;
    api.server = (m, p, q, b) => m == 'UPLOAD' ? Future.value(Err<Map<String, dynamic>>(ApiFailure('x', key: 'LOCAL_FILE', status: 404))) : real(m, p, q, b);
    outbox.enqueue(withFiles('k1', <LocalFile>[photo('a.jpg')]));
    await idle();
    expect(outbox.items.single.failed, isTrue);
    expect(outbox.items.single.reason, 'outbox.reason.file_gone');
  });

  test('uploads the server dropped (kept over a day) are uploaded again without bothering the person', () async {
    server.offline = true;
    outbox.enqueue(withFiles('k1', <LocalFile>[photo('a.jpg')]));
    await idle();
    server.offline = false;
    // the upload happened earlier and expired meanwhile
    await outbox.flush();
    expect(outbox.items, isEmpty);
    // second message: its upload expires between the upload and the send
    server.expiredUploads.add('up2');
    outbox.enqueue(withFiles('k2', <LocalFile>[photo('b.jpg')]));
    await idle();
    expect(outbox.items, isEmpty, reason: 'it went through the second time');
    expect(server.stored, hasLength(2));
    expect(api.uploads.where((u) => u.fileName == 'b.jpg'), hasLength(2));
  });

  test('messages of one chat keep their order even when the first has big files', () async {
    outbox.enqueue(withFiles('k1', <LocalFile>[photo('a.jpg')]));
    outbox.enqueue(OutboxItem(clientId: 'k2', conversationId: 'c1', body: 'بعدها', createdAt: DateTime.utc(2026, 12, 13, 10, 1)));
    await idle();
    expect(server.stored.map((m) => m['clientId']), <String>['k1', 'k2']);
  });

  group('LocalFile', () {
    test('classifies by mime, then by name, like the site', () {
      expect(classifyFile(mime: 'image/png', name: 'x'), 'IMAGE');
      expect(classifyFile(mime: null, name: 'clip.MOV'), 'VIDEO');
      expect(classifyFile(mime: '', name: 'a.m4a'), 'AUDIO');
      expect(classifyFile(mime: 'application/pdf', name: 'a.pdf'), 'FILE');
      expect(classifyFile(mime: null, name: 'noext'), 'FILE');
    });

    test('limits are the server\'s, with the site\'s own sentence', () {
      expect(const LocalFile(path: 'p', name: 'n', kind: 'IMAGE', size: 15 * 1024 * 1024 + 1).problem(), 'chat.f.image_too_large');
      expect(const LocalFile(path: 'p', name: 'n', kind: 'VIDEO', size: 100 * 1024 * 1024).problem(), isNull);
      expect(const LocalFile(path: 'p', name: 'n', kind: 'VIDEO', size: 100 * 1024 * 1024 + 1).problem(), 'chat.f.video_too_large');
      expect(const LocalFile(path: 'p', name: 'n', kind: 'FILE', size: 26 * 1024 * 1024).problem(), 'chat.f.file_too_large');
      expect(const LocalFile(path: 'p', name: 'n', kind: 'VOICE', size: 10, durationMs: 301000).problem(), 'chat.f.voice_too_long');
      expect(const LocalFile(path: 'p', name: 'n', kind: 'VIDEO_NOTE', size: 10, durationMs: 61000).problem(), 'chat.f.video_note_long');
      expect(const LocalFile(path: 'p', name: 'n', kind: 'FILE', size: 0).problem(), 'chat.f.empty');
    });

    test('round trip through JSON keeps everything, and drops what it cannot read', () {
      const f = LocalFile(path: '/a', name: 'a', kind: 'VOICE', size: 9, mime: 'audio/mp4', durationMs: 1000, peaks: <int>[1, 2], uploadedId: 'up9');
      final back = LocalFile.fromJson(f.toJson())!;
      expect([back.path, back.kind, back.durationMs, back.peaks, back.uploadedId], ['/a', 'VOICE', 1000, <int>[1, 2], 'up9']);
      expect(LocalFile.fromJson(<String, Object?>{'path': '/a', 'name': 'a', 'kind': 'WEIRD'}), isNull);
      expect(LocalFile.fromJson(5), isNull);
    });
  });
}
