# G4 - Gap list: gestures, transitions, colours, sounds, app-wide typography

Measured on 2026-12-05 against the running production build (`http://localhost:3000`, owner account, switches `chatLayoutV2 tgLook tgPhone tgTabBar navV2 chatSounds chatTypeSounds` on). Branch `feat/tg-parity-gap-list`. Nothing under `src/ prisma/ tests/` was edited.
Spec: `docs/telegram-parity/10-*`, `16-*`, `01-*`, `17-*`, `02-*` (app-wide part) and `99-conflicts.md`. Owner rules applied: phone (<768 px) = Android numbers; desktop (>=768 px) = Web K, then Web A; "glass" snapshot as written; Zaki makes its OWN sounds (no Telegram files, logo, name or stickers).

## How it was measured

- **Gestures**: Playwright + CDP `Input.dispatchTouchEvent` at 412x915 (isMobile, hasTouch, ar). Real touch drags were fed in 8-20 px steps against `/chat/<dm>` and `/chat`; the element's inline `transform`/`transition`, `navigator.vibrate` calls (stubbed and counted), `MutationObserver` timestamps and the final URL were read back. Scripts: `/tmp/claude-0/s/596211139092/scratchpad/gap/G4/{reply,back,backanim2,rowswipe,pager}.js`. Constants were then read in code (cited `file:line`). Note: Chrome swallows the first ~10 px of a touch drag as slop, so a measured translation is about 4-10 px below the finger travel.
- **Transitions**: read from `src/app/tg-phone.css` (phone keyframes), `src/lib/chat/v2/phone/motion.ts` (`TG_MOTION`), `src/lib/chat/v2/desktop/motion.desktop.ts` (`DK_*`), `src/app/desktop.css`, `tailwind.config.ts`, `src/components/ui/overlay-motion.css`. Live checks only where stated.
- **Colours**: computed styles read from the DOM in the running app (phone and desktop, `data-theme="night"`), plus `src/app/themes.css`, `src/app/desktop.css`, `src/lib/themes/palettes.ts`. dE = CIEDE2000 computed in Python (`/tmp/claude-0/s/596211139092/scratchpad/gap/G4/de.py`). Judgement scale: **near** dE<=3, **visible** 3-10, **wrong** >10. Alpha spec colours were composited over their usual backing before comparing (stated in the row).
- **Sounds**: `ffprobe` for durations; `ffmpeg` decode + a rough DFT of the first 60 ms for the dominant frequency (marked "rough"); triggers read in code.
- `UNVERIFIED` = could not be measured or located; never a guess. Spec "NOT FOUND" rows were skipped.

### Two facts that explain most of the colour rows

1. **Which look the phone really shows.** With `tgPhone` on, `html:has([data-tg-phone])` (themes.css:1710 light, :1907 dark) overrides the theme's tokens for every theme that is dark or light: the dark values are `tg-night` (Telegram **Desktop/iOS "Night Blue"**: #1A2530 page, #182533 in, #2B5278 out), NOT Android's Night (#181819) or Android Dark Blue (#1D2733). The nearest Android theme is **Dark Blue**; both are compared below.
2. **Which look the desktop really shows.** On the chat pages only, `desktop.css:1377-1411` (dark) and `:52-66` (light) replace tokens with **Web A's** values (#212121, #8774E1, #766AC8, #0F0F0F / #3390EC, #E1FFC7). Outside the chat pages the default `night` (navy #050F1F, cyan #36B5CC) and `day` (paper #F6F2EA, petrol #1A6382) are Zaki's own «نجمة وطريق» look and are not Telegram colours at all.

---

## 1. Spec 10 - gestures

Phone = Android, desktop = Web K. "start edge" = the right edge in this RTL page, except under `tgPhone` where the swipe-back strip is at the LEFT (screen-frame/use-edge-swipe: `rtl` is forced false under `[data-tg-phone]`).

### 1a. Swipe to reply

| ID | Property | Spec (phone / desktop) | Zaki now | Gap | Size | Fix hint |
|---|---|---|---|---|---|---|
| GE-01 | Direction | Android: bubble drags leftwards, dx in [-80,0] (10 Reply). Web K: toward line start | Bubble moves toward the inline END = leftwards in RTL; measured `translateX(-20px ... -83.8px)` (`swipe-reply.ts:3-8`, `viewport-row.tsx:73`) | NONE | - | - |
| GE-02 | Recognition start | Android: travel >=25.2 dp AND `|dx|/3 > dy` (~18 deg), list idle. Web K: first move decides, `|dy|>20` = scroll | `SLOP_PX=10`, `dx > 1.5*dy` (~34 deg), first decided move is final, then pointer capture (`edge-swipe.ts:19-21,39-43`, `swipe-reply.ts:101-113`) | DIFF | S | `swipe-reply.ts`: use own constants `REPLY_SLOP=25`, `REPLY_SLOPE=3` instead of the shared `SLOP_PX/SLOPE`, so a slanted scroll never starts a reply |
| GE-03 | Max drag | Android 80 dp hard clamp 1:1, no rubber band. Web K 64 px | 1:1 to 64 px, then only 30 % of extra travel, hard stop at 96 (`swipe-reply.ts:26,29,31-35`); measured -83.8 px at finger 140 | DIFF | S | `REPLY_MAX_PX=80`, drop `RESISTANCE` (or keep for desktop only) |
| GE-04 | Reply threshold | Android translation >=50 dp. Web K 48 px (`MAX*.75`) | Finger travel >=64 px (`REPLY_COMMIT_PX`, `swipe-reply.ts:24`); measured: reply opened after a 140 px drag and the vibration fired between finger 70 and 80 px | DIFF | S | `REPLY_COMMIT_PX=50` (phone) / 48 (touch laptop); icon opacity ramp divides by the same constant |
| GE-05 | Haptic | Android: one `KEYBOARD_TAP` at 50 dp, re-arms if the finger goes back | One `navigator.vibrate(12)` when armed, re-arms below the threshold (`swipe-reply.ts:48-58,132-137`); measured 1 call per swipe. iOS Safari has no `vibrate`, so it is silent there (feature-detected) | NONE (Android) / UNVERIFIED on iPhone | - | none possible on iOS web |
| GE-06 | Icon shape | Android: 32 dp filled circle in the service-pill colour + glyph. Web K 38 px circle | 32 px circle (`size-8`), `bg-surface-2`, accent Reply glyph 16 px (`viewport-row.tsx:84-88`) | NONE | - | colour: see CO-18 (service pill) |
| GE-07 | Icon position / travel | Android: centre rides at `listWidth + tx` (enters from beyond the screen edge, own messages `tx*0.5`). Web K: 8 px beside the bubble, moves with it | Fixed at `start-1` (4 px from the start edge) of the row box; does not travel, only fades in (`viewport-row.tsx:81`) | DIFF | S | position the icon with `translateX(pull)` from the edge (a second ref transform in `onPull`) |
| GE-08 | Progress ring + pop | Android: ring fills 20-50 dp, spring pop (stiffness 400/200) at 1. Web K: `scale(.6)->1` at 48 px, `.1s` | Linear opacity `pull/64` only (`viewport-row.tsx:81`); no ring, no scale, no pop | MISSING | M | add a 2 px SVG arc (progress = clamp((px-20)/30)) and a scale-pop keyframe `pop` (already in `tailwind.config.ts`) at arm time |
| GE-09 | Release slide-back | Android 180 ms decelerate. Web K 250 ms (.4,0,.2,1) | `transform 200ms ease-out` (`SLIDE_MS` `motion.ts:15`; measured `transition: transform 200ms ease-out`) | DIFF | S | phone 180 ms `cubic-bezier(0,0,.2,1)`; desktop n/a (mouse replies by double click) |
| GE-10 | Icon on release | Android: disc scales out (springs). Web K: fade with `--transition-standard-out` 250 ms | Opacity set to 0 at once, no transition (measured `iconOp 0` 30 ms after release) | DIFF | S | give `icon.style.transition = opacity 150ms` in `onPull(0,true)` |
| GE-11 | Avatar moves with bubble (groups) | Web K: yes | UNVERIFIED (the demo DM has no avatars; `SwipeReplyBox` moves `children`, i.e. the whole bubble row content) | UNVERIFIED | - | check in a group chat |
| GE-12 | Trackpad two-finger swipe (desktop) | Web K: wheel `SCALE .25`, ends after 75 ms silence | Not built: `down()` requires `pointerType === "touch"` (`swipe-reply.ts:98`) | MISSING | M | optional: horizontal `wheel` handler in `SwipeReplyBox` on desktop |
| GE-13 | Mouse (desktop) | Web K: no swipe, double-click replies | `replyOnDoubleClick` for `pointerType mouse` (`message-bubble.tsx:314-315`, `menu/gestures.ts:15-19`) | NONE | - | - |

### 1b. Swipe back from a chat

| ID | Property | Spec | Zaki now | Gap | Size | Fix hint |
|---|---|---|---|---|---|---|
| GE-14 | Start zone | Android: whole screen width, blocked over horizontal scrollers/sheets. Web K/A: none | Only a **24 px strip at the LEFT edge** (`EDGE_PX=24`, `edge-swipe.ts:12`). Measured: start x=6 goes back; x=200 and x=406 do nothing | DIFF | M | `edge-swipe.ts`/`use-edge-swipe.ts`: under tgPhone start anywhere except `isOwnThing`, a horizontally scrollable ancestor, a sheet/overlay; keep the strip as the always-allowed zone. Reply swipe (same direction, bubble level) must then yield: a swipe that starts on a bubble stays the reply's (leftwards in RTL; back is rightwards from the left - opposite directions, so no clash) |
| GE-15 | Recognition | Android: dx >=25.2 dp AND `dx/3 > dy`, or fling >=3500 px/s | `SLOP_PX=10`, `dx > 1.5*dy` (`edge-swipe.ts:19-21,39-43`) | DIFF | S | per-gesture constants as GE-02 |
| GE-16 | Follow | Android: page translates 1:1; screen below not moved | `translateX(dx)` 1:1 (measured 96 px at finger 100 incl. slop); the list stays drawn under the absolute screen (`screen-frame.tsx:44`) | NONE | - | - |
| GE-17 | Commit rule | Android: cancel if x < width/3 unless a fling >=3500 px/s | Slow pull needs **0.5 x width** (`TG_MOTION.backCommitShare` `motion.ts` + `screen-frame.tsx:36`) or a flick of >=32 px at >=0.5 px/ms (`FLICK_PX`, `FLICK_PX_PER_MS`). Measured on 412 px: 100 px stays, 260 px leaves | DIFF | S | `backCommitShare = 1/3`; flick = ~1.3 px/ms (3500 px/s at dpr 2.6) with a longer minimum |
| GE-18 | Leaving animation | Android: page finishes sliding out, `max(200/width * remaining, 50)` ms | **None.** On commit `clear()` removes the transform first, then `onBack()` (`edge-swipe-controller.ts:67-72`). Measured with a MutationObserver: transform `translateX(260px)` -> `""` at +18 ms (page jumps back to x=0), screen removed from the DOM at +67 ms | MISSING | M | in `end()`: animate to `width` over `max(200/width*(width-dx),50)` ms, then `onBack()`; `markDragged()` already prevents the second fade |
| GE-19 | Cancel animation | Android `max(320/width*dist,120)` ms | Fixed 200 ms ease-out (`snapBack`, `SLIDE_MS`) | DIFF | S | scale the duration by distance |
| GE-20 | Dim of the screen below + edge shadow | Android: black scrim alpha 0.376 -> 0 with the drag; `layer_shadow` on the moving edge | None (no dim, no shadow rule for `[data-chat-phone-screen]` in `tg-phone.css`) | MISSING | S | in `edge-swipe-controller.ts` also write a `--zk-back-progress` var on the box; CSS: `::before` scrim `rgb(0 0 0 / calc(.376*(1-var(--p))))` on the list + `box-shadow` on the screen's edge |
| GE-21 | Desktop swipe back | Web K/A: not built | not built | n/a | - | see "n/a" list |

### 1c. Swipe on a chat-list row

| ID | Property | Spec (Android) | Zaki now | Gap | Size | Fix hint |
|---|---|---|---|---|---|---|
| GE-22 | Model | ONE user-chosen action per swipe (pin/read/archive/mute/delete/folder), default archive (or folder), run by swiping far enough | A strip of THREE fixed buttons (pin, mute, archive; 72 px each = 216 px) that the row slides to uncover; the person must then tap one (`row-swipe.ts:13-25`, `chat-row.tsx:313-420`). Measured: row follows 1:1, settles at 216 px, `data-row-swipe-open=true` | DIFF | L | keep the strip (it is the iOS look) OR add the Android model: a setting for the swipe action + full-swipe commit (needs a new per-user pref: `User.chatPrefs`, additive). Owner decision needed |
| GE-23 | Commit threshold | 0.45 of the row width, then the action RUNS | No run-on-swipe. Settles open when pulled past half the strip (108 px = 26 % of 412) (`row-swipe.ts:68-71`) | MISSING | M | full-swipe: if `offset >= 0.45*width` call the first action |
| GE-24 | Fling | Escape velocity 3500 px/s | `FLICK_PX=32` and `0.5 px/ms` (`edge-swipe.ts:14-18`) | DIFF | S | per-gesture constants |
| GE-25 | Cancel animation | 200 ms | `transform 200ms ease-out` (measured) | NONE | - | - |
| GE-26 | Strip colours | pin/read/archive/mute all `chats_archiveBackground` (#5796CC Dark Blue / #458AD2 Night); delete `dialogSwipeRemove`; folders `archivePinBackground` | pin `bg-accent`, mute `bg-fg-muted`, archive `bg-surface-2` (`chat-row.tsx:318-325`; measured rgb(126,177,228) / rgb(169,184,199) / rgb(35,49,64)) | DIFF | S | see CO-30; use one accent-blue for the three, a danger red only for a future delete |
| GE-27 | Icon + label | Lottie 28 dp, centred 43 dp from the edge; label 36 dp below | lucide `size-5` (20 px) + `text-xs` label centred in a 72 px button | DIFF | S | Lottie is Telegram's asset: keep our own icons; align sizes (24 px icon, 12 px label) |
| GE-28 | Reveal circle + 0.45 haptic | circular wipe at 0.45, `KEYBOARD_TAP` | none (no haptic, no wipe) | MISSING | S | `hapticTick()` when the offset crosses the commit line (after GE-23) |
| GE-29 | Direction in RTL | mirrored (`convertToAbsoluteDirection`) | row slides toward the start edge = rightwards in RTL; the opposite direction is the folder pager | NONE | - | - |

### 1d. Pull down for the archive

| ID | Property | Spec | Zaki now | Gap | Size | Fix hint |
|---|---|---|---|---|---|---|
| GE-30 | Pull to reveal archive | Android: max overscroll 72 dp, snap at 0.85 x row, parallax 0.45->0.25, haptic at the release point | **None.** The archive is a permanent entry row «المحادثات المؤرشفة» only while something is archived (`chat-list-column.tsx:241-259,295`); the list is `overscroll-contain` (`virtual-rows.tsx:193`). Measured: a 200 px pull at scrollTop 0 moved nothing | MISSING | L | hide the entry row until pulled (new `data-tg-scroller` overscroll handler + `PullForegroundDrawable` numbers 72/.85/.45/.25) - owner decision: moving the entry out of sight changes discoverability |

### 1e. Folder swipe

| ID | Property | Spec | Zaki now | Gap | Size | Fix hint |
|---|---|---|---|---|---|---|
| GE-31 | Start | Android: >=18.9 dp horizontal AND larger than vertical, or fling >=3000 px/s. Web K: `|dx|>50` px | Pager: `SLOP_PX 10`, `dx > 1.5*dy` (`folder-pager.ts:35-40`). Non-tg `useFolderSwipe`: 64 px, ratio 1.8, <=900 ms (`folder-swipe.ts:12-14`) | DIFF | S | pager slop 19 px; desktop 50 px |
| GE-32 | Follow | pages 1:1 with the finger, tab strip shows progress | list page `translate3d(dx)` 1:1 (measured -40..-160 px for finger 40..160); neighbour page drawn (`virtual-rows.tsx:61-70`); tab-strip progress UNVERIFIED | NONE (page) / UNVERIFIED (strip) | - | - |
| GE-33 | Commit | cancel if `|x|<w/3` unless fling >=3500 px/s | `PAGER_COMMIT_SHARE=0.35`, flick >=32 px at >=0.5 px/ms (`folder-pager.ts:17,54-61`). Measured on 412 px: 160 px slow drag turned the page, a 60 px fast flick turned it | DIFF (small) | S | share 1/3, flick threshold as GE-17 |
| GE-34 | Duration | `4*round(1000*dist/|velX|)` clamped 150-600 ms, quintic ease-out | Fixed `PAGER_OUT_MS=180`, `PAGER_BACK_MS=200`, `cubic-bezier(.25,.8,.25,1)` (`folder-pager.ts:21-23`) | DIFF | S | velocity-based duration + `cubic-bezier(.23,1,.32,1)` |
| GE-35 | Past the first/last folder | Android: no overshoot, no wrap | rubber band 0.3, max 72 px (`PAGER_RUBBER`); on the first folder a rightward drag opens the ROW's buttons instead (measured: page transform stayed `""`) | DIFF | S | drop the rubber (`PAGER_RUBBER=0`) |

### 1f. Double tap, long press, reorder

| ID | Property | Spec | Zaki now | Gap | Size | Fix hint |
|---|---|---|---|---|---|---|
| GE-36 | Double-tap window | Android 220 ms. Web K 300 ms, slop 24 px | `DOUBLE_TAP_MS=300`, `DOUBLE_TAP_SLOP=30`, `TAP_MAX_MS=250` (`quick-reactions.ts:52-54`) | DIFF (phone +80 ms, slop +6 px) | S | split constants: phone 220 / desktop 300, slop 24 |
| GE-37 | Reaction used | the user's quick-reaction setting | `doubleTapEmojiOf`: **none by default** («بدون»), so a double tap does nothing until the person chooses an emoji (`quick-reactions.ts:30-33`, `gesture-context.tsx:16-19`). The owner designed it so (a reaction others see) | DIFF (default) | S | owner call: default to the first quick reaction (`quickReactionsOf()[0]`) |
| GE-38 | Reaction animation start point | Android: at the touch point | flies from the bubble rect (`expectReaction(emoji, from)` `message-bubble.tsx:208-212`); touch point UNVERIFIED | UNVERIFIED | - | check `doubleTap` caller passes the touch x/y |
| GE-39 | Long-press cancel on move | (from 09) Android cancels the cell's long press when a swipe is recognised | `use-long-press.ts` cancels at >10 px of movement (`:34`), swipe recognises at 10 px | NONE | - | - |
| GE-40 | Drag-reorder pinned chats | Android: selection mode then vertical drag. Web K: 8 px slack drag in selection mode | **No drag UI for pins.** The order exists server-side (`UserChatOrder` scope `pins`, `PUT /api/chat/order`, `read-state.ts:217-232`, `lib/chat/order.ts:24`) and `nav-sort`'s `SortableList` exists, but no list screen offers it (grep: only folder/group editors use sort) | MISSING | M | wire `SortableList` (or an 8 px-slack pointer drag) to the pinned block of the chat list; call the existing `PUT /api/chat/order {scope:"pins"}`; extends, adds no table |

---

## 2. Spec 16 - transitions and animations

Phone numbers are `TG_MOTION` (`motion.ts:84-176`) and `tg-phone.css`; desktop numbers are `DK_TOKENS/DK_MOTION` (`motion.desktop.ts`). The desktop set mirrors **Web A** tokens (layer 300 ms (.33,1,.68,1), slide 300 ms (.25,1,.5,1), menu 150 ms (.2,0,.2,1)); where Web K differs the row says so. The phone uses the CSS keyword `ease-out` almost everywhere; none of Android's named curves (`EASE_OUT_QUINT` (.23,1,.32,1), list default (.199,.011,.279,.910)) exists in the code.

| ID | Animation | Spec (phone Android / desktop Web K, Web A) | Zaki now (value, source) | Gap | Size | Fix hint |
|---|---|---|---|---|---|---|
| TR-01 | Curve vocabulary | Android: EASE_OUT_QUINT + decelerate + list-default curve. Web K: material (.4,0,.2,1). Web A: (.33,1,.68,1)/(.25,1,.5,1) | Phone: `ease-out`/`ease-in-out` keywords. Desktop: `DK_CURVE` = Web A set (`motion.desktop.ts:6-15`) | DIFF | M | add `--tg-ease-quint`, `--tg-ease-list` tokens in `tg-phone.css` and use them for open/menu/dim/panel; add Web K material (.4,0,.2,1) to `DK_CURVE` only if the owner wants Web K first |
| TR-02 | Screen push (open a chat) | Android 150 ms decelerate, alpha + 48 dp slide. Web K layer 200 ms (.4,0,.2,1). Web A 300 ms (.33,1,.68,1) | Phone: 220 ms `ease-out`, opacity + **24 px** (`zk-tg-push` `tg-phone.css:466,550`; `TG_MOTION.openMs=220`, `openShiftPx=24`). Desktop `DK_MOTION.openChat` **450 ms** (.25,1,.5,1) | DIFF | S | phone `openMs 150`, `openShiftPx 48`; desktop 200 ms (.4,0,.2,1) (Web K) |
| TR-03 | Screen pop (back button) | Android 150 ms reverse of push (alpha + slide 48 dp) | `zk-tg-leave` 180 ms `ease-in-out`, **opacity only**, no slide (`tg-phone.css:470,560`; `use-phone-back.ts:17-27`) | DIFF | S | `backMs 150` + `translateX(48px)` in the keyframe |
| TR-04 | Swipe-back commit / cancel | Android `max(200/w*rem,50)` / `max(320/w*d,120)` ms | none on commit, fixed 200 ms on cancel | MISSING / DIFF | M | = GE-18, GE-19 |
| TR-05 | Bubble appears | Android: alpha + scale .9->1, 250 ms, rows below move 250 ms (list curve). Web K `.can-zoom-fade` scale .8->1 300 ms | A message created <=4 s ago `fade-up` **120 ms** ease-out, `translateY(6px)`, no scale (`tailwind.config.ts:44,54`; `motion.ts:13,24-28`). Rows below: no slide on insert (UNVERIFIED; slide exists for deletes only, `use-message-motion.ts`) | DIFF | M | `FADE_UP_MS=250`, add `scale(.9)->1`; reuse the `settle()` slide (already built for deletes, 300 ms) for inserts |
| TR-06 | Send flight | Android 460 ms EASE_OUT_QUINT (sticker/photo). Web K 300 ms two-track curve | Only a big emoji flies (`sendEmojiMs 300`); text/photo/sticker just appear; desktop `dk-send` 400 ms is the send ICON, not the bubble | MISSING | L | flight of the pending bubble from the composer rect (the `reaction-flight.ts` FLIP helper is the model) |
| TR-07 | Chat-list row delete / insert | Android 180 ms decelerate. Web K/A NOT FOUND | FLIP slide for a moved row 150 ms (`FLIP_MS`, `use-flip.ts`); delete/insert of a row UNVERIFIED | DIFF / UNVERIFIED | S | `FLIP_MS 180`, decelerate |
| TR-08 | Chat-list pin / reorder | Android item animator. Web K 300 ms standard-in | FLIP 150 ms (phone and desktop) | DIFF | S | desktop 300 ms (.4,0,.2,1) |
| TR-09 | Send-button morph | Android 220 ms EASE_OUT_QUINT. Web K 200 ms | Phone `composerMorphMs 150`, `micToSendMs 120`; desktop first-letter icon `dk-send` 400 ms overshoot | DIFF | S | phone 220 ms / desktop 200 ms |
| TR-10 | Input growth (new line) | Android 250 ms list curve | UNVERIFIED (no height transition found in the composer CSS) | UNVERIFIED | S | animate textarea height 250 ms |
| TR-11 | Keyboard / emoji-panel slide | Android 250 ms list curve. Web K 200 ms (.4,0,.2,1). Web A 300 ms | Keyboard follows the browser (`use-keyboard-inset.ts`, no animation of ours). Desktop emoji card `dk-emoji` 200 ms (.2,0,.2,1) scale from bottom-right (`desktop.css:1609`). Phone panel slide UNVERIFIED | DIFF / UNVERIFIED | S | desktop curve (.4,0,.2,1) |
| TR-12 | Popup / context-menu in | Android `150+16*items` ms scale-Y cascade. Web K 200 ms (.4,0,.2,1) scale .8. Web A 150 ms (.2,0,.2,1) scale .85 | Phone `zk-tg-menu` 150 ms `ease-out` scale .8->1 (`tg-phone.css:509,613`). Desktop `menuOpen` 150 ms (.2,0,.2,1) scale .85 (`motion.desktop.ts:67`) = Web A | DIFF | S | desktop to Web K: 200 ms (.4,0,.2,1) scale .8 (token change in `DK_TOKENS.menuIn`) |
| TR-13 | Popup dismiss | Android 220 ms (message menu). Web A 200 ms ease-in | Phone dim out 140 ms `ease-in` (`tg-messages.css:200`), radix pop-out 110 ms (`overlay-motion.css:116`). Desktop `menuClose` 200 ms ease-in | DIFF (phone) / NONE (desktop = Web A) | S | `messageDimMs`/pop-out to 220 ms on the message menu |
| TR-14 | Dim behind a lifted bubble | Android alpha .2, 320 ms EASE_OUT_QUINT | Phone `messageDimMs 140` ease-out (alpha UNVERIFIED). Desktop dim 200 ms, opacity .55 | DIFF | S | `messageDimMs 320`, curve quint |
| TR-15 | Reaction bar enter | Android 250 ms Overshoot(.5), icons pop 300 ms. Web K scale .8->1 300 ms | Phone `zk-tg-bar-in` 150 ms (.34,1.56,.64,1), card 100 ms, rows fade 160 ms (`tg-messages.css:203,209,218`). Desktop `dk-react` 200 ms ease-out from scale .5 after 140 ms | DIFF | S | phone 250 ms / icon 300 ms |
| TR-16 | Reaction burst | Android 1000 ms hold + 150 ms exit | `reactionBurstMs 1000`, `reactionFlyMs 250` | NONE | - | - |
| TR-17 | Reply swipe slide-back | Android 180 ms. Web K 250 ms | 200 ms (see GE-09) | DIFF | S | = GE-09 |
| TR-18 | Jump-to-newest button | Android 280 ms decelerate, scale .7->1, rises 80 dp. Web K fade 200 ms. Web A 250 ms overshoot | Desktop: rises 72 px, 250 ms overshoot (`DK_SCROLL.jumpMs/jumpRisePx`) = Web A. Phone: `transition-transform` on hover only (`floating.tsx:43`); appear/leave motion UNVERIFIED (`data-leaving` attribute exists) | NONE (desktop = Web A) / UNVERIFIED (phone) | S | phone: 280 ms scale .7->1 |
| TR-19 | Floating date pill | Android alpha 150 ms, hide delay 500 ms. Web K/A 300 ms | Phone opacity `duration-150` (`floating.tsx:29,38`). Desktop `dayStayMs 800`, `dayFadeMs 300` (`chat-scroll.ts:11-12`) | NONE (fade) / DIFF (delay 800 vs 500 phone) | S | phone hide delay 500 ms |
| TR-20 | Jump to a message | Android 300-1300 ms EASE_OUT_QUINT. Web K 250-600 ms | Phone: smooth only when the row is already drawn, else instant (`jump-scroll.ts:5-7`), browser-default smooth duration. Desktop `jump` 300-600 ms (`motion.desktop.ts:99`) = Web A | DIFF / UNVERIFIED | M | own rAF scroll with quint curve, 300-1300 ms |
| TR-21 | Message highlight | Android hold 1000 + fade 300. Web K 2000 ms linear flash | `HIGHLIGHT_MS = 2000` (`lib/chat/history/jump.ts:15`), phone flash `zk-tg-flash` over it | NONE (desktop) / DIFF (phone +700 ms) | S | phone 1000 + 300 |
| TR-22 | Selection check + bubble slide | Android 200 ms check, slide 35 dp, EASE_OUT/IN. Web K 300 ms. Web A 200 ms | Phone `selectionCheckMs 150`; desktop `dk-select-in` 200 ms ease-out (`desktop.css:1837`) | DIFF (phone -50 ms) / NONE (desktop = Web A) | S | phone 200 ms |
| TR-23 | Toast | Android 255 ms in / 175 ms out. Web K 200-300 ms | `zk-tg-toast` 200 ms ease-out slide from 100 % (`tg-phone.css:515,623`); no exit animation found; shown `toastMs 3000` | DIFF | S | 255 in / 175 out with named curves |
| TR-24 | Typing indicator | Android three dots 320/320 ms up/down, 800 ms cycle, 0/150/300 offsets. Web K 600 ms loop, 6 px dots | **No dots.** Typing is the header subtitle text in accent colour (`pane-header.tsx:61-64,214`); no dot keyframes found in `src/` | MISSING | S | three-dot keyframe in `tg-phone.css` (scale .667->1, opacity .8->1, 600 ms, 3 phases) + same in `desktop.css` |
| TR-25 | Ripple | Android platform. Web K 700 ms (400 narrow), scale .27->2. Web A 700 ms | Phone `zk-tg-ripple` 150 ms, scale .1->2 + fade (`tg-phone.css:521,644`). Desktop `dk-ripple` 700 ms, `toScale 2` | DIFF (phone shorter than the web's) / NONE (desktop) | S | phone: keep (platform ripple is unmeasurable) or 400 ms |
| TR-26 | Theme switch | Android 200 ms. Web K circular reveal 600 ms / 500 ms back, cap 2000 | Phone `themeRevealMs 200` NONE. Desktop view-transition **250 ms** (`desktop.css:842`) | DIFF (desktop) | S | `animation-duration: 600ms` (back 500) on `html.zk-dk-vt`, clip-path from the tap point if it is not already |
| TR-27 | Unread-badge pop | Web K 250 ms (.35,.35,.47,1.34). Android/Web A NOT FOUND | Desktop `dk-badge` 150 ms ease-out from scale 0, **folder counters only** (`desktop.css:1446`, `counterPop`); row badge UNVERIFIED | DIFF | S | 250 ms with the overshoot curve, apply to row badge |
| TR-28 | Folder / tab switch (tap) | Android (swipe) 150-600 ms. Web K `--tabs-transition` 200 ms ease-in-out | Phone tab 120 ms, folder 280 ms (`tg-phone.css:476,486`). Desktop `folderSwitch` 300 ms (.25,1,.5,1) | DIFF | S | desktop 200 ms ease-in-out |
| TR-29 | Side panel / info slide | Web K `--slide-header-transition` 400 ms ease-in-out; layer 200 ms. Web A 300 ms | Desktop `infoPanel` 300 ms (.33,1,.68,1) = Web A | DIFF vs Web K | S | token |
| TR-30 | Reduced-motion levels | Android on/off. Web K 3 levels (2/1/0). Web A min/med/max | `prefers-reduced-motion` + per-kind switches `data-fx-off` (transitions, zoom, emoji, dust), plus desktop `motion-level.ts` (`tg-phone.css:5`) | NONE (richer than spec) | - | - |
| TR-31 | Pull-to-archive animations | Android 5 animations (170-250 ms) | none (see GE-30) | MISSING | L | with GE-30 |

---

## 3. Spec 01 - colours

dE = CIEDE2000. "Phone dark" is what `tgPhone` shows with the owner's dark look; "phone light" is the same with a light look (values from `themes.css:1710-1744`, not on screen for this account). Where a Zaki value was moved on purpose by the 4.5:1 contrast gate (`palettes.ts` header and the `tg-night`/`tg-day` comments) the row says so: that is a deliberate gap, not an accident.

### 3a. Phone dark (Zaki `tg-night` values) vs Android Dark Blue and Night

| ID | Role | Zaki (measured) | Android Dark Blue / Night (spec 01) | dE (DB / Night) | Gap | Size | Fix hint |
|---|---|---|---|---|---|---|---|
| CO-01 | Page / window bg | #1A2530 (body) | #1D2733 / #181819 | 1.2 near / 7.9 visible | NONE vs DB | - | - |
| CO-02 | Chat wallpaper | #141D26 flat + doodle ink at 0.16 (`tg-phone.css:11-26`, `--tg-wp-*` all #141D26) | #151E27 / #0F0F10 | 0.3 near / 7.1 | NONE vs DB | - | - |
| CO-03 | Header (pill) | #1E2A36 at 0.94 (`header[data-pane-header]` pill, `tg-phone.css:55-61`) | `actionBarDefault` #242D39 / #232326 | 1.7 near / 6.8 | NONE vs DB | - | - |
| CO-04 | Incoming bubble | #182533 | `chat_inBubble` #232E3B / #1F2123 | 3.0 near / 7.3 | NONE vs DB (edge) | - | - |
| CO-05 | Outgoing bubble | #2B5278 | `chat_outBubble` #3E618A / #366CAF | 5.5 visible / 10.6 wrong | DIFF | S | `palettes.ts` `tg-night.bubble-out` -> #3E618A (Dark Blue) and re-run the gate (white text 4.5:1 holds: ~5.9:1) |
| CO-06 | Message text | #F5F7FA | `messageTextIn` #FAFAFA | 1.7 near | NONE | - | - |
| CO-07 | Accent / links / reply name | #7EB1E4 (gate-lightened from #5288C1) | `windowBackgroundWhiteBlueText` #64B5EF; `inReplyNameText` #79C4FC | 4.5 visible; reply 6.0 | DIFF | S | `tg-night.accent` -> #64B5EF (contrast on #1A2530 = 6.9:1, passes) |
| CO-08 | Time in a received bubble | #A9B8C7 (`fg-muted`) | `inTimeText` #8091A0 a D9 -> ~#728291 on the bubble | 17.1 / 18.8 wrong | DIFF | S | a dimmer `--tg-time-in` token (~#7D8B99); 4.5:1 on #182533 needs >= #7B8794: pick #7D8B99 |
| CO-09 | Time in my bubble | #7EC8F5 | `outTimeText` #8FBCDF / #94D3F6 | 5.0 / 3.8 visible | DIFF (small) | S | `--tg-tick` var -> #8FBCDF |
| CO-10 | Ticks | #7EC8F5 (`--tg-tick`, `themes.css:1932`) | `outSentCheck` #87C7FF / #C9F0FF aE1 | 3.7 / 9.4 | DIFF (small) | S | same token |
| CO-11 | Reply bar line | accent #7EB1E4, 3 px (`bubble-parts.tsx:46`); outgoing reply line colour UNVERIFIED | `inReplyLine` #79C4FC; `outReplyLine` #7ECEFF | 6.0 | DIFF | S | follows CO-07 |
| CO-12 | Unread badge | bg #7EB1E4, text #06131F (dark) (`chat-row.tsx:264`) | `chats_unreadCounter` #64B5EF / #399EF3, text WHITE | 4.5 / 7.8; text colour differs | DIFF | S | `--accent` change fixes bg; text -> `text-white` on the badge only (white on #64B5EF = 2.2:1, fails the gate: keep dark text, owner call) |
| CO-13 | Muted badge | #93A0AB bg + dark text | `unreadCounterMuted` #3E5263 / #454545 (white text) | 31.5 / 35.8 wrong | DIFF | S | `tg-night.badge-muted` -> #3E5263 with `badge-muted-fg` white; needs a new fg token or `text-fg` on it (white on #3E5263 = 8:1) |
| CO-14 | Composer panel | #1E2A36 | `chat_messagePanelBackground` #212D3B / #1E1E1F | 1.5 near | NONE vs DB | - | - |
| CO-15 | Send / mic button | #3E8FD6 (`--tg-shape`, measured) | `chat_messagePanelSend` #229AF0 | 4.2 visible | DIFF | S | `--tg-shape` -> #229AF0 (white icon 3.0:1; large glyph, shape colour rule 3:1) |
| CO-16 | FAB (new message) | #3E8FD6 | `chats_actionBackground` #5FA3DE (DB) / #5EA0DB | ~4 | DIFF | S | `--tg-shape` is shared with CO-15: split into `--tg-fab` |
| CO-17 | Row divider | border #31404F | `divider` #000000 a95 over page = ~#0C1015 | 15.6 wrong | DIFF | S | list dividers `border-black/60` on dark phone (or drop on tgPhone: Android draws a hairline) |
| CO-18 | Date / service pill | #1E2A36 opaque (measured) | `chat_serviceBackground` #354251 a82 over wallpaper = ~#25303C / #373737 a96 | 2.0 near / 7.9 | NONE vs DB | - | - |
| CO-19 | Secondary text | #A9B8C7 | `windowBackgroundWhiteGrayText` #7D8B99 | 13.8 wrong | DIFF | S | `tg-night.fg-muted` is gate-bound (4.5:1 on #1E2A36 needs >= #8896A4): use #8C9AA8 for chat-list previews only |
| CO-20 | Chat name | #F5F7FA | `chats_name` #E9EEF4 | 2.6 near | NONE | - | - |
| CO-21 | Selected row | #1C3148 | `chat_inBubbleSelected` #314A61 (no list-row equivalent; `chats_tabletSelectedOverlay` = white a0F) | 8.2 (not comparable) | UNVERIFIED | - | - |

### 3b. Phone light (`tg-day` under tgPhone) vs Android Classic

| ID | Role | Zaki | Android Classic | dE | Gap | Size | Fix hint |
|---|---|---|---|---|---|---|---|
| CO-22 | Page / list bg | #EDEFEF / #FFFFFF | `windowBackgroundGray` #F1F1F3 / white | 1.7 / 0 near | NONE | - | - |
| CO-23 | Outgoing bubble | #ECFDDB | `chat_outBubble` #EFFFDE | 0.6 near | NONE | - | - |
| CO-24 | Incoming bubble | #FFFFFF | #FFFFFF | 0 | NONE | - | - |
| CO-25 | Text | #0F1923 | `chat_messageTextIn` #000000 / title #1A1D21 | 4.4 visible vs #1A1D21 | DIFF (small) | S | `--fg` -> #1A1D21 |
| CO-26 | Accent | #2560A0 (gate-darkened from #3390EC) | `windowBackgroundWhiteBlueText` #4092CD; `unreadCounter` #229AF0 | 19.1 / 22.6 wrong | DIFF (deliberate: contrast gate, `palettes.ts` tg-day comment) | M | pair a bright badge/shape colour (#229AF0, white text 3:1 as a shape) from the accent text colour (#2560A0); needs a role split in the palette |
| CO-27 | Ticks / own time | #2F8F35 | `outSentCheck` #5DB050; `outTimeText` #70B15C | 11.3 / 12.7 wrong | DIFF (deliberate: gate) | S | ticks are not text: allow #5DB050 for the tick glyph only |
| CO-28 | Send button | #1E92E5 | `messagePanelSend` #229AF0 | 2.7 near | NONE | - | - |
| CO-29 | Divider / muted badge / secondary text | #DCE2E7 / #71777C / #52606B | #D9D9D9 / #BEC3C7 / #808384 | 3.8 / 24.0 / 15.6 | DIFF (gate) | S | muted badge #BEC3C7 with dark text (as Android) |
| CO-30 | Row-swipe buttons | pin accent #7EB1E4 (dark) / #2560A0, mute `fg-muted`, archive `surface-2` | all `chats_archiveBackground` #53A6F3 (Day) / #5796CC (DB) | vs DB: 8.7 / 16.4 / 37.3 | DIFF | S | one accent blue for the three (GE-26) |
| CO-31 | Default wallpaper | dark: flat #141D26 + doodles. Light: gradient #B3C78A / #8DB892 / #6EA886 / #C7D5AE + doodle ink #2F6B47 at 0.16 | Android Classic: server image slug "d" (NOT FOUND). Web K classic day gradient #DBDDBB/#6BA587/#D5D88D/#88B884 | 10.5 / 7.4 / 22.5 / 12.4 | DIFF | S | owner's call: align `--tg-wp-1..4` to Web K's four colours (`themes.css:1899-1903`) |

### 3c. Desktop dark (chat pages, Zaki = Web A dark) vs Web K night / Web A dark

| ID | Role | Zaki (measured) | Web K night / Web A dark | dE | Gap | Size | Fix hint |
|---|---|---|---|---|---|---|---|
| CO-32 | Surface (list, header, incoming) | #212121 | #212121 / #212121 | 0 | NONE | - | - |
| CO-33 | Page / wallpaper bg | #0F0F0F (+ gradient doodles) | Web K #181818 / Web A #0F0F0F | 2.4 near / 0 | NONE (Web A) | - | - |
| CO-34 | Accent, send, FAB, badge | #8774E1 | #8774E1 / #8774E1 | 0 | NONE | - | - |
| CO-35 | Outgoing bubble | #766AC8 | Web K derived #8774E1 (not stored, UNVERIFIED) / Web A #766AC8 | 5.5 / 0 | NONE (Web A) | - | - |
| CO-36 | Secondary text / time in | #AAAAAA | #AAAAAA | 0 | NONE | - | - |
| CO-37 | Border | #303030 | Web K #0F0F0F / Web A #303030 | 9.9 / 0 | NONE (Web A) / DIFF vs Web K | S | only if Web K first: border #0F0F0F |
| CO-38 | Own time/ticks | white at 0.6 (`desktop.css:1437-1440`) | Web K time `rgba(255,255,255,.6)`, status `#fff` | time 0 / status ~ | DIFF (small, status) | S | ticks `#fff` |
| CO-39 | Danger / ok (night palette) | #F57B7E / #24DB70 | Web K #FF595A / #5CC85E; Web A #E53935 | 7.5 / 5.9 | DIFF | S | desktop dark overrides: `--danger 255 89 90`, `--ok 92 200 94` in the `desktop.css:1377` block |
| CO-40 | Muted badge | #717579 | Web K #707579 / Web A #A2A2A2 | 0.5 / 16.2 | NONE (Web K) | - | - |
| CO-41 | Date pill | rgba(33,33,33,.85) | no web hex in the spec | - | UNVERIFIED | - | - |

### 3d. Desktop light (chat pages, `day`/`tg-day`) vs Web K day / Web A light

| ID | Role | Zaki (`desktop.css:52-66`) | Web K day / Web A light | dE | Gap | Size | Fix hint |
|---|---|---|---|---|---|---|---|
| CO-42 | Accent | #3390EC | #3390EC | 0 | NONE | - | - |
| CO-43 | Outgoing bubble | #E1FFC7 | Web K derived ~#E3FFE0 (UNVERIFIED) / Web A #E1FFC7 | 6.4 / 0 | NONE (Web A) | - | - |
| CO-44 | Border / muted / bg-2 | #DADCE0 / #707579 / #F4F4F5 | Web K #DFE1E5 / #707579 / #F4F4F5 | 1.1 / 0 / 0 | NONE | - | - |
| CO-45 | Own time + ticks | #3F8C00 (a .8 for time) | Web K #5CA853 / Web A #4FAE4E | 11.6 / 12.3 wrong | DIFF | S | `desktop.css:1431-1436` -> `#4FAE4E` |
| CO-46 | Danger | #FF3B30 | Web K #DF3F40 / Web A #E53935 | 7.5 / 5.7 | DIFF | S | `desktop.css:65` -> `223 63 64` |
| CO-47 | Muted badge | #C4C9CC | Web K #C4C9CC | 0 | NONE | - | - |

### 3e. Theme coverage, default themes

| ID | Property | Spec | Zaki now | Gap | Size | Fix hint |
|---|---|---|---|---|---|---|
| CO-48 | Phone dark = Android Night (#181819) | Android stock Night | not present; the closest is `tg-night` (Telegram Desktop blue night) | MISSING | M | new `tg-android-night` palette block (45 tokens) if the owner wants the neutral black one |
| CO-49 | Android Day (blue outgoing #2D7ED5), Arctic Blue, Dark Blue as named themes | 5 stock themes | none of them as a theme (`THEME_KEYS` has 8: night, day, islamic-epic, neon-coast, sky, blue-night, tg-night, tg-day; `registry.ts:18`) | MISSING | M each | `palettes.ts` + `registry.ts` + generated css |
| CO-50 | Auto night | Android: brightness 0.25 / schedule 22:00-08:00 | `systemTheme()` exists but is "NOT CONNECTED YET" (`registry.ts:52-56`) | MISSING | S | connect `prefers-color-scheme` in `boot.ts` |
| CO-51 | Default `night` (outside chat pages) | Android Night / Dark Blue | navy #050F1F, accent #36B5CC, out #36B5CC | vs Night: 8.9 / 12.9 / 28.9 wrong | DIFF (own identity) | - | the «نجمة وطريق» look is the owner's adopted brand (AGENTS.md); not a gap to close |
| CO-52 | Default `day` | Classic | paper #F6F2EA, accent #1A6382 | 5.0 / 19.6 | DIFF (own identity) | - | as above |
| CO-53 | Sender-name palette (7 slots) | fixed order red..pink, Android values | UNVERIFIED (not measured here; belongs to the bubble agent) | UNVERIFIED | - | - |

---

## 4. Spec 17 - sounds

Zaki's sound set: two short files `public/sounds/{received,sent}.mp3`, the call ring `ring.mp3`, and a library of tones DRAWN by WebAudio (no files): 5 chat tones (`chime/tones.ts`), 3 more (`sound-library/catalog.ts`), 3 ringback + 12 ringtone loops, call connect/end notes (`calls/tones.ts`). Own recordings, CC0 (credited in `public/brand/CREDITS.md`): nothing of Telegram's is reused.

| ID | Item | Spec | Zaki now (measured) | Gap | Size | Fix hint |
|---|---|---|---|---|---|---|
| SO-01 | In-chat incoming tick | Android `sound_in.wav` 0.142 s, ~940 Hz click, audible ~18 ms, peak .38 | `received.mp3` ffprobe 0.183 s (decoded 138 ms), audible 8-51 ms, dominant ~780 Hz (rough DFT), file peak 1.0 played at `volume 0.6` (`sounds.ts:63`) | DIFF (length ok; ~2x longer click, louder) | S | re-record ~140 ms / ~940 Hz peak ~.4; or `volume 0.4` |
| SO-02 | Sent tick | Android `sound_out.wav` 0.099 s ~1040-1130 Hz peak .08; Web K `message_sent.mp3` 0.104 s at volume 0.2 | `sent.mp3` ffprobe 0.104 s (decoded 61 ms), dominant ~630 Hz (rough), played at 0.6 | DIFF (length NONE; pitch ~-40 %, 3x louder than Web K) | S | `volume 0.2` for `sent`; re-record at ~1050 Hz |
| SO-03 | Chime for another chat / out of the open chat | Web K/A `notification.mp3` 2.04 s, two notes 390 Hz then 523 Hz, audible ~1.06 s, vol .5 | Default tone `bubble`: two notes 659/988 Hz, **0.29 s**; others 0.29-0.42 s (`tones.ts`, `toneLength`) | DIFF (~0.3 s vs ~1.06 s) | S | add a tone "two-note ~1 s" (e.g. 440 then 587 Hz, ring 0.9 s) to `CHAT_TONES` and make it the default for other-chat arrivals only |
| SO-04 | Message arrives in the open chat | Android `sound_in`, skipped when the chat is muted, recording, or silent | `playChatSound("received")` from `message-viewport.tsx:178` (arrival rules `arrival-sound.ts:25-37`); **no mute check** (a muted open chat still ticks) | DIFF | S | pass `header.me.muted` into `arrivalSoundOf` |
| SO-05 | I send (confirmed) | Android: on server confirm, skipped for silent messages | `playChatSound("sent")` after `outcome.kind === "sent"` (`use-composer.ts:319-321,430-432,638-640`) = on confirm; no `silent`-flag check at these call sites | NONE (timing) / DIFF (silent) | S | skip when the payload is «بدون صوت» |
| SO-06 | Throttles | Android outgoing 100 ms; Web K 300 ms; chime 1000 ms (Web K/A), same message 3 s | none on the ticks; chime 600 ms (`CHIME_GAP_MS` `decide.ts:64`); handled-id list of 60 (`chat-sounds-host.tsx:50`) | DIFF | S | 100 ms guard in `pop()`; chime gap 1000 ms |
| SO-07 | Defaults | Android in-chat on; Web K chime OFF by default; Web A on | all on until the person turns them off (`soundsEnabled`, key `zk.chat.sounds`), volume default 0.5 (`chime/prefs.ts:22`) | NONE (Android/Web A) | - | - |
| SO-08 | Which tab plays the sent tick | Web K: only the most recently active tab | each tab plays its own (UNVERIFIED across tabs; `useRealtime` leader exists for pushes) | UNVERIFIED | S | reuse the leader election |
| SO-09 | Incoming ring | Android system ringtone (loop). Web K `call_incoming.mp3` 2.06 s loop | `ring.mp3` 2.51 s + 12 drawn loops 2.2-3.6 s; chosen per device (`calls/ring-prefs.ts`, `sound-library`) | NONE | - | - |
| SO-10 | Outgoing ringback | Android `voip_ringback` 6.19 s loop; Web K 2.74 s | drawn two notes 392/523 Hz, loop 3.6 s (`calls/tones.ts:22-27`), 3 more choices | NONE | - | - |
| SO-11 | Call connected | Web K `call_connect.mp3` 1.12 s | `CONNECT_NOTES` 587/880 Hz, 0.30 s (`calls/tones.ts:106-109`; `call-provider.tsx:558`) | DIFF (shorter) | S | lengthen to ~1 s |
| SO-12 | Call ended | Android `voip_end` 1.15 s | `END_NOTES` 659/440 Hz, 0.36 s (`:111-114`; `call-provider.tsx:561`) | DIFF (shorter) | S | ~1 s |
| SO-13 | Busy / failed | Android `voip_busy` 1.15 s loop flag, `voip_failed` 1.09 s | none (grep: only connect/end/ringback exist) | MISSING | S | two drawn patterns in `calls/tones.ts` |
| SO-14 | Connecting / reconnecting loop | Android `voip_connecting` 3.5 s loop; Web K only after a first connect | none | MISSING | S | drawn loop 3.5 s |
| SO-15 | Group call join / leave / allowed-to-speak / recording | Android `voicechat_join` 0.43 s, `leave` 0.22 s, `onallowtalk` 1.06 s, `recordstart` 1.06 s | none | MISSING | S each | four short drawn tones (only if group calls need them) |
| SO-16 | Mention double sound | not in the spec (Web A skips reactions) | mention = the same sound twice, 180/220 ms apart (`sounds.ts:21`, `play.ts:16`) | NONE (extra) | - | - |
| SO-17 | Haptics | Android: key-tap on composer mode switch, voice delete, record lock, bot-commands button; ring vibration 700 on / 500 off | `hapticTick` (12 ms) in only 3 places: reply arm, long-press select, `swipe-reply.ts`; call ring `[600,300,600,300,600]` per 3 s (`calls/vibrate.ts:5-6`) | DIFF | S | add `hapticTick` to record lock/cancel, row-swipe commit, send-as; ring pattern 700/500 |
| SO-18 | Sounds the spec says do not exist (delete, pin, reaction, mention, record start/stop, send-failure) | none in any client | none | NONE | - | - |

---

## 5. Spec 02 - typography and icons, app-wide part only

In-conversation sizes belong to another agent. Rendered values measured at 412 px and 1536 px.

| ID | Property | Spec | Zaki now | Gap | Size | Fix hint |
|---|---|---|---|---|---|---|
| TY-01 | Regular face | Android system (Roboto); Web K/A "Roboto" stack | IBM Plex Sans Arabic via `next/font` (400/500/600/700), fallback Segoe UI, Tahoma (`layout.tsx:15-20`, `globals.css:74`, `tailwind.config.ts:21`) | DIFF (deliberate, Arabic) | - | none: Roboto has no Arabic |
| TY-02 | Bold weight | Telegram "bold" = 500 everywhere, never 700 | Phone chat-row title **600** (measured); desktop 500 ✓ (measured); `.text-bar-title` 600 (`globals.css:38`); unread badge `font-semibold` 600 (`chat-row.tsx:264`) | DIFF | S | phone row title/bar title/badge -> `font-medium` (500; Plex 500 is loaded) |
| TY-03 | Base size | 16 px (Android 16, Web K 16, Web A 16) | Root 16 px (measured); phone message text 16 px (measured); desktop message text **14 px** (measured); `.text-chat` token 15 px x scale (`globals.css:24`) | DIFF | S | `.text-chat` -> 16 px; desktop message size is the bubble agent's row |
| TY-04 | Line height | Web K 1.3125 | 1.45 (measured 23.2 px at 16 px; `globals.css:25`) | DIFF (deliberate, Arabic ascenders) | - | keep |
| TY-05 | Time stamp | 12 px | 12 px (measured) | NONE | - | - |
| TY-06 | Secondary text | 14 px (sender/reply, Web K size-2) | `.text-chat-secondary` 13 px (`globals.css:28`) | DIFF | S | 14 px |
| TY-07 | Chat-list row title / preview / time | Android 16 / 15 / 12 | title 16 px (measured), time 12 px (measured), preview UNVERIFIED | NONE / UNVERIFIED | - | - |
| TY-08 | Unread badge | Android 12 bold; Web K 14 px bold, 22 px high, min 22, pad 7 | 12 px, 600, `leading-5` (20 px), `min-w-5`, `px-1.5` (`chat-row.tsx:264`) | DIFF | S | desktop 14 px / 22 px / 7 px |
| TY-09 | Chat-header title / subtitle | Android 18 / 14 | title `.text-bar-title` 17 px 600 (`globals.css:36-41`); subtitle `text-xs` 12 px (`pane-header.tsx:214`) | DIFF | S | 18 px 500 / 14 px |
| TY-10 | Page / action-bar title | Android 20 (generic action bar) | `.text-page-title` 20 px (24 px desktop) (`globals.css:42-50`) | NONE (phone) | - | - |
| TY-11 | User text-size setting | Android 12-30 step 1 (default 16); Web K 12-20 | 5 steps x 0.875-1.25 on the 15 px tokens = 13.1-18.8 px (`lib/chat/prefs.ts:129`) | DIFF | S | steps as px: 12..20 (desktop) / 12..30 (phone) |
| TY-12 | Icons | Android raster masks 24 dp, stroke ~2 dp; web icon fonts 24 px | lucide-react outline SVG, default stroke 2; sizes vary (`size-4/5/6` = 16/20/24 px: reply glyph 16, swipe icons 20); a full icon-size audit UNVERIFIED | NONE (style) / UNVERIFIED (sizes) | S | standardise 24 px for nav/menu icons |
| TY-13 | Numerals | n/a in spec | Always 0-9 in code; «الأرقام: ١٢٣» shows Arabic-Indic through the "Zaki Digits" font (`globals.css:342-383`) | n/a | - | - |

---

## 6. Counts

Counted from the tables above (a row with two verdicts counts once, under its first).

| Section | Rows | NONE | DIFF | MISSING | UNVERIFIED / n/a |
|---|---|---|---|---|---|
| 1 Gestures (GE-01..GE-40) | 40 | 9 | 20 | 8 | 3 |
| 2 Transitions (TR-01..TR-31) | 31 | 5 | 21 | 4 | 1 |
| 3 Colours (CO-01..CO-53) | 53 | 23 | 24 | 3 | 3 |
| 4 Sounds (SO-01..SO-18) | 18 | 6 | 8 | 3 | 1 |
| 5 Typography (TY-01..TY-13) | 13 | 4 | 8 | 0 | 1 |
| **Total** | **155** | **47** | **81** | **18** | **9** |

Matches 47 (30 %), gaps 99 (64 %: 81 DIFF + 18 MISSING), unverified or n/a 9 (6 %). Counted by script from the first verdict word of each row.
Of the 81 DIFF rows, 8 are deliberate and should not be "fixed" without the owner: contrast-gate colours CO-26, CO-27, CO-29; own-identity themes CO-51, CO-52; Arabic face and line height TY-01, TY-04; the owner-designed "no default double-tap reaction" GE-37.

## 7. Top 10 gaps by visual impact

1. **GE-18 Swipe back has no leaving animation**: on release the page snaps back to x=0 for ~50 ms and then vanishes (measured +18 ms transform cleared, +67 ms removed). Every back-swipe shows it. M.
2. **GE-14 + GE-17 Swipe back only from a 24 px strip, and needs half the screen**: Telegram's works from anywhere and commits at one third. The most frequent phone gesture. M + S.
3. **GE-22/23 Row swipe is a 3-button strip you must tap, with no run-on-swipe, no 0.45 commit, no haptic.** L (owner decision).
4. **CO-05/07/12/15 Phone dark palette**: outgoing bubble #2B5278 vs Android #3E618A (dE 5.5 / 10.6), accent #7EB1E4 vs #64B5EF, badge and send colours: the whole phone looks like Telegram Desktop's blue night rather than the Android app. S each, one palette block.
5. **CO-13 Muted badge** is a light grey pill with dark text; Telegram's is dark with white text (dE 32-36). The most "wrong" colour on the list screen. S.
6. **TR-02/03 Open/close of a chat**: 220 ms / 24 px fade-only vs 150 ms / 48 dp slide both ways; also **TR-01** no named curves. S.
7. **GE-30 No pull-down archive** and **GE-40 no pin drag-reorder UI** (the `pins` order API already exists). L + M.
8. **TR-06 / TR-05 Bubbles do not fly or scale in**: text sends appear with a 120 ms fade-up; Telegram scales .9->1 over 250 ms and flies stickers/photos 460 ms. M-L.
9. **SO-03 The "other chat" chime is 0.3 s; Telegram's is a ~1 s two-note chime**, and **SO-04** a muted open chat still ticks. S.
10. **GE-08/07 Reply-swipe icon**: no progress ring, no pop, icon does not travel with the finger (fixed 4 px from the edge); threshold 64 px vs 50 and max 96 vs 80. M.

## 8. n/a for Zaki (with the reason)

- Swipe back from a chat **on desktop**, row swipe, pull-to-archive on desktop, pinned-chat drag on Web A: Web K/A have none (99-conflicts section 3); the desktop column is mouse-driven.
- Android Lottie assets (row-swipe icons, reaction effects, call-end animations): Telegram's art; Zaki keeps its own icons and effects (owner rule: no Telegram assets).
- Android system notification sound and ringtone, vibration settings, `ItemTouchHelper` platform defaults: provided by the phone, not by the repo.
- Locked-folder shake and limit sheet (Premium): Zaki has no premium folder limit.
- Roboto as a face: Roboto carries no Arabic; Plex Sans Arabic stays (TY-01). Line height 1.3125 stays 1.45 for Arabic.
- Web K desktop day/night circular theme reveal uses the View Transitions API: only the duration (TR-26) is a gap, the mechanism is already there (`zk-dk-vt`).
- Android `|| true` chat-list font quirk, the dead 500 ms in-chat sound throttle (17), and the Android 500 ms throttle: source quirks the spec says not to copy.
- Sender-name palette and server peer colours: server-driven in all three clients; belongs to the bubble/avatar cluster (CO-53).
- Telegram's sound files and logo/name/stickers: never used; every SO row is judged on length and character only.
