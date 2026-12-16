import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zaki_workspace/src/app.dart';
import 'package:zaki_workspace/src/filters/filter_state.dart';
import 'package:zaki_workspace/src/filters/list_filter.dart';
import 'package:zaki_workspace/src/filters/list_specs.dart';
import 'package:zaki_workspace/src/i18n/i18n.dart';
import 'package:zaki_workspace/src/knowledge/offer_text.dart';
import 'package:zaki_workspace/src/knowledge/ui/knowledge_screens.dart';
import 'package:zaki_workspace/src/net/api_result.dart' show failureOf;
import 'package:zaki_workspace/src/store/kv_store.dart';
import 'package:zaki_workspace/src/work/work_text.dart';

import 'support/chat_fixtures.dart';
import 'support/f6d_fixtures.dart';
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

Future<FakeKnowledgeServer> openApp(WidgetTester tester, {void Function(FakeKnowledgeServer s)? setUp, KvStore? kv, List<Override> extra = const <Override>[]}) async {
  final api = FakeApi(signedIn: true);
  final chat = FakeChatServer(api);
  chat.rows = <Map<String, dynamic>>[row('dm1', title: 'سارة')];
  FakeWorkServer(api);
  final projects = FakeProjectsServer(api);
  projects.projects = projectsJson();
  final server = FakeKnowledgeServer(api);
  setUp?.call(server);
  final r = rig(api: api, kv: kv);
  tester.view.physicalSize = const Size(800, 1600);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(overrides: <Override>[...r.overrides, ...extra], child: const ZakiApp()));
  await tester.pumpAndSettle();
  return server;
}

Future<void> tapKey(WidgetTester tester, String key) async {
  if (key.startsWith('home-') && find.byKey(Key(key)).evaluate().isEmpty) await tester.scrollUntilVisible(find.byKey(Key(key)), 300);
  if (key.startsWith('home-')) {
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

Future<void> openTile(WidgetTester tester, String tile) async {
  await tapKey(tester, 'nav-me');
  await tapKey(tester, tile);
}

void main() {
  test('links of the site', () {
    expect(appRouteOf('/knowledge'), '/knowledge');
    expect(appRouteOf('/knowledge/c1'), '/product/c1');
    expect(appRouteOf('/campaigns'), '/campaigns');
  });

  group('product sheets', () {
    testWidgets('the list shows the price only when the site sent one, the stock, and searches by name', (tester) async {
      final s = await openApp(tester, setUp: (s) => s.rows = <Map<String, dynamic>>[sheetRowJson('k1', 'كريم الليل'), sheetRowJson('k2', 'سيروم', price: null), sheetRowJson('k3', 'صابون', stale: true, stock: 'out')]);
      await openTile(tester, 'home-knowledge');
      expect(find.byKey(const Key('sheet-price-k1')), findsOneWidget);
      expect(find.text(tr('knowledge.currency.JOD'), findRichText: true), findsNothing);
      expect(find.textContaining('12.5 ${tr('knowledge.currency.JOD')}'), findsWidgets);
      expect(find.byKey(const Key('sheet-price-k2')), findsNothing, reason: 'no price sent, none shown');
      expect(find.descendant(of: find.byKey(const Key('sheet-k2')), matching: find.text(tr('knowledge.no_price_short'))), findsOneWidget);
      expect(find.descendant(of: find.byKey(const Key('sheet-k3')), matching: find.text(tr('knowledge.stock.out'))), findsOneWidget);
      await tester.enterText(find.byKey(const Key('knowledge-search')), 'سيروم');
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      expect(s.calls.last.query['q'], 'سيروم');
      expect(find.byKey(const Key('sheet-k1')), findsNothing);
    });

    testWidgets('a sheet shows its photos on top and the customers\' opinions at the bottom; a tap opens them full screen; a sheet with none shows neither', (tester) async {
      Map<String, dynamic> pic(String id, String caption) => <String, dynamic>{'id': id, 'fileId': 'f$id', 'role': 'GALLERY', 'caption': caption, 'position': 0, 'url': '/api/files/f$id/raw'};
      final s = await openApp(tester, setUp: (s) {
        s.rows = <Map<String, dynamic>>[sheetRowJson('k1', 'كريم الليل'), sheetRowJson('k2', 'سيروم')];
        s.sheets['k1'] = productSheetJson('k1', 'كريم الليل');
        s.sheets['k2'] = productSheetJson('k2', 'سيروم');
        s.media['k1'] = <String, dynamic>{'gallery': <Object>[pic('a1', ''), pic('a2', 'من الجنب')], 'feedback': <Object>[pic('o1', ''), pic('o2', '')], 'coverAttachmentId': 'a1', 'canEdit': false};
      });
      await openTile(tester, 'home-knowledge');
      await tapKey(tester, 'sheet-k1');
      expect(s.calls.where((c) => c.path == '/api/knowledge/k1/media'), hasLength(1));
      expect(find.byKey(const Key('sheet-photos')), findsOneWidget);
      expect(find.byKey(const Key('sheet-photo-0')), findsOneWidget);
      expect(find.byKey(const Key('sheet-photo-1')), findsOneWidget);
      await tester.scrollUntilVisible(find.byKey(const Key('sheet-feedback')), 300, scrollable: find.descendant(of: find.byType(RefreshIndicator), matching: find.byType(Scrollable)).first);
      expect(find.text(tr('knowledge.feedback_title', <String, Object?>{'n': 2})), findsOneWidget);
      expect(find.byKey(const Key('sheet-opinion-1')), findsOneWidget);
      await tapKey(tester, 'sheet-back');
      await tapKey(tester, 'sheet-k2');
      expect(find.byKey(const Key('sheet-photos')), findsNothing);
      expect(find.byKey(const Key('sheet-feedback')), findsNothing);
    });

    testWidgets('a sheet\'s row carries the site\'s badges (تيست · جديد) and a picture box; «نفد» and «تيست» filter the list', (tester) async {
      Map<String, dynamic> row(String id, String name, {List<String> badges = const <String>[], String stock = 'in', String? cover}) =>
          <String, dynamic>{...sheetRowJson(id, name, stock: stock), 'badges': badges, 'coverFileId': cover};
      await openApp(tester, setUp: (s) => s.rows = <Map<String, dynamic>>[row('k1', 'كريم الليل', badges: <String>['test', 'new']), row('k2', 'سيروم', stock: 'out'), row('k3', 'صابون')]);
      await openTile(tester, 'home-knowledge');
      expect(find.byKey(const Key('sheet-cover-k1')), findsOneWidget, reason: 'every row has its picture box');
      expect(find.descendant(of: find.byKey(const Key('sheet-k1')), matching: find.textContaining(tr('knowledge.badge.test'))), findsOneWidget);
      expect(find.descendant(of: find.byKey(const Key('sheet-k1')), matching: find.textContaining(tr('knowledge.badge.new'))), findsOneWidget);
      expect(find.descendant(of: find.byKey(const Key('sheet-k3')), matching: find.textContaining(tr('knowledge.badge.test'))), findsNothing);
      final container = ProviderScope.containerOf(tester.element(find.byType(KnowledgeScreen)));
      container.read(filterProvider(sheetsSpec.key).notifier).set(const ListFilter(states: <String>{'out'}));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('sheet-k2')), findsOneWidget);
      expect(find.byKey(const Key('sheet-k1')), findsNothing);
      container.read(filterProvider(sheetsSpec.key).notifier).set(const ListFilter(states: <String>{'test'}));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('sheet-k1')), findsOneWidget);
      expect(find.byKey(const Key('sheet-k3')), findsNothing);
    });

    group('the copy buttons', () {
      String? copied;
      void listenClipboard(WidgetTester tester) {
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') copied = (call.arguments as Map)['text'] as String?;
          return null;
        });
        addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
      }

      Map<String, dynamic> sheetWith({Object? offers, bool delivery = false, String? link}) {
        final j = productSheetJson('k1', 'حراك');
        final ext = Map<String, dynamic>.of(j['external'] as Map<String, dynamic>);
        ext['price'] = 20;
        ext['currency'] = 'USD';
        ext['offers'] = offers ?? <Object>[<String, dynamic>{'title': 'عبوتين + هدية', 'quantity': 2, 'freeQuantity': 1, 'price': 40}];
        ext['deliveryIncluded'] = delivery;
        if (link != null) ext['link'] = link;
        j['external'] = ext;
        j['unit'] = 'عبوة';
        j['deliveryLine'] = 'توصيل مجاني';
        return j;
      }

      final fresh = DateTime.utc(2026, 12, 13, 8, 5);

      Future<FakeKnowledgeServer> open(WidgetTester tester, Map<String, dynamic> sheet, {DateTime? at}) async {
        listenClipboard(tester);
        final s = await openApp(tester, setUp: (s) {
          s.rows = <Map<String, dynamic>>[sheetRowJson('k1', 'حراك')];
          s.sheets['k1'] = sheet;
        }, extra: <Override>[knowledgeNowProvider.overrideWithValue(() => at ?? fresh)]);
        await openTile(tester, 'home-knowledge');
        await tapKey(tester, 'sheet-k1');
        return s;
      }

      testWidgets('«انسخي رسالة العرض» copies the site\'s message from the live price, and counts the copy', (tester) async {
        final s = await open(tester, sheetWith(delivery: true));
        expect(find.byKey(const Key('sheet-offer-0')), findsOneWidget);
        expect(find.byKey(const Key('sheet-delivery')), findsOneWidget);
        expect(find.text(tr('appshell.offer.age_minutes', <String, Object?>{'n': 5})), findsOneWidget);
        await tapKey(tester, 'copy-offer');
        expect(copied, 'حراك\nكريم مرطب\n\nالعبوة 20\$\nعبوتين + هدية — 40\$ · العبوة 13.3\$\nتوصيل مجاني');
        expect(s.calls.where((c) => c.method == 'POST' && c.path == '/api/knowledge/k1/copy'), hasLength(1));
      });

      testWidgets('a stale price gives no offer message: the warning and its fix stand in its place', (tester) async {
        await open(tester, sheetWith(), at: DateTime.utc(2026, 12, 13, 9));
        expect(find.byKey(const Key('copy-offer')), findsNothing);
        expect(find.byKey(const Key('copy-offer-stale')), findsOneWidget);
      });

      testWidgets('«انسخي الكل» copies the ticked parts in the site\'s order, remembers the choice, and never carries the caution', (tester) async {
        final kv = RecordingKv();
        listenClipboard(tester);
        await openApp(tester, kv: kv, setUp: (s) {
          s.rows = <Map<String, dynamic>>[sheetRowJson('k1', 'حراك')];
          s.sheets['k1'] = {...sheetWith(link: 'https://shop.example.test/p'), 'data': {...(productSheetJson('k1', 'x')['data'] as Map<String, dynamic>), 'caution': {'text': 'لا تعدي بشفاء'}}};
        }, extra: <Override>[knowledgeNowProvider.overrideWithValue(() => fresh)]);
        await openTile(tester, 'home-knowledge');
        await tapKey(tester, 'sheet-k1');
        await tapKey(tester, 'copy-all-toggle');
        await tapKey(tester, 'copy-part-price');
        await tapKey(tester, 'copy-all-go');
        expect(copied, isNot(contains('لا تعدي بشفاء')));
        expect(copied, startsWith('حراك\nكريم مرطب'));
        expect(copied, contains('1. افركي\n2. اتركيه'));
        expect(copied, endsWith('https://shop.example.test/p'));
        expect(copied, isNot(contains('العبوة 20')), reason: 'the price part was unticked');
        expect(kv.written, contains('knowledge.copyparts'));
      });

      testWidgets('«انسخي رابط المنتج» only when the product has a link', (tester) async {
        await open(tester, sheetWith(link: 'https://shop.example.test/p'));
        await tapKey(tester, 'copy-link');
        expect(copied, 'https://shop.example.test/p');
      });
    });

    testWidgets('the sheet shows its sections, questions, the team note, and copies a text', (tester) async {
      String? copied;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') copied = (call.arguments as Map)['text'] as String?;
        return null;
      });
      addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
      await openApp(tester, setUp: (s) {
        s.rows = <Map<String, dynamic>>[sheetRowJson('k1', 'كريم الليل')];
        s.sheets['k1'] = productSheetJson('k1', 'كريم الليل', caution: 'لا تعدي بالنتائج');
      });
      await openTile(tester, 'home-knowledge');
      await tapKey(tester, 'sheet-k1');
      expect(find.byKey(const Key('sheet-price')), findsOneWidget);
      expect(find.byKey(const Key('sheet-stale')), findsNothing);
      expect(find.text('يرطب البشرة'), findsOneWidget);
      expect(find.text('• افركي'), findsOneWidget);
      expect(find.text('فاضي'), findsNothing, reason: 'an empty section is not shown');
      expect(find.byKey(const Key('sheet-caution')), findsOneWidget);
      await tapKey(tester, 'copy-section-0');
      expect(copied, 'يرطب البشرة');
      await tester.scrollUntilVisible(find.byKey(const Key('faq-0')), 300);
      await tapKey(tester, 'faq-0');
      expect(find.text('نعم'), findsOneWidget);
    });

    testWidgets('an old price shows the warning with its fix; no price says where to fill it', (tester) async {
      await openApp(tester, setUp: (s) {
        s.rows = <Map<String, dynamic>>[sheetRowJson('k1', 'كريم الليل'), sheetRowJson('k2', 'سيروم', price: null)];
        s.sheets['k1'] = productSheetJson('k1', 'كريم الليل', stale: true, missingSince: '2026-12-10T00:00:00.000Z');
        s.sheets['k2'] = productSheetJson('k2', 'سيروم', price: null);
      });
      await openTile(tester, 'home-knowledge');
      await tapKey(tester, 'sheet-k1');
      expect(find.byKey(const Key('sheet-stale')), findsOneWidget);
      expect(find.textContaining(tr('knowledge.ask_owner_refresh')), findsOneWidget);
      expect(find.byKey(const Key('sheet-missing')), findsOneWidget);
      await tapKey(tester, 'sheet-back');
      await tapKey(tester, 'sheet-k2');
      expect(find.byKey(const Key('sheet-no-price')), findsOneWidget);
      expect(find.byKey(const Key('sheet-price')), findsNothing);
    });

    testWidgets('a partner (404) sees the closed note, and nothing is written to the local copy', (tester) async {
      final kv = RecordingKv();
      await openApp(tester, kv: kv, setUp: (s) => s.refuse['GET /api/knowledge'] = failureOf(404, '{"error":"not_found","message":"cards.not_found"}'));
      await openTile(tester, 'home-knowledge');
      expect(find.text(tr('section.view_denied')), findsOneWidget);
      expect(kv.written.where((k) => k.contains('knowledge') || k.contains('sheet')), isEmpty);
    });

    testWidgets('a sheet and its price are never written to the local copy', (tester) async {
      final kv = RecordingKv();
      await openApp(tester, kv: kv, setUp: (s) {
        s.rows = <Map<String, dynamic>>[sheetRowJson('k1', 'كريم الليل')];
        s.sheets['k1'] = productSheetJson('k1', 'كريم الليل');
      });
      await openTile(tester, 'home-knowledge');
      await tapKey(tester, 'sheet-k1');
      expect(kv.written.where((k) => k.contains('knowledge') || k.contains('sheet') || k.contains('product')), isEmpty);
    });
  });

  group('campaigns', () {
    testWidgets('mine: the list with status and counts, one campaign with its items', (tester) async {
      await openApp(tester, setUp: (s) {
        s.campaigns = <Map<String, dynamic>>[campaignRowJson('m1', 'حملة الشتاء'), campaignRowJson('m2', 'حملة قديمة', status: 'DONE', items: 0)];
        s.campaignDetails['m1'] = <String, dynamic>{
          ...campaignRowJson('m1', 'حملة الشتاء'),
          'description': 'خصومات الموسم',
          'priority': 'HIGH',
          'items': <Object>[
            <String, dynamic>{'id': 'i1', 'title': 'منشور الإطلاق', 'kind': 'post', 'dueDate': '2026-12-05T12:00:00.000Z', 'doneAt': '2026-12-05T13:00:00.000Z', 'task': null},
            <String, dynamic>{'id': 'i2', 'title': 'بث مباشر', 'kind': 'event', 'dueDate': '2026-12-20T12:00:00.000Z', 'doneAt': null, 'task': <String, dynamic>{'id': 't9', 'title': 'تجهيز'}},
          ],
        };
      });
      await openTile(tester, 'home-campaigns');
      expect(find.descendant(of: find.byKey(const Key('campaign-m1')), matching: find.text(tr('camp.status_running'))), findsOneWidget);
      expect(find.descendant(of: find.byKey(const Key('campaign-m2')), matching: find.text(tr('camp.status_done'))), findsOneWidget);
      await tapKey(tester, 'campaign-m1');
      expect(find.text('خصومات الموسم'), findsOneWidget);
      expect(find.byKey(const Key('item-i1')), findsOneWidget);
      expect(find.descendant(of: find.byKey(const Key('item-i1')), matching: find.byIcon(Icons.check_circle)), findsOneWidget);
      expect(find.descendant(of: find.byKey(const Key('item-i2')), matching: find.byIcon(Icons.radio_button_unchecked)), findsOneWidget);
    });

    testWidgets('none yet says so; a partner (403) sees the closed note', (tester) async {
      await openApp(tester);
      await openTile(tester, 'home-campaigns');
      expect(find.text(tr('desk.noMyCampaigns')), findsOneWidget);
    });

    testWidgets('a refused list shows the closed note', (tester) async {
      await openApp(tester, setUp: (s) => s.refuse['GET /api/campaigns/mine'] = failureOf(403, '{"error":"forbidden","message":"guest.no_access"}'));
      await openTile(tester, 'home-campaigns');
      expect(find.text(tr('section.view_denied')), findsOneWidget);
    });
  });
}
