import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zaki_workspace/src/app.dart';
import 'package:zaki_workspace/src/i18n/i18n.dart';
import 'package:zaki_workspace/src/store/kv_store.dart';
import 'package:zaki_workspace/src/theme/glass.dart';
import 'package:zaki_workspace/src/work/work_text.dart';

import 'support/chat_fixtures.dart';
import 'support/docs_fixtures.dart';
import 'support/fakes.dart';
import 'support/projects_fixtures.dart';
import 'support/work_fixtures.dart';

class RecordingKv extends MemoryKvStore {
  final List<String> written = <String>[];

  @override
  Future<void> write(String key, Object? value) {
    written.add(key);
    return super.write(key, value);
  }
}

Future<FakeDocsServer> openApp(WidgetTester tester, {void Function(FakeDocsServer s)? setUp, KvStore? kv}) async {
  final api = FakeApi(signedIn: true);
  final chat = FakeChatServer(api);
  chat.rows = <Map<String, dynamic>>[row('dm1', title: 'سارة')];
  FakeWorkServer(api);
  final projects = FakeProjectsServer(api);
  projects.projects = projectsJson();
  final server = FakeDocsServer(api);
  setUp?.call(server);
  final r = rig(api: api, kv: kv);
  tester.view.physicalSize = const Size(800, 1600);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(overrides: r.overrides, child: const ZakiApp()));
  await tester.pumpAndSettle();
  return server;
}

Future<void> tapKey(WidgetTester tester, String key) async {
  // the «المزيد» list is lazy and keeps growing: a tile at the bottom edge (under the bar) or below it is scrolled up first
  if (key.startsWith('home-')) {
    if (find.byKey(Key(key)).evaluate().isEmpty) {
      await tester.drag(find.byType(ListView).first, const Offset(0, 4000)); // back to the top, wherever the list was left
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.byKey(Key(key)), 300);
    }
    final dy = tester.getCenter(find.byKey(Key(key))).dy;
    if (dy > 560) {
      await Scrollable.ensureVisible(tester.element(find.byKey(Key(key))), alignment: 0.3);
      await tester.pumpAndSettle();
    }
  }
  await tester.ensureVisible(find.byKey(Key(key)));
  await tester.tap(find.byKey(Key(key)));
  await tester.pumpAndSettle();
}

Future<void> openDocuments(WidgetTester tester) async {
  await tapKey(tester, 'nav-me');
  await tapKey(tester, 'home-documents');
}

void main() {
  test('links of the site', () {
    expect(appRouteOf('/documents'), '/documents');
    expect(appRouteOf('/documents/d1'), '/document/d1');
  });

  testWidgets('the library place has its three tabs: files, documents and products move into each other under the same bar at the bottom', (tester) async {
    await openApp(tester, setUp: (s) => s.docs['d1'] = docJson('d1', 'خطة الإطلاق', 'نص'));
    await tapKey(tester, 'nav-files');
    expect(find.byKey(const Key('library-tabs')), findsOneWidget);
    await tapKey(tester, 'library-tab-documents');
    expect(find.byKey(const Key('doc-d1')), findsOneWidget);
    expect(find.byKey(const Key('nav-bar')), findsOneWidget, reason: 'the bar of the places stays: the documents are still the library');
    expect(find.byKey(const Key('library-tabs')), findsOneWidget);
    await tapKey(tester, 'library-tab-knowledge');
    expect(find.byKey(const Key('knowledge-search')), findsOneWidget);
    expect(find.byKey(const Key('nav-bar')), findsOneWidget);
    await tapKey(tester, 'library-tab-files');
    expect(find.byKey(const Key('files-title')), findsOneWidget);
  });

  testWidgets('the list shows the space\'s documents with the shared mark', (tester) async {
    await openApp(tester, setUp: (s) {
      s.docs['d1'] = docJson('d1', 'خطة الإطلاق', 'نص');
      s.docs['d2'] = docJson('d2', 'دليل الشريك', 'نص', shared: true);
    });
    await openDocuments(tester);
    expect(find.byKey(const Key('doc-d1')), findsOneWidget);
    expect(find.descendant(of: find.byKey(const Key('doc-d2')), matching: find.textContaining(tr('docs.badge_shared'))), findsOneWidget);
    expect(find.descendant(of: find.byKey(const Key('doc-d1')), matching: find.textContaining(tr('docs.badge_shared'))), findsNothing);
  });

  testWidgets('a person in no space is told so', (tester) async {
    await openApp(tester, setUp: (s) => s.currentSpaceId = null);
    await openDocuments(tester);
    expect(find.byKey(const Key('documents-no-space')), findsOneWidget);
  });

  testWidgets('a person who may not write sees no «new» button, and the text is read only', (tester) async {
    await openApp(tester, setUp: (s) {
      s.canCreate = false;
      s.docs['d1'] = docJson('d1', 'خطة', 'نص للقراءة', canWrite: false, canManage: false);
    });
    await openDocuments(tester);
    expect(find.byKey(const Key('document-new')), findsNothing);
    await tapKey(tester, 'doc-d1');
    expect(tester.widget<TextField>(find.byKey(const Key('doc-body'))).enabled, isFalse);
    expect(find.byKey(const Key('doc-save')), findsNothing);
    expect(find.text(tr('docs.save.readonly')), findsOneWidget);
    expect(find.byKey(const Key('doc-share')), findsNothing);
  });

  testWidgets('a new document asks for its title, is created in the space and opens', (tester) async {
    final s = await openApp(tester);
    await openDocuments(tester);
    await tapKey(tester, 'document-new');
    await tester.enterText(find.byKey(const Key('ask-text')), 'محضر الاجتماع');
    await tester.pump();
    await tester.tap(find.byKey(const Key('ask-ok')));
    await tester.pumpAndSettle();
    final body = s.wrote('POST', '/api/documents').single.body! as Map;
    expect(body, <String, dynamic>{'spaceId': 's1', 'title': 'محضر الاجتماع'});
    expect(find.byKey(const Key('doc-body')), findsOneWidget);
  });

  testWidgets('saving sends the version the person started from, then the next save uses the new one', (tester) async {
    final s = await openApp(tester, setUp: (s) => s.docs['d1'] = docJson('d1', 'خطة', 'نص أول'));
    await openDocuments(tester);
    await tapKey(tester, 'doc-d1');
    // «حفظ» is a round glass button in the head since step 7e
    expect(tester.widget<GlassButton>(find.byKey(const Key('doc-save'))).onPressed, isNull, reason: 'nothing changed, nothing to save');
    await tester.enterText(find.byKey(const Key('doc-body')), 'نص معدّل');
    await tester.pump();
    await tapKey(tester, 'doc-save');
    expect((s.wrote('PATCH', '/api/documents/d1').single.body! as Map)['version'], 1);
    expect(find.text(tr('docs.save.saved')), findsWidgets);
    await tester.enterText(find.byKey(const Key('doc-body')), 'نص معدّل ثانية');
    await tester.pump();
    await tapKey(tester, 'doc-save');
    expect((s.wrote('PATCH', '/api/documents/d1').last.body! as Map)['version'], 2);
  });

  testWidgets('an empty title is not sent', (tester) async {
    final s = await openApp(tester, setUp: (s) => s.docs['d1'] = docJson('d1', 'خطة', 'نص'));
    await openDocuments(tester);
    await tapKey(tester, 'doc-d1');
    await tester.enterText(find.byKey(const Key('doc-title')), '  ');
    await tester.pump();
    await tapKey(tester, 'doc-save');
    expect(s.wrote('PATCH', '/api/documents/d1'), isEmpty);
    expect(find.text(tr('docs.save.title_needed')), findsOneWidget);
  });

  group('somebody saved first (409)', () {
    Future<FakeDocsServer> conflict(WidgetTester tester) async {
      final s = await openApp(tester, setUp: (s) => s.docs['d1'] = docJson('d1', 'خطة', 'نص أول'));
      await openDocuments(tester);
      await tapKey(tester, 'doc-d1');
      s.otherSaves('d1', 'نص ليلى');
      await tester.enterText(find.byKey(const Key('doc-body')), 'نصي أنا');
      await tester.pump();
      await tapKey(tester, 'doc-save');
      return s;
    }

    testWidgets('nothing is overwritten and both copies are offered; «خلّي نسختي» saves on the newest version', (tester) async {
      final s = await conflict(tester);
      expect(find.byKey(const Key('doc-conflict')), findsOneWidget);
      expect(s.docs['d1']!['content'], 'نص ليلى', reason: 'the other person\'s text is still the stored one');
      expect(tester.widget<TextField>(find.byKey(const Key('doc-body'))).controller!.text, 'نصي أنا', reason: 'the typed text stays');
      await tapKey(tester, 'doc-keep-mine');
      expect(s.docs['d1']!['content'], 'نصي أنا');
      expect((s.wrote('PATCH', '/api/documents/d1').last.body! as Map)['version'], 2);
      expect(find.byKey(const Key('doc-conflict')), findsNothing);
    });

    testWidgets('«خذ نسختهم» asks first, then replaces the screen\'s text', (tester) async {
      await conflict(tester);
      await tapKey(tester, 'doc-take-theirs');
      await tapKey(tester, 'confirm-cancel');
      expect(tester.widget<TextField>(find.byKey(const Key('doc-body'))).controller!.text, 'نصي أنا');
      await tapKey(tester, 'doc-take-theirs');
      await tapKey(tester, 'confirm-ok');
      expect(tester.widget<TextField>(find.byKey(const Key('doc-body'))).controller!.text, 'نص ليلى');
      expect(find.byKey(const Key('doc-conflict')), findsNothing);
    });
  });

  testWidgets('leaving with unsaved text asks first', (tester) async {
    await openApp(tester, setUp: (s) => s.docs['d1'] = docJson('d1', 'خطة', 'نص'));
    await openDocuments(tester);
    await tapKey(tester, 'doc-d1');
    await tester.enterText(find.byKey(const Key('doc-body')), 'تعديل');
    await tester.pump();
    await tapKey(tester, 'document-back');
    expect(find.text(tr('docs.leave')), findsOneWidget);
    await tapKey(tester, 'confirm-cancel');
    expect(find.byKey(const Key('doc-body')), findsOneWidget);
    await tapKey(tester, 'document-back');
    await tapKey(tester, 'confirm-ok');
    expect(find.byKey(const Key('documents-list')), findsOneWidget);
  });

  testWidgets('sharing with partners shows the site\'s warning and fix, asks first, and can be taken back', (tester) async {
    final s = await openApp(tester, setUp: (s) => s.docs['d1'] = docJson('d1', 'خطة', 'نص'));
    await openDocuments(tester);
    await tapKey(tester, 'doc-d1');
    expect(find.textContaining(tr('docs.share.warn')), findsOneWidget);
    expect(find.textContaining(tr('docs.share.fix')), findsOneWidget);
    await tapKey(tester, 'doc-share');
    await tapKey(tester, 'confirm-cancel');
    expect(s.wrote('POST', '/share'), isEmpty);
    await tapKey(tester, 'doc-share');
    await tapKey(tester, 'confirm-ok');
    expect((s.wrote('POST', '/share').single.body! as Map)['shared'], isTrue);
    await tapKey(tester, 'doc-share');
    expect((s.wrote('POST', '/share').last.body! as Map)['shared'], isFalse, reason: 'taking it back needs no question');
  });

  testWidgets('deleting asks first and goes back to the list without it', (tester) async {
    final s = await openApp(tester, setUp: (s) => s.docs['d1'] = docJson('d1', 'خطة', 'نص'));
    await openDocuments(tester);
    await tapKey(tester, 'doc-d1');
    await tapKey(tester, 'doc-delete');
    await tapKey(tester, 'confirm-cancel');
    expect(s.wrote('DELETE', '/api/documents/d1'), isEmpty);
    await tapKey(tester, 'doc-delete');
    await tapKey(tester, 'confirm-ok');
    expect(s.wrote('DELETE', '/api/documents/d1'), hasLength(1));
    expect(find.byKey(const Key('doc-d1')), findsNothing);
  });

  testWidgets('no document text is written to the phone\'s local copy', (tester) async {
    final kv = RecordingKv();
    await openApp(tester, kv: kv, setUp: (s) => s.docs['d1'] = docJson('d1', 'خطة', 'نص سري'));
    await openDocuments(tester);
    await tapKey(tester, 'doc-d1');
    expect(kv.written.where((k) => k.contains('doc')), isEmpty);
  });
}
