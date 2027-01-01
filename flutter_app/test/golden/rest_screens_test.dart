import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import '../guide_screens_test.dart' show FakeGuideServer;
import '../support/chat_fixtures.dart';
import '../support/desk_fixtures.dart';
import '../support/docs_fixtures.dart';
import '../support/f6b_fixtures.dart';
import '../support/f6d_fixtures.dart';
import 'support/shots.dart';
import 'support/tour.dart';

/// THE PAGES OPENED FROM «المزيد» (step 7e): each with its glass head in Material's bar's place — the chat list's on a list, the task page's on one
/// thing opened from a list — and the round accent «new» button where the page has one. A golden per page and per theme, so a change to any of them
/// shows in the pull request. The pages whose door the tour does not script show their calm failure: their head is the same.
///
/// Every date of the data is in a year gone by, so a picture reads the same date, with its year, whatever day it is taken.
Map<String, dynamic> pastYear(Map<String, dynamic> json) => jsonDecode(jsonEncode(json).replaceAll('"2026-', '"2025-')) as Map<String, dynamic>;

/// The tour's company, with a space's topics, the approvals, the tickets, the ideas, a customer, the product sheets, the campaigns, the documents
/// and the guide.
Future<Tour> openRestTour(WidgetTester tester, {required String theme}) async {
  final t = await openTour(tester, theme: theme);
  // the space of the chat list's «إعلانات الشركة», as a forum: its topics, each a chat row (a clock time of today reads the same any day)
  t.chat.spaceTopics['s1'] = <String, dynamic>{
    'space': <String, dynamic>{'id': 's1', 'name': 'الإدارة', 'canModerate': false, 'canCreateTopic': false},
    'rows': <Object>[
      row('t1', kind: 'TOPIC', title: 'إعلانات الشركة', spaceId: 's1', lastBody: 'اجتماع الفريق الساعة 11', at: at(0, 7, 30)),
      row('t2', kind: 'TOPIC', title: 'طلبات الإجازة', spaceId: 's1', unread: 1, lastBody: 'إجازة يومين الأسبوع الجاي', at: at(0, 6, 50)),
      row('t3', kind: 'TOPIC', title: 'السياسات', spaceId: 's1', lastBody: 'تحديث دليل الموظف', at: at(0, 6, 5)),
    ],
  };
  final desk = FakeDeskServer(t.api)
    ..tickets = <Map<String, dynamic>>[pastYear(ticketRowJson('t1', 7, 'الطلب ما وصل للزبون')), pastYear(ticketRowJson('t2', 8, 'الفاتورة مكررة', priority: 'HIGH'))]
    ..ideas = <Map<String, dynamic>>[pastYear(ideaJson('i1', 'توصيل بنفس اليوم', votes: 5)), pastYear(ideaJson('i2', 'صفحة أسئلة للزبائن', status: 'PLANNED'))];
  desk.approvals['waiting'] = <Map<String, dynamic>>[pastYear(approvalJson('a1', 'شراء لابتوب لفريق المبيعات')), pastYear(approvalJson('a2', 'إجازة يومين', requester: 'خالد'))];
  desk.approvalDetails['a1'] = pastYear(approvalDetailJson('a1', 'شراء لابتوب لفريق المبيعات'));
  desk.ticketDetails['t1'] = pastYear(ticketDetailJson('t1', 7, 'الطلب ما وصل للزبون'));
  FakeF6bServer(t.api).customers = <Map<String, dynamic>>[pastYear(customerJson('c1', 'شركة النور', company: 'النور للتجارة')), pastYear(customerJson('c2', 'متجر الورد'))];
  final shelf = FakeKnowledgeServer(t.api)
    ..rows = <Map<String, dynamic>>[pastYear(sheetRowJson('k1', 'كريم الليل')), pastYear(sheetRowJson('k2', 'غسول الوجه', stock: 'low'))]
    ..campaigns = <Map<String, dynamic>>[pastYear(campaignRowJson('m1', 'حملة الشتاء'))];
  shelf.sheets['k1'] = pastYear(productSheetJson('k1', 'كريم الليل'));
  shelf.campaignDetails['m1'] = pastYear(<String, dynamic>{...campaignRowJson('m1', 'حملة الشتاء'), 'description': 'خصومات الموسم', 'items': <Object>[]});
  final docs = FakeDocsServer(t.api);
  docs.docs['d1'] = pastYear(<String, dynamic>{...docJson('d1', 'خطة الربع الأول', 'الأهداف: زيادة المبيعات وتحسين التوصيل'), 'updatedAt': '2026-12-12T10:00:00.000Z'});
  docs.docs['d2'] = pastYear(<String, dynamic>{...docJson('d2', 'دليل الموظف الجديد', 'أول يوم'), 'updatedAt': '2026-12-12T10:00:00.000Z'});
  FakeGuideServer(t.api);
  return t;
}

/// The pages and their routes, a list and then what it opens; first a space of the chat list, whose head is the same. The calendar is left out: its month and its day are today's, so its picture would
/// change with the calendar (its head is measured in `test/rest_glass_test.dart`).
const restPages = <({String name, String path})>[
  (name: 'space', path: '/space/s1'),
  (name: 'approvals', path: '/approvals'),
  (name: 'approval', path: '/approval/a1'),
  (name: 'tickets', path: '/tickets'),
  (name: 'ticket', path: '/ticket/t1'),
  (name: 'ideas', path: '/ideas'),
  (name: 'crm', path: '/crm'),
  (name: 'customer', path: '/customer/c1'),
  (name: 'knowledge', path: '/knowledge'),
  (name: 'sheet', path: '/product/k1'),
  (name: 'campaigns', path: '/campaigns'),
  (name: 'campaign', path: '/campaign/m1'),
  (name: 'documents', path: '/documents'),
  (name: 'document', path: '/document/d1'),
  (name: 'guide', path: '/guide'),
  (name: 'guide_article', path: '/guide/tasks'),
  (name: 'people', path: '/people'),
  (name: 'spaces', path: '/spaces'),
  (name: 'teamdev', path: '/team-development'),
  (name: 'goals', path: '/goals'),
  (name: 'production', path: '/production'),
  (name: 'departments', path: '/departments'),
  (name: 'analytics', path: '/analytics'),
  (name: 'requests', path: '/requests'),
  (name: 'watch', path: '/watch'),
  (name: 'checkins', path: '/checkins'),
  (name: 'time', path: '/time'),
];

void main() {
  for (final theme in <String>['night', 'tg-day']) {
    group(theme, () {
      for (final page in restPages) {
        screenTest('step 7e: ${page.name}', (tester) async {
          final t = await openRestTour(tester, theme: theme);
          await t.push(tester, page.path);
          await shot(tester, '$theme/rest_${page.name}');
        });
      }
    });
  }
}
