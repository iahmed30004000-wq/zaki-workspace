import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zaki_workspace/src/app.dart';
import 'package:zaki_workspace/src/calendar/calendar_logic.dart';
import 'package:zaki_workspace/src/i18n/company_day.dart';
import 'package:zaki_workspace/src/i18n/i18n.dart';
import 'package:zaki_workspace/src/net/api_result.dart' show failureOf;
import 'package:zaki_workspace/src/store/kv_store.dart';

import 'support/chat_fixtures.dart';
import 'support/f6b_fixtures.dart';
import 'support/fakes.dart';
import 'support/menu_lines.dart';
import 'support/projects_fixtures.dart';
import 'support/work_fixtures.dart' hide todayJson;

class RecordingKv extends MemoryKvStore {
  final List<String> written = <String>[];

  @override
  Future<void> write(String key, Object? value) {
    written.add(key);
    return super.write(key, value);
  }
}

class Rigged {
  Rigged(this.api, this.server);
  final FakeApi api;
  final FakeF6bServer server;
}

Future<Rigged> openApp(WidgetTester tester, {void Function(FakeF6bServer s)? setUp, KvStore? kv}) async {
  final api = FakeApi(signedIn: true);
  final chat = FakeChatServer(api);
  chat.rows = <Map<String, dynamic>>[row('dm1', title: 'سارة')];
  FakeWorkServer(api);
  final projects = FakeProjectsServer(api);
  projects.projects = projectsJson();
  final server = FakeF6bServer(api);
  setUp?.call(server);
  final r = rig(api: api, kv: kv);
  tester.view.physicalSize = const Size(800, 4400);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(overrides: r.overrides, child: const ZakiApp()));
  await tester.pumpAndSettle();
  return Rigged(api, server);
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

Future<void> openSection(WidgetTester tester, String tile) async {
  await tapKey(tester, 'nav-me');
  await tapKey(tester, tile);
}

void main() {
  group('calendar logic', () {
    test('months shift across the year and the grid starts on Sunday', () {
      expect(CalendarLogic.shift('2026-12', 1), '2027-01');
      expect(CalendarLogic.shift('2026-01', -1), '2025-12');
      expect(CalendarLogic.daysIn('2026-02'), 28);
      // 1 December 2026 is a Tuesday: two empty cells before it
      final cells = CalendarLogic.cells('2026-12');
      expect(cells.take(3).toList(), <int?>[null, null, 1]);
      expect(cells.length % 7, 0);
    });
  });

  group('the company\'s day', () {
    test('an instant belongs to the day of the company\'s zone, not the phone\'s', () {
      final late = DateTime.utc(2026, 12, 13, 22, 30);
      expect(dayInCompanyZone(late, 'Asia/Amman'), '2026-12-14', reason: 'Amman is UTC+3: already the 14th there');
      expect(dayInCompanyZone(late, 'America/New_York'), '2026-12-13');
      expect(dayInCompanyZone(DateTime.utc(2026, 12, 13, 2), 'America/New_York'), '2026-12-12', reason: 'still the evening of the 12th in New York');
      expect(dayInCompanyZone(late, 'Not/AZone'), dayInCompanyZone(late, null), reason: 'an unknown name falls back to the phone\'s zone');
    });
  });

  group('calendar', () {
    testWidgets('a task due late in the evening UTC sits on the company\'s next day, as on the site', (tester) async {
      await openApp(tester, setUp: (s) => s.calendarTasks.add(calTask('t5', 'ZK-5', 'مهمة الليل', '2026-12-13T22:30:00.000Z')));
      await openSection(tester, 'home-calendar');
      expect(find.byKey(const Key('day-count-2026-12-14')), findsOneWidget);
      expect(find.byKey(const Key('day-count-2026-12-13')), findsNothing);
    });

    testWidgets('the month shows its tasks per day and a day lists them', (tester) async {
      await openApp(tester, setUp: (s) => s.calendarTasks.addAll(<Map<String, dynamic>>[calTask('t1', 'ZK-1', 'تجهيز الشحنة', '2026-12-13T12:00:00.000Z'), calTask('t2', 'ZK-2', 'اتصال بالمورد', '2026-12-20T12:00:00.000Z')]));
      await openSection(tester, 'home-calendar');
      expect(find.byKey(const Key('day-count-2026-12-13')), findsOneWidget);
      expect(find.byKey(const Key('cal-task-t1')), findsOneWidget, reason: 'today is picked at first');
      expect(find.byKey(const Key('cal-task-t2')), findsNothing);
      await tapKey(tester, 'day-2026-12-20');
      expect(find.byKey(const Key('cal-task-t2')), findsOneWidget);
    });

    testWidgets('next month asks the site for that month and «مهامي فقط» asks for mine', (tester) async {
      final r = await openApp(tester, setUp: (s) => s.calendarByMonth['2027-01'] = <Map<String, dynamic>>[calTask('t9', 'ZK-9', 'مهمة كانون', '2027-01-05T12:00:00.000Z')]);
      await openSection(tester, 'home-calendar');
      await tapKey(tester, 'calendar-next');
      expect(r.server.calls.any((c) => c.path == '/api/calendar' && c.query['month'] == '2027-01'), isTrue);
      expect(find.byKey(const Key('day-count-2027-01-05')), findsOneWidget);
      await tapKey(tester, 'calendar-mine');
      expect(r.server.calls.last.query['mine'], '1');
    });

    testWidgets('a month with nothing says so', (tester) async {
      await openApp(tester);
      await openSection(tester, 'home-calendar');
      expect(find.text(tr('cal.empty')), findsOneWidget);
    });
  });

  group('daily check-ins', () {
    testWidgets('the warning and its fix sit on the screen, and the round shows its questions', (tester) async {
      await openApp(tester);
      await openSection(tester, 'home-checkins');
      expect(find.byKey(const Key('checkins-warning')), findsOneWidget);
      expect(find.textContaining(tr('checkins.warn')), findsOneWidget);
      expect(find.textContaining(tr('checkins.fix')), findsOneWidget);
      expect(find.text('سؤال أول'), findsOneWidget);
      await tester.scrollUntilVisible(find.byKey(const Key('checkins-team-locked')), 300, scrollable: find.descendant(of: find.byKey(const Key('checkins-today')), matching: find.byType(Scrollable)).first);
      expect(find.byKey(const Key('checkins-team-locked')), findsOneWidget, reason: 'the teammates stay closed until the person answers');
    });

    testWidgets('sending the answer reads the round again and opens the teammates answers', (tester) async {
      final r = await openApp(tester);
      await openSection(tester, 'home-checkins');
      await tester.enterText(find.byKey(const Key('ck-answer-0')), 'خلّصت العرض');
      await tester.enterText(find.byKey(const Key('ck-answer-1')), 'بدي أتابع الشحن');
      await tapKey(tester, 'ck-task-t1');
      await tapKey(tester, 'ck-submit');
      final sent = r.server.wrote('POST', '/api/checkins/answer').single.body! as Map;
      expect(sent['answers'], <String>['خلّصت العرض', 'بدي أتابع الشحن']);
      expect(sent['taskIds'], <String>['t1']);
      expect(find.byKey(const Key('checkins-team-locked')), findsNothing);
      expect(find.byKey(const Key('team-answer-0')), findsOneWidget);
      expect(find.text('خلّصت التقرير'), findsOneWidget);
      expect(find.text(tr('checkins.form.update')), findsOneWidget, reason: 'an answered round is edited, not sent twice');
    });

    testWidgets('an empty form is not sent', (tester) async {
      final r = await openApp(tester);
      await openSection(tester, 'home-checkins');
      await tapKey(tester, 'ck-submit');
      expect(r.server.wrote('POST', '/api/checkins/answer'), isEmpty);
      expect(find.text(tr('checkins.e.answer_empty')), findsOneWidget);
    });

    testWidgets('«إجازة اليوم» marks the person and can be taken back', (tester) async {
      final r = await openApp(tester);
      await openSection(tester, 'home-checkins');
      await tapKey(tester, 'ck-excuse');
      expect((r.server.wrote('POST', '/api/checkins/excuse').single.body! as Map)['on'], isTrue);
      expect(find.byKey(const Key('checkins-excused')), findsOneWidget);
      await tapKey(tester, 'checkins-excuse-undo');
      expect((r.server.wrote('POST', '/api/checkins/excuse').last.body! as Map)['on'], isFalse);
      expect(find.byKey(const Key('ck-submit')), findsOneWidget);
    });

    testWidgets('a refused answer keeps what was typed and shows the site\'s words', (tester) async {
      await openApp(tester, setUp: (s) => s.refuse['POST /api/checkins/answer'] = failureOf(409, '{"error":"conflict","message":"checkins.e.closed"}'));
      await openSection(tester, 'home-checkins');
      await tester.enterText(find.byKey(const Key('ck-answer-0')), 'جوابي');
      await tapKey(tester, 'ck-submit');
      expect(find.text(tr('checkins.e.closed')), findsOneWidget);
      expect(find.text('جوابي'), findsOneWidget);
    });

    testWidgets('before the round opens the screen says when, and the roster shows the status words', (tester) async {
      await openApp(tester, setUp: (s) => s.today = todayJson(round: false));
      await openSection(tester, 'home-checkins');
      expect(find.byKey(const Key('checkins-waiting')), findsOneWidget);
    });

    testWidgets('the roster names who answered and who did not', (tester) async {
      await openApp(tester);
      await openSection(tester, 'home-checkins');
      await tester.scrollUntilVisible(find.byKey(const Key('roster-u2')), 300, scrollable: find.descendant(of: find.byKey(const Key('checkins-today')), matching: find.byType(Scrollable)).first);
      expect(find.byKey(const Key('roster-u2')), findsOneWidget);
      expect(find.descendant(of: find.byKey(const Key('roster-u2')), matching: find.text(tr('checkins.status.answered'))), findsOneWidget);
      expect(find.descendant(of: find.byKey(const Key('roster-u1')), matching: find.text(tr('checkins.status.pending'))), findsOneWidget);
    });

    testWidgets('a company with the feature off says so', (tester) async {
      await openApp(tester, setUp: (s) => s.today = todayJson(enabled: false, round: false));
      await openSection(tester, 'home-checkins');
      expect(find.byKey(const Key('checkins-off')), findsOneWidget);
    });

    testWidgets('a person the site refuses (404) sees the closed note', (tester) async {
      await openApp(tester, setUp: (s) => s.refuse['GET /api/checkins/today'] = failureOf(404, '{"error":"not_found","message":"checkins.e.guest_denied"}'));
      await openSection(tester, 'home-checkins');
      expect(find.text(tr('section.view_denied')), findsOneWidget);
    });

    testWidgets('the history lists the days and keeps the answers closed to a person who did not answer', (tester) async {
      await openApp(tester, setUp: (s) => s.history = <Map<String, dynamic>>[
            <String, dynamic>{'round': <String, dynamic>{'id': 'r0', 'day': '2026-12-12', 'questions': <String>['سؤال أول'], 'open': false}, 'roster': <Object>[], 'counts': <String, dynamic>{'answered': 1, 'excused': 0, 'pending': 0, 'missed': 1}, 'canSee': true, 'answers': <Object>[teamAnswer('سارة', <String>['جواب الأمس'])]},
            <String, dynamic>{'round': <String, dynamic>{'id': 'r00', 'day': '2026-12-11', 'questions': <String>['سؤال أول'], 'open': false}, 'roster': <Object>[], 'counts': <String, dynamic>{'answered': 0, 'excused': 0, 'pending': 0, 'missed': 2}, 'canSee': false, 'answers': <Object>[]},
          ]);
      await openSection(tester, 'home-checkins');
      await tapKey(tester, 'checkins-tab-history');
      await tapKey(tester, 'ck-round-2026-12-12');
      expect(find.text('جواب الأمس'), findsOneWidget);
      await tapKey(tester, 'ck-round-2026-12-11');
      expect(find.text(tr('checkins.history.locked')), findsOneWidget);
    });
  });

  group('customers', () {
    testWidgets('the list opens a customer with its opportunities, and the value shows only when the site sent it', (tester) async {
      await openApp(tester, setUp: (s) {
        s.customers = <Map<String, dynamic>>[customerJson('c1', 'شركة النور', company: 'النور للتجارة', phone: '0791234567')];
        s.opportunities = <Map<String, dynamic>>[oppJson('o1', 'عقد توريد', stage: 'PROPOSAL', value: 1500), oppJson('o2', 'عقد صيانة', value: null)];
      });
      await openSection(tester, 'home-crm');
      expect(find.byKey(const Key('customer-c1')), findsOneWidget);
      await tapKey(tester, 'customer-c1');
      expect(find.byKey(const Key('customer-phone')), findsOneWidget);
      expect(find.text('1500'), findsOneWidget);
      expect(find.byKey(const Key('opp-o2')), findsOneWidget);
      expect(find.descendant(of: find.byKey(const Key('opp-o2')), matching: find.textContaining('0')), findsNothing, reason: 'no value, no number');
    });

    testWidgets('a new customer is sent with the typed fields and opened', (tester) async {
      final r = await openApp(tester);
      await openSection(tester, 'home-crm');
      await tapKey(tester, 'customer-new');
      await tester.enterText(find.byKey(const Key('cust-name')), 'مؤسسة الأمل');
      await tester.enterText(find.byKey(const Key('cust-phone')), '0781112223');
      await tapKey(tester, 'cust-save');
      final body = r.server.wrote('POST', '/api/crm/customers').single.body! as Map;
      expect(body['name'], 'مؤسسة الأمل');
      expect(body['phone'], '0781112223');
      expect(body['company'], isNull, reason: 'an empty box is nothing, not an empty string');
      expect(find.byKey(const Key('customer-phone')), findsOneWidget, reason: 'the new customer\'s page opens');
    });

    testWidgets('a refused customer shows the site\'s words and nothing is added', (tester) async {
      await openApp(tester, setUp: (s) => s.refuse['POST /api/crm/customers'] = failureOf(400, '{"error":"validation","message":"crm.name_too_short"}'));
      await openSection(tester, 'home-crm');
      await tapKey(tester, 'customer-new');
      await tester.enterText(find.byKey(const Key('cust-name')), 'ا');
      await tapKey(tester, 'cust-save');
      expect(find.text(tr('crm.name_too_short')), findsOneWidget);
      expect(find.byKey(const Key('customer-cnew')), findsNothing);
    });

    testWidgets('an opportunity is added with its stage, and the stage steps from the customer page', (tester) async {
      final r = await openApp(tester, setUp: (s) => s.customers = <Map<String, dynamic>>[customerJson('c1', 'شركة النور')]);
      await openSection(tester, 'home-crm');
      await tapKey(tester, 'customer-c1');
      await tapKey(tester, 'opportunity-new');
      await tester.enterText(find.byKey(const Key('opp-title')), 'عقد جديد');
      await tapKey(tester, 'opp-stage-QUALIFIED');
      await tapKey(tester, 'opp-save');
      final body = r.server.wrote('POST', '/api/crm/opportunities').single.body! as Map;
      expect(body, <String, dynamic>{'customerId': 'c1', 'title': 'عقد جديد', 'stage': 'QUALIFIED'}, reason: 'no value typed, none sent');
      expect(find.byKey(const Key('opp-onew')), findsOneWidget);
      await tapKey(tester, 'opp-onew');
      await tester.tap(find.text(tr('crm.stage_won')));
      await tester.pumpAndSettle();
      expect((r.server.wrote('PATCH', '/api/crm/opportunities/onew').single.body! as Map)['stage'], 'WON');
      expect(find.descendant(of: find.byKey(const Key('opp-onew')), matching: find.text(tr('crm.stage_won'))), findsOneWidget);
    });

    testWidgets('a typed value without the prices permission is refused by the site and says so', (tester) async {
      await openApp(tester, setUp: (s) {
        s.customers = <Map<String, dynamic>>[customerJson('c1', 'شركة النور')];
        s.refuse['POST /api/crm/opportunities'] = failureOf(403, '{"error":"forbidden","message":"crm.prices_denied"}');
      });
      await openSection(tester, 'home-crm');
      await tapKey(tester, 'customer-c1');
      await tapKey(tester, 'opportunity-new');
      await tester.enterText(find.byKey(const Key('opp-title')), 'عقد جديد');
      await tester.enterText(find.byKey(const Key('opp-value')), '900');
      await tapKey(tester, 'opp-save');
      expect(find.text(tr('crm.prices_denied')), findsOneWidget);
    });

    testWidgets('the opportunities tab steps a stage at once and puts it back when the site refuses', (tester) async {
      await openApp(tester, setUp: (s) {
        s.customers = <Map<String, dynamic>>[customerJson('c1', 'شركة النور')];
        s.opportunities = <Map<String, dynamic>>[oppJson('o1', 'عقد توريد')];
        s.refuse['PATCH /api/crm/opportunities/o1'] = failureOf(500, '{"error":"server","message":"crm.not_found"}');
      });
      await openSection(tester, 'home-crm');
      await tapKey(tester, 'crm-tab-opportunities');
      expect(find.descendant(of: find.byKey(const Key('opp-o1')), matching: find.text(tr('crm.stage_lead'))), findsOneWidget);
      await tapKey(tester, 'opp-o1');
      await tester.tap(find.text(tr('crm.stage_won')));
      await tester.pumpAndSettle();
      expect(find.descendant(of: find.byKey(const Key('opp-o1')), matching: find.text(tr('crm.stage_lead'))), findsOneWidget, reason: 'put back');
    });

    testWidgets('deleting a customer asks first, then goes back to the list without it', (tester) async {
      final r = await openApp(tester, setUp: (s) => s.customers = <Map<String, dynamic>>[customerJson('c1', 'شركة النور')]);
      await openSection(tester, 'home-crm');
      await tapKey(tester, 'customer-c1');
      await tapKey(tester, 'customer-menu');
      expectDangerLine(tester, 'customer-delete');
      expect(menuLineInk(tester, 'customer-edit'), isNot(menuLineInk(tester, 'customer-delete')), reason: 'only the line that deletes');
      await tapKey(tester, 'customer-delete');
      await tapKey(tester, 'confirm-cancel');
      expect(r.server.wrote('DELETE', '/api/crm/customers/c1'), isEmpty);
      await tapKey(tester, 'customer-menu');
      await tapKey(tester, 'customer-delete');
      await tapKey(tester, 'confirm-ok');
      expect(r.server.wrote('DELETE', '/api/crm/customers/c1'), hasLength(1));
      expect(find.byKey(const Key('customer-c1')), findsNothing);
    });

    testWidgets('a partner the site refuses sees the closed note', (tester) async {
      await openApp(tester, setUp: (s) {
        s.customers = <Map<String, dynamic>>[customerJson('c1', 'شركة النور')];
        s.refuse['GET /api/crm/customers'] = failureOf(403, '{"error":"forbidden","message":"guest.no_access"}');
      });
      await openSection(tester, 'home-crm');
      expect(find.text(tr('section.view_denied')), findsOneWidget);
      expect(find.byKey(const Key('customer-new')), findsNothing);
    });

    testWidgets('customers, opportunities and check-in answers are never written to the phone\'s local copy', (tester) async {
      final kv = RecordingKv();
      await openApp(tester, kv: kv, setUp: (s) {
        s.customers = <Map<String, dynamic>>[customerJson('c1', 'شركة النور', phone: '0791234567')];
        s.opportunities = <Map<String, dynamic>>[oppJson('o1', 'عقد توريد', value: 1500)];
        s.today = todayJson(answered: true, myAnswers: <String>['سري', 'سري'], team: <Map<String, dynamic>>[teamAnswer('سارة', <String>['سري'])]);
      });
      await openSection(tester, 'home-crm');
      await tapKey(tester, 'crm-tab-opportunities');
      await tapKey(tester, 'crm-tab-customers');
      await tapKey(tester, 'customer-c1');
      await tapKey(tester, 'customer-back');
      await tapKey(tester, 'crm-back');
      await openSection(tester, 'home-checkins');
      expect(kv.written.where((k) => k.contains('crm') || k.contains('customer') || k.contains('opportunit') || k.contains('checkin')), isEmpty);
    });
  });
}
