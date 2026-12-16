import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zaki_workspace/src/app.dart';
import 'package:zaki_workspace/src/approvals/approvals_models.dart';
import 'package:zaki_workspace/src/campaigns/campaigns_models.dart';
import 'package:zaki_workspace/src/documents/documents_models.dart';
import 'package:zaki_workspace/src/knowledge/knowledge_models.dart';
import 'package:zaki_workspace/src/notifications/notifications_models.dart';
import 'package:zaki_workspace/src/projects/projects_models.dart' show Goal;
import 'package:zaki_workspace/src/filters/filter_state.dart';
import 'package:zaki_workspace/src/filters/list_filter.dart';
import 'package:zaki_workspace/src/filters/list_specs.dart';
import 'package:zaki_workspace/src/i18n/i18n.dart';
import 'package:zaki_workspace/src/store/kv_store.dart';
import 'package:zaki_workspace/src/tickets/tickets_models.dart';
import 'package:zaki_workspace/src/work/work_models.dart';

import 'support/chat_fixtures.dart';
import 'support/desk_fixtures.dart';
import 'support/docs_fixtures.dart';
import 'support/f6b_fixtures.dart';
import 'support/f6d_fixtures.dart';
import 'support/files_fixtures.dart' show notificationJson;
import 'support/fakes.dart';
import 'support/projects_fixtures.dart';
import 'support/work_fixtures.dart' hide todayJson;

Map<String, dynamic> taskRow(String id, String title, {String priority = 'NORMAL', String? due, bool done = false, String space = 's1', String spaceName = 'المبيعات', List<String> people = const <String>['u1'], List<String> names = const <String>['أحمد']}) => <String, dynamic>{
      'editable': true,
      'task': <String, dynamic>{'id': id, 'key': 'T-$id', 'title': title, 'priority': priority, 'dueDate': due, 'completedAt': done ? '2026-12-01T00:00:00Z' : null, 'workspaceId': space, 'spaceName': spaceName, 'assigneeIds': people, 'assigneeNames': names, 'projectName': 'مشروع'},
    };

TicketRow ticket(String id, int n, String title, {String status = 'OPEN', String priority = 'NORMAL', String? created}) => TicketRow(<String, dynamic>{...ticketRowJson(id, n, title, status: status, priority: priority), 'createdAt': ?created});

class RecordingKv extends MemoryKvStore {
  final Map<String, Object?> writes = <String, Object?>{};

  @override
  Future<void> write(String key, Object? value) {
    writes[key] = value;
    return super.write(key, value);
  }
}

Future<void> openApp(WidgetTester tester, {void Function(FakeDeskServer s)? setUp, void Function(FakeF6bServer s)? setUpCrm, KvStore? kv}) async {
  final api = FakeApi(signedIn: true);
  final chat = FakeChatServer(api);
  chat.rows = <Map<String, dynamic>>[row('dm1', title: 'سارة')];
  FakeWorkServer(api);
  final projects = FakeProjectsServer(api);
  projects.projects = projectsJson();
  final desk = FakeDeskServer(api);
  setUp?.call(desk);
  final crm = FakeF6bServer(api);
  setUpCrm?.call(crm);
  final r = rig(api: api, kv: kv);
  tester.view.physicalSize = const Size(800, 1600);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(key: UniqueKey(), overrides: r.overrides, child: const ZakiApp()));
  await tester.pumpAndSettle();
}

Future<void> tapKey(WidgetTester tester, String key) async {
  if (key.startsWith('home-')) {
    if (find.byKey(Key(key)).evaluate().isEmpty) {
      await tester.drag(find.byType(ListView).first, const Offset(0, 4000));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.byKey(Key(key)), 300);
    }
    final dy = tester.getCenter(find.byKey(Key(key))).dy;
    if (dy > 700) {
      await Scrollable.ensureVisible(tester.element(find.byKey(Key(key))), alignment: 0.3);
      await tester.pumpAndSettle();
    }
  }
  await tester.ensureVisible(find.byKey(Key(key)));
  await tester.tap(find.byKey(Key(key)));
  await tester.pumpAndSettle();
}

Future<void> openSection(WidgetTester tester, String tile) async {
  await tapKey(tester, 'nav-me');
  await tapKey(tester, tile);
}

void main() {
  group('the filter itself', () {
    final spec = FilterSpec<String>(key: 't', text: (s) => s);

    test('search folds Arabic spelling and needs every word', () {
      final all = <String>['أحمد الصباغ', 'إدارة الطلبات', 'مَشروع جديد'];
      expect(applyFilter(all, const ListFilter(query: 'احمد'), spec), <String>['أحمد الصباغ']);
      expect(applyFilter(all, const ListFilter(query: 'اداره طلبات'), spec), <String>['إدارة الطلبات']);
      expect(applyFilter(all, const ListFilter(query: 'مشروع'), spec), <String>['مَشروع جديد']);
      expect(applyFilter(all, const ListFilter(query: 'احمد طلبات'), spec), isEmpty);
      expect(applyFilter(all, const ListFilter(), spec), all);
    });

    test('states, people and spaces: any of the chosen ones, and every kind of choice must hold', () {
      final rows = <WorkRow>[
        WorkRow(taskRow('1', 'أ', priority: 'URGENT')),
        WorkRow(taskRow('2', 'ب', done: true, space: 's2', spaceName: 'الدعم', people: <String>['u2'], names: <String>['سارة'])),
        WorkRow(taskRow('3', 'ج', space: 's2', spaceName: 'الدعم')),
      ];
      List<String> ids(ListFilter f) => <String>[for (final r in applyFilter(rows, f, tasksSpec)) r.task.id];
      expect(ids(const ListFilter(states: <String>{'done'})), <String>['2']);
      expect(ids(const ListFilter(states: <String>{'done', 'prio:URGENT'})), <String>['1', '2']);
      expect(ids(const ListFilter(people: <String>{'u2'})), <String>['2']);
      expect(ids(const ListFilter(spaces: <String>{'s2'})), <String>['2', '3']);
      expect(ids(const ListFilter(spaces: <String>{'s2'}, states: <String>{'open'})), <String>['3']);
      expect(peopleIn(rows, tasksSpec).map((o) => o.label), <String>['أحمد', 'سارة']);
      expect(spacesIn(rows, tasksSpec).map((o) => o.label), <String>['المبيعات', 'الدعم']);
    });

    test('dates: a fixed range counts both end days; a preset moves with the clock', () {
      final rows = <TicketRow>[
        ticket('a', 1, 'أ', created: '2026-12-13T09:00:00'),
        ticket('b', 2, 'ب', created: '2026-12-08T09:00:00'),
        ticket('c', 3, 'ج', created: '2026-11-01T09:00:00'),
      ];
      List<int> nums(ListFilter f, DateTime now) => <int>[for (final t in applyFilter(rows, f, ticketsSpec, now: now)) t.number];
      final fixed = ListFilter(from: DateTime(2026, 12, 8), to: DateTime(2026, 12, 13));
      expect(nums(fixed, DateTime(2026, 12, 20)), <int>[1, 2]);
      const week = ListFilter(preset: 'week');
      expect(nums(week, DateTime(2026, 12, 13)), <int>[1, 2]);
      expect(nums(week, DateTime(2026, 12, 20)), isEmpty, reason: 'the same saved filter means the last 7 days of TODAY');
      expect(nums(const ListFilter(preset: 'today'), DateTime(2026, 12, 13, 23)), <int>[1]);
      expect(nums(const ListFilter(preset: 'month'), DateTime(2026, 12, 13)), <int>[1, 2]);
    });

    test('an item with no date is hidden by a date filter, and counts say what is on', () {
      final f = const ListFilter(query: 'x', states: <String>{'a'}, preset: 'week');
      expect(f.count, 2);
      expect(f.hidesMore, isTrue);
      expect(const ListFilter(query: 'x').hidesMore, isFalse);
      expect(const ListFilter().active, isFalse);
    });

    test('it survives a round trip through the phone\'s store, and rubbish reads as an empty filter', () {
      final f = ListFilter(query: 'ب', states: const <String>{'OPEN'}, people: const <String>{'u1'}, spaces: const <String>{'s1'}, from: DateTime(2026, 12, 1), to: DateTime(2026, 12, 9));
      final back = ListFilter.fromJson(f.toJson());
      expect(back.query, 'ب');
      expect(back.states, <String>{'OPEN'});
      expect(back.people, <String>{'u1'});
      expect(back.spaces, <String>{'s1'});
      expect(back.from, DateTime(2026, 12, 1));
      expect(back.to, DateTime(2026, 12, 9));
      expect(ListFilter.fromJson(const ListFilter(preset: 'month').toJson()).preset, 'month');
      expect(ListFilter.fromJson('???').active, isFalse);
      expect(ListFilter.fromJson(<String, Object?>{'states': 5, 'from': 'x'}).active, isFalse);
    });

    test('private lists never keep what was typed', () {
      expect(keepsQuery('tickets'), isTrue);
      expect(keepsQuery('tasks'), isTrue);
      expect(keepsQuery('chats'), isFalse);
      expect(keepsQuery('crm-customers'), isFalse);
      expect(keepsQuery('crm-opps'), isFalse);
    });
  });

  group('the remaining lists answer the same questions', () {
    final now = DateTime.utc(2026, 12, 13);

    test('approvals: search by title or requester, and the status', () {
      final items = <ApprovalItem>[ApprovalItem(approvalJson('a1', 'شراء لابتوب')), ApprovalItem(approvalJson('a2', 'إجازة', status: 'APPROVED', requester: 'خالد', waitingOn: null))];
      expect(applyFilter(items, const ListFilter(query: 'خالد'), approvalsSpec, now: now).map((a) => a.id), <String>['a2']);
      expect(applyFilter(items, const ListFilter(states: <String>{'PENDING'}), approvalsSpec, now: now).map((a) => a.id), <String>['a1']);
      expect(applyFilter(items, const ListFilter(people: <String>{'خالد'}), approvalsSpec, now: now).map((a) => a.id), <String>['a2']);
    });

    test('documents, sheets, campaigns, notifications and goals', () {
      final docs = <DocListItem>[DocListItem(docListJson('d1', 'خطة التسويق')), DocListItem(docListJson('d2', 'محضر اجتماع'))];
      expect(applyFilter(docs, const ListFilter(query: 'محضر'), documentsSpec, now: now).map((d) => d.id), <String>['d2']);
      final sheets = <SheetRow>[SheetRow(sheetRowJson('p1', 'كريم')), SheetRow(sheetRowJson('p2', 'شامبو', category: 'شعر'))];
      expect(applyFilter(sheets, const ListFilter(spaces: <String>{'شعر'}), sheetsSpec, now: now).map((r) => r.id), <String>['p2']);
      final camps = <CampaignRow>[CampaignRow(campaignRowJson('c1', 'عرض الشتاء')), CampaignRow(campaignRowJson('c2', 'إطلاق', status: 'DRAFT'))];
      expect(applyFilter(camps, const ListFilter(states: <String>{'DRAFT'}), campaignsSpec, now: now).map((r) => r.id), <String>['c2']);
      final notes = <NotificationItem>[NotificationItem(notificationJson('n1', 'مهمة جديدة')), NotificationItem(notificationJson('n2', 'تذكير', read: true))];
      expect(applyFilter(notes, const ListFilter(states: <String>{'unread'}), notificationsSpec, now: now).map((n) => n.id), <String>['n1']);
      final goals = <Goal>[Goal(<String, dynamic>{'id': 'g1', 'title': 'مبيعات', 'period': 'MONTHLY', 'ownerName': 'سارة'}), Goal(<String, dynamic>{'id': 'g2', 'title': 'جودة', 'period': 'WEEKLY'})];
      expect(applyFilter(goals, const ListFilter(states: <String>{'MONTHLY'}), goalsSpec, now: now).map((g) => g.id), <String>['g1']);
    });

    test('what is typed on approvals, documents and notifications is never kept (they can name people and deals)', () {
      for (final k in <String>['approvals', 'documents', 'notifications']) {
        expect(keepsQuery(k), isFalse, reason: k);
      }
      expect(keepsQuery('goals'), isTrue);
    });
  });

  group('on a screen', () {
    List<Map<String, dynamic>> tickets() => <Map<String, dynamic>>[
          ticketRowJson('t1', 7, 'الطلب ما وصل'),
          ticketRowJson('t2', 8, 'سؤال عن الفاتورة', status: 'CLOSED'),
          ticketRowJson('t3', 9, 'عطل بالتطبيق', priority: 'URGENT'),
        ];

    testWidgets('tickets: search and a state narrow the list, say so with the way out, and are still there the next time', (tester) async {
      final kv = MemoryKvStore();
      await openApp(tester, kv: kv, setUp: (s) => s.tickets = tickets());
      await openSection(tester, 'home-tickets');
      expect(find.byKey(const Key('ticket-t1')), findsOneWidget);
      expect(find.byKey(const Key('ticket-t2')), findsOneWidget);
      expect(find.byKey(const Key('filter-on-tickets')), findsNothing);

      await tester.enterText(find.byKey(const Key('filter-search-tickets')), 'الفاتوره');
      await tester.pump();
      expect(find.byKey(const Key('ticket-t2')), findsOneWidget);
      expect(find.byKey(const Key('ticket-t1')), findsNothing);

      await tester.enterText(find.byKey(const Key('filter-search-tickets')), '');
      await tester.pump();
      await tapKey(tester, 'filter-button-tickets');
      await tapKey(tester, 'filter-state-CLOSED');
      await tapKey(tester, 'filter-sheet-done');
      expect(find.byKey(const Key('ticket-t2')), findsOneWidget);
      expect(find.byKey(const Key('ticket-t1')), findsNothing);
      expect(find.byKey(const Key('filter-on-tickets')), findsOneWidget);
      expect(find.textContaining(tr('appshell.filter.on_hint')), findsOneWidget, reason: 'the warning');
      expect(find.textContaining(tr('appshell.filter.on_fix')), findsOneWidget, reason: 'and its fix, together');
      expect(find.byKey(const Key('filter-count-tickets')), findsOneWidget);

      // the next time the app opens, the same list is still narrowed
      await openApp(tester, kv: kv, setUp: (s) => s.tickets = tickets());
      await openSection(tester, 'home-tickets');
      expect(find.byKey(const Key('ticket-t2')), findsOneWidget);
      expect(find.byKey(const Key('ticket-t1')), findsNothing);

      await tapKey(tester, 'filter-clear-tickets');
      expect(find.byKey(const Key('ticket-t1')), findsOneWidget);
      expect(find.byKey(const Key('filter-on-tickets')), findsNothing);
    });

    testWidgets('tickets: the days of the list are picked on Material\'s range picker, the whole of a wide screen (step 7g\'s 448 is for the app\'s own dialogs)', (tester) async {
      await openApp(tester, setUp: (s) => s.tickets = tickets());
      tester.view.physicalSize = const Size(2000, 1700); // 1000 x 850
      await tester.pumpAndSettle();
      await openSection(tester, 'home-tickets');
      await tapKey(tester, 'filter-button-tickets');
      await tapKey(tester, 'filter-date-pick');
      final card = find.descendant(of: find.byType(DateRangePickerDialog), matching: find.byType(Material)).first;
      expect(tester.getSize(card).width, 1000);
    });

    testWidgets('tickets: the sheet offers only the people and departments that are in the list; a filter with no result says so and clears', (tester) async {
      await openApp(tester, setUp: (s) => s.tickets = tickets());
      await openSection(tester, 'home-tickets');
      await tapKey(tester, 'filter-button-tickets');
      expect(find.byKey(const Key('filter-person-أحمد')), findsOneWidget);
      expect(find.byKey(const Key('filter-space-الدعم')), findsOneWidget);
      await tapKey(tester, 'filter-state-CLOSED');
      await tapKey(tester, 'filter-state-prio:URGENT');
      await tapKey(tester, 'filter-person-أحمد');
      await tapKey(tester, 'filter-sheet-done');
      expect(find.byKey(const Key('ticket-t2')), findsOneWidget);
      expect(find.byKey(const Key('ticket-t3')), findsOneWidget);

      await tester.enterText(find.byKey(const Key('filter-search-tickets')), 'لا يوجد هذا');
      await tester.pump();
      expect(find.text(tr('appshell.filter.none')), findsOneWidget);
      await tapKey(tester, 'filter-none-clear-tickets');
      expect(find.text(tr('appshell.filter.none')), findsNothing);
      expect(find.byKey(const Key('ticket-t1')), findsOneWidget);
    });

    testWidgets('approvals and ideas: the search narrows the list', (tester) async {
      await openApp(tester, setUp: (s) {
        s.approvals['waiting'] = <Map<String, dynamic>>[approvalJson('a1', 'شراء لابتوب'), approvalJson('a2', 'إجازة سنوية')];
        s.ideas = <Map<String, dynamic>>[ideaJson('i1', 'تطبيق للموظفين'), ideaJson('i2', 'خصم للعملاء')];
      });
      await openSection(tester, 'home-approvals');
      await tester.enterText(find.byKey(const Key('filter-search-approvals')), 'اجازه');
      await tester.pump();
      expect(find.byKey(const Key('approval-a2')), findsOneWidget);
      expect(find.byKey(const Key('approval-a1')), findsNothing);
      await tapKey(tester, 'approvals-back');
      await openSection(tester, 'home-ideas');
      await tester.enterText(find.byKey(const Key('filter-search-ideas')), 'خصم');
      await tester.pump();
      expect(find.byKey(const Key('idea-i2')), findsOneWidget);
      expect(find.byKey(const Key('idea-i1')), findsNothing);
    });

    testWidgets('customers: what is typed is never written to the phone', (tester) async {
      final kv = RecordingKv();
      await openApp(tester, kv: kv, setUpCrm: (s) => s.customers = <Map<String, dynamic>>[customerJson('c1', 'شركة النور', company: 'النور للتجارة', phone: '0791234567'), customerJson('c2', 'مؤسسة الأمل')]);
      await openSection(tester, 'home-crm');
      await tester.enterText(find.byKey(const Key('filter-search-crm-customers')), 'الامل');
      await tester.pump();
      expect(find.byKey(const Key('customer-c2')), findsOneWidget);
      expect(find.byKey(const Key('customer-c1')), findsNothing);
      expect(kv.writes['filter:crm-customers'], isNotNull);
      expect(kv.writes.values.map((v) => '$v').join(), isNot(contains('الامل')));
      expect(kv.writes.values.map((v) => '$v').join(), isNot(contains('0791234567')));
    });
  });
}
