# Telegram parity spec (phase 1 of the owner's order of 2026-12-05)

> **Goal.** Zaki Workspace looks and behaves like the Telegram clients people know — Android on the phone (< 768 px), Web K / Web A on the
> desktop — "to the millimetre". This folder is the **measuring tape**: real numbers (sizes, radii, colours, durations, thresholds) taken
> from the open-source clients, one file per screen or gesture, each number with the file it came from. It contains **no code of theirs**.
>
> Phase 2 (the gap list and the small PRs that close it) reads from here. A number that is not in this folder is not a requirement.

## What the numbers come from

| Client | Repository | Used for |
|---|---|---|
| Android | `DrKLO/Telegram` (shallow clone, default branch, read on 2026-12-05) | the **phone** layout (< 768 px): dp = css px at 1x |
| Web K | `morethanwords/tweb` (same day) | the **desktop** layout, and the web look of the phone sheet/menus |
| Web A | `Ajaxy/telegram-tt` (same day) | the **desktop** layout, second opinion where Web K and Android disagree |

Source references are `repo-relative/path:line` and name the client. The snapshot is the default branch of each repository on that day; a later change
upstream is not tracked here. Where a value is **server-driven** or simply not in the open source, the file says `NOT FOUND` — nothing is filled from memory.

## The owner's reference of 2026-11-27 («Web A teardown»)

⚠️ That teardown is **not in this repository** (searched `docs/`, `qa/`, `docs/restructure/mockup/`): the nearest thing is `docs/restructure/telegram-parity.md`
(a feature matrix, not numbers) and `docs/restructure/D1-design-system.md`. 🔧 This spec was extracted straight from the Web A source instead; if the owner
sends the teardown file, it is added under `docs/telegram-parity/owner-reference/` and any disagreement with `*.md` here is listed in `99-conflicts.md`.

## License and what we may take (owner's constraints)

- Telegram's clients are **GPL**: we take **numbers and behaviour** only and write our own code. No file, no code block, no stylesheet is copied.
- **No Telegram logo, name, stickers or sound files.** The screen never says "Telegram" (and never a Latin word: `tests/arabic-ui.test.ts`). Our own sounds with the
  same character and length are made in phase 2 (see `17-sounds.md`, credited in `public/brand/CREDITS.md`).
- Arabic, right-to-left: every dp/px value that Android mirrors under RTL is noted as such in the file; the layout is mirrored, the numbers are not.

## Index

| # | File | Screen / gesture |
|---|---|---|
| 01 | `01-colors-themes.md` | palettes per theme (Android Day/Classic/Dark/Night · Web K day/night · Web A light/dark) |
| 02 | `02-typography-icons.md` | fonts, sizes, weights, icon sizes and the main icon set |
| 03 | `03-chat-list-row.md` | the dialog row, badges, swipe actions |
| 04 | `04-chat-list-header-folders-search.md` | header, search, folders strip, FAB, archive row, drawer |
| 05 | `05-chat-header.md` | the conversation header and the bars under it |
| 06 | `06-message-bubble.md` | bubble geometry, tails, grouping, meta, reply, media, service/date pills |
| 07 | `07-composer-attach.md` | input bar, send/mic morph, record gestures, attach sheet |
| 08 | `08-emoji-sticker-gif-panel.md` | emoji / sticker / GIF panel and the reactions picker |
| 09 | `09-context-menu-long-press.md` | long-press / right-click menu |
| 10 | `10-gesture-swipe-reply-archive-back.md` | swipe to reply, swipe back, swipe on a row, pull to archive |
| 11 | `11-select-mode-forward-share.md` | select mode, forward, share, delete dialog, toasts |
| 12 | `12-pinning.md` | pinning chats, messages and topics |
| 13 | `13-scrolling.md` | jump-to-bottom, sticky date, fast scroll, overscroll, loading |
| 14 | `14-forum-topics-view.md` | forum groups and the topics view (Android side avatar strip) |
| 15 | `15-avatars.md` | avatar sizes, shapes, placeholders, online dot, rings |
| 16 | `16-transitions-animations.md` | every animation worth matching, with its curve |
| 17 | `17-sounds.md` | which event plays what, how long, what it sounds like |
| 99 | `99-conflicts.md` | where the three clients disagree and which one Zaki follows |

## Which client wins

- **Phone (< 768 px)** → Android numbers. **Desktop (≥ 768 px)** → Web K; where Web K has no number, Web A.
- Where Android and the web disagree on a *behaviour* (not a size), the phone follows Android and the desktop follows the web client of that layout, and the file says so.
- A behaviour that depends on a feature Zaki does not have (stories, premium, secret chats, bots' mini apps, channels' comments) is marked `n/a for Zaki` and
  is not part of the gap list.

## Rules for the files

1. One table row = one number = one source reference. A range is written as a range.
2. Android values are dp (1 dp = 1 css px at the 412 × 915 reference viewport); fonts in sp (= dp at the default text-size setting).
3. Colours are hex with alpha when it is not 100 %.
4. Durations are milliseconds; curves are named and, where the client defines them by control points, written as `cubic-bezier(a, b, c, d)`.
5. `NOT FOUND` is an answer. A guess is a bug.
