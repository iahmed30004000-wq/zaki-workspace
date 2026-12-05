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
| D1 | Phone: tap on a bubble | opens the menu; a long press selects (G3 M-01) | long press opens the menu and starts drag-select | follow Android (the owner's order) — built in PR 9 |
| D2 | Row swipe on the list | three fixed buttons you tap (G1 L-33, G4 GE-22) | one action runs when the swipe passes 0.45 of the row | follow Android; keep the three actions as the swipe presets |
| D3 | Desktop numbers taken from the owner's photographed reference (squircle row avatars, row radius 27, capsule, emoji card 358/27, menu radius 27) | reference | Web K: circles, 16, 382×420 / 20 / 16 | **the owner's snapshot wins on desktop («follow the current snapshots as written»): these rows are listed, NOT changed** — say «غيّرها» to follow Web K on any of them |
| D4 | Phone dark palette | Telegram Desktop's blue night | Android Dark Blue / Night | switch the phone tokens to Android Night (contrast gate still applies) |
| D5 | Phone forum strip | 80 px strip of spaces | 64 dp strip of the forum's topics | build Android's (owner confirmed 2026-12-05) |

## Order of the fix PRs (small, each with its test and 412×915 + 1536×864 screenshots; stacked while unmerged)

| PR | Closes | Size |
|---|---|---|
| 1 Avatars | G1 A-01…A-04 (readable initials, 7 id-based gradients), desktop circles L-03, online dot A-17 | S+M |
| 2 Phone list geometry | G1 L-01/02/05, H-10/H-14 folder strip 36/28, muted badge colours (G4 CO-13) | S |
| 3 Desktop composer + type | G3 K-08 (send 40 px), G2 T-01 (16 px / 21), jump button S-03/S-01/S-08/S-09 | S |
| 4 Bubble silhouette | G2 B-08/B-09 radii and tails, B-03/B-04 ticks, B-32/B-29/B-33 pills, B-01 inline time (desktop) | M |
| 5 Headers and pinned bar | G2 H-01…H-07, P-04/P-08/P-10 | M |
| 6 Menus and panels | G3 M-07/08/12/19/29, E-01/02/04, K-24/25, phone dim/motion M-25/M-30 | M |
| 7 Back swipe + open/close motion | G4 GE-14/17/18, TR-01/02/03 | M |
| 8 Sounds | G4 SO-03/04 and the missing events (own sounds, credited) | S |
| 9 Select mode, dialogs, toasts, long press | G3 S-07/S-13/S-26/S-30…S-35, D1 | M |
| 10 Forum strip (phone) + topic list (desktop) | G1 F-01…F-04 and the rest of 14 | L |
| 11 Row swipe, archive pull, pin drag-reorder, pin limits | G1 L-33/H-29/P-06/P-01/P-09, G4 GE-22/23/30/40 | L |
| 12 Phone palette + remaining motion | D4, G4 TR-05/06, GE-07/08/10 | M |

Everything not named here (the S/M rows inside each file) rides with the PR of its screen; the file row is ticked in the PR that closes it.
