import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../desktop/layout/chats_home.dart';
import '../desktop/layout/desktop_layout.dart';

import '../auth/onboarding_screen.dart';
import '../auth/session.dart';
import '../device/device_line.dart';
import '../update/app_updater.dart';
import '../auth/sign_in_screen.dart';
import '../calls/ui/call_ring_view.dart';
import '../calls/ui/call_screen.dart';
import '../analytics/ui/analytics_screen.dart';
import '../approvals/ui/approvals_screens.dart';
import '../chat/chat_shell.dart';
import '../chat/ui/conversation_screen.dart';
import '../chat/ui/space_screen.dart';
import '../files/ui/library_screen.dart';
import '../home/home_screen.dart';
import '../ideas/ui/ideas_screen.dart';
import '../notifications/ui/notifications_screen.dart';
import '../projects/ui/board_screen.dart';
import '../projects/ui/goals_screen.dart';
import '../projects/ui/project_screen.dart';
import '../projects/ui/projects_screen.dart';
import '../providers.dart';
import '../work/ui/my_work_screen.dart';
import '../work/ui/task_screen.dart';
import '../work/ui/today_screen.dart';
import '../tickets/ui/tickets_screens.dart';
import '../calendar/ui/calendar_screen.dart';
import '../campaigns/ui/campaigns_screens.dart';
import '../knowledge/ui/knowledge_screens.dart';
import '../documents/ui/document_screen.dart';
import '../documents/ui/documents_screen.dart';
import '../checkins/ui/checkins_screen.dart';
import '../account/ui/account_screen.dart';
import '../guide/ui/guide_screens.dart';
import '../departments/ui/departments_screen.dart';
import '../people/ui/people_screen.dart';
import '../requests/ui/requests_screen.dart';
import '../watch/ui/watch_screen.dart';
import '../production/ui/production_screen.dart';
import '../spaces/ui/spaces_screen.dart';
import '../teamdev/ui/teamdev_screen.dart';
import '../time/ui/time_screen.dart';
import '../crm/ui/crm_screen.dart';
import '../crm/ui/customer_screen.dart';
import 'nav_shell.dart';
import 'splash.dart';

/// Where a signed-in person lands: «اليوم», the site's first place (a test starts where its screen is).
final homePathProvider = Provider<String>((ref) => '/today');

/// Which address a person may be on, by where they stand. Pure: a test pins every row.
String? gateRedirect(Gate gate, String location, {String home = '/today'}) {
  const splash = '/splash';
  const signIn = '/sign-in';
  const onboarding = '/onboarding';
  switch (gate) {
    case Gate.starting:
      return location == splash ? null : splash;
    case Gate.signedOut:
      return location == signIn ? null : signIn;
    case Gate.onboarding:
      return location == onboarding ? null : onboarding;
    case Gate.inside:
      return (location == splash || location == signIn || location == onboarding) ? home : null;
  }
}

/// The router follows the session: every change of the gate re-decides the address. The screen's name goes to the crash store (the one piece of context a stack lacks).
final routerProvider = Provider<GoRouter>((ref) {
  final changes = ValueNotifier<int>(0);
  ref.listen<SessionState>(sessionProvider, (previous, next) {
    if (previous?.gate != next.gate) changes.value++;
  });
  ref.onDispose(changes.dispose);
  // the sheets open over the four places: the bar steps aside for them (nav_shell.dart)
  final popups = PopupWatch();
  ref.onDispose(popups.dispose);
  final router = GoRouter(
    initialLocation: '/splash',
    refreshListenable: changes,
    redirect: (context, state) {
      final location = state.uri.path;
      ref.read(crashStoreProvider).currentScreen = location;
      return gateRedirect(ref.read(sessionProvider).gate, location, home: ref.read(homePathProvider));
    },
    routes: <RouteBase>[
      GoRoute(path: '/splash', builder: (context, state) => const SplashScreen()),
      GoRoute(path: '/sign-in', builder: (context, state) => const SignInScreen()),
      GoRoute(path: '/onboarding', builder: (context, state) => const OnboardingScreen()),
      // everything a signed-in person sees runs under the live line and the outbox
      ShellRoute(
        builder: (context, state, child) => DesktopLayout(path: state.uri.path, child: UpdateLayer(child: DeviceLineLayer(child: ChatLifecycle(child: CallRingLayer(child: child))))),
        routes: <RouteBase>[
          // the six places of the bar at the bottom
          ShellRoute(
            observers: <NavigatorObserver>[popups],
            builder: (context, state, child) => NavShell(path: state.uri.path, popups: popups, child: child),
            routes: <RouteBase>[
              GoRoute(path: '/', builder: (context, state) => const ChatsHome()),
              GoRoute(path: '/today', builder: (context, state) => const TodayScreen()),
              GoRoute(path: '/tasks', builder: (context, state) => const MyWorkScreen()),
              GoRoute(path: '/files', builder: (context, state) => const LibraryScreen()),
              // the other two tabs of the library place: under the same bar
              GoRoute(path: '/documents', builder: (context, state) => const DocumentsScreen()),
              GoRoute(path: '/knowledge', builder: (context, state) => const KnowledgeScreen()),
              // the other two tabs of the library place: under the same bar
                      GoRoute(path: '/watch', builder: (context, state) => const WatchScreen()),
              GoRoute(path: '/me', builder: (context, state) => const HomeScreen()),
            ],
          ),
          GoRoute(path: '/approvals', builder: (context, state) => const ApprovalsScreen()),
          GoRoute(path: '/approval/:id', builder: (context, state) => ApprovalScreen(key: ValueKey<String>(state.pathParameters['id']!), id: state.pathParameters['id']!)),
          GoRoute(path: '/tickets', builder: (context, state) => const TicketsScreen()),
          GoRoute(path: '/ticket/:id', builder: (context, state) => TicketScreen(key: ValueKey<String>(state.pathParameters['id']!), id: state.pathParameters['id']!)),
          GoRoute(path: '/ideas', builder: (context, state) => const IdeasScreen()),
          GoRoute(path: '/calendar', builder: (context, state) => const CalendarScreen()),
          GoRoute(path: '/checkins', builder: (context, state) => const CheckinsScreen()),
          GoRoute(path: '/time', builder: (context, state) => const TimeScreen()),
          GoRoute(path: '/guide', builder: (context, state) => const GuideScreen()),
          GoRoute(path: '/guide/:slug', builder: (context, state) => GuideArticleScreen(key: ValueKey<String>(state.pathParameters['slug']!), slug: state.pathParameters['slug']!)),
          GoRoute(path: '/people', builder: (context, state) => const PeopleScreen()),
          GoRoute(path: '/requests', builder: (context, state) => const RequestsScreen()),
          GoRoute(path: '/analytics', builder: (context, state) => const AnalyticsScreen()),
          GoRoute(path: '/departments', builder: (context, state) => const DepartmentsScreen()),
          GoRoute(path: '/production', builder: (context, state) => const ProductionScreen()),
          GoRoute(path: '/spaces', builder: (context, state) => const SpacesScreen()),
          GoRoute(path: '/team-development', builder: (context, state) => const TeamDevScreen()),
          GoRoute(path: '/account', builder: (context, state) => const AccountScreen()),
          GoRoute(path: '/crm', builder: (context, state) => const CrmScreen()),
          GoRoute(path: '/customer/:id', builder: (context, state) => CustomerScreen(key: ValueKey<String>(state.pathParameters['id']!), id: state.pathParameters['id']!)),
          GoRoute(path: '/document/:id', builder: (context, state) => DocumentScreen(key: ValueKey<String>(state.pathParameters['id']!), id: state.pathParameters['id']!)),
          GoRoute(path: '/product/:id', builder: (context, state) => SheetScreen(key: ValueKey<String>(state.pathParameters['id']!), id: state.pathParameters['id']!)),
          GoRoute(path: '/campaigns', builder: (context, state) => const CampaignsScreen()),
          GoRoute(path: '/campaign/:id', builder: (context, state) => CampaignScreen(key: ValueKey<String>(state.pathParameters['id']!), id: state.pathParameters['id']!)),
          GoRoute(path: '/notifications', builder: (context, state) => const NotificationsScreen()),
          GoRoute(path: '/projects', builder: (context, state) => const ProjectsScreen()),
          GoRoute(path: '/goals', builder: (context, state) => const GoalsScreen()),
          GoRoute(path: '/project/:id', builder: (context, state) => ProjectScreen(key: ValueKey<String>(state.pathParameters['id']!), id: state.pathParameters['id']!)),
          GoRoute(path: '/board/:id', builder: (context, state) => BoardScreen(key: ValueKey<String>(state.pathParameters['id']!), id: state.pathParameters['id']!)),
          GoRoute(path: '/task/:id', builder: (context, state) => TaskScreen(key: ValueKey<String>(state.pathParameters['id']!), id: state.pathParameters['id']!)),
          GoRoute(path: '/space/:id', builder: (context, state) => SpaceScreen(key: ValueKey<String>(state.pathParameters['id']!), id: state.pathParameters['id']!)),
          GoRoute(path: '/chat/:id', builder: (context, state) => ConversationScreen(key: ValueKey<String>(state.pathParameters['id']!), id: state.pathParameters['id']!, jumpTo: state.uri.queryParameters['m'])),
          // the call (F5): over everything, without the bar; `n` is the name the conversation showed, until the site's own title is known
          GoRoute(path: '/call/:id', builder: (context, state) => CallScreen(key: ValueKey<String>(state.pathParameters['id']!), id: state.pathParameters['id']!, name: state.uri.queryParameters['n'])),
        ],
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});
