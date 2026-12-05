# Transitions and animations: every one worth matching, with its curve

> Numbers only, from the three open-source clients read on 2026-12-05. Android = phone (dp = css px at 1x), Web K / Web A = desktop (px).
> Durations in ms. `(platform)` marks a value that is the Android platform default and is not written in the repository.
> `NOT FOUND` is an answer. Android paths are under `TMessagesProj/src/main/java/org/telegram/` (written `ui/…`); Web K and Web A paths under `src/`.
> Details of the gestures and menus that are only summarised here live in files 09, 10, 11 and 13; this file is the one place where the timings sit side by side.

## Sources

| Client | File | Contents |
|---|---|---|
| Android | `ui/Components/CubicBezierInterpolator.java`, `ui/Components/Easings.java` | the named curves |
| Android | `messenger/AndroidUtilities.java`, `me/vkryl/android/AnimatorUtils.java` | shared decelerate / accelerate / overshoot instances |
| Android | `ui/recyclerview/ChatListItemAnimator.java`, `ui/Components/DialogsItemAnimator.java` | message list and chat list insert / remove / move |
| Android | `ui/ActionBar/ActionBarLayout.java`, `ui/ActionBar/INavigationLayout.java`, `ui/ActionBar/AdjustPanLayoutHelper.java` | screen push / pop, theme switch, keyboard / panel slide |
| Android | `ui/Components/ChatActivityEnterView.java`, `ui/Components/TypingDotsDrawable.java`, `ui/Components/Reactions/ReactionsEffectOverlay.java` | send-button morph, typing dots, reaction burst |
| Android | `TMessagesProj/src/main/res/anim/*.xml` | the window animations |
| Web K | `scss/base.scss`, `config/transitions.ts`, `components/slider.ts`, `helpers/themeController.ts` | tokens, slide time, theme switch |
| Web K | `scss/partials/_chat.scss`, `_chatBubble.scss`, `_peerTyping.scss`, `_chatVariables.scss`, `components/chat/sendFlights.ts`, `components/chat/bubbleShape.ts` | send flight, bubble zoom, typing, input transitions |
| Web A | `styles/_variables.scss`, `config.ts`, `components/ui/Menu.scss`, `components/ui/RippleEffect.scss`, `components/middle/composer/SymbolMenu.scss`, `components/middle/MessageList.tsx` | tokens, menu, ripple, emoji panel, send animation time |

## Numbers

### Named curves (control points)

| Name | Android | Web K | Web A | Source refs |
|---|---|---|---|---|
| ease (`DEFAULT` on Android) | `DEFAULT` = cubic-bezier(.25, .1, .25, 1), the same numbers as the css `ease` keyword | `ease` keyword (e.g. `.15s ease`) | `ease` keyword (e.g. `0.2s ease`) | Android `ui/Components/CubicBezierInterpolator.java:11` |
| ease-out | `EASE_OUT` = cubic-bezier(0, 0, .58, 1) | n/a | n/a | Android `CubicBezierInterpolator.java:12` |
| ease-out quint | `EASE_OUT_QUINT` = cubic-bezier(.23, 1, .32, 1) | the x track of the send flight uses the same four numbers | n/a | Android `CubicBezierInterpolator.java:13`; Web K `components/chat/bubbleShape.ts:44` |
| ease-in | `EASE_IN` = cubic-bezier(.42, 0, 1, 1) | n/a | n/a | Android `CubicBezierInterpolator.java:14` |
| ease-in-out | `EASE_BOTH` = cubic-bezier(.42, 0, .58, 1) | n/a | `ease-in-out` keyword in places | Android `CubicBezierInterpolator.java:15` |
| ease-out back (overshoot) | `EASE_OUT_BACK` = cubic-bezier(.34, 1.56, .64, 1) | `--btn-corner-transition` uses the same numbers | go-down button transform uses the same numbers | Android `CubicBezierInterpolator.java:16`; Web K `scss/base.scss:90`; Web A `components/middle/FloatingActionButtons.module.scss:11` |
| easeOutQuad / easeInQuad (toast) | (.25, .46, .45, .94) / (.55, .085, .68, .53) | n/a | n/a | Android `ui/Components/Easings.java:12-13` |
| easeOutSine / easeInOutSine | (.39, .575, .565, 1) / (.445, .05, .55, .95) | n/a | n/a | Android `Easings.java:9-10` |
| chat list "default" (message move, keyboard, input growth) | cubic-bezier(.199195, .010645, .279209, .910254) | the y track of the send flight: (.1992, .0106, .2792, .9103) | n/a | Android `ui/recyclerview/ChatListItemAnimator.java:47-48`; Web K `bubbleShape.ts:45` |
| material standard | n/a | `--transition-standard-easing` = cubic-bezier(.4, 0, .2, 1) (also `--layer-transition`, `--btn-menu-transition`, `--popup-transition-function`) | menu: cubic-bezier(.2, 0, .2, 1) | Web K `scss/base.scss:65, 78, 81, 86`; Web A `components/ui/Menu.scss:50` |
| web layer / slide | n/a | n/a | `--layer-transition` cubic-bezier(.33, 1, .68, 1); `--slide-transition` cubic-bezier(.25, 1, .5, 1) | Web A `styles/_variables.scss:397-399` |
| platform decelerate / accelerate / overshoot | `DecelerateInterpolator`, `AccelerateInterpolator`, `OvershootInterpolator` instances with the platform default factors (decelerate 1.0 → 1−(1−t)², accelerate 1.0 → t², overshoot tension 2.0) (platform) | n/a | n/a | Android `messenger/AndroidUtilities.java:316-318`, `me/vkryl/android/AnimatorUtils.java:36` |
| JS power eases (scroll) | n/a | `1 − (1−t)^3.5` short, `1 − (1−t)^5` long | `1 − (1−t)^3.5` short, `1 − (1−t)^6` long | Web K `helpers/fastSmoothScroll.ts:436-442`; Web A `util/animateScroll.ts:288-294` |

### Master table: one row per animation

| Animation | Android | Web K | Web A | Source refs |
|---|---|---|---|---|
| Screen push (open chat / page) | new page fades 0 to 1 and slides in from 48 dp; **150 ms**, `DecelerateInterpolator` (platform) | layer: opacity + transform `--layer-transition` = **200 ms** cubic-bezier(.4, 0, .2, 1); tab slider `TRANSITION_TIME` **250 ms** | `--layer-transition` **300 ms** (.33, 1, .68, 1); iOS 650 ms (.22, 1, .36, 1); slide `--slide-transition` 300 ms (.25, 1, .5, 1), iOS 450, Android 350 (.16, 1, .3, 1) | Android `ui/ActionBar/ActionBarLayout.java:1948-1953, 1989-2011`; Web K `scss/base.scss:78`, `components/slider.ts:12`; Web A `styles/_variables.scss:397-425` |
| Screen pop | same 150 ms reversed | same | same | Android `ActionBarLayout.java:2012-2027` |
| Swipe-back commit / cancel | `max(200 / width x distance, 50)` ms / `max(320 / width x distance, 120)` ms | n/a | 300 ms ease-out-cubic (iOS edge swipe only) | Android `ActionBarLayout.java:1722-1741`; Web A `swipeController.ts:10-11` |
| Bubble appears (incoming / any insert) | alpha 0 to 1 and scale .9 to 1, **250 ms**, start delay up to 100 ms (top rows later: `(1 − bottom / list height) x 100`); the rows below move with the "chat list default" curve, **250 ms** | `.can-zoom-fade`: scale .8 to 1 and opacity, `--bubble-transition-in` = **300 ms** (200 ms reduced) standard curve, animation level 2 only | scroll to the new message with a 500 ms animation constant, scroll 300–600 ms (see file 13) | Android `ui/recyclerview/ChatListItemAnimator.java:1434-1435, 1510-1526, 1648-1650`; Web K `_chatBubble.scss:3604-3620`, `scss/base.scss:519`; Web A `components/middle/MessageList.tsx:224` |
| Bubble flies from the composer (send) | a sticker or a photo flies from its source to its place: **460 ms** `EASE_OUT_QUINT`; plain text uses the ordinary insert above | **300 ms** flight; x track (.23, 1, .32, 1), y track (.1992, .0106, .2792, .9103); bubble background in within 100 ms, text swap 80 / 100 ms, status 250 ms, reply quote 100 / 150 ms; list scroll uses the same 300 ms and y curve | send focus = `SCROLL_MAX_DURATION + ANIMATION_END_DELAY` = 700 ms for the scroll; message animation 500 ms | Android `ui/ChatActivity.java:39640-39662`; Web K `components/chat/sendFlights.ts:107-143`; Web A `MessageList.tsx:224, 228` |
| Item delete / insert in the chat list | delete and change **180 ms**, `DecelerateInterpolator` (platform); move = the RecyclerView default (platform, 250 ms) | NOT FOUND (list rows re-render; pinned reorder see file 10) | NOT FOUND | Android `ui/Components/DialogsItemAnimator.java:26, 48-49` |
| Chat list pin / reorder | the neighbours move with the dialogs animator above; the dragged row gets a page background while held | neighbours slide `--transition-standard-in` (300 ms), animation level 2 only | NOT FOUND | Android `DialogsActivity.java:2434-2438`; Web K `_sortable.scss:5-10` |
| Send button morph (send ↔ mic / video) | the leaving button scales to .1 and fades, the entering one grows in; **220 ms** `EASE_OUT_QUINT`; the attach row scales to .5 meanwhile | the send button transform `$input-transition-time` = **200 ms**; selection plate cross-fade half of it, **100 ms** | NOT FOUND | Android `ui/Components/ChatActivityEnterView.java:12525-12560, 12600-12640`; Web K `_chatVariables.scss:9-10`, `_chat.scss:520-540` |
| Input field growth (new line) | **250 ms** (the chat list default duration and curve) | NOT FOUND | NOT FOUND | Android `ChatActivityEnterView.java:4008-4010` |
| Keyboard / emoji panel slide | **250 ms**, chat list default curve (`keyboardDuration`, `keyboardInterpolator`) | `--esg-transition` = **200 ms** (.4, 0, .2, 1) | panel transform `--layer-transition` (300 ms (.33, 1, .68, 1)) | Android `ui/ActionBar/AdjustPanLayoutHelper.java:42-43`, `ChatActivityEnterView.java:17548-17549`; Web K `scss/base.scss:81-82`; Web A `components/middle/composer/SymbolMenu.scss:23` |
| Popup / context menu scale-in | box: back scale-Y 0 to 1 plus alpha over `150 + 16 x items` ms, items cascade with a 6 dp slide; no-reaction variant: alpha 150 ms and scale 95 % to 100 % 200 ms with overshoot, pivot bottom-right; window `popup_in` fade 150 ms accelerate; `scale_in` 150 ms from .5 | `.btn-menu`: opacity and scale .8 to 1, **200 ms** (.4, 0, .2, 1), origin = nearest corner; reduced level: fade only | opacity and transform **150 ms** (.2, 0, .2, 1), start scale **.85**; closing 200 ms ease-in; fast close 70 ms | Android `ui/Components/ActionBarPopupWindow.java:884-899`, `res/anim/popup_in.xml`, `scale_in.xml`, `popup_context_in.xml`; Web K `scss/partials/_button.scss:136-148`; Web A `components/ui/Menu.scss:25-26, 50-65` |
| Popup dismiss | **220 ms** for the message menu (150 ms default), slide 5 dp and fade | same transition reversed | 200 ms ease-in | Android `ui/ChatActivity.java:34002`, `ActionBarPopupWindow.java:69` |
| Dim behind a lifted bubble | alpha .2, **320 ms** `EASE_OUT_QUINT` | NOT FOUND | NOT FOUND | Android `ChatActivity.java:11481-11482` |
| Reaction bar enter | progress over **250 ms** with `OvershootInterpolator(0.5)`; each icon pops over 300 ms with overshoot | scale .8 to 1 with `--transition-standard-in` | picker: scale .8 to 1, 150 ms (.2, 0, .2, 1) (another variant of the same file starts at .5, not traced which) | Android `ui/Components/ReactionsContainerLayout.java:1532-1536, 2499-2507`; Web K `_button.scss:696-707`; Web A `components/middle/message/reactions/ReactionPicker.module.scss:14-33` |
| Reaction burst (effect) | the lottie effect runs its own length; the exit scales to 0 after a **1000 ms** hold over **150 ms**; the move variant 350 ms, the normal exit 220 ms | NOT FOUND | NOT FOUND | Android `ui/Components/Reactions/ReactionsEffectOverlay.java:469-470, 486` |
| Reply swipe | slide-back **180 ms** decelerate; icon springs 400 / 200 | **250 ms** standard curve (150 reduced) | 150 ms jump, 200 ms ease-out slide-back | see file 10 |
| Double-tap reaction | windows 220 ms | 300 ms | 200 ms | see file 10 |
| Page-down button show / hide | **280 ms** decelerate (platform), scale .7 to 1, rises 80 dp | fade `--layer-transition` **200 ms** | transform **250 ms** overshoot (.34, 1.56, .64, 1), opacity 200 ms | see file 13 |
| Floating date pill | alpha **150 ms** in and out, hide delay 500 ms | opacity **300 ms** ease | opacity **300 ms** ease | see file 13 |
| Jump to message | **300–1300 ms** `EASE_OUT_QUINT` (600 ms over shared views) | **250–600 ms** power curves | **300–600 ms** power curves | see file 13 |
| Message highlight | held 1000 ms, fades 300 ms | **2000 ms** linear flash (0, 1 at 25 %, 0) | 1500 ms hold | see file 13 |
| Selection checkbox and bubble slide | **200 ms** check; slide 35 dp with `EASE_OUT` in / `EASE_IN` out | `--transition-standard-in` (300 ms; 200 reduced) | `--select-transition` **200 ms** ease-out | see file 11 |
| Toast enter / exit | **255 ms** easeOutQuad / **175 ms** easeInQuad | fade 200–300 ms; the chat toast slides from behind the topbar with `--btn-menu-transition` (200 ms) | **150 ms** | see file 11 |
| Typing indicator | three dots, radius 1.33 dp to 2.33 dp and back: up **320 ms** decelerate, down **320 ms**, rest to **800 ms** per cycle; dots start 0 / 150 / 300 ms apart; glyph 18 dp wide, dots 6 dp apart | three 6 px dots (margin .5 px), **600 ms** linear infinite loop, scale .667 to 1 and opacity .8 to 1, three phase-shifted keyframes; reduced level keeps the loop | no dot loop in the stylesheets: an icon plus a text reveal mask (`--typing-draft-progress`) | Android `ui/Components/TypingDotsDrawable.java:27, 64-80, 124-126, 162`; Web K `scss/partials/_peerTyping.scss:17-34, 151-158`; Web A `components/common/TypingWrapper.module.scss:1-18` |
| Ripple / pressed | the platform ripple (platform); list-row press via selector drawables; Bulletin scales 2 % while pressed | `--ripple-duration` **700 ms** (400 ms on narrow layouts, start scale .27, end scale 2); menu item `:active` scale .96, 100 ms | **700 ms** `ripple-animation`; menu compact `:active` scale .98, 150 ms | Android `ui/Components/Bulletin.java:824`; Web K `scss/base.scss:159-166`; Web A `components/ui/RippleEffect.scss:40`, `MenuItem.scss:204-215` |
| Theme switch | default theme animation **200 ms**; a chat theme change **250 ms** | day/night: a circular clip-path reveal from the tap point using the View Transitions API, duration = 2 x the standard time = **600 ms** forward / **500 ms** back; the new wallpaper is awaited up to 500 ms; hard cap 2000 ms; without the API or at animation level 0 it is instant | NOT FOUND | Android `ui/ActionBar/INavigationLayout.java:402`, `ChatActivity.java:45065`; Web K `helpers/themeController.ts:34, 413, 440-516`, `config/transitions.ts:12-14` |
| Unread badge pop | NOT FOUND | in `--chatlist-badge-transition-in` **250 ms** cubic-bezier(.35, .35, .47, 1.34) (overshoot); out cubic-bezier(.35, .35, .7, 1) | NOT FOUND | Web K `scss/base.scss:91-92` |
| Pull-to-archive, folder swipe, row swipe | see file 10 | n/a | n/a | see file 10 |

### Web CSS tokens at a glance

| Token | Web K | Web A | Source refs |
|---|---|---|---|
| Standard in / out | `--transition-standard-in` = **300 ms**, `-out` = **250 ms** (reduced level: 200 / 150), curve (.4, 0, .2, 1) | n/a | Web K `scss/base.scss:65-67, 507-518` |
| Layer | `--layer-transition` 200 ms (.4, 0, .2, 1) | 300 ms (.33, 1, .68, 1); `--layer-transition-behind` the same; iOS 650 ms | Web K `base.scss:78`; Web A `_variables.scss:397-398, 419-420` |
| Slide | `--slide-header-transition` 400 ms ease-in-out; `--tabs-transition` 200 ms ease-in-out; `--pm-transition` 200 ms ease-in-out | `--slide-transition` 300 ms (.25, 1, .5, 1); `--top-stack-transition` 450 ms | Web K `base.scss:77-80`; Web A `_variables.scss:399-400` |
| Menu | `--btn-menu-transition` 200 ms (.4, 0, .2, 1) | menu 150 ms (.2, 0, .2, 1) | Web K `base.scss:81`; Web A `Menu.scss:50` |
| Popup | `--popup-transition` = **150 ms** (.4, 0, .2, 1) | modal: NOT READ | Web K `base.scss:86-89` |
| Input | `--input-transition` 200 ms ease-out; `--input-placeholder-transition` 150 ms ease-out | `--select-transition` 200 ms ease-out; `--chat-transform-transition` 200 ms ease-out | Web K `base.scss:83-84`; Web A `_variables.scss:402-403` |
| Corner button | `--btn-corner-transition` 200 ms (.34, 1.56, .64, 1) | n/a | Web K `base.scss:90` |
| Ripple | `--ripple-duration` 700 ms | 700 ms | Web K `base.scss:159`; Web A `RippleEffect.scss:40` |
| End delay | n/a | `ANIMATION_END_DELAY` 100 ms; `SLIDE_TRANSITION_DURATION` 450 ms; `MENU_TRANSITION_DURATION` 200 ms | Web A `config.ts:262, 325-326` |

### Reduced motion levels

| Level | Android | Web K | Web A | Source refs |
|---|---|---|---|---|
| 2 (full) | animations on (setting `view_animations`, plus per-feature switches) | everything above | `ANIMATION_LEVEL_MAX` | Android `ui/ChatActivity.java:6597`; Web A `config.ts:155` |
| 1 (reduced) | NOT FOUND as a level | movement becomes fade or in-place growth; standard times shorten to 200 / 150; ripple 400 ms; the activity indicators keep looping | `ANIMATION_LEVEL_MED`, the default | Web K `scss/base.scss:507-522`, `_peerTyping.scss:34-47`; Web A `config.ts:154, 156` |
| 0 (none) | the item animator is not installed | transitions removed (`animation-level(0)` blocks set `transition: none`), the dots stand still | `ANIMATION_LEVEL_MIN` | Android `ChatActivity.java:6597-6599`; Web K `_chat.scss:1675-1690` |

## Behaviour

- One shared vocabulary on the phone: almost every Android animation is one of `EASE_OUT_QUINT` (long moves: dim, jump, send, panels) or a decelerate (short pops and slides); the chat list default curve (.199, .011, .279, .910) is the one shared by message moves, the keyboard / panel slide and the input growth, so the composer and the list move together (`ChatListItemAnimator.java:47-48`, `AdjustPanLayoutHelper.java:42-43`).
- The desktop web clients use one material curve for nearly everything (.4, 0, .2, 1) at 150–300 ms (Web K) and the heavier "out" curves (.33, 1, .68, 1), (.25, 1, .5, 1) at 300 ms (Web A).
- Web K deliberately mirrors the iOS send animation with a two-track curve (x and y have different curves), the same y numbers Android uses for its list default (`sendFlights.ts:107-143`, `bubbleShape.ts:44-45`).
- Entering motion is longer than leaving motion on every client: toast 255 / 175 ms (Android), `--transition-standard-in` 300 vs `-out` 250 (Web K), menu 150 vs 200 closing (Web A, the exception).
- An animation that needs the data it animates (the wallpaper in the theme reveal, the images in a send flight) waits for it with a cap, never forever (Web K `themeController.ts:440-460`, `sendFlights.ts:100-143`).

## Open questions / NOT FOUND

- Android: the platform ripple timing, the dialog window enter / exit (a theme style, not an anim file in this snapshot), the dialog list move duration (RecyclerView default, not set in the repository), the day/night toggle's circular reveal duration (only the 200 ms default of `ThemeAnimationSettings` was found), the badge pop of the dialog row.
- Web K: the reaction burst, the modal popup enter beyond `--popup-transition`, the chat-list row reorder timing outside the pinned-drag case.
- Web A: the send-button morph, the theme switch, the typing dot loop (it uses an icon), the reaction burst, the chat-list reorder.
- Platform facts not in the repos: Android interpolator formulas (decelerate / accelerate / overshoot defaults), the 60 or 120 Hz frame time the Android timers assume (they step by a 16 ms reference frame, e.g. `ActionBarLayout.java` 18 ms cap, `ReactionsEffectOverlay.java:470`).
- Lottie / animated sticker assets (reaction effects, send animations of stickers, mic and lock animations) are server- or asset-driven: their duration is the file's, and none are copied here.
