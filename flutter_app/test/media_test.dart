import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zaki_workspace/src/chat/emoji_data.dart';
import 'package:zaki_workspace/src/chat/media_cache.dart';
import 'package:zaki_workspace/src/chat/media_state.dart';
import 'package:zaki_workspace/src/chat/platform.dart';
import 'package:zaki_workspace/src/chat/ui/attachments.dart' show extensionOf;
import 'package:zaki_workspace/src/i18n/dates.dart';
import 'package:zaki_workspace/src/i18n/i18n.dart';
import 'package:zaki_workspace/src/net/api_result.dart';

import 'support/fakes.dart';

void main() {
  group('the media cache', () {
    late Directory dir;
    late FakeApi api;
    late MediaCache cache;

    setUp(() {
      dir = Directory.systemTemp.createTempSync('zk-cache-');
      api = FakeApi()..bytes = <String, Uint8List>{'/api/chat/attachments/a1': Uint8List(100), '/api/chat/attachments/a2': Uint8List(100), '/api/chat/attachments/a3': Uint8List(100)};
      cache = MediaCache(dir: dir, api: api, maxBytes: 250);
    });
    tearDown(() {
      if (dir.existsSync()) dir.deleteSync(recursive: true);
    });

    test('a file is fetched once; the next ask reads the copy on the phone', () async {
      final a = await cache.get('/api/chat/attachments/a1');
      final b = await cache.get('/api/chat/attachments/a1');
      expect(a!.path, b!.path);
      expect(api.downloads['/api/chat/attachments/a1'], 1);
    });

    test('many asks at once make ONE download', () async {
      final all = await Future.wait(<Future<File?>>[for (var i = 0; i < 5; i++) cache.get('/api/chat/attachments/a1')]);
      expect(all.every((f) => f != null), isTrue);
      expect(api.downloads['/api/chat/attachments/a1'], 1);
    });

    test('a file that cannot be had is null, leaves nothing behind, and is asked again next time', () async {
      expect(await cache.get('/api/chat/attachments/none'), isNull);
      expect(dir.listSync().where((e) => !e.path.endsWith('.part')), isEmpty);
      api.bytes['/api/chat/attachments/none'] = Uint8List(10);
      expect(await cache.get('/api/chat/attachments/none'), isNotNull);
    });

    test('the folder is kept under its limit: the least recently used go first', () async {
      final f1 = (await cache.get('/api/chat/attachments/a1'))!;
      f1.setLastModifiedSync(DateTime.now().subtract(const Duration(hours: 3)));
      final f2 = (await cache.get('/api/chat/attachments/a2'))!;
      f2.setLastModifiedSync(DateTime.now().subtract(const Duration(hours: 2)));
      await cache.get('/api/chat/attachments/a3');
      await cache.trim();
      expect(f1.existsSync(), isFalse, reason: 'the oldest is the first to go');
      expect(f2.existsSync(), isTrue);
      expect(cache.fileOf('/api/chat/attachments/a3').existsSync(), isTrue);
    });

    test('a file that is looked at again is "used" and survives the cleaning', () async {
      final f1 = (await cache.get('/api/chat/attachments/a1'))!;
      f1.setLastModifiedSync(DateTime.now().subtract(const Duration(hours: 9)));
      final f2 = (await cache.get('/api/chat/attachments/a2'))!;
      f2.setLastModifiedSync(DateTime.now().subtract(const Duration(hours: 1)));
      await cache.get('/api/chat/attachments/a1'); // touched
      await cache.get('/api/chat/attachments/a3');
      await cache.trim();
      expect(f1.existsSync(), isTrue);
      expect(f2.existsSync(), isFalse);
    });

    // the owner's phone, 13/12: one voice note said only «ما قدرنا نشغّل الرسالة الصوتية» — the reason was thrown away on the way
    test('a refused file says why: the status and the key of the site\'s answer, and it is not asked twice', () async {
      api.downloadRefusals['/api/chat/attachments/d1'] = <ApiFailure>[failureOf(404, '{"error":"not_found","message":"files.drive_unavailable"}')];
      final got = await cache.fetch('/api/chat/attachments/d1');
      expect(got.file, isNull);
      expect(got.failure?.status, 404);
      expect(got.failure?.key, 'files.drive_unavailable');
      expect(api.downloads['/api/chat/attachments/d1'], 1, reason: 'a refusal would only be refused again');
      final bare = await cache.fetch('/api/chat/attachments/none');
      expect(bare.failure?.status, 404, reason: 'the attachment door answers a file it cannot give with a bare 404');
    });

    test('a line that broke is tried once more at once, and the file comes', () async {
      api.downloadRefusals['/api/chat/attachments/a1'] = <ApiFailure>[offlineFailure('appshell.net.offline')];
      final got = await cache.fetch('/api/chat/attachments/a1');
      expect(got.file, isNotNull);
      expect(got.failure, isNull);
      expect(api.downloads['/api/chat/attachments/a1'], 2);
    });

    test('a line that stays broken: twice, no more, and the reason is the line', () async {
      api.downloadRefusals['/api/chat/attachments/a1'] = <ApiFailure>[for (var i = 0; i < 3; i++) offlineFailure('appshell.net.offline')];
      final got = await cache.fetch('/api/chat/attachments/a1');
      expect(got.file, isNull);
      expect(got.failure?.offline, isTrue);
      expect(got.failure?.message, tr('appshell.net.offline'));
      expect(api.downloads['/api/chat/attachments/a1'], 2);
    });

    test('a copy that is forgotten is fetched again', () async {
      await cache.get('/api/chat/attachments/a1');
      cache.forget('/api/chat/attachments/a1');
      expect(cache.fileOf('/api/chat/attachments/a1').existsSync(), isFalse);
      expect(await cache.get('/api/chat/attachments/a1'), isNotNull);
      expect(api.downloads['/api/chat/attachments/a1'], 2);
    });

    test('the name on disk is the attachment\'s id, safe on any disk', () {
      expect(MediaCache.keyOf('/api/chat/attachments/abc123'), 'abc123');
      expect(MediaCache.keyOf('/brand/zaki-emojis/smile.webp'), 'smile_webp');
      expect(MediaCache.keyOf('/api/chat/attachments/a b/..'), isNot(contains('/')));
    });
  });

  group('the voice being heard', () {
    late FakeApi api;
    late Rig r;
    late ProviderContainer c;
    setUp(() {
      api = FakeApi()..bytes = <String, Uint8List>{'/api/chat/attachments/v1': Uint8List(10), '/api/chat/attachments/v2': Uint8List(10)};
      r = rig(api: api);
      c = ProviderContainer(overrides: r.overrides);
      addTearDown(c.dispose);
    });

    test('the sentence under a voice that cannot be had is its reason', () {
      expect(voiceFailureText(failureOf(404, null)), tr('chat.f.not_found'), reason: 'a lost file');
      expect(voiceFailureText(failureOf(404, '{"error":"not_found","message":"files.drive_unavailable"}')), tr('appshell.files.drive_unavailable'), reason: 'Drive would not give it now');
      expect(voiceFailureText(offlineFailure('appshell.net.offline')), tr('appshell.net.offline'), reason: 'no internet');
      expect(voiceFailureText(offlineFailure('appshell.net.slow')), tr('appshell.net.slow'), reason: 'too slow');
      expect(voiceFailureText(failureOf(502, null)), tr('appshell.net.server_error'), reason: 'the server failed');
      expect(voiceFailureText(failureOf(400, null)), tr('appshell.chat.voice_failed'), reason: 'anything else: the plain sentence');
    });

    test('a voice that cannot be fetched keeps its reason, and a tap asks again', () async {
      final n = c.read(voicePlaybackProvider.notifier);
      await n.toggle('/api/chat/attachments/gone');
      final now = c.read(voicePlaybackProvider);
      expect(now.failed, isTrue);
      expect(now.failure, tr('chat.f.not_found'));
      expect(now.state, PlayState.stopped);
      expect(r.playback.log, isEmpty);
      api.bytes['/api/chat/attachments/gone'] = Uint8List(10);
      await n.toggle('/api/chat/attachments/gone');
      expect(c.read(voicePlaybackProvider).failed, isFalse);
      expect(r.playback.log.single, 'play gone from 0 x1.0');
    });

    test('a file the player refuses: the button does not stay on «pause», the copy is forgotten and fetched again next time', () async {
      final n = c.read(voicePlaybackProvider.notifier);
      r.playback.refuse = true;
      await n.toggle('/api/chat/attachments/v1');
      final now = c.read(voicePlaybackProvider);
      expect(now.state, PlayState.stopped, reason: 'nothing plays: the button shows «play» again');
      expect(now.failure, tr('appshell.chat.voice_failed'));
      expect(c.read(mediaCacheProvider).fileOf('/api/chat/attachments/v1').existsSync(), isFalse, reason: 'a broken copy is not kept');
      r.playback.refuse = false;
      await n.toggle('/api/chat/attachments/v1');
      expect(api.downloads['/api/chat/attachments/v1'], 2);
      expect(c.read(voicePlaybackProvider).isPlaying('/api/chat/attachments/v1'), isTrue);
    });

    test('pressing another voice stops the first; the speed is kept for the next voice', () async {
      final n = c.read(voicePlaybackProvider.notifier);
      await n.toggle('/api/chat/attachments/v1');
      expect(c.read(voicePlaybackProvider).isPlaying('/api/chat/attachments/v1'), isTrue);
      await n.cycleSpeed();
      expect(c.read(voicePlaybackProvider).speed, 1.5);
      await n.toggle('/api/chat/attachments/v2');
      expect(c.read(voicePlaybackProvider).isPlaying('/api/chat/attachments/v2'), isTrue);
      expect(r.playback.log, <String>['play v1 from 0 x1.0', 'speed 1.5', 'stop', 'play v2 from 0 x1.5']);
    });

    test('the speeds go 1x, 1.5x, 2x and round again', () async {
      final n = c.read(voicePlaybackProvider.notifier);
      final seen = <double>[];
      for (var i = 0; i < 4; i++) {
        await n.cycleSpeed();
        seen.add(c.read(voicePlaybackProvider).speed);
      }
      expect(seen, <double>[1.5, 2, 1, 1.5]);
    });

    test('dragging the wave jumps to that place', () async {
      final n = c.read(voicePlaybackProvider.notifier);
      await n.toggle('/api/chat/attachments/v1');
      await n.seek('/api/chat/attachments/v1', 0.5, const Duration(seconds: 10));
      expect(r.playback.log.last, 'seek 5000');
      expect(c.read(voicePlaybackProvider).position, const Duration(seconds: 5));
      await n.seek('/api/chat/attachments/v1', 7, const Duration(seconds: 10));
      expect(r.playback.log.last, 'seek 10000', reason: 'past the end is the end');
    });

    test('stop clears the player', () async {
      final n = c.read(voicePlaybackProvider.notifier);
      await n.toggle('/api/chat/attachments/v1');
      await n.stop();
      expect(c.read(voicePlaybackProvider).url, isNull);
      expect(c.read(voicePlaybackProvider).state, PlayState.stopped);
    });
  });

  group('emoji', () {
    test('one to three emoji alone are "large"; a word, or more, is not', () {
      expect(emojiOnlyCount('😀'), 1);
      expect(emojiOnlyCount(' 😀😂 '), 2);
      expect(emojiOnlyCount('👍🏽'), 1, reason: 'a skin tone is part of the emoji');
      expect(emojiOnlyCount('👨‍👩‍👧'), 1, reason: 'a joined family is one');
      expect(emojiOnlyCount('❤️'), 1);
      expect(emojiOnlyCount('😀😀😀😀'), isNull);
      expect(emojiOnlyCount('مرحبا 😀'), isNull);
      expect(emojiOnlyCount('1'), isNull);
      expect(emojiOnlyCount(''), isNull);
      expect(emojiOnlyCount(null), isNull);
    });

    test('a Zaki sticker is its code and nothing else, and a known one', () {
      expect(wholeZakiId(':zaki_smile:'), 'smile');
      expect(wholeZakiId('  :zaki_clap: '), 'clap');
      expect(wholeZakiId(':zaki_nothing_here:'), isNull);
      expect(wholeZakiId('hi :zaki_smile:'), isNull);
      expect(wholeZakiId(null), isNull);
      expect(zakiCode('fire'), ':zaki_fire:');
      expect(zakiPath('fire'), '/brand/zaki-emojis/fire.webp');
    });

    test('every group of the picker has emoji, and no emoji is listed twice in a group', () {
      for (final g in emojiGroups) {
        expect(g, isNotEmpty);
        expect(g.toSet().length, g.length);
      }
    });
  });

  group('sizes and names', () {
    test('a size is written in the site\'s units', () {
      expect(fmtSize(0), '0 ${'بايت'}');
      expect(fmtSize(512), '512 بايت');
      expect(fmtSize(1536), '2 كيلوبايت');
      expect(fmtSize(1572864), '1.5 ميغابايت');
      expect(fmtSize(null), '');
      expect(fmtSize(-1), '');
    });

    test('a file is opened by its ending', () {
      expect(extensionOf('عرض سعر.pdf'), '.pdf');
      expect(extensionOf('a.tar.gz'), '.gz');
      expect(extensionOf('noext'), '');
      expect(extensionOf('.hidden'), '');
      expect(extensionOf('trailing.'), '');
    });
  });
}
