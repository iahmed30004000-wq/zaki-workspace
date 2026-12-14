import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zaki_workspace/src/app.dart';
import 'package:zaki_workspace/src/approvals/approvals_models.dart';
import 'package:zaki_workspace/src/approvals/approvals_state.dart' show approvalViews;
import 'package:zaki_workspace/src/i18n/i18n.dart';
import 'package:zaki_workspace/src/ideas/ideas_models.dart';
import 'package:zaki_workspace/src/net/api_result.dart' show failureOf;
import 'package:zaki_workspace/src/tickets/tickets_models.dart';
import 'package:zaki_workspace/src/work/work_text.dart';

import 'support/chat_fixtures.dart';
import 'support/desk_fixtures.dart';
import 'support/fakes.dart';
import 'support/menu_lines.dart';
import 'support/projects_fixtures.dart';
import 'support/work_fixtures.dart';

class Rigged {
  Rigged(this.api, this.server);
  final FakeApi api;
  final FakeDeskServer server;
}

Future<Rigged> openApp(WidgetTester tester, {void Function(FakeDeskServer s)? setUp}) async {
  final api = FakeApi(signedIn: true);
  final chat = FakeChatServer(api);
  chat.rows = <Map<String, dynamic>>[row('dm1', title: 'سارة')];
  FakeWorkServer(api);
  final projects = FakeProjectsServer(api);
  projects.projects = projectsJson();
  final server = FakeDeskServer(api);
  setUp?.call(server);
  final r = rig(api: api);
  tester.view.physicalSize = const Size(800, 1600);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(overrides: r.overrides, child: const ZakiApp()));
  await tester.pumpAndSettle();
  return Rigged(api, server);
}

Future<void> tapKey(WidgetTester tester, String key) async {
  await tester.ensureVisible(find.byKey(Key(key)));
  await tester.tap(find.byKey(Key(key)));
  await tester.pumpAndSettle();
}

Future<void> typeAndOk(WidgetTester tester, String text) async {
  await tester.enterText(find.byKey(const Key('ask-text')), text);
  await tester.pump();
  await tester.tap(find.byKey(const Key('ask-ok')));
  await tester.pumpAndSettle();
}

Future<void> openSection(WidgetTester tester, String tile) async {
  await tapKey(tester, 'nav-me');
  await tapKey(tester, tile);
}

void main() {
  group('pure rules', () {
    test('an amount is written with integer arithmetic only', () {
      expect(fmtMinorText(1250), '12.50');
      expect(fmtMinorText(100000), '1,000');
      expect(fmtMinorText(5), '0.05');
      expect(fmtMinorText(-1), '');
    });

    test('the status steps follow the site (tickets and ideas)', () {
      expect(nextStatuses('OPEN'), <String>['IN_PROGRESS', 'RESOLVED', 'CLOSED']);
      expect(nextStatuses('CLOSED'), <String>['OPEN']);
      expect(nextIdeaStatuses('NEW'), <String>['UNDER_REVIEW']);
      expect(nextIdeaStatuses('LAUNCHED'), isEmpty);
    });

    test('a link of the site to an approval opens the phone\'s own screen', () {
      expect(appRouteOf('/approvals/a1'), '/approval/a1');
      expect(appRouteOf('/approvals/forms'), isNull);
      expect(appRouteOf('/tickets'), '/tickets');
      expect(appRouteOf('/ideas'), '/ideas');
    });
  });

  group('approvals', () {
    testWidgets('the three views say the site\'s words, not their keys', (tester) async {
      await openApp(tester);
      await openSection(tester, 'home-approvals');
      for (final v in approvalViews) {
        final label = tester.widget<Text>(find.descendant(of: find.byKey(Key('approvals-view-$v')), matching: find.byType(Text))).data!;
        expect(label, isNot(startsWith('approvals.')), reason: '$v: a word, not a key');
        expect(hasWord('approvals.view.$v'), isTrue, reason: '$v: the site\'s word is in the app\'s list');
      }
    });

    testWidgets('«بانتظاري» lists what waits for the person; the other lists answer from the site', (tester) async {
      await openApp(tester, setUp: (s) {
        s.approvals['waiting'] = <Map<String, dynamic>>[approvalJson('a1', 'شراء لابتوب')];
        s.approvals['mine'] = <Map<String, dynamic>>[approvalJson('a2', 'إجازة', status: 'APPROVED', waitingOn: null)];
      });
      await openSection(tester, 'home-approvals');
      expect(find.byKey(const Key('approval-a1')), findsOneWidget);
      await tapKey(tester, 'approvals-view-mine');
      expect(find.byKey(const Key('approval-a2')), findsOneWidget);
      expect(find.byKey(const Key('approval-a1')), findsNothing);
    });

    testWidgets('«كل الطلبات» for somebody who may not says so', (tester) async {
      await openApp(tester, setUp: (s) => s.viewFailures['all'] = failureOf(403, '{"error":"forbidden","message":"approvals.e.all_denied"}'));
      await openSection(tester, 'home-approvals');
      await tapKey(tester, 'approvals-view-all');
      expect(find.text(tr('approvals.e.all_denied')), findsOneWidget);
    });

    testWidgets('an empty list says so', (tester) async {
      await openApp(tester);
      await openSection(tester, 'home-approvals');
      expect(find.text(tr('approvals.empty.waiting.title')), findsOneWidget);
    });

    testWidgets('an amount the person may see is shown with the site\'s warning and fix; a cut one shows nothing', (tester) async {
      await openApp(tester, setUp: (s) {
        s.approvals['waiting'] = <Map<String, dynamic>>[approvalJson('a1', 'شراء', amount: <String, dynamic>{'minor': 125000, 'currency': 'USD'}), approvalJson('a2', 'مصروف', amountHidden: true)];
        s.approvalDetails['a1'] = approvalDetailJson('a1', 'شراء', amount: <String, dynamic>{'minor': 125000, 'currency': 'USD'});
        s.approvalDetails['a2'] = approvalDetailJson('a2', 'مصروف');
      });
      await openSection(tester, 'home-approvals');
      await tapKey(tester, 'approval-a1');
      expect(find.byKey(const Key('approval-amount')), findsOneWidget);
      expect(find.textContaining('1,250'), findsWidgets);
      expect(find.text(tr('approvals.money_note')), findsOneWidget);
      expect(find.text(tr('approvals.money_fix')), findsOneWidget);
      await tapKey(tester, 'approval-back');
      await tapKey(tester, 'approval-a2');
      expect(find.byKey(const Key('approval-amount')), findsNothing);
    });

    testWidgets('approve goes through with no reason; the buttons go away once decided', (tester) async {
      final app = await openApp(tester, setUp: (s) {
        s.approvals['waiting'] = <Map<String, dynamic>>[approvalJson('a1', 'شراء لابتوب')];
        s.approvalDetails['a1'] = approvalDetailJson('a1', 'شراء لابتوب');
      });
      await openSection(tester, 'home-approvals');
      await tapKey(tester, 'approval-a1');
      expect(find.byKey(const Key('approval-detail')), findsOneWidget);
      expect(find.text('ليلى'), findsOneWidget, reason: 'the chain is shown');
      await tapKey(tester, 'decide-APPROVE');
      final w = app.server.wrote('POST', '/api/approvals/a1/decide');
      expect(w, hasLength(1));
      expect((w.single.body as Map)['decision'], 'APPROVE');
      expect(find.byKey(const Key('decide-APPROVE')), findsNothing);
      expect(find.text(tr('approvals.status.APPROVED')), findsWidgets);
    });

    testWidgets('a rejection needs a reason, and sends it', (tester) async {
      final app = await openApp(tester, setUp: (s) {
        s.approvals['waiting'] = <Map<String, dynamic>>[approvalJson('a1', 'شراء')];
        s.approvalDetails['a1'] = approvalDetailJson('a1', 'شراء');
      });
      await openSection(tester, 'home-approvals');
      await tapKey(tester, 'approval-a1');
      await tapKey(tester, 'decide-REJECT');
      await typeAndOk(tester, '   ');
      expect(app.server.wrote('POST', '/decide'), isEmpty, reason: 'an empty reason sends nothing');
      await tapKey(tester, 'decide-REJECT');
      await typeAndOk(tester, 'السعر عالي');
      final w = app.server.wrote('POST', '/decide');
      expect(w, hasLength(1));
      expect((w.single.body as Map)['reason'], 'السعر عالي');
    });

    testWidgets('a decision that lost the race says so and shows the truth', (tester) async {
      await openApp(tester, setUp: (s) {
        s.approvals['waiting'] = <Map<String, dynamic>>[approvalJson('a1', 'شراء')];
        s.approvalDetails['a1'] = approvalDetailJson('a1', 'شراء');
        s.refuse['POST /api/approvals/a1/decide'] = failureOf(409, '{"error":"conflict","message":"approvals.e.already_decided"}');
      });
      await openSection(tester, 'home-approvals');
      await tapKey(tester, 'approval-a1');
      await tapKey(tester, 'decide-APPROVE');
      expect(find.byKey(const Key('approval-detail')), findsOneWidget);
    });

    testWidgets('somebody who only oversees sees no buttons and the note', (tester) async {
      await openApp(tester, setUp: (s) {
        s.approvals['waiting'] = <Map<String, dynamic>>[approvalJson('a1', 'شراء')];
        s.approvalDetails['a1'] = approvalDetailJson('a1', 'شراء', canDecide: false, oversight: true);
      });
      await openSection(tester, 'home-approvals');
      await tapKey(tester, 'approval-a1');
      expect(find.byKey(const Key('decide-APPROVE')), findsNothing);
      expect(find.byKey(const Key('approval-oversight')), findsOneWidget);
    });

    testWidgets('the requester cancels after confirming', (tester) async {
      final app = await openApp(tester, setUp: (s) {
        s.approvals['waiting'] = <Map<String, dynamic>>[approvalJson('a1', 'شراء')];
        s.approvalDetails['a1'] = approvalDetailJson('a1', 'شراء', canDecide: false, canCancel: true);
      });
      await openSection(tester, 'home-approvals');
      await tapKey(tester, 'approval-a1');
      await tapKey(tester, 'approval-cancel');
      await tester.tap(find.byKey(const Key('confirm-cancel')));
      await tester.pumpAndSettle();
      expect(app.server.wrote('POST', '/cancel'), isEmpty);
      await tapKey(tester, 'approval-cancel');
      await tester.tap(find.byKey(const Key('confirm-ok')));
      await tester.pumpAndSettle();
      expect(app.server.wrote('POST', '/cancel'), hasLength(1));
      expect(find.text(tr('approvals.status.CANCELLED')), findsWidgets);
    });

    testWidgets('a new request: title, details, the chain in order, then it opens', (tester) async {
      final app = await openApp(tester, setUp: (s) {
        s.approvalDetails['anew'] = approvalDetailJson('anew', 'طلب جديد', canDecide: false, canCancel: true);
      });
      await openSection(tester, 'home-approvals');
      await tapKey(tester, 'approval-new');
      await typeAndOk(tester, 'طلب جديد');
      await typeAndOk(tester, 'تفاصيل');
      await tester.tap(find.byKey(const Key('approver-u4')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('approver-u3')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('approvers-ok')));
      await tester.pumpAndSettle();
      final w = app.server.wrote('POST', '/api/approvals');
      expect(w, hasLength(1));
      final b = w.single.body as Map;
      expect(b['approverIds'], <String>['u4', 'u3'], reason: 'the order of the taps is the order of the chain');
      expect(b['workspaceId'], 's1');
      expect(b.containsKey('amountMinor'), isFalse, reason: 'money stays on the site');
      expect(find.byKey(const Key('approval-detail')), findsOneWidget);
    });
  });

  group('tickets', () {
    testWidgets('the tickets the person raised or holds, with their state', (tester) async {
      await openApp(tester, setUp: (s) => s.tickets = <Map<String, dynamic>>[ticketRowJson('t1', 7, 'الطلب ما وصل'), ticketRowJson('t2', 8, 'سؤال', status: 'CLOSED')]);
      await openSection(tester, 'home-tickets');
      expect(find.byKey(const Key('ticket-t1')), findsOneWidget);
      expect(find.text('#7 الطلب ما وصل'), findsOneWidget);
      expect(find.byKey(const Key('ticket-t2')), findsOneWidget);
    });

    testWidgets('an empty list says so', (tester) async {
      await openApp(tester);
      await openSection(tester, 'home-tickets');
      expect(find.text(tr('desk.noMyTickets')), findsOneWidget);
    });

    testWidgets('a ticket opens with its comments; a comment is added and shown', (tester) async {
      final app = await openApp(tester, setUp: (s) {
        s.tickets = <Map<String, dynamic>>[ticketRowJson('t1', 7, 'الطلب ما وصل')];
        s.ticketDetails['t1'] = ticketDetailJson('t1', 7, 'الطلب ما وصل', comments: <Map<String, dynamic>>[<String, dynamic>{'id': 'c1', 'body': 'بنتابع', 'createdAt': '2026-12-11T10:00:00.000Z', 'author': <String, dynamic>{'id': 'u2', 'name': 'سارة'}}]);
      });
      await openSection(tester, 'home-tickets');
      await tapKey(tester, 'ticket-t1');
      expect(find.byKey(const Key('ticket-description')), findsOneWidget);
      expect(find.byKey(const Key('ticket-comment-c1')), findsOneWidget);
      await tester.enterText(find.byKey(const Key('ticket-comment-box')), 'تم الحل');
      await tapKey(tester, 'ticket-comment-send');
      expect(app.server.wrote('POST', '/api/tickets/t1/detail'), hasLength(1));
      expect(find.text('تم الحل'), findsOneWidget);
    });

    testWidgets('the status menu offers only the steps the site allows, and a refused change goes back', (tester) async {
      final app = await openApp(tester, setUp: (s) {
        s.tickets = <Map<String, dynamic>>[ticketRowJson('t1', 7, 'الطلب ما وصل')];
        s.ticketDetails['t1'] = ticketDetailJson('t1', 7, 'الطلب ما وصل');
        s.refuse['PATCH /api/tickets/t1'] = failureOf(403, '{"error":"forbidden","message":"ticket.admin_only"}');
      });
      await openSection(tester, 'home-tickets');
      await tapKey(tester, 'ticket-t1');
      await tapKey(tester, 'ticket-change-status');
      expect(find.text(tr('ticket.status_open')), findsOneWidget, reason: 'only the current state, in the header: «مفتوحة» is not offered from OPEN');
      await tester.tap(find.text(tr('ticket.status_resolved')));
      await tester.pumpAndSettle();
      expect(app.server.wrote('PATCH', '/api/tickets/t1'), hasLength(1));
      expect(find.text(tr('ticket.admin_only')), findsOneWidget);
      expect(find.text(tr('ticket.status_open')), findsOneWidget, reason: 'put back');
    });

    testWidgets('a ticket that is gone says so', (tester) async {
      await openApp(tester, setUp: (s) => s.tickets = <Map<String, dynamic>>[ticketRowJson('t1', 7, 'الطلب ما وصل')]);
      await openSection(tester, 'home-tickets');
      await tapKey(tester, 'ticket-t1');
      expect(find.text(tr('ticket.not_found')), findsOneWidget);
    });
  });

  group('ideas', () {
    testWidgets('lists the ideas, filters by state, votes at once and puts it back when refused', (tester) async {
      final app = await openApp(tester, setUp: (s) {
        s.ideas = <Map<String, dynamic>>[ideaJson('i1', 'فكرة التوصيل'), ideaJson('i2', 'فكرة الحملة', status: 'ACCEPTED')];
        s.refuse['POST /api/ideas/i2/vote'] = failureOf(500, '{"error":"server"}');
      });
      await openSection(tester, 'home-ideas');
      expect(find.byKey(const Key('idea-i1')), findsOneWidget);
      await tapKey(tester, 'ideas-filter-ACCEPTED');
      expect(find.byKey(const Key('idea-i1')), findsNothing);
      await tapKey(tester, 'ideas-filter-ALL');
      await tapKey(tester, 'idea-vote-i1');
      expect(find.text('3'), findsOneWidget);
      expect(app.server.wrote('POST', '/api/ideas/i1/vote'), hasLength(1));
      await tapKey(tester, 'idea-vote-i2');
      expect(find.byKey(const Key('idea-votes-i2')), findsOneWidget);
      expect((tester.widget(find.byKey(const Key('idea-votes-i2'))) as Text).data, '2', reason: 'the refused vote is taken back');
    });

    testWidgets('adding an idea asks the title then the details', (tester) async {
      final app = await openApp(tester);
      await openSection(tester, 'home-ideas');
      expect(find.text(tr('ideas.empty')), findsOneWidget);
      await tapKey(tester, 'idea-new');
      await typeAndOk(tester, 'فكرة جديدة');
      await typeAndOk(tester, 'تفاصيل');
      final w = app.server.wrote('POST', '/api/ideas');
      expect(w, hasLength(1));
      expect((w.single.body as Map)['title'], 'فكرة جديدة');
      expect(find.byKey(const Key('idea-inew')), findsOneWidget);
    });

    testWidgets('a status step, a share and a delete go through the site; a refusal shows its reason', (tester) async {
      final app = await openApp(tester, setUp: (s) {
        s.ideas = <Map<String, dynamic>>[ideaJson('i1', 'فكرة التوصيل'), ideaJson('i2', 'فكرة ثانية')];
        s.refuse['PATCH /api/ideas/i2'] = failureOf(403, '{"error":"forbidden","message":"ideas.not_owner"}');
      });
      await openSection(tester, 'home-ideas');
      await tapKey(tester, 'idea-menu-i1');
      await tester.tap(find.byKey(const Key('idea-step-i1')));
      await tester.pumpAndSettle();
      await tester.tap(find.text(tr('ideas.status.UNDER_REVIEW')).last);
      await tester.pumpAndSettle();
      expect((app.server.wrote('PATCH', '/api/ideas/i1').single.body as Map)['status'], 'UNDER_REVIEW');
      await tapKey(tester, 'idea-menu-i2');
      await tester.tap(find.byKey(const Key('idea-step-i2')));
      await tester.pumpAndSettle();
      await tester.tap(find.text(tr('ideas.status.UNDER_REVIEW')).last);
      await tester.pumpAndSettle();
      expect(find.text(tr('ideas.not_owner')), findsOneWidget);
      await tapKey(tester, 'idea-menu-i1');
      await tester.tap(find.byKey(const Key('idea-share-i1')));
      await tester.pumpAndSettle();
      expect((app.server.wrote('POST', '/share').single.body as Map)['shared'], isTrue);
      await tapKey(tester, 'idea-menu-i1');
      expectDangerLine(tester, 'idea-delete-i1');
      await tester.tap(find.byKey(const Key('idea-delete-i1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('confirm-ok')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('idea-i1')), findsNothing);
    });
  });
}
