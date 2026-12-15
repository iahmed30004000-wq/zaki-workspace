// «المزيد»'s pages: the home screen lists them, the top bar's search finds them.
import 'package:material_ui/material_ui.dart';

/// One page of «المزيد»: the key of its row, its icon, the key of its word, its address.
typedef MorePage = ({String key, IconData icon, String label, String path});

/// Every page «المزيد» lists, in its order (the site's menu). The addresses are routes of the app (`router.dart`).
const List<MorePage> morePages = <MorePage>[
  (key: 'home-notifications', icon: Icons.notifications_none_rounded, label: 'notif.title', path: '/notifications'),
  (key: 'home-files', icon: Icons.folder_open_rounded, label: 'nav.files', path: '/files'),
  (key: 'home-watch', icon: Icons.live_tv_rounded, label: 'watch.title', path: '/watch'),
  (key: 'home-requests', icon: Icons.inbox_rounded, label: 'workreq.title', path: '/requests'),
  (key: 'home-approvals', icon: Icons.fact_check_outlined, label: 'nav.approvals', path: '/approvals'),
  (key: 'home-tickets', icon: Icons.confirmation_number_outlined, label: 'nav.tickets', path: '/tickets'),
  (key: 'home-ideas', icon: Icons.lightbulb_outline_rounded, label: 'nav.ideas', path: '/ideas'),
  (key: 'home-calendar', icon: Icons.calendar_month_outlined, label: 'nav.calendar', path: '/calendar'),
  (key: 'home-checkins', icon: Icons.event_available_outlined, label: 'checkins.title', path: '/checkins'),
  (key: 'home-time', icon: Icons.timer_outlined, label: 'tt.today.title', path: '/time'),
  (key: 'home-spaces', icon: Icons.dashboard_outlined, label: 'spaces.overview.title', path: '/spaces'),
  (key: 'home-teamdev', icon: Icons.trending_up_rounded, label: 'teamdev.title', path: '/team-development'),
  (key: 'home-production', icon: Icons.checklist_rounded, label: 'prod.title', path: '/production'),
  (key: 'home-departments', icon: Icons.account_tree_outlined, label: 'dept.title', path: '/departments'),
  (key: 'home-analytics', icon: Icons.bar_chart_rounded, label: 'analytics.title', path: '/analytics'),
  (key: 'home-people', icon: Icons.groups_outlined, label: 'teams.title', path: '/people'),
  (key: 'home-guide', icon: Icons.menu_book_outlined, label: 'guide.title', path: '/guide'),
  (key: 'home-crm', icon: Icons.people_outline_rounded, label: 'nav.crm', path: '/crm'),
  (key: 'home-documents', icon: Icons.description_outlined, label: 'docs.title', path: '/documents'),
  (key: 'home-knowledge', icon: Icons.inventory_2_outlined, label: 'knowledge.title', path: '/knowledge'),
  (key: 'home-campaigns', icon: Icons.campaign_outlined, label: 'desk.myCampaigns', path: '/campaigns'),
  (key: 'home-projects', icon: Icons.folder_outlined, label: 'nav.projects', path: '/projects'),
  (key: 'home-goals', icon: Icons.flag_outlined, label: 'nav.goals', path: '/goals'),
];
