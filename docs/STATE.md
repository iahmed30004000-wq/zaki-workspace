# State of the build — what waits for Ahmad

> Written by the build sessions. A phase that needs a new server route or a migration does not stop the build: the part that needs it is written here, the rest is built.
> (AGENTS.md: «a phase that needs a new server route or a migration stops for the owner's word».)

## وين وصلنا — Workspace session (2026-12-15, Ahmad's direct order of 22:18: build everything, no waiting)

**Merged (15/12):** #510–#513 (the bar, the top bar, the conversation's bubbles, its head and composer) · #514 (the rank on «المزيد») · #515 (the bar's places by the person's permissions) · #518 (guide: «نتفرّج سوا») · #519 (the signed release workflow) · #520 (the round video from the camera).
**Open:** #516 (server: the resumable upload door `/api/uploads`) + #517 (the app sends big files in pieces; merge #516 first) · #521 (the live line: notifications and the ring of a call while the app is closed — Android host code, tested by CI's APK build only).

**The six that waited for Ahmad — now built (all «مش مفحوص على جوال حقيقي»):** notifications while the app is closed (#521) · calls (F5, built earlier) · the resumable upload (#516/#517) · the round video (#520, the phone's own camera screen, not a live round preview) · the rank on «المزيد» (#514) · F7: the signed release workflow `Flutter release` (#519, by hand, main only, the Kotlin app's key from the repository secrets, stops without them). The switch itself — removing the Kotlin app — is NOT done: it is marked, not removed, and stays Ahmad's «Run workflow» + his decision after a day of use beside the old app.

**Optional site steps not built, with the reason (each is a product decision or a risk, not a gap):** Q1.8 (the assistant answering about products — customer/product data to a model) · I1.5 (Telegram bridge — messages with customer data) · F1.10 (two app containers — changes how production runs) · M1b (native Android web shell — the Flutter app replaces it). I1.4 (decisions log) is harmless and may come.

**Next, in the coordinator's order:** the phone app to the end (the task page like the site, the owner's numbers, «واحد متصل», «ثبّت / مين بيشوفها»), then the Windows desktop app from the same Flutter code (same screens and navigation), built and tested on GitHub.

**Not built, on purpose:** «a toast with no room above the composer when the phone lies down with the keyboard up» — no honest simple fix; the side panel (7k) covers a phone lying down at 768 wide or more.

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
| F0b the Android pieces (live line service, notifications while the app is closed, call ring, boot receiver) | **built (#521, review pending merge).** ⚠️ مش مفحوص على جوال حقيقي. The full-screen call screen over a locked phone is not ported on purpose (it would put the app over the lock). |
| F1a–F1c chat | built (list, folders, send/receive, outbox, menus, reactions, forward, pins, groups, topics, bots, search); a chat upload resumes only per file (see below). In glass (`docs/flutter/REVIEW.md`, steps 2, 3 and 7f): the conversation's header and composer, the chat list and the bar, and since step 7f the selection's and the search's heads and the picture viewer — nothing of Material's bar is left in the chat |
| F2 today and tasks | built. «اليوم» and «مهامي» in glass since 2026-12-13 (`docs/flutter/REVIEW.md`, step 7a): the mission card on the dusk scene with one glass panel, «مهمة جديدة» as a round glass button that opens a sheet, «مهامي» with the chat list's head. The independent review of 7a answered in its own pull request: the sheets open over the whole app (above the keyboard and the phone's own bar), kept search words open the search, nothing in the sheet changes while a task is on its way, no «مهمة جديدة» over «ما إلك صلاحية», and the empty card points to the round button. One task in glass since 2026-12-14 (step 7b): the conversation's head pinned at the top, «أنشأها … · …» under the title, the status, the priority and the day as capsules, «إكمال» as a round button, the comments as bubbles, the glass comment box over the keyboard. |
| F3 projects and boards | built. In glass since 2026-12-14 (`docs/flutter/REVIEW.md`, step 7c): «المشاريع» with the chat list's head, the inbox pinned on top and every project a row with its state as a capsule, its description and who made it when; one project and one board with the task page's floating head, the tabs in one glass strip, «لوحة جديدة» the last row, and the board's raised cards with the site's facts. |
| F4 files and notifications | built; ⚠️ the resumable upload of big files needs a server route (below). In glass since 2026-12-14 (`docs/flutter/REVIEW.md`, step 7d), with «المزيد» and «حسابي»: the library and the notifications with the chat list's head and its search, «رفع ملف» a round glass button, a warning and its fix in one note; «المزيد» with the person on the accent as the site's phone menu and every place a quiet row; «حسابي» with the task page's floating head. ⚠️ The rank the site's menu shows waits for a field (below). |
| F5 calls | **F5a built** (2026-12-13): the call screen in glass on the site's existing call doors with LiveKit's Flutter package — start from the conversation, join, rejoin after a drop, leave, «إنهاء للكل», the microphone, the camera and its flip, the loudspeaker — and a foreground service that keeps the call while the screen is off. No new server route, no migration. **F5b built** (2026-12-13): the ring while the app is open, on the site's live line `/api/rt` (already there, read as the Kotlin app reads it) — a private call rings over the whole screen, any other call is a glass card at the top, «ردّ» and «رفض» on the existing doors, the phone's ringtone and the Kotlin app's vibration. No new server route, no migration. ⚠️ مش مفحوص على جوال حقيقي: sound and picture need two real phones. 🔧 One call between the phone and the site before the switch. The ring while the app is CLOSED stays with F0b. |
| F6 the rest | built: approvals, tickets, ideas, CRM, check-ins, campaigns, knowledge sheets, documents, calendar, time, people, departments, spaces, goals, team development, daily routine, reports, requests, watch (list; player not on the phone), guide, account (password, devices, last-seen, theme). In glass since 2026-12-14 (`docs/flutter/REVIEW.md`, step 7e): every list opened from «المزيد» with the chat list's head in the place of Material's bar, one thing opened from a list (an approval, a ticket, a customer, a product sheet, a campaign, an article of the guide, a document) with the task page's head, every «new» button the round accent glass button. Not built on purpose: the list at the end of this file |
| F7 the switch and the signed release | **the signed release workflow is built (#519)**; removing the Kotlin app is Ahmad's decision after a day of use. The Kotlin app in `android/` is untouched. |

## بيستنى أحمد

### F1b — a chat upload that resumes in the middle of a file

- **What is built:** the phone uploads each file once and remembers every finished upload (in the outbox), so a lost connection or a closed app repeats only the file that was on its way. A 100 MB video cut at 90 % is sent again whole.
- **What is missing:** a resumable (chunked) protocol for `POST /api/chat/uploads` — the site only has the one-shot multipart. ⚠️ On a weak line a big video may never get through. 🔧 A new route pair (open an upload → send ranges → finish) in `src/server/chat/` that stores the parts under `UPLOAD_DIR` and ends in the same `createChatUpload`; no migration if the partial state lives in a temp file next to the upload, one additive table if it must survive a restart.
- **Decision for Ahmad:** build the chunked route (a server PR, then the phone uses it) or keep the one-shot for chat and only chunk the library's files (F4 has the same need).

### F4 — the library's upload resumes in the middle of a file (same need as the chat's)

- **What is built:** the library sends each picked file once, one after the other; a lost connection fails that file with its reason on its own line and the person sends it again (the whole file). The notification centre and the library need no server change.
- **What is missing:** the chunked protocol above for `POST /api/files` as well. ⚠️ On a weak line a big file may never get through. 🔧 The same route pair (open → send ranges → finish) ending in `ingest`, shared by the chat and the library.

### 7d — the rank on «المزيد» — ✅ BUILT (Ahmad's order of 15/12)

- `GET /api/me` now carries `user.rank` (OWNER · ADMIN · LEAD · MEMBER · GUEST — the oldest ACTIVE membership, read from the database; `null` for a person with none). The phone's «المزيد» capsule shows it as the site's menu does and falls back to the job title against an older server. No migration. Tests: `tests/me-rank-route.test.ts`, `flutter_app/test/more_glass_test.dart`.

### F1b — recording a round video message — BUILT (#520)

- «+» → «صوّر فيديو دايري»: the front camera, up to a minute, sent as `VIDEO_NOTE`. It uses the phone's own camera screen; a live round preview needs the `camera` plugin and a real phone.

### Sections of the site the phone app does not have, and why (not built on purpose)

None of these needs a new server route or a migration to be built later; each waits for a decision or for a real phone, so they are listed rather than guessed.

- **Archive («الأرشيف») and silent oversight** — reads every private topic and DM with no trace. ⚠️ A phone that is lost would carry that reach. 🔧 Ahmad decides if the phone gets it at all; if yes, behind the fingerprint lock only.
- **Owner's assistant and the owner's board** — hold the owner's own AI key and company-wide figures. ⚠️ Same risk as above. 🔧 Ahmad's word; the key stays write-only on the site.
- **Automation, Telegram and integrations** — they carry integration secrets and the owner's switches. ⚠️ A secret on a phone is a secret that can be lost. 🔧 They stay on the site until Ahmad says otherwise.
- **Manufacturing stock and cost** («مخزون التصنيع») — cost data under `manufacturing.cost`. ⚠️ A phone screen would need the same cutting of prices as the site, proven again. 🔧 Ahmad decides; the daily routine («الروتين اليومي») is built.
- **Structure and member management** (creating people, ranks, capabilities, suspending, offboarding) — a mistake here locks people out or hands out reach. 🔧 Stays on the site; the phone shows people (read only).
- **F7 — replacing the Kotlin app** — the signed release workflow exists (#519); removing the Kotlin app stays Ahmad's decision after trying the new one. The Kotlin app in `android/` stays untouched.
