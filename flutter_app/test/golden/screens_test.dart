import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zaki_workspace/src/calls/call_media.dart';
import 'package:zaki_workspace/src/chat/media_state.dart' show mediaCacheProvider;
import 'package:zaki_workspace/src/i18n/i18n.dart';

import '../support/call_fakes.dart';
import '../support/chat_fixtures.dart' show msg;
import 'support/shots.dart';
import 'support/tour.dart';

/// THE SCREENS, AS PICTURES: the whole app on a phone-sized screen with its real fonts, one golden per screen (`goldens/<theme>/<screen>.png`). A change
/// to a screen changes its picture, and the pull request shows the old and the new side by side. The data is the tour's (`support/tour.dart`): fixed
/// clock times today and yesterday, so a picture does not move with the calendar.
void main() {
  for (final theme in <String>['night', 'tg-day']) {
    group('[$theme]', () {
      screenTest('sign-in', (tester) async {
        await openTour(tester, theme: theme, signedIn: false);
        await settleAssetImages(tester);
        await shot(tester, '$theme/sign_in');
      });

      screenTest('the onboarding: a new person changes the temporary password, on the door in their theme', (tester) async {
        await openTour(tester, theme: theme, onboarding: true);
        await settleAssetImages(tester);
        expect(find.byKey(const Key('onboarding-step')), findsOneWidget);
        await shot(tester, '$theme/onboarding');
      });

      screenTest('the chat list', (tester) async {
        await openTour(tester, theme: theme);
        await shot(tester, '$theme/chat_list');
      });

      screenTest('a conversation: the newest messages, the header and the composer', (tester) async {
        final t = await openTour(tester, theme: theme);
        await t.push(tester, '/chat/dm1');
        await shot(tester, '$theme/conversation');
      });

      // the owner's phone (13/12): an incoming voice message said only «ما قدرنا نشغّل الرسالة الصوتية»
      screenTest('a voice message that cannot be heard says why, in place of its time', (tester) async {
        final t = await openTour(tester, theme: theme);
        await t.push(tester, '/chat/dm1');
        // the tour serves no voice file: the attachment door answers a bare 404, as for a file whose bytes are not on the server
        await tester.tap(find.byKey(const Key('voice-play')));
        await tester.pumpAndSettle();
        expect(find.text(tr('chat.f.not_found')), findsOneWidget);
        await shot(tester, '$theme/voice_failed');
      });

      screenTest('a conversation scrolled up: the call lines and the button back to the newest', (tester) async {
        final t = await openTour(tester, theme: theme);
        await t.push(tester, '/chat/dm1');
        // far enough up for the way back (400 px), not so far that the folded call lines leave the screen
        await tester.drag(find.byKey(const Key('messages')), const Offset(0, 450));
        await tester.pumpAndSettle();
        // the picture is of the way back: it must be in it (once), and the call lines folded into one row
        expect(find.byKey(const Key('to-newest')), findsOneWidget);
        expect(find.byKey(const Key('calls-chip')), findsOneWidget);
        await shot(tester, '$theme/conversation_scrolled');
      });

      screenTest('a private call: the two people, the one speaking ringed, the controls in glass', (tester) async {
        final t = await openTour(tester, theme: theme);
        await t.push(tester, '/call/k1?n=${Uri.encodeQueryComponent('سارة')}');
        t.rooms.last.others = const <MediaPeer>[MediaPeer(id: 'u2', name: 'سارة', isMe: false, micOn: true, speaking: true)];
        t.rooms.last.emit(const MediaChanged());
        await tester.pumpAndSettle();
        await shot(tester, '$theme/call');
      });

      screenTest('a group\'s call: a grid of four, and the host\'s «إنهاء للكل»', (tester) async {
        final t = await openTour(tester, theme: theme);
        t.calls.detail = callJson(kind: 'GROUP', canEnd: true, conversationTitle: 'فريق المبيعات');
        await t.push(tester, '/call/k1');
        t.rooms.last.others = const <MediaPeer>[
          MediaPeer(id: 'u2', name: 'سارة', isMe: false, micOn: true, speaking: true),
          MediaPeer(id: 'u3', name: 'محمد العلي', isMe: false, micOn: false),
          MediaPeer(id: 'u4', name: 'ليلى حداد', isMe: false, micOn: true),
        ];
        t.rooms.last.emit(const MediaChanged());
        await tester.pumpAndSettle();
        await shot(tester, '$theme/call_group');
      });

      screenTest('a private call ringing: the whole screen, the caller\'s picture and its pulse, «رفض» and «ردّ» under the thumb', (tester) async {
        final t = await openTour(tester, theme: theme);
        t.calls.detail = callJson(startedByMe: false, startedBy: 'سارة');
        t.api.line.ring('k9');
        for (var i = 0; i < 3; i++) {
          await tester.pump();
        }
        await tester.pump(const Duration(milliseconds: 450));
        await shot(tester, '$theme/ring');
      });

      screenTest('a topic\'s call ringing: a glass card over the chat list', (tester) async {
        final t = await openTour(tester, theme: theme);
        t.calls.detail = callJson(kind: 'TOPIC', startedByMe: false, startedBy: 'سارة', conversationTitle: 'إعلانات الشركة');
        t.api.line.ring('k9');
        for (var i = 0; i < 3; i++) {
          await tester.pump();
        }
        await tester.pump(const Duration(milliseconds: 450));
        await shot(tester, '$theme/ring_card');
      });

      screenTest('the composer with words in it', (tester) async {
        final t = await openTour(tester, theme: theme);
        await t.push(tester, '/chat/dm1');
        await tester.enterText(find.byKey(const Key('composer-field')), 'تمام، بشوفك بكرة');
        await tester.pumpAndSettle();
        await shot(tester, '$theme/composer_typing');
      });

      screenTest('a conversation while messages are picked: the selection\'s head in glass, in the header\'s place', (tester) async {
        final t = await openTour(tester, theme: theme);
        await t.push(tester, '/chat/dm1');
        await tester.longPress(find.byKey(const Key('bubble-m09')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('menu-more')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('menu-select')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('select-m10')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('selected-m10')), findsOneWidget);
        await shot(tester, '$theme/conversation_select');
      });

      screenTest('a conversation searched: the search\'s head in glass, and what it found under it', (tester) async {
        final t = await openTour(tester, theme: theme);
        // what the site found, on fixed days of THIS year (a hit says its day and month: «20 كانون الثاني» reads the same whatever day the picture is taken)
        final year = DateTime.now().year;
        String on(int day, int hour, int minute) => DateTime(year, 1, day, hour, minute).toUtc().toIso8601String();
        t.chat.conversationHits['dm1'] = <Map<String, dynamic>>[
          <String, dynamic>{'id': 'j2', 'conversationId': 'dm1', 'conversationTitle': 'سارة', 'authorName': 'سارة', 'at': on(20, 9, 15), 'snippet': 'في تأخير بالطلبية الثانية، بنحكي بكرة؟'},
          <String, dynamic>{'id': 'j1', 'conversationId': 'dm1', 'conversationTitle': 'سارة', 'authorName': 'أحمد', 'at': on(12, 10, 5), 'snippet': 'الطلبية الأولى وصلت كاملة على المستودع'},
        ];
        await t.push(tester, '/chat/dm1');
        await tester.tap(find.byKey(const Key('conv-more')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('conv-search')));
        await tester.pumpAndSettle();
        await tester.enterText(find.byKey(const Key('conv-search-field')), 'الطلبية');
        // the search waits for the typing to stop before it asks the site
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('conv-hit-j2')), findsOneWidget);
        await shot(tester, '$theme/conversation_search');
      });

      screenTest('a picture opened from a message: the way out and where it stands, in glass over it', (tester) async {
        final t = await openTour(tester, theme: theme);
        // the app's own picture of the dusk (assets/brand), as two pictures of one message in the sales group
        final dusk = File('assets/brand/dusk.png').readAsBytesSync();
        Map<String, dynamic> picture(String id) => <String, dynamic>{'id': id, 'kind': 'IMAGE', 'name': '$id.png', 'mime': 'image/png', 'size': dusk.length, 'width': 1600, 'height': 800, 'url': '/api/chat/attachments/$id'};
        t.api.bytes['/api/chat/attachments/p1'] = dusk;
        t.api.bytes['/api/chat/attachments/p2'] = dusk;
        t.chat.messages['g1'] = <Map<String, dynamic>>[
          ...t.chat.messages['g1']!,
          msg('g1-2', body: '', at: at(0, 9, 3), extra: <String, dynamic>{'attachments': <Object>[picture('p1'), picture('p2')]}),
        ];
        // the phone's copy of the first picture, decoded off the test's clock before the viewer asks for it (as the viewer asks: `Image.file`,
        // 2048 wide): a picture asked for on the test's clock would never be decoded
        final copy = t.container.read(mediaCacheProvider).fileOf('/api/chat/attachments/p1');
        await tester.runAsync(() async {
          copy.parent.createSync(recursive: true);
          copy.writeAsBytesSync(dusk);
          await precacheImage(ResizeImage.resizeIfNeeded(2048, null, FileImage(copy)), tester.element(find.byType(Navigator).first));
        });
        await t.push(tester, '/chat/g1');
        await tester.tap(find.byKey(const Key('album-cell-0')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('viewer-position')), findsOneWidget);
        await shot(tester, '$theme/viewer');
      });

      screenTest('a tall light picture (a phone\'s screenshot) reaches the top: a band of the scrim keeps the clock readable over it', (tester) async {
        final t = await openTour(tester, theme: theme);
        // the worst picture for a light clock, drawn here: a white page 540 x 1200 with grey lines, as a phone's screenshot
        late Uint8List page;
        await tester.runAsync(() async {
          final recorder = ui.PictureRecorder();
          final canvas = Canvas(recorder)..drawRect(const Rect.fromLTWH(0, 0, 540, 1200), Paint()..color = const Color(0xFFFFFFFF));
          final line = Paint()..color = const Color(0xFFDADDE2);
          for (var i = 0; i < 18; i++) {
            canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(40, 140.0 + i * 56, i.isEven ? 460 : 320, 22), const Radius.circular(11)), line);
          }
          final image = await recorder.endRecording().toImage(540, 1200);
          page = (await image.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
        });
        t.api.bytes['/api/chat/attachments/s1'] = page;
        t.chat.messages['g1'] = <Map<String, dynamic>>[
          ...t.chat.messages['g1']!,
          msg('g1-3', body: '', at: at(0, 9, 4), extra: <String, dynamic>{
            'attachments': <Object>[<String, dynamic>{'id': 's1', 'kind': 'IMAGE', 'name': 's1.png', 'mime': 'image/png', 'size': page.length, 'width': 540, 'height': 1200, 'url': '/api/chat/attachments/s1'}],
          }),
        ];
        final copy = t.container.read(mediaCacheProvider).fileOf('/api/chat/attachments/s1');
        await tester.runAsync(() async {
          copy.parent.createSync(recursive: true);
          copy.writeAsBytesSync(page);
          await precacheImage(ResizeImage.resizeIfNeeded(2048, null, FileImage(copy)), tester.element(find.byType(Navigator).first));
        });
        await t.push(tester, '/chat/g1');
        await tester.tap(find.byKey(const Key('album-cell-0')).last);
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('viewer-status-scrim')), findsOneWidget);
        await shot(tester, '$theme/viewer_tall');
      });

      screenTest('«اليوم»', (tester) async {
        final t = await openTour(tester, theme: theme);
        await t.go(tester, '/today');
        await settleAssetImages(tester);
        await shot(tester, '$theme/today');
      });

      screenTest('«مهمة جديدة» over «اليوم»: the sheet over the whole app, room under its button', (tester) async {
        final t = await openTour(tester, theme: theme);
        await t.go(tester, '/today');
        await settleAssetImages(tester);
        await tester.tap(find.byKey(const Key('today-new-task')));
        await tester.pumpAndSettle();
        await tester.enterText(find.byKey(const Key('quick-add-field')), 'راجع عرض المورد');
        await tester.pumpAndSettle();
        await shot(tester, '$theme/today_new');
      });

      screenTest('«مهامي»', (tester) async {
        final t = await openTour(tester, theme: theme);
        await t.go(tester, '/tasks');
        // the space's picture in the top bar loads from a file: wait for it, as the other pictures of the tour do
        await settleAssetImages(tester);
        await shot(tester, '$theme/my_tasks');
      });

      screenTest('one task', (tester) async {
        final t = await openTour(tester, theme: theme);
        await t.push(tester, '/task/w2');
        await shot(tester, '$theme/task');
      });

      screenTest('one task, at its end: the comments and the glass box to write one', (tester) async {
        final t = await openTour(tester, theme: theme);
        await t.push(tester, '/task/w2');
        await tester.drag(find.byKey(const Key('task-body')), const Offset(0, -3000));
        await tester.pumpAndSettle();
        await shot(tester, '$theme/task_comments');
      });

      screenTest('the projects, one project, its board', (tester) async {
        final t = await openTour(tester, theme: theme);
        await t.push(tester, '/projects');
        await shot(tester, '$theme/projects');
        await t.push(tester, '/project/p1');
        await shot(tester, '$theme/project');
        await t.push(tester, '/board/b1');
        await shot(tester, '$theme/board');
      });

      screenTest('the library', (tester) async {
        final t = await openTour(tester, theme: theme);
        await t.push(tester, '/files');
        await shot(tester, '$theme/library');
        // on a phone 360 wide (the most usual) the title keeps 6 points from the pill: it takes two lines rather than touching it (the last look
        // at #487)
        asPhone(tester, size: const Size(360, 850));
        await tester.pumpAndSettle();
        await shot(tester, '$theme/library_360');
        // on a phone 320 wide the title takes two lines instead of being cut (the review of step 7d)
        asPhone(tester, size: const Size(320, 850));
        await tester.pumpAndSettle();
        await shot(tester, '$theme/library_narrow');
      });

      screenTest('«المزيد», my account and the themes', (tester) async {
        final t = await openTour(tester, theme: theme);
        await t.go(tester, '/me');
        await shot(tester, '$theme/more');
        await t.push(tester, '/account');
        await shot(tester, '$theme/account');
        await tester.scrollUntilVisible(find.byKey(const Key('theme-night')), 300, scrollable: find.descendant(of: find.byKey(const Key('account-body')), matching: find.byType(Scrollable)).first);
        await tester.pumpAndSettle();
        await shot(tester, '$theme/account_themes');
      });

      screenTest('the notifications', (tester) async {
        final t = await openTour(tester, theme: theme);
        await t.push(tester, '/notifications');
        await shot(tester, '$theme/notifications');
        // on a phone 320 wide at twice the letters «الإشعارات», beside the way back and a pill of three, is drawn a little smaller and stays whole,
        // never broken inside the word (the last look at step 7d)
        asPhone(tester, size: const Size(320, 850));
        tester.platformDispatcher.textScaleFactorTestValue = 2;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await tester.pumpAndSettle();
        await shot(tester, '$theme/notifications_narrow');
      });
    });
  }
}
