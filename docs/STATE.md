# State of the build — what waits for Ahmad

> Written by the build sessions. A phase that needs a new server route or a migration does not stop the build: the part that needs it is written here, the rest is built.
> (AGENTS.md: «a phase that needs a new server route or a migration stops for the owner's word».)

## وين وصلنا — Workspace session (2026-12-14, after Ahmad's «بسمح» at 17:03) — **جاهز**

Everything the build can do without a new server door, a migration or a real phone is built. **Merged:** #496 · #497 · #498 (7i, the toast on the conversation page) · #499 (7j, the bottom sheets as the site draws them) · #500 (STATE) · #501 (7k, the sheets' two limits: 85% of the height, a side panel from 768 wide). **Also merged:** #502 (7l, «chatfwd.max» inside the forward sheet) · #503 (7m, the composer's picker toast after an `await`) · #504 (7n, back closes the selection then the search) · #507 (STATE). **Ready, green, waiting for the coordinator's merge:** #506 (7o, the new-chat sheet fits a phone lying down with the keyboard up, **and** 7p, the reactions row fits a narrow phone; #505 was folded into it and closed). All Flutter app only: no server door, no migration, no data.

**The newest install file** (`main` at `f5e41fb8`, up to step 7k, all green): https://github.com/iahmed30004000-wq/zaki-workspace/actions/runs/49311493804 → «Artifacts» → `zaki-next-debug`. After #506 is merged, the newest green «Flutter» run on `main` has 7l–7p too (the install link above stops at 7k).

**Not built, on purpose:** «a toast with no room above the composer when the phone lies down with the keyboard up» — no honest simple fix (dropping the word or moving the composer is worse); the side panel of 7k now covers a phone lying down at 768 wide or more. It needs a decision with a real phone in hand.

**Small polish noticed, not blocking (a screen each if Ahmad wants it):** the chat list's own search has the same «back» habit as 7n · «+» in the reactions row has no spoken label · the side panel has no close button or drag · the avatar's silence in the few places left · dialog buttons' danger colour and footer · the toast's icon by kind · large-text overflow in the chat list row and the bar's tabs. The rest of the screens already sit in the same look (the bar, sheets, dialogs, menus and toasts are done everywhere).

**Waits for Ahmad's word** (each needs a new server door or a real phone): notifications while the app is closed · calls on a real phone · the resumable upload · the round video · the rank on «المزيد» · F7, the switch and the signed release. The session stops here.

⚠️ مش مفحوص على جوال حقيقي: the newest install file on his phone, light and dark.

## التطبيق الجاهز للتجربة (Flutter)

- **The newest build (F1–F6s and the glass up to step 7k, from `main` at `f5e41fb8`, all green):** https://github.com/iahmed30004000-wq/zaki-workspace/actions/runs/49311493804 — at the bottom, under «Artifacts», download `zaki-next-debug` (about 120 MB; kept 30 days). You must be signed in to GitHub with the owner's account.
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
