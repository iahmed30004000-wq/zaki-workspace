import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zaki_workspace/src/app.dart';
import 'package:zaki_workspace/src/chat/local_file.dart';
import 'package:zaki_workspace/src/chat/media_cache.dart';
import 'package:zaki_workspace/src/i18n/i18n.dart';
import 'package:zaki_workspace/src/net/api_result.dart' show failureOf, offlineFailure;
import 'package:zaki_workspace/src/work/ui/work_widgets.dart' show withoutSign;
import 'package:zaki_workspace/src/work/work_text.dart';

import 'support/chat_fixtures.dart';
import 'support/fakes.dart';
import 'support/files_fixtures.dart';
import 'support/menu_lines.dart';
import 'support/work_fixtures.dart';

class Rigged {
  Rigged(this.api, this.server, this.rig);
  final FakeApi api;
  final FakeFilesServer server;
  final Rig rig;
}

Future<Rigged> openApp(WidgetTester tester, {void Function(FakeFilesServer s)? setUp}) async {
  final api = FakeApi(signedIn: true);
  final chat = FakeChatServer(api);
  chat.rows = <Map<String, dynamic>>[row('dm1', title: 'سارة')];
  FakeWorkServer(api);
  final server = FakeFilesServer(api);
  setUp?.call(server);
  final r = rig(api: api);
  tester.view.physicalSize = const Size(800, 1600);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(overrides: r.overrides, child: const ZakiApp()));
  await tester.pumpAndSettle();
  return Rigged(api, server, r);
}

Future<void> tapKey(WidgetTester tester, String key) async {
  await tester.ensureVisible(find.byKey(Key(key)));
  await tester.tap(find.byKey(Key(key)));
  await tester.pumpAndSettle();
}

Future<void> openLibrary(WidgetTester tester) async {
  await tapKey(tester, 'nav-me');
  await tapKey(tester, 'home-files');
}

Future<void> openBell(WidgetTester tester) async {
  await tapKey(tester, 'nav-me');
  await tapKey(tester, 'home-notifications');
}

void main() {
  group('the media cache key', () {
    test('two library files never share a cache name (the last word of their path is «raw» for both)', () {
      expect(MediaCache.keyOf('/api/files/aaa/raw'), isNot(MediaCache.keyOf('/api/files/bbb/raw')));
      expect(MediaCache.keyOf('/api/files/aaa/raw'), contains('aaa'));
      expect(MediaCache.keyOf('/api/chat/attachments/abc123'), 'abc123');
    });
  });

  group('links of the site', () {
    test('a project, a board and the sections the phone has open natively', () {
      expect(appRouteOf('/projects/p9'), '/project/p9');
      expect(appRouteOf('/boards/b2'), '/board/b2');
      expect(appRouteOf('/goals'), '/goals');
      expect(appRouteOf('/files'), '/files');
      expect(appRouteOf('/crm'), '/crm');
      expect(appRouteOf('/manufacturing'), isNull);
    });
  });

  group('the library', () {
    testWidgets('lists the space\'s files, newest first, and filters by name', (tester) async {
      await openApp(tester, setUp: (s) => s.files = <Map<String, dynamic>>[fileJson('f1', 'العرض.pdf'), fileJson('f2', 'صورة.png', mime: 'image/png', versions: 3, version: 3)]);
      await openLibrary(tester);
      expect(find.byKey(const Key('file-f1')), findsOneWidget);
      expect(find.byKey(const Key('file-f2')), findsOneWidget);
      expect(find.byKey(const Key('storage-warning')), findsNothing);
      // step 7d: the search is behind its button in the head's glass pill, as on the chat list
      await tapKey(tester, 'files-search-toggle');
      await tester.enterText(find.byKey(const Key('filter-search-files')), 'صورة');
      await tester.pump();
      expect(find.byKey(const Key('file-f1')), findsNothing);
      expect(find.byKey(const Key('file-f2')), findsOneWidget);
      await tester.enterText(find.byKey(const Key('filter-search-files')), 'لا شيء');
      await tester.pump();
      expect(find.text(tr('appshell.filter.none')), findsOneWidget);
    });

    testWidgets('an empty library says so', (tester) async {
      await openApp(tester);
      await openLibrary(tester);
      expect(find.text(tr('files.empty')), findsOneWidget);
    });

    testWidgets('⚠️ while Drive is not connected the warning and its fix are on screen together', (tester) async {
      await openApp(tester, setUp: (s) {
        s.storage = <String, dynamic>{'target': 'server', 'reason': 'not_connected'};
        s.files = <Map<String, dynamic>>[fileJson('f1', 'العرض.pdf')];
      });
      await openLibrary(tester);
      expect(find.byKey(const Key('storage-warning')), findsOneWidget);
      // step 7d: the note draws the ⚠️ and 🔧 signs itself, beside the site's words
      expect(find.text(withoutSign(tr('spacelib.warn.not_connected'))), findsOneWidget);
      expect(find.text(withoutSign(tr('spacelib.fix.not_connected'))), findsOneWidget);
    });

    testWidgets('a tap downloads a file once and hands it to the phone\'s own app; the same file is not downloaded twice', (tester) async {
      final app = await openApp(tester, setUp: (s) => s.files = <Map<String, dynamic>>[fileJson('f1', 'العرض.pdf')]);
      app.api.bytes['/api/files/f1/raw'] = Uint8List.fromList(<int>[1, 2, 3]);
      await openLibrary(tester);
      await tester.tap(find.byKey(const Key('file-f1')));
      await tester.pumpAndSettle();
      expect(app.rig.opener.opened, hasLength(1));
      expect(app.rig.opener.opened.single, endsWith('.pdf'));
      await tester.tap(find.byKey(const Key('file-f1')));
      await tester.pumpAndSettle();
      expect(app.rig.opener.opened, hasLength(2));
      expect(app.api.downloads['/api/files/f1/raw'], 1, reason: 'the second open reads the copy on the phone');
    });

    testWidgets('a file that cannot be had says so instead of hanging', (tester) async {
      await openApp(tester, setUp: (s) => s.files = <Map<String, dynamic>>[fileJson('f1', 'العرض.pdf')]);
      await openLibrary(tester);
      await tester.tap(find.byKey(const Key('file-f1')));
      await tester.pumpAndSettle();
      expect(find.text(tr('appshell.files.drive_unavailable')), findsOneWidget);
    });

    testWidgets('picked files go up one after the other and the list shows them', (tester) async {
      final app = await openApp(tester);
      app.rig.picker.files = <LocalFile>[
        const LocalFile(path: '/tmp/a.pdf', name: 'a.pdf', kind: 'FILE', size: 100),
        const LocalFile(path: '/tmp/b.pdf', name: 'b.pdf', kind: 'FILE', size: 200),
      ];
      await openLibrary(tester);
      await tapKey(tester, 'file-upload');
      expect(app.api.uploads.map((u) => u.fileName), <String>['a.pdf', 'b.pdf']);
      expect(app.api.uploads.every((u) => u.path == '/api/files'), isTrue);
      expect(find.byKey(const Key('file-up-0')), findsOneWidget);
      expect(find.byKey(const Key('file-up-1')), findsOneWidget);
    });

    testWidgets('a refused upload stays on its line with the site\'s reason and can be dismissed', (tester) async {
      final app = await openApp(tester, setUp: (s) => s.refuse['UPLOAD /api/files'] = failureOf(413, '{"error":"payload_too_large","message":"files.too_large"}'));
      app.rig.picker.files = <LocalFile>[const LocalFile(path: '/tmp/big.pdf', name: 'big.pdf', kind: 'FILE', size: 100)];
      await openLibrary(tester);
      await tapKey(tester, 'file-upload');
      expect(find.byKey(const Key('upload-big.pdf')), findsOneWidget);
      expect(find.text(tr('files.too_large')), findsOneWidget);
      expect(tester.widget<IconButton>(find.byKey(const Key('upload-dismiss-big.pdf'))).tooltip, tr('chat.f.remove', <String, Object?>{'name': 'big.pdf'}), reason: 'says what it removes (the review of step 7d)');
      await tapKey(tester, 'upload-dismiss-big.pdf');
      expect(find.byKey(const Key('upload-big.pdf')), findsNothing);
    });

    testWidgets('backing out of the picker uploads nothing', (tester) async {
      final app = await openApp(tester);
      await openLibrary(tester);
      await tapKey(tester, 'file-upload');
      expect(app.api.uploads, isEmpty);
    });

    testWidgets('delete asks first, then removes the file; a refusal keeps it and says why', (tester) async {
      final app = await openApp(tester, setUp: (s) {
        s.files = <Map<String, dynamic>>[fileJson('f1', 'العرض.pdf'), fileJson('f2', 'خطة.pdf')];
        s.refuse['DELETE /api/files/f2'] = failureOf(403, '{"error":"forbidden","message":"files.no_perm"}');
      });
      await openLibrary(tester);
      await tapKey(tester, 'file-menu-f1');
      expectDangerLine(tester, 'file-delete-f1');
      expect(menuLineInk(tester, 'file-open-f1'), isNot(menuLineInk(tester, 'file-delete-f1')), reason: 'only the line that deletes');
      await tester.tap(find.byKey(const Key('file-delete-f1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('confirm-cancel')));
      await tester.pumpAndSettle();
      expect(app.server.wrote('DELETE', '/api/files/f1'), isEmpty);
      await tapKey(tester, 'file-menu-f1');
      await tester.tap(find.byKey(const Key('file-delete-f1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('confirm-ok')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('file-f1')), findsNothing);
      await tapKey(tester, 'file-menu-f2');
      await tester.tap(find.byKey(const Key('file-delete-f2')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('confirm-ok')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('file-f2')), findsOneWidget);
      expect(find.text(tr('files.no_perm')), findsOneWidget);
    });

    testWidgets('a file with versions lists them and opens the one tapped', (tester) async {
      final app = await openApp(tester, setUp: (s) {
        s.files = <Map<String, dynamic>>[fileJson('f1', 'العرض.pdf', versions: 2, version: 2)];
        s.meta['f1'] = <String, dynamic>{
          'id': 'f1',
          'name': 'العرض.pdf',
          'versions': <Object>[
            <String, dynamic>{'id': 'f1', 'version': 2, 'size': 2048, 'uploader': 'سارة', 'createdAt': '2026-12-10T10:00:00.000Z'},
            <String, dynamic>{'id': 'f0', 'version': 1, 'size': 1024, 'uploader': 'سارة', 'createdAt': '2026-12-01T10:00:00.000Z'},
          ],
        };
      });
      app.api.bytes['/api/files/f0/raw'] = Uint8List.fromList(<int>[9]);
      await openLibrary(tester);
      await tapKey(tester, 'file-menu-f1');
      await tester.tap(find.byKey(const Key('file-versions-f1')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('version-f0')), findsOneWidget);
      await tester.tap(find.byKey(const Key('version-f0')));
      await tester.pumpAndSettle();
      expect(app.api.downloads['/api/files/f0/raw'], 1);
    });

    testWidgets('a closed library says so; offline keeps what was shown', (tester) async {
      await openApp(tester, setUp: (s) => s.filesFailure = failureOf(403, '{"error":"forbidden","message":"section.view_denied"}'));
      await openLibrary(tester);
      expect(find.text(tr('section.view_denied')), findsOneWidget);
    });

    testWidgets('the list stays while the network is down', (tester) async {
      final app = await openApp(tester, setUp: (s) => s.files = <Map<String, dynamic>>[fileJson('f1', 'العرض.pdf')]);
      await openLibrary(tester);
      app.server.filesFailure = offlineFailure('appshell.net.offline');
      await tester.fling(find.byKey(const Key('files-list')), const Offset(0, 400), 1000);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('file-f1')), findsOneWidget);
    });
  });

  group('the notification centre', () {
    List<Map<String, dynamic>> three() => <Map<String, dynamic>>[
          notificationJson('n1', 'أُسندت إليك مهمة', body: 'جهّز العرض', link: '/tasks/t1', taskId: 't1'),
          notificationJson('n2', 'تعليق جديد', read: true),
          notificationJson('n3', 'تذكير'),
        ];

    testWidgets('«المزيد» shows how many are unread', (tester) async {
      await openApp(tester, setUp: (s) => s.notifications = three());
      await tapKey(tester, 'nav-me');
      expect(find.descendant(of: find.byKey(const Key('home-notifications')), matching: find.text('2')), findsOneWidget);
    });

    testWidgets('unread rows carry a dot; a tap marks it read and opens the task', (tester) async {
      final app = await openApp(tester, setUp: (s) => s.notifications = three());
      await openBell(tester);
      expect(find.byKey(const Key('unread-n1')), findsOneWidget);
      expect(find.byKey(const Key('unread-n2')), findsNothing);
      await tester.tap(find.byKey(const Key('notification-n1')));
      await tester.pumpAndSettle();
      final w = app.server.wrote('POST', '/api/notifications/read');
      expect(w, hasLength(1));
      expect((w.single.body as Map)['ids'], <String>['n1']);
      expect(find.byKey(const Key('task-back')), findsOneWidget, reason: 'the link /tasks/t1 is the phone\'s own task screen');
    });

    testWidgets('a notification about a page the phone does not have is only marked read', (tester) async {
      final app = await openApp(tester, setUp: (s) => s.notifications = three());
      await openBell(tester);
      await tester.tap(find.byKey(const Key('notification-n3')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('notifications-list')), findsOneWidget);
      expect(find.byKey(const Key('unread-n3')), findsNothing);
      expect(app.server.wrote('POST', '/api/notifications/read'), hasLength(1));
    });

    testWidgets('«تحديد الكل كمقروء» clears the bell', (tester) async {
      final app = await openApp(tester, setUp: (s) => s.notifications = three());
      await openBell(tester);
      await tapKey(tester, 'notifications-read-all');
      expect(find.byKey(const Key('unread-n1')), findsNothing);
      expect(find.byKey(const Key('unread-n3')), findsNothing);
      expect((app.server.wrote('POST', '/api/notifications/read').single.body as Map)['all'], isTrue);
      expect(find.byKey(const Key('notifications-read-all')), findsNothing, reason: 'nothing left to clear');
    });

    testWidgets('a refused «read all» puts the dots back', (tester) async {
      await openApp(tester, setUp: (s) {
        s.notifications = three();
        s.refuse['POST /api/notifications/read'] = failureOf(500, '{"error":"server"}');
      });
      await openBell(tester);
      await tapKey(tester, 'notifications-read-all');
      expect(find.byKey(const Key('unread-n1')), findsOneWidget);
    });

    testWidgets('delete removes the row at once; a refusal brings it back', (tester) async {
      final app = await openApp(tester, setUp: (s) {
        s.notifications = three();
        s.refuse['DELETE /api/notifications/n3'] = failureOf(500, '{"error":"server"}');
      });
      await openBell(tester);
      await tapKey(tester, 'notification-menu-n2');
      expectDangerLine(tester, 'notification-delete-n2');
      await tester.tap(find.byKey(const Key('notification-delete-n2')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('notification-n2')), findsNothing);
      expect(app.server.wrote('DELETE', '/api/notifications/n2'), hasLength(1));
      await tapKey(tester, 'notification-menu-n3');
      await tester.tap(find.byKey(const Key('notification-delete-n3')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('notification-n3')), findsOneWidget);
    });

    testWidgets('an empty bell says so', (tester) async {
      await openApp(tester);
      await openBell(tester);
      expect(find.text(tr('notif.empty')), findsOneWidget);
    });

    testWidgets('offline keeps the list that was shown', (tester) async {
      final app = await openApp(tester, setUp: (s) => s.notifications = three());
      await openBell(tester);
      app.server.notificationsFailure = offlineFailure('appshell.net.offline');
      await tester.fling(find.byKey(const Key('notifications-list')), const Offset(0, 400), 1000);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('notification-n1')), findsOneWidget);
    });
  });

}
