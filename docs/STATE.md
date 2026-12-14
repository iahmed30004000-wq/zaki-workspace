# State of the build — what waits for Ahmad

> Written by the build sessions. A phase that needs a new server route or a migration does not stop the build: the part that needs it is written here, the rest is built.
> (AGENTS.md: «a phase that needs a new server route or a migration stops for the owner's word».)

## وقفنا هون — Workspace session (2026-12-14, 14:10 Amman) — STOPPED on the coordinator's word

The weekly usage goes first to the order system, the ERP and the media buyer, so this session stopped: **no new step until the coordinator says continue.**

**Open pull requests (both mine, both only the Flutter app, no server door, no migration, no data):**

- #498 — step 7i, the toast on the conversation page: **merged**.
- https://github.com/iahmed30004000-wq/zaki-workspace/pull/499 — step 7j, the bottom sheets as the site draws them (theme only). It was already built when the stop came; **left a draft**: its independent review is in: no blocker; its doc fixes are made; its tests now also assert `clipBehavior`, the elevations and the drawn grip colour; **ready once CI is green** (main merged in).

**The install file.** The run of «Flutter» on `main` at `ce9b1256` (after the Gradle cache merged) failed once on the library site, as ⚠️ 🔧 predicted; its failed job was re-run once and is **green**: https://github.com/iahmed30004000-wq/zaki-workspace/actions/runs/49266111403 — `zaki-next-debug` there is the newest install file (7h plus the cache). After #498 and #499 merge, point this file at the newest green run of «Flutter» on `main`. The older green one: run `49261377480`.

**The next steps, in this order** (each a small draft pull request from an up-to-date `main`; one independent look per step):

1. After #498 / #499 merge: the install file's link here, from the newest green «Flutter» run on `main`.
2. The sheets' two limits (noticed in 7j): the site's 85% height cap, and the side panel on a wide screen. A small wrapper where sheets are opened.
3. The small ones noticed in `docs/flutter/REVIEW.md` (the ⚠️ lists under 7f, 7h, 7i, 7j), each its own step: the forward sheet's «chatfwd.max» drawn under the sheet; a toast with no room above the composer when the phone lies down with the keyboard up; the composer's picker toast after an `await` with no `mounted` check.
4. The rest of the glass screens, one per pull request; the site's phone-width pictures beside the app's in `REVIEW.md` (needs a network that reaches `workspace.zakiai.io`).

**بيستنى أحمد** (not built, each needs a new server door and his word): notifications while the app is closed · calls · the resumable upload · the round video · the rank on «المزيد» · F7, the switch and the signed release. ⚠️ مش مفحوص على جوال حقيقي: the newest install file on his phone.

## تحديث (2026-12-14, المنسّقة بعد التسليم)

Merged: #496 (the build keeps Gradle's downloads — next step 3 is done) and #497 (the hand-over). Step 7i (next step 2) is built on its own
branch: the conversation's toast above the composer and «للأحدث», in the pull request that carries this paragraph; the section «step 7i» of
`docs/flutter/REVIEW.md` says what changed. The next step is 4: the bottom sheets in glass (7j), then the small noticed ones.

## وين وقفنا — the hand-over (2026-12-14, 13:20 Amman)

Ahmad's word at 13:15 Amman: the build stops after the step in hand and moves to another account, which continues from this file. Nothing
below was started after that word.

**Where it stopped.** `main` at `42411f60`: the glass steps 2 to 7h of the Flutter app are merged (`docs/flutter/REVIEW.md`, «Order of the
fixes»), and the newest install file is the one in the next section. Open when this was written:

- https://github.com/iahmed30004000-wq/zaki-workspace/pull/496 — the APK job keeps Gradle's downloads (next step 3). Finished: its test fails
  before the change and passes after; it is marked ready once its checks are green, and waits to be merged.
- This file's own pull request (the hand-over).
- Nothing else of the build is open: the conversation's step (next step 2) was not started in code (no branch). Its plan is below.

**The next steps, in this order** — one small draft pull request each, from an up-to-date `main`, marked ready when CI is green; one
independent look per step unless it touches sign-in, permissions or data:

1. **The install file's link in this file** — done in the hand-over: the next section points at the green run of `main` at `42411f60`.
   After every merge that changes the app, point it at the newest green run of «Flutter» on `main` (its «Artifacts», `zaki-next-debug`).
2. **The conversation page like the four places (step 7i):** one toast at a time, never over the composer, nor over «للأحدث».
   - The words: `flutter_app/lib/src/chat/ui/conversation_screen.dart` (`_toast`, 22 callers), `composer.dart` (`_toast`) and
     `forward_sheet.dart` (the «chatfwd.max» toast) call `showSnackBar` directly, so a second word waits up to four seconds behind the first
     and may follow the person back to the list. 🔧 Through `toast()` / `toastTo()` of `work/ui/work_widgets.dart`, as the places since 7h.
   - The place: Material floats a toast at the bottom of the page's BODY (`_ScaffoldLayout`: `contentBottom`, or above the page's round
     button when it has one), and the composer stands in the body (the `Column` of `ConversationScreen.build`, `_bottom(header)`).
     🔧 The composer (or the `WriteBar`) becomes the page's `bottomNavigationBar`, padded by the keyboard (`MediaQuery.viewInsetsOf`, which
     that slot keeps), so the body ends above it and the toast floats above it. The wallpaper moves behind the whole `Scaffold` (its
     background transparent), so the composer still floats on it: a second wallpaper would show a seam, `WallpaperPainter` tiles from its
     own top.
   - «للأحدث» (`to-newest`, `PositionedDirectional(end: 12, bottom: 12)` in the body) would be covered too. 🔧 It becomes the page's
     `floatingActionButton` under a key that never changes, holding the button or a `SizedBox.shrink()` — so Material neither animates nor
     turns it, and floats the toast above it only while it shows — at a `FloatingActionButtonLocation` of its own that keeps it 12 from
     the end and 12 above the composer.
   - The tests: a new `test/conversation_toast_test.dart` built like `test/toast_room_test.dart` — the toast above the composer, with and
     without the keyboard; above «للأحدث» while it shows; a newer word in place of the one on screen; «للأحدث» and the composer where they
     stood. Each fails on `main` first. Every conversation picture of `test/golden/screens_test.dart` must stay the same, pixel for pixel;
     the before and after pictures (`docs/flutter/review/{before,after}/conversation_toast.png`) from a new test in
     `test/golden/floating_screens_test.dart`.
   - ⚠️ The forward sheet's «chatfwd.max» is drawn by the page UNDER the sheet, which covers 78 % of the screen: nobody sees it (the same on
     `main`). 🔧 Said inside the sheet, or handed to the page as the quick add does — in this step or its own.
3. **The build keeps the libraries** — the pull request 496 above. After its merge the first run on `main` downloads everything once and
   saves it. ⚠️ If the library site refuses that one run, 🔧 «Re-run failed jobs» once; every later run reads the cache.
4. **The remaining glass screens.** Material's bar is gone from every page (no `AppBar` left in `flutter_app/lib`). What still has
   Material's own look is the bottom sheets: the message menu, the forward sheet, «رسالة جديدة», the calls' list, the chat list's menus,
   the composer's attach sheet, the filters, the task sheets and the quick add, the library's, the approvals' and the departments' (twelve
   files call `showModalBottomSheet`, and `zk_theme.dart` has no `bottomSheetTheme`). 🔧 Step 7j: the sheets in glass, as 7g did for the
   dialogs and the menus. Then the small ones noticed in `docs/flutter/REVIEW.md` (the ⚠️ lists under steps 7f and 7h), each its own
   small step. Also open: the site's phone-width pictures beside the app's in `REVIEW.md` — ⚠️ the build sessions' network could not
   reach `workspace.zakiai.io`; 🔧 taken on a computer that can, or with that host allowed in the session's network.

**How a step is done here** (the rules are `AGENTS.md`'s; these are the habits of the steps so far): every step adds its section to
`docs/flutter/REVIEW.md` with its before and after pictures and its «noticed, not fixed»; its words come from the site
(`scripts/build-flutter-generated.mjs`), never typed in Arabic in Dart; colours only from the theme's tokens; every pull request says
«مش مفحوص على جوال حقيقي». ⚠️ GitHub turns a picture written as `![…](…)` in a pull request's description into code text. 🔧 Link
the picture's page instead (`https://github.com/<owner>/<repo>/blob/<commit>/docs/flutter/review/after/<name>.png`).

**What waits for Ahmad** (the details in «بيستنى أحمد» below):

- ⚠️ مش مفحوص على جوال حقيقي: the newest install file on his phone, light and dark. Since step 7h: after a tick in «اليوم» the toast stands
  above the round «+», and so does the toast of a task opened from the day, renamed, then left. 🔧 One day of use beside the old app.
- A server change, his word first: the resumable upload (F1b and F4) and the rank on «المزيد» (7d). Neither is built.
- His decisions on the sections not built on purpose (the end of this file), and F7: the switch and the signed release.
- The merge of the pull request 496 and of this file's.

## التطبيق الجاهز للتجربة (Flutter)

- **The newest build (F1–F6s and the glass up to step 7h, from `main` at `42411f60`, all green):** https://github.com/iahmed30004000-wq/zaki-workspace/actions/runs/49261377480 — at the bottom, under «Artifacts», download `zaki-next-debug` (about 120 MB; it stays until 2027-01-13). You must be signed in to GitHub with the owner's account.
- **A newer one later:** GitHub → repository → Actions → workflow «Flutter» → the newest green run on `main` → Artifacts → `zaki-next-debug` (kept 30 days; «Run workflow» on `main` builds a new one).
- **How:** unzip, send `app-next-debug.apk` to the phone, allow install from that source once, open it. It installs as «زاكي — تجريبي» beside the old app. Full steps: `flutter_app/README.md`, «How to install it on a phone».
- ⚠️ **مش مفحوص على جوال حقيقي**: fingerprint, camera, notifications and the keyboard feel were never run on a real phone. 🔧 One day of use beside the old app before the switch (F7), which is Ahmad's decision.
- ⚠️ Debug-signed (no release key in the repository): it updates only by installing a newer file over it. 🔧 The signed release comes with F7.

## شو ضايل بالخطة (M3) — what is built and what is left

Written 2026-12-13 after F6s. The plan is `docs/restructure/M3-flutter-app.md`; every line says what is built, what is left and why.

| Phase | State |
|---|---|
| F0 foundation | built (sign-in, onboarding, theme, RTL, fonts, lock, crash reports). The sign-in and the onboarding are on the site's door since 2026-12-13: the logo, the stars of «ليل», the form on a card of glass (`docs/flutter/REVIEW.md`, step 6). Since 2026-12-14 the owner's approved logo is the app's adaptive launcher icon and its launch screen (on «ليل»'s colour), cut by `scripts/make-icons.mjs` with the site's icons. ⚠️ مش مفحوص على جوال حقيقي. 🔧 Ahmad looks at the icon on the home screen and the launch screen on his phone, light and dark, before F7. |
| F0b the Android pieces (live line service, notifications while the app is closed, call ring, boot/decline receivers) | **not built.** ⚠️ Android host code that only a real phone can prove; without it the phone gets nothing while the app is closed. 🔧 Built with a phone at hand, together with F5; until then the Kotlin app keeps doing this beside the new one. |
| F1a–F1c chat | built (list, folders, send/receive, outbox, menus, reactions, forward, pins, groups, topics, bots, search); a chat upload resumes only per file (see below). In glass (`docs/flutter/REVIEW.md`, steps 2, 3 and 7f): the conversation's header and composer, the chat list and the bar, and since step 7f the selection's and the search's heads and the picture viewer — nothing of Material's bar is left in the chat |
| F2 today and tasks | built. «اليوم» and «مهامي» in glass since 2026-12-13 (`docs/flutter/REVIEW.md`, step 7a): the mission card on the dusk scene with one glass panel, «مهمة جديدة» as a round glass button that opens a sheet, «مهامي» with the chat list's head. The independent review of 7a answered in its own pull request: the sheets open over the whole app (above the keyboard and the phone's own bar), kept search words open the search, nothing in the sheet changes while a task is on its way, no «مهمة جديدة» over «ما إلك صلاحية», and the empty card points to the round button. One task in glass since 2026-12-14 (step 7b): the conversation's head pinned at the top, «أنشأها … · …» under the title, the status, the priority and the day as capsules, «إكمال» as a round button, the comments as bubbles, the glass comment box over the keyboard. |
| F3 projects and boards | built. In glass since 2026-12-14 (`docs/flutter/REVIEW.md`, step 7c): «المشاريع» with the chat list's head, the inbox pinned on top and every project a row with its state as a capsule, its description and who made it when; one project and one board with the task page's floating head, the tabs in one glass strip, «لوحة جديدة» the last row, and the board's raised cards with the site's facts. |
| F4 files and notifications | built; ⚠️ the resumable upload of big files needs a server route (below). In glass since 2026-12-14 (`docs/flutter/REVIEW.md`, step 7d), with «المزيد» and «حسابي»: the library and the notifications with the chat list's head and its search, «رفع ملف» a round glass button, a warning and its fix in one note; «المزيد» with the person on the accent as the site's phone menu and every place a quiet row; «حسابي» with the task page's floating head. ⚠️ The rank the site's menu shows waits for a field (below). |
| F5 calls | **F5a built** (2026-12-13): the call screen in glass on the site's existing call doors with LiveKit's Flutter package — start from the conversation, join, rejoin after a drop, leave, «إنهاء للكل», the microphone, the camera and its flip, the loudspeaker — and a foreground service that keeps the call while the screen is off. No new server route, no migration. **F5b built** (2026-12-13): the ring while the app is open, on the site's live line `/api/rt` (already there, read as the Kotlin app reads it) — a private call rings over the whole screen, any other call is a glass card at the top, «ردّ» and «رفض» on the existing doors, the phone's ringtone and the Kotlin app's vibration. No new server route, no migration. ⚠️ مش مفحوص على جوال حقيقي: sound and picture need two real phones. 🔧 One call between the phone and the site before the switch. The ring while the app is CLOSED stays with F0b. |
| F6 the rest | built: approvals, tickets, ideas, CRM, check-ins, campaigns, knowledge sheets, documents, calendar, time, people, departments, spaces, goals, team development, daily routine, reports, requests, watch (list; player not on the phone), guide, account (password, devices, last-seen, theme). In glass since 2026-12-14 (`docs/flutter/REVIEW.md`, step 7e): every list opened from «المزيد» with the chat list's head in the place of Material's bar, one thing opened from a list (an approval, a ticket, a customer, a product sheet, a campaign, an article of the guide, a document) with the task page's head, every «new» button the round accent glass button. Not built on purpose: the list at the end of this file |
| F7 the switch and the signed release | **not built, Ahmad's word only.** The Kotlin app in `android/` is untouched. |

## بيستنى أحمد

### F1b — a chat upload that resumes in the middle of a file

- **What is built:** the phone uploads each file once and remembers every finished upload (in the outbox), so a lost connection or a closed app repeats only the file that was on its way. A 100 MB video cut at 90 % is sent again whole.
- **What is missing:** a resumable (chunked) protocol for `POST /api/chat/uploads` — the site only has the one-shot multipart. ⚠️ On a weak line a big video may never get through. 🔧 A new route pair (open an upload → send ranges → finish) in `src/server/chat/` that stores the parts under `UPLOAD_DIR` and ends in the same `createChatUpload`; no migration if the partial state lives in a temp file next to the upload, one additive table if it must survive a restart.
- **Decision for Ahmad:** build the chunked route (a server PR, then the phone uses it) or keep the one-shot for chat and only chunk the library's files (F4 has the same need).

### F4 — the library's upload resumes in the middle of a file (same need as the chat's)

- **What is built:** the library sends each picked file once, one after the other; a lost connection fails that file with its reason on its own line and the person sends it again (the whole file). The notification centre and the library need no server change.
- **What is missing:** the chunked protocol above for `POST /api/files` as well. ⚠️ On a weak line a big file may never get through. 🔧 The same route pair (open → send ranges → finish) ending in `ingest`, shared by the chat and the library.

### 7d — the rank on «المزيد»

- **What is built:** «المزيد» shows the person on the accent as the site's phone menu does — the initial, the name, the @name — and the job title in the capsule.
- **What is missing:** the site's capsule carries the person's rank («مالك», «مدير», …); the phone's `/api/me` does not send it. ⚠️ Without it the capsule shows the job title, or nothing for a person with none. 🔧 One optional field (the rank) on the answer of `/api/me`, read by the phone when it is there: no migration, and an older phone ignores it. A server change: Ahmad's word.

### F1b — recording a round video message

- Needs a camera preview plugin and a real camera; it cannot be proven in CI. Playing a round video is built. 🔧 Built in F0b/F5 together with the other camera work, once a phone is at hand.

### Sections of the site the phone app does not have, and why (not built on purpose)

None of these needs a new server route or a migration to be built later; each waits for a decision or for a real phone, so they are listed rather than guessed.

- **Archive («الأرشيف») and silent oversight** — reads every private topic and DM with no trace. ⚠️ A phone that is lost would carry that reach. 🔧 Ahmad decides if the phone gets it at all; if yes, behind the fingerprint lock only.
- **Owner's assistant and the owner's board** — hold the owner's own AI key and company-wide figures. ⚠️ Same risk as above. 🔧 Ahmad's word; the key stays write-only on the site.
- **Automation, Telegram and integrations** — they carry integration secrets and the owner's switches. ⚠️ A secret on a phone is a secret that can be lost. 🔧 They stay on the site until Ahmad says otherwise.
- **Manufacturing stock and cost** («مخزون التصنيع») — cost data under `manufacturing.cost`. ⚠️ A phone screen would need the same cutting of prices as the site, proven again. 🔧 Ahmad decides; the daily routine («الروتين اليومي») is built.
- **Structure and member management** (creating people, ranks, capabilities, suspending, offboarding) — a mistake here locks people out or hands out reach. 🔧 Stays on the site; the phone shows people (read only).
- **The round video message** — needs a camera preview and a real phone to prove; «مش مفحوص على جوال حقيقي» cannot be changed by CI. (Calls are built: F5 above.)
- **F7 — replacing the Kotlin app** and the **signed release** — Ahmad's word only. The Kotlin app in `android/` stays untouched.
