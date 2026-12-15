# زاكي — the Flutter app (`flutter_app/`)

The new Zaki Workspace phone app (decision of the owner, 2026-12-05). It replaces the Kotlin app in `android/` **in the end**: until the owner approves the
switch (phase F7) the Kotlin app keeps shipping and this one is a separate app, **«زاكي — تجريبي»** (`io.zakiai.workspace.next`), installed beside it.
The plan is `docs/restructure/M3-flutter-app.md` (agents) and `docs/app/FLUTTER-APP-PLAN.pdf` (owner).

## How to install it on a phone (for Ahmad)

The app is built on GitHub, never on a computer of ours, from the last merge to `main`. ⚠️ **مش مفحوص على جوال حقيقي** — nobody has run it on a real phone yet; the tests prove the logic and the screens, not the fingerprint, the camera, the keyboard feel or notifications. 🔧 Try it for a day beside the old app before anything is switched.

1. On GitHub open the repository `iahmed30004000-wq/zaki-workspace` → **Actions** → the workflow **Flutter** → the newest run whose branch is `main` and whose mark is green.
2. At the bottom of that run, under **Artifacts**, download **zaki-next-debug** (a zip; it is kept 30 days — if the run is older, press **Run workflow** on `main` to build a new one). You must be signed in to GitHub as a member of the repository.
3. Unzip it: inside is `app-next-debug.apk`. Send it to the phone (cable, Drive, or open the download page from the phone itself).
4. On the phone open the file; Android asks once to allow installing from this source — allow it for that app (the browser or the files app) only.
5. It installs as **«زاكي — تجريبي»** (`io.zakiai.workspace.next`) **beside** the old app, which is not touched. Sign in with the same account as the site.

⚠️ The file is signed with a debug key (the repository holds no release key), so Android may show «غير معروف المصدر» and the app updates only by installing a newer file over it. 🔧 A signed release comes with the switch (F7), by the owner's word.

## What F0 is (and what it is not)

In: the project and its two flavours · sign-in and the one-time onboarding (temporary password, transparency notice) against the site's own routes · the
site's themes and Arabic words, generated · right-to-left · the fingerprint lock · crash reports to `POST /api/client-errors` · CI.
Not in (⚠️ each is a later phase): any chat or work screen (F1+), calls (F5). (The live line, notifications and call ring that need Android code: built as F0b, see below.)
🔧 Each phase lands as its own PR and is useful alone; the Kotlin app stays live meanwhile.

⚠️ **مش مفحوص على جوال حقيقي**: the fingerprint lock and the encrypted cookie storage run on a phone's Keystore; the tests here prove the logic and the screens,
not the hardware. 🔧 Ahmad tries them on a real phone before F1 builds on them.

## What F1a is (the chat list and one conversation)

In: the chat list (the person's folders, search, pins, unread badges, muted and ticks) · one conversation (newest at the bottom, older pages as you scroll up, day
headings, unread divider, runs, reply quotes, system lines) · write, reply, edit, delete · **the outbox**: a message is kept on the phone, drawn at once as
«بانتظار الإرسال», and sent with its `clientId`, so a lost connection or a closed app loses nothing and a send whose answer was lost still arrives once · the kept copy
of the list and of each conversation (the app opens offline) · the foreground live line (`GET /api/chat/sync`, a cursor, every 3 s with a conversation open and
10 s otherwise) · read marks. Sizes follow `docs/telegram-parity/03` and `06` (Android) and are pinned by tests that measure the widgets.
Not in (⚠️ each is a later phase): attachments, voice, stickers (F1b) · reactions, the full long-press menu, forwarding, select, pins of messages, spaces and topics as forums,
groups, search inside a chat (F1c) · «عم يكتب» of other people and a live line while the app is in the pocket (they need the stream and Android code: F0b).
🔧 Everything above F1a uses routes the site already has; nothing changed on the server.

⚠️ **مش مفحوص على جوال حقيقي**: the tests prove the logic and the screens on a test device, not the keyboard, the scrolling feel or the Keystore on a real phone.
🔧 Ahmad tries a send with the network off, and the app after a force-stop, before F1b builds on it.

## What F1b is (attachments, voice, emoji)

In: photos and videos (from the gallery or the camera, a picture shrunk by the picker to 2560 px / quality 85) and any file, in a tray above the field (10 at most, each checked against
the site's limits at pick time) · **the upload lives in the outbox**: each file goes up once, a finished upload is remembered the moment the server answers, so a lost line or a closed app
costs only the file that was on its way, and the message is sent afterwards with the ids and its `clientId` (the same message never arrives twice) · pictures and videos are drawn as the site's
**mosaic** (`album_layout.dart` is a port of `layoutAlbum`; `test/fixtures/album_site.json` holds the site's own answers and `tests/flutter-album-fixture.test.ts` fails when they drift), decoded no
bigger than their cell, fetched once into a bounded cache folder (`media_cache.dart`, 300 MB, least recently used first) · a video opens in a full-screen player, a round video is a circle · **voice
messages**: hold the microphone, let go to send, slide toward the text to throw it away; the player has the wave, a jump by dragging it, 1× / 1.5× / 2×, and one voice at a time · a file opens in the phone's own apps ·
emoji, Zaki's stickers (the site's picture of them; a message is the code `:zaki_x:`), «صور متحركة» (mine, one tap sends) · one to three emoji alone are drawn large.
The plugin-bound parts (`image_picker`, `file_picker`, `record`, `audioplayers`, `open_filex`, `video_player`) sit behind the small interfaces of `chat/platform.dart`; everything around them is plain Dart and tested.
Not in (⚠️ each has its reason): **recording a round video** (it needs a camera preview, which only a phone can prove) · **a byte-level resume of ONE file** (the site has no chunked chat upload; an interrupted file is sent
again whole — see `docs/STATE.md`) · reactions, forward and the long-press menu of files (F1c).
🔧 Everything above uses routes the site already has; nothing changed on the server.

⚠️ **مش مفحوص على جوال حقيقي**: the gallery, the camera, the microphone and permission, the speaker, the video player and «open with» are plugin calls that an emulator in CI cannot judge.
🔧 Ahmad sends a photo, an album of three, a voice message, a file and a GIF on a real phone, once with the network switched off in the middle.

## Rules of the project

- **No Arabic sentence is written by hand.** Words come from the site's dictionary (`src/lib/i18n/ar*.json`) through `lib/src/i18n/strings.g.dart`; a screen that needs a
  new word adds its key to `src/lib/i18n/flutter.ts` and the sentence to a fragment `ar.<feature>.json`. `test/hygiene_test.dart` fails on a hand-written Arabic literal.
- **Colours come from the site's themes** (`lib/src/theme/palettes.g.dart`), never a hex value in a screen.
- **The two generated files are never edited by hand:** `npx tsx scripts/build-flutter-generated.mjs` writes them (`--check` fails on a stale one; `tests/flutter-generated.test.ts` is the gate).
- **The session is the site's own cookie**, kept encrypted on the phone; every write carries `Origin: <the site>` like the website's own pages (the site's guard wants it).
- **A crash report holds the error's class and its code frames only** — never the error's message (it can carry what the person typed).
- **No secret in this folder.** The signing key reaches the build as environment variables (`ZAKI_KEYSTORE_FILE`, `ZAKI_KEYSTORE_PASSWORD`, `ZAKI_KEY_ALIAS`, `ZAKI_KEY_PASSWORD`);
  without them only debug-signed builds of `next` are made, and a release of `prod` refuses to build.
- **No Telegram asset.** Sizes follow `docs/telegram-parity/` and are pinned by measuring widgets (from F1).
- **A feature is plain Dart over two calls** — `getJson` and `sendJson` of `WorkspaceApi` — so its data layer is tested with canned answers (`test/support/chat_fixtures.dart`) and never needs the network.

## Run and test

Flutter is pinned in `.github/workflows/flutter.yml` (`FLUTTER_VERSION`). Locally use the same version.

```bash
cd app
flutter pub get
flutter analyze --fatal-infos
flutter test
```

```bash
# the experimental build on an emulator, against a local copy of the site
flutter run --flavor next -t lib/main_next.dart --dart-define=BASE_URL=http://10.0.2.2:3000
```

Without `BASE_URL` the app talks to `https://workspace.zakiai.io`. A debug build may use `http://` for a local copy; a release build is https only.

## What F1c is

Menus, groups and finding things — all on routes the site already has (no new server route, no migration).

- **A message's menu:** the site's six quick reactions (`tests/flutter-quick-reactions.test.ts` pins them to `CHAT_REACTIONS`) and «+» for the whole emoji picker, reply, copy, edit, pin / unpin, forward, select, delete, and «احفظ بالصور المتحركة» on a GIF. A reaction chip is a button: the chip is drawn at once, the site is told, and a refusal puts the old chips back (`reactionsToggled`, pure).
- **Pins:** the pin mark on the bubble, the bar under the title (one pinned message at a time, a tap shows it and moves to the next, «i من n»), «إلغاء تثبيت الكل» asks first.
- **Jumping:** a reply's quote, the pin bar, a search hit and `?m=` all go to a message. The window is reopened around it when the phone does not hold it (`messages?around=`, the same `hasNewer` window F1a already knows), the message flashes, and «إلى الأحدث» comes back to the newest page.
- **Forward:** the site's forward sheet — my saved chat (made on first use through the dm door), recents first, search, up to ten places, hide the author's name, a comment; a place that refuses is counted («تحوّلت لـ 1 من 2»). The sheet needs the company's `chatMultiSelect` switch; with it off the site answers 404 and the sheet says so with a retry.
- **Selection:** «حدّد» turns the bar into a counter with forward, copy (oldest first, «name، time») and delete (only what is mine unless the person moderates; asks first and says how many); the system back button leaves it first.
- **The list's own menu:** pin, mark read / unread, mute (the site's five lengths, `tests/flutter-mute-presets.test.ts`), archive — drawn at once, put back when the site refuses (the pin limit is said in the site's words).
- **New chat / new group:** the people of the chat directory with a search; one tap opens a private chat, «مجموعة جديدة» takes a name (2+ letters) and one or more people.
- **A space** is a forum: its row opens its topics (`/space/:id`).
- **Search:** the phone filters its own rows at once and, from two letters, asks the site (chats, people, messages in ONE request, after a short wait so typing does not send a request per letter); a message hit opens the conversation at that message. Inside a conversation the search bar lists the hits and a tap shows the message.
- **Polls and checklists in a bubble:** vote (single / multiple / withdraw), tick items; what the person may do is the site's answer, drawn as it comes.

### Not in F1c (and why)

- Making a poll, a checklist, a topic or a group's settings from the phone, group members and pin order — F6 («باقي الأقسام»), each needs its own screen.
- In-conversation search filters («من:» and the date jump) — the plain word search is built.
- «مساعد» and «بوت فاذر» entries of the directory — F6.
- Nothing here was tried on a real phone: «مش مفحوص على جوال حقيقي».

## What F2 is (the day and the tasks)

«اليوم», «مهامي» and one task — all on routes the site already has (`/api/today`, `/api/my-work`, `/api/tasks/[id]/sheet` and the task's own write routes, `/api/reminders`): no new server route, no migration.

- **The bar at the bottom** (`shell/nav_shell.dart`): the chat, the day, my tasks, more. It wraps only those four; a conversation, a space or a task opens over it, full screen. The chat tab carries the number of chats with something unread (a muted or archived one is quiet).
- **«اليوم»:** the greeting and date the site wrote, the next task with its own «خلّصتها», the progress («x من y خلصت»), what is late, today and later (five, then «عرض الباقي»), then what waits for the person, who mentioned them (a tap opens the chat), the day's follow-ups, their reminders («تمّ» dismisses), pinned tasks, projects and the week. It opens at once from the phone's kept copy and says calmly when the network is down; a closed section (403) says so.
- **A tick** closes the task through the site's own route; the task leaves the list at once and comes back with the site's sentence when it is refused (`TodayAnswer.without`, `MyWorkAnswer.withDone`, pure).
- **«أضف مهمّة»:** the line puts the task where the site's quick add says (its project and board), for the person, due today / tomorrow (the instants the site wrote: no clock maths on the phone) or never; with several projects the person picks.
- **«مهامي»:** the site's six tabs with their counts; each tab is kept on the phone and read again when opened.
- **One task:** the site's sheet — status (the board's columns), priority, day (a calendar, clearable), «لمين» (several people; a person of a higher rank carries «طلب»: giving them the task is only asking, the site decides and the phone says so), description, steps, comments, «ذكّرني» (in an hour, six this evening, nine tomorrow, or a day). A request to the person is accepted or given back with a reason that cannot be empty. After every change the sheet is read again: the site is the truth. A person who may not edit sees the task and cannot change it.

### Not in F2 (and why)

- A task made with a project, a column and a description from one form, labels, milestones, time tracking, recurrence, custom fields, a reward and a link to another task — the site's cards with their own switches; F3 (projects and boards) takes the board side.
- The team numbers inside «الشركة» (`bySpace`) and the page of a waiting request other than a task (the line is shown, it does not open yet).
- An edit made offline is not kept for later: a tick or a change with no network says so and is not drawn (the chat's outbox is the only one in the app).
- Nothing here was tried on a real phone: «مش مفحوص على جوال حقيقي».

## What F3 is (projects, the board, goals)

«المشاريع» and «الأهداف» open from «المزيد». Everything goes through the site's own doors; there is no new server route and no migration.

- **Projects**: the space's projects (its quick-task inbox first), «مشروع جديد» where the site allows it, and the cached list while the network is down.
- **One project**: its status and progress, then three tabs — the boards (a tap opens one, «لوحة جديدة»), the timeline as a list of dated work (the work without a day apart), and the milestones (tick, add with an optional day).
- **The board**: the columns side by side, the cards in the board's order. A long press lifts a card and it drops into any column (on a card: before it; on the column: at the end), with the columns scrolling under it at the screen's edge. The move is drawn at once and sent through `POST /api/tasks/[id]/move`; a refusal puts the board back and shows the site's reason. Every card also has «انقل إلى» in its menu for a person who does not drag. A viewer sees the board and cannot move or add.
- **Goals**: the slider writes for a goal the person may edit; a goal computed from key results only shows its number.

### Not in F3 (and why)

- Editing a project's head, deleting a board or a column, reordering columns: the site's settings screens; the phone reads and moves work, it does not restructure.
- A drag on a real phone (long-press timing, edge scrolling) is «مش مفحوص على جوال حقيقي»; the tests prove the drop, the order sent and the rollback, not the feel.

## What F4 is (the library and the notification centre)

«مكتبة مساحة العمل» and «الإشعارات» open from «المزيد» (the bell shows its unread number there). Everything goes through the site's own doors; no new server route, no migration.

- **Library**: the space's files, newest first, a name filter, the cached list while the network is down. A tap opens a picture in the viewer and anything else after it is downloaded once (the copy on the phone is reused) and handed to the phone's own app. «رفع ملف» sends the picked files one after the other, each with its own progress line; a refused or lost one stays on its line with the site's reason until dismissed. The menu has the versions (each one opens) and the delete (asks first; the site decides who may).
- ⚠️ While Drive is not connected the server's disk takes the files. 🔧 The site's own warning and its fix sit together under the title.
- **Notification centre**: the bell as a list (unread bold with a dot); a tap marks it read and opens the task or chat it is about when the phone has that screen; «تحديد الكل كمقروء», mark one read, delete — drawn at once and put back when the site refuses.

### Not in F4 (and why)

- A resumable (chunked) upload: the site only has the one-shot multipart. A file cut at 90 % is sent again whole. Written in `docs/STATE.md` under «بيستنى أحمد» (the same need as the chat's).
- Preview of a PDF or text inside the app: the phone's own app opens it (the site's page renderer has no phone equivalent yet).
- Push notifications arriving while the app is closed: F0b (Android host), only provable on a real phone: «مش مفحوص على جوال حقيقي».

## What F6a is (approvals, tickets, ideas)

Three sections of the first slice of «the rest», each with its own native screens, from «المزيد». Through the site's own doors; no new route, no migration.

- **Approvals**: three lists (waiting for me / mine / all — the last is the owner's and a space manager's, the others are told it is closed), one request with its chain, files and — when it is the person's turn — «وافق», «اطلب تعديل», «ارفض» (the last two need a written reason); the requester cancels after confirming; «طلب موافقة» asks a chain of up to three approvers in the order tapped. ⚠️ An approval only records a decision: where an amount is shown the site's warning and its fix sit under it; an amount the person may not see (`amountHidden`) is simply not there.
- **Tickets**: «تذاكري» (raised or held), one ticket with its comments, a comment box, and the status menu offering only the steps the site allows (a refusal puts the status back). The customer's own number is never read.
- **Ideas**: the space's ideas, a state filter, a vote drawn at once (taken back when refused), a new idea, the menu for the next state, share with the company, open the task it became, delete.

### Not in F6a (and why)

- Creating a ticket (it happens in a department), forms and resubmitting a request that came back for changes, an amount or files on a new request, converting an idea to a task (needs a project and a board picked): the site's own screens for now.

## What F6b is (calendar, daily check-ins, customers)

Three more sections from «المزيد», through the site's own doors; no new route, no migration.

- **Calendar**: the month's open tasks as a grid (Sunday first, a count per day), the day's tasks below it (a tap opens the task), previous / next month, «مهامي فقط». The day of a task is cut in the **company's** time zone (the answer carries its IANA name; the pure-Dart `timezone` package knows the rules), exactly as the site's grid does, so the phone and the site never disagree on which day a task falls on; a zone name this phone does not know falls back to the phone's own.
- **Daily check-ins**: today's round of the person's space — the questions, one box per question, the open tasks to attach, send / edit until the round closes, «إجازة اليوم» and taking it back, who answered, and the teammates' answers (the site opens them only after the person has answered); the second tab is the past days. ⚠️ The owner and the space's manager read every answer. 🔧 The site's own warning and fix are on the screen, and nothing of the round (the answers, the roster) is written to the phone's local copy.
- **Customers**: the customers list and the opportunities list, one customer with its contact lines, notes and opportunities, a new / edited / deleted customer (asked first), a new opportunity with its stage, and a stage step drawn at once (put back when the site refuses). ⚠️ A customer is private data and an opportunity's value is price data. 🔧 Nothing of the CRM is written to the phone's local copy; a value is shown only when the site sent one (it sends none without the prices permission, and refuses a typed one with its own sentence); a partner gets the site's refusal and the closed note.

### Not in F6b (and why)

- Check-ins settings (questions, time, days, people) and the history filters (person, day, range): a manager's screen, on the site for now.
- Editing an opportunity's title, notes or close date, and its value after creation: the site's CRM page.
- Dragging a task to another day on the calendar: the task's own screen sets the date.

## What F6c is (documents)

«المستندات» from «المزيد», through the site's own doors; no new route, no migration. The space is the one the site keeps for the person (`currentSpaceId`); the list shows its documents (a «مشترك مع الشركاء» mark), a new one asks for its title, one document is a title box and a text box saved by the button. The version the person started from travels with every save: when somebody saved first the site answers 409, nothing is overwritten, and the screen offers «خلّي نسختي» (saved on top of the newest version), «خذ نسختهم» (asked first) and «انسخ نصي». Sharing with external partners shows the site's ⚠️ warning and 🔧 fix and asks first; delete asks first; leaving with unsaved text asks first. ⚠️ There is no live co-editing. 🔧 The site's own note is on the screen. Nothing of a document is written to the phone's local copy.

### Not in F6c (and why)

- The formatting toolbar and @mentions (the text is plain on the phone; the site's marks stay as typed), the version history and restore, the owner's deleted-documents list: the site's own screens for now.
- Knowledge sheets and campaigns: the next slice.

## What F6d is (product sheets, campaigns)

Two read-only sections from «المزيد», through the site's own doors; no new route, no migration.

- **Product sheets** («المنتجات»): the list with a search by name, the stock, and the price **only when the orders system sent one** («بلا سعر» otherwise); one sheet with its line, sections (text or steps), customers' questions, the team's note, and a copy button beside a text. ⚠️ A price older than half an hour is marked, with the site's own fix («اطلبي من المالك يضغط حدّثي هلّق»); a product gone from the orders system is marked too. 🔧 The copy buttons never carry the price. Staff only: a partner gets the site's refusal and the closed note. Nothing of a sheet is written to the phone's local copy.
- **My campaigns** («حملاتي»): the campaigns the person owns with status, department, dates, item count; one campaign with its description and dated items (done or not, a tap opens the task an item became).

### Not in F6d (and why)

- Editing, approving or asking the supervisor on a sheet; pictures of a sheet; creating or editing a campaign and its items, and its status steps: the site's own screens for now.

## What F6e is (the strong filter)

One filter for every list — chats, tasks, tickets, projects, files and customers — `lib/src/filters/`:

- `list_filter.dart`: `ListFilter` (search text, states, people, spaces, a date), `FilterSpec<T>` (how a list answers the questions), and one pure `applyFilter` with Arabic folding (alef/ya/ha forms, diacritics). Choices of one kind are «any of», and every kind that is set must hold. A date is a fixed range or a preset («اليوم / آخر 7 أيام / آخر 30 يوم») kept as its NAME, so a filter saved yesterday still means the last 7 days of today.
- `filter_state.dart`: the filter of each list is kept between openings in the phone's kept copies (`filter:<list>`).
- `filter_bar.dart`: the search box, the «فلتر» button with the number of choices on it, the sheet, and — while a choice hides things — the line «⚠️ … 🔧 …» with «امسح الفلتر». A list that the filter empties says so and clears.
- `list_specs.dart`: one place where each list says what its state, person, space and date are.

⚠️ What a person types may be a name from a private chat or a customer. 🔧 For chats and customers only the CHOICES are kept; the text is never written to the phone (`keepsQuery`, proven by a test).

### Not in F6e (and why)

The chat list keeps its own search box in the bar (it also asks the site); the filter adds the button and the choices next to its tabs. Customers have no state, person, space or date of their own, so their filter is the search. The weekly/monthly «last N days» filter uses the phone's calendar day.

## What F6f is (time)

«وقتي اليوم» — `lib/src/time/`: the timer that is running with a live clock (drawn from the site's `startedAt` and `serverNow`, moved on only by the seconds that passed on the phone, never from the phone's date), today's total, «وقّف», and the report of the week (the site's default) or of the company's month (first and last day in the company's zone, `monthRange`) with the day and project totals and the entries; an entry is deleted only after a question. On a task: «ابدأ» / «وقّف», the task's total, and a line when a timer runs on another task (the site closes it and the phone says so). The hours are the site's reading (`formatHm`, half up from whole seconds).

⚠️ A timer that is forgotten is closed by the site after 12 hours and the entry is marked. 🔧 The marked entry shows with the site's own sentence and its owner can delete it. Time is a person's own record: it is read live and never kept on the phone.

### Not in F6f (and why)

Typing a manual time and editing an entry, the report filters by person/project/space, and the CSV download are not built yet (the first two need forms; the CSV needs a save-to-phone step).

## What F6g is (my account)

«حسابي» — `lib/src/account/`, opened from the name at the top of «المزيد»: who the person is, the password (the new one is checked here with the site's own rule, the site checks the old one), the devices signed in with «اطلع من هالجهاز» on each (ending THIS device asks first and signs the phone out), and «اطلع من كل الأجهزة». The sentences are the site's own (`settingsMe.v.*`, `profile.*`).

⚠️ «اطلع من كل الأجهزة» ends this phone too and disconnects every paired phone and browser. 🔧 The site's warning and its fix are shown before the button, and the person is asked first. The devices list is read live and never kept on the phone.

### Not in F6g (and why)

Changing the sign-in name, the picture, the theme, the digits style and the notification choices are not built (the theme and digits need the phone's own look to follow the account, which is its own piece of work).

## What F6h is (the people)

«الناس» — `lib/src/people/`: the staff directory the site shows to whoever holds the directory switch (`GET /api/people`): name, title, rank, e-mail, with the strong filter (search and rank), read only; a tap opens the private chat when the site allows it. Without the switch the site refuses and the phone shows its «not here» note: no name is ever drawn.

⚠️ Colleagues' names, titles and e-mails are private to the company. 🔧 They are read live, never kept on the phone, and the search text is never written to it.

### Not in F6h (and why)

Managing accounts (create, suspend, reset a password) stays on the site's People screen: it needs the rank rules and is the owner's to hand out.

## What F6i is (the guide)

«الدليل» — `lib/src/guide/`: the site's short Arabic articles (`GET /api/guide`, `GET /api/guide/[slug]`, made for the phone) with the strong filter's search (title, summary, text, keywords), and an article page that draws headings, paragraphs, numbered steps, lists, tips and warnings (⚠️ with its 🔧), the article's own button, and the neighbouring articles. The words are the site's own; an article above the person's level is «not found» exactly as on the site.

### Not in F6i (and why)

The first-steps checklist and the guided tours of the site are tied to the browser's pages and are not built.

## What F6j is

Beauty and smoothness, no new screen. Every list now says what it is doing in the same three ways:

- **Loading** is a small spinner with the site's own word (`LoadingNote`), never a bare line of text; a first answer that never comes leaves the back button working.
- **Failure** is `FailedNote`: an icon (a cloud when the phone is offline), the reason, and a retry that reads again.
- **Empty** keeps its own note, and a filter that hides everything says so with a clear button (`FilterNoResult`).

`test/polish_test.dart` proves it for tickets, customers, ideas, approvals and projects: a server that never answers shows `loading-note` and the back key still leaves, and a lost connection shows `work-retry` that recovers once the site answers.

## What F6k is

Three more places of the site, all through doors the site already has (no new route, no migration):

- **«إخفاء آخر ظهوري»** on «حسابي» (`/api/me/last-seen`): the switch, with ⚠️ «لو خبّيت آخر ظهورك ما رح تشوف آخر ظهور حدا» and its fix 🔧 drawn together. Nothing is drawn when the company switched the feature off or the person is an external partner.
- **«كل المساحات»** (`/spaces`, `GET /api/spaces/overview`): one row per space with open, overdue, waiting messages and people; «إنت هون» on the current one; a tap opens the space's topics. Owner and admins only (the site answers 404 to anybody else and the screen says so). Arranging, archiving and deleting stay on the site.
- **«الأداء والتطوير»** (`/team-development`, `GET /api/team-development/people`): the people the viewer reads with score, band and light for the current period. Read only; a light the system suggested is marked «اقتراح النظام». ⚠️ Scores are about people, so they are read live and never kept on the phone.

## What F6l is

The strong filter (F6e) on the lists that did not have it yet: approvals, ideas (next to their status chips), documents, product sheets (by category, next to the site search), campaigns, goals and notifications. Same sheet, same «⚠️ الفلتر شغّال / 🔧 امسح الفلتر» line, same «no result» note. ⚠️ What is typed on approvals, documents and notifications is never kept on the phone (they can name people and deals); 🔧 only the choices are kept, the text is empty at the next opening.

## What F6n is

«الروتين اليومي» (`/production`, `GET /api/production`, `POST /api/production/checklist`): the company's today (the site names the day in the company's zone; the phone only steps it by the calendar) with each recurring job, who it is for, a tick that the site checks again, the day before and after, and the done ratio. The old log of a routine that became a recurring task is shown and cannot be ticked. Managing the routines (create, edit, delete, turn into a task) stays on the site. A person without the section, or an external partner, gets the site's «not here» note.

## What F6o is

«الأقسام» (`/departments`, `GET /api/departments`): each department with its people and the site's numbers (people, projects, open and late tasks, open tickets, counted only over the spaces the viewer may open); a tap lists its people with the lead marked; the strong filter on top. Read only: creating, renaming and deleting a department stay on the site. ⚠️ It is the staff directory: read live, never kept on the phone, and what is typed in its search is never kept either; 🔧 a person without the directory switch, or an external partner, gets the site's «not here» note.

## What F6p is

«التقارير» (`/analytics`, `GET /api/analytics`): the numbers the site's report draws, as the site counted them for what the person may see: tasks (all, open, done and the rate, late, made and finished in 30 days, due in 7), open tasks by priority, each person's open work, ideas by status, spaces and projects. Read only. ⚠️ The workload names the staff, so it is read live and never kept on the phone; 🔧 an external partner and a person without the reports box get the site's «not here» note.

## What F6q is

«الطلبات» (`/requests`, `GET /api/work/requests?tab=waiting|mine`): the inbox of what waits for the person's decision («بانتظاري») and what they asked that still waits («طلباتي»): approvals, task assignments, tickets, product sheets and cards, each section with the site's own count. Read only: a tap opens the row's own screen (approval, task, ticket, product sheet), where the site decides who may act; a card has no phone screen yet and stays a plain line. ⚠️ The site's door is behind the `workRequests` switch and refuses external partners; 🔧 both get the site's «not here» note, and the list is read live, never kept on the phone.

## What F6r is

«نتفرّج سوا» (`/watch`, `GET /api/watch/home`): the sessions of the person's current space, the live ones first, found by title or by who started them; a tap goes to the session's talk (an ordinary chat). Read only. ⚠️ The video player and the shared remote are not on the phone yet (they need a player plugin and a real phone to prove). 🔧 The screen says so in a note, and the video is opened from the site; starting and ending a session stay there too. An external partner, a switched-off feature and a person without the box get the site's «not here» note.

## What F6s is

«المظهر» inside «حسابي»: the eight themes of the site (name, mood, its two main colours), the current one marked; a tap saves it with `POST /api/me/theme` (the existing door, so it follows the person to every device) and the app changes at once. A refusal keeps the theme as it was and says why. Nothing new on the server.

## Layout

```
lib/main*.dart            entry points (default = prod, main_next.dart = «تجريبي»)
lib/src/bootstrap.dart    builds the real pieces, installs the crash catcher
lib/src/config/           flavour and the one address
lib/src/net/              the site's API (Dio + encrypted cookie jar), failures as Arabic sentences
lib/src/auth/             session (Riverpod), sign-in, onboarding
lib/src/lock/             the fingerprint lock
lib/src/crash/            crash store and reporter
lib/src/theme/            palettes.g.dart (generated) + the Material theme
lib/src/i18n/             strings.g.dart (generated) + tr()
lib/src/shell/            router (go_router, decided by the session) and splash
lib/src/store/            the phone's kept copies (JSON files, written whole or not at all)
lib/src/chat/             the chat: models (the server's object kept whole), merge (pure), repository, outbox, state (Riverpod), the live line
lib/src/chat/ui/          the list, the row, the conversation, the bubble, the composer, the avatar
lib/src/work/             «اليوم», «مهامي» and one task: models (the server's object kept whole), repository, state (Riverpod), the day in words (pure)
lib/src/work/ui/          the day, my tasks, the task and its pickers
lib/src/projects/         projects, one project, one board (pure `BoardLogic`), goals: models, repository, state
lib/src/projects/ui/      the screens of the above
lib/src/approvals/        approvals: models, repository, state, screens (chain, decision)
lib/src/tickets/          tickets: list, one ticket, comments, status steps
lib/src/ideas/            ideas: list, vote, add, state steps, share
lib/src/calendar/         the month grid (pure `CalendarLogic`), its state and screen
lib/src/checkins/         daily check-ins: today's round, the answer form, the history
lib/src/crm/              customers and opportunities: models, repository, state, screens
lib/src/documents/        documents: models, repository, state, list and editor with the 409 offer
lib/src/knowledge/        product sheets (read only): models, repository, state, list and sheet
lib/src/campaigns/        «حملاتي»: models, repository, state, list and one campaign
lib/src/files/            the library: models, repository, state (uploads with their own lines)
lib/src/notifications/    the bell: models, repository, state (read marks and deletes drawn at once)
lib/src/i18n/dates.dart   the clock and the dates, said as the site says them (names generated from src/lib/calendar-names.ts)
test/                     unit and widget tests (no phone, no network)
```

## Windows (the desktop app, the phone's own code)

The owner's order of 2026-12-15: a Windows app that is the phone app, screen for screen — the same screens, look and navigation, from the same Flutter code
(`flutter_app/windows/` is only the runner). It is built on GitHub (`flutter.yml`, job `windows`: `flutter build windows --release -t lib/main_next.dart`)
and kept as the zip `zaki-next-windows` of the run for 30 days; nothing is published and no installer is signed yet.

- The window opens the shape of a phone (430 × 900) and the title is «زاكي — تجريبي»; it can be widened, the screens are the phone's.
- ⚠️ Not tried on a real Windows computer (the build is proven on GitHub, the look and the keyboard/mouse feel are not). 🔧 «مش مفحوص على جهاز حقيقي» is said in every PR until Ahmad opens the zip.
- ⚠️ The Android-only parts (the live line, the call ring, the home-screen host) have no Windows twin yet: each answers «not available» and the screen hides it.

## What F0b is (notifications and the call ring while the app is closed)

In: after sign-in the phone is paired once to the person (`POST /api/me/app-devices`; the key stays only in the Android side) and a foreground service
(`android/.../LineService.kt`) keeps the site's `/api/device/stream` open, showing notifications and the ring of a call even when the app is closed; it comes back
after a reboot or an update; a tap opens that page in the app; sign-out takes the phone off the person's devices and stops it. The service stays quiet while the app is
on screen (the app has its own ring and live line). Another person's pairing is never inherited. The words come from the generated dictionary.
Not in (⚠️): the full-screen call screen over a locked phone, and «رفض» telling the site (the decline door needs the session only the app holds): «رفض» silences the ring on this phone.

⚠️ **مش مفحوص على جوال حقيقي**: the foreground service, the boot restart, the notification permission, the ring and the tap-to-open cannot be proven on a test device.
🔧 Ahmad tries it beside the old app (both would notify until F7).

## Windows (the desktop app, the phone's own code)

The owner's order of 2026-12-15: a Windows app that is the phone app, screen for screen — the same screens, look and navigation, from the same Flutter code
(`flutter_app/windows/` is only the runner). It is built on GitHub (`flutter.yml`, job `windows`: `flutter build windows --release -t lib/main_next.dart`)
and kept as the zip `zaki-next-windows` of the run for 30 days; nothing is published and no installer is signed yet.

- The window opens the shape of a phone (430 × 900) and the title is «زاكي — تجريبي»; widened, the screens keep a phone's width (520) in the middle on the theme's ground (`DesktopFrame`), so every screen is the phone's, never stretched. Lists drag with the mouse too (`ZakiScrollBehavior`). The attach sheet has no camera rows (`cameraOfferedProvider`).
- ⚠️ Not tried on a real Windows computer (the build is proven on GitHub, the look and the keyboard/mouse feel are not). 🔧 «مش مفحوص على جهاز حقيقي» is said in every PR until Ahmad opens the zip.
- ⚠️ The Android-only parts (the live line, the call ring, the home-screen host) have no Windows twin yet: each answers «not available» and the screen hides it.
