import 'dart:async';

import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zaki_workspace/src/app.dart';
import 'package:zaki_workspace/src/home/home_screen.dart' show HomeScreen;
import 'package:zaki_workspace/src/i18n/i18n.dart';
import 'package:zaki_workspace/src/net/models.dart';
import 'package:zaki_workspace/src/projects/ui/projects_widgets.dart' show RowChevron, RowMark;
import 'package:zaki_workspace/src/theme/glass.dart';
import 'package:zaki_workspace/src/theme/glass_page.dart';
import 'package:zaki_workspace/src/theme/palettes.g.dart';
import 'package:zaki_workspace/src/theme/zk_theme.dart';
import 'package:zaki_workspace/src/work/ui/work_widgets.dart' show WarnFixNote, withoutSign;

import 'account_screens_test.dart' show FakeAccountServer;
import 'support/back_arrow.dart';
import 'support/chat_fixtures.dart';
import 'support/fakes.dart';
import 'support/files_fixtures.dart';
import 'support/work_fixtures.dart';

/// Step 7d: «المزيد», the library, the notifications and the account in glass (docs/flutter/REVIEW.md). Every test reads right to left, as the app does.

class Opened {
  Opened(this.api, this.files);
  final FakeApi api;
  final FakeFilesServer files;
}

/// The person opens the app on «المزيد», as a person does.
Future<Opened> openMore(WidgetTester tester, {void Function(FakeFilesServer s)? setUp, Me? me}) async {
  final api = FakeApi(signedIn: true);
  if (me != null) api.meNow = me;
  final chat = FakeChatServer(api);
  chat.rows = <Map<String, dynamic>>[row('dm1', title: 'سارة')];
  FakeWorkServer(api);
  FakeAccountServer(api);
  final files = FakeFilesServer(api);
  setUp?.call(files);
  final r = rig(api: api);
  tester.view.physicalSize = const Size(800, 1600);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(overrides: r.overrides, child: const ZakiApp()));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('nav-me')));
  await tester.pumpAndSettle();
  return Opened(api, files);
}

Future<void> tapKey(WidgetTester tester, String key) async {
  await tester.ensureVisible(find.byKey(Key(key)));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(Key(key)));
  await tester.pumpAndSettle();
}

/// A place of «المزيد», brought out from under the floating bar first (the other suites' way).
Future<void> openPlace(WidgetTester tester, String key) async {
  await tester.scrollUntilVisible(find.byKey(Key(key)), 300);
  final dy = tester.getCenter(find.byKey(Key(key))).dy;
  if (dy > 560) {
    await Scrollable.ensureVisible(tester.element(find.byKey(Key(key))), alignment: 0.3);
    await tester.pumpAndSettle();
  }
  await tester.tap(find.byKey(Key(key)));
  await tester.pumpAndSettle();
}

ZkColors colorsOf(WidgetTester tester) => themeOf(ProviderScope.containerOf(tester.element(find.byType(Scaffold).last)).read(themeKeyProvider)).colors;
Rect rectOf(WidgetTester tester, String key) => tester.getRect(find.byKey(Key(key)));

/// A sign that opens a page points the way the reading goes: Material's `chevron_right` turned by the right-to-left page («‹»).
void expectForwardChevron(WidgetTester tester, Finder row) {
  final icon = tester.widget<Icon>(find.descendant(of: row, matching: find.byType(Icon)).last);
  expect(icon.icon, Icons.chevron_right_rounded, reason: 'drawn «‹» in a right-to-left page: towards where the reader goes');
  expect(icon.icon!.matchTextDirection, isTrue);
  expect(Directionality.of(tester.element(row)), TextDirection.rtl);
}

/// The glass pill that holds [key], if any.
Finder pillOf(String key) => find.ancestor(of: find.byKey(Key(key)), matching: find.byType(GlassPill));

void withFiles(FakeFilesServer s) => s.files = <Map<String, dynamic>>[
      for (var i = 1; i <= 12; i++) fileJson('f$i', 'ملف $i.pdf'),
      fileJson('img', 'صورة.png', mime: 'image/png'),
    ];

List<Map<String, dynamic>> bell() => <Map<String, dynamic>>[
      notificationJson('n1', 'أُسندت إليك مهمة', body: 'جهّز العرض', link: '/tasks/t1', taskId: 't1'),
      notificationJson('n2', 'تعليق جديد', read: true),
      notificationJson('n3', 'تذكير'),
    ];

void main() {
  group('«المزيد» in glass', () {
    testWidgets('no bar: the title stands on the line of the other places\' titles', (tester) async {
      await openMore(tester);
      expect(find.byType(AppBar), findsNothing, reason: 'no flat strip on top, as the chat list and «مهامي»');
      expect(tester.widget<Text>(find.byKey(const Key('home-title'))).data, tr('nav.tab.more'), reason: 'the word of its place in the bar');
      final more = rectOf(tester, 'home-title');
      await tester.tap(find.byKey(const Key('nav-tasks')));
      await tester.pumpAndSettle();
      expect(rectOf(tester, 'mywork-title').center.dy, closeTo(more.center.dy, 0.5), reason: 'the same line as «مهامي»\'s title');
    });

    testWidgets('the capsule is the rank the server says (the site\'s menu), and the job title only while the server says none', (tester) async {
      await openMore(tester, me: const Me(id: 'u1', name: 'أحمد', username: 'ahmad', jobTitle: 'المدير العام', rank: 'ADMIN'));
      expect(find.descendant(of: find.byKey(const Key('home-me-job')), matching: find.text(tr('role.admin'))), findsOneWidget);
      expect(find.text('المدير العام'), findsNothing);
      expect(Me.fromJson(<String, dynamic>{'id': 'u1', 'rank': 'OWNER'}).rank, 'OWNER');
      expect(Me.fromJson(<String, dynamic>{'id': 'u1'}).rank, isNull, reason: 'an older server sends none');
    });

    testWidgets('the person on the accent, as the site\'s phone menu: the initial, the name, the @name left to right, the job; a tap opens the account', (tester) async {
      await openMore(tester, me: const Me(id: 'u1', name: 'أحمد', username: 'ahmad', jobTitle: 'المدير العام'));
      final c = colorsOf(tester);
      final card = find.byKey(const Key('home-account'));
      final material = tester.widget<Material>(find.ancestor(of: card, matching: find.byType(Material)).first);
      expect(material.color, c.accent, reason: 'the site\'s `bg-accent` head');
      final name = tester.widget<Text>(find.byKey(const Key('home-me-name')));
      expect((name.data, name.style!.color), ('أحمد', c.accentFg));
      final handle = tester.widget<Text>(find.byKey(const Key('home-me-handle')));
      expect((handle.data, handle.textDirection), ('@ahmad', TextDirection.ltr));
      expect(find.descendant(of: find.byKey(const Key('home-me-job')), matching: find.text('المدير العام')), findsOneWidget);
      expect(find.descendant(of: find.byKey(const Key('home-me-initial')), matching: find.text('أ')), findsOneWidget, reason: 'no picture: the initial');
      expectForwardChevron(tester, card);
      await tester.tap(card);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('account-me')), findsOneWidget);
    });

    testWidgets('every place is a quiet row: a grey icon, its name and «‹»; what is new in the bell is the accent count on its row', (tester) async {
      await openMore(tester, setUp: (s) => s.notifications = bell());
      final c = colorsOf(tester);
      for (final key in <String>['home-notifications', 'home-files', 'home-watch', 'home-requests', 'home-approvals']) {
        final row = find.byKey(Key(key));
        expect(find.descendant(of: row, matching: find.byType(RowChevron)), findsOneWidget, reason: key);
        expectForwardChevron(tester, row);
        final icon = tester.widget<Icon>(find.descendant(of: row, matching: find.byType(Icon)).first);
        expect(icon.color, c.fgMuted, reason: '$key: grey — the accent is the button\'s, the links\' and the selection\'s (D1)');
        expect(tester.getSize(row).height, greaterThanOrEqualTo(48), reason: '$key: a finger\'s row');
      }
      final count = tester.widget<CountBadge>(find.descendant(of: find.byKey(const Key('home-notifications')), matching: find.byType(CountBadge)));
      expect((count.count, count.muted), (2, false));
      expect(find.descendant(of: find.byKey(const Key('home-files')), matching: find.byType(CountBadge)), findsNothing);
    });

    testWidgets('«تسجيل الخروج» is the last thing, in the danger colour, after the lock', (tester) async {
      await openMore(tester);
      final c = colorsOf(tester);
      await tester.scrollUntilVisible(find.byKey(const Key('sign-out')), 300);
      final out = find.byKey(const Key('sign-out'));
      expect(find.descendant(of: out, matching: find.text(tr('appshell.sign_out'))), findsOneWidget);
      expect(tester.widget<Text>(find.descendant(of: out, matching: find.text(tr('appshell.sign_out')))).style!.color, c.danger);
      expect(tester.widget<Icon>(find.descendant(of: out, matching: find.byType(Icon))).color, c.danger);
      expect(rectOf(tester, 'sign-out').top, greaterThan(rectOf(tester, 'lock-switch').top), reason: 'after the lock, as the site\'s drawer');
      final list = tester.widget<ListView>(find.descendant(of: find.byType(HomeScreen), matching: find.byType(ListView)));
      expect((list.childrenDelegate as SliverChildListDelegate).children.last.key, const Key('sign-out'), reason: 'the last thing: nothing after it');
    });
  });

  group('the library in glass', () {
    testWidgets('the head is the chat list\'s: no bar, the way back, the title, ONE glass pill with the filter and the search at the end', (tester) async {
      await openMore(tester, setUp: withFiles);
      await openPlace(tester, 'home-files');
      expect(find.byType(AppBar), findsNothing);
      expect(tester.widget(find.byKey(const Key('files-back'))), isA<GlassButton>());
      expectBackArrow(tester, 'files-back');
      expect(tester.widget<Text>(find.byKey(const Key('files-title'))).data, tr('files.title'));
      expect(pillOf('files-search-toggle'), findsOneWidget);
      expect(find.descendant(of: pillOf('files-search-toggle'), matching: find.byKey(const Key('filter-button-files'))), findsOneWidget, reason: 'the filter and the search share one pill');
      expect(find.byKey(const Key('filter-search-files')), findsNothing, reason: 'the search is behind its button, as on the chat list');
      expect(rectOf(tester, 'files-back').left, greaterThan(rectOf(tester, 'files-title').left), reason: 'the way back at the right, where a reader starts');
      expect(rectOf(tester, 'files-search-toggle').right, lessThan(rectOf(tester, 'files-title').left + 1), reason: 'the pill at the end of the line');
    });

    testWidgets('the search opens as a glass field in the title\'s place, the way back stays and still leaves; the way out clears the words', (tester) async {
      await openMore(tester, setUp: withFiles);
      await openPlace(tester, 'home-files');
      final back = rectOf(tester, 'files-back');
      await tapKey(tester, 'files-search-toggle');
      expect(tester.widget(find.byKey(const Key('files-search-pill'))), isA<Glass>());
      expect(find.byKey(const Key('files-title')), findsNothing);
      expect(rectOf(tester, 'files-back'), back, reason: 'the way back where it was');
      await tester.enterText(find.byKey(const Key('filter-search-files')), 'صورة');
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('file-img')), findsOneWidget);
      expect(find.byKey(const Key('file-f1')), findsNothing);
      await tapKey(tester, 'files-search-toggle');
      expect(find.byKey(const Key('files-title')), findsOneWidget);
      expect(find.byKey(const Key('file-f1')), findsOneWidget, reason: 'the words went with the field');
      await tapKey(tester, 'files-search-toggle');
      await tapKey(tester, 'files-back');
      expect(find.byKey(const Key('home-files')), findsOneWidget, reason: 'back on «المزيد» from the search');
    });

    testWidgets('«رفع ملف» is the round accent glass button at the bottom end, and the last file ends above it', (tester) async {
      await openMore(tester, setUp: withFiles);
      await openPlace(tester, 'home-files');
      final up = tester.widget<GlassButton>(find.byKey(const Key('file-upload')));
      expect((up.tone, up.size, up.label), (GlassTone.accent, 56.0, tr('files.upload')));
      expect(find.byType(FloatingActionButton), findsNothing);
      final button = rectOf(tester, 'file-upload');
      final screen = tester.getRect(find.byType(Scaffold).last);
      expect(button.left - screen.left, closeTo(16, 0.5), reason: 'at the end of the line: the left in Arabic');
      await tester.fling(find.byKey(const Key('files-list')), const Offset(0, -3000), 3000);
      await tester.pumpAndSettle();
      expect(tester.getRect(find.byKey(const Key('file-img'))).bottom, lessThanOrEqualTo(button.top), reason: 'the last row stops above the button');
    });

    testWidgets('a file\'s mark is quiet: its kind in grey on a round surface-2', (tester) async {
      await openMore(tester, setUp: withFiles);
      await openPlace(tester, 'home-files');
      final c = colorsOf(tester);
      final mark = tester.widget<RowMark>(find.descendant(of: find.byKey(const Key('file-f1')), matching: find.byType(RowMark)));
      expect((mark.icon, mark.color), (Icons.picture_as_pdf_outlined, c.fgMuted));
    });

    testWidgets('⚠️ the Drive warning and 🔧 its fix sit together in one note, each beside its drawn sign, the words without the written one', (tester) async {
      await openMore(tester, setUp: (s) {
        s.storage = <String, dynamic>{'target': 'server', 'reason': 'not_connected'};
        s.files = <Map<String, dynamic>>[fileJson('f1', 'العرض.pdf')];
      });
      await openPlace(tester, 'home-files');
      final note = find.byKey(const Key('storage-warning'));
      expect(tester.widget(note), isA<WarnFixNote>());
      expect(find.descendant(of: note, matching: find.byIcon(Icons.warning_amber_rounded)), findsOneWidget);
      expect(find.descendant(of: note, matching: find.byIcon(Icons.build_rounded)), findsOneWidget);
      final warning = withoutSign(tr('spacelib.warn.not_connected'));
      final fix = withoutSign(tr('spacelib.fix.not_connected'));
      expect(warning.startsWith('⚠'), isFalse);
      expect(find.descendant(of: note, matching: find.text(warning)), findsOneWidget, reason: 'one sign, not the drawn one and the written one');
      expect(find.descendant(of: note, matching: find.text(fix)), findsOneWidget);
      expect(tester.getRect(find.text(warning)).top, lessThan(tester.getRect(find.text(fix)).top), reason: 'the warning, then its fix');
    });
  });

  group('the notifications in glass', () {
    testWidgets('the head: no bar, the way back, the title, ONE glass pill with «تحديد الكل كمقروء», the filter and the search', (tester) async {
      await openMore(tester, setUp: (s) => s.notifications = bell());
      await openPlace(tester, 'home-notifications');
      expect(find.byType(AppBar), findsNothing);
      expect(tester.widget(find.byKey(const Key('notifications-back'))), isA<GlassButton>());
      expectBackArrow(tester, 'notifications-back');
      expect(tester.widget<Text>(find.byKey(const Key('notifications-title'))).data, tr('notif.title'));
      final pill = pillOf('notifications-read-all');
      expect(pill, findsOneWidget);
      expect(tester.widget<PillIcon>(find.byKey(const Key('notifications-read-all'))).label, tr('notif.markAll'));
      expect(find.descendant(of: pill, matching: find.byKey(const Key('notifications-search-toggle'))), findsOneWidget);
      expect(find.descendant(of: pill, matching: find.byKey(const Key('filter-button-notifications'))), findsOneWidget);
      await tapKey(tester, 'notifications-read-all');
      expect(find.byKey(const Key('notifications-read-all')), findsNothing, reason: 'nothing left to clear');
      expect(find.byKey(const Key('notifications-search-toggle')), findsOneWidget, reason: 'the pill stays for the search');
    });

    testWidgets('what is unread is bold with the accent dot; read is quiet', (tester) async {
      await openMore(tester, setUp: (s) => s.notifications = bell());
      await openPlace(tester, 'home-notifications');
      final c = colorsOf(tester);
      Text title(String id, String words) => tester.widget<Text>(find.descendant(of: find.byKey(Key('notification-$id')), matching: find.text(words)));
      expect(title('n1', 'أُسندت إليك مهمة').style!.fontWeight, FontWeight.w600);
      expect(title('n2', 'تعليق جديد').style!.fontWeight, isNot(FontWeight.w600));
      expect(title('n2', 'تعليق جديد').style!.color, c.fgMuted);
      final dot = tester.widget<Container>(find.byKey(const Key('unread-n1')));
      expect((dot.decoration! as BoxDecoration).color, c.accent);
    });

    testWidgets('searching keeps the way back where it was', (tester) async {
      await openMore(tester, setUp: (s) => s.notifications = bell());
      await openPlace(tester, 'home-notifications');
      final back = rectOf(tester, 'notifications-back');
      await tapKey(tester, 'notifications-search-toggle');
      expect(tester.widget(find.byKey(const Key('notifications-search-pill'))), isA<Glass>());
      expect(rectOf(tester, 'notifications-back'), back);
      await tester.enterText(find.byKey(const Key('filter-search-notifications')), 'تذكير');
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('notification-n3')), findsOneWidget);
      expect(find.byKey(const Key('notification-n1')), findsNothing);
    });
  });

  group('the account in glass', () {
    Future<void> openAccount(WidgetTester tester, {Me? me}) async {
      await openMore(tester, me: me);
      await tapKey(tester, 'home-account');
    }

    testWidgets('the head floats in glass with no bar: the way back and ONE pill with «حسابي»; the person is under it, never behind it', (tester) async {
      await openAccount(tester);
      expect(find.byType(AppBar), findsNothing);
      expect(find.byType(GlassHeadedPage), findsOneWidget, reason: 'the task page\'s floating head');
      expect(tester.widget(find.byKey(const Key('account-back'))), isA<GlassButton>());
      expectBackArrow(tester, 'account-back');
      final pill = find.byKey(const Key('account-identity'));
      expect(tester.widget(pill), isA<Glass>());
      expect(find.descendant(of: pill, matching: find.text(tr('profile.title'))), findsOneWidget);
      expect(rectOf(tester, 'account-me').top, greaterThanOrEqualTo(tester.getRect(pill).bottom), reason: 'the person starts below the head');
    });

    testWidgets('the person at the top: the initial on its disc, the name, the @name left to right, the job', (tester) async {
      await openAccount(tester, me: const Me(id: 'u1', name: 'أحمد', username: 'ahmad', jobTitle: 'المدير العام'));
      final c = colorsOf(tester);
      final disc = tester.widget<Container>(find.byKey(const Key('account-initial')));
      expect((disc.decoration! as BoxDecoration).color, Color.alphaBlend(c.accent.withValues(alpha: 0.15), c.surface), reason: 'the site\'s `bg-accent/15`');
      expect(find.descendant(of: find.byKey(const Key('account-initial')), matching: find.text('أ')), findsOneWidget);
      expect(tester.widget<Text>(find.byKey(const Key('account-name'))).data, 'أحمد');
      final handle = tester.widget<Text>(find.byKey(const Key('account-handle')));
      expect((handle.data, handle.textDirection), ('@ahmad', TextDirection.ltr));
      expect(find.descendant(of: find.byKey(const Key('account-me')), matching: find.text('المدير العام')), findsOneWidget);
    });

    testWidgets('each warning sits with its fix in one note; «اطلع من كل الأجهزة» is in the danger colour', (tester) async {
      await openAccount(tester);
      final c = colorsOf(tester);
      final body = find.descendant(of: find.byKey(const Key('account-body')), matching: find.byType(Scrollable)).first;
      await tester.scrollUntilVisible(find.byKey(const Key('everywhere')), 300, scrollable: body);
      await tester.pumpAndSettle();
      final warn = find.byKey(const Key('everywhere-warn'));
      expect(find.ancestor(of: warn, matching: find.byType(WarnFixNote)), findsOneWidget);
      expect(tester.widget<Text>(warn).data, tr('settingsMe.v.everywhere.warn'));
      final button = tester.widget<OutlinedButton>(find.byKey(const Key('everywhere')));
      expect(button.style!.foregroundColor!.resolve(<WidgetState>{}), c.danger);
      final seen = find.byKey(const Key('last-seen-warning'));
      // the page goes on after this button now (the sounds): the warning above it may be out of the drawn rows, so it is scrolled back to
      await tester.scrollUntilVisible(seen, -300, scrollable: body);
      expect(find.ancestor(of: seen, matching: find.byType(WarnFixNote)), findsOneWidget);
      expect(tester.widget<Text>(seen).data, withoutSign(tr('lastSeen.hide.warning')), reason: 'one sign: the drawn one');
      expect(tester.widget<Text>(find.byKey(const Key('last-seen-fix'))).data, withoutSign(tr('lastSeen.hide.fix')));
    });
  });

  group('the review of step 7d', () {
    testWidgets('opened by the chat list\'s «⋮», whose name is «المزيد», «المزيد» has a round glass way back to the list; from the bar it has none', (tester) async {
      await openMore(tester);
      expect(find.byKey(const Key('home-back')), findsNothing, reason: 'a place of the bar');
      await tester.tap(find.byKey(const Key('nav-chat')));
      await tester.pumpAndSettle();
      expect(tester.widget<PillIcon>(find.byKey(const Key('open-me'))).label, tr('nav.tab.more'), reason: 'the name of the place it opens');
      await tester.tap(find.byKey(const Key('open-me')));
      await tester.pumpAndSettle();
      expect(tester.widget(find.byKey(const Key('home-back'))), isA<GlassButton>());
      expectBackArrow(tester, 'home-back');
      await tester.tap(find.byKey(const Key('home-back')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('chat-list-title')), findsOneWidget, reason: 'back on the chat list');
    });

    // step 7g: the toast is the site's floating pill, so it stands above the button instead of pushing it up (Material's fixed bar did)
    testWidgets('a toast never covers «رفع ملف»: it floats above the button, which stays where it was', (tester) async {
      await openMore(tester, setUp: (s) => s.files = <Map<String, dynamic>>[fileJson('f1', 'العرض.pdf'), fileJson('f2', 'خطة.pdf')]);
      await openPlace(tester, 'home-files');
      final before = rectOf(tester, 'file-upload');
      await tapKey(tester, 'file-menu-f1');
      await tester.tap(find.byKey(const Key('file-delete-f1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('confirm-ok')));
      await tester.pumpAndSettle();
      expect(find.text(tr('files.deleted')), findsOneWidget, reason: 'the toast is on screen');
      final toast = tester.getRect(find.descendant(of: find.byType(SnackBar), matching: find.byType(Material)).first);
      final button = rectOf(tester, 'file-upload');
      expect(toast.overlaps(button), isFalse, reason: 'nothing of the button under the toast');
      expect(toast.bottom, lessThanOrEqualTo(button.top), reason: 'the toast floats above the button');
      expect(button, before, reason: 'the button stays at the end of the line, where it was');
    });

    testWidgets('a screen reader says the drawn signs: «تنبيه» with the warning, «الحل» with its fix, each line read as one', (tester) async {
      final semantics = tester.ensureSemantics();
      await openMore(tester, setUp: (s) {
        s.storage = <String, dynamic>{'target': 'server', 'reason': 'not_connected'};
        s.files = <Map<String, dynamic>>[fileJson('f1', 'العرض.pdf')];
      });
      await openPlace(tester, 'home-files');
      final note = find.byKey(const Key('storage-warning'));
      final warning = withoutSign(tr('spacelib.warn.not_connected'));
      final fix = withoutSign(tr('spacelib.fix.not_connected'));
      expect(find.descendant(of: note, matching: find.bySemanticsLabel(RegExp('^${tr('guide.article.warn')}\\s+${RegExp.escape(warning)}\$'))), findsOneWidget);
      expect(find.descendant(of: note, matching: find.bySemanticsLabel(RegExp('^${tr('guide.article.fix')}\\s+${RegExp.escape(fix)}\$'))), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('the person\'s initial says nothing to a screen reader, on «المزيد» and on «حسابي»: the name comes first', (tester) async {
      final semantics = tester.ensureSemantics();
      await openMore(tester, me: const Me(id: 'u1', name: 'أحمد', username: 'ahmad'));
      expect(tester.getSemantics(find.byKey(const Key('home-account'))).label.split('\n').first, 'أحمد', reason: '«أحمد، @ahmad», not «أ، أحمد، @ahmad»');
      await tester.tap(find.byKey(const Key('home-account')));
      await tester.pumpAndSettle();
      expect(tester.getSemantics(find.byKey(const Key('account-me'))).label.split('\n').first, 'أحمد', reason: 'the account\'s head too');
      semantics.dispose();
    });

    testWidgets('beside a short @name, a job longer than half the line stays whole on the same line', (tester) async {
      await openMore(tester, me: const Me(id: 'u1', name: 'أحمد', username: 'sara', jobTitle: 'مدير المبيعات'));
      final job = tester.renderObject<RenderParagraph>(find.descendant(of: find.byKey(const Key('home-me-job')), matching: find.byType(RichText)));
      expect(job.didExceedMaxLines, isFalse, reason: 'the job takes what the @name leaves');
      expect(rectOf(tester, 'home-me-job').center.dy, closeTo(rectOf(tester, 'home-me-handle').center.dy, 1), reason: 'they fit on one line');
    });

    testWidgets('when the @name and the job do not fit on one line, the job goes under the @name, whole', (tester) async {
      await openMore(tester, me: const Me(id: 'u1', name: 'أحمد', username: 'abdulrahman.alkhatib', jobTitle: 'مدير المبيعات'));
      final handle = tester.renderObject<RenderParagraph>(find.descendant(of: find.byKey(const Key('home-me-handle')), matching: find.byType(RichText)));
      final job = tester.renderObject<RenderParagraph>(find.descendant(of: find.byKey(const Key('home-me-job')), matching: find.byType(RichText)));
      expect((handle.didExceedMaxLines, job.didExceedMaxLines), (false, false), reason: 'neither is cut');
      expect(rectOf(tester, 'home-me-job').top, greaterThanOrEqualTo(rectOf(tester, 'home-me-handle').bottom), reason: 'the job on the next line');
    });
  });

  group('the last look at step 7d', () {
    testWidgets('«المزيد» opened from the bar has no way back, even when it is drawn again while a dialog is open over it', (tester) async {
      await openMore(tester);
      expect(find.byKey(const Key('home-back')), findsNothing);
      final page = tester.element(find.byType(HomeScreen));
      unawaited(showDialog<void>(context: page, builder: (_) => const AlertDialog(content: SizedBox(width: 40, height: 40))));
      await tester.pumpAndSettle();
      // anything that draws the page again while the dialog is open: a theme, the letters, a count of the bell that changed
      page.markNeedsBuild();
      await tester.pump();
      expect(find.byKey(const Key('home-back')), findsNothing, reason: 'the dialog is not a page under «المزيد»');
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing, reason: 'closed');
      expect(find.byKey(const Key('home-back')), findsNothing, reason: 'nor after it closed');
    });

    testWidgets('when the phone asks for less motion, «رفع ملف» comes whole and straight from its first frame: it neither grows nor turns (D1 §5)', (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
      await openMore(tester, setUp: withFiles);
      await tester.tap(find.byKey(const Key('home-files')));
      // frame by frame: the button comes with the list
      for (var frame = 0; frame < 120 && find.byKey(const Key('file-upload')).evaluate().isEmpty; frame++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      final upload = find.byKey(const Key('file-upload'));
      expect(upload, findsOneWidget);
      expect(tester.widget<ScaleTransition>(find.ancestor(of: upload, matching: find.byType(ScaleTransition)).first).scale.value, 1.0, reason: 'whole from its first frame');
      expect(tester.widget<RotationTransition>(find.ancestor(of: upload, matching: find.byType(RotationTransition)).first).turns.value % 1.0, 0.0, reason: 'straight from its first frame');
      await tester.pumpAndSettle();
    });
  });
}
