# 10 — Gestures: swipe to reply, swipe back, swipe on a chat row, pull to archive, folder swipe, double-tap, reorder pinned

> Numbers only, own words. Android = `DrKLO/Telegram`; Web K = `morethanwords/tweb`; Web A = `Ajaxy/telegram-tt` (snapshot of 2026-12-05).
> Android java files are under `TMessagesProj/src/main/java/org/telegram/ui/`; `res/` is `TMessagesProj/src/main/res/`.
> **"cm" thresholds** (`AndroidUtilities.getPixelsInCM(0.4f, true)`) are physical: 0.4 cm = 0.4 / 2.54 inch = 0.157 inch; at Android's 160 dp per inch that is **about 25.2 dp** on every density (derived arithmetic, `AndroidUtilities.java:3031-3033` computes `cm / 2.54 * xdpi`). 0.3 cm is about 18.9 dp.
> Velocities are px per second (`VelocityTracker.computeCurrentVelocity(1000)`), i.e. device pixels, so they scale with density: 3500 px/s = about 1333 dp/s on a 2.625-density phone.
> Platform constants that are NOT in these repos (androidx spring stiffness, `DecelerateInterpolator` default factor) are marked "(platform)" and not verified here.

## Sources

| Client | File | What is in it |
|---|---|---|
| Android | `ui/ChatActivity.java:4708-4745, 4890-5075, 5145-5260, 5370-5410` | swipe-to-reply: tracking, thresholds, springs, reply button drawing, release animation |
| Android | `ui/ActionBar/ActionBarLayout.java:1536-1625, 1676-1790, 1286-1325, 1927-2030` | swipe back (any screen incl. chat), shadow, dim, durations; push/pop animation |
| Android | `ui/ChatActivity.java:38509-38530` | when swipe back from a chat is allowed |
| Android | `ui/DialogsActivity.java:2412-2560, 2668-2705` | swipe on a chat-list row (`ItemTouchHelper` callback): flags, 0.45 threshold, escape velocity |
| Android | `ui/Cells/DialogCell.java:3826-3860, 3911-4090, 4999-5025` | the revealed action strip: colours, icon position, reveal circle, haptics |
| Android | `ui/Components/SwipeGestureSettingsView.java` | the five/six row-swipe actions and their colour keys |
| Android | `messenger/SharedConfig.java:1567-1578` | default row-swipe action |
| Android | `ui/DialogsActivity.java:1425-1545, 736-739` | swipe between folders (view pages), thresholds, duration |
| Android | `ui/DialogsActivity.java:2256-2300, 4196-4275`, `ui/Components/PullForegroundDrawable.java` | pull down to reveal archive |
| Android | `ui/ChatActivity.java:1969-2045`, `ui/Components/GestureDetectorFixDoubleTap.java:27-28, 419` | double-tap reaction |
| Android | `ui/DialogsActivity.java:2412-2470, 4419-4420` | pinned chats drag-reorder (`ItemTouchHelper`) |
| Web K | `src/components/chat/bubbles.ts:2138-2330` | swipe-to-reply (touch + trackpad wheel) |
| Web K | `src/scss/partials/_chatBubble.scss:195-210, 344-385` | reply icon geometry and slide-back transition |
| Web K | `src/helpers/dom/handleHorizontalSwipe.ts`, `handleTabSwipe.ts` | axis decision, tab-swipe 50 px |
| Web K | `src/components/dialogsPinnedReorder.ts`, `src/helpers/dom/sortable.ts:20-31` | drag-reorder pinned chats |
| Web K | `src/components/chat/messageTap.ts:4-6` | touch double-tap constants |
| Web A | `src/components/middle/message/hooks/useOuterHandlers.ts:19-27, 200-262`, `Message.scss:75-77`, `MessageList.scss:146-153` | swipe-to-reply |
| Web A | `src/util/captureEvents.ts:75-82, 326-355`, `src/util/swipeController.ts:10-31, 120-160` | swipe thresholds, controlled (iOS) swipe, inertia |
| Web A | `src/components/left/main/ChatFolders.tsx:165-176`, `ForumPanel.tsx:219` | swipe between folders / close forum panel |

## Numbers

### Swipe to reply on a message

| Property | Android (dp unless noted) | Web K (px) | Web A (px) | Source |
|---|---|---|---|---|
| Direction | swipe the bubble toward the start of the line (leftward; `dx` clamped to `[-80, 0]`) | toward the line start (leftward, rightward in RTL) | leftward (`SwipeDirection.Left`) | Android `ChatActivity.java:5179`; Web K `bubbles.ts:2158-2161`; Web A `useOuterHandlers.ts:222-223` |
| Recognition start | horizontal travel `>= 0.4 cm` (about 25.2 dp) AND `|dx| / 3 > dy` (angle test, within about 18 degrees of horizontal) AND list idle (not scrolling); a cancel event is sent to the cell so a pending long press dies | axis decided on the first move: `|dy| > 20` cancels at once (scroll wins); otherwise the larger delta wins; hold = no extra delay | `swipeThreshold` default **20 px**, axis = larger of x/y, once vertical it never turns horizontal | Android `ChatActivity.java:5181`; Web K `handleHorizontalSwipe.ts:25-39`; Web A `captureEvents.ts:80, 326-354` |
| Max drag (bubble translation) | **80** (hard clamp, 1:1 with the finger, no rubber band) | **64** (`MAX = 64`, clamp, 1:1) | fixed jump: **-40** (`translateX(-2.5rem)` when swiped; own messages translate the content wrapper by `-2.5rem`) — no follow-the-finger distance | Android `ChatActivity.java:5179`; Web K `bubbles.ts:2210, 2252`; Web A `Message.scss:75-77`, `MessageList.scss:146-153` |
| Reply threshold (release at or beyond = reply) | **50** (`Math.abs(translationX) >= dp(50)`) | **48** (`replyAfter = MAX * .75`) | any left swipe that began (no distance beyond the recognition 20 px) — release replies | Android `ChatActivity.java:5214-5219`; Web K `bubbles.ts:2211, 2251`; Web A `useOuterHandlers.ts:233-255` |
| Haptic | when `|dx| >= 50` first reached: `HapticFeedbackConstants.KEYBOARD_TAP` with `FLAG_IGNORE_GLOBAL_SETTING`, once per swipe (flag resets if the finger goes back under 50) | NOT FOUND | NOT FOUND | Android `ChatActivity.java:5190-5198` |
| Resistance curve | none: offset = finger delta, clamped (no easing) | none, clamped | n/a | as above |
| Reply icon: shape | filled circle, **32 dp diameter** (radius 16), the chat "service bubble" colour (`chatActionBackground`), + the reply glyph on top | circle **38 px** (`--message-beside-button-size: 2.375rem`), colour `--message-highlighting-color`, glyph white, font-size 18 | NOT FOUND (no icon; the bubble just shifts) | Android `ChatActivity.java:4960-5002`; Web K `_chatBubble.scss:351-364`, `base.scss:94-95` |
| Icon position | centre at `x = listWidth + translationX` (own messages: `translationX * 0.5`), y = vertical centre of the row; i.e. it rides in the gap that opens up at the screen edge | absolute, vertically centred, `inset-inline-end: -46px` (`calc((38 + 8) * -1)`), so 8 px gap from the bubble, moves with the bubble | n/a | Android `ChatActivity.java:4950-4953`; Web K `base.scss:94-95`, `_chatBubble.scss:353-356` |
| Icon appears | visible when `translationX <= -20 dp`; visibility spring 0 to 1 | `opacity = min(1, xDiff / 48)` follows the finger; the scale-in `scale(.6)` to 1 flips when `xDiff >= 48` (`.is-visible`), `.1s ease-in-out` (full animation level only) | n/a | Android `ChatActivity.java:4940-4948`; Web K `bubbles.ts:2250-2256`, `_chatBubble.scss:366-372` |
| Progress ring | between 20 and 50 dp of travel an arc fills clockwise from the top: `progress = clamp((-tx - 20) / 30, 0, 1)`, stroke **2 dp**, same colour as the bubble; at progress 1 the ring is replaced by a filled disc | none | n/a | Android `ChatActivity.java:4924-4930, 4754, 4971-4976` |
| Fill / pop of the disc | disc fill alpha `0.6 * progress`, base disc alpha `0.4`; when progress reaches 1 a spring (stiffness **400**, damping ratio `MEDIUM_BOUNCY` = 0.5) runs the disc scale and an outer expanding ring (stiffness **200**, damping `NO_BOUNCY` = 1, ring radius 16 to 32 dp, stroke thins to 0); visibility spring stiffness `STIFFNESS_MEDIUM` (platform, 1500), damping `NO_BOUNCY`; spring range 0..2000 | none | n/a | Android `ChatActivity.java:4716-4745, 4985-5035` |
| Release: slide-back | linear countdown of `dt / 180` through a `DecelerateInterpolator` (platform): **180 ms** back to 0 | transition class `.is-gesturing-reply` removed with `--transition-standard-out` = **250 ms** `cubic-bezier(.4, 0, .2, 1)` (150 ms at reduced animation level); `SetTransition` duration constant 250 | `translate` transition `.2s ease` on own messages; `transform var(--select-transition)` = 200 ms ease-out on others; timer keeps the swipe state `max(0, 150 - elapsed)` ms (`SWIPE_ANIMATION_DURATION = 150`) | Android `ChatActivity.java:5375-5395`; Web K `bubbles.ts:2231-2237, 2269-2274`, `base.scss:66-67`; Web A `useOuterHandlers.ts:20, 252`, `MessageList.scss:143-145`, `_variables.scss:402` |
| Icon fade-out on release | n/a (disc scales out with the springs) | opacity to 0 with `--transition-standard-out` | n/a | Web K `_chatBubble.scss:378-383` |
| Group avatar | moves with the bubble in Web K (`swipeAvatar` gets the same transform) | yes | `> .Avatar` has its own `transform` transition (`--select-transition`) | Web K `bubbles.ts:2224-2236, 2257-2262` |
| Trackpad (desktop) | n/a | two-finger horizontal wheel: `SCALE = 0.25`, gesture ends after **75 ms** of silence; inertia heuristics (8 decaying events, 0.7 peak ratio, min peak 12, 1.2 re-accel ratio) | n/a | Web K `bubbles.ts:2314-2330` |
| Desktop (mouse) | n/a | no swipe: **double-click** a bubble to reply | n/a | Web K `bubbles.ts:2120-2135` |

### Swipe back from a chat (Android: any screen; web: not built)

| Property | Android | Web K | Web A | Source |
|---|---|---|---|---|
| Start zone | whole screen width (NO edge-only zone); blocked while a bottom sheet is open, over a horizontally scrolling child (`findScrollingChild`), when the chat says no (search results list visible, forwarding preview, topics panel gesture, quick-share overlay) | NOT FOUND (no swipe-back handler in the files read; mobile layout uses layer transitions, `.2s` `--layer-transition`) | iOS only, left column: `IOS_SCREEN_EDGE_THRESHOLD = 20` px near the screen edges are IGNORED (they belong to the browser's own back swipe) | Android `ActionBarLayout.java:570-572, 1550`, `ChatActivity.java:38509-38530`; Web K `base.scss:67 --layer-transition`; Web A `captureEvents.ts:75, 168-172` |
| Recognition | `dx >= 0.4 cm` (about 25.2 dp) AND `|dx| / 3 > dy`; or a fling with `velX >= 3500` px/s and `velX > |velY|` at release | n/a | `swipeThreshold: 10` px | Android `ActionBarLayout.java:1550, 1588-1594`; Web A `swipeController.ts:31` |
| Follow | the chat page translates 1:1 with the finger (`dx`); the screen below is NOT moved (no parallax in this version; only clipped, see below) | n/a | animation `currentTime` is scrubbed with the finger (progress = drag / distance) | Android `ActionBarLayout.java:1570-1571`; Web A `swipeController.ts:92-110` |
| Commit rule | cancel if `x < width / 3` AND not a strong right fling (`velX >= 3500` px/s and mostly horizontal); otherwise the page leaves. Predictive-back (Android 14+) variant: cancel if `x < 28 dp` (`dp(56) / 2`) or `velX < -1000` (fling back), otherwise commit | n/a | commit unless the last movement direction was backward | Android `ActionBarLayout.java:1600`; Web A `swipeController.ts:114-118` |
| Duration, leaving | `max(200 / width * remainingDistance, 50)` ms (predictive: min 380 ms, `EASE_OUT_QUINT`) | n/a | 300 ms, `easeOutCubic` (`INERTIA_DURATION = 300`) | Android `ActionBarLayout.java:1722-1731`; Web A `swipeController.ts:10-11, 133-140` |
| Duration, cancelling | `max(320 / width * distance, 120)` ms (predictive: min 320 ms, `EASE_OUT_QUINT`); interpolator = platform default of the object animators | n/a | same 300 ms (`INERTIA_DURATION`) | Android `ActionBarLayout.java:1734-1741`; Web A `swipeController.ts:133-140` |
| Predictive-back drag range | `translationX = dx / width * 5 * 56 dp` = at most 280 dp of movement scaled by progress; system gesture drag is `56 dp * StandardDecelerate(t)` | n/a | n/a | Android `ActionBarLayout.java:1568-1569, 1684` |
| Edge shadow | `layer_shadow` drawable drawn on the left edge of the moving page, alpha = `clamp(255 * (width - translationX) / 20 dp)` (full for the first 20 dp from the right edge, fading) — only below Android 12 or in sheets; the shadow image width not read (WebP, intrinsic) | n/a | n/a | Android `ActionBarLayout.java:1294-1312` |
| Dim of the screen below | black scrim, alpha `120 * clamp((width - translationX) / width, 0, 0.8)` of 255: about **0.376 opacity at the start** (96/255), 0 when the page is gone | n/a | n/a | Android `ActionBarLayout.java:1316-1318` |
| Parallax of the screen below | NOT FOUND for the drag (the back page stays at translation 0; `containerViewBack.setTranslationX(dp(48) * interpolated)` is used only for the pop animation without a drag, below) | n/a | n/a | Android `ActionBarLayout.java:1464, 2025` |

### Push / pop of a screen (open chat, back button)

| Property | Android | Web K | Web A | Source |
|---|---|---|---|---|
| Open (push) | new page: alpha 0 to 1 and `translationX` from **48 dp** to 0; frame time capped at 18 ms; progress step `dt / 150`, so **150 ms**; `DecelerateInterpolator` (platform) | mobile layer: opacity + transform `var(--layer-transition)` = `.2s cubic-bezier(.4, .0, .2, 1)` (`_chat.scss:1495, 1643-1657`) | NOT READ here (Transition.tsx, see `16-...`) | Android `ActionBarLayout.java:1948-1953, 1989-2011, 2335-2345`; Web K `base.scss:67` |
| Close (pop without drag) | leaving page: alpha 1 to 0, `translationX` 0 to **48 dp**, same 150 ms | as above | | Android `ActionBarLayout.java:2012-2027` |
| Preview (peek) variant (long-press preview of a chat) | 190 ms, `OvershootInterpolator` open / `EASE_OUT_QUINT` close, scale 0.7 to 1, rises 40 dp, preview dim alpha up to `0x2e` (46/255 = 0.18) | n/a | n/a | Android `ActionBarLayout.java:1948, 1982-1990, 1995-2006` |

### Swipe on a chat-list row

| Property | Android (dp) | Web K | Web A | Source |
|---|---|---|---|---|
| Existence | yes: ONE configurable action revealed by swiping LEFT (toward the start; RTL mirrored by `convertToAbsoluteDirection`); only the user's chosen action, no multi-button strip | NOT FOUND (no row swipe actions; rows have a context menu) | NOT FOUND (no row swipe; context menu) | Android `DialogsActivity.java:2412-2470`; web: grep of `swipe` in dialog list files found nothing |
| Actions (user setting) | pin (0), mark read (1), archive (2), mute (3), delete (4), move to folder (5). Default: **folder** if the account has folders, else **archive** | n/a | n/a | Android `SwipeGestureSettingsView.java:31-36`, `SharedConfig.java:1567-1578` |
| Commit threshold | swipe distance `0.45` of the row width (`getSwipeThreshold = 0.45f`) | n/a | n/a | Android `DialogsActivity.java:2685-2688` |
| Fling | escape velocity **3500** px/s (a fast fling commits even below 0.45); velocity threshold `Float.MAX_VALUE` (turns the default fling shortcut off) | n/a | n/a | Android `DialogsActivity.java:2690-2698` |
| Cancel animation | **200 ms** (`ANIMATION_TYPE_SWIPE_CANCEL`) | n/a | n/a | Android `DialogsActivity.java:2668-2672` |
| Revealed strip | solid colour fills from the screen's right edge to the row's moving edge (+8 dp overlap: `tx - dp(8)`); background colour key `chats_archiveBackground` for pin/read/archive/mute, `dialogSwipeRemove` for delete, `chats_archivePinBackground` for folders; archive-hide/unhide rows use `chats_archivePinBackground` + `chats_archiveBackground` swapped | n/a | n/a | Android `SwipeGestureSettingsView.java:74-79`, `DialogCell.java:4003-4009` |
| Colour values | theme keys; hex values live in the theme files (see `01-colors-themes.md`) | n/a | n/a | — |
| Icon | Lottie, **28 dp** square in the settings preview; in the cell the glyph is centred at **43 dp from the right edge** (`drawableX = width - dp(43) - iconWidth / 2`), vertically at `(rowHeight - 52 dp) / 2` | n/a | n/a | Android `SwipeGestureSettingsView.java:315`, `DialogCell.java:4030-4032` |
| Label | below the icon, centred on the same x (43 dp from the right), top = icon top + **36 dp** (`52 - 16`), width max 80 dp (82 dp if it wraps to two lines, font smaller), 2-line labels shift up 4 dp | n/a | n/a | Android `DialogCell.java:4066-4079` |
| Icon animation start | the Lottie starts when the row has moved more than **43 dp** | n/a | n/a | Android `DialogCell.java:4009-4014` |
| Reveal (commit state) | when `|translationX| >= 0.45 * rowWidth` the strip's colour is replaced by a circular reveal from the icon centre in the `revealBackgroundColor`, radius up to the distance to the bottom-left corner of the strip, driven by `accelerateInterpolator(currentRevealProgress)`; progress +16/300 per frame (**300 ms**, ref frame 16 ms); the icon bounces by `BounceInterpolator`, scale `1 + bounce(t)`, bounce +16/170 per frame (**170 ms**) | n/a | n/a | Android `DialogCell.java:3849-3855, 4027-4057, 4999-5025` |
| Haptic | `KEYBOARD_TAP` with `FLAG_IGNORE_GLOBAL_SETTING` when the row crosses the 0.45 line in either direction | n/a | n/a | Android `DialogCell.java:3851-3858` |
| Row also gets | after commit the row is removed with the dialogs item animator; a "undo" bulletin follows (see `11-...`) | n/a | n/a | Android `DialogsActivity.java:2545-2640` |

### Pull down on the chat list to reveal archive

| Property | Android | Web K | Web A | Source |
|---|---|---|---|---|
| Existence | yes, only when the archive row is hidden at the top (`ARCHIVE_ITEM_STATE_HIDDEN`) | NOT FOUND (archive is a menu entry / folder tab) | NOT FOUND | Android `DialogsActivity.java:720-722, 2256-2300`; web: no pull handler found |
| Max overscroll | **72 dp** (`getMaxOverscroll`) | n/a | n/a | Android `PullForegroundDrawable.java:187` |
| Snap height | the archive row (70 dp, or 76 in three-line mode) times **0.85** (`SNAP_HEIGHT`): releasing with less than that revealed, or in under **200 ms** (`minPullingTime`), snaps the row back hidden | n/a | n/a | Android `PullForegroundDrawable.java:35, 39`, `DialogsActivity.java:2265-2270` |
| Parallax of the pull | the list translates with resistance: start factor **0.45**, end factor **0.25** (`startPullParallax/endPullParallax`); over-scroll accumulates `dy * 0.2 * (1 - offset/72dp)` (`startPullOverScroll = 0.2`) | n/a | n/a | Android `PullForegroundDrawable.java:36-38`, `DialogsActivity.java:4258-4264` |
| Haptic | `KEYBOARD_TAP` (ignore global setting) once when the pull crosses the release point | n/a | n/a | Android `DialogsActivity.java:2276-2281, 4250-4254` |
| Snap-back animation | `EASE_OUT_QUINT` = `cubic-bezier(.23, 1, .32, 1)`; scroll snap uses the same; offset animator duration `max(100, 350 - 120 * offset/72dp)` ms | n/a | n/a | Android `DialogsActivity.java:2268-2269, 2294-2302` |
| Foreground animation | text/arrow swap 170 ms linear; arrow rotation 250 ms `EASE_BOTH` = `cubic-bezier(.42, 0, .58, 1)`; accent reveal in/out 230 ms accelerate; text int animator 150 ms linear; out 250 ms `EASE_OUT_QUINT`; bounce in 150 ms / out 135 ms `EASE_BOTH`; the avatar circle is 18 dp diameter (radius 9), 28 dp start padding, 8 dp small margin | n/a | n/a | Android `PullForegroundDrawable.java:235-238, 460-461, 478-479, 504-525, 541-542, 584-585, 596-609` |

### Swipe between folders / tabs

| Property | Android | Web K | Web A | Source |
|---|---|---|---|---|
| Start | horizontal travel `>= 0.3 cm` (about 18.9 dp) AND larger than vertical; or a fling `|velX| >= 3000` px/s and mostly horizontal | `|xDiff| > 50` px along the line (tabs) | direction from `captureEvents` (default `swipeThreshold` 20 px); left = next folder, right = previous | Android `DialogsActivity.java:1436-1440, 1468`; Web K `handleTabSwipe.ts:18-25`; Web A `ChatFolders.tsx:165-176`, `captureEvents.ts:80` |
| Follow | both pages translate 1:1 with the finger; the tab strip shows progress `|dx| / width` | NOT READ (handler fires once) | n/a | Android `DialogsActivity.java:1441-1455` |
| Commit rule | cancel if `|x| < width / 3` AND not a fast fling (`|velX| >= 3500` and mostly horizontal); when already past the middle with velocity above 1500 the fling direction decides | per fire | n/a | Android `DialogsActivity.java:1480-1493` |
| Duration | `4 * round(1000 * distance / |velX|)` clamped to **150..600 ms** with `distance = width/2 + width/2 * distanceInfluence(ratio)`; zero velocity: `(delta + 1) * 100` ms; interpolator = a quintic ease-out `t5 + 1` of `t-1` | n/a | n/a | Android `DialogsActivity.java:1527-1541, 736-739` |
| Locked folder | at more than **0.3** of the width the gesture is cancelled and the limit sheet opens after 200 ms | n/a | n/a | Android `DialogsActivity.java:1449-1456` |

### Double-tap to react

| Property | Android | Web K | Web A | Source |
|---|---|---|---|---|
| Window between taps | **220 ms** (`DOUBLE_TAP_TIMEOUT = 220`); the first tap waits only when the cell reports a double-tap action (`hasDoubleTap`) | **300 ms**, slop **24 px** (touch only; mouse: double-click = reply) | **200 ms** (`QUICK_REACTION_DOUBLE_TAP_DELAY`) | Android `GestureDetectorFixDoubleTap.java:28, 419`; Web K `messageTap.ts:5-6`; Web A `useOuterHandlers.ts:21` |
| Reaction used | the user's chosen "quick reaction" setting (`getDoubleTapReaction`); available only if the chat allows that reaction; off in secret chats, scheduled, previews | the chat's quick reaction (`getQuickReaction`, looked up per message; not in Saved Messages / logs / selection mode); first tap waits 300 ms only where one exists | quick reaction (hover button too: area 3 rem wide x 1 rem high around it, 28 px glyph, appears 200 ms after hover, `scale(.7)` to 1) | Android `ChatActivity.java:1969-2045`; Web K `contextMenu.ts:442-492`; Web A `useOuterHandlers.ts:22-23`, `Message.scss:107-135` |

### Drag to reorder pinned chats

| Property | Android | Web K | Web A | Source |
|---|---|---|---|---|
| How it starts | in selection mode (long-press a pinned chat to select, then drag it: `ItemTouchHelper` vertical drag; default long-press-drag of the helper (platform)); only rows that are pinned can be moved, not the archive row, not in the unread filter | desktop: pointer travel of **8 px** (`DRAG_SLACK`) in selection mode; touch: long press first, then threshold 0 | NOT FOUND for the chat list (a drag component exists for folders/usernames settings only) | Android `DialogsActivity.java:2428-2447`; Web K `dialogsPinnedReorder.ts:1-12`, `sortable.ts:20-30` |
| Move animation | the dragged row gets its page background while dragged; neighbours move with the dialogs item animator (duration in `DialogsItemAnimator`, NOT READ) | neighbours slide with `--transition-standard-in` (300 ms, 200 reduced), only at animation level 2; after drop 250 ms pause before the model re-render | n/a | Android `DialogsActivity.java:2434-2438`; Web K `_sortable.scss:5-10`, `sortable.ts:467-476` |
| Cancel-swipe animation duration when released | 200 ms (cancel); drag-release uses the helper default (platform) | n/a | n/a | Android `DialogsActivity.java:2668-2672` |

## Behaviour

- **Gesture arbitration (Android reply swipe)**: tracking begins on `ACTION_DOWN` over a message cell; a cancel is fed to the cell and the list's own scroll is disabled (`setCanScrollVertically(false)`) the instant the 0.4 cm / 1:3 test passes; the swipe is dropped for service/failed/ephemeral-own messages, in forum topics where sending is not allowed, during text selection, in some chat modes (`ChatActivity.java:5156-5172`). On release: reply if the current offset is at least 50 dp and the action was not a cancel; if the chat cannot be written to, the reply opens the forward-picker "reply to another chat" instead (`5216-5238`).
- **Gesture arbitration (Web K)**: `handleHorizontalSwipe` decides the axis from the first move; vertical beyond 20 px yields to scrolling; the context-menu long-press is cancelled during a reply swipe (`cancelContextMenuOpening`). Replies are blocked for pinned view, selection mode, service/sending bubbles, rich tables, paging slideshows, widgets (`bubbles.ts:2142-2150`).
- **Web A** only detects left swipes and rewards any detected swipe: release triggers reply; the pending swipe state is unmarked after at least 150 ms. Swipe is off while selecting, when the menu is open, or when replying is not allowed.
- **Swipe-back (Android)**: while tracking, the keyboard is hidden; chat's `isSwipeBackEnabled` is false while a forwarding preview or the topics side panel holds the gesture. The page underneath is drawn clipped to the area the moving page uncovered (`clipRight = translationX + 1 dp`) and dimmed (above). When released as "leave", the dim and shadow finish with the same animator.
- **Row swipe (Android)**: the strip colour appears at the first pixel; the label/icon wait until 43 dp of travel; crossing 0.45 of the width flips the strip to the "reveal" colour with a circular wipe and a haptic tick; releasing below the line animates back in 200 ms; releasing beyond it (or a fling above 3500 px/s) runs the action and removes the row with the list item animator.
- **Archive pull**: only valid while the first visible row is the (hidden) archive row; the pull is damped (0.45 down to 0.25 parallax), crossing 85 percent of the row height flips the label from "pull" to "release" (`endText = pullProgress > SNAP_HEIGHT`, `PullForegroundDrawable.java:446`) with a haptic; letting go either snaps back (350 ms-ish ease-out) or reveals the archive row and scrolls it into place.
- **Folder swipe (Android)**: overshoot beyond the first/last folder is not allowed (no wrap); a locked folder shakes the tab.
- **Double tap** (Android): the first tap's click is delayed up to 220 ms only on cells that have a quick reaction; the reaction animation starts at the touch point (`selectReaction(..., x, y, fromDoubleTap=true)`).

## Open questions / NOT FOUND

- Android: swipe-to-reply icon glyph size (the drawable's own size) and the `chatActionBackground` colour per theme: NOT READ (resources / theme files).
- Android `layer_shadow` width and gradient: binary WebP, NOT READ. Platform values: `DecelerateInterpolator` factor 1.0, `STIFFNESS_MEDIUM` 1500, `DAMPING_RATIO_NO_BOUNCY` 1, `DAMPING_RATIO_MEDIUM_BOUNCY` 0.5, `ItemTouchHelper` long-press drag: all platform defaults, not in the repository.
- Android `DialogsItemAnimator` durations: not read in this pass (see `16-transitions-animations.md` if filled there).
- Web K / Web A: swipe-back from a chat, row swipe actions, pull-to-archive: NOT FOUND in the three trees (they use the back button, the context menu and a menu entry).
- Web A: the pinned-chat drag in the chat list: NOT FOUND.
- Web K: haptics anywhere in gestures: NOT FOUND. Web A: NOT FOUND.
- Whether Zaki should copy the Android swipe-from-anywhere back gesture (it conflicts with horizontally scrolling content) is a design decision, not a number.
