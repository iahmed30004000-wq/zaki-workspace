# Gap list — Zaki Workspace against the Telegram parity spec (phase 2, 2026-12-05)

> Measured on the running app (production build, seeded data) at **412×915 touch** (phone, Android numbers) and **1536×864** (desktop, Web K then Web A),
> by reading the real element (`getBoundingClientRect` / `getComputedStyle`, real touch drags) and the code (`file:line`). A value that could not be
> measured says `UNVERIFIED`; nothing is guessed. One file per cluster, one table per spec file:
> `G1-chat-list.md` (03, 04, 12 chats/topics, 14, 15) · `G2-conversation.md` (05, 06, 13, 12 messages, 02 in-chat) ·
> `G3-composer-panels.md` (07, 08, 09, 11) · `G4-gestures-motion-colors-sounds.md` (10, 16, 01, 17, 02 app-wide).

## Counts (rows scored per file; a split phone/desktop verdict counts as the worse one)

| File | Rows | Match | Gap (DIFF + MISSING) | Unverified / n/a |
|---|---|---|---|---|
| G1 chat list, forum, avatars | 133 | 24 | 96 | 13 |
| G2 conversation | 250 verdicts | 79 | 143 | 28 |
| G3 composer, panels, menus, select | 118 | 26 | 90 | 2 |
| G4 gestures, motion, colours, sounds | 155 | 47 | 99 | 9 |

⚠️ About 8 of G4's differences are **deliberate** (contrast-gated accent colours, Zaki's own default themes, the Arabic font and line height, no default
double-tap reaction). 🔧 They are listed in the files and are not changed without the owner.

## Decisions the owner must take (they change behaviour, not only size)

| # | Question | Today | Telegram | Recommendation |
|---|---|---|---|---|
| D1 | Phone: tap on a bubble | opens the menu; a long press selects (G3 M-01) | long press opens the menu and starts drag-select | **approved, built (425)**; drag-select not built |
| D2 | Row swipe on the list | three fixed buttons you tap (G1 L-33, G4 GE-22) | one action runs when the swipe passes 0.45 of the row | follow Android; keep the three actions as the swipe presets — built in PR 417 |
| D3 | Desktop numbers taken from the owner's photographed reference (squircle row avatars, row radius 27, capsule, emoji card 358/27, menu radius 27) | reference | Web K: circles, 16, 382×420 / 20 / 16 | **the owner's snapshot wins on desktop («follow the current snapshots as written»): these rows are listed, NOT changed** — say «غيّرها» to follow Web K on any of them |
| D4 | Phone dark palette | Telegram Desktop's blue night | Android Dark Blue / Night | switch the phone tokens to Android Night (contrast gate still applies) |
| D5 | Phone forum strip | 80 px strip of spaces | 64 dp strip of the forum's topics | **settled:** the owner chose the plain list of the real Android app; the strip is gone from the phone (424). The computer keeps its strip, now clickable (426) |

## What was built (status of 2026-12-05)

| PR | What | Closes | State |
|---|---|---|---|
| 408 | Avatars: 7 id-based gradients, first + last initial | G1 A-01…A-04 | done |
| 409 | Phone list: 70 px rows, 52 px avatar, folder strip 36 / chip 28 | G1 L-01/02/05, H-10/H-14 | done |
| 410 | Desktop send 40 px, jump button (44 phone / 48 desktop) with its enter animation | G3 K-08, G2 S-01/03/08/09 | done |
| 411 | Bubble silhouette: near-side 6 px corners, tail, one tick for sent/delivered, pills | G2 B-03/04/08/09/29/32/33 | done |
| 412 | Header 17.5/13.5, pinned bar 49 px, 3-segment pin line, «آخر ظهور الآن» | G2 H-01…H-07, P-04/08/10 | done |
| 413 | Back swipe from anywhere, dim 0.376 → 0, 122 ms leave | G4 GE-14/17/18, TR-01/02/03 | done |
| 414 | Sounds: muted chat silent, 100 ms tick gap, 1 s chime gap, own two-note chime | G4 SO-03/04 | done |
| 415 | Phone menu rows 48 / corner 12 / padding 8 / 6 from the side, delete dialog 356, toast 48 / one at a time | G3 M-08/09/12/28, S-26/30/35 | done |
| 416 | Phone strip as Android's left tabs: 64 wide, 30 picture + name, pill, rows 64 | G1 F-02/03/04/08 | **geometry only** (see below) |
| 417 | A row swiped past 0.45 of its width archives | G1 L-33, G4 GE-22/23 | done |
| 418 | Pin limit 5 and a sortable list of the pins | G1 P-01, P-06 | done, merged |
| 419 | Pull the phone's list down to reveal the archive | G1 H-29, G4 GE-30 | done, merged |
| 420 | A topic's row as the real Android app draws it | G1 (topics) | done, merged |
| 421 | Connection quality: a message shows ~120 ms sooner | — | done, merged |
| 422 | The computer's rail fits a short window without a scroll | owner's report 2026-12-05 | done, merged |
| 423 | A conversation stands once in a folder's list | owner's report 2026-12-05 | done, merged |
| 424 | **D5 settled:** the owner chose «شيله، طابق أندرويد الحقيقي»: the phone's topics screen is a plain full-width list, no strip | G1 F-02/03/04/08 | done, merged |
| 425 | **D1 settled:** on the phone a long press opens the message menu (reactions above, actions below), a tap does nothing | G3 M-01 | open |
| 426 | A click on a picture of the computer's strip opens its chat | owner's report (video) | open |
| 427 | A private chat finds the pair's old chat; read-only report of twins | owner's report (photos) | open |

⚠️ **Not built, and why.** 🔧 each line says what unlocks it.

- **Drag-select after a long press (D1).** The long press opens the menu; continuing to drag to extend a selection is not built. 🔧 One PR when the owner asks.
- **The phone palette (D4).** The night theme's colours are the owner's measured ones and the theme is shared with the desktop, whose snapshot wins (D3). Changing them for the phone alone needs a phone-only token layer. 🔧 The owner decides which snapshot wins on the phone.
- **Pinned topics cap (P-09).** Not built. 🔧 One PR when the owner says go (the pull-down archive, the pin limit of 5 and the sortable pins are built: 418, 419).
- **Motion timings of the message menu and the toast (M-25/M-30, S-33)** keep the owner's measured values (D6).
- **Name under a strip tab is 12 px, not 10:** the repo's text floor.

Everything not named here (the S/M rows inside each file) rides with the PR of its screen; the file row is ticked in the PR that closes it.
