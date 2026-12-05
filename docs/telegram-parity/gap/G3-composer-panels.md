# G3 — Gap analysis: composer, emoji/sticker/GIF panel, context menu, select mode / forward / delete / toast

> Measured 2026-12-05 against the running production build (`http://localhost:3000`, demo data, owner account, Arabic RTL, switches `chatLayoutV2 tgLook tgPhone tgTabBar navV2 chatMultiSelect chatSilentSend chatScheduled` on).
> Spec = `docs/telegram-parity/07, 08, 09, 11` (+ `99-conflicts.md`). **Phone (< 768 px) follows Android; desktop (>= 768 px) follows Web K, then Web A.**
> Measured with Playwright `getBoundingClientRect` / `getComputedStyle` at 412x915 (phone, touch) and 1536x864 (desktop), opening the panels with real taps, a CDP touch-hold (long press) and right-clicks. Code constants cite `file:line` under `src/`. **No message was sent**; text typed in the composer was cleared. Nothing under `src/`, `prisma/`, `tests/` was touched.
> "UNVERIFIED" = could not be measured or located; no value is guessed. Spec rows marked NOT FOUND in the spec are skipped (not requirements).
> Size: S < 1 h, M < half a day, L > half a day. Gap: NONE (matches) / DIFF (differs) / MISSING (feature absent). Where a row has a phone and a desktop value each is judged on its own and the row carries the worse verdict (`NONE/DIFF` = phone NONE, desktop DIFF).
> Desktop note: many desktop numbers (capsule, emoji card 358 wide / 27 round, menu 27 round) come from the owner's photographed reference and are written as such in `src/app/desktop.css`; they are reported against the Telegram spec all the same, so the owner can decide which wins.

## Screenshots (scratch folder `/tmp/claude-0/s/596211139092/scratchpad/gap/g3/`)

| What | Phone | Desktop |
|---|---|---|
| Composer closed | `/tmp/claude-0/s/596211139092/scratchpad/gap/g3/m-composer-closed.png` | `/tmp/claude-0/s/596211139092/scratchpad/gap/g3/d-composer-closed.png` |
| Composer with text (mic -> send) | `/tmp/claude-0/s/596211139092/scratchpad/gap/g3/m-composer-typed.png` | `/tmp/claude-0/s/596211139092/scratchpad/gap/g3/d-composer-typed.png` (send is visibly bigger than the mic) |
| Emoji panel | `/tmp/claude-0/s/596211139092/scratchpad/gap/g3/m-emoji-panel.png` | `/tmp/claude-0/s/596211139092/scratchpad/gap/g3/d-emoji-panel.png` |
| Sticker panel | `/tmp/claude-0/s/596211139092/scratchpad/gap/g3/m-sticker-panel.png` | (stickers are pack icons inside the desktop emoji card) |
| Attach sheet / menu | `/tmp/claude-0/s/596211139092/scratchpad/gap/g3/m-attach.png` | `/tmp/claude-0/s/596211139092/scratchpad/gap/g3/d-attach.png` |
| Send menu (long press / right click) | `/tmp/claude-0/s/596211139092/scratchpad/gap/g3/m-sendmenu.png` | `/tmp/claude-0/s/596211139092/scratchpad/gap/g3/d-sendmenu.png` |
| Reply bar | `/tmp/claude-0/s/596211139092/scratchpad/gap/g3/m-reply-bar.png` | `/tmp/claude-0/s/596211139092/scratchpad/gap/g3/d-reply-bar.png` |
| Message menu (tap on phone, right click on desktop) | `/tmp/claude-0/s/596211139092/scratchpad/gap/g3/m-ctxmenu.png` | `/tmp/claude-0/s/596211139092/scratchpad/gap/g3/d-ctxmenu.png` |
| Select mode | `/tmp/claude-0/s/596211139092/scratchpad/gap/g3/m-select.png` | `/tmp/claude-0/s/596211139092/scratchpad/gap/g3/d-select.png` |
| Forward sheet (target picked) | `/tmp/claude-0/s/596211139092/scratchpad/gap/g3/m-forward-picked.png` | `/tmp/claude-0/s/596211139092/scratchpad/gap/g3/d-forward-picked.png` |
| Delete dialog / copy toast | `/tmp/claude-0/s/596211139092/scratchpad/gap/g3/m-delete-dialog.png`, `m-toast.png` | `/tmp/claude-0/s/596211139092/scratchpad/gap/g3/d-delete-dialog.png`, `d-toast.png` |

Scripts that produced the numbers: `comp.js menu.js select.js toast.js panels.js emoji.js attach.js fwd.js gif.js` in the same folder.

---

## 07 — Composer, send/mic morph, recording, reply/edit panel, attach sheet (`07-composer-attach.md`)

### The bar

| ID | Property | Spec (phone / desktop) | Zaki now | Gap | Size | Fix hint |
|---|---|---|---|---|---|---|
| K-01 | Bar height | Android 44 dp, grows with text (§Numbers/The bar) / Web K 48 px (`--chat-input-height` 3rem), Web A 48 | Phone: form/pill 51 px (measured; textarea 45 = `min-h-11` + 23.2 line-height + 22 padding). Desktop: capsule row 49 px (40 + 2x4 padding + 1: textarea 41 = 23.2 + 2x9) | DIFF (phone +7, desktop +1) | S | `components/chat/v2/composer/composer-surface.tsx:272` — phone `py-[11px]` -> `py-[10px]`, pill `py-[3px]` -> 0; desktop `md:py-[9px]` -> `md:py-2` so the 40 px `min-h-10` holds (row = 48) |
| K-02 | Shape | Android flat strip (but 99-conflicts §1 says the snapshot is a floating pill) / Web K radius 24, padding .25rem, shadow `0 1px 8px 1px rgb(0 0 0/12%)` | Phone: pill radius 23, bg surface-1, `shadow-card` (`composer-surface.tsx:247`) — floating pill, Android radius UNVERIFIED. Desktop: capsule radius 24, padding 4, shadow `0 1px 8px 1px rgb(0 0 0 / 0.12)` (`app/desktop.css:1981-1988`, measured identical) | NONE | — | — |
| K-03 | Max height of the field | Android max 6 lines / Web K wrapper max-height 30rem = 480 px | Textarea `max-h-60` = 240 px on both (`composer-surface.tsx:272`; comment says "ten lines" at :150) | DIFF | S | phone: cap at 6 lines (`max-h-[9rem]`-ish, 6 x 23.2 + padding); desktop: raise to `md:max-h-[30rem]` |
| K-04 | Text size | Android 18 sp / Web K 16 px (`--messages-text-size`) | 16 px on both (computed) | DIFF phone / NONE desktop | S | `composer-surface.tsx:272` `text-base` -> `max-md:text-[18px]` (check `--tg-font-px` in `app/tg-phone.css:81`) |
| K-05 | Field padding | Android top 9 / bottom 10 dp | Phone 11 / 11 px; desktop 9 / 9 | DIFF phone | S | same line: `max-md:pt-[9px] max-md:pb-[10px]` |
| K-06 | Emoji button | Android 44x44 dp / Web K 40 px | 44x44 phone, 40x40 desktop (measured; `composer-styles.ts:7`), icon 24 | NONE | — | — |
| K-07 | Attach button | Android 44x44 / Web K 40 | 44 / 40 (measured `button[aria-label=إرفاق]`) | NONE | — | — |
| K-08 | Send / mic button | Android container 100x44, send circle 36 (44 - 2x4); audio/video 44 / Web K `.btn-send` 40 circle, send icon 22, others 24 | Phone: round 46x46 for mic and send (`composer-styles.ts:11`) (circle +10 vs 36). Desktop: **mic 40x40 but send 46x46** — `desktop.css:1994` sizes only `row > button[data-composer-face]`, and the send button is wrapped in `SendMenu`'s `<span>` (`composer-surface.tsx:362`) so it is missed. Icon 24 for both | DIFF (bug on desktop) | S | `app/desktop.css:1994` — widen selector to `[data-composer-row] button[data-composer-face]`; phone: `ROUND_BUTTON` `size-[46px]` -> 36 inside a 44 slot if the owner wants the Android look |
| K-09 | Extra buttons in the pill | Android cancel-bot / slow-mode / sender-select; Web K bot-commands, send-as | Zaki has schedule-list (calendar), recall (zap), feedback (star), video-note camera (desktop) — all 40/44 icon buttons (`composer-surface.tsx:294-313`) | n/a (see list) | — | — |
| K-10 | Gap to the screen bottom | Web A 1 rem desktop (Android / Web K NOT FOUND) | Desktop: form bottom 848 of 864 = 16 px. Phone 12 px (Web A mobile .5rem = 8; Android NOT FOUND) | NONE desktop / UNVERIFIED phone | — | — |

### Send / mic morph

| ID | Property | Spec | Zaki now | Gap | Size | Fix hint |
|---|---|---|---|---|---|---|
| K-11 | Morph curve and duration | Android scale 0.1 -> 1 + alpha, 220 ms ease-out-quint, hides in 150 / Web K icons swap by class, .2 s | Phone: `tg-face-morph` 150 ms ease-out, scale .3 -> 1 plus a -70 deg rotation (`components/chat/tg-voice.css:160`, `lib/chat/v2/phone/motion.ts` `composerMorphMs: 150`). Desktop: `dk-send` 400 ms `cubic-bezier(.25,1,.5,1)`, scale .5 -> 1.1 -> 1 (`app/desktop.css:1572-1587`) | DIFF | S | phone: `composerMorphMs` 150 -> 220, keyframes `scale(.1)` no rotation, easing `cubic-bezier(.23,1,.32,1)`; desktop: 400 -> 200 ms, drop the 1.1 overshoot |
| K-12 | Mic <-> send trigger | empty field = mic, text = send, clearing morphs back | `composerFaceOf` (`lib/chat/v2/composer/face.ts`); measured: typing "مرحبا" flips `data-composer-face` from `mic` to `send` | NONE | — | — |

### Recording

| ID | Property | Spec | Zaki now | Gap | Size | Fix hint |
|---|---|---|---|---|---|---|
| K-13 | Hold delay before recording | Android 150 ms (`recordAudioVideoRunnable`) | 200 ms (`TG_MOTION.micHoldMs`, `lib/chat/v2/phone/motion.ts`; used `lib/chat/v2/composer/use-composer.ts:917`). Code-read, not exercised (no microphone in the test browser) | DIFF | S | `motion.ts` `micHoldMs` 200 -> 150 (a test pins it: `tests/tg-motion.test.ts`) |
| K-14 | Slide-to-cancel distance | Android min(35 % of width, 140 dp) | 40 % of the width (`recordCancelShare` .4; `lib/chat/v2/composer/hold-gesture.ts:55`) = 165 px at 412 wide | DIFF | S | `hold-gesture.ts:55` `Math.min(width * 0.35, 140)` |
| K-15 | Lock gesture | Android upward >= 57 dp and slide-cancel progress >= .7 | Up > 80 px and `rise >= abs(dx)` (`hold-gesture.ts:13,56`) | DIFF | S | `HOLD_LOCK_PX` 80 -> 57 |
| K-16 | Record UI sizes, phone | Android: RecordCircle container 194, circle amplitude 30, lock icon 36 growing by 28, bin lottie 28 | Mic circle 76 px (`components/chat/v2/composer/tg-record-bar.tsx:391`), lock pill 40x68 (`:375`), bar `min-h-[52px]` radius 26 (`:354`), dot 10 px. Mapping of the Android numbers to these is not defined by the spec | UNVERIFIED | — | needs an owner decision on which Android number is the circle's diameter |
| K-17 | Record pill, desktop | Web K: radius 24, padding-block 6, gap 10, tinted `--light-primary-color`, dot 10, play 24, waveform 28, timer .875rem min 3rem, pause 2.5rem, fade .15 s | `record-bar.tsx:74`: `min-h-[52px]` radius 26, gap 8, bg `surface-1` (not tinted), dot `size-2.5` = 10, waveform `h-8` = 32, timer `w-12` 14 px, trash button `size-10` danger | DIFF (radius, gap, tint, waveform) / NONE (dot, timer, cancel) | S | `components/chat/v2/composer/record-bar.tsx:74-87`: radius 24, `gap-2.5`, bg `accent/10`, waveform `h-7` |

### Reply / edit panel

| ID | Property | Spec | Zaki now | Gap | Size | Fix hint |
|---|---|---|---|---|---|---|
| K-18 | Panel height | Android 48 dp / Web K 48 px (`$chat-helper-size`), Web A 50 | Phone 388x52 (measured `[data-reply-bar]`); desktop 720x44 | DIFF both | S | phone `reply-edit-bar.tsx:59` `PHONE_BAR` `py-1` -> fixed `h-12`; desktop `app/desktop.css:2005` set `min-height: 48px` |
| K-19 | Parts | Android icon slot 52x46, name + text 14 sp, close 52x46 / Web A icon 1.5rem | Phone: icon 24, name and quote `text-sm` = 14 (NONE), close button measured **36x36** — `PhoneReplyBar` passes `size-11` after `CLOSE`'s `size-9` and the earlier class wins (`reply-edit-bar.tsx:12,94`) so the intended 44 px target is 36. Desktop close 36, icon 20 | DIFF (close size) | S | `reply-edit-bar.tsx:94` build the class without `size-9` for the phone |
| K-20 | Accent stripe | "thin accent bar" (Behaviour 3) | `BAR` has `border-s-[3px] border-accent` (`:13`) but the phone bar uses `PHONE_BAR` (none) and `desktop.css:2005-2010` sets `border: 0` on the desktop capsule; measured border 0 on both | MISSING | S | add `before:` 3 px accent stripe to `PHONE_BAR` and to the desktop capsule rule |
| K-21 | Open / close motion | Web A 150 ms ease-out; Web K height transition | Phone `zk-tg-rise` 150 ms (`tg-messages.css:226`); desktop `dk-reply` 150 ms ease-out (`desktop.css:1590`) | NONE | — | — |
| K-22 | Corner radius | Web K row .5rem, Web A embed .5rem | Phone 16; desktop upper part of the capsule `24 24 0 0` (owner reference) | DIFF | S | decision: keep (the capsule is the owner's) — only `PHONE_BAR` `rounded-2xl` -> `rounded-lg` if Telegram wins |
| K-23 | Draft saving | Web A debounce 10 s | Saved on every change (`use-composer.ts:166` `keepDraft` -> `composer-draft.ts`); no debounce, survives reload | NONE (stronger than spec) | — | — |

### Attach sheet / menu

| ID | Property | Spec | Zaki now | Gap | Size | Fix hint |
|---|---|---|---|---|---|---|
| K-24 | Sheet container (phone) | Android top radius 12 dp, bottom tab strip 70 tall, padding 11, tab radius 28, attach item 85 wide, side fades 8 dp / 320 ms | Sheet 412x585 (64 % of height), top radius 16 (measured), strip 58 tall, padding 4, tab 64x48 radius full, **no side fades** (no mask/fade in `attach-sheet-tg.tsx`; strip is `overflow-x-auto`), dim 0.6 black 180 ms (`tg-attach-dim`) | DIFF (radius, strip height, padding, tab width) / MISSING (fades) | M | `components/chat/v2/composer/attach-sheet-tg.tsx:192` strip `p-1` -> `p-[11px]`, tabs `min-w-[85px]`, add mask-image fade; sheet radius via `SheetContent` (`rounded-t-2xl` -> 12) |
| K-25 | Gallery grid | padding 2, gap 2, tile radius 16; 3 per row (4 on large/landscape); first cell camera | `grid-cols-3 gap-1.5 px-2` = gap 6, padding 8, tile radius 8, 128x128 tiles (412 wide); fixed 3 columns; first cell is the camera (`attach-sheet-tg.tsx:120-124`) | DIFF (gap, padding, radius, no 4-column landscape) / NONE (3 columns, camera first) | S | `:120` `gap-1.5 px-2` -> `gap-0.5 px-0.5`, tile `rounded-2xl`, `landscape:grid-cols-4` |
| K-26 | Tab order | Gallery, Money, Document, Location, Music, Poll, Contact, Quick replies, To-do, bots | Measured order: معرض, ملف, الموقع, استفتاء, جهة اتصال, مقال (`lib/chat/v2/composer/attach-items.ts`) — same relative order; money / music / quick replies are n/a, "article" is Zaki's | NONE | — | — |
| K-27 | Desktop attach menu | Web A menu max-height 20rem, items = menu rows | Dropdown 216x168, 5 rows of 32 (measured), radius 27 | NONE (sizes) | — | radius 27 is menu-wide, see M-08 |
| K-28 | Send menu (long press / right click) | Web K: silent, schedule (+ "send when online", effects), bottom offset 8; Web A bubble 256 wide | Phone 192x98, radius 12, rows 44; desktop 216x72, rows 32. Entries: «ابعت بدون صوت», «جدول الإرسال» (the two Zaki has). Long press 500 ms / 10 px slop (`hold-gesture.ts:91-92`), right-click on desktop. Desktop menu bottom 792 vs button top 798 = 6 px gap | DIFF (gap 6 vs 8, width 216 vs 256) | S | `components/chat/v2/composer/send-menu.tsx:115` `sideOffset={8}`, `min-w-64` |

---

## 08 — Emoji / sticker / GIF panel and the reactions picker (`08-emoji-sticker-gif-panel.md`)

### Panel box and tabs

| ID | Property | Spec | Zaki now | Gap | Size | Fix hint |
|---|---|---|---|---|---|---|
| E-01 | Panel size | Android: follows the keyboard (NOT FOUND); Web K under-input min(282 px, available), width 100 % / Web K 382x420, Web A 384x358 | Phone: 412x320 = `min(20rem, 46dvh)` + inset (`components/chat/v2/phone/tg-messages.css:22`; measured 320). Desktop: 358x394 (`app/desktop.css:1603-1613`, owner reference) | DIFF | S | phone `height: calc(min(18rem, 46dvh)...)` (282 = 17.6 rem); desktop 358x394 -> 382x420 |
| E-02 | Shape | Web K radius 20, shadow `0 5px 10px 5px rgba(16,35,47,.14)`; under-input top radius 20, margin-top 8 | Desktop radius 27, shadow `0 4px 8px 2px rgba(115,115,115,.25)` (`desktop.css:1604-1609`); phone: edge to edge, radius 0, 1 px top border | DIFF | S | `desktop.css:1604` radius 20 and shadow; phone `.zk-tg-panel` `border-radius: 20px 20px 0 0` |
| E-03 | Open animation | Web K scale .85 -> 1 + opacity, origin bottom end / Web A phone slide-up 300 ms `cubic-bezier(.33,1,.68,1)` | Desktop `dk-emoji` 200 ms scale .85 -> 1, origin bottom right (`desktop.css:1608-1624`) — matches. Phone `zk-tg-rise` 150 ms (`tg-messages.css:226`) | NONE desktop / DIFF phone (150 vs 300) | S | `motion.ts` `barSlideMs` is shared with the reply bar; give the panel its own `panelSlideMs: 300` |
| E-04 | Tab bar | Android strip 44 dp (`EmojiView.java:3907`); Web K menu-height 49 / Web A footer 48 (bottom) | Phone bottom row: tabs 44 high + `py-1` + 1 px border ≈ 53 (buttons y 867-911, panel bottom 915; `emoji-panel.tsx:579`). Desktop: tabs are a 36 px pill row at the TOP (`emoji-panel.tsx:283`) | DIFF | S | phone `py-1` -> `py-0`, tabs `min-h-11` (strip 44); desktop move tabs to a 48 px footer |
| E-05 | Tab buttons | Web K item 30 / Web A 34; Android tabs | Phone category/pack buttons 36 (`PACK_BUTTON size-9`), desktop category buttons 36 (measured) | NONE / DIFF (+2 vs Web A) | — | — |
| E-06 | Tabs offered | emoji · stickers · GIFs; Web A delete button in the footer | Phone: «الرموز التعبيرية» · «الملصقات» · «صور متحركة» + backspace 44x44 (`emoji-panel.tsx:582-589`). Desktop: «الرموز» · «صور متحركة»; stickers are two pack icons inside the emoji tab, no backspace | NONE phone / DIFF desktop (structure) | M | `emoji-panel.tsx:283-290` add a «الملصقات» tab on desktop; backspace only if Web A is wanted |

### Emoji grid, categories, search

| ID | Property | Spec | Zaki now | Gap | Size | Fix hint |
|---|---|---|---|---|---|---|
| E-07 | Columns | Android 8 (`GridLayoutManager(ctx, 8)`) / Web K NOT FOUND | 8 on both (`emoji-panel.tsx:54`, measured 8 gridcells per row) | NONE | — | — |
| E-08 | Emoji size | Android 32 dp (40 tablet) / Web A 36 px picker | Glyph `text-[28px]` in a 49x40 cell (phone) and 40x40 (desktop) (`emoji-panel.tsx:71,364`) | DIFF | S | `text-[28px]` -> `text-[32px]` phone, `md:text-4xl` (36) desktop; cell height 40 -> 44 |
| E-09 | Grid padding | Web A `0 .75rem 2rem` (mobile `0 .25rem 2rem`) | Row padding `0 6px` (measured), no bottom 2rem | DIFF | S | `emoji-panel.tsx:66` `px-1.5` -> `px-1`, viewport `pb-8` |
| E-10 | Category title | Web K 16 px / lh 19, padding `.75rem .875rem .375rem` | 12 px weight 600, padding `8 12 4` (measured) (`emoji-panel.tsx:60,374`) | DIFF | S | `text-xs` -> `text-base font-normal`, padding to match |
| E-11 | Recent emoji cap | Android 48 (`MAX_RECENT_EMOJI_COUNT`) | Stored 24 (`lib/chat/v2/composer/recent-emoji.ts:8`), shown 8 (one row: `recents.slice(0, COLUMNS)` at `emoji-panel.tsx:246,522`) | DIFF | S | store 48, show as many rows as exist |
| E-12 | Search field | Android area 50 dp / Web K 38 px, radius medium, margin `0 .5rem .25rem`, icon 20 / Web A 38, radius 19, icon 24 | 40 px high, full pill, icon 20 (`size-5`), 400 wide inside 6 px margin (measured, phone; 342 desktop) | DIFF (height) | S | `emoji-panel.tsx:190,511` `h-10` -> `h-[38px]` |
| E-13 | Category strip | Android 36 dp / Web A header 3rem (48), pill 2.5rem | Phone 36 px (measured) — NONE. Desktop strip 36 + 6 + border = 43 | NONE phone / DIFF desktop | S | desktop: height 48 |
| E-14 | Search hides the category strip | Android: strip slides away 36 dp; Web K `is-searching`; Web A header slides 200 ms | Strip stays at the same height while searching (measured 36 -> 36 phone, 43 -> 43 desktop) | MISSING | S | `emoji-panel.tsx:513` hide `data-tg-categories` while the search text is non-empty |
| E-15 | Search field in the GIF tab | "search sits at the top of each tab" (Behaviour 1) | `gif-panel.tsx` has an upload button, no search field (grep: no search) | MISSING | M | add a search input over the GIF grid (saved-GIF filter) |

### Sticker and GIF grids

| ID | Property | Spec | Zaki now | Gap | Size | Fix hint |
|---|---|---|---|---|---|---|
| E-16 | Sticker columns | Android 5 spans (`GridLayoutManager(ctx, 5)`) | 5 columns of 78 px (measured `gridTemplateColumns`; `grid-cols-5`, `emoji-panel.tsx:91`) | NONE | — | — |
| E-17 | Sticker cell | Android cell 82 dp high, 72 wide / Web A sticker 72 px | Button 56x56, image 48 (`size-14` / `size-12`, `emoji-panel.tsx:94-96`) | DIFF | S | `size-14` -> `size-[72px]`, image `size-16` (64) |
| E-18 | Pack strip | Web A header 3rem, cover 36, radius 6 | Pack buttons 36x36 circles (`PACK_BUTTON`) | NONE (size) / DIFF (radius, trivial) | — | — |
| E-19 | Recent stickers | Web A cap 20 | No recent-stickers row (only the Zaki pack grids) | MISSING | M | persist last 20 sent stickers, show a first section |
| E-20 | GIF grid | Android preferred row 100 dp / Web A 3 equal columns, gap 2, padding `0 .5rem .1875rem` | `grid grid-cols-3 gap-1` (4 px) (`gif-panel.tsx:72`); the demo database has no GIFs so tile size is not measured | NONE (3 columns) / DIFF (gap 4 vs 2) — tiles UNVERIFIED | S | `gap-1` -> `gap-0.5` |

### Reactions quick bar (see also M-19..M-24)

| ID | Property | Spec | Zaki now | Gap | Size | Fix hint |
|---|---|---|---|---|---|---|
| E-21 | Hover reaction button on a bubble (desktop) | Web K 30 x 26 px | Round 32x32 `small` buttons (reply, react, more) shown on hover (`components/chat/v2/menu/message-menu-v2.tsx:70`) | DIFF | S | `size-8` -> `h-[26px] w-[30px] rounded-md` |
| E-22 | Quick reaction glyph | Web A 28 px / Web K 28 px in a 36 cell | 22 px glyph in a 38 px circle (`reaction-bar.tsx:23`) | DIFF | S | `text-[22px]` -> `text-[28px]`, `size-[38px]` -> 36 |

---

## 09 — Context menu / long press (`09-context-menu-long-press.md`)

### Triggers and behaviour

| ID | Property | Spec | Zaki now | Gap | Size | Fix hint |
|---|---|---|---|---|---|---|
| M-01 | What a touch gesture does (phone) | Android: long press opens the menu AND starts drag-select | A TAP opens the menu (Web K touch behaviour: `message-bubble.tsx:296` `opensMenuOnTap`); a long press (450 ms, `components/chat/message/message-menu.tsx:14`) goes straight into select mode (`lib/chat/v2/phone/message-gestures.ts:28` `longPressDoes`). Verified live: hold 300 ms = nothing, hold 700 ms = selection bar | DIFF (behaviour, deliberate) | M | needs an owner decision; to follow Android: `longPressDoes` -> `"menu"` and start a drag-select session from the menu's press |
| M-02 | Long-press delay | Android system 500 ms; Web K 400; Web A 200 | 450 ms (`use-long-press.ts:30` via `LONG_PRESS_MS`) | DIFF (minor) | S | `LONG_PRESS_MS` 450 -> 500 |
| M-03 | Haptic on the long press | Android `LONG_PRESS` haptic | `hapticTick(12)` on the select long press (`lib/chat/v2/phone/swipe-reply.ts:39`, called `message-bubble.tsx:171`) — `navigator.vibrate`, Android browsers only | NONE | — | — |
| M-04 | Desktop trigger | Web K `contextmenu` | Right click on the bubble opens it (`message-bubble.tsx:301-312`), also `⋯` | NONE | — | — |
| M-05 | Double tap | Web K 300 ms / 24 px | 300 ms / 30 px (`lib/chat/v2/menu/quick-reactions.ts:52-53`) | DIFF (slop) | S | `DOUBLE_TAP_SLOP` 30 -> 24 |
| M-06 | Second tap after the menu opens does not close it | Web K swallows the next touchend | `onClickCapture` swallows a second tap inside 300 ms (`message-overlay.tsx:167-176`) | NONE | — | — |

### The popup box

| ID | Property | Spec (Android phone / Web K desktop) | Zaki now (phone / desktop) | Gap | Size | Fix hint |
|---|---|---|---|---|---|---|
| M-07 | Min width | 200 dp / 180 px | 224 (`w-56`, `message-overlay.tsx:193`) / **290** (measured; `min-w-56` plus the 282 px reaction bar inside, `message-menu-v2.tsx:198`) | DIFF | S | desktop: reaction bar out of the menu (M-20) then `min-w-[180px]` |
| M-08 | Corner radius | 12 dp / 16 px | 16 (`rounded-2xl`) / 27 (measured; menu skin in `app/desktop.css`) | DIFF | S | phone `rounded-2xl` -> `rounded-xl` (12); desktop radius 16 |
| M-09 | Outer padding | 8 dp / 4 px | `py-1` = 4 / 4 (measured) | DIFF phone / NONE desktop | S | `message-overlay.tsx:193` `py-1` -> `py-2` |
| M-10 | Background and blur | Android blurred copy of the screen / Web K `rgba(surface,.75)` night + `blur(50px)` | Phone solid `bg-surface-1`, no blur. Desktop `rgba(33,33,33,.73)` + `blur(10px)` (measured) | DIFF (blur) | S | desktop `backdrop-filter: blur(50px)`; phone: optional blur |
| M-11 | Shadow | Android 9-patch / Web K `0 0 10px rgba(0,0,0,.15)` | Phone `shadow-lg` (`0 10px 15px -3px .1`) / desktop `0 4px 8px 2px rgba(115,115,115,.25)` | DIFF (desktop) | S | `desktop.css` menu shadow -> `0 0 10px rgb(0 0 0 / .15)` |
| M-12 | Row height | 48 dp / 32 px (48 on the mobile layout) | 44 (`min-h-11`, `message-overlay.tsx:45`) / 32 (measured) | DIFF phone / NONE desktop | S | `ROW` `min-h-11` -> `min-h-12` |
| M-13 | Row horizontal padding | 18 dp / 12 px | 16 / 12 (measured `pad 4px 12px`) | DIFF phone / NONE desktop | S | `ROW` `px-4` -> `px-[18px]` |
| M-14 | Icon size and gap | Android icon in a 43 dp slot, text from 43 / Web K icon 20, gap 20 (text at 40) | Icon 20 (`size-5`), `gap-3` = 12 so text starts at 32 (both) | DIFF | S | `gap-3` -> `gap-[23px]` phone, `gap-5` desktop |
| M-15 | Text | Android 16 sp / Web K 14 px weight bold, lh 18 | 16 px 400 / 14 px **500** (measured) | NONE phone / DIFF desktop (weight) | S | desktop menu row `font-medium` -> `font-bold` (if Web K) |
| M-16 | Row radius | Android 0 / Web K 12, inset 4 | 0 / 12 (measured) | NONE | — | — |
| M-17 | Icon / text colour | muted icon, destructive in red | muted icons, `text-danger` for delete and «حذف عندي» (`message-overlay.tsx:66-67`, measured) | NONE | — | — |
| M-18 | Separators | Android 8 dp gap views between groups | Phone: 1 px borders above «المزيد» only; desktop: one separator after the reaction bar | MISSING | S | add 8 px gap rows between reply/copy and forward/pin/delete groups |

### Reaction bar on top of the menu

| ID | Property | Spec | Zaki now | Gap | Size | Fix hint |
|---|---|---|---|---|---|---|
| M-19 | Bar size | Android layout 52 + margin; Web K 40 px, radius full | Phone: pill 330x50, padding 6, radius full, bg surface-1 (measured) — NONE-ish. Desktop: NOT a pill: a 282x46 row INSIDE the menu (`message-menu-v2.tsx:199`, measured) | DIFF desktop | M | `message-menu-v2.tsx:198-216` render `ReactionBar` in its own `rounded-full` 40 px element above the menu |
| M-20 | Gap bar -> menu | Android bar is a layer above / Web K 8 px | Phone: bar 8 px above the bubble, menu 8 px below it (`phone-menu.ts:42` `GAP = 8`, measured 467-517 / 525-626 / 634). Desktop 0 (inside) | NONE phone / DIFF desktop | M | same as M-19 |
| M-21 | One reaction cell | Android 36 (icon 34) / Web K 36 = 28 + 4 + 4 | 38 px circle, 22 px glyph (`reaction-bar.tsx:23`; measured 38x38) | DIFF | S | see E-22 |
| M-22 | Count | Android by width / Web K max 7 | Phone 7 emoji + «⌄» (`sevenReactions`, `phone-menu.ts`) — NONE; desktop 6 + «⌄» | NONE / DIFF (6 vs 7) | S | desktop pass `sevenReactions(quick)` |
| M-23 | Tail circles joining bar and bubble | Android radii 8 and 4; Web K 16x8 tail | None | MISSING | S | cosmetic: two small circles under the bar |
| M-24 | Bar shadow | Web K `drop-shadow(0 2px 8px rgba(0,0,0,.24))` | Phone `shadow-lg` | DIFF (trivial) | S | `message-overlay.tsx:184` |

### Dim, lift, placement, motion, order

| ID | Property | Spec | Zaki now | Gap | Size | Fix hint |
|---|---|---|---|---|---|---|
| M-25 | Dim | Android black alpha 0.2, 320 ms ease-out-quint; Web K/A none | Phone `bg-scrim/35` -> measured `rgba(0,0,0,.35)`, fade 140 ms (`message-overlay.tsx:238`, `motion.ts` `messageDimMs: 140`). Desktop: no dim (measured none) | DIFF phone / NONE desktop | S | `bg-scrim/35` -> `/20`; `messageDimMs` 140 -> 320 with `cubic-bezier(.23,1,.32,1)` |
| M-26 | Lift of the pressed bubble | Android: bubble drawn above the dim, un-dimmed, no scale | Phone: the pressed bubble stays bright while the rest dims (screenshot `m-ctxmenu.png`) | NONE | — | — |
| M-27 | Scrolling while open | Android list scroll disabled | Radix modal dialog (`message-overlay.tsx:239`) locks the page scroll; not exercised | NONE (by construction) | — | — |
| M-28 | Placement, phone | Android X: right edge at touch X - 28, clamp 6 dp; Y clamp, 240 dp rule | Menu hangs from the bubble's side (left of bubble for others), clamp 8 px (`phone-menu.ts:42`); measured menu x=50 = bubble left. Bar above, menu below the bubble | DIFF (clamp 8 vs 6, anchored to bubble not touch) | S | `EDGE` 8 -> 6 |
| M-29 | Placement, desktop | Web K: start edge at pointer X, 8 px window padding, pinned at `windowHeight - menuHeight - 8` | The menu is anchored to the hover «⋯» button, not the pointer (measured: pointer 782,562 vs menu x 387-677, y 8; screenshot `d-ctxmenu.png` shows it clipped over the header) | DIFF | M | `message-menu-v2.tsx:192-198` use a virtual anchor at the click point (Radix `DropdownMenu` with a positioned trigger) and `collisionPadding={8}` |
| M-30 | Open animation, phone | Android box 150 + 16n ms + cascading rows; bar 250 ms `OvershootInterpolator(.5)`; dismiss 220 ms | Menu `zk-tg-menu-in` 150 ms scale .7 -> 1; bar `zk-tg-bar-in` 150 ms overshoot 1.06 (`tg-messages.css:47-68,202-207`); fade-out 140 ms | DIFF | S | bar 250 ms, dismiss 220 (`motion.ts`: `messageMenuMs`, `messageDimMs`) |
| M-31 | Open animation, desktop | Web K 200 ms `cubic-bezier(.4,0,.2,1)`, scale .8 -> 1 | 150 ms `cubic-bezier(.2,0,.2,1)`, scale .85, out 200 ms (`desktop.css:17-18,1249-1266`) — exactly Web A | DIFF (vs Web K) | S | `--dk-menu-in: 200ms cubic-bezier(.4,0,.2,1)`, `scale(.8)` |
| M-32 | Order, phone | Android: Reply · Copy · … · Forward · Pin · Edit · … · Delete last | Main rows: رد · نسخ · تحويل · تثبيت · (تعديل) · حذف, then «المزيد» (`phone-menu.ts:11` `PHONE_MAIN_IDS`; measured) | NONE | — | — |
| M-33 | Order, desktop | Web K: Reply · Edit · Copy · Pin · Forward · Select · Report · Delete (last) | رد · الرد في محادثة أخرى · نسخ · نسخ الرابط · ثبّت · حوّل · حوّل للمحفوظة · حدّد · عدّل · احذف · then اعمل مهمة / تذكرة / ذكّرني / ملاحظة / حذف عندي (measured) | DIFF (Edit after Select; Zaki extras after Delete) | S | `components/chat/message/message-menu-registry.ts` order of `menuFor` for surface `v2` |

---

## 11 — Select mode, forward, share, delete dialog, toasts (`11-select-mode-forward-share.md`)

### Selection

| ID | Property | Spec | Zaki now | Gap | Size | Fix hint |
|---|---|---|---|---|---|---|
| S-01 | Entry | Web K: long-press starts selecting directly / Web A: click toggles once selecting | Phone long-press 450 ms -> selection (measured: 700 ms hold shows the bar); desktop menu «حدّد» then click toggles (`message-bubble.tsx:285`) | NONE | — | — |
| S-02 | Header while selecting | Android action bar swaps: count left, buttons right / Web K bottom plate (delete, "N selected", forward) | Phone: header becomes ✕ · count · edit · pin · copy · delete · ⋮, header 56 high, buttons 44 (`tg-selection-bar.tsx:68`, measured); reply + forward big buttons replace the composer (`SelectionBottomBar`, 388x48). Desktop: capsule at the composer slot (y 804, h 40, `desktop.css:1830-1841`) with ✕ · count · copy · forward · delete · hide · task | NONE (structure) | — | — |
| S-03 | Counter text | Android bold 18 sp, animated digits / Web K bold | Phone 18 px weight 700 (measured) — NONE, no rolling digits. Desktop 16 px weight 500 | NONE phone / DIFF desktop | S | desktop `font-semibold` -> `font-bold` in `selection-bar.tsx:75` |
| S-04 | Action button width | Android 48 dp each | Phone 44x44 (`ICON size-11`, measured); desktop 40 | DIFF | S | `tg-selection-bar.tsx:16` `size-11` -> `size-12` |
| S-05 | Limit | Android 100 | `SELECT_MAX = 100` (`lib/chat/selection.ts:19`) | NONE | — | — |
| S-06 | Feedback on the 101st | Android: counter shakes + 200 ms vibration, nothing added | Error toast «chatsel.full» (`pane/message-viewport.tsx:229`); no shake, no vibration | DIFF | S | `hapticTick(200)` plus a `data-shake` class on `[data-selection-count]` |
| S-07 | Drag-select across rows | Android + Web K: dragging over rows selects them | Not built (no drag handler in `message-viewport.tsx`; grep found none) | MISSING | L | pointer-move across `[data-message-row]` after the first toggle; first row decides select/deselect |
| S-08 | Shift-click range | Web A `withShift` | Not built | MISSING | S | `selectionStore.toggleRange` in `lib/chat/selection.ts` |
| S-09 | Leave | last deselect leaves | `toggle` clears the selection when the last id goes (`selection.ts:71-73`) | NONE | — | — |
| S-10 | Checkbox size | Android 21 dp / Web K 24 px | 24x24 on both (measured `[data-select-check]`; `message-bubble.tsx` `size-6`) | DIFF phone (+3) / NONE desktop | S | `size-6` -> `max-md:size-[21px]` |
| S-11 | Checkbox position | Android left edge, own bubbles do not slide / Web K start edge | Phone x=18 (inside a 36 px `ps-9` gutter); only incoming bubbles slide 36 px (`tg-messages.css:122`, `message-bubble.tsx` `!mine`). Desktop x=170 at the column's start edge, white 2 px ring (Web K border `#fff`); incoming bubbles also slide on desktop (Web K: no slide, Web A: 40) | NONE phone / DIFF desktop (slide) | S | `app/desktop.css` drop the slide for Web K |
| S-12 | Slide / check curve and time | Android in EASE_OUT, 200 ms; Web A 200 ms | Phone `zk-tg-check-in` 150 ms ease-out (`motion.ts` `selectionCheckMs: 150`); desktop `dk-select-in-fade` 200 ms | DIFF phone / NONE desktop | S | `selectionCheckMs` 150 -> 200 |
| S-13 | Selected-row tint | Android full-width tint / Web K same as context target | Phone row `rgba(accent, .08)` across 388 px (measured). Desktop: the selected row has NO tint (row bg transparent, only the check fills) | NONE phone / MISSING desktop | S | `desktop.css` `[data-message-row][data-selected]` `background: rgb(var(--accent)/.08)` |
| S-14 | Album item checkbox | Android per item, top-right; Web K per tile, scale .8833 | One checkbox per message row (an album is one message) | MISSING | M | per-attachment selection inside `bubble-media.tsx` (needs per-attachment ids in the delete/forward doors) |
| S-15 | Content inert while selecting | links, media, polls get `pointer-events: none` | Bubble wrapper `pointer-events-none` while selecting (`message-bubble.tsx:285`) | NONE | — | — |

### Forward / share sheet

| ID | Property | Spec | Zaki now | Gap | Size | Fix hint |
|---|---|---|---|---|---|---|
| S-16 | Container | Android bottom sheet sized to content (103 + 48 + rows x 103) / Web K centred popup 420 px, height 80 % | Phone: bottom sheet 412x777 (`max-h-[85dvh]`, measured), top radius 16. Desktop: side drawer 448 wide, full height 864, radius on the inner edge (`components/chat/v2/forward/forward-sheet.tsx:66`, `zk-sheet-end`) | DIFF | M | desktop: render as a centred `Dialog` 420 x 80 vh; phone: height by content |
| S-17 | Grid | Android 4 columns, cells 103 tall / Web K list rows with checkbox | List rows 56 high on both (`target-row.tsx:56` `min-h-14`), round check at the end 24x24; plus a «الأخيرة» strip of 64x72 chips | NONE desktop / DIFF phone (no 4-column avatar grid) | L | phone: replace the list with a 4-column grid of `ShareDialogCell`-like cells |
| S-18 | Avatar | Android 56 circle, shrinks to .857 when ticked / Web K selected people become 30 px chips | Avatar 44 circle (`TargetAvatar`, `size-11`), picked = check on the row; no chips, no shrink | DIFF | S/M | `target-row.tsx:15` `size-11` -> `size-14` phone; desktop chips = M |
| S-19 | Search field | Android 36 high radius 18, margin 14 / Web K input row | 44 high radius 8 margin 20 (phone), 36 high radius 8 (desktop) (measured `[data-forward-search]`) | DIFF | S | `forward-sheet.tsx:77` `h-9 rounded-full` phone |
| S-20 | Comment field | Android multi-line, grows / Web K chat input | Single-line `<input>` 44/36 high, appears once something is picked (`forward-sheet.tsx:149`) | DIFF | S | `<textarea>` with auto-grow |
| S-21 | Send button | Android round 52 dp with a picked-count badge, grows in 180 ms / Web K and Web A full-width primary 3rem | Small primary button «إرسال» 63x44 (phone) / 63x36 (desktop) at the end of a status line «N محادثة» (`forward-sheet.tsx:171-176`, measured) | DIFF | S | full-width button, label with count; or Android round button |
| S-22 | Forward options | Android: hide sender, hide caption (hiding caption forces hiding sender); Web K two radio groups | One switch «بدون اسم المرسل» (`forward-sheet.tsx:158-162`), no caption switch | MISSING (caption) | M | add `hideCaption` to `use-forward-send.ts` and the forward door (server change) |
| S-23 | Preview screen before sending | Android preview with the switches | None; the picked messages are not previewed | MISSING | L | skip unless the owner asks |
| S-24 | Recents / top people | Android first rows / Web K collapsible / Web A block | «الأخيرة» horizontal strip (`data-forward-recents`), shown when not searching | NONE | — | — |
| S-25 | Send animation / footer slide | Android 180 ms / Web K footer slides up | Footer always present once picked; no slide | DIFF (trivial) | S | skip |

### Delete dialog

| ID | Property | Spec | Zaki now | Gap | Size | Fix hint |
|---|---|---|---|---|---|---|
| S-26 | Frame | Android max 356, title 20 sp, text 16, buttons 16 bold, height 40 / Web A max 22.5 rem = 360 | Phone `TgConfirm` 380x146, radius 16, title `text-lg font-bold` = 18, buttons 44 high weight 600 (`tg-confirm.tsx:44,10`, measured). Desktop 384x188, radius 55 (measured), buttons 36 | DIFF | S | `size="sm"` max width 356 (phone) / 360 (desktop); title `text-xl`; `TEXT_BUTTON` `min-h-11` -> `min-h-10` |
| S-27 | "Also delete for X" | Android checkbox row 48 dp, unchecked by default / Web K, Web A same | None: a delete is for everyone for one's own messages; a separate «حذف عندي» (hide for me) item exists (`message-menu-v2.tsx:210`) | MISSING (by design: the model has two actions, not a checkbox) | M | optional: one dialog with the checkbox that calls `hide` vs `remove` |
| S-28 | Button style | text / danger, not filled | Phone: two text buttons, danger red (`tg-confirm.tsx`) — NONE. Desktop: «إلغاء» tinted, «احذف» transparent text | NONE | — | — |

### Toast / copy feedback

| ID | Property | Spec | Zaki now | Gap | Size | Fix hint |
|---|---|---|---|---|---|---|
| S-29 | Position | Android bottom above the input, full width / Web K overlay centred, chat toast under the topbar | Phone bottom, 380 wide at y 791 (above the composer slot) — NONE. Desktop bottom-centre y 796, overlapping the composer (`components/ui/toast.tsx:~88` `md:bottom-6`) | NONE phone / DIFF desktop | S | desktop: top, under the pane header |
| S-30 | Box | Android min height 48, radius 16 / Web K padding `.5rem 1rem`, radius 16, max 30 rem | 44 high, radius 12 (`rounded-xl`), phone 380 wide, desktop 256 wide (measured) | DIFF | S | `toast.tsx` `rounded-xl` -> `rounded-2xl`, `min-h-12` |
| S-31 | Background | Android `undo_background` / Web K `rgba(0,0,0,.66)` + blur 25 | Solid `surface-2` / `fg`, no blur (`toast.tsx`; measured `rgb(35,49,64)` / `rgb(44,44,44)`) | DIFF | S | `bg-black/66 backdrop-blur-[25px]` |
| S-32 | Duration | Android SHORT 1500 (copy), LONG 2750 / Web K 3000 | Phone 3000 ms (measured 3003; `TG_MOTION.toastMs`), desktop 4000 (measured 3989; `TOAST_DISMISS_MS`) | DIFF | S | pass a `short` kind for copy = 1500; desktop 3000 |
| S-33 | Enter / exit | Android slides up 255 ms easeOutQuad, exit 175 ms / Web K fade 200 ms | Phone `zk-tg-toast` 200 ms (measured), desktop `fade-in` 150 ms; exit animation: none (row removed from state, `toast.tsx`) | DIFF | S | 255 / 175 ms keyframes |
| S-34 | Swipe to dismiss | Android horizontal swipe 200 ms | Close button only | MISSING | S | pointer handlers on `ToastRow` |
| S-35 | One at a time | Android and Web K replace the visible toast | Up to 5 stacked (`prev.slice(-4)` in `toast.tsx` `ToastProvider`) | DIFF | S | keep 1 on the phone |

---

## Counts

118 rows judged (K 28, E 22, M 33, S 35). A row with a split verdict (phone NONE / desktop DIFF) is counted as the worse one; counts were taken by script over the Gap column of the tables above.

| Verdict | K (07) | E (08) | M (09) | S (11) | Total |
|---|---|---|---|---|---|
| NONE (matches) | 9 | 2 | 8 | 7 | **26** |
| DIFF | 16 | 17 | 23 | 20 | **76** |
| MISSING | 1 | 3 | 2 | 8 | **14** |
| UNVERIFIED / n/a | 2 (K-09, K-16) | 0 | 0 | 0 | **2** |

Of the 76 DIFF rows, about 60 are S (under an hour, a constant or a class); the M/L ones are K-24, E-06, E-15, E-19, M-01, M-19/M-20, M-29, S-16, S-17, S-14, S-22, S-23, S-27 and S-07.

## Top 10 gaps by visual impact

1. **K-08 — desktop send button is 46 px next to a 40 px mic** (selector misses the wrapped send button): the most visible bug in the composer on every desktop send. S fix, `app/desktop.css:1994`.
2. **M-29 / M-19 — desktop menu opens anchored to the hover «⋯», clipped over the header, 290 px wide, with the reaction bar crammed inside it** instead of a pointer-anchored 180 px menu under a separate 40 px pill. M.
3. **M-01 — phone tap vs long press**: Zaki opens the menu on a tap and selects on a long press; Android is the reverse. Owner decision, M.
4. **M-07 / M-08 / M-12 — menu geometry** (radius 27 desktop / 16 phone vs 16 / 12; row 44 vs 48; padding 4 vs 8): every menu in the app.
5. **E-01 / E-02 / E-04 — emoji card and panel shape**: desktop 358x394 radius 27 vs 382x420 radius 20; phone panel 320 vs 282 high with a 53 px tab strip (44 spec), no 20 px top radius.
6. **S-16 — forward sheet is a 448 px full-height side drawer on desktop** (Web K: centred 420 px popup, 80 %), and a 777 px list sheet on the phone (Android: 4-column avatar grid).
7. **K-24 / K-25 — attach sheet**: gap 6 / padding 8 / tile radius 8 vs gap 2 / padding 2 / radius 16; strip 58 vs 70; no side fades.
8. **S-07 — no drag-select across rows** (Android and Web K both have it) and **S-13 — no tint on the selected row on desktop**.
9. **M-25 / M-30 — phone dim and motion**: dim .35 / 140 ms vs .2 / 320 ms; bar 150 ms vs 250 ms; dismiss 140 vs 220.
10. **S-26 / S-30..S-35 — dialogs and toasts**: delete dialog 380 / 18 pt title vs 356 / 20; toast radius 12 / 44 high vs 16 / 48, 3-4 s vs 1.5 s for a copy, stacking instead of replacing.

## n/a for Zaki (with the reason)

- **Money, gifts, stories, effects, premium lock, paid-message price chip** on the attach sheet / send menu / share cell (07 note, 11 last line): no such features.
- **Music, quick replies, to-do tabs of the attach sheet** (07): Zaki has no music library; quick replies are the `recall` zap button; to-do is the checklist dialog.
- **Send "when online" and message effects** in the send menu (Web K): not built; «ابعت بدون صوت» and «جدول الإرسال» are the two Zaki has.
- **Bot keyboard, bot command menu, cancel-bot, slow-mode, sender-select (send as), expand-stickers buttons** (07): Zaki's bot is the internal BotFather row (`components/chat/v2/composer/botfather-bar.tsx`), not a Telegram bot surface.
- **Saved Messages "schedule becomes reminder"** (07, Web K): UNVERIFIED, Zaki's saved chat has its own flow.
- **Android Y rule "240 dp first rows near the finger" and keyboard-above rule** (09): not applicable to the bar+menu overlay built from the bubble's rect; reported only through M-28.
- **Report / Block user entries** of the context menu (09): Zaki has no report-to-Telegram; its equivalents (`اعمل مهمة`, `اعمل تذكرة`, `حذف عندي`) are extra, listed in M-33.
- **Stars / paid-message share cell, premium lock overlay** (11): `n/a for Zaki` per the spec itself.
- **"Copy link" button in the forward popup while nothing is picked** (Web K, 11): messages already have «نسخ الرابط» in the menu; not a forward-sheet feature.
- **Web A `Notification` round timer, action button** (11): Zaki's toast has an action button («تراجع») already; a round timer is not asked for.
