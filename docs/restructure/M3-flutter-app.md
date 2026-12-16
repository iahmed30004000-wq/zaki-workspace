# M3 — The Flutter app (PLAN ONLY, no code yet)

> Decision of the owner (Ahmad, 2026-12-05): the app is **Flutter**, replacing the native Kotlin app of `M2-native-app.md` in the end.
> The owner-facing plan (Arabic, Word + PDF) is `docs/app/FLUTTER-APP-PLAN.docx` / `.pdf`; this file is the agents' short form.
> **Nothing is built until the owner says «شيك» on that plan.** The first build PR is F0 only.

## Fixed constraints

- The Kotlin app in `android/` keeps shipping until the owner approves its removal (F7). Mark, never remove.
- The final app takes over the package `io.zakiai.workspace` and the SAME signing key (a repository secret), so it installs over the old one. Until F7 it ships as a separate id (`io.zakiai.workspace.next`, «زاكي — تجريبي») beside the real app.
- No server change except a small PR with a test where the phone truly needs one. Authorization stays on the server.
- The platform pieces of the Kotlin app that cannot be Dart (`StreamService`, `Notifier`, `CallActivity`, `BootReceiver`, `DeclineReceiver`) move into the Flutter app's `android/` host and are driven by a method channel.
- Colours and Arabic strings are GENERATED from the site's palettes and `ar*.json` (as `scripts/build-android-palettes.mjs` does today); never written by hand. No Telegram asset in the repository; sizes follow `docs/telegram-parity/` (Android numbers) and are pinned by measuring widgets.
- Calls: the official LiveKit Flutter SDK against the existing calls server (`docs/CALLS-SERVER.md`).

## Stack (proposal)

Flutter stable + Dart · Riverpod · go_router · an HTTP client with an encrypted cookie jar and the `Origin` header the site's guard wants · a local SQLite cache and an outbox keyed by the server's `clientId` idempotency key (a message never arrives twice) · the existing live line (`/api/device/stream`, `/api/rt`) · `local_auth` for the fingerprint lock · crash reports to `POST /api/client-errors`. Built and tested on GitHub (`flutter.yml`, a pinned Flutter version); the session sandbox has no Flutter SDK.

## Phases (each a branch + PR, merged by the owner)

| Phase | Content | Done when |
|---|---|---|
| F0 Foundation | `flutter_app/` Flutter project, `next`/`prod` flavours, CI, sign-in + onboarding, theme/RTL/fonts, lock, crash reports | builds in CI, signs in on the emulator against a local copy, opens offline |
| F0b Platform pieces | the live line service, notifier, call ring, boot/decline receivers moved into the Flutter host and driven by a method channel (split from F0: they are Android code that only a real phone can prove) | the phone keeps its live line and notifications as the Kotlin app does |
| F1a Chat: list and conversation | list, folders, read and send, offline outbox, reply/edit/delete, read marks | list and bubble numbers match the parity files by measurement; an offline send arrives once |
| F1b Chat: attachments | photos, files, voice, round video, emoji/stickers/GIF, albums | an upload resumes after a lost connection |
| F1c Chat: menus and groups | long-press menu with reactions, select/forward, pins/archive, spaces/topics/groups/bots, search | every chat feature of the web exists on the phone |
| F2 Today and tasks | today, my tasks, details, assign (rank rule), reminders | same results as the site for the same person |
| F3 Projects and boards | projects, boards with drag, cards, goals | drag on the phone = drag on the site |
| F4 Files and notifications | library, resumable upload, previews, notification centre | a big upload survives a dropped network |
| F5 Calls | voice/video, ring, between the app and the site | a call connects both ways; quality measured with two devices |
| F6 The rest | the other 14 sections in the owner's order | no section without a native screen |
| F7 Switch | the new app takes the real id; the Kotlin app is removed only on the owner's word | the team updates without noticing |

⚠️ Rewriting about 31,500 lines (24 sections) is long. 🔧 Phases land one by one, each useful alone, and the Kotlin app stays live meanwhile.
⚠️ iPhone needs an Apple developer account and a Mac builder. 🔧 Not in the plan; a separate phase if the owner asks.
⚠️ Fingerprint, camera, background notifications and calls cannot be proven on an emulator. 🔧 Each PR says «مش مفحوص على جوال حقيقي» until Ahmad checks it.

## The signed release (F7 step 1, built 2026-12-15)

`.github/workflows/flutter-release.yml` — Actions → «Flutter release» → Run workflow, on `main` only. It needs the same three secrets the Kotlin app uses (kept as secrets of the environment `release-signing`, never as repository secrets) (`ANDROID_KEYSTORE_B64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_PASSWORD`; alias `zaki`) and stops before building when one is missing. The result is the artifact `zaki-workspace-flutter-release` (the real id `io.zakiai.workspace`, signed with the old key, so it installs over the Kotlin app). The job sits in the GitHub environment `release-signing` (created on the first run; the secrets belong to that environment, set to «main only»). Removing the Kotlin app is still the owner's word.

### Where the versions are published, and how the apps update themselves (Ahmad's order of 2026-12-16)

The same workflow now builds the signed APKs of BOTH flavours (`prod` = the real id, `next` = «زاكي — تجريبي»), with a build number that only grows (the pubspec's own + the run number), and a second job, `publish`, puts them on the GitHub release **`flutter-latest`** of this repository (public, like the Kotlin app's `android-latest`): `zaki-prod.apk`, `zaki-next.apk` and `latest.json` (`scripts/make-update-manifest.mjs`: the build number, each file's SHA-256 and size). **No Workspace server door is involved.** The stable links the apps read are `https://github.com/iahmed30004000-wq/zaki-workspace/releases/download/flutter-latest/latest.json` and the files beside it. Only `publish` may write to the repository (`contents: write`) and it never holds the key. ⚠️ A branch that edits the workflow file could drop its own `main` guard. 🔧 The owner sets the environment `release-signing` to «deployment branches: main only» and keeps the three secrets as ENVIRONMENT secrets there (not repository secrets): then neither job can start or reach the key from a branch. ⚠️ The release's tag stays on the commit of the first publish (the files are replaced in place; the title says the version). ⚠️ The `next` app installed today is debug-signed: it cannot be updated over by a release-signed file. 🔧 Install the first signed `zaki-next.apk` once by hand; from then on the app updates itself (next PR).

## The ring of a call with the app closed (built 2026-12-16)

A call rings the phone like a real call, even with the app closed or the phone locked. Two paths feed one ring (`LineNotes.ring`, deduped by the tag `call-<id>`):

- **The live line** (`LineService`, the foreground service) — unchanged, works with no push project.
- **A push message** (`PushService`, Firebase Cloud Messaging, data-only, high priority) — wakes the phone when the system has stopped the service. The site sends it through `src/server/calls/phone-push.ts`; the company's service-account key is entered on the site («تنبيهات الجوال», stored sealed), never in the server's environment.

The ring is the Android way: a call-category notification with a full-screen intent (`IncomingCallActivity`, over the lock screen, screen on), the call style on Android 12+, ringtone and vibration from the channel, ending when the caller hangs up (a `cancel` message / event), when the person answers on another device, or after 60 s (`RingTimeoutReceiver`) — then it becomes a «مكالمة فائتة» note. The app in front never rings from the service (its own screen does).

**The owner's one-time steps** (in `docs/STATE.md`): a push project with two Android apps (`io.zakiai.workspace`, `io.zakiai.workspace.next`); its `google-services.json` goes into the release environment secret `FIREBASE_GOOGLE_SERVICES_JSON` (the release workflow turns it into per-flavor string resources — `scripts/firebase-resources.mjs`; no Gradle plugin, nothing committed); the service-account key goes into the site's settings. Without the secret the app builds and runs as before, only without push (a warning in the release log).

Permissions are asked once, after an Arabic explanation (`appshell.callperm.*`): notifications (Android 13+) and «full-screen» (Android 14+, the system's own settings page). ⚠️ Not proven on a real phone: lock-screen ring, vibration, Doze and manufacturer battery rules. 🔧 Ahmad tries a real call with the phone locked after installing the build.

### The Windows installer (Ahmad's order of 2026-12-16)

The same workflow has a third job, `windows` (a Windows runner, `main` only, the same environment): it builds the Windows app with the run's build number, makes the installer `zaki-windows-setup.exe` (Inno Setup, `flutter_app/windows/installer/zaki.iss`: installs for the person only, no administrator, one fixed id so a new version installs OVER the old one, can be run silently by the app's own updater) and signs it (Authenticode). It is published beside the phone's files on `flutter-latest`, and `latest.json` gets a `windows` entry — **only for a signed installer**. Unlike Android, Windows has no «same key as the installed app» rule, so an unsigned installer is still published as a file for a HAND install, but no manifest names it: the Windows app is then simply not offered an update, and the phone apps update as always. A Windows failure never stops the phone files from being published.

⚠️ There is no signing certificate yet. 🔧 The owner's one-time step (on any Windows computer, in PowerShell): make a self-signed code-signing certificate, export it as `.pfx`, put it base64 in the ENVIRONMENT secret `WINDOWS_SIGN_PFX_B64` and its password in `WINDOWS_SIGN_PFX_PASSWORD` (environment `release-signing`, beside the Android three), and give the session the certificate's THUMBPRINT (public, not a secret) — the app will accept an update only if its installer is signed by exactly that thumbprint (next PR). ⚠️ A self-signed certificate makes Windows show «unknown publisher» on the first hand install. 🔧 A bought certificate removes the warning; nothing else changes. ⚠️ The installer's own pages are in English (Inno's default); updates run silently.

### Sharing the screen in a call (Ahmad's order of 2026-12-16)

The call screen has «شارك شاشتك» / «وقّف مشاركة الشاشة» on Android and Windows (`CallMedia.canShareScreen`; other places have no button). **Android:** the person agrees in the system's own capture box (`rtc.Helper.requestCapturePermission`), then the call's foreground service (`CallService`) announces the extra kind `mediaProjection` (Android 14 refuses a capture without it; the manifest declares `microphone|camera|mediaProjection` and `FOREGROUND_SERVICE_MEDIA_PROJECTION`), then LiveKit publishes the screen. The service's kind goes back when sharing stops; the notification and «اطلع» are the call's own. **Windows:** the main screen is shared (`desktopCapturer`, first screen, 15 frames a second): no list of windows, because the program has no words of its own for one. A shared screen (mine or somebody's) is drawn whole (`contain`), never mirrored. A refused capture or one that cannot start says the same line as a refused microphone and leaves nothing half-open.

⚠️ مش مفحوص على جوال ولا جهاز ويندوز حقيقي: the capture box, the service kind on Android 14, and the picture itself. 🔧 CI proves it builds; Ahmad tries one share on each.
### The Windows program stays by the clock and rings (Ahmad's order of 2026-12-16)

Closing the window does not end the program: it hides the window and leaves an icon by the clock (`lib/src/desktop/desktop_shell.dart`: `window_manager` + `tray_manager`, both plain plugins; the newer versions of these two pull in native-asset build hooks, which this build does not need). The program keeps the site's live line, so a call that rings brings the window up in front of everything and plays the site's ringtone in a loop (`WindowsRingTone`, `assets/sounds/ring.mp3`); the icon's menu has «فتح زاكي» and «إغلاق البرنامج» (the only way to end it). One copy runs per person (a named mutex in `windows/runner/main.cpp`; a second start shows the first window and ends). The installer has a task «start with Windows» (checked the first time, remembered after) that writes `HKCU\...\Run` with `--tray`, so the program starts with Windows and no window.

⚠️ مش مفحوص على جهاز حقيقي: the tray icon, the window coming to the front over other programs, and the sound can only be proven on a real Windows machine; CI proves it builds. ⚠️ Missed calls and notes while the window is hidden are not shown yet (only the ring). 🔧 A Windows toast for them is the next small step.

### The Windows program updates itself (Ahmad's order of 2026-12-16)

The same updater as the phone's (`lib/src/update/app_updater.dart`) now works on Windows, but ONLY when the build carries a certificate thumbprint (`--dart-define=WINDOWS_SIGNER_THUMBPRINT`, written by the `windows` job of `flutter-release.yml` from the very certificate it signs the installer with — nothing else to configure). It reads the manifest's `windows` entry (published only when the installer was signed), downloads `zaki-windows-setup.exe`, checks the size and SHA-256, and on «ثبّت» copies the file into a fresh random folder and asks Windows (`Get-AuthenticodeSignature`, a fixed script; the path and the pinned values travel in the environment) about the copy: the signer's thumbprint must be the pinned one, the status `Valid` or `NotTrusted` and nothing else (a changed file, no signature, or any other failure is refused; `NotTrusted` is what the owner's own certificate reads as on a Windows that does not list it), and the build number stamped into the signed file (`VersionInfoVersion = name.build`, from `/DAppBuild`) must be the offered one, so an old signed installer cannot pass for a new one. Only then the copy is run (`/VERYSILENT /SUPPRESSMSGBOXES /NORESTART /CLOSEAPPLICATIONS`; the installer's own `[Code]` ends a hidden copy and the update opens it again with no window). Windows has no lock like Android's that refuses a file signed by another key, so this check is the lock. A build with no certificate never installs an update by itself.

⚠️ The first signed installer is installed by hand once (the build that has the thumbprint); every later one updates itself. ⚠️ مش مفحوص على جهاز حقيقي — in particular that Windows reads the owner's certificate as `NotTrusted` and the stamped file version as `name.build`. 🔧 Ahmad's certificate steps are in `docs/STATE.md`; the first real update shows whether the check passes, and a refusal only means «no update», never a harmful install.

### A Windows toast for a missed call or a note while the window is hidden (the coordinator's order of 2026-12-16)

The Windows program is paired to the person once, like the phone (`POST /api/me/app-devices`; the key is kept in the system's sealed store, `SecurePairingStore`) and keeps `GET /api/device/stream` open with that key (`lib/src/device/windows_line.dart`, the Dart twin of the Android `LineService`). A missed call (`event: missed`) or a notification (`event: note`) the site writes arrives with its Arabic words and shows as a Windows toast (`local_notifier`, 0.1.6: a plain plugin; it makes its own Start-menu shortcut, which Windows needs to show a toast) **only when the window is not in front** (`DesktopShell.inFront`); a tap brings the window up on the page. A ring is not shown by this line: the program's own live line rings it and brings the window up. The line retries with a growing wait, ends on a 401 (the key is forgotten) and waits five minutes after a 404 (the company switched the app connection off). ⚠️ مش مفحوص على جهاز حقيقي: the toast itself, its click, and the Start-menu shortcut. Missed things written while the program was not running are not replayed (the line asks only from «now»).
### The lock on the Windows program — Windows Hello (the coordinator's order of 2026-12-16)

The optional lock («قفل التطبيق», a switch on «المزيد», **off until the person turns it on**; local only) already worked through `local_auth`, whose Windows side is Windows Hello (or the sign-in PIN/password). What the Windows program lacked was the *away* part: it never gets `AppLifecycleState.paused`, so the five-minute rule never fired. Now a hidden window (minimised, or hidden by the close button to the icon by the clock) counts as going away on Windows (`LockGate`), the first moment counts (`AppLockController.wentToBackground` keeps the first time), and a lock that closed while the window was hidden does not ask until the window is back on screen (no Windows Hello box over nothing at sign-in with `--tray`). Its words speak of Windows Hello and the program (`applock.windows.*`, chosen by `lockWord`). A call that rings while it is locked still brings the window up and sounds; the lock screen is over it until it is opened. ⚠️ مش مفحوص على جهاز حقيقي: the Windows Hello box itself and that the embedder reports `hidden`.

### What the caller reads and hears while a call goes out (Ahmad's order of 2026-12-16 14:39)

Under the name of a private call this person STARTED (the phone and the Windows program, the same code): «عم يتصل…» (nothing of theirs has said it rings) → «عم يرن…» (a device of theirs said so: `POST /api/calls/[id]/ringing`, said by the app's own ring, the phone's closed-app ring and the browser's) → «مشغول» (they are in another call, or declined: the busy tone, then the call hangs up by itself) · «ما رد» (it rang out) · «مش متصل هلق» (no device could hear it, or none said it rang within the reach time) → when they answer, the tone stops and the status is the timer `00:00`. The word is the site's (`CallDto.ring`, told to the starter only); while the call goes out the app asks the site every two seconds so it moves by itself (`CallEngine.ringCheckEvery`), and a call that ended reads its word on the ended screen. The ring time and the reach time are the COMPANY'S numbers (a card «مهلة الرنين» under «التكاملات»); the person who is rung rings for the company's ring time too (`CallDetail.ringSeconds`).

The tones (`lib/src/calls/call_tones.dart`): a ringback (two soft tones, a pause) while it goes out and rings, and the busy tone; plain sine waves written by `scripts/make-call-tones.mjs` (nothing third-party; `tests/call-tones.test.ts` pins that the files are its output). They play on the call's own communication route, so they follow the loudspeaker or the earpiece the person chose and move when they press the loudspeaker. ⚠️ مش مفحوص على جوال ولا جهاز ويندوز حقيقي: the route of the tones on a phone, and that the Windows machine plays them.

### A product sheet's photos and the customers' opinions (Ahmad's order of 2026-12-16; `docs/parity/SITE-VS-APP.md`, «المنتجات»)

The sheet now draws what the site's reading view draws: the product's photos on TOP (a strip of big pictures) and «آراء الزباين» (customers' screenshots) at the BOTTOM (a grid of small ones); a tap opens them full screen, one after the other, in the same viewer as the chat's pictures. They come from `GET /api/knowledge/<id>/media` (the site answers only somebody who may read the sheet) and are fetched with the person's session through the phone's media cache. A sheet without pictures reads as before. Not yet: the display modes (cover-flow · grid · list), «انسخ العرض / الكل / الرابط», sending a picture or the sheet to a chat, saving a picture, and editing the pictures (the editors' work stays on the site).
