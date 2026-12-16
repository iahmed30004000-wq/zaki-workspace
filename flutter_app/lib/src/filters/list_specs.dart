import '../approvals/approvals_models.dart' show ApprovalItem;
import '../departments/departments_state.dart' show Department;
import '../campaigns/campaigns_models.dart' show CampaignRow, campaignStatusWord;
import '../chat/chat_models.dart';
import '../chat/json.dart';
import '../crm/crm_models.dart';
import '../documents/documents_models.dart' show DocListItem;
import '../files/files_models.dart';
import '../guide/guide_models.dart';
import '../i18n/i18n.dart';
import '../ideas/ideas_models.dart' show Idea;
import '../knowledge/knowledge_models.dart' show SheetRow;
import '../notifications/notifications_models.dart' show NotificationItem;
import '../people/people_models.dart';
import '../projects/projects_models.dart';
import '../tickets/tickets_models.dart';
import '../work/work_models.dart';
import '../watch/watch_state.dart' show WatchSession;
import 'list_filter.dart';

/// How each list answers the filter's questions. One place, so «search + state + person + date + space» means the same on every screen.

DateTime? _day(String? s) => s == null ? null : DateTime.tryParse(s);

List<FilterOption> _priorities() => <FilterOption>[for (final p in const <String>['URGENT', 'HIGH', 'NORMAL', 'LOW']) FilterOption('prio:$p', tr('priority.$p'))];

final FilterSpec<WorkRow> tasksSpec = FilterSpec<WorkRow>(
  key: 'tasks',
  text: (r) => <String>[r.task.title, r.task.key, r.task.projectName, r.task.columnName, ...r.task.assigneeNames].join(' '),
  stateOptions: <FilterOption>[FilterOption('open', tr('milestones.open')), FilterOption('done', tr('milestones.done')), ..._priorities()],
  states: (r) => <String>{r.task.done ? 'done' : 'open', 'prio:${r.task.priority}'},
  people: (r) {
    final ids = listOfStrings(r.task.json, 'assigneeIds');
    final names = r.task.assigneeNames;
    return <FilterOption>[for (var i = 0; i < ids.length; i++) FilterOption(ids[i], i < names.length ? names[i] : ids[i])];
  },
  space: (r) {
    final id = strOf(r.task.json, 'workspaceId');
    return id == null ? null : FilterOption(id, strOr(r.task.json, 'spaceName', id));
  },
  date: (r) => _day(r.task.dueDate) ?? _day(strOf(r.task.json, 'createdAt')),
);

final FilterSpec<ProjectRow> projectsSpec = FilterSpec<ProjectRow>(
  key: 'projects',
  text: (p) => p.name,
  stateOptions: <FilterOption>[for (final s in const <String>['PLANNING', 'ACTIVE', 'AT_RISK', 'ON_HOLD', 'COMPLETED', 'ARCHIVED']) FilterOption(s, tr('enum.ProjectStatus.$s'))],
  states: (p) => <String>{p.status},
  date: (p) => _day(p.targetDate),
);

final FilterSpec<FileRow> filesSpec = FilterSpec<FileRow>(
  key: 'files',
  text: (f) => '${f.name} ${f.uploader}',
  stateOptions: <FilterOption>[FilterOption('image', tr('appshell.filter.k_image')), FilterOption('video', tr('appshell.filter.k_video')), FilterOption('audio', tr('appshell.filter.k_audio')), FilterOption('other', tr('appshell.filter.k_other'))],
  states: (f) => <String>{f.isImage ? 'image' : f.isVideo ? 'video' : f.isAudio ? 'audio' : 'other'},
  people: (f) => f.uploaderId.isEmpty ? const <FilterOption>[] : <FilterOption>[FilterOption(f.uploaderId, f.uploader)],
  date: (f) => f.createdAt,
);

final FilterSpec<TicketRow> ticketsSpec = FilterSpec<TicketRow>(
  key: 'tickets',
  text: (t) => '#${t.number} ${t.title} ${t.department ?? ''} ${t.assignee ?? ''}',
  stateOptions: <FilterOption>[for (final s in const <String>['open', 'in_progress', 'resolved', 'closed']) FilterOption(s.toUpperCase(), tr('ticket.status_$s')), ..._priorities()],
  states: (t) => <String>{t.status, 'prio:${t.priority}'},
  people: (t) => t.assignee == null ? const <FilterOption>[] : <FilterOption>[FilterOption(t.assignee!, t.assignee!)],
  space: (t) => t.department == null ? null : FilterOption(t.department!, t.department!),
  spaceLabelKey: 'desk.department',
  date: (t) => t.createdAt,
);

/// ⚠️ A customer is private data: the search text and the people of this list never reach the phone's kept copies (see `keepsQuery`).
final FilterSpec<Customer> customersSpec = FilterSpec<Customer>(
  key: 'crm-customers',
  text: (c) => '${c.name} ${c.company ?? ''} ${c.phone ?? ''} ${c.email ?? ''}',
);

final FilterSpec<Opportunity> opportunitiesSpec = FilterSpec<Opportunity>(
  key: 'crm-opps',
  text: (o) => '${o.title} ${o.customerName}',
  stateOptions: <FilterOption>[for (final s in const <String>['LEAD', 'QUALIFIED', 'PROPOSAL', 'NEGOTIATION', 'WON', 'LOST']) FilterOption(s, tr('crm.stage_${s.toLowerCase()}'))],
  states: (o) => <String>{o.stage},
);

final FilterSpec<ChatRow> chatsSpec = FilterSpec<ChatRow>(
  key: 'chats',
  text: (r) => '${r.title} ${r.lastMessage?.authorName ?? ''}',
  stateOptions: <FilterOption>[
    FilterOption('unread', tr('chatui.folder.unread')),
    FilterOption('mentions', tr('chatui.folder.mentions')),
    FilterOption('dm', tr('chatui.folder.dm')),
    FilterOption('spaces', tr('chatui.folder.spaces')),
    FilterOption('topics', tr('chatui.folder.topics')),
  ],
  states: (r) => <String>{if (r.hasUnread) 'unread', if (r.mentionsUnread > 0) 'mentions', if (r.isPrivate) 'dm' else 'spaces', if (r.kind == 'TOPIC') 'topics'},
  people: (r) => r.lastMessage == null || r.lastMessage!.authorName.isEmpty ? const <FilterOption>[] : <FilterOption>[FilterOption(r.lastMessage!.authorName, r.lastMessage!.authorName)],
  space: (r) => r.space == null ? null : FilterOption(r.space!.id, r.space!.name),
  date: (r) => _day(r.lastMessage?.at),
);

final FilterSpec<Person> peopleSpec = FilterSpec<Person>(
  key: 'people',
  text: (p) => '${p.name} ${p.jobTitle ?? ''}',
  stateOptions: <FilterOption>[for (final r in const <String>['owner', 'admin', 'lead', 'member', 'guest']) FilterOption(r, tr('role.$r'))],
  states: (p) => <String>{if (p.role != null) p.role!.toLowerCase()},
  stateLabelKey: 'appshell.filter.rank',
);

final FilterSpec<GuideEntry> guideSpec = FilterSpec<GuideEntry>(
  key: 'guide',
  text: (e) => '${e.title} ${e.summary} ${e.keywords.join(' ')} ${e.text}',
);

final FilterSpec<ApprovalItem> approvalsSpec = FilterSpec<ApprovalItem>(
  key: 'approvals',
  text: (a) => '${a.title} ${a.requester} ${a.waitingOn ?? ''}',
  stateOptions: <FilterOption>[for (final s in const <String>['PENDING', 'APPROVED', 'REJECTED', 'CHANGES_REQUESTED', 'CANCELLED']) FilterOption(s, tr('approvals.status.$s'))],
  states: (a) => <String>{a.status},
  people: (a) => a.requester.isEmpty ? const <FilterOption>[] : <FilterOption>[FilterOption(a.requester, a.requester)],
  space: (a) => a.workspaceId.isEmpty ? null : FilterOption(a.workspaceId, a.workspaceName.isEmpty ? a.workspaceId : a.workspaceName),
  date: (a) => a.createdAt,
);

final FilterSpec<Idea> ideasSpec = FilterSpec<Idea>(
  key: 'ideas',
  text: (i) => '${i.title} ${i.description ?? ''} ${i.creatorName}',
  people: (i) => i.creatorName.isEmpty ? const <FilterOption>[] : <FilterOption>[FilterOption(i.creatorName, i.creatorName)],
  space: (i) => i.spaceName == null ? null : FilterOption(i.spaceName!, i.spaceName!),
  date: (i) => i.createdAt,
);

/// ⚠️ A document's title can name a person or a deal: its search text is never kept on the phone (see `keepsQuery`).
final FilterSpec<DocListItem> documentsSpec = FilterSpec<DocListItem>(
  key: 'documents',
  text: (d) => '${d.title} ${d.excerpt} ${d.authorName ?? ''}',
  people: (d) => d.authorName == null ? const <FilterOption>[] : <FilterOption>[FilterOption(d.authorName!, d.authorName!)],
  date: (d) => d.updatedAt,
);

final FilterSpec<SheetRow> sheetsSpec = FilterSpec<SheetRow>(
  key: 'sheets',
  text: (r) => '${r.name} ${r.tagline} ${r.category ?? ''}',
  // the site's chips «نفد» and «تيست» («ناقص معلومات» is the editors' own, and shows in the row for them)
  stateOptions: <FilterOption>[FilterOption('out', tr('knowledge.filter.out')), FilterOption('test', tr('knowledge.filter.test'))],
  states: (r) => <String>{if (r.outOfStock) 'out', if (r.isTest) 'test'},
  space: (r) => r.category == null || r.category!.isEmpty ? null : FilterOption(r.category!, r.category!),
  spaceLabelKey: 'appshell.filter.category',
);

final FilterSpec<CampaignRow> campaignsSpec = FilterSpec<CampaignRow>(
  key: 'campaigns',
  text: (r) => '${r.title} ${r.departmentName}',
  stateOptions: <FilterOption>[for (final s in const <String>['DRAFT', 'SCHEDULED', 'RUNNING', 'DONE', 'CANCELLED']) FilterOption(s, tr(campaignStatusWord(s)))],
  states: (r) => <String>{r.status},
  space: (r) => r.departmentName.isEmpty ? null : FilterOption(r.departmentName, r.departmentName),
  spaceLabelKey: 'desk.department',
  date: (r) => r.start,
);

final FilterSpec<NotificationItem> notificationsSpec = FilterSpec<NotificationItem>(
  key: 'notifications',
  text: (n) => '${n.title} ${n.body ?? ''}',
  stateOptions: <FilterOption>[FilterOption('unread', tr('appshell.filter.unread')), FilterOption('read', tr('appshell.filter.read'))],
  states: (n) => <String>{n.unread ? 'unread' : 'read'},
  date: (n) => n.createdAt,
);

final FilterSpec<Goal> goalsSpec = FilterSpec<Goal>(
  key: 'goals',
  text: (g) => '${g.title} ${g.ownerName ?? ''}',
  stateOptions: <FilterOption>[FilterOption('WEEKLY', tr('goal.weekly')), FilterOption('MONTHLY', tr('goal.monthly')), FilterOption('QUARTERLY', tr('okr.quarterly'))],
  states: (g) => <String>{g.period},
  people: (g) => g.ownerName == null ? const <FilterOption>[] : <FilterOption>[FilterOption(g.ownerName!, g.ownerName!)],
);

/// ⚠️ A department lists people, so what is typed here is never kept on the phone (see `keepsQuery`).
final FilterSpec<Department> departmentsSpec = FilterSpec<Department>(
  key: 'departments',
  text: (d) => '${d.name} ${d.members.map((m) => m.name).join(' ')}',
);

/// «نتفرّج سوا»: a session is found by its title or by who started it; no state, a session is live or it is over.
final FilterSpec<WatchSession> watchSpec = FilterSpec<WatchSession>(
  key: 'watch',
  text: (s) => '${s.title} ${s.hostName}',
);
