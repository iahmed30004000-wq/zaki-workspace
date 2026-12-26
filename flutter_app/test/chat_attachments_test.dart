import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/gestures.dart' show kLongPressTimeout;
import 'package:flutter/services.dart' show SystemChrome;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zaki_workspace/src/app.dart';
import 'package:zaki_workspace/src/chat/album_layout.dart';
import 'package:zaki_workspace/src/chat/chat_state.dart' show outboxProvider;
import 'package:zaki_workspace/src/chat/local_file.dart';
import 'package:zaki_workspace/src/chat/platform.dart';
import 'package:zaki_workspace/src/chat/ui/attachments.dart';
import 'package:zaki_workspace/src/chat/ui/bubble.dart' show BubbleMetrics;
import 'package:zaki_workspace/src/chat/ui/media_viewer.dart';
import 'package:zaki_workspace/src/theme/glass.dart';
import 'package:zaki_workspace/src/i18n/i18n.dart';
import 'package:zaki_workspace/src/net/api_result.dart' show ApiFailure, failureOf, offlineFailure;
import 'package:zaki_workspace/src/theme/palettes.g.dart' show zkThemes;
import 'package:zaki_workspace/src/theme/zk_theme.dart' show themeKeyProvider;

import 'support/chat_fixtures.dart';
import 'support/fakes.dart';
import 'support/platform_fakes.dart';

final Uint8List tinyPng = Uint8List.fromList(<int>[137,80,78,71,13,10,26,10,0,0,0,13,73,72,68,82,0,0,0,1,0,0,0,1,8,6,0,0,0,31,21,196,137,0,0,0,13,73,68,65,84,120,218,99,252,207,192,80,15,0,4,133,1,128,132,169,140,33,0,0,0,0,73,69,78,68,174,66,96,130]);

Map<String, dynamic> att(String id, {String kind = 'IMAGE', String mime = 'image/png', String name = 'x.png', int w = 800, int h = 600, int? durationMs, List<int>? peaks, bool round = false, int size = 2048}) => <String, dynamic>{
      'id': id,
      'kind': kind,
      'name': name,
      'mime': mime,
      'size': size,
      'width': w,
      'height': h,
      'durationMs': ?durationMs,
      'peaks': ?peaks,
      if (round) 'round': true,
      'url': '/api/chat/attachments/$id',
    };

class Screen {
  Screen(this.api, this.server, this.r);
  final FakeApi api;
  final FakeChatServer server;
  final Rig r;
}

Future<Screen> openChat(WidgetTester tester, {List<Map<String, dynamic>> messages = const <Map<String, dynamic>>[], Map<String, Uint8List> bytes = const <String, Uint8List>{}, FakePicker? picker, FakeRecorder? recorder, FakeOpener? opener, List<Override> extra = const <Override>[]}) async {
  final api = FakeApi(signedIn: true);
  final server = FakeChatServer(api);
  server.rows = <Map<String, dynamic>>[row('dm1', title: 'سارة')];
  server.messages['dm1'] = <Map<String, dynamic>>[...messages];
  server.header('dm1');
  api.bytes = <String, Uint8List>{...bytes};
  final r = rig(api: api, picker: picker, recorder: recorder, opener: opener);
  tester.view.physicalSize = const Size(800, 1600);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(overrides: <Override>[...r.overrides, ...extra], child: const ZakiApp()));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const ValueKey<String>('dm1')));
  await tester.pumpAndSettle();
  return Screen(api, server, r);
}

Future<void> idle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

LocalFile photo(String name, {int size = 5000}) => LocalFile(path: '/cache/$name', name: name, kind: 'IMAGE', size: size, mime: 'image/jpeg');

/// The phone's status bar, 24 high: a test that asks what lies under it needs one (the test view has none).
const double statusBar = 24;

void withStatusBar(WidgetTester tester) {
  final top = FakeViewPadding(top: statusBar * tester.view.devicePixelRatio);
  tester.view.padding = top;
  tester.view.viewPadding = top;
  addTearDown(tester.view.resetPadding);
  addTearDown(tester.view.resetViewPadding);
}

void main() {
  group('pictures and videos of a message', () {
    testWidgets('on a computer with no camera (the Windows app) the attach sheet offers the gallery and files, not the camera, the video or the round video', (tester) async {
      await openChat(tester, extra: <Override>[cameraOfferedProvider.overrideWithValue(false)]);
      await tester.tap(find.byKey(const Key('composer-attach')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('attach-gallery')), findsOneWidget);
      expect(find.byKey(const Key('attach-file')), findsOneWidget);
      for (final k in <String>['attach-camera', 'attach-video', 'attach-round']) {
        expect(find.byKey(Key(k)), findsNothing, reason: k);
      }
    });

    testWidgets('on the phone (and in these tests) all five rows are there', (tester) async {
      await openChat(tester);
      await tester.tap(find.byKey(const Key('composer-attach')));
      await tester.pumpAndSettle();
      for (final k in <String>['attach-gallery', 'attach-camera', 'attach-video', 'attach-round', 'attach-file']) {
        expect(find.byKey(Key(k)), findsOneWidget, reason: k);
      }
    });

    testWidgets('three pictures are ONE mosaic in the site\'s shape, the time on its corner (the message has no words)', (tester) async {
      await openChat(tester, messages: <Map<String, dynamic>>[
        msg('p1', body: '', mine: true, status: 'sent', extra: <String, dynamic>{'attachments': <Object>[att('a1'), att('a2', w: 600, h: 800), att('a3', w: 100, h: 100)]}),
      ], bytes: <String, Uint8List>{for (final id in <String>['a1', 'a2', 'a3']) '/api/chat/attachments/$id': tinyPng});
      expect(find.byKey(const Key('album')), findsOneWidget);
      // the room inside a bubble on a 400 px screen: 85% of the row, less the padding and the hairline (300)
      final expected = layoutAlbum(const <AlbumSize>[AlbumSize(800, 600), AlbumSize(600, 800), AlbumSize(100, 100)], width: 300);
      final box = tester.getSize(find.byKey(const Key('album')));
      expect(box.width, expected.width.toDouble());
      expect(box.height, expected.height.toDouble());
      for (var i = 0; i < 3; i++) {
        expect(find.byKey(Key('album-cell-$i')), findsOneWidget);
        expect(tester.getSize(find.byKey(Key('album-cell-$i'))), Size(expected.cells[i].width.toDouble(), expected.cells[i].height.toDouble()));
      }
      // the first picture sits at the INLINE START — the right edge of the box in Arabic
      expect(tester.getTopRight(find.byKey(const Key('album-cell-0'))).dx, tester.getTopRight(find.byKey(const Key('album'))).dx);
      expect(find.descendant(of: find.byKey(const Key('album')), matching: find.textContaining(':')), findsOneWidget, reason: 'the time is drawn on the mosaic');
    });

    testWidgets('a picture is fetched once to the phone and decoded no bigger than its cell', (tester) async {
      final s = await openChat(tester, messages: <Map<String, dynamic>>[
        msg('p1', body: 'شوفي', extra: <String, dynamic>{'attachments': <Object>[att('a1')]}),
      ], bytes: <String, Uint8List>{'/api/chat/attachments/a1': tinyPng});
      await idle(tester);
      expect(s.api.downloads['/api/chat/attachments/a1'], 1);
      final image = tester.widget<Image>(find.descendant(of: find.byKey(const Key('album-cell-0')), matching: find.byType(Image)));
      expect((image.image as ResizeImage).width, isNotNull, reason: 'a 15 MB photo must not be decoded whole into a 300 px cell');
      expect(find.text('شوفي', findRichText: true), findsNothing); // the caption is a RichText with a gap for the time
      expect(find.textContaining('شوفي', findRichText: true), findsOneWidget);
    });

    testWidgets('a picture that cannot be had shows a quiet retry, and tapping tries again', (tester) async {
      final s = await openChat(tester, messages: <Map<String, dynamic>>[
        msg('p1', body: '', extra: <String, dynamic>{'attachments': <Object>[att('a1')]}),
      ]);
      await idle(tester);
      expect(find.byKey(const Key('thumb-retry')), findsOneWidget);
      expect(s.api.downloads['/api/chat/attachments/a1'], 1);
      s.api.bytes['/api/chat/attachments/a1'] = tinyPng;
      await tester.tap(find.byKey(const Key('thumb-retry')));
      await idle(tester);
      expect(find.byKey(const Key('thumb-retry')), findsNothing);
      expect(s.api.downloads['/api/chat/attachments/a1'], 2);
    });

    testWidgets('tapping a picture opens the viewer at that picture; it pages through the message and closes', (tester) async {
      await openChat(tester, messages: <Map<String, dynamic>>[
        msg('p1', body: '', extra: <String, dynamic>{'attachments': <Object>[att('a1'), att('a2')]}),
      ], bytes: <String, Uint8List>{'/api/chat/attachments/a1': tinyPng, '/api/chat/attachments/a2': tinyPng});
      withStatusBar(tester);
      await tester.tap(find.byKey(const Key('album-cell-1')));
      await tester.pumpAndSettle();
      expect(find.byType(MediaViewer), findsOneWidget);
      expect(find.text(tr('chatalb.position', {'n': '2', 'total': '2'})), findsOneWidget);
      // no bar hides the top of the picture: the way out is round glass and where the picture stands is a glass pill, floating over it
      expect(find.descendant(of: find.byType(MediaViewer), matching: find.byType(AppBar)), findsNothing);
      expect(tester.widget(find.byKey(const Key('viewer-close'))), isA<GlassButton>());
      expect(tester.widget(find.byKey(const Key('viewer-position'))), isA<Glass>());
      expect(find.descendant(of: find.byKey(const Key('viewer-position')), matching: find.text(tr('chatalb.position', {'n': '2', 'total': '2'}))), findsOneWidget);
      expect(tester.getRect(find.byKey(const Key('viewer-close'))).top, greaterThanOrEqualTo(statusBar), reason: 'under the phone\'s status bar');
      await tester.tap(find.byKey(const Key('viewer-close')));
      await tester.pumpAndSettle();
      expect(find.byType(MediaViewer), findsNothing);
    });

    testWidgets('over a picture the phone\'s clock and battery are light, in a light theme too, and where the picture stands names the page', (tester) async {
      await openChat(tester, messages: <Map<String, dynamic>>[
        msg('p1', body: '', extra: <String, dynamic>{'attachments': <Object>[att('a1'), att('a2')]}),
      ], bytes: <String, Uint8List>{'/api/chat/attachments/a1': tinyPng, '/api/chat/attachments/a2': tinyPng});
      withStatusBar(tester);
      ProviderScope.containerOf(tester.element(find.byType(ZakiApp))).read(themeKeyProvider.notifier).follow('tg-day');
      await tester.pumpAndSettle();
      expect(SystemChrome.latestStyle?.statusBarIconBrightness, Brightness.dark, reason: 'a light theme: dark over the conversation');
      final semantics = tester.ensureSemantics();
      await tester.tap(find.byKey(const Key('album-cell-1')));
      await tester.pumpAndSettle();
      expect(SystemChrome.latestStyle?.statusBarIconBrightness, Brightness.light, reason: 'the scrim under the picture is dark in every theme');
      expect(SystemChrome.latestStyle?.statusBarColor, Colors.transparent);
      // a picture that reaches the top (a phone's screenshot) could be as light as the clock: a band of the scrim lies under it, exactly the
      // status bar, above the picture and under the glass (the independent review of 7f: white on a white screenshot)
      final band = find.byKey(const Key('viewer-status-scrim'));
      expect(tester.getRect(band), Rect.fromLTWH(0, 0, tester.view.physicalSize.width / tester.view.devicePixelRatio, statusBar));
      final scrim = zkThemes.firstWhere((t) => t.key == 'tg-day').colors.scrim;
      expect(tester.widget<ColoredBox>(band).color, scrim.withValues(alpha: MediaViewer.statusScrim));
      expect(find.ancestor(of: band, matching: find.byType(IgnorePointer)), findsWidgets, reason: 'it takes no touch from the picture');
      final where = tr('chatalb.position', {'n': '2', 'total': '2'});
      expect(tester.getSemantics(find.text(where)), isSemantics(isHeader: true, namesRoute: true, label: where));
      await tester.tap(find.byKey(const Key('viewer-close')));
      await tester.pumpAndSettle();
      expect(SystemChrome.latestStyle?.statusBarIconBrightness, Brightness.dark, reason: 'back over the conversation');
      semantics.dispose();
    });

    test('the band keeps the light clock at 4.5:1 over a white picture in all eight themes, and over a black one', () {
      double lum(Color x) => luminanceOf(x.r, x.g, x.b);
      for (final t in zkThemes) {
        final scrim = t.colors.scrim.withValues(alpha: MediaViewer.statusScrim);
        for (final picture in <Color>[Colors.white, Colors.black]) {
          final under = Color.alphaBlend(scrim, picture);
          expect(contrastOf(lum(Colors.white), lum(under)), greaterThanOrEqualTo(4.5), reason: '${t.key}: the clock over $picture');
        }
      }
    });

    testWidgets('where the computer plays no video in the app (Windows) the viewer shows one big play button that hands the video to the computer\'s own player', (tester) async {
      final opener = FakeOpener();
      await openChat(
        tester,
        opener: opener,
        extra: <Override>[videoInAppProvider.overrideWithValue(false)],
        messages: <Map<String, dynamic>>[
          msg('v1', body: '', extra: <String, dynamic>{'attachments': <Object>[att('v1a', kind: 'VIDEO', mime: 'video/mp4', name: 'v.mp4', durationMs: 65000)]}),
        ],
        bytes: <String, Uint8List>{'/api/chat/attachments/v1a': Uint8List.fromList(<int>[0, 0, 0, 24, 102, 116, 121, 112])},
      );
      await tester.tap(find.text('1:05'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('viewer-play-outside')), findsOneWidget);
      expect(opener.opened, isEmpty, reason: 'nothing opens by itself');
      await tester.tap(find.byKey(const Key('viewer-play-outside')));
      await tester.pumpAndSettle();
      expect(opener.opened, hasLength(1));
      expect(opener.opened.single, endsWith('.mp4'));
      expect(find.byKey(const Key('viewer-no-player')), findsNothing);

      opener.answer = false;
      await tester.tap(find.byKey(const Key('viewer-play-outside')));
      await tester.pumpAndSettle();
      expect(find.text(tr('appshell.chat.file_open_failed')), findsOneWidget);
    });

    testWidgets('a video is a still tile with the play mark and its length; a round video is a circle', (tester) async {
      await openChat(tester, messages: <Map<String, dynamic>>[
        msg('v1', body: '', extra: <String, dynamic>{'attachments': <Object>[att('v1a', kind: 'VIDEO', mime: 'video/mp4', name: 'v.mp4', durationMs: 65000)]}),
        msg('v2', body: '', extra: <String, dynamic>{'attachments': <Object>[att('v2a', kind: 'VIDEO', mime: 'video/mp4', name: 'n.mp4', durationMs: 20000, round: true)]}),
      ]);
      expect(find.text('1:05'), findsOneWidget);
      expect(find.byIcon(Icons.play_arrow_rounded), findsNWidgets(2));
      expect(tester.getSize(find.byKey(const Key('round-video'))), const Size(RoundVideo.size, RoundVideo.size));
    });
  });

  group('words that are only emoji', () {
    testWidgets('one emoji alone is large; a sentence with an emoji is not; a Zaki sticker alone is its picture', (tester) async {
      await openChat(tester, messages: <Map<String, dynamic>>[
        msg('e1', body: '🎉', at: '2026-12-12T07:00:00.000Z'),
        msg('e2', body: 'تمام 😀', at: '2026-12-12T07:01:00.000Z'),
        msg('e3', body: ':zaki_smile:', at: '2026-12-12T07:02:00.000Z'),
      ]);
      double? sizeOf(String text) {
        double? found;
        tester.widget<RichText>(find.textContaining(text, findRichText: true)).text.visitChildren((span) {
          if (span is TextSpan && (span.text ?? '').contains(text)) found = span.style?.fontSize;
          return true;
        });
        return found;
      }

      expect(sizeOf('🎉'), 52);
      expect(sizeOf('تمام'), BubbleMetrics.text);
      expect(find.byKey(const Key('sticker-smile')), findsOneWidget);
      expect(find.textContaining(':zaki_smile:', findRichText: true), findsNothing, reason: 'the code is drawn as the picture, never as text');
    });
  });

  group('files and voice', () {
    testWidgets('a file is a line with its size; a tap fetches it once and hands it to the phone\'s apps', (tester) async {
      final s = await openChat(tester, messages: <Map<String, dynamic>>[
        msg('f1', body: '', extra: <String, dynamic>{'attachments': <Object>[att('f1a', kind: 'FILE', mime: 'application/pdf', name: 'عرض سعر.pdf', size: 2 * 1024 * 1024 + 300000)]}),
      ], bytes: <String, Uint8List>{'/api/chat/attachments/f1a': Uint8List.fromList(<int>[1, 2, 3])});
      expect(find.text('عرض سعر.pdf'), findsOneWidget);
      expect(find.text('2.3 ${tr('unit.megabyte')}'), findsOneWidget);
      await tester.tap(find.byKey(const Key('file-tile')));
      await idle(tester);
      expect(s.r.opener.opened.single, endsWith('.pdf'), reason: 'the phone opens a file by its ending');
      await tester.tap(find.byKey(const Key('file-tile')));
      await idle(tester);
      expect(s.api.downloads['/api/chat/attachments/f1a'], 1, reason: 'the second tap reads the copy on the phone');
      expect(s.r.opener.opened, hasLength(2));
    });

    testWidgets('no app opens it: the line says so, in words', (tester) async {
      final s = await openChat(tester, messages: <Map<String, dynamic>>[
        msg('f1', body: '', extra: <String, dynamic>{'attachments': <Object>[att('f1a', kind: 'FILE', mime: 'application/zip', name: 'a.zip')]}),
      ], bytes: <String, Uint8List>{'/api/chat/attachments/f1a': Uint8List.fromList(<int>[1])});
      s.r.opener.answer = false;
      await tester.tap(find.byKey(const Key('file-tile')));
      await idle(tester);
      expect(find.text(tr('appshell.chat.file_open_failed')), findsOneWidget);
    });

    testWidgets('a voice message: play, pause, the speed chip, and only one plays at a time', (tester) async {
      final s = await openChat(tester, messages: <Map<String, dynamic>>[
        msg('s1', body: '', extra: <String, dynamic>{'kind': 'VOICE', 'attachments': <Object>[att('va', kind: 'AUDIO', mime: 'audio/mp4', name: 'a.m4a', durationMs: 4000, peaks: <int>[10, 50, 90, 30])]}),
        msg('s2', body: '', extra: <String, dynamic>{'kind': 'VOICE', 'attachments': <Object>[att('vb', kind: 'AUDIO', mime: 'audio/mp4', name: 'b.m4a', durationMs: 9000, peaks: <int>[20, 40])]}),
      ], bytes: <String, Uint8List>{'/api/chat/attachments/va': Uint8List.fromList(<int>[1]), '/api/chat/attachments/vb': Uint8List.fromList(<int>[2])});
      final plays = find.byKey(const Key('voice-play'));
      expect(plays, findsNWidgets(2));
      expect(find.text('0:04'), findsOneWidget);
      expect(find.text('0:09'), findsOneWidget);
      // the newest message is index 0 of the list: the second voice is the FIRST in the tree
      final second = plays.first;
      final first = plays.last;
      await tester.tap(second);
      await idle(tester);
      expect(s.r.playback.log.last, 'play vb from 0 x1.0');
      s.r.playback.positionController.add(const Duration(seconds: 3));
      await idle(tester);
      expect(find.text('0:03'), findsOneWidget, reason: 'while it plays the clock shows where it is');
      await tester.tap(find.byKey(const Key('voice-speed')));
      await idle(tester);
      expect(s.r.playback.log.last, 'speed 1.5');
      await tester.tap(second);
      await idle(tester);
      expect(s.r.playback.log.last, 'pause');
      await tester.tap(second);
      await idle(tester);
      expect(s.r.playback.log.last, 'play vb from 3000 x1.5', reason: 'it goes on from where it stopped, at the speed chosen');
      await tester.tap(first);
      await idle(tester);
      expect(s.r.playback.log, containsAllInOrder(<String>['stop', 'play va from 0 x1.5']), reason: 'another voice stops the first');
    });

    testWidgets('the end of a voice message resets the player', (tester) async {
      final s = await openChat(tester, messages: <Map<String, dynamic>>[
        msg('s1', body: '', extra: <String, dynamic>{'kind': 'VOICE', 'attachments': <Object>[att('va', kind: 'AUDIO', mime: 'audio/mp4', name: 'a.m4a', durationMs: 4000, peaks: <int>[10, 50])]}),
      ], bytes: <String, Uint8List>{'/api/chat/attachments/va': Uint8List.fromList(<int>[1])});
      await tester.tap(find.byKey(const Key('voice-play')));
      await idle(tester);
      expect(find.byIcon(Icons.pause_rounded), findsOneWidget);
      s.r.playback.completedController.add(null);
      await idle(tester);
      expect(find.byIcon(Icons.play_arrow_rounded), findsOneWidget);
      expect(find.text('0:04'), findsOneWidget);
    });

    // the owner's phone (13/12): one note said only «ما قدرنا نشغّل الرسالة الصوتية», with nothing to tell a lost file from a lost line
    testWidgets('a voice message whose file the server cannot give says so — a lost file, not a lost line — and plays nothing', (tester) async {
      final s = await openChat(tester, messages: <Map<String, dynamic>>[
        msg('s1', body: '', extra: <String, dynamic>{'kind': 'VOICE', 'attachments': <Object>[att('va', kind: 'AUDIO', mime: 'audio/mp4', name: 'a.m4a', durationMs: 4000)]}),
      ]);
      await tester.tap(find.byKey(const Key('voice-play')));
      await idle(tester);
      // the attachment door answers a bare 404 for a file it cannot give: its bytes are not on the server, or it is not this person's to read
      expect(find.text(tr('chat.f.not_found')), findsOneWidget);
      expect(find.text(tr('appshell.chat.voice_failed')), findsNothing, reason: 'never the blank sentence');
      expect(s.r.playback.log.where((l) => l.startsWith('play')), isEmpty);
      expect(find.byIcon(Icons.play_arrow_rounded), findsOneWidget, reason: 'the button is back on «play»: a tap tries again');
    });

    testWidgets('no line: the voice message says so after one more try, and a tap once the line is back plays it', (tester) async {
      final s = await openChat(tester, messages: <Map<String, dynamic>>[
        msg('s1', body: '', extra: <String, dynamic>{'kind': 'VOICE', 'attachments': <Object>[att('va', kind: 'AUDIO', mime: 'audio/mp4', name: 'a.m4a', durationMs: 4000, peaks: <int>[10, 50])]}),
      ], bytes: <String, Uint8List>{'/api/chat/attachments/va': Uint8List.fromList(<int>[1])});
      s.api.downloadRefusals['/api/chat/attachments/va'] = <ApiFailure>[offlineFailure('appshell.net.offline'), offlineFailure('appshell.net.offline')];
      await tester.tap(find.byKey(const Key('voice-play')));
      await idle(tester);
      expect(find.text(tr('appshell.net.offline')), findsOneWidget);
      expect(s.api.downloads['/api/chat/attachments/va'], 2, reason: 'a broken line is tried once more before it is said');
      expect(s.r.playback.log.where((l) => l.startsWith('play')), isEmpty);
      await tester.tap(find.byKey(const Key('voice-play')));
      await idle(tester);
      expect(s.r.playback.log.last, 'play va from 0 x1.0');
      expect(find.text(tr('appshell.net.offline')), findsNothing, reason: 'the sentence goes with the try that failed');
    });

    testWidgets('the phone\'s player refuses the file: the tile says so, the button is back on «play», and the next tap fetches it again', (tester) async {
      final s = await openChat(tester, messages: <Map<String, dynamic>>[
        msg('s1', body: '', extra: <String, dynamic>{'kind': 'VOICE', 'attachments': <Object>[att('va', kind: 'AUDIO', mime: 'audio/mp4', name: 'a.m4a', durationMs: 4000, peaks: <int>[10, 50])]}),
      ], bytes: <String, Uint8List>{'/api/chat/attachments/va': Uint8List.fromList(<int>[1])});
      s.r.playback.refuse = true;
      await tester.tap(find.byKey(const Key('voice-play')));
      await idle(tester);
      expect(s.r.playback.log.last, startsWith('refused'));
      expect(find.text(tr('appshell.chat.voice_failed')), findsOneWidget);
      expect(find.byIcon(Icons.play_arrow_rounded), findsOneWidget, reason: 'never left on «pause» with nothing playing');
      s.r.playback.refuse = false;
      await tester.tap(find.byKey(const Key('voice-play')));
      await idle(tester);
      expect(s.api.downloads['/api/chat/attachments/va'], 2, reason: 'the copy the player refused is not played again: it is fetched anew');
      expect(s.r.playback.log.last, 'play va from 0 x1.0');
    });

    testWidgets('a quiet voice keeps its shape: its wave is drawn against its own loudest moment', (tester) async {
      await openChat(tester, messages: <Map<String, dynamic>>[
        msg('s1', body: '', extra: <String, dynamic>{'kind': 'VOICE', 'attachments': <Object>[att('va', kind: 'AUDIO', mime: 'audio/mp4', name: 'a.m4a', durationMs: 4000, peaks: <int>[2, 6, 12, 6, 3])]}),
      ]);
      final painter = tester.widget<CustomPaint>(find.byWidgetPredicate((w) => w is CustomPaint && w.painter is WavePainter)).painter! as WavePainter;
      expect(painter.bars.reduce((a, b) => a > b ? a : b), 100, reason: 'the loudest moment fills the height');
      expect(painter.bars.reduce((a, b) => a < b ? a : b), greaterThan(0), reason: 'and the quietest is still seen');
    });

    // the owner's phone (13/12): his own note showed a row of dots, read as a broken player
    testWidgets('a voice with no wave stored is one plain line, never a row of dots', (tester) async {
      await openChat(tester, messages: <Map<String, dynamic>>[
        msg('s1', body: '', extra: <String, dynamic>{'kind': 'VOICE', 'attachments': <Object>[att('va', kind: 'AUDIO', mime: 'audio/mp4', name: 'a.m4a', durationMs: 4000, peaks: <int>[0, 0, 0, 0])]}),
        msg('s2', body: '', extra: <String, dynamic>{'kind': 'VOICE', 'attachments': <Object>[att('vb', kind: 'AUDIO', mime: 'audio/mp4', name: 'b.m4a', durationMs: 3000)]}),
      ]);
      final waves = find.byWidgetPredicate((w) => w is CustomPaint && w.painter is WavePainter);
      expect(waves, findsNWidgets(2));
      for (final wave in waves.evaluate()) {
        final box = wave.renderObject!;
        expect(box, paints..line(), reason: 'one line');
        expect(box, paintsExactlyCountTimes(#drawRRect, 0), reason: 'no dots');
      }
    });
  });

  group('writing: files, voice, emoji', () {
    Future<void> attach(WidgetTester tester, String choice) async {
      await tester.tap(find.byKey(const Key('composer-attach')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(Key('attach-$choice')));
      await tester.pumpAndSettle();
    }

    testWidgets('the picked pictures wait in a tray (removable); one send uploads them and ONE message claims them', (tester) async {
      final picker = FakePicker()..gallery = <LocalFile>[photo('a.jpg'), photo('b.jpg'), photo('c.jpg')];
      final s = await openChat(tester, picker: picker);
      await attach(tester, 'gallery');
      expect(picker.asked.single, 'gallery:10');
      expect(find.byKey(const Key('composer-tray')), findsOneWidget);
      expect(find.byKey(const Key('tray-remove-2')), findsOneWidget);
      await tester.tap(find.byKey(const Key('tray-remove-1')));
      await tester.pump();
      expect(find.byKey(const Key('tray-remove-2')), findsNothing);
      expect(find.byKey(const Key('composer-send')), findsOneWidget, reason: 'files alone are enough to send');
      await tester.enterText(find.byKey(const Key('composer-field')), 'شوفي');
      await tester.pump();
      await tester.tap(find.byKey(const Key('composer-send')));
      await idle(tester);
      expect(find.byKey(const Key('composer-tray')), findsNothing, reason: 'the tray is emptied by the send');
      expect(s.api.uploads.map((u) => u.fileName), <String>['a.jpg', 'c.jpg']);
      expect(s.server.sendBodies.single['attachmentIds'], <String>['up1', 'up2']);
      expect(s.server.sendBodies.single['body'], 'شوفي');
    });

    testWidgets('the person leaves the conversation while the picker is open: the refusal is still said, once, on the page he is on, and nothing throws (the toast asked a page that was gone)', (tester) async {
      final answer = Completer<List<LocalFile>>();
      final picker = _SlowPicker(answer.future);
      await openChat(tester, picker: picker);
      await tester.tap(find.byKey(const Key('composer-attach')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('attach-gallery')));
      await tester.pump();
      // back to the list while the phone's picker is still open
      await tester.tap(find.byKey(const Key('conv-back')));
      await tester.pumpAndSettle();
      answer.complete(<LocalFile>[photo('big.jpg', size: 16 * 1024 * 1024)]);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'it asked ScaffoldMessenger of a deactivated page');
      expect(find.text(tr('chat.f.image_too_large')), findsOneWidget, reason: 'the refusal of a file he chose is said on the page he is on (the policy of step 7h)');
    });

    testWidgets('a file the site would refuse is named at once and never enters the tray', (tester) async {
      final picker = FakePicker()..gallery = <LocalFile>[photo('big.jpg', size: 16 * 1024 * 1024)];
      await openChat(tester, picker: picker);
      await attach(tester, 'gallery');
      expect(find.text(tr('chat.f.image_too_large')), findsOneWidget);
      expect(find.byKey(const Key('composer-tray')), findsNothing);
    });

    testWidgets('only ten files fit in one message', (tester) async {
      final picker = FakePicker()..gallery = <LocalFile>[for (var i = 0; i < 10; i++) photo('p$i.jpg')];
      await openChat(tester, picker: picker);
      await attach(tester, 'gallery');
      expect(find.byKey(const Key('tray-remove-0')), findsOneWidget, reason: 'the tray holds them (it scrolls: only the first are on screen)');
      await tester.tap(find.byKey(const Key('composer-attach')));
      await tester.pumpAndSettle();
      expect(find.text(tr('chatc.too_many_files')), findsOneWidget, reason: 'no room is told before the sheet opens');
      expect(find.byKey(const Key('attach-gallery')), findsNothing);
    });

    testWidgets('the camera and the file picker feed the same tray', (tester) async {
      final picker = FakePicker()
        ..photo = photo('cam.jpg')
        ..files = <LocalFile>[const LocalFile(path: '/cache/a.pdf', name: 'a.pdf', kind: 'FILE', size: 100)];
      await openChat(tester, picker: picker);
      await attach(tester, 'camera');
      await attach(tester, 'file');
      expect(picker.asked, <String>['photo', 'files:9']);
      expect(find.byKey(const Key('tray-remove-1')), findsOneWidget);
    });

    testWidgets('the round video from the camera goes up as VIDEO_NOTE', (tester) async {
      final picker = FakePicker()..round = const LocalFile(path: '/cache/r.mp4', name: 'r.mp4', kind: 'VIDEO_NOTE', size: 2000, mime: 'video/mp4');
      final s = await openChat(tester, picker: picker);
      await attach(tester, 'round');
      expect(picker.asked, <String>['round']);
      expect(find.byKey(const Key('tray-remove-0')), findsOneWidget);
      await tester.tap(find.byKey(const Key('composer-send')));
      await idle(tester);
      expect(s.api.uploads.single.fields['kind'], 'VIDEO_NOTE');
    });

    testWidgets('hold the microphone, let go: the voice goes up as VOICE with its length and wave, and the message is a voice message', (tester) async {
      final s = await openChat(tester);
      final mic = find.byKey(const Key('composer-mic'));
      final g = await tester.startGesture(tester.getCenter(mic));
      await tester.pump(kLongPressTimeout + const Duration(milliseconds: 50));
      expect(find.byKey(const Key('recording-bar')), findsOneWidget);
      expect(find.byKey(const Key('composer-attach')), findsNothing, reason: '«+» steps aside while recording; the mic stays under the finger');
      expect(find.byKey(const Key('composer-mic')), findsOneWidget);
      expect(s.r.recorder.log, <String>['start']);
      // a real second passes while recording (the stopwatch is the clock of the recording)
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 1100)));
      await tester.pump(const Duration(milliseconds: 250));
      await g.up();
      await idle(tester);
      expect(s.r.recorder.log, <String>['start', 'stop']);
      expect(s.api.uploads.single.fields['kind'], 'VOICE');
      expect(s.api.uploads.single.fields['durationMs'], '3000');
      expect(s.api.uploads.single.fields['peaks'], '[10,60,90]');
      expect(s.server.sendBodies.single['voice'], true);
      expect(find.byKey(const Key('recording-bar')), findsNothing);
    });

    testWidgets('a TAP on the mic starts a locked take (the site\'s mobile composer): «إلغاء», the pause above the circle that sends; «إلغاء» throws it away, nothing is sent', (tester) async {
      final s = await openChat(tester);
      await tester.tap(find.byKey(const Key('composer-mic')));
      await tester.pump();
      expect(s.r.recorder.log, <String>['start']);
      expect(find.byKey(const Key('recording-bar')), findsOneWidget);
      expect(find.descendant(of: find.byKey(const Key('rec-cancel')), matching: find.text(tr('tgvoice.cancel'))), findsOneWidget);
      expect(find.byKey(const Key('rec-pause')), findsOneWidget);
      expect(find.byKey(const Key('rec-send')), findsOneWidget);
      expect(find.byKey(const Key('composer-mic')), findsNothing, reason: 'the send circle took the mic\'s place');
      await tester.tap(find.byKey(const Key('rec-cancel')));
      await tester.pump();
      expect(find.text(tr('tgvoice.cancelling')), findsOneWidget, reason: 'the bin\'s lid is open for a moment');
      await tester.pump(const Duration(seconds: 1));
      await idle(tester);
      expect(s.r.recorder.log, <String>['start', 'cancel']);
      expect(s.api.uploads, isEmpty);
      expect(find.byKey(const Key('composer-mic')), findsOneWidget);
    });

    testWidgets('pausing shows what was said so far to listen to (bin · player · «go on» above the send circle); going on records more; send sends the take', (tester) async {
      final s = await openChat(tester);
      await tester.tap(find.byKey(const Key('composer-mic')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('rec-pause')));
      await tester.pump();
      expect(s.r.recorder.log, <String>['start', 'pause']);
      expect(find.byKey(const Key('take-player')), findsOneWidget);
      expect(find.byKey(const Key('take-trash')), findsOneWidget);
      expect(find.byKey(const Key('take-resume')), findsOneWidget);
      await tester.tap(find.byKey(const Key('take-resume')));
      await tester.pump();
      expect(find.byKey(const Key('take-player')), findsNothing);
      expect(find.byKey(const Key('rec-pause')), findsOneWidget);
      expect(s.r.recorder.log, <String>['start', 'pause', 'resume']);
      // a real second passes (the stopwatch is the clock of the take), then it is paused again and sent from the preview
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 1000)));
      await tester.pump(const Duration(milliseconds: 250));
      await tester.tap(find.byKey(const Key('rec-pause')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('rec-send')));
      await idle(tester);
      expect(s.r.recorder.log, <String>['start', 'pause', 'resume', 'pause', 'stop']);
      expect(s.api.uploads.single.fields['kind'], 'VOICE');
    });

    testWidgets('the bin of a paused take throws it away', (tester) async {
      final s = await openChat(tester);
      await tester.tap(find.byKey(const Key('composer-mic')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('rec-pause')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('take-trash')));
      await tester.pump(const Duration(seconds: 1));
      await idle(tester);
      expect(s.r.recorder.log.last, 'cancel');
      expect(s.api.uploads, isEmpty);
    });

    testWidgets('a phone that cannot join the pieces has no «go on»: a pause is the end of the take, and it can only be sent or thrown away', (tester) async {
      final recorder = FakeRecorder()..canContinue = false;
      await openChat(tester, recorder: recorder);
      await tester.tap(find.byKey(const Key('composer-mic')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('rec-pause')));
      await tester.pump();
      expect(find.byKey(const Key('take-player')), findsOneWidget);
      expect(find.byKey(const Key('take-resume')), findsNothing);
    });

    testWidgets('sliding up while holding locks the take: the finger may let go and it goes on', (tester) async {
      final s = await openChat(tester);
      final g = await tester.startGesture(tester.getCenter(find.byKey(const Key('composer-mic'))));
      await tester.pump(kLongPressTimeout + const Duration(milliseconds: 50));
      await g.moveBy(const Offset(0, -120));
      await tester.pump();
      await g.up();
      await tester.pump();
      expect(find.byKey(const Key('rec-send')), findsOneWidget, reason: 'locked: its own buttons stand there');
      expect(s.r.recorder.log, <String>['start']);
    });

    testWidgets('a hold under a second says it was too short: nothing is recorded or sent', (tester) async {
      final s = await openChat(tester);
      final g = await tester.startGesture(tester.getCenter(find.byKey(const Key('composer-mic'))));
      await tester.pump(kLongPressTimeout + const Duration(milliseconds: 50));
      await g.up(); // let go straight away: under a second
      await idle(tester);
      expect(s.r.recorder.log, <String>['start', 'cancel']);
      expect(find.text(tr('appshell.chat.rec.short')), findsOneWidget);
      expect(s.api.uploads, isEmpty);
    });

    testWidgets('sliding toward the text throws the recording away', (tester) async {
      final s = await openChat(tester);
      final g = await tester.startGesture(tester.getCenter(find.byKey(const Key('composer-mic'))));
      await tester.pump(kLongPressTimeout + const Duration(milliseconds: 50));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 1000)));
      // the row is the site's phone composer, left to right: the text box is at the start (left), the microphone at the end: toward the text is to the LEFT
      await g.moveBy(const Offset(-200, 0));
      await tester.pump();
      await g.up();
      await tester.pump(const Duration(seconds: 1));
      await idle(tester);
      expect(s.r.recorder.log, <String>['start', 'cancel']);
      expect(s.api.uploads, isEmpty);
    });

    testWidgets('a microphone the app may not use says so, and records nothing', (tester) async {
      final recorder = FakeRecorder()..startAnswer = RecordStart.denied;
      await openChat(tester, recorder: recorder);
      final g = await tester.startGesture(tester.getCenter(find.byKey(const Key('composer-mic'))));
      await tester.pump(kLongPressTimeout + const Duration(milliseconds: 50));
      await g.up();
      await idle(tester);
      expect(find.text(tr('appshell.chat.mic.denied')), findsOneWidget);
      expect(find.byKey(const Key('recording-bar')), findsNothing);
    });

    testWidgets('the first press asks for the microphone at the moment of use: a hold says «press again» once it is granted; a tap goes straight on to a locked take', (tester) async {
      final recorder = FakeRecorder()..startAnswers.addAll(<RecordStart>[RecordStart.granted]);
      final s = await openChat(tester, recorder: recorder);
      final g = await tester.startGesture(tester.getCenter(find.byKey(const Key('composer-mic'))));
      await tester.pump(kLongPressTimeout + const Duration(milliseconds: 50));
      await g.up();
      await idle(tester);
      expect(find.text(tr('appshell.chat.mic.granted')), findsOneWidget);
      expect(find.byKey(const Key('recording-bar')), findsNothing, reason: 'nothing records until they press again');
      expect(s.r.recorder.log, <String>['start']);
      // a tap: granted → started again at once, locked
      recorder.startAnswers.add(RecordStart.granted);
      await tester.pump(const Duration(seconds: 5));
      await tester.tap(find.byKey(const Key('composer-mic')));
      await idle(tester);
      expect(s.r.recorder.log, <String>['start', 'start', 'start']);
      expect(find.byKey(const Key('rec-send')), findsOneWidget);
      await tester.tap(find.byKey(const Key('rec-cancel')));
      await idle(tester);
    });

    testWidgets('holding: the red dot, the time «0:05,4», «السحب للإلغاء ‹» and the lock above the big circle; sliding up locks it', (tester) async {
      final recorder = FakeRecorder();
      await openChat(tester, recorder: recorder);
      final g = await tester.startGesture(tester.getCenter(find.byKey(const Key('composer-mic'))));
      await tester.pump(kLongPressTimeout + const Duration(milliseconds: 50));
      expect(find.byKey(const Key('recording-time')), findsOneWidget);
      expect(find.text(tr('tgvoice.slide_cancel')), findsOneWidget);
      expect(find.byKey(const Key('rec-lock-hint')), findsOneWidget, reason: 'the lock to slide up to');
      expect(find.text(tr('tgvoice.slide_lock')), findsOneWidget);
      recorder.hear(90);
      await tester.pump();
      await g.moveBy(const Offset(0, -120));
      await tester.pump();
      await g.up();
      await tester.pump();
      expect(find.byKey(const Key('rec-lock-hint')), findsNothing);
      expect(find.byKey(const Key('rec-cancel')), findsOneWidget, reason: 'locked: «إلغاء» stands where the hint was');
      await tester.tap(find.byKey(const Key('rec-cancel')));
      await tester.pump(const Duration(seconds: 1));
      await idle(tester);
    });

    testWidgets('the emoji panel: an emoji and a Zaki sticker go into the text', (tester) async {
      await openChat(tester);
      await tester.tap(find.byKey(const Key('composer-emoji')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('emoji-panel')), findsOneWidget);
      await tester.tap(find.byKey(const Key('emoji-😂')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('emoji-tab-1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('zaki-smile')));
      await tester.pump();
      expect(tester.widget<TextField>(find.byKey(const Key('composer-field'))).controller!.text, '😂:zaki_smile:');
    });

    testWidgets('the GIF tab lists mine and one tap sends one; a refusal is told and nothing waits', (tester) async {
      final s = await openChat(tester);
      s.server.gifsAnswer = <String, dynamic>{
        'saved': <Object>[<String, dynamic>{'savedId': 'sg1', 'name': 'a.gif', 'url': '/api/chat/attachments/ga', 'width': 100, 'height': 100}],
        'recent': <Object>[<String, dynamic>{'attachmentId': 'ra1', 'name': 'b.gif', 'url': '/api/chat/attachments/gb'}],
      };
      s.api.bytes['/api/chat/attachments/ga'] = tinyPng;
      s.api.bytes['/api/chat/attachments/gb'] = tinyPng;
      await tester.tap(find.byKey(const Key('composer-emoji')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('emoji-tab-2')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('gif-sg1')), findsOneWidget);
      expect(find.byKey(const Key('gif-ra1')), findsOneWidget);
      s.server.gifSendRefusal = failureOf(404, '{"error":"not_found","message":"gifs.e.not_found"}');
      await tester.tap(find.byKey(const Key('gif-sg1')));
      await idle(tester);
      expect(find.text(tr('gifs.send_failed')), findsOneWidget);
      expect(s.server.gifSends, isEmpty);
      s.server.gifSendRefusal = null;
      await tester.tap(find.byKey(const Key('gif-ra1')));
      await idle(tester);
      expect(s.server.gifSends.single['attachmentId'], 'ra1');
      expect(s.server.gifSends.single['conversationId'], 'dm1');
    });

    testWidgets('the GIF tab says when it cannot load, with a retry; and when there is none', (tester) async {
      final s = await openChat(tester);
      await tester.tap(find.byKey(const Key('composer-emoji')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('emoji-tab-2')));
      await tester.pumpAndSettle();
      expect(find.text(tr('gifs.load_failed')), findsOneWidget);
      s.server.gifsAnswer = <String, dynamic>{'saved': <Object>[], 'recent': <Object>[]};
      await tester.tap(find.byKey(const Key('gifs-retry')));
      await tester.pumpAndSettle();
      expect(find.text(tr('gifs.empty')), findsOneWidget);
    });
  });

  group('what is on its way', () {
    testWidgets('a message with files that waits for the network shows what was picked and a progress bar; the files stay for the retry', (tester) async {
      final picker = FakePicker()..gallery = <LocalFile>[photo('a.jpg')];
      final s = await openChat(tester, picker: picker);
      s.server.offline = true;
      await tester.tap(find.byKey(const Key('composer-attach')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('attach-gallery')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('composer-send')));
      await idle(tester);
      expect(find.byKey(const Key('pending-file-a.jpg')), findsOneWidget);
      expect(find.byKey(const Key('upload-progress')), findsOneWidget);
      expect(find.text(tr('chat.f.uploading')), findsOneWidget);
      s.server.offline = false;
      final container = ProviderScope.containerOf(tester.element(find.byType(ZakiApp)));
      await container.read(outboxProvider.notifier).flush();
      await idle(tester);
      expect(find.byKey(const Key('pending-file-a.jpg')), findsNothing);
      expect(s.server.stored, hasLength(1));
    });
  });
}

/// A gallery that answers when the test says (the person is still choosing).
class _SlowPicker extends FakePicker {
  _SlowPicker(this.answer);
  final Future<List<LocalFile>> answer;

  @override
  Future<List<LocalFile>> pickGallery({required int limit}) => answer;
}
