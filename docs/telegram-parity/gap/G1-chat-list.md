# G1 - Gap analysis: chat list row, header / folders / search, pinning (chats + topics), forum topics view, avatars

Measured 2026-12-05 on the running production build (seeded data, owner account, Night theme unless said). Spec files: `03-chat-list-row`, `04-chat-list-header-folders-search`, `12-pinning` (chats and topics only), `14-forum-topics-view`, `15-avatars`. Decisions applied: phone (<768, measured at 412x915 touch) follows ANDROID; desktop (>=768, measured at 1536x864) follows WEB K, then WEB A; forum on phone = Android left tabs strip 64 dp, on desktop = Web K topic list.

How to read: "measured" = `getBoundingClientRect` / `getComputedStyle` in Playwright; `file:line` = constant read in code. UNVERIFIED = could not measure or locate. Sizes: S < 1 h, M < half day, L > half day. Paths are under `src/`; `chat/` = `components/chat/v2/`.

Side effects of the measuring (all reverted): pinned one DM, archived another through `PUT /api/chat/conversations/<id>/me` to see the pin icon and archive row, then unpinned/unarchived both (restore call returned 200 for all four). No message was sent, nothing was deleted. The theme was switched only through the `data-theme` attribute for the Day colour reads.

Key sources of Zaki values: phone row `chat/list/chat-row.tsx`; phone look `app/tg-phone.css`; desktop look `app/desktop.css` (every desktop value is in one media block); search/header `chat/list/list-header.tsx`, `chat/phone/list-bar.tsx`; folders `chat/list/folder-tabs.tsx`; forum phone `chat/topics/*`, `lib/chat/v2/phone/topics.ts`; forum desktop `chat/forum/forum-view.tsx`; avatar `components/ui/avatar.tsx`, `lib/format.ts:228-240`.

---------------------------------------------------------------------------------------------------

## 03 - Chat list row

| ID | Property | Spec (phone Android / desktop Web K, 03 §) | Zaki now | Gap | Size | Fix hint |
|---|---|---|---|---|---|---|
| L-01 | Row height | 70 dp (76 only in three-line mode) / 72 px (03 Row box) | Phone 76 (measured 412x76; `chat-row.tsx:27` `ROW_HEIGHT_PHONE`); desktop 72 (measured; `chat-row.tsx:26`) | Phone DIFF (+6); desktop NONE | S | `chat-row.tsx:27` -> 70 (virtual-rows reads it; update tests that pin 76) |
| L-02 | Avatar size | 52 dp (56 in three-line) / 54 px | Phone 56 (measured 56x56, `size-14` `chat-row.tsx:47`); desktop 54 (measured 54x54, `desktop.css` row block) | Phone DIFF (+4); desktop NONE | S | `chat-row.tsx:47` `tall ? "size-13"` (52 px = `size-[52px]`) |
| L-03 | Avatar shape | circle (r 26) / circle | Phone circle (measured 9999px); desktop SQUIRCLE mask (measured `mask-image` = `--dk-squircle`, border-radius 0) | Phone NONE; desktop DIFF | S | `desktop.css` remove `-webkit-mask`/`mask` + `border-radius:0` on `[data-chat-row] > :first-child` (the "row: 72 high, 27 round" block); keep forum squircle for SPACE rows only (see A-13) |
| L-04 | Avatar start inset | 11 dp (mirrored in RTL) / 9 px (+8 px list padding) | Phone 12 px (measured: avatar right edge 400 of 412; `px-3` `chat-row.tsx:158`); desktop 9 px + 8 px margin (measured avatar right edge 1431, row 1440) | Phone DIFF (+1); desktop NONE | S | phone: `px-[11px]` for tall rows |
| L-05 | Text column start | 72 dp from edge (`messagePaddingStart`) / 72 px | Phone 80 px (measured title right edge 332 of 412 = 12 + 56 + 12 gap); desktop 72 px (measured 1440-1368) | Phone DIFF (+8); desktop NONE | S | follows L-02/L-04 (11 + 52 + 9 = 72): `gap-[9px]` on tall rows |
| L-06 | Title font | 16 dp bold / 16 px, lh 22, bold | Phone 16 px, weight 500 (read) / 600 (unread), lh 20 (measured); desktop same 16/500, lh 20 (`chat-row.tsx:176-177`, `desktop.css` `[data-row-link]`) | DIFF (weight 500 vs bold; lh 20 vs 22 on desktop) | S | weight 700 for tall + desktop, `leading-[22px]` desktop. Note: Zaki also dims read titles (500) - Telegram does not |
| L-07 | Preview font | 15 dp / 16 px, lh 22 | Phone 14 px lh 20 (measured; `text-sm` `chat-row.tsx:246`); desktop 16 px lh 22 (measured; `desktop.css` `[data-row-preview]`) | Phone DIFF (-1); desktop NONE | S | `chat-row.tsx:246` `tall ? "text-[15px]"` |
| L-08 | Preview lines | 1 line ellipsised / 1 line | 1 line, `truncate` (measured h 20 / 22). A SPACE row on phone adds a chips line (3 topic chips, `chat-row.tsx:220`), desktop hides it (`desktop.css` `[data-row-chips]`) | NONE (chips are a Zaki addition) | - | - |
| L-09 | Time font / colour | 12 dp, #848688 day / #787878 night, accent bold while an unmuted counter shows / 12 px, secondary text | 12 px (measured both); colour `fg-muted` (#A9B8C7 phone-night, #AAAAAA desktop-night), accent when unread and unmuted (`chat-row.tsx:203`) | NONE (behaviour matches; weight 400 vs bold on unread) | S | optional: `font-semibold` when unread |
| L-10 | Vertical offsets (title / time / preview) | nameTop 14, timeTop 16, messageTop 39 dp (top of 70) / flex | Phone (row top 316): title top 17.5, time top 19.5, preview top 37.5 (measured). Desktop (row top 350, py 6): title 15, time 17, preview 35 | DIFF (<= 3.5 px) | S | falls out of L-01/L-02: with 70 px and `py-[9px]` the title lands at 14 |
| L-11 | Time format | today HH:mm; 1-6 days weekday; else "MMM dd"; >= 1 year `dd.MM.yy` (A) / same, K shows date with year | `row-preview.ts:20-28`: HH:mm (24 h; phone shows 12 h "3:15 ص" via `fmtTime12`), weekday <= 6 days, else `d/m` with NO month name and NO year | DIFF (old chats show "5/3" with no year; no month name) | S | `row-preview.ts:27` use `Intl` short month + day, add `yy` when year differs (`format.ts` has Arabic month names) |
| L-12 | Unread badge size | 20.67 dp tall, min width = height / 22 px | Phone 20x20 (measured, `chat-row.tsx:264`); desktop 22x22 (measured; `desktop.css` `[data-unread-pill]`) | Phone NONE (-0.67); desktop NONE | - | - |
| L-13 | Badge font | 13 dp bold / 14 px bold | Phone 12 px / 600 (measured); desktop 14 px / 500 | Phone DIFF (-1); desktop DIFF (weight) | S | phone `text-[13px] font-bold`; desktop `font-weight:700` |
| L-14 | Badge paddings / margins | text + 2 x 6.33 dp; right margin 15.67 dp; gap 17 dp / padding 0 7 px | Phone padding 6 px, right margin 12 px (measured time/badge x = 12); desktop padding 6 px | DIFF (phone margin -3.7 dp; desktop padding -1 px) | S | follow L-04 (row `px-[15px]` for the trailing side) |
| L-15 | Unread colour (unmuted) | night #399EF3 / day #229AF0 (A) / primary (K) | Phone-night accent #7EB1E4 (measured rgb(126,177,228)), phone-day #2560A0 (`palettes.ts` tg-night/tg-day accent); desktop-night #8774E1 (measured), desktop-day #3390EC (measured) | Phone DIFF (theme tokens; contrast-gated); desktop NONE | M | theme-level (file 01): the phone tokens are not Android's; do not hand-patch in the row |
| L-16 | Unread colour (muted) | night #454545 / day #BEC3C7 / night #707579, day #c4c9cc | Phone: `bg-surface-2 text-fg-muted` (`chat-row.tsx:265`, = #233140 on #1E2A36: barely visible); desktop day #c4c9cc, night #717579 (`desktop.css:36,1404`) | Phone DIFF; desktop NONE | S | phone: `bg-fg-muted/45 text-surface` (grey filled pill) |
| L-17 | Mention badge | same pill as unread, @ vector 16 dp / same colour, order 2 | "@" in a 20x20 circle in accent (`chat-row.tsx:251-259`); on desktop it stays 20 px next to a 22 px pill; order mention then unread | Phone NONE; desktop DIFF (20 vs 22) | S | `desktop.css` add `[data-chat-row] [role=img][aria-label]` 22 px |
| L-18 | Reaction badge | 16 dp icon in a 25 dp slot / red pill `reactions_filled`, order 1 | No unread-reaction count in the row (`ChatRowDto` has only `mentionsUnread`, `unread`) | MISSING | L | needs a server counter + `chat-row.tsx` badge; low priority (Zaki reactions notify elsewhere) |
| L-19 | Pinned icon (no unread) | `msg_pin_mini` 14 dp in a 17 dp pill behind the time (12 §) or `list_pin` 23x23 / pill with the time (K), icon-only (A) | `Pin` lucide 16 px in the badge slot, fg-muted (`chat-row.tsx:271`, measured 16x16 at row end line 2) - the Web A shape | DIFF vs Android/K pill; NONE vs Web A | S | pill-behind-time needs a new element in the time cluster; keep unless the owner wants the Android pill |
| L-20 | Pinned row tint | none (drawRect commented out) / none | none (measured background transparent for a pinned row, both viewports) | NONE | - | - |
| L-21 | Mute icon | 12 dp `list_mute` after title, #bdc1c4 / 18 px | `BellOff` 14 px (`size-3.5` `chat-row.tsx:187`), fg-muted | DIFF (+2 / -4) | S | 12 px phone, 18 px desktop (`MARK_ICON` size) |
| L-22 | Verified badge | 13 dp, #33a8e6 / not read | `BadgeCheck` 14 px (`verified-badge.tsx:17`, `chat-row.tsx:183`), only a DM and only for staff | DIFF (+1) | S | `[&>svg]:size-[13px]` |
| L-23 | Check marks | `list_check`/`list_halfcheck` 14x12 dp, green day #46aa36 / night #46ADF3; single = sent, double = read / 1.25 rem | Lucide `Check` / `CheckCheck` 16 px (measured 16x16; 14x14 on the space row), accent when read, muted otherwise (`chat-row.tsx:195-201`) | DIFF (size, stroke style, colour) | S | draw two small SVGs 14x12; colour: sent muted, read accent |
| L-24 | Clock (sending) | `MsgClockDrawable`, #75bd5e / #6E6E6E | `RowTicks` = sent / delivered / read (`row-preview.ts:163`): no "sending" state in the row | MISSING | M | outbox state is known in `use-outbox`; surface it in `rowTicks` |
| L-25 | Draft prefix | "Draft:" in `chats_draft` #dd4b39 / danger | `مسودة:` in `text-danger` (`chat-row.tsx:247`) | NONE | - | - |
| L-26 | Typing line | accent text `chats_actionMessage` + animated dots / typing replaces preview | accent text "عم يكتب…" (`chat-row.tsx:148-149`); animated dots UNVERIFIED (not found in `row-preview.ts`) | NONE colour; animation UNVERIFIED | S | add 3-dot animation if absent |
| L-27 | Sender prefix in preview | name in `chats_nameMessage` (#298ACF day, #EBEBEB night) in groups / `--color-chat-username` | Author before preview in groups/topics/spaces, never in DMs (`row-preview.ts:34`), colour `text-fg` (`chat-row.tsx:248`) | Night NONE; day DIFF (fg, not blue) | S | `text-accent` when the row is not selected |
| L-28 | Media thumbnail in preview | 18 dp (19), radius 2 / 20 px r 4 | none: emoji word only ("📎 مرفق", `ar.chat-ui.json:36`) | MISSING | M | DTO would need a thumb url on `lastMessage`; list is cache-driven (`lib/chat/cache/types.ts`) |
| L-29 | Row divider | 1 px #d9d9d9 day / #000 night, inset 72 dp from the text edge, 0 for archive / none (rounded rows) | Phone: transparent (`tg-phone.css:275-279` `border-color: transparent`; measured `rgba(0,0,0,0)`); desktop border 0 | Phone DIFF (no divider; the glass snapshot spec lists one); desktop NONE | S | `tg-phone.css:275` -> `border-color: rgb(var(--border)/.5)` + inset `margin-inline-start:72px` pseudo-element |
| L-30 | Colours of title / preview / time / row bg | night #F1F1F1 / #828282 / #787878 / bg #181819 ; day #1a1d21 / #75787A / #848688 / #fff; K night #fff / #aaa / #aaa / #212121 | Phone-night #F5F7FA / #A9B8C7 / #A9B8C7 / bg #1E2A36; phone-day #0F1923 / #52606B / list bg #FFF; desktop-night #FFF / #AAA / #AAA / #212121 (measured); desktop-day #000 / #707579 / #FFF | Phone DIFF (preview/time lighter than Android night; bg bluer); desktop NONE | M | colours are theme tokens (file 01); do not patch per row |
| L-31 | Hover / pressed / selected | `listSelector` 0x0f000000 ripple; selected overlay r 8 / hover alpha .08, active = primary + white text | Desktop hover #2C2C2C (measured), selected = accent #8774E1 with white 80% sub-text (measured); phone ripple UNVERIFIED (`.zk-tg-ripple` `tg-phone.css:520`) | Desktop NONE; phone UNVERIFIED | - | - |
| L-32 | Row corner radius (desktop) | none (A) / 16 px (K `$border-radius-medium`) | desktop 27 px (measured; `desktop.css` row block `border-radius: 27px`), margin 0 8 | Desktop DIFF (+11) | S | `desktop.css` row block `border-radius: 16px` |
| L-33 | Swipe revealed actions | ONE user-chosen action (mute / delete / read / pin / archive), circular reveal from the right, Lottie icon, label 13 dp bold; commit threshold 0.45 x row width, escape velocity 3500 / none on web | Three static buttons pin / mute / archive, 72 px each = 216 px, flat colours (measured 72x76, 12 px / 600 labels), row slides toward the START edge (rightwards in RTL) and settles open when past half of them (108 px) or flicked (`row-swipe.ts:15,64-67`, `chat-row.tsx:323-404`); no full-swipe commit, no choice of action, no delete / mark read | DIFF | L | `row-swipe.ts`: add a commit threshold at 0.45 x width for the first action + the circular reveal; add a "swipe action" preference; keep the 3 buttons as the settled state if the owner likes them |
| L-34 | Swipe direction | LEFT only in LTR (mirrored in RTL) | toward the start edge, never from the edge strip (`row-swipe.ts` doc, `atStartEdge`) - tested with CDP touch: drag 110 px -> `translateX(110px)`, release -> open at 216 px | NONE | - | - |
| L-35 | Long press (phone) | avatar zone x < 60 dp: chat preview; elsewhere: SELECTION mode with a toolbar | 500 ms (`long-press.ts:5`) opens a dropdown at the row with 10 flat items: pin to my list, archive, mark unread, five mute presets, "new folder...", permanent delete (measured: menu 197x453, radius 12, items 44 px / 14 px). No selection mode, no avatar-zone preview | DIFF | L | selection mode is a separate feature (spec 11); minimum: group the five mute rows into a "كتم" sub-menu, add "mark read" / "delete chat" |
| L-36 | Context menu (desktop) | open in new tab, select, mark read/unread, add to folder (submenu), pin/unpin, mute/unmute, archive, delete... | Right click opens the same 10-item dropdown (measured 216x402, radius 27, items 32 px / 14 px); mute durations flat, no submenu, no "select", no "open in new tab" | DIFF | M | `row-menu.tsx` (`RowMenuItems`, `PersonalItems`): sub-menus for mute and folders |
| L-37 | Folder tags under the row | +3 dp / row 82 px | no folder tags on rows | n/a (Zaki has no tag feature) | - | - |
| L-38 | Premium / emoji status, scam, secret chat | 22 dp view; green secret name | none | n/a (no such concept in Zaki) | - | - |

---------------------------------------------------------------------------------------------------

## 04 - Header, folder tabs, search, FAB, archive row, stories, connection

| ID | Property | Spec (04 §) | Zaki now | Gap | Size | Fix hint |
|---|---|---|---|---|---|---|
| H-01 | Header height | 56 dp / 56 px (K) | Phone 56 (measured `[data-chat-phone-bar]` 412x56); desktop 64 (measured `[data-list-header]` 384x64; `desktop.css` "the head: 64 high") | Phone NONE; desktop DIFF (+8) | S | `desktop.css` `min-height:56px` (search 44 fits) |
| H-02 | Header content | title 20 sp bold (logo span) + search icon / menu button + search input | Phone: brand wordmark image 59x31 (`list-bar.tsx:121-129`), bell, day/night switch, hamburger (opens the app drawer), search folds into a pill under the bar; desktop: hamburger + search + stories row | NONE in spirit (brand mark replaces the title) | - | - |
| H-03 | Search height | 48 dp / 44 px | Phone pill 44 (measured 388x44, `list-bar.tsx:34` `min-h-11`); desktop 43 (measured 308x43; `desktop.css` `input[type=search]`) | Phone DIFF (-4); desktop DIFF (-1) | S | phone `min-h-12`; desktop `height:44px` |
| H-04 | Search radius | pill / height/2 | 9999 (phone) / 22 (desktop) | NONE | - | - |
| H-05 | Search font | 15 dp / inherits 16 | Phone pill text 14 px (`text-sm`), input 16; desktop 16 | Phone DIFF (-1) | S | `list-bar.tsx:34` `text-[15px]` |
| H-06 | Search icon | 24 dp, alpha .6 / 24 px at 1 rem | 16 px (`size-4`, `list-bar.tsx:35`, `list-header.tsx:57`) both viewports | DIFF (-8) | S | `size-6` + `opacity-60` |
| H-07 | Search background / border | text colour alpha .05 light / .07 dark, no border (A); K: day #fff night #181818 + 1 px border #dfe1e5 / #2f2f2f, focus = primary border | Phone `surface-2` solid (#233140), no border; desktop day #F4F4F5, night #2C2C2C (measured; `--dk-search` #0f0f0f is overridden by the surface-2 rule `desktop.css:~160`), border 1.6 px transparent -> accent on focus | Phone NONE (approx); desktop DIFF | S | `desktop.css` night: `background:#181818`; add `border:1px solid var(--border)` |
| H-08 | Search margins | 7 dp sides, top -2 / margin-inline .5 rem | Phone 12 px sides, 8 below (measured pill x 12 / w 388); desktop header padding 13, gap 10 | DIFF (phone +5 dp) | S | `list-bar.tsx:34` `mx-2` |
| H-09 | Pull-to-search (field scrolls away with the list) | first scroll item; max scroll 48 dp (+81 with stories) / none | The pill is inside the rows' scroller (`chat-list-column.tsx:542-548` `head`) and folds with a 150 ms grid-rows transition when scrolled (`tg-phone.css:~500`); not gesture-tested (6 rows do not scroll) | NONE by code, UNVERIFIED by gesture | - | - |
| H-10 | Folder strip height | 36 dp / 48 px | Phone 48 (measured `[data-chat-folders]` 344x48, tabs 44 tall); desktop 48 (measured) | Phone DIFF (+12); desktop NONE | S | `folder-tabs.tsx:78` `min-h-11` -> `min-h-9` on pill + container `h-9` |
| H-11 | Strip container | floating pill inset 9 dp r 16 / pill margin .5 rem r 24, `--section-box-shadow-big` | Phone full pill r 9999 (24), margin 4 12 (measured), shadow card tokens; desktop r 24, margin 0 10 8, shadow `0 1px 8px #0000001a` | Phone DIFF (small); desktop NONE | S | phone `margin-inline: 9px`, radius 16 |
| H-12 | Tab paddings | 12.5 internal, 24 total / padding 0 1 rem, margin 0 .25 rem | Phone 12 px each side (measured), gap 4; desktop 16 px | NONE | - | - |
| H-13 | Tab font | 14 dp bold / 16 px bold | Phone 14 px, 600 selected / 400 others (measured); desktop 16 px / 500 | Phone DIFF (weight); desktop DIFF (weight) | S | `font-bold` on all tabs |
| H-14 | Active indicator | rounded rect 28 dp tall r 14, alpha 31/255 of accent / sliding `-background`, `--light-filled-primary-color` | Phone: the tab itself gets `bg-accent/15` and is 44 tall, r 9999 (measured 74x44; `folder-tabs.tsx:78-80`); desktop: sliding chip 36 tall r 20, accent 11.8% (measured `[data-dk-chip]` 596x36, clip-path) | Phone DIFF (44 vs 28 tall; 15% vs 12%); desktop NONE | S | phone: make the tab `h-7` inside the 36 strip or draw a 28 px chip |
| H-15 | Indicator animation | EASE_OUT_QUINT, colour 320 ms / `.2s ease-in-out` | Phone: UNVERIFIED (class has no `transition` on the selected tab, `folder-tabs.tsx:78`); desktop 300 ms `cubic-bezier(.25,1,.5,1)` (`desktop.css` `[data-dk-chip]`) | Phone UNVERIFIED; desktop DIFF (timing) | S | desktop `transition: clip-path .2s ease-in-out` |
| H-16 | Tab text colours | night #5CC1FF / #8E8E8F, day #298ACF / #777c7f / primary / secondary | Phone-night #7EB1E4 / #A9B8C7, phone-day #2560A0 / #52606B; desktop = primary / secondary-text (measured #8774E1 / #AAAAAA) | Phone DIFF (theme tokens); desktop NONE | M | theme-level (file 01) |
| H-17 | Folder counter badge | 17.33 dp r 11.5, 11 dp bold; active #66ade1 / inactive #c5c9cc / K uses the badge style (22) | Phone 20x20, 12 px / 600, active accent / inactive surface-2 (measured; `folder-tabs.tsx:92`); desktop 20x20, 12 px / 500, inactive #717579 | DIFF (size, colours) | S | phone `h-[17px] text-[11px]`; inactive `bg-fg-muted/40` |
| H-18 | Tab long-press menu | reorder, edit, mute-all, mark all read, show unread only, share, delete | Long press / right click on a CUSTOM folder tab opens "manage" (`folder-tabs.tsx:36-45` `onManage`); built-in tabs (الكل, غير مقروء...) have none; item list UNVERIFIED | UNVERIFIED (partial) | M | list the manage menu items in `list/folder-sheet.tsx` and add mute / mark-read-all |
| H-19 | Tap on the active tab scrolls to top | yes | no `scrollTo` in `folder-tabs.tsx` / `virtual-rows.tsx` for a tab re-tap | MISSING | S | `onClick`: if `on` -> scroll rows box to 0 |
| H-20 | Folder add button | n/a | "+" at the start of the strip, 44x44 (`folder-tabs.tsx:46-62`) | n/a (Zaki feature) | - | - |
| H-21 | FAB size | 48 dp (56 big variant) / 54 px (46 handheld) | Phone 56x56 (measured, `button.tsx:23` `size-14`); desktop 48x48 (measured; `desktop.css` `[data-dk-fab]`) | Phone DIFF (+8, Android big variant); desktop DIFF (-6) | S | phone `size-12`; desktop `54px` |
| H-22 | FAB position | right 20, bottom 14 dp / inline-end 1.25 rem, bottom 1.25 rem | Phone: physical right 16, bottom 80 (above the tab bar; `tg-phone.css:366-372`, measured 340..396 / bottom 80) - deliberate "owner's video"; desktop inline-end 16 / bottom 16 (measured) | Phone DIFF (-4 side, bottom differs by design); desktop DIFF (-4) | S | `tg-phone.css:370` `right:20px`; `desktop.css` `bottom/end:20px` |
| H-23 | FAB colour / icon | `featuredStickers_addButton`, icon 32 dp / primary, 24 px | Phone `--tg-shape` #3E8FD6 night (measured rgb(62,143,214)), lucide `SquarePen` 24; desktop accent #8774E1 night (measured), #2F84D9 day (hover #3390EC; `desktop.css:37`), 24 px | Phone DIFF (icon 24 vs 32); desktop NONE (day base differs from K primary) | S | desktop day `--dk-fab:#3390ec` |
| H-24 | FAB show / hide | slides 40 dp / `translateY(54px)` .2 s overshoot `cubic-bezier(.34,1.56,.64,1)` | Phone: scroll down sinks `translateY(100% + 6rem)` + fade, 200 ms ease-out (`tg-phone.css:377-381,497-499`); desktop `translateY(100px)` 250 ms with the exact overshoot curve (`desktop.css:315-324`) | Phone DIFF (distance); desktop NONE | S | phone `translateY(40px)` |
| H-25 | FAB hidden when | searching, archive, selection | search: the search panel covers it (screenshot); archive folder and selection UNVERIFIED | UNVERIFIED | S | check `data-chat-fab` while `folder==="archived"` |
| H-26 | Secondary FAB (stories camera) | 48 dp, 52 dp above, blurred bg r 18 | Phone 44x44 (measured 346,723), round, surface colour, 12 px above the main FAB | DIFF (-4, pitch) | S | `story-camera-fab.tsx` size-12, bottom offset 68 |
| H-27 | Bottom tabs: bar | `MAIN_TABS_HEIGHT` 56, margin 8 | 55.2 px floating pill r 24, margin 4 sides / 8 below (measured 404x55) | NONE | - | - |
| H-28 | Bottom tabs: item geometry | tab width max 64 dp, active pill 32 dp tall r 16, label 12 dp, icon 29 dp | tab 79.6 wide, active pill 79.6x49 r 16 (measured `[data-tg-tab-pill]`), label 12 px, icon 20x20 (measured) | DIFF (width, pill height, icon) | M | `components/shell` tab bar: icon `size-7`, pill `h-8 px-4` |
| H-29 | Archive row: pull to reveal | row hidden above the list; pull past 0.85 x row height snaps open; parallax .45 -> .25; release 100-350 ms EASE_OUT_QUINT; haptic / n/a (click) | Always-visible first row "المحادثات المؤرشفة" while an archived chat exists (`chat-list-column.tsx:240-262,486`); no pull gesture, no parallax | Phone MISSING (pull gesture); desktop NONE (Web K row at the top) | L | rows scroller `overscroll` handler + a hidden row of 70 px (`PullForegroundDrawable` numbers) |
| H-30 | Archive row look | normal row, full separator, 16 dp bold title + names line, grey avatar / normal row | Row 76 (phone) / 72 (desktop) with a 56/54 circle, `surface-2` bg, grey Archive icon, names line (phone tg only) and a grey count pill (measured 412x76, 368x72) | Row NONE; avatar DIFF (see A-16) | S | - |
| H-31 | Connection status | action-bar title replaced ("Connecting...", "Waiting for network"), 220 ms cross-fade / search placeholder (K) or yellow banner (A) | No connection state in the list header or bar (searched `ConnectionStatus`, `useOnline` only in the composer, `composer-host.tsx:52`) | MISSING | M | `phone/list-bar.tsx` + `list-header.tsx`: read `use-realtime` connection state, swap title / placeholder |
| H-32 | Stories row | 81 dp, item 70, label 11 sp / K 56 px | Desktop: 70 px row, faces 36 in a ring (measured `[data-stories-row]` 384x70); phone: a stack of faces in the bar, the row opens under it (`list-bar.tsx` `stories`), not measured (no stories to open) | Desktop DIFF (-11 vs Android; K partly NOT FOUND); phone UNVERIFIED | S | - |
| H-33 | Search results | filter chips 32 dp (A) / tabs | Phone: a panel with section headers only ("الأشخاص", `list-search-results`), no chips; desktop: 4 tabs 36 px / 14 px (measured الكل, المحادثات, الأشخاص, الرسائل) | Phone MISSING; desktop NONE | M | `chat/info/list-search-results.tsx` add a 32 px chip row (reuse `search-tabs.ts`) |
| H-34 | Column width (desktop) | 360 default, max 480, collapsed 80 (K) | `25vw` = 384 at 1536 (`desktop.css:--dk-list-w`), draggable handle (`chat-list-column.tsx:192`), folds to a 64 rail | DIFF (small) | S | `clamp(360px, 25vw, 480px)` |
| H-35 | Column radius / gap | 24 px (K) | card radius 40 px (measured), margin 16 (`desktop.css:--dk-card-radius`) | DIFF (+16) | S | `--dk-card-radius: 24px` |
| H-36 | Easing tokens | K standard `cubic-bezier(.4,0,.2,1)` .3 s in / .25 s out; overshoot `(.34,1.56,.64,1)` | `--dk-slide` 300 ms `cubic-bezier(.25,1,.5,1)`, `--dk-overshoot` 250 ms `(.34,1.56,.64,1)` (`desktop.css:17-23`) | Overshoot NONE; standard DIFF | S | `--dk-slide: 300ms cubic-bezier(.4,0,.2,1)` |
| H-37 | Left drawer / main menu | Android none (tabs); K slide-out menu | Phone hamburger opens the app drawer; desktop hamburger in the list header | n/a (Zaki has an app-wide nav) | - | - |

---------------------------------------------------------------------------------------------------

## 12 - Pinning (chats and topics)

| ID | Property | Spec (12 §) | Zaki now | Gap | Size | Fix hint |
|---|---|---|---|---|---|---|
| P-01 | Pinned chats limit | 5 default (A), 5 / 10 premium (K), 5 (A web) | 10 per person (`server/chat/read-state.ts:51` `PINS_MAX`; 11th = 422 `chatps.pins_full`, message in `ar.chat-features.json:42`) | DIFF | S | owner decision: 5 (no premium) or keep 10 = K premium value; one constant + the string |
| P-02 | Limit-reached message | sheet with premium upsell | Arabic toast "ما بتقدر تثبّت أكتر من 10 محادثات..." (`row-menu.tsx:123`); the "10" is hard-coded in the string | NONE (behaviour) | S | interpolate `{n}` if P-01 changes |
| P-03 | Pinned block order / new pin position | pinned rows stay on top in their own block; new pin goes to the top (A, K) | Pins float first, newest on top (`list-folders.ts:116-127`, `UserChatOrder` scope `pins`, `read-state.ts:196-214`); verified live: after pinning a chat it moved above the others | NONE | - | - |
| P-04 | Pin icon look | see L-19 | `Pin` 16 px in the badge slot (measured 16x16) | DIFF vs Android/K pill, NONE vs Web A | S | see L-19 |
| P-05 | Pinned row tint | none | none (measured transparent) | NONE | - | - |
| P-06 | Reorder pinned chats | selection mode + drag UP/DOWN (A); grip, `DRAG_SLACK` 8 px (K); handle `list_reorder` 23x23 at `W - iconW - dp(14)` | The server accepts a new order (`PUT /api/chat/order`, `read-state.ts:218`) but the v2 list has no drag, no handle, no "move up/down": only `chat-home.tsx:29` (old home) writes orders. Pinned order = pin time only | MISSING | M | `virtual-rows.tsx`: pointer-drag inside the pinned block (slack 8 px), write scope `pins`; handle in the badge slot while in "arrange" mode |
| P-07 | Pin / unpin menu entries | "Pin" id 100/108, "Unpin"; undo toast 1600 ms / `ChatList.Context.Pin` | "تثبيت بقائمتي" / "إلغاء التثبيت" (`row-menu.tsx:161`), swipe button "تثبيت" (`chat-row.tsx:307`); success toast with no Undo (`usePersonalCall`, `row-menu.tsx:109`) | DIFF (no undo, wording says "my list") | S | add an Undo action to the toast (1600 ms) |
| P-08 | Pin limit per folder | 100 / 100 (200 premium) | none; one global pin list, pins float in every folder (`list-folders.ts`) | n/a (no per-folder pins) | - | - |
| P-09 | Pinned topics limit | 3 (A) / 5 (K) per group | Manager's pin of a topic has NO cap (`server/chat/topics.ts:287-293` `setTopicPinned`); personal pins of topics share the 10 | DIFF (cap missing) | S | count `pinnedAt != null` topics of the space in `setTopicPinned`, 422 over 5 |
| P-10 | Pinned topic look | pin icon in the tab pill (alpha .06, r 6) / a pinned block at the top | Pin icon 16 px in the badge slot (`topic-row.tsx` `rowPinned`), sorted first (`topicGroupOf` "m"/"p", `list-folders.ts:92`) | NONE vs Web A; DIFF vs A tab pill (strip has no pin look, F-07) | S | - |
| P-11 | Topic menu | pin/unpin, reorder (only when pinned), edit, mute, close/restart, delete | `RowMenuItems`: pin for everyone, archive topic, delete empty; personal items; reorder only for GROUPS (`group-arrange.tsx`); no edit / mute-for-all entries in the strip | DIFF | M | `row-menu.tsx:295` add "reorder pinned" once P-06 exists |
| P-12 | Two kinds of pin | one (per person) | Two: the person's own (`pinnedByMe`, "لإلي بس") and the managers' pin of a topic for everybody (`pinned`) | n/a (Zaki-specific, documented) | - | - |
| P-13 | Unpin scope ("for me / for everyone") | does not exist in any client | none | NONE | - | - |
| P-14 | Pin / reorder animation | NOT FOUND in spec | rows that change place slide 150 ms (FLIP, `lib/chat/v2/phone/motion.ts:2`) | - (spec has none) | - | - |

---------------------------------------------------------------------------------------------------

## 14 - Forum topics view

Phone follows Android `TopicsTabsView` LEFT strip (64 dp); desktop follows Web K topic list.

| ID | Property | Spec (14 §) | Zaki now | Gap | Size | Fix hint |
|---|---|---|---|---|---|---|
| F-01 | What the left strip holds | the TOPICS of the open forum, one tab each (30 dp icon + 10 dp label) | The strip holds the SPACES of the chat list (those with topics; `lib/chat/v2/phone/topics.ts:21-26` `stripRows`); topics are rows in the panel beside it (screenshot `m-forum.png`) | DIFF (structure) | L | decide with the owner: either keep "spaces strip" (Telegram multi-column) or rebuild `topic-strip.tsx` over `forumItems()` |
| F-02 | Strip width | 64 dp (`SIDE_TABS_WIDTH`), container margin 7 | 80 px (measured 80x791; `TOPICS_SIZE.stripPx` `topics.ts:10`) | DIFF (+16) | S | `stripPx: 64` + re-fit avatars |
| F-03 | Strip item | icon 30 dp (mono 28), label 10 dp, counter 11 dp | Avatar 55x55 r 15 (measured), pitch 75, NO label; counter badge 23 px tall (`topics.ts:11-18`) | DIFF | M | 30 px icon + 10 px one-line label under it; pitch ~56 |
| F-04 | Strip container | glass pill, side radius 16, padding 7 | flat full-height ground with a 1 px border at the end (`phone-topics-screen.tsx` `data-topics-ground`) | DIFF | M | rounded glass panel `inset-y-2 start-2 rounded-2xl` |
| F-05 | Selection marker | selection line radius 2.33, animation 320 ms EASE_OUT_QUINT; pinned tab pill 56 wide r 6 | 4 px accent bar on the screen edge, `rounded-e-full`, slides 200 ms (`topic-strip.tsx`, `motion.ts:171` `topicsBarMs`) | DIFF (timing 200 vs 320; shape) | S | `topicsBarMs: 320` |
| F-06 | Strip long-press menu | pin/unpin, reorder, edit, mute, close, delete | none (strip items are plain links, `topic-strip.tsx`) | MISSING | M | wire `useRowMenuGestures` to the existing row menu |
| F-07 | Strip scroll-edge fade / show-hide | 12 dp gradient 320 ms / show-hide 380 ms EASE_OUT_QUINT | none; collapse of the list into the strip 300 ms with a custom curve (`motion.ts:169`, `TG_TOPICS_EASE`) | DIFF | S | mask-image gradient 12 px |
| F-08 | Topic row height | 64 dp / 64 px (K `itemSize`), 65 (A web) | Phone 69 (measured 332x69; `TOPICS_SIZE.rowPx`); desktop 72 (shared list row, measured) | DIFF (+5 phone, +8 desktop) | S | phone `rowPx:64`; desktop topic rows need their own `64` item size in `virtual-rows` |
| F-09 | Topic icon | 28 dp bubble at left 10 / 22 px inline before the title | Phone 20 px emoji or `#` tile inline before the title (measured 20x20; `topic-row.tsx:30-50`); desktop a 48 px round avatar with the emoji (measured 48x48, `dkTopicLead` / `GroupFace`) | Phone DIFF (-8); desktop DIFF (48 avatar vs 22 inline) | M | desktop: render `TopicIcon` inline (22 px) and drop the 48 avatar for topics |
| F-10 | Topic icon colours | 6 server colours as gradients (dark, light pairs), 1 dp stroke, General = grey drawable | 6 theme categorical tokens by id hash (`lib/chat/v2/topic-icon.ts:5-11` `bg-cat-1..6`), flat, `#` glyph; "عام" system topic grey | DIFF (palette, no gradient) | S | map to the six pairs in 14 §Topic icon colours as tokens |
| F-11 | Title / preview / time | 16 bold / 15 / 12 | Phone title 16/500 lh 24, preview 16 lh 24, time 14 px (measured), unread pill 22 tall; desktop = list row (16/500, 16/22, 12) | Phone DIFF (time 14 vs 12, preview 16 vs 15); desktop NONE | S | `topic-row.tsx:96,76` `text-xs` for time, `text-[15px]` preview |
| F-12 | Divider | inset 50 dp; full-width after the last pinned | `border-b border-border/60` full width on every topic row (`topic-row.tsx` `ROW_BOX`) | DIFF | S | inset 12 px start |
| F-13 | Unread counter colour | `topics_unreadCounter` #4ecc5e fill alpha 40, muted alpha 30 | solid accent pill (muted: fg-muted/60) | DIFF | S | tinted fill |
| F-14 | Closed / muted topic marks | lock icon (A web); muted icon | `Lock` and `BellOff` 14 px (`topic-row.tsx` `MARK_ICON`) | NONE | - | - |
| F-15 | General topic | topic id 1, special drawable, hide/unhide by swipe | "عام" is a topic GROUP row with 🗂️ (measured); no hide/unhide swipe | DIFF (hide missing) | M | n/a unless the owner wants a hidden General |
| F-16 | Phone header | action bar 56 dp with topic count / chat title | 56 px (measured), avatar 45 r 13 (29%), title 17 px / 500, subtitle = member count, search + menu icons (`phone-topics-screen.tsx`) | NONE | - | - |
| F-17 | Desktop container | `.topics-container` full column; floating mode leaves 5 rem (80 px) of the list, border-inline-start 1 px | The panel covers the list column and leaves an 80 px strip of the chat list (measured panel 304 = 384 - 80, `chat-list-column.tsx` `dkStrip`) | NONE | - | - |
| F-18 | Desktop header | `.sidebar-header` 56, padding 0 .75 rem | 56 (measured 304x56): close X, space picture 36, name 16/600 + count, "+" new topic, "new group" (`forum-view.tsx:125-190`) | NONE | - | - |
| F-19 | Desktop panel enter animation | `transform var(--transition-standard-in)` | `--dk-layer` 300 ms `cubic-bezier(.33,1,.68,1)` for the slot (`desktop.css:18`); panel animation UNVERIFIED | UNVERIFIED | S | - |
| F-20 | Desktop open / selected marker | active row = primary background (desktop) | the shared row: selected = accent bg + white text (measured on the list; topic rows reuse it) | NONE | - | - |
| F-21 | Pinned topics | see P-09..P-11 | see P | see P | - | - |
| F-22 | Android side panel 288 dp / tablet two-column / swipe between topics | exists on Android only | Zaki: swipe 56 px between SPACES (`motion.ts:178` `topicsSwipePx`) | n/a (Zaki has no 288 dp panel) | - | - |

---------------------------------------------------------------------------------------------------

## 15 - Avatars

| ID | Property | Spec (15 §) | Zaki now | Gap | Size | Fix hint |
|---|---|---|---|---|---|---|
| A-01 | Initials colour | white `avatar_text` #FFFFFF / `#fff !important` / white | `text-surface` (`avatar.tsx:57`): the PAGE surface, i.e. DARK on a dark disc in every dark theme. Measured: rgb(26,37,48) on rgb(59,42,111) = contrast about 1.3:1 (phone-night), rgb(33,33,33) on the same = about 1.4:1 (desktop-night); legible only in Day. The comment in the file says "white initials" | DIFF (looks broken: initials almost invisible on every row) | S | `avatar.tsx:57` `text-white` (and `text-on-photo`) |
| A-02 | Colour choice | 7 slots by `abs(id mod 7)`, never by name | `hsl(hash(name) % 360, 45%, 30%)` (`format.ts:228-234` `avatarHue`, `avatar.tsx:59`): by NAME (a rename changes the colour), 360 hues | DIFF | M | `Avatar` takes an `id`; `slot = abs(hash(id)) % 7` (ids are cuids: use a stable string hash) |
| A-03 | Fill | vertical linear gradient top -> bottom per slot (A, K); Web A white -300% start | flat colour, `backgroundColor` only (measured `backgroundImage: none`) | DIFF | S | `linear-gradient(top,bottom)` from the table in 15 §Slot gradients (phone: Android values, e.g. cyan #5BCBE3 / #359AD4; desktop: Web K, cyan #53EDD6 / #28C9B7) |
| A-04 | Slot colours | red #FF845E/#D45246, orange #FEBB5B/#F68136, violet #B694F9/#6C61DF, green #9AD164/#46BA43, cyan, blue #5CAFFA/#408ACF, pink #FF8AAC/#D95574 | none of them; all discs are dull 30%-lightness hues (measured e.g. rgb(58,42,111), rgb(88,111,42)) | DIFF | S | with A-03; tokens in `palettes.ts` or a small const |
| A-05 | Letters rule | first char of the first word + first char of the LAST word; one word -> 1 letter (K) | `initials()`: first char of each word, first TWO words (`format.ts:236-240`): "عمر أحمد النابلسي" gives "عأ" not "عن"; one word gives 1 letter (OK); fallback "?" | DIFF | S | `letters[0] + letters[letters.length-1]` |
| A-06 | Letter case | upper-cased (CSS in K, code in A) | no `uppercase` (`avatar.tsx`, `initials()`); a Latin name typed in lower case shows lower-case initials | DIFF | S | `uppercase` class |
| A-07 | Font size | ~0.36-0.37 x diameter (19.4 at 54, 14.4-14.8 at 40) | fixed per call site: 14 px at 54-56 (ratio .25; `chat-row.tsx:65` `text-sm`), 12 px at 32 (.375), `text-lg` at 55, 45 (`topic-strip.tsx`) | DIFF | S | `style={{fontSize: size * .37}}` inside `Avatar` |
| A-08 | Font weight | 500 (A, K) / 700 (A web) | 700 (measured) | NONE vs Web A; DIFF vs A/K (trivial) | S | `font-medium` |
| A-09 | Row avatar size | 52 (56 three-line) / 54 | phone 56, desktop 54 | see L-02 | - | - |
| A-10 | Sender avatar beside a bubble | 42 dp / 40 px (K) / 34 (A web) | 32x32 on both viewports (measured `[data-message-row]` avatars 32x32, 12 px initials) | DIFF (-10 / -8) | M | message cluster `bubble/*` sender column + reply bar offsets |
| A-11 | Conversation header avatar | 42 nominal (40 drawn) / 40 | 40x40 on both viewports (measured, topic header: emoji disc `size-10`) | NONE | - | - |
| A-12 | Profile avatar | ~100 (r 50) / 120 | desktop 120 (`info-panel.tsx:135` `DeskProfileHero`, code); phone 112 (`info-panel.tsx:153` `size-28`), not measured live | Desktop NONE (UNVERIFIED live); phone DIFF (+12) | S | `size-[100px]` phone |
| A-13 | Forum avatar shape | rounded square r 16 on 52-56 (~29-31%) / 37% (K) / 33.3% (A web) | SPACE (forum) rows in the LIST are circles on phone (measured `MW` 56x56 r 9999) and squircle on desktop (like everyone); the topics-screen strip is r 15 on 55 (27%) and header r 13 on 45 (29%) | List rows DIFF; strip / header NONE | S | `RowAvatar` for `kind==="SPACE"`: `rounded-[30%]` (phone) |
| A-14 | Saved messages avatar | own gradient #69BDF9 / #409FE1 (A) / saved gradient | solid accent disc with a bookmark (`chat-row.tsx:51`; measured rgb(126,177,228) phone, rgb(135,116,225) desktop) | DIFF (flat accent) | S | gradient `#69BDF9 -> #409FE1` |
| A-15 | Archive avatar | `AVATAR_TYPE_ARCHIVED` / #B8C2CC -> #9EAAB5 | `surface-2` disc with a grey Archive icon (`chat-list-column.tsx:250`, measured rgb(35,49,64)) | DIFF | S | gradient grey pair |
| A-16 | Deleted account / hidden author glyph | glyph avatar (A, K, A web) | none: initials of the name | MISSING | S | `Avatar` `kind="deleted"` |
| A-17 | Online dot | inner 10 on a 14 ring in page bg, #4BCB1C / #37A4F9 (A); 14 incl. 2 px ring, bottom-right (K / A web); grows ~150 ms / 200 ms | none on list rows or header avatars (only the mention list `mention-list.tsx:35` and the group-info members `info-tabs.tsx:657`); `ChatRowDto` has no presence field | MISSING | M | presence in the row DTO (server) + a dot in `RowAvatar`; hidden for bots |
| A-18 | Story ring stroke | unread 2 / read 1.3 (A); 2 x size/54 (K) | `border-2` both (`stories-row.tsx:16`; unread accent, read `border-border`) | Unread NONE; read DIFF (2 vs 1.3) | S | `border` (1 px) for seen |
| A-19 | Story ring colours | unread diagonal gradient #2C9EFC -> #2FC183 (A) / #34C76F -> #3DA1FD at 215.87 deg (K); read grey | unread solid accent, read border token | DIFF | S | `conic/linear-gradient` border via `background-clip` |
| A-20 | Ring inset / segments | photo inset 4 / 3 dp; one arc per story (A: 16 steps; K dashed circle) | `p-0.5` (2 px) gap; one unbroken ring, no per-story segments (`stories-row.tsx`) | DIFF (inset), MISSING (segments) | M | SVG ring with N arcs |
| A-21 | Photo avatar | circle, cover | circle, `object-cover`, falls back to initials on error (`avatar.tsx:44-47`) | NONE | - | - |
| A-22 | Web size ladder / Web A mini sizes | 16 ... 162 / micro 16 mini 24 tiny 32 small 34 medium 44 large 54 | Tailwind sizes in use: 28, 32, 36, 40, 44, 45, 48, 55, 56, 96, 112, 120 (many call sites, no shared ladder) | DIFF (no ladder) | M | `Avatar size` prop with the ladder, fold call sites over time |

---------------------------------------------------------------------------------------------------

## Counts

- 03 row: 6 match, 28 gap (of which 3 wholly MISSING), 2 unverified, 2 n/a
- 04 header / folders / search: 4 match, 28 gap (of which 4 wholly MISSING), 3 unverified, 2 n/a
- 12 pinning (chats, topics): 5 match, 7 gap (of which 1 wholly MISSING), 0 unverified, 2 n/a
- 14 forum: 6 match, 14 gap (of which 1 wholly MISSING), 1 unverified, 1 n/a
- 15 avatars: 3 match, 19 gap (of which 2 wholly MISSING), 0 unverified, 0 n/a
- TOTAL: 24 match, 96 gap, 6 unverified, 7 n/a = 133 rows. A row that matches on one viewport and differs on the other is counted once, as a gap. 'n/a' rows and the spec's NOT FOUND rows are not requirements.

## TOP 10 gaps by visual impact

1. **A-01 initials unreadable** - dark text on a dark disc (about 1.3:1) on every avatar in every dark theme; S, one class. Biggest visible defect.
2. **A-02 / A-03 / A-04 avatar colours** - flat, name-hashed, dull; Telegram uses 7 vertical gradients by id (colour never changes on rename). M.
3. **L-01 / L-02 / L-05 phone row geometry** - 76 / 56 / text at 80 instead of 70 / 52 / 72; the whole list is taller and looser than Android. S.
4. **F-01..F-04 phone forum strip** - 80 px strip of SPACES with 55 px tiles and no labels, instead of the 64 dp strip of TOPICS (icon 30 + label 10, glass panel). L.
5. **L-03 / L-32 desktop rows** - squircle avatars and 27 px row radius where Web K has circles and 16 px. S.
6. **H-10 / H-14 phone folder strip** - 48 px strip with 44 px chunky tab chips instead of 36 / 28; bold 14 text not bold. S.
7. **L-33 swipe** - three static 72 px buttons, no single-action full swipe with the circular reveal (threshold 0.45). L.
8. **L-35 / L-36 long-press and context menu** - a 10-item flat dropdown (five mute rows) instead of selection mode / grouped menu. L / M.
9. **H-29 archive pull-to-reveal** - archive row is permanent, no pull gesture. L.
10. **A-17 online dot, P-06 pinned drag-reorder, H-31 connection status** - three absent features that Telegram users notice (M each). (Close behind: L-15 phone accent #7EB1E4 vs Android #399EF3, a theme-level gap.)

## n/a for Zaki

- L-37 folder tags on rows, L-38 premium / emoji status / scam / secret chat (no such concepts in Zaki).
- H-20 the "+" folder tab (Zaki feature, not in Telegram), H-37 left drawer (Zaki has an app-wide nav; Android removed its drawer).
- P-08 per-folder pin limit (Zaki pins are one list), P-12 two pin kinds (person's own vs manager's topic pin: Zaki-specific, documented in `server/chat/read-state.ts`).
- F-22 Android 288 dp side panel and tablet two-column (no such layout in Zaki; the phone uses the strip, the desktop the 80 px strip).
- 12 (pinned MESSAGES bar, pin dialogs, service messages): another agent's cluster.

## Notes for whoever fixes this

- Desktop values are all in `app/desktop.css` (one media block, frozen by `tests/desktop-freeze.test.ts`); the phone is `app/tg-phone.css` + the row components. Changing `ROW_HEIGHT_PHONE` / `TOPICS_SIZE` touches virtual-row tests.
- Several "phone colour" gaps (L-15, L-16, L-30, H-16) are theme-token gaps: the phone remaps to `tg-night` / `tg-day` (`palettes.ts:401-500`, `TG_PHONE_ART`), whose accent (#7EB1E4 / #2560A0) differs from Android's #399EF3 / #229AF0 because those tokens are held to a contrast gate. Do not fix per row.
- Source-quirk rule from `99-conflicts.md` applies: never copy Android's `|| true` font block (effective sizes 16 / 15).

## Screenshots (current state)

All under `/tmp/claude-0/s/596211139092/scratchpad/gap/G1/` (scratch, not in the repo):
- `/tmp/claude-0/s/596211139092/scratchpad/gap/G1/m-list.png` - phone list (Night): dull avatars with dark initials, folder strip 48, pill, FAB 56.
- `/tmp/claude-0/s/596211139092/scratchpad/gap/G1/d-list.png` - desktop list card (Night): squircle avatars, 27 px rows, 48 FAB.
- `/tmp/claude-0/s/596211139092/scratchpad/gap/G1/m-pinned.png` - phone with a pinned chat (icon in badge slot) and the archive row at the top.
- `/tmp/claude-0/s/596211139092/scratchpad/gap/G1/m-swipe-open.png` - phone swipe open: pin / mute / archive buttons 72 px each.
- `/tmp/claude-0/s/596211139092/scratchpad/gap/G1/m-forum.png` and `/tmp/claude-0/s/596211139092/scratchpad/gap/G1/d-forum.png` - forum on phone (80 px spaces strip + topic rows 69 px) and desktop (panel + 80 px strip).
- Also: `m-rowmenu.png`, `d-rowmenu.png` (long-press / right-click menus), `m-search.png`, `d-selected.png`, `m-list-tg-day.png`, `d-list-day.png`.
- Measuring scripts: `m1.js m2.js m3.js swipe.js lp.js forum4.js pin.js day.js` in the same folder.
