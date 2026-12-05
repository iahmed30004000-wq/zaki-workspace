# 05 — Conversation header and the bars under it

> Numbers only, own words. Android = `DrKLO/Telegram`; Web K = `morethanwords/tweb`; Web A = `Ajaxy/telegram-tt` (snapshot of 2026-12-05).
> Paths are repo-relative. Android files are under `TMessagesProj/src/main/java/org/telegram/ui/` unless a path says otherwise; Web K under `src/`; Web A under `src/`.
> Android dp = css px at 1x. Web K and Web A are rem-based, root 16 px (1rem = 16 px). Phone (< 768 px) follows Android, desktop follows Web K, then Web A.
> ⚠️ All three builds are recent forks with a "floating glass" header (rounded plates, not a flat bar). The numbers below are the ones actually in those files, not the classic look.
> 🔧 Phase 2 picks one look per breakpoint; the flat bar of the classic app is NOT in these snapshots and is not specified here.

## Sources

| Client | File | What is in it |
|---|---|---|
| Android | `ActionBar/ActionBar.java:1588, 2124` | back-button width, bar height per orientation |
| Android | `ActionBar/ActionBarMenu.java:75` | menu item width |
| Android | `Components/ChatAvatarContainer.java` | avatar, title, subtitle, typing drawables, connection-state subtitle |
| Android | `Components/TypingDotsDrawable.java` | typing dots |
| Android | `ChatActivity.java` (top panels ~12103, action mode ~10967, glass mode call ~4227) | pinned bar, request bar, report-spam bar, translate bar, selection counter |
| Android | `ActionBar/ThemeColors.java` (repo path `ui/ActionBar/ThemeColors.java`) | default colours of the bars |
| Web K | `scss/partials/_chatTopbar.scss`, `scss/partials/_chat.scss:683` | topbar box, title, subtitle, join, badge |
| Web K | `components/chat/topbar.ts` | avatar, buttons order, badge |
| Web K | `scss/partials/_button.scss:24`, `scss/partials/_badge.scss` | icon button, badge sizes |
| Web K | `scss/partials/_peerTyping.scss` | typing dots and other typing icons |
| Web K | `components/wrappers/getUserStatusString.ts` | last-seen wording thresholds |
| Web K | `scss/partials/_chatPinned.scss` | pinned plates (message, audio, translation, call, requests) |
| Web A | `components/middle/MiddleHeader.scss` | header box, back badge, title, subtitle, avatar |
| Web A | `components/middle/HeaderActions.tsx` + `ui/Button.scss` | right-side buttons |
| Web A | `components/common/DotAnimation.scss` | animated ellipsis for typing |
| Web A | `global/helpers/users.ts:77` | status string kinds |
| Web A | `components/middle/panes/HeaderPinnedMessage.module.scss`, `PinnedMessageNavigation.module.scss`, `ChatReportPane.scss` | panes under the header |
| Web A | `components/middle/MessageSelectToolbar.scss` | selection toolbar |
| Web A | `styles/_variables.scss` | layer/slide transitions, pane radius |

## Numbers

### The bar

| Item | Android (phone) | Web K (desktop) | Web A (desktop) |
|---|---|---|---|
| Height | 56 dp portrait, 48 dp phone landscape, 58 dp tablet (`ActionBar.java:2124`) | 3rem = 48 px (`_chat.scss:683`, var `--chat-topbar-height`) | 3rem = 48 px (`MiddleHeader.scss`, `--middle-header-height`) |
| Shape | full-width bar | floating plate, radius 24 px (`$border-radius-big`), shadow `0 1px 5px -1px rgba(0,0,0,.21)`, bg `--surface-color`, max width `--chat-width` (`_chatTopbar.scss`) | floating glass plate, radius 2rem = 32 px, padding .25rem (.5rem at ≤ 600 px), margin-top 1rem (.5rem on mobile), width = 100% minus 2 inline paddings, max 47.5rem (`MiddleHeader.scss`) |
| Inner side padding | avatar left padding 8 dp (`ChatAvatarContainer.java`) | .25rem inline (`_chatTopbar.scss`) | .25rem (above) |
| Back button | 54 dp wide, full bar height (`ActionBar.java:1588`) | `ButtonIcon`, font 1.5rem + padding .5rem = 40 px circle (`_button.scss:24`); close-active size 2.5rem (`--topbar-close-active-size`) | round `smaller` button 2.5rem = 40 px, margin-right .5rem (`ui/Button.scss`, `MiddleHeader.scss`) |
| Menu items on the right | 48 dp wide each (`ActionBarMenu.java:75`) | 40 px circles (`.btn-icon`) | 2.5rem round, margin-left .25rem (`HeaderActions`) |

### Avatar and the text block

| Item | Android | Web K | Web A |
|---|---|---|---|
| Avatar diameter | 42 dp (`avatarSizeInDp = 42`, `ChatAvatarContainer.java:83`); image measured 42 dp − 2; radius 21 dp; forum avatar radius 16 dp, with stories 11 dp | 40 px (`avatarNew({size: 40 ...})`, `topbar.ts` ~1342); active size 2.625rem = 42 px (`--topbar-avatar-active-size`) | 2.5rem = 40 px, margin-right .625rem; story ring max 2.625rem (`MiddleHeader.scss`, `.ChatInfo .Avatar`) |
| Gap avatar → text | text left = 8 dp + 49.66 dp (glass) / 55 dp (non-glass) with avatar; 13 dp (glass) / 1 dp without (`ChatAvatarContainer.java`) | `.chat-info` padding-inline-start 49 px; `.content` padding-inline-start 1rem; avatar-to-close gap 6 px (2 px without avatar) (`_chatTopbar.scss`) | .625rem (above) |
| Title font | 17.5 dp bold (glass) / 18 dp (non-glass) (`ChatAvatarContainer.java`, glass set from `ChatActivity.java:4227`) | 1rem = 16 px, line-height 1.5rem = 24 px, weight 500 (`--font-weight-bold`) (`_chatTopbar.scss`, `.user-title`) | 1.125rem = 18 px, weight 500, line-height 1.5rem; iOS/macOS 1.0625rem at 600 (`MiddleHeader.scss`, `h3`) |
| Subtitle font | 13.5 dp (glass) / 14 dp (`ChatAvatarContainer.java`) | .875rem = 14 px, colour `--secondary-text-color`; `.online` uses `--primary-color` (`_chatTopbar.scss`, `.person .bottom`) | .875rem, line-height 1.125rem = 18 px; online `--color-primary`, offline secondary text (`MiddleHeader.scss`) |
| Title top (with subtitle) | viewTop + 1.66 dp; without subtitle 11 dp (`ChatAvatarContainer.java`) | NOT FOUND (flex-centred in the scss) | NOT FOUND (flex-centred) |
| Subtitle top | viewTop + 23.66 dp glass / 24 dp; right padding 10 dp; translationY −1 dp; available width = width − (54 + 16) dp | NOT FOUND | NOT FOUND |
| Title padding | 0, 6, 0, 12 dp; typeface bold (`ChatAvatarContainer.java`) | — | — |
| Badge drawables next to the title | emoji status 24 dp; verification 17 dp; auto-delete timer item 34 dp; community item 14 dp (`ChatAvatarContainer.java`) | NOT FOUND | NOT FOUND |
| Forum topic icon | NOT FOUND (header avatar radius only, above) | NOT FOUND (not examined) | `.topic-header-icon` 2.125rem = 34 px, margin-right .625rem, margin-left .25rem (`MiddleHeader.scss`) |

### Unread count on the back button

| Client | Value |
|---|---|
| Android | NOT FOUND (no back-button unread badge in the `ChatActivity.java` grep) |
| Web K | `.back-unread-badge`: absolute, top −.25rem, inset-inline-end −.5rem; badge size `badge-20` = 1.25rem (20 px), padding .375rem, font .875rem bold (`_chatTopbar.scss`, `_badge.scss`, `topbar.ts` ~137 `createBadge('span', 20, 'primary')`). ⚠️ Hidden on desktop (`not-handhelds`) — shown only on the phone layout. |
| Web A | `.unread-count`: min-width 1.25rem, height 1rem, padding 0 .375rem, radius .625rem, font 12 px weight 500, top 0, right −.5rem; muted colour `--color-badge-muted`, `.active` uses `--color-primary` (`MiddleHeader.scss`) |

### Right-side buttons

| Order (Web K, `topbar.ts`) | Notes |
|---|---|
| call (phone), group call, group-call menu, search, log filters (admin log), more | "more" is `ButtonMenuToggle`, opens bottom-left, position padding top 7 px |

| Client | Notes |
|---|---|
| Android | glass mode ActionBar menu items, 48 dp each; the set differs per chat type (not enumerated here) |
| Web A | `size="smaller"` round 2.5rem; badge min 1rem, height 1rem, 12 px |
| Join / mute | Web K moved them into the composer plate (`topbar.ts`); Web K `.chat-join` height 2.25rem, font .875rem, padding 0 1.375rem (`_chatTopbar.scss`) |

### Status text rules

| Rule | Value / source |
|---|---|
| Online | Android: online while `status.expires > currentTime` (`messenger/LocaleController.java:2957`, path under `TMessagesProj/src/main/java/org/telegram/`). Web K/Web A: server-driven; the client prints "online". |
| Offline, Web K | under 60 s → "just now"; under 3600 s → "N min ago"; under 86400 s and same calendar day → "N hours ago"; otherwise "last seen at <date> <time>" (`components/wrappers/getUserStatusString.ts`) |
| Hidden last-seen kinds | Lately, WithinAWeek, WithinAMonth, ALongTimeAgo (both web clients: Web K `getUserStatusString.ts`, Web A `global/helpers/users.ts:77`) |
| Group subtitle | members + online count — NOT FOUND as numbers here (strings only) |
| Typing replaces the subtitle | Android: typing drawable set = typing dots, record, sending file, playing game, round-video, choosing sticker (`ChatAvatarContainer.java`); subtitle swap animation uses properties (.3f, 0, 320 ms, ease-out-quint) |

### Typing indicator

| Item | Android | Web K | Web A |
|---|---|---|---|
| Dots | three dots at x 3, 9, 15 dp (pitch 6 dp), y 8.5 dp in a chat / 9.3 dp in a private chat; drawable 18 dp (`TypingDotsDrawable.java`) | 6 px dots, margin 0 .5 px, cycle 0.6 s linear infinite (`_peerTyping.scss`) | animated ellipsis "…" 1rem wide, `steps(4,start)` 1 s infinite; RTL variant for ar/fa (`common/DotAnimation.scss`) |
| Per-dot timing | start delays 0 / 150 / 300 ms; scale 1.33 → 2.33 over 320 ms (decelerate), back over 320 ms, hold, reset at ≥ 800 ms; radius = scale × density | keyframes dotFirst/dotMiddle/dotLast: scale 0.667 → 1.0 in steps of 1/6 with opacity 0.8 → 1.0 in steps of .1 | — |
| Other typing icons | — | upload bar 13 × 5 px radius 2, anim 1 s ease-in-out; record dot 6 px blinking 1.25 s (opacity 1 ↔ .2); choosing-sticker eye 8 × 14 px, 1.8 s (`_peerTyping.scss`) | NOT FOUND |

### Connection-state subtitle

Android only: while the connection is not ready the subtitle shows one of WaitingForNetwork, Connecting, Updating, ConnectingToProxy, then the stored last subtitle comes back
(`ChatAvatarContainer.java` `updateCurrentConnectionState` ~1600). Web K / Web A: NOT FOUND in the header files read (the state shows in the chat-list header, see `04-*`).

### Bars under the header

| Bar | Android | Web K | Web A |
|---|---|---|---|
| Pinned message | 48 dp tall (`ChatActivity.java` ~12103). Line 3 × 48 dp at left margin 13; counter text 14 sp bold at (23, 7); name 14 sp bold top 7.3; message 14 sp top 25.3, right margin 44; image 32 × 32 at (22, 8), radius 2 dp; list button 36 × 48 at right 7; close/progress 36 × 48 at right 2; "pinned list" button height 28, top 10, right 14; progress 16 dp. Tap scrolls to the pinned message and cycles through the list. | container `--pinned-container-height` 3rem = 48 px; wrapper 2.75rem, padding .125rem .25rem, radius .5rem; item 2.5rem; accent bar 3 px × 2.5rem radius 3 px colour `--primary-color`, transition .25 s ease-in-out; thumbnail 2rem square radius .25rem; title/subtitle 14 px / 18 px (`_chatPinned.scss`) | pane height 3rem; message padding-left .75rem; text margin-top .125rem, margin-inline-start .375rem, max-width 15rem; media offset 2.625rem; text-transition height 1.125rem (`HeaderPinnedMessage.module.scss`). Navigation bar 2 px × 2.25rem radius 1 px, .25 s ease-in-out (`PinnedMessageNavigation.module.scss`) |
| Audio / call bar | frame 36 dp, title left margin 35, right 36 (`FragmentContextView`) | `--topbar-audio-height` 3rem; `--topbar-call-height` 1.5rem; call plate side button 44 px, item radius 28 px, transition 250 ms (`_chatPinned.scss`) | NOT FOUND |
| Pending join requests | 40 dp (`ChatActivity.java`) | plate 3rem, stacked avatars inset .25rem (2rem on handhelds) | NOT FOUND |
| Report spam / add contact | 44 dp tall, button text 14 sp bold, report-spam colour `text_RedBold` (`ChatActivity.java`) | NOT FOUND | `ChatReportPane.scss`: height auto, text padding .25rem .75rem .5rem, .875rem, centred; buttons `flex 1 1 50%` |
| Translate | 36 dp, text 14 dp, menu icon 30 × 30, right margin 7 (`ChatActivity.java`) | `.pinned-translation`: primary button icon 1.375rem, gap .375rem; plate 3rem | NOT FOUND |
| Others (Android) | restart-topic 48; business-bot 48; add-profile-picture 36; chat-with-admin 48 | `--pinned-fee-height` 4.625rem (paid-message bar); `--plates-gap` .5rem; pinned container padding .25rem; action button 2.5rem, radius half height, padding 0 1rem, bold | — |
| Floating plates stack (desktop) | n/a | `top: calc(var(--chat-topbar-height) + .5rem)`, gap 1 px, radius 24 px (`_chatTopbar.scss`) | `--middle-header-gap` .5rem (`styles/_variables.scss`) |
| Group call "join" bar | 36 dp frame (above, `FragmentContextView`) | pill button 2.5rem inside the call plate | NOT FOUND |

Colours (Android defaults, the classic light base; day/night themes load from external files, so per-theme values are NOT FOUND for Android; `ui/ActionBar/ThemeColors.java`):
subtitle `0xff79817e`; top-panel background `0xffffffff`; close `0xff818786`; line `0xff3fa8ef`; title `0xFF298ACF` (line 15 constant `TELEGRAM_COLOR_TEXT`); message `0xff767e7c`.

### Selection mode

| Client | Behaviour |
|---|---|
| Android | the header is replaced by an action mode: counter `AnimatedTextView` 18 dp bold, right padding 8, weight 1, left margin 85, right margin 5; text "N messages selected"; back button is a `BackDrawable` (`ChatActivity.java` ~10967) |
| Web K | NOT a header replacement: a bottom plate (`.selection-wrapper` in `.chat-input-plate`) with delete icon, "N selected" button (bold count `.selection-container-count`) and forward icon |
| Web A | a bottom floating pill, count centred in secondary colour (`MessageSelectToolbar.scss`) |

### Motion

| Item | Value |
|---|---|
| Web K standard easing | `cubic-bezier(.4,.0,.2,1)`; in 0.3 s, out 0.25 s (0.2 s / 0.15 s when reduced) (`scss/base.scss:65-81`) |
| Web A layer transition | 300 ms `cubic-bezier(0.33,1,0.68,1)` (iOS 650 ms `cubic-bezier(0.22,1,0.36,1)`); slide 300 ms `cubic-bezier(0.25,1,0.5,1)` (iOS 450 ms, android 350 ms `cubic-bezier(0.16,1,0.3,1)`); select 200 ms ease-out; pane radius 1.5rem (`styles/_variables.scss`) |
| Web A search-active | header content fades by opacity/visibility 200 ms ease-in-out (`MiddleHeader.scss`) |

## Behaviour (the rules Zaki copies)

1. The title row shows the chat name; under it ONE subtitle line. Priority: connection state (phone) > typing > online > last seen / member count.
2. Typing replaces the subtitle in place with the dots next to the verb; the dots loop forever until the typing state expires (the expiry timer is NOT FOUND in the files read).
3. A pinned message bar appears under the header; tapping it jumps to the message and, with several pins, steps to the next older pin on each tap; the accent bar splits into segments (one per pin).
4. Selection mode: on the phone the header turns into a counter with a back arrow; on the desktop the bottom plate takes over.
5. The back button on the phone carries the unread count of the OTHER chats; on the desktop it is hidden.

## NOT FOUND (do not invent)

- Android back-button unread badge numbers; Android title/subtitle numbers in the non-glass classic bar beyond those listed.
- Web K forum-topic header icon size; Web K/Web A report-spam, join-request and group-call bar heights where marked.
- Online/offline thresholds on the server; typing expiry.
- Per-theme (dark) colours of the Android bars.

## Zaki notes

- Arabic RTL: every inline offset above mirrors; the numbers do not change. The dots' wave direction in Web A has an RTL variant.
- Everything "call" (phone, group call) is `n/a for Zaki` until chat calls exist; the buttons keep their slots only when a feature exists.
- Colours come from the theme tokens (`AGENTS.md` Conventions), never from the hex values quoted here.
