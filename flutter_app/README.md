# زاكي — the Flutter app (`flutter_app/`)

The new Zaki Workspace phone app (decision of the owner, 2026-12-05). It replaces the Kotlin app in `android/` **in the end**: until the owner approves the
switch (phase F7) the Kotlin app keeps shipping and this one is a separate app, **«زاكي — تجريبي»** (`io.zakiai.workspace.next`), installed beside it.
The plan is `docs/restructure/M3-flutter-app.md` (agents) and `docs/app/FLUTTER-APP-PLAN.pdf` (owner).

## What F0 is (and what it is not)

In: the project and its two flavours · sign-in and the one-time onboarding (temporary password, transparency notice) against the site's own routes · the
site's themes and Arabic words, generated · right-to-left · the fingerprint lock · crash reports to `POST /api/client-errors` · CI.
Not in (⚠️ each is a later phase): any chat or work screen (F1+), the live line / notifications / call ring that need Android code (F0b), calls (F5).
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
lib/src/i18n/dates.dart   the clock and the dates, said as the site says them (names generated from src/lib/calendar-names.ts)
test/                     unit and widget tests (no phone, no network)
```
