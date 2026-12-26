import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:zaki_workspace/src/app.dart';
import 'package:zaki_workspace/src/net/api_result.dart';
import 'package:zaki_workspace/src/net/models.dart';
import 'package:zaki_workspace/src/shell/router.dart';

import '../../support/call_fakes.dart';
import '../../support/chat_fixtures.dart';
import '../../support/fakes.dart';
import '../../support/platform_fakes.dart' show FakeRecorder, FakeSpeech;
import '../../support/files_fixtures.dart';
import '../../support/projects_fixtures.dart';
import '../../support/work_fixtures.dart';

/// A moment of TODAY or yesterday at a fixed clock time, as the site writes it (UTC). The screen reads «اليوم» / «أمس» and the same clock on any day and in
/// any time zone, so a golden picture of a chat does not change with the calendar.
String at(int daysAgo, int hour, int minute) {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day - daysAgo, hour, minute).toUtc().toIso8601String();
}

Map<String, dynamic> sys(String id, String k, {String name = 'سارة', bool mine = false, required String when}) => msg(id, body: '', name: name, mine: mine, at: when, extra: <String, dynamic>{
      'kind': 'SYSTEM',
      'system': <String, dynamic>{'k': k, 'p': <String, dynamic>{}},
    });

Map<String, dynamic> voice(String id, {bool mine = false, required String when, int seconds = 14}) => msg(id, body: '', mine: mine, at: when, extra: <String, dynamic>{
      'kind': 'VOICE',
      'attachments': <Object>[
        <String, dynamic>{
          'id': 'v-$id',
          'kind': 'AUDIO',
          'name': 'voice.m4a',
          'mime': 'audio/mp4',
          'size': 42000,
          'durationMs': seconds * 1000,
          'url': '/api/chat/attachments/v-$id',
          'peaks': <int>[for (var i = 0; i < 48; i++) 18 + ((i * 37) % 70)],
        },
      ],
    });

/// The conversation of every chat screenshot: a private chat with سارة, a day apart, with a reply, a voice message and a run of call lines (what the
/// owner saw on his phone).
List<Map<String, dynamic>> dmMessages() => <Map<String, dynamic>>[
      msg('y01', body: 'مساء الخير، في عندك وقت نحكي بكرة؟', at: at(1, 8, 1)),
      msg('y02', body: 'أكيد، الصبح بكون فاضي', mine: true, status: 'read', at: at(1, 8, 3)),
      msg('y03', body: 'تمام، بدي أفهم وضع الطلبيات', at: at(1, 8, 4)),
      msg('y04', body: 'في ثلاث طلبيات متأخرة من الأسبوع الماضي', mine: true, status: 'read', at: at(1, 8, 6)),
      msg('y05', body: 'وليش تأخروا؟', at: at(1, 8, 7)),
      msg('y06', body: 'شركة الشحن غيّرت المواعيد بدون ما تبلغنا', mine: true, status: 'read', at: at(1, 8, 9)),
      msg('y07', body: 'لازم نحكي معهم ونثبّت موعد واضح', at: at(1, 8, 10)),
      msg('y08', body: 'حكيت معهم وبستنّى ردهم', mine: true, status: 'read', at: at(1, 8, 12)),
      msg('y09', body: 'تمام، خبّرني أول ما يردّوا', at: at(1, 8, 14)),
      msg('y10', body: 'أكيد', mine: true, status: 'read', at: at(1, 8, 15)),
      msg('y11', body: 'وكمان بدنا نراجع أسعار الشحن للشهر الجاي', at: at(1, 8, 30)),
      msg('y12', body: 'جهّزت جدول فيه العروض الثلاثة', mine: true, status: 'read', at: at(1, 8, 33)),
      msg('y13', body: 'ابعتلي ياه بعد الاجتماع', at: at(1, 8, 34)),
      msg('y14', body: 'تمام', mine: true, status: 'read', at: at(1, 8, 35)),
      msg('m01', body: 'مرحبا أحمد، وصلت البضاعة على المستودع؟', at: at(1, 9, 12)),
      msg('m02', body: 'أيوه وصلت الصبح، عم نعدّها هلّق', mine: true, status: 'read', at: at(1, 9, 20)),
      msg('m03', body: 'تمام، بدي جرد الأصناف قبل الساعة 3', at: at(1, 9, 21)),
      sys('c01', 'call_started', name: 'أحمد', mine: true, when: at(1, 9, 30)),
      sys('c02', 'call_ended', when: at(1, 9, 41)),
      sys('c03', 'call_missed', when: at(1, 13, 5)),
      sys('c04', 'call_started', when: at(1, 13, 7)),
      sys('c05', 'call_ended', when: at(1, 13, 15)),
      msg('m04', body: 'صباح الخير، في تحديث على الطلبية؟', at: at(0, 8, 2)),
      msg('m05', body: 'صباح النور، الطلبية جاهزة وبتطلع بعد الظهر', mine: true, status: 'read', at: at(0, 8, 10)),
      msg('m06', body: 'ممتاز، وبالنسبة للفاتورة؟', at: at(0, 8, 11)),
      msg('m07', body: 'ببعتلك ياها بعد ما يخلص المحاسب', mine: true, status: 'read', at: at(0, 8, 12), extra: <String, dynamic>{
        'replyTo': <String, dynamic>{'id': 'm06', 'authorName': 'سارة', 'preview': 'ممتاز، وبالنسبة للفاتورة؟'},
      }),
      voice('m08', when: at(0, 9, 40)),
      msg('m09', body: 'سمعت الرسالة، رح أرتّب الموضوع مع الشباب', mine: true, status: 'delivered', at: at(0, 9, 44)),
      msg('m10', body: 'تسلم إيدك', at: at(0, 9, 45)),
    ];

class Tour {
  Tour(this.api, this.chat, this.container, this.calls, this.rooms, this.work, this.recorder, this.speech);
  final FakeApi api;
  final FakeChatServer chat;
  final ProviderContainer container;

  /// The call's doors on the site and its room (F5).
  final FakeCallServer calls;

  /// The site's work doors (today · my work · tasks · instant), scripted.
  final FakeWorkServer work;

  /// The microphone's stand-in: a test makes it hear something.
  final FakeRecorder recorder;

  /// The phone's speech recognition's stand-in: a test says what it hears.
  final FakeSpeech speech;
  final FakeRooms rooms;

  GoRouter get router => container.read(routerProvider);

  Future<void> go(WidgetTester tester, String path) async {
    router.go(path);
    await tester.pumpAndSettle();
  }

  Future<void> push(WidgetTester tester, String path) async {
    unawaited(router.push(path));
    await tester.pumpAndSettle();
  }
}


/// The whole app, signed in, with a company's worth of data behind the scripted site: chats, the day, tasks, projects and a board, the library, the
/// bell and the account. [theme] is the person's theme on the site (`Me.theme`); [onboarding] makes them a new person who still owes the first steps.
Future<Tour> openTour(WidgetTester tester, {String theme = 'night', bool signedIn = true, bool onboarding = false, List<dynamic> extra = const []}) async {
  final api = FakeApi(signedIn: signedIn);
  api.meNow = Me(id: 'u1', name: 'أحمد', username: 'ahmad', theme: theme, mustChangePassword: onboarding, transparencyPending: onboarding);
  final chat = FakeChatServer(api);
  chat.rows = <Map<String, dynamic>>[
    row('t1', kind: 'TOPIC', title: 'إعلانات الشركة', spaceId: 's1', lastBody: 'اجتماع الفريق الساعة 11', at: at(0, 7, 30), pinned: true),
    row('dm1', title: 'سارة', unread: 2, lastBody: 'تسلم إيدك', at: at(0, 9, 45)),
    row('g1', kind: 'GROUP', title: 'فريق المبيعات', lastBody: 'تم إرسال العرض للزبون', mine: true, at: at(0, 9, 2), muted: true),
    row('dm2', title: 'محمد العلي', lastBody: 'بكرة بمرّ على المكتب', at: at(0, 8, 40)),
    row('g2', kind: 'GROUP', title: 'المستودع', unread: 5, lastBody: 'وصلت الشحنة', at: at(0, 8, 15), mentions: 1),
    row('dm3', title: 'ليلى حداد', lastBody: 'تمام', mine: true, at: at(0, 7, 55)),
    row('dm4', title: 'خالد', lastBody: 'شكرًا كتير', at: at(0, 7, 41)),
    row('g3', kind: 'GROUP', title: 'التسويق', lastBody: 'الحملة الجديدة جاهزة', at: at(0, 7, 2)),
  ];
  chat.messages['dm1'] = dmMessages();
  // «آخر ظهور قبل 5 دقايق» on any day at any hour (a clock time would read «اليوم» or «أمس» depending on when the test runs)
  chat.header('dm1')['peerLastSeenAt'] = DateTime.now().subtract(const Duration(minutes: 5, seconds: 1)).toUtc().toIso8601String();
  chat.messages['g1'] = <Map<String, dynamic>>[msg('g1-1', body: 'تم إرسال العرض للزبون', mine: true, status: 'read', at: at(0, 9, 2))];
  chat.header('g1', kind: 'GROUP', title: 'فريق المبيعات');

  final work = FakeWorkServer(api);
  final workAndChat = api.server!;
  work.today = todayJson(
    overdue: <Map<String, dynamic>>[todayTask('w1', 'راجع عقد المورد الجديد', due: 'أمس', priority: 'HIGH')],
    today: <Map<String, dynamic>>[todayTask('w2', 'جهّز عرض الأسعار للزبون'), todayTask('w3', 'اتصل بشركة الشحن'), todayTask('w4', 'حدّث جدول المخزون')],
    later: <Map<String, dynamic>>[todayTask('w5', 'اجتماع التخطيط الشهري', due: 'بكرة'), todayTask('w6', 'تقرير المبيعات الأسبوعي', due: 'الخميس')],
    doneToday: 2,
    // one project to add to: «مهمة جديدة» is offered
    quickAdd: quickAddJson(),
  );
  work.myWork['today'] = myWorkJson('today', <Map<String, dynamic>>[
    workRow('w2', 'جهّز عرض الأسعار للزبون', due: at(0, 15, 0)),
    workRow('w3', 'اتصل بشركة الشحن', due: at(0, 17, 0), priority: 'HIGH'),
    workRow('w4', 'حدّث جدول المخزون', due: at(0, 18, 0), names: <String>['أحمد', 'ليلى']),
  ]);
  // made and talked about on fixed days of THIS year: «15 كانون الثاني 09:30» reads the same whatever day the pictures are taken
  final year = DateTime.now().year;
  String on(int day, int hour, int minute) => DateTime(year, 1, day, hour, minute).toUtc().toIso8601String();
  work.sheets['w2'] = sheetJson(
    'w2',
    title: 'جهّز عرض الأسعار للزبون',
    due: at(0, 15, 0),
    priority: 'HIGH',
    assignees: <String>['u1', 'u3'],
    board: 'المبيعات',
    createdAt: on(15, 9, 30),
    description: 'العرض للزبون الجديد مع الخصم المتفق عليه.',
    comments: <Map<String, dynamic>>[
      <String, dynamic>{'id': 'k2', 'author': 'أحمد', 'authorId': 'u1', 'body': 'تمام، بخلّص المسودة اليوم وببعتلك ياها.', 'createdAt': on(16, 8, 40)},
      <String, dynamic>{'id': 'k1', 'author': 'سارة', 'authorId': 'u2', 'body': 'لا تنسى الخصم اللي اتفقنا عليه مع الزبون.', 'createdAt': on(15, 10, 5)},
    ],
  );

  // the projects and files stand-ins answer EVERY path they get: each gets only its own (the router below)
  api.server = null;
  final projects = FakeProjectsServer(api);
  final projectsSite = api.server!;
  // made on fixed days of THIS year (as the task's comments above); no project or card day that the pictures would read as «متأخرة» one month and
  // not the next: a card's day is today or tomorrow, which read «اليوم» and «بكرا» whenever the pictures are taken
  projects.projects = projectsJson(
    inboxes: <Map<String, dynamic>>[projectRowJson('in1', 'صندوق المهام', tasks: 3)],
    projects: <Map<String, dynamic>>[
      projectRowJson('p1', 'مشروع المبيعات', tasks: 12, boards: 2, description: 'خطة البيع للربع الجاي مع الموزعين الجدد.', createdAt: on(5, 9, 30), createdByName: 'سارة'),
      projectRowJson('p2', 'إطلاق المنتج الجديد', status: 'AT_RISK', tasks: 7, createdAt: on(8, 11, 0), createdByName: 'أحمد'),
      projectRowJson('p3', 'تجديد المستودع', status: 'ON_HOLD', tasks: 4, createdAt: on(2, 10, 15)),
      projectRowJson('p4', 'حملة رمضان', status: 'COMPLETED', tasks: 9, boards: 1, createdAt: on(1, 8, 0), createdByName: 'ليلى'),
    ],
  );
  projects.project['p1'] = projectJson('p1', 'مشروع المبيعات', description: 'خطة البيع للربع الجاي مع الموزعين الجدد.', boards: <Map<String, dynamic>>[
    <String, dynamic>{'id': 'b1', 'name': 'لوحة المبيعات', 'tasks': 6},
    <String, dynamic>{'id': 'b2', 'name': 'متابعة الزبائن', 'tasks': 2},
  ]);
  projects.boards['b1'] = boardJson('b1', 'لوحة المبيعات', columns: <Map<String, dynamic>>[
    columnJson('c1', 'للعمل'),
    columnJson('c2', 'قيد التنفيذ', color: '#f59e0b'),
    columnJson('c3', 'منتهي', done: true, color: '#22c55e'),
  ], cards: <Map<String, dynamic>>[
    cardJson('k1', 'اتصل بالزبائن القدامى', 'c1', priority: 'HIGH', due: at(0, 15, 0), comments: 3, createdBy: 'سارة', createdText: '5 كانون الثاني 09:30', labels: <Map<String, dynamic>>[<String, dynamic>{'id': 'l1', 'name': 'زبائن', 'color': '#3b82f6'}]),
    cardJson('k2', 'جهّز عرض الأسعار', 'c1', due: at(-1, 12, 0), stepsDone: 1, stepsTotal: 3, assignees: <String>['أحمد', 'ليلى'], createdBy: 'أحمد', createdText: '8 كانون الثاني 11:00'),
    cardJson('k3', 'حدّث جدول المخزون', 'c2', priority: 'URGENT', pinned: true, createdBy: 'أحمد', createdText: '9 كانون الثاني 10:20'),
    cardJson('k4', 'راجع العقد', 'c3', completed: true, priority: 'LOW', createdBy: 'ليلى', createdText: '2 كانون الثاني 14:00'),
  ]);

  api.server = null;
  final files = FakeFilesServer(api);
  final filesSite = api.server!;
  files.files = <Map<String, dynamic>>[
    fileJson('f1', 'عرض الأسعار - كانون الأول.pdf', size: 482000),
    fileJson('f2', 'جدول المخزون.xlsx', mime: 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet', size: 91000, versions: 3, version: 3),
    fileJson('f3', 'صورة الشحنة.jpg', mime: 'image/jpeg', size: 1300000, uploader: 'محمد العلي'),
    fileJson('f4', 'عقد المورد.docx', mime: 'application/vnd.openxmlformats-officedocument.wordprocessingml.document', size: 64000),
  ];
  files.notifications = <Map<String, dynamic>>[
    <String, dynamic>{...notificationJson('n1', 'سارة عيّنتلك مهمة: جهّز عرض الأسعار', taskId: 'w2'), 'createdAt': at(0, 8, 30)},
    <String, dynamic>{...notificationJson('n2', 'محمد ذكرك بمحادثة المستودع', read: true), 'createdAt': at(0, 7, 15)},
  ];
  // a file's day is drawn as a date: one of a past year reads the same on any day
  files.files = <Map<String, dynamic>>[for (final f in files.files) <String, dynamic>{...f, 'createdAt': '2025-12-10T10:00:00.000Z'}];

  final calls = FakeCallServer();
  api.server = (method, path, query, body) async {
    final call = calls.handle(method, path, body);
    if (call != null) return call;
    if (path == '/api/me/sessions') {
      return Ok(<String, dynamic>{
        'sessions': <Object>[
          <String, dynamic>{'id': 's1', 'current': true, 'createdAt': at(3, 8, 0), 'lastSeenAt': at(0, 9, 0), 'userAgent': 'Dart/3.14 (dart:io)'},
        ],
      });
    }
    if (path == '/api/me/last-seen') return const Ok(<String, dynamic>{'hide': false});
    if (path == '/api/me/theme') return Ok(<String, dynamic>{'ok': true, 'theme': (body as Map)['theme']});
    if (path.startsWith('/api/files') || path.startsWith('/api/notifications')) return filesSite(method, path, query, body);
    final board = path.startsWith('/api/work/projects') || path.startsWith('/api/work/boards') || path.startsWith('/api/boards') || path.startsWith('/api/goals') ||
        path.startsWith('/api/milestones') || path.startsWith('/api/projects') || (path.startsWith('/api/tasks/') && path.endsWith('/move')) ||
        (path == '/api/tasks' && body is Map && body['columnId'] != null);
    if (board) return projectsSite(method, path, query, body);
    return workAndChat(method, path, query, body);
  };

  final r = rig(api: api);
  await tester.pumpWidget(ProviderScope(overrides: [...r.overrides, ...extra], child: const ZakiApp()));
  await tester.pumpAndSettle();
  return Tour(api, chat, ProviderScope.containerOf(tester.element(find.byType(ZakiApp))), calls, r.rooms, work, r.recorder, r.speech);
}
