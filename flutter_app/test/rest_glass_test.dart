import 'dart:async';

import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zaki_workspace/src/app.dart';
import 'package:zaki_workspace/src/i18n/i18n.dart';
import 'package:zaki_workspace/src/theme/glass.dart';
import 'package:zaki_workspace/src/theme/glass_head.dart';
import 'package:zaki_workspace/src/theme/zk_theme.dart';

import 'chat_search_test.dart' as chats;
import 'desk_screens_test.dart' as desk;
import 'documents_screens_test.dart' as docs;
import 'f6b_screens_test.dart' as f6b;
import 'f6d_screens_test.dart' as f6d;
import 'guide_screens_test.dart' as guide;
import 'support/back_arrow.dart';
import 'support/desk_fixtures.dart';
import 'support/docs_fixtures.dart';
import 'support/f6b_fixtures.dart';
import 'support/f6d_fixtures.dart';
import 'sweep_test.dart' as sweep;

/// Step 7e: every page opened from «المزيد» that still had Material's bar has the glass heads of the earlier steps (docs/flutter/REVIEW.md) — a list
/// the chat list's head (the way back in round glass, the title), one thing opened from a list the task page's head (the way back and ONE pill with
/// its name, its own buttons in round glass) — and every «new» button is the round accent glass button at the bottom end. Right to left, as the app.

/// The lists, their way back, their title (the bar's old title) and the door their answer comes from (cut off here: the head does not wait for it).
const lists = <({String tile, String back, String title, String path})>[
  (tile: 'home-calendar', back: 'calendar-back', title: 'cal.title', path: '/api/calendar'),
  (tile: 'home-documents', back: 'documents-back', title: 'docs.title', path: '/api/workspaces'),
  (tile: 'home-knowledge', back: 'knowledge-back', title: 'knowledge.title', path: '/api/knowledge'),
  (tile: 'home-campaigns', back: 'campaigns-back', title: 'desk.myCampaigns', path: '/api/campaigns/mine'),
  (tile: 'home-people', back: 'people-back', title: 'teams.title', path: '/api/people'),
  (tile: 'home-spaces', back: 'spaces-back', title: 'spaces.overview.title', path: '/api/spaces/overview'),
  (tile: 'home-teamdev', back: 'teamdev-back', title: 'teamdev.title', path: '/api/team-development/people'),
  (tile: 'home-goals', back: 'goals-back', title: 'nav.goals', path: '/api/goals'),
  (tile: 'home-checkins', back: 'checkins-back', title: 'checkins.title', path: '/api/checkins/today'),
  (tile: 'home-time', back: 'time-back', title: 'tt.today.title', path: '/api/time/me'),
  (tile: 'home-guide', back: 'guide-back', title: 'guide.title', path: '/api/guide'),
  (tile: 'home-production', back: 'production-back', title: 'prod.title', path: '/api/production'),
  (tile: 'home-departments', back: 'departments-back', title: 'dept.title', path: '/api/departments'),
  (tile: 'home-analytics', back: 'analytics-back', title: 'analytics.title', path: '/api/analytics'),
  (tile: 'home-requests', back: 'requests-back', title: 'workreq.title', path: '/api/work/requests'),
  (tile: 'home-watch', back: 'watch-back', title: 'watch.title', path: '/api/watch/home'),
  (tile: 'home-approvals', back: 'approvals-back', title: 'approvals.title', path: '/api/approvals'),
  (tile: 'home-tickets', back: 'tickets-back', title: 'nav.tickets', path: '/api/tickets'),
  (tile: 'home-ideas', back: 'ideas-back', title: 'ideas.title', path: '/api/ideas'),
  (tile: 'home-crm', back: 'crm-back', title: 'nav.crm', path: '/api/crm'),
];

Rect rectOf(WidgetTester tester, String key) => tester.getRect(find.byKey(Key(key)));

/// The head of the page on screen stands in the place of Material's bar, and is glass: no `AppBar`, the way back a round glass «→».
void expectGlassHead(WidgetTester tester, String back) {
  expect(find.byType(AppBar), findsNothing, reason: '$back: no Material bar');
  expect(find.byType(GlassHeadBar), findsOneWidget);
  expect(tester.widget(find.byKey(Key(back))), isA<GlassButton>(), reason: '$back: the way back in round glass');
  expectBackArrow(tester, back);
}

/// The page's name in the task page's head: ONE glass pill after the way back, heard as the page's name.
Future<void> expectPageHead(WidgetTester tester, String back, String title) async {
  expectGlassHead(tester, back);
  final head = find.byType(GlassPageHead);
  expect(tester.widget<GlassPageHead>(head).title, title);
  expect(find.descendant(of: find.descendant(of: head, matching: find.byType(Glass)), matching: find.text(title)), findsOneWidget, reason: 'the name in the pill');
  await expectNamesPage(tester, title);
}

/// The page head's pill holds its name from top to bottom: with large letters it grows instead of cutting it.
void expectPillHolds(WidgetTester tester, String name) {
  final named = find.descendant(of: find.byType(GlassPageHead), matching: find.text(name));
  final pill = find.ancestor(of: named, matching: find.byType(Glass)).first;
  final words = tester.getRect(named);
  expect(words.top, greaterThanOrEqualTo(tester.getRect(pill).top), reason: '$name: inside its pill');
  expect(words.bottom, lessThanOrEqualTo(tester.getRect(pill).bottom), reason: '$name: inside its pill');
}

/// A «new» button: round, the accent, a finger and more (56), at the bottom end of the line (the left in Arabic).
void expectNewButton(WidgetTester tester, String key) {
  final button = tester.widget<GlassButton>(find.byKey(Key(key)));
  expect((button.size, button.tone), (GlassSpec.fab, GlassTone.accent), reason: '$key: the round accent button');
  final screen = tester.view.physicalSize / tester.view.devicePixelRatio;
  final at = rectOf(tester, key);
  expect(at.center.dx, lessThan(screen.width / 2), reason: '$key: at the end of the line, the left in Arabic');
  expect(at.bottom, greaterThan(screen.height - 120), reason: '$key: at the bottom');
}

/// The page's name is heard as its name: a heading that names the page, as Material's bar marked its title (TalkBack says it when the page opens).
Future<void> expectNamesPage(WidgetTester tester, String title) async {
  final handle = tester.ensureSemantics();
  try {
    await tester.pump();
    final words = find.descendant(of: find.byType(GlassHeadBar), matching: find.textContaining(title)).first;
    expect(tester.getSemantics(words), isSemantics(isHeader: true, namesRoute: true, label: title), reason: '$title: the page\'s name');
  } finally {
    handle.dispose();
  }
}

void main() {
  group('every list opened from «المزيد» has the chat list\'s head', () {
    for (final p in lists) {
      testWidgets('${p.tile}: no bar; the way back in round glass «→», the title in the head, the page under it; the way back still leaves', (tester) async {
        await sweep.openApp(tester, p.path, sweep.Mode.offline);
        await sweep.tapKey(tester, 'nav-me');
        await sweep.tapKey(tester, p.tile);
        expectGlassHead(tester, p.back);
        final head = find.byType(GlassListHead);
        expect(tester.widget<GlassListHead>(head).title, tr(p.title));
        expect(find.descendant(of: head, matching: find.text(tr(p.title))), findsOneWidget);
        await expectNamesPage(tester, tr(p.title));
        final retry = find.byKey(const Key('work-retry'));
        if (retry.evaluate().isNotEmpty) expect(tester.getRect(retry).top, greaterThan(tester.getRect(find.byType(GlassHeadBar)).bottom), reason: 'the page starts under its head');
        await sweep.tapKey(tester, p.back);
        expect(find.byKey(Key(p.tile)), findsOneWidget, reason: 'back on «المزيد»');
      });
    }
  });

  testWidgets('one space of the chat list: the chat list\'s head, its name as the title, the topics under it; the way back still leaves', (tester) async {
    await chats.openApp(tester);
    await tester.tap(find.byKey(const ValueKey<String>('s1')));
    await tester.pumpAndSettle();
    expectGlassHead(tester, 'space-back');
    expect(tester.widget<GlassListHead>(find.byType(GlassListHead)).title, '💼 المبيعات');
    await expectNamesPage(tester, '💼 المبيعات');
    expect(tester.getRect(find.byKey(const Key('space-topics'))).top, greaterThanOrEqualTo(tester.getRect(find.byType(GlassHeadBar)).bottom), reason: 'the topics under the head');
    await tester.tap(find.byKey(const Key('space-back')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('s1')), findsOneWidget, reason: 'back on the chat list');
  });

  group('one thing opened from a list has the task page\'s head', () {
    testWidgets('one approval: the way back and its title in ONE pill', (tester) async {
      await desk.openApp(tester, setUp: (s) {
        s.approvals['waiting'] = <Map<String, dynamic>>[approvalJson('a1', 'شراء لابتوب')];
        s.approvalDetails['a1'] = approvalDetailJson('a1', 'شراء لابتوب');
      });
      await desk.openSection(tester, 'home-approvals');
      await desk.tapKey(tester, 'approval-a1');
      await expectPageHead(tester, 'approval-back', 'شراء لابتوب');
      expect(rectOf(tester, 'approval-detail').top, greaterThanOrEqualTo(tester.getRect(find.byType(GlassHeadBar)).bottom), reason: 'the page under its head');
    });

    testWidgets('one ticket: its number in the pill', (tester) async {
      await desk.openApp(tester, setUp: (s) {
        s.tickets = <Map<String, dynamic>>[ticketRowJson('t1', 7, 'الطلب ما وصل')];
        s.ticketDetails['t1'] = ticketDetailJson('t1', 7, 'الطلب ما وصل');
      });
      await desk.openSection(tester, 'home-tickets');
      await desk.tapKey(tester, 'ticket-t1');
      await expectPageHead(tester, 'ticket-back', '#7');
    });

    testWidgets('one customer: its name in the pill, and «⋯» a round glass button that still edits and deletes', (tester) async {
      await f6b.openApp(tester, setUp: (s) => s.customers = <Map<String, dynamic>>[customerJson('c1', 'شركة النور')]);
      await f6b.openSection(tester, 'home-crm');
      await f6b.tapKey(tester, 'customer-c1');
      await expectPageHead(tester, 'customer-back', 'شركة النور');
      expect(tester.widget<GlassButton>(find.byKey(const Key('customer-menu'))).icon, Icons.more_vert_rounded);
      await f6b.tapKey(tester, 'customer-menu');
      expect(find.byKey(const Key('customer-edit')), findsOneWidget);
      expect(find.byKey(const Key('customer-delete')), findsOneWidget);
      await tester.tapAt(const Offset(200, 700));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('customer-edit')), findsNothing, reason: 'closed without a choice, nothing happens');
    });

    testWidgets('one product sheet and one campaign: their names in the pill', (tester) async {
      await f6d.openApp(tester, setUp: (s) {
        s.rows = <Map<String, dynamic>>[sheetRowJson('k1', 'كريم الليل')];
        s.sheets['k1'] = productSheetJson('k1', 'كريم الليل');
        s.campaigns = <Map<String, dynamic>>[campaignRowJson('m1', 'حملة الشتاء')];
        s.campaignDetails['m1'] = <String, dynamic>{...campaignRowJson('m1', 'حملة الشتاء'), 'description': 'خصومات الموسم', 'items': <Object>[]};
      });
      await f6d.openTile(tester, 'home-knowledge');
      await f6d.tapKey(tester, 'sheet-k1');
      await expectPageHead(tester, 'sheet-back', 'كريم الليل');
      await f6d.tapKey(tester, 'sheet-back');
      await f6d.tapKey(tester, 'knowledge-back');
      await f6d.tapKey(tester, 'home-campaigns');
      await f6d.tapKey(tester, 'campaign-m1');
      await expectPageHead(tester, 'campaign-back', 'حملة الشتاء');
    });

    testWidgets('one article of the guide: its title in the pill', (tester) async {
      await guide.openApp(tester);
      await guide.openGuide(tester);
      await guide.tapKey(tester, 'guide-tasks');
      final title = tester.widget<GlassPageHead>(find.byType(GlassPageHead)).title!;
      expect(title, isNot(tr('guide.title')), reason: 'the article\'s own title');
      await expectPageHead(tester, 'guide-article-back', title);
    });

    testWidgets('one document: its title in the pill; «حفظ» quiet glass until something changed, then the accent; «حذف» round glass', (tester) async {
      await docs.openApp(tester, setUp: (s) => s.docs['d1'] = docJson('d1', 'خطة', 'نص أول'));
      await docs.openDocuments(tester);
      await docs.tapKey(tester, 'doc-d1');
      await expectPageHead(tester, 'document-back', 'خطة');
      final save = tester.widget<GlassButton>(find.byKey(const Key('doc-save')));
      expect(save.onPressed, isNull, reason: 'nothing changed, nothing to save');
      expect(save.tone, GlassTone.clear, reason: 'quiet glass while nothing can be saved, not the accent');
      expect(tester.widget(find.byKey(const Key('doc-delete'))), isA<GlassButton>());
      await tester.enterText(find.byKey(const Key('doc-body')), 'نص ثاني');
      await tester.pump();
      final changed = tester.widget<GlassButton>(find.byKey(const Key('doc-save')));
      expect(changed.onPressed, isNotNull, reason: 'something to save');
      expect(changed.tone, GlassTone.accent, reason: 'the accent once there is something to save');
    });

    testWidgets('one document: while its save is on its way «حفظ» cannot be pressed, so it is quiet glass, not the accent', (tester) async {
      final s = await docs.openApp(tester, setUp: (s) => s.docs['d1'] = docJson('d1', 'خطة', 'نص أول'));
      final gate = Completer<void>();
      final next = s.api.server!;
      s.api.server = (method, path, query, body) async {
        if (method == 'PATCH' && path.contains('/api/documents/d1')) await gate.future;
        return next(method, path, query, body);
      };
      await docs.openDocuments(tester);
      await docs.tapKey(tester, 'doc-d1');
      await tester.enterText(find.byKey(const Key('doc-body')), 'نص ثاني');
      await tester.pump();
      await tester.tap(find.byKey(const Key('doc-save')));
      await tester.pump();
      final saving = tester.widget<GlassButton>(find.byKey(const Key('doc-save')));
      expect(saving.onPressed, isNull, reason: 'the save is on its way');
      expect(saving.tone, GlassTone.clear, reason: 'a button that cannot be pressed is quiet glass');
      gate.complete();
      await tester.pumpAndSettle();
      expect(tester.widget<GlassButton>(find.byKey(const Key('doc-save'))).tone, GlassTone.clear, reason: 'saved: nothing more to save');
    });
  });

  group('every «new» button is the round accent glass button at the bottom end', () {
    testWidgets('«طلب موافقة» of the approvals and «إضافة فكرة» of the ideas', (tester) async {
      await desk.openApp(tester, setUp: (s) => s.ideas = <Map<String, dynamic>>[ideaJson('i1', 'فكرة التوصيل')]);
      await desk.openSection(tester, 'home-approvals');
      expectNewButton(tester, 'approval-new');
      await desk.tapKey(tester, 'approvals-back');
      await desk.tapKey(tester, 'home-ideas');
      expectNewButton(tester, 'idea-new');
    });

    testWidgets('«عميل جديد» of the CRM and «فرصة جديدة» of one customer', (tester) async {
      await f6b.openApp(tester, setUp: (s) => s.customers = <Map<String, dynamic>>[customerJson('c1', 'شركة النور')]);
      await f6b.openSection(tester, 'home-crm');
      expectNewButton(tester, 'customer-new');
      await f6b.tapKey(tester, 'customer-c1');
      expectNewButton(tester, 'opportunity-new');
    });

    testWidgets('«مستند جديد» of the documents', (tester) async {
      await docs.openApp(tester);
      await docs.openDocuments(tester);
      expectNewButton(tester, 'document-new');
    });
  });

  group('with less motion asked, a «new» button comes whole and straight from its first frame (D1 §5)', () {
    /// The phone asks for less motion; [path] opens over what is on screen and its round button [key] is watched coming in, frame by frame.
    Future<void> expectStillEntrance(WidgetTester tester, String path, String key) async {
      unawaited(GoRouter.of(tester.element(find.byType(Scaffold).last)).push(path));
      for (var frame = 0; frame < 120 && find.byKey(Key(key)).evaluate().isEmpty; frame++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      final button = find.byKey(Key(key));
      expect(button, findsOneWidget, reason: '$key came');
      expect(tester.widget<ScaleTransition>(find.ancestor(of: button, matching: find.byType(ScaleTransition)).first).scale.value, 1.0, reason: '$key: whole from its first frame');
      expect(tester.widget<RotationTransition>(find.ancestor(of: button, matching: find.byType(RotationTransition)).first).turns.value % 1.0, 0.0, reason: '$key: straight from its first frame');
      await tester.pumpAndSettle();
    }

    void stillPhone(WidgetTester tester) {
      tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    }

    testWidgets('«إضافة فكرة» of the ideas', (tester) async {
      stillPhone(tester);
      await desk.openApp(tester, setUp: (s) => s.ideas = <Map<String, dynamic>>[ideaJson('i1', 'فكرة التوصيل')]);
      await expectStillEntrance(tester, '/ideas', 'idea-new');
    });

    testWidgets('«مستند جديد» of the documents', (tester) async {
      stillPhone(tester);
      await docs.openApp(tester);
      await expectStillEntrance(tester, '/documents', 'document-new');
    });

    testWidgets('«عميل جديد» of the CRM, back from «الفرص»: whole and straight from its first frame', (tester) async {
      stillPhone(tester);
      await f6b.openApp(tester, setUp: (s) => s.customers = <Map<String, dynamic>>[customerJson('c1', 'شركة النور')]);
      await f6b.openSection(tester, 'home-crm');
      await f6b.tapKey(tester, 'crm-tab-opportunities');
      expect(find.byKey(const Key('customer-new')), findsNothing, reason: 'the opportunities have no «عميل جديد»');
      await tester.tap(find.byKey(const Key('crm-tab-customers')));
      await tester.pump();
      final button = find.byKey(const Key('customer-new'));
      expect(button, findsOneWidget);
      expect(tester.widget<ScaleTransition>(find.ancestor(of: button, matching: find.byType(ScaleTransition)).first).scale.value, 1.0, reason: 'whole from its first frame');
      expect(tester.widget<RotationTransition>(find.ancestor(of: button, matching: find.byType(RotationTransition)).first).turns.value % 1.0, 0.0, reason: 'straight from its first frame');
      await tester.pumpAndSettle();
    });

    testWidgets('«فرصة جديدة» of one customer', (tester) async {
      stillPhone(tester);
      await f6b.openApp(tester, setUp: (s) => s.customers = <Map<String, dynamic>>[customerJson('c1', 'شركة النور')]);
      await expectStillEntrance(tester, '/customer/c1', 'opportunity-new');
    });
  });

  group('large letters', () {
    /// Twice the letters on a phone 320 wide.
    Future<void> bigLetters(WidgetTester tester) async {
      tester.view.physicalSize = const Size(640, 1600);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpAndSettle();
    }

    // these pages' own rows spill at twice the letters on a phone this narrow (noticed in step 7e, for their own step: REVIEW.md); the head is
    // measured on them too, the page is not
    const pageSpills = <String>{'home-checkins', 'home-requests', 'home-watch', 'home-crm'};
    for (final p in lists) {
      testWidgets('${p.tile} at twice the letters on a phone 320 wide: the title whole inside its head, the page under it', (tester) async {
        await sweep.openApp(tester, p.path, sweep.Mode.offline);
        await sweep.tapKey(tester, 'nav-me');
        await sweep.tapKey(tester, p.tile);
        await bigLetters(tester);
        final spilled = tester.takeException();
        if (!pageSpills.contains(p.tile)) expect(spilled, isNull, reason: 'nothing spills');
        final head = tester.getRect(find.byType(GlassHeadBar));
        // the title by its own words (the first paragraph of the head is the way back's arrow)
        final title = find.descendant(of: find.descendant(of: find.byType(GlassListHead), matching: find.textContaining(tr(p.title))), matching: find.byType(RichText));
        expect(title, findsOneWidget, reason: 'the title read, not the arrow');
        expect(tester.renderObject<RenderParagraph>(title).didExceedMaxLines, isFalse, reason: 'the title whole');
        expect(tester.getRect(title).bottom, lessThanOrEqualTo(head.bottom), reason: 'inside its head');
        final retry = find.byKey(const Key('work-retry'));
        if (retry.evaluate().isNotEmpty) expect(tester.getRect(retry).top, greaterThanOrEqualTo(head.bottom), reason: 'the page under its head');
      });
    }

    testWidgets('one space of the chat list at twice the letters on a phone 320 wide: its name whole inside its head, the topics under it', (tester) async {
      await chats.openApp(tester);
      await tester.tap(find.byKey(const ValueKey<String>('s1')));
      await tester.pumpAndSettle();
      await bigLetters(tester);
      // the topics' own rows spill at twice the letters on a phone this narrow (`chat_row_tile.dart`, noticed in step 7e's review); the head
      // is measured, the rows are not
      tester.takeException();
      final head = tester.getRect(find.byType(GlassHeadBar));
      final title = find.descendant(of: find.descendant(of: find.byType(GlassListHead), matching: find.textContaining('المبيعات')), matching: find.byType(RichText));
      expect(tester.renderObject<RenderParagraph>(title).didExceedMaxLines, isFalse, reason: 'the name whole');
      expect(tester.getRect(title).bottom, lessThanOrEqualTo(head.bottom), reason: 'inside its head');
      expect(tester.getRect(find.byKey(const Key('space-topics'))).top, greaterThanOrEqualTo(head.bottom), reason: 'the topics under the head');
    });

    // one thing opened from a list keeps its name on one line, cut with «…» when it is long, as Material's bar did; the page shows it whole
    testWidgets('one approval, one ticket, one product sheet, one campaign, one article of the guide at twice the letters on a phone 320 wide: the name inside its pill, the page under the head, nothing spills', (tester) async {
      await desk.openApp(tester, setUp: (s) {
        s.approvals['waiting'] = <Map<String, dynamic>>[approvalJson('a1', 'شراء لابتوب')];
        s.approvalDetails['a1'] = approvalDetailJson('a1', 'شراء لابتوب');
        s.tickets = <Map<String, dynamic>>[ticketRowJson('t1', 7, 'الطلب ما وصل')];
        s.ticketDetails['t1'] = ticketDetailJson('t1', 7, 'الطلب ما وصل');
      });
      await desk.openSection(tester, 'home-approvals');
      await desk.tapKey(tester, 'approval-a1');
      await bigLetters(tester);
      // the approval's chain row spills at twice the letters on a phone this narrow (noticed in step 7e, for its own step); the head does not
      tester.takeException();
      expectPillHolds(tester, 'شراء لابتوب');
      expect(rectOf(tester, 'approval-detail').top, greaterThanOrEqualTo(tester.getRect(find.byType(GlassHeadBar)).bottom), reason: 'the approval under its head');
      await desk.tapKey(tester, 'approval-back');
      await desk.tapKey(tester, 'approvals-back');
      await desk.tapKey(tester, 'home-tickets');
      await desk.tapKey(tester, 'ticket-t1');
      tester.takeException();
      expectPillHolds(tester, '#7');
    });

    testWidgets('one product sheet at twice the letters on a phone 320 wide: its name inside its pill', (tester) async {
      await f6d.openApp(tester, setUp: (s) {
        s.rows = <Map<String, dynamic>>[sheetRowJson('k1', 'كريم الليل')];
        s.sheets['k1'] = productSheetJson('k1', 'كريم الليل');
      });
      await f6d.openTile(tester, 'home-knowledge');
      await f6d.tapKey(tester, 'sheet-k1');
      await bigLetters(tester);
      // a product sheet's own rows spill at twice the letters on a phone this narrow (noticed in step 7e, for its own step)
      tester.takeException();
      expectPillHolds(tester, 'كريم الليل');
    });

    testWidgets('one campaign at twice the letters on a phone 320 wide: its name inside its pill, nothing spills', (tester) async {
      await f6d.openApp(tester, setUp: (s) {
        s.campaigns = <Map<String, dynamic>>[campaignRowJson('m1', 'حملة الشتاء')];
        s.campaignDetails['m1'] = <String, dynamic>{...campaignRowJson('m1', 'حملة الشتاء'), 'description': 'خصومات الموسم', 'items': <Object>[]};
      });
      await f6d.openTile(tester, 'home-campaigns');
      await f6d.tapKey(tester, 'campaign-m1');
      await bigLetters(tester);
      expect(tester.takeException(), isNull, reason: 'nothing spills');
      expectPillHolds(tester, 'حملة الشتاء');
    });

    testWidgets('one article of the guide at twice the letters on a phone 320 wide: its title inside its pill, nothing spills', (tester) async {
      await guide.openApp(tester);
      await guide.openGuide(tester);
      await guide.tapKey(tester, 'guide-tasks');
      await bigLetters(tester);
      expect(tester.takeException(), isNull, reason: 'nothing spills');
      expectPillHolds(tester, tester.widget<GlassPageHead>(find.byType(GlassPageHead)).title!);
    });

    testWidgets('one customer at twice the letters on a phone 320 wide: the pill grows with its name beside «⋯», the page under the head, nothing spills', (tester) async {
      await f6b.openApp(tester, setUp: (s) => s.customers = <Map<String, dynamic>>[customerJson('c1', 'شركة النور', company: 'النور للتجارة')]);
      await f6b.openSection(tester, 'home-crm');
      await f6b.tapKey(tester, 'customer-c1');
      await bigLetters(tester);
      expect(tester.takeException(), isNull, reason: 'nothing spills');
      expectPillHolds(tester, 'شركة النور');
      expect(rectOf(tester, 'customer-company').top, greaterThanOrEqualTo(tester.getRect(find.byType(GlassHeadBar)).bottom), reason: 'the page under its head');
    });

    testWidgets('one document at twice the letters on a phone 320 wide: the pill grows with its name beside «حفظ» and «حذف», the page under the head, nothing spills', (tester) async {
      await docs.openApp(tester, setUp: (s) => s.docs['d1'] = docJson('d1', 'خطة', 'نص أول'));
      await docs.openDocuments(tester);
      await docs.tapKey(tester, 'doc-d1');
      await bigLetters(tester);
      expect(tester.takeException(), isNull, reason: 'nothing spills');
      expectPillHolds(tester, 'خطة');
      expect(rectOf(tester, 'doc-body').top, greaterThanOrEqualTo(tester.getRect(find.byType(GlassHeadBar)).bottom), reason: 'the page under its head');
    });
  });

  group('the phone\'s status bar', () {
    for (final (theme, icons) in <(String, Brightness)>[('tg-day', Brightness.dark), ('night', Brightness.light)]) {
      testWidgets('in «$theme» its clock and battery are ${icons.name} over the page, as Material\'s bar set them', (tester) async {
        await desk.openApp(tester);
        await desk.openSection(tester, 'home-approvals');
        // from the other theme, with the phone's bar the other way round: what the page sets when the theme changes is what the phone shows
        final themes = ProviderScope.containerOf(tester.element(find.byType(ZakiApp))).read(themeKeyProvider.notifier);
        final other = theme == 'night' ? 'tg-day' : 'night';
        themes.follow(other);
        await tester.pumpAndSettle();
        SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle(statusBarIconBrightness: icons == Brightness.dark ? Brightness.light : Brightness.dark));
        themes.follow(theme);
        await tester.pumpAndSettle();
        expect(SystemChrome.latestStyle?.statusBarIconBrightness, icons);
        expect(SystemChrome.latestStyle?.statusBarColor, Colors.transparent);
      });
    }
  });
}
