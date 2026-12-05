# 03 - Chat list row (the dialog row)

Numbers read from the three open-source clients. Nothing here is guessed: a value that was not read is marked NOT FOUND.
No code is copied; only numeric facts and short behaviour descriptions with `path:line` references.

Path shorthands used in every table:

- `A:` = `/home/user/drklo/telegram/TMessagesProj/src/main/java/org/telegram/` (Android; dp = px at 1x; `AndroidUtilities.dp`)
- `AR:` = `/home/user/drklo/telegram/TMessagesProj/src/main/` (resources: `res/`, `assets/`)
- `K:` = `/home/user/morethanwords/tweb/src/` (Web K; 1rem = 16px)
- `W:` = `/home/user/ajaxy/telegram-tt/src/` (Web A; 1rem = 16px)

Snapshot warning: the Android snapshot is the new "glass" UI generation and the Web K snapshot is the new rounded-column redesign. Numbers below describe THESE snapshots, not older releases.

## Sources

| Client | File | Contents |
|---|---|---|
| Android | `A:ui/Cells/DialogCell.java` | layout constants (173-178), height (1065-1095), geometry (2490-2540), paints (1311), badges (1288-1297, 5380+), pin pill (4230-4265), divider (4893-4913), swipe draw (3910-4075), check status (3149-3220) |
| Android | `A:ui/DialogsActivity.java` | swipe controller (2412-2700), action ids (707-717), long-press (8318), pin menu and limits (8700-8800) |
| Android | `A:ui/ActionBar/ThemeColors.java` (lines 136, 229-277) | default (day) colour values |
| Android | `A:ui/ActionBar/Theme.java` (7363, 7521, 7622-7626) | divider stroke, count/time paints |
| Android | `AR:assets/night.attheme`, `day.attheme` | night / day theme overrides (signed decimal ARGB, converted to hex) |
| Android | `A:messenger/LocaleController.java:2866` | `stringForMessageListDate` time rule |
| Android | `A:messenger/SharedConfig.java:639` | `useThreeLinesLayout` default |
| Web K | `K:scss/base.scss:1742-1810` | `.chatlist-chat` row typography |
| Web K | `K:scss/partials/_row.scss`, `_chatlist.scss`, `_badge.scss` | row padding, avatar, hover, pin pill, badges |
| Web K | `K:components/autonomousDialogList/dialogs.ts:406` | `itemSize: 72` |
| Web K | `K:components/dialogElement.ts:176` | `BADGE_SIZE = 22` |
| Web K | `K:components/folderTags/dialogFolderTags.tsx:18` | tagged row height 82 |
| Web K | `K:helpers/themeController.ts:127-200` | colour tokens |
| Web K | `K:helpers/date.ts:119` | `formatDateAccordingToTodayNew` |
| Web K | `K:components/dialogsContextMenu.ts` | context-menu items |
| Web K | `K:components/dialogsPinnedReorder.ts`, `helpers/dom/sortable.ts:23` | drag reorder |
| Web A | `W:components/left/main/Chat.scss`, `W:components/ui/ListItem.scss` | row geometry |
| Web A | `W:components/left/main/ChatBadge.module.scss` | badges |
| Web A | `W:components/left/main/hooks/useChatListEntry.tsx` | last-message line logic |
| Web A | `W:global/helpers/peers.ts:112` | sender-name rule |
| Web A | `W:util/localization/dateFormat.ts:193` | `formatCompactTimestamp` |
| Web A | `W:config.ts` | `CHAT_HEIGHT_PX = 72` and related |
| Web A | `W:components/common/Avatar.tsx:57-59` | avatar sizes |

## Numbers

### Row box and avatar

| Property | Android | Web K | Web A | Source refs |
|---|---|---|---|---|
| Row height (default) | 70dp + 1px divider (`heightDefault = 70`) | 72px (`itemSize: 72`) | 72px (`CHAT_HEIGHT_PX`; 9px pad + 54px avatar + 9px pad) | A `DialogCell.java:173-178,1065-1095`; K `dialogs.ts:406`; W `config.ts` |
| Row height, "three lines" mode | 76dp (`heightThreeLines`); setting default OFF | NOT FOUND (no such mode) | NOT FOUND | A `SharedConfig.java:639` |
| Row height with folder tags | +3dp (`addHeightForTags`) | 82px | NOT FOUND as a single const; `.info.has-tags` is 3.75rem (60px) and rows 1.25rem | A `DialogCell`; K `dialogFolderTags.tsx:18`; W `Chat.scss` |
| Two-line name (wrapped title) | +20dp | not applicable (single line, ellipsis) | not applicable | A `DialogCell.java:1065-1095` |
| Avatar size | 52dp (two-line mode); 56dp in three-lines mode | 54px (`.row-media-bigger` 3.375rem) | 54px (`large` 3.375rem) | A `DialogCell.java:2518-2540,759`; K `_row.scss`; W `Avatar.tsx:57-59` |
| Avatar corner radius | 26dp (`setRoundRadius(dp(26))`) = circle | circle | circle | A `DialogCell.java:759` |
| Avatar start inset | 11dp (`avatarStart = 11`), in RTL mirrored to the right | 9px (.5625rem) from row edge; list has 0 .5rem side padding | 9px (.5625rem) | A `DialogCell.java:173`; K `_row.scss`, `_chatlist.scss`; W `ListItem.scss` |
| Avatar top | dp(9) (two-line); dp(11) (three-lines) | row is flex-centred (padding-block .375rem) | flex-centred | A `DialogCell.java:2490-2540` |
| Text column start | `messagePaddingStart = 72`dp | 4.5rem = 72px (`.row-with-padding`) | 72px (9 + 54 + gap) | A `DialogCell.java:174`; K `base.scss:1742-1810` |
| Row side padding | NOT FOUND (full width) | `ul.chatlist` padding 0 .5rem (0 on handhelds); `.row` padding-inline 1rem | `--chat-list-inline-inset: .5rem` | K `_chatlist.scss`, `_row.scss`; W `_variables.scss:318` |
| Row corner radius | none (selection overlay radius dp(8) x cornerProgress) | `$border-radius-medium` 16px | `--border-radius-list-item` 1rem (0 on iOS/Android and below 600px width) | A `DialogCell.java:4098-4147`; K `base.scss`/`variables.scss`; W `ListItem.scss` |

### Text: sizes, baselines, lines

| Property | Android | Web K | Web A | Source refs |
|---|---|---|---|---|
| Title font | 16dp bold (paint index 1; `buildLayout` has `\|\| true`, so index 0 with 17dp is never used here) | 16px, line-height 22px, bold peer-title | 1rem (16px) semibold | A `DialogCell.java:1311`; K `base.scss:1742-1810`; W `Chat.scss` |
| Title baseline / top | `nameTop = dp(14)` (dp(10) in three-lines); `-dp(8 or 9)` with tags | `.row-row` height 1.375rem | line-height 1.5 (body) | A `DialogCell.java:4184` |
| Preview font | 15dp (paint index 1) | 16px, line-height 22px, `.row-subtitle-row` margin-top .125rem | 1rem (16px) | A `DialogCell.java:1311`; K `base.scss`; W `Chat.scss` |
| Preview top | `messageTop = dp(39)` | stacked under title row | stacked | A `DialogCell.java:2518-2540` |
| Preview line count | 1 line, ellipsised (plain `StaticLayout`); three-lines mode: 2 lines, 1 if a sender-name line exists | 1 line | 1 line | A `DialogCell.java:2856-2864` |
| Time font | 12dp (`dialogs_timePaint`); 12dp bold for muted counter state | 12px (`--line-height-12`) | .75rem (12px) | A `Theme.java:7622-7626`; K `base.scss`; W `Chat.scss` |
| Time top | `timeTop = dp(16)` (dp(13) three-lines) | top-aligned in title row (`.row-title-right-secondary`) | `.LastMessageMeta` in title row | A `DialogCell.java:2518-2540` |
| Time right edge | `timeLeft = W - dp(15) - timeWidth` (LTR); dp(15) from left in RTL | inside `.row` padding-inline 1rem | inside button padding | A `DialogCell.java` time block |
| Title max width | `W - nameLeft - dp(14+8) - timeWidth` (LTR); RTL uses `dp(messagePaddingStart+5+8)` | flex, ellipsis | flex, ellipsis | A `DialogCell.java` |
| Title details gap | n/a | `.dialog-title-details` .75rem, margin-start .5rem | n/a | K `_chatlist.scss` |
| Message right limit | `messageWidth = W - dp(messagePaddingStart + 20 - (RTL ? 0 : 12))` | flex | flex | A `DialogCell.java:2518-2540` |
| Message left (text) | `dp(messagePaddingStart + 4)` LTR, `dp(22)` RTL | .row-with-padding 72px | 72px | A `DialogCell.java:2518-2540` |
| Media thumbnail in preview | 18dp (19dp variant), 2dp apart, radius dp(2) (dp(18) round video) | 1.25rem (20px), radius .25rem, margin-end .375rem | NOT FOUND | A `DialogCell.java`; K `_chatlist.scss` |
| Typing line shift | typing/message cross-fade offset dp(14) (`typingAnimationOffset`) | `.peer-typing-text` translateY(-2px) | NOT FOUND | A `DialogCell.java`; K `_peerTyping.scss`/`_chatlist.scss` |

### Badges (unread, mention, reaction, pin, mute, error)

| Property | Android | Web K | Web A | Source refs |
|---|---|---|---|---|
| Unread badge height | 20.666dp (`BADGE_SIZE`) | 22px (`.badge` 1.375rem; `BADGE_SIZE = 22`) | 22px (min-width and height 1.375rem) | A `DialogCell.java:1288-1297`; K `_badge.scss`, `dialogElement.ts:176`; W `ChatBadge.module.scss` |
| Badge width | text width + 2 x 6.333dp (`BADGE_TEXT_PADDING`), min text width 8dp | padding 0 .4375rem (7px); min-width = height | padding 0 .4375rem; min-width 1.375rem | same |
| Badge radius | 11.5dp (pill); forum/folder "bubble" path 10.33dp + 2dp outline stroke | size/2 (pill) | .75rem (12px) | A `DialogCell.java:5380+`; K `_badge.scss`; W `ChatBadge.module.scss` |
| Badge font | 13dp bold (`dialogs_countTextPaint2`; `countTextPaint` 12dp) | .875rem (14px) bold | .875rem, weight medium, line-height 1.4375rem | A `Theme.java:7521`; K `_badge.scss`; W `ChatBadge.module.scss` |
| Badge text baseline | `countTop + dpf2(3)` (mention text +dp(4)) | line box | line-height 1.4375rem | A `DialogCell.java:5380+` |
| Badge top | `countTop = dp(38)` (topic row dp(35); three-lines dp(42.33)) | bottom row of the row, right | bottom row, margin-inline-start .5rem | A `DialogCell.java:2518-2540` |
| Badge right margin | `BADGE_MARGIN = 15.666`dp | row padding-inline 1rem | row padding | A `DialogCell.java:1288-1297` |
| Gap between badges | `BADGE_GAP = 25 - 8 = 17`dp | via order and margin | margin-inline-start .5rem | A `DialogCell.java:1288-1297` |
| Unread colour (unmuted) | `chats_unreadCounter` day #229AF0, night #399EF3 | `--chatlist-status-color` (= primary in night, `--avatar-online-color` in day) | `--color-active` light #00c73e, dark rgb(135,116,225) | A `ThemeColors.java:229-277`, `night.attheme`; K `_badge.scss`; W `ChatBadge.module.scss` |
| Unread colour (muted) | `chats_unreadCounterMuted` day #BEC3C7, night #454545 | `--secondary-color` (day #c4c9cc, night #707579) | `--color-badge-muted` | same |
| Badge text colour | `chats_unreadCounterText` #FFFFFF | `--badge-text-color` #fff | white | same |
| Mention (@) badge | same pill as unread; 16dp vector icon (`BADGE_DRAWABLE_SIZE`) in a dp(25) slot | same colour as unread; order 2 | `mention` same bg as `unread` | A `DialogCell.java`; K `_badge.scss`; W `ChatBadge.module.scss` |
| Reaction badge | 16dp vector icon, dp(25) slot | bg `--danger-color` (day #df3f40, night #ff595a), icon `reactions_filled`; order 1 | bg #ed504f | same |
| Poll-vote badge | dp(25) slot | order 5 | bg `--color-primary` | same |
| Badge order (left to right priority) | NOT FOUND as a table | reaction 1, mention 2, unread 3, bot-app 3, pollvote 5 | NOT FOUND | K `_badge.scss` |
| Pinned (no unread) | icon `msg_pin_mini` 14dp or `list_pin` 23x23; no tint behind row | icon-only; `.badge` hidden | icon-only, 1rem, `--color-list-icon`, transparent bg | A `DialogCell.java`, `AR:res/drawable-mdpi`; W `ChatBadge.module.scss` |
| Unopened-dot | NOT FOUND | NOT FOUND | .5rem dot | W `ChatBadge.module.scss` |
| Error badge (send failed) | 20.666dp square, icon at +dp(4.5)/+dp(5), `errorLeft = W - dp(36.3333)` (RTL: dp(15.666)), `chats_sentError` #d55252 | NOT FOUND | NOT FOUND | A `DialogCell.java`, `ThemeColors.java` |
| Badge show/hide animation | scale up to 1.1, EASE_OUT / EASE_IN cubic bezier (count change) | `--chatlist-badge-transition-in`, rolling count text | scale 0 to 1, 0.15s ease-out | A `DialogCell.java`; K `_badge.scss`; W `ChatBadge.module.scss` |
| Mute icon | `list_mute` / `list_unmute` 12x12dp, y dp(17.5) (dp(13.5) three-lines), colour `chats_muteIcon` day #bdc1c4, night #555555 | 1.125rem (18px), colour `--chatlist-pinned-color` (day #a2abb2) | `.icon-muted` 1.125rem, margin-left .25rem, `--color-list-icon` | A `DialogCell.java`, `ThemeColors.java`, `night.attheme`; K `_chatlist.scss`, `base.scss:268`; W `Chat.scss` |
| Pin pill behind time (pinned row) | 17dp tall pill, radius 8.5dp, time at alpha 27, `timeWidth += dp(24)`, icon at dx -20+4 | padding 1px 6px, radius 8px, bg `--light-secondary-text-color`, line-height .875rem, icon .875rem opacity .5 | NOT FOUND (icon-only in badge slot) | A `DialogCell.java:~4230-4265`; K `_chatlist.scss:~690-720` |

### Verified, premium, secret, online, scam

| Property | Android | Web K | Web A | Source refs |
|---|---|---|---|---|
| Verified badge | `verified_area` 13x13dp, y dp(16.5) (dp(13.5) three-lines), x offset -dp(1), colour `chats_verifiedBackground` day #33a8e6, night #46AAF7 | NOT FOUND (separate icon element) | NOT FOUND | A `DialogCell.java`, `ThemeColors.java`, `night.attheme` |
| Premium / emoji status | 22dp view, y dp(15.5) (dp(12.5)), width reserve `dp(6+24+6)`; fade 24dp on the title end | NOT FOUND | NOT FOUND | A `DialogCell.java` |
| Scam label y | dp(15) (dp(12)) | NOT FOUND | NOT FOUND | A `DialogCell.java` |
| Secret-chat name colour | `chats_secretName` day #00a60e, night #71D756; `list_secret` 10x12 | NOT FOUND | NOT FOUND | A `ThemeColors.java`, `night.attheme` |
| Online dot | NOT FOUND in the row (`chats_onlineCircle` day #4bcb1c, night #37A4F9 exists as colour) | NOT FOUND | `.avatar-online` .875rem, border 2px, colour #0ac630, transition 200ms; `.avatar-badge-wrapper` right .5rem bottom 0 | A `ThemeColors.java`; W `Chat.scss` |
| Avatar corner badge (group call etc) | NOT FOUND | size 1.625rem, border 2px, top 2.4375rem, inset-end `calc(100% - 4.0625rem)`; call icon 20px circle at (45px,45px) with 2px border, bars 2px x 12px | on-avatar badge top .0625rem right .3125rem, 2px outline | K `_chatlist.scss`; W `ChatBadge.module.scss` |

### Ticks, clock, draft, typing

| Property | Android | Web K | Web A | Source refs |
|---|---|---|---|---|
| Check mark drawables | `list_check` and `list_halfcheck`, 14x12dp; half check offset dp(5.5) from the full check | message-status icon 1.25rem | status icon 1.125rem | A `DialogCell.java:3149-3220`, `AR:res/drawable-mdpi`; K `_chatlist.scss`; W `Chat.scss` |
| Check top | `checkDrawTop = dp(17)` (three-lines dp(13)) | in time row | in time row | A `DialogCell.java:2518-2540` |
| Width reserved by check | icon width + dp(5) | inline | inline | A `DialogCell.java` |
| Check animation | translates dp(4)x(1-alpha), scale 0.5+0.5xalpha | NOT FOUND | NOT FOUND | A `DialogCell.java:3149-3220` |
| Clock (sending) | `MsgClockDrawable` (`dialogs_clockDrawable`), colour `chats_sentClock` day #75bd5e, night #6E6E6E | NOT FOUND | NOT FOUND | A `DialogCell.java`, `ThemeColors.java` |
| Check colour | `chats_sentCheck` and `chats_sentReadCheck` day #46aa36, night #46ADF3 | NOT FOUND | NOT FOUND | A `ThemeColors.java`, `night.attheme` |
| Draft prefix colour | `chats_draft` day #dd4b39, night #D9FC474A | `--danger-color` family (NOT confirmed for the prefix) | `--color-error` | A `ThemeColors.java`, `night.attheme`; W `useChatListEntry.tsx` |
| Typing text colour | `chats_actionMessage` day #298ACF, night #64AFE9 | NOT FOUND | NOT FOUND | A `ThemeColors.java` |
| Sender-name colour in preview | `chats_nameMessage` day #298ACF (three-lines #424449), night #EBEBEB | NOT FOUND | `--color-chat-username` | A `ThemeColors.java`; W `Chat.scss` |

### Colours of text, divider, selection

| Property | Android day | Android night | Web K day / night | Web A light / dark | Source refs |
|---|---|---|---|---|---|
| Title | #1a1d21 (`chats_name`) | #F1F1F1 | primary-text #000000 / #ffffff | NOT FOUND | A `ThemeColors.java`, `night.attheme`; K `themeController.ts:127-200` |
| Preview | #75787A (`chats_message`; three-lines #8e9091) | #828282 | secondary-text #707579 / #aaaaaa | NOT FOUND | same |
| Time | #848688 (`chats_date`; bold #919395) | #787878 | secondary-text | `--color-text-meta` | same; W `Chat.scss` |
| Pinned icon | #919294 | #646464 | `--chatlist-pinned-color` #a2abb2 / secondary | `--color-list-icon` | A; K `base.scss:268` |
| Row background | #ffffff (`windowBackgroundWhite`) | #181819 | surface #ffffff / #212121 | NOT FOUND | A; K |
| Divider colour | #d9d9d9 (`divider`; day.attheme -1644826) | #000000 | `--border-color` day #dfe1e5 / night #0f0f0f (NOT confirmed as the row divider) | last row only: .5rem bottom border | A `ThemeColors.java:136`; K `themeController.ts` |
| Divider thickness | 1px (stroke width 1) | | NOT FOUND | NOT FOUND | A `Theme.java:7363` |
| Divider left inset | `dp(72)`; 0 for `fullSeparator` / archive; RTL drawn 0 to `W - left` | | NOT FOUND (web rows are rounded and carry no line) | NOT FOUND | A `DialogCell.java:4893-4913` |
| Pressed / ripple | `listSelector` 0x0f000000 | night value NOT FOUND | hover = `--light-filled-secondary-text-color` (alpha .08 = `$hover-alpha`) | hover `--color-chat-hover` #f4f4f5 / rgb(44,44,44) | A `ThemeColors.java`; K `variables.scss:6`; W `Chat.scss` |
| Selected (tablet / desktop) | `chats_tabletSelectedOverlay` 0x0f000000 (night 0x0FFFFFFF), round rect radius dp(8) | | active bg `--primary-color` with white text (desktop) | `--color-chat-active` #3390ec / rgb(118,106,200), white text, desktop (>600px) only | A `DialogCell.java:4098-4147`; K `_chatlist.scss`; W `Chat.scss` |
| Pinned-row tint | NONE (`chats_pinnedOverlay` 0x08000000 exists but the drawRect is commented out: `DialogCell.java:4108-4113,4153-4157`) | | none | none | |
| Menu open / drag-over | NOT FOUND | | same as hover | same as hover | K `_chatlist.scss`; W `Chat.scss` |

### Swipe (touch) and long-press

| Property | Android | Web K | Web A | Source refs |
|---|---|---|---|---|
| Swipe revealed actions | ONE action chosen by the user (`SharedConfig.getChatSwipeAction`): mute/unmute, delete, read/unread, pin/unpin, archive; revealed from the right with a circular reveal | NOT FOUND (no row swipe; selection mode via long-press) | NOT FOUND | A `DialogCell.java:3910-4075`, `DialogsActivity.java:2412-2700` |
| Swipe direction | LEFT only (UP/DOWN only for pinned drag in action mode) | n/a | n/a | A `DialogsActivity.java:2412-2700` |
| Swipe threshold | 0.45 of row width; escape velocity 3500; velocity threshold `Float.MAX_VALUE`; cancel animation 200ms | n/a | n/a | same |
| Reveal starts | `abs(translationX) > dp(43)`; background strip at `tx - dp(8)` | n/a | n/a | A `DialogCell.java:3910-4075` |
| Reveal colours | base `chats_archiveBackground` day #229AF0, night #458AD2; reveal `chats_archivePinBackground` day #9faab3, night #303030; delete uses `dialogSwipeRemove` | n/a | n/a | A `ThemeColors.java`, `night.attheme` |
| Swipe icon / label | Lottie at x = `W - dp(43) - iconW/2`, y = `(H - dp(52))/2`; label 13dp bold (11dp if it wraps), max width dp(80)/dp(82), at `drawableY + dp(52-16)` | n/a | n/a | A `DialogCell.java:3910-4075` |
| Long-press | avatar zone (x < 60dp, phone, not forum): chat preview; elsewhere: selection (action) mode | selection mode + context menu | context menu | A `DialogsActivity.java:8318` |
| Action ids | pin 100, read 101, delete 102, clear 103, mute 104, archive 105, block 106, archive2 107, pin2 108, add_to_folder 109, remove_from_folder 110 | n/a | n/a | A `DialogsActivity.java:707-717` |
| Context menu items | (selection toolbar, above) | open in new tab, view community, view topics, select, mark read/unread, add to folder (submenu), pin, unpin, mute/unmute, archive/unarchive, hide topic, close/open topic, block/unblock, clear history, delete (danger) | NOT FOUND (not opened) | K `dialogsContextMenu.ts` |
| Archive-row long-press | bottom sheet: mark all read, pin/hide above list | NOT FOUND | NOT FOUND | A `DialogsActivity.java` |

## Behaviour

- The Android row is a custom-drawn view (`DialogCell`), not a layout of child views. Everything is absolute `dp` offsets from the top of a 70dp box. Web rows are flex boxes whose height comes from font line-heights plus padding, forced to 72px by the virtual-list item size (K `dialogs.ts:406`).
- Row anatomy in all three clients: avatar at the start; title line (name, then verified/premium/mute icons) with the time and check at the far end; second line with the preview at the start and the badges at the far end. The pin icon takes the badge slot when nothing is unread.
- RTL: Android mirrors every offset (avatar to the right, time to the left, `messageLeft = dp(22)`, divider drawn from 0 to `W - left`) (A `DialogCell.java:2518-2540`). Web uses logical properties (`padding-inline`, `inset-inline-end`, `margin-inline-start`), so mirroring is free (K `_row.scss`, W `Chat.scss`).
- Sender prefix rule, Android (`getMessageNameString`, A `DialogCell.java:~1795-1900`): the prefix shows when `chat.id > 0` is false (i.e. a group-like chat) and the sender is not the chat itself and (the chat is not a channel or it is a megagroup); also for Saved Messages forwards and for forum topic names. A message from yourself reads "You" only when it is outgoing and the sender user is known; otherwise the first name (full name in three-lines mode). A draft shows the draft prefix in the draft colour. Typing replaces the preview with the typing text and a status animation.
- Sender prefix rule, Web A (`getMessageSenderName`, W `global/helpers/peers.ts:112`): hidden in private chats, hidden when the sender chat id equals the chat id, otherwise "You" for self or the peer title; a colon is added. Draft prefix is hidden for forum chats, saved dialogs and previews. Forwarded messages get a `share-filled` icon prefix, story replies a `story-reply` icon. Typing shows when the latest typing timestamp is newer than `lastMessage.date` (W `useChatListEntry.tsx`).
- Time rule, Android (A `LocaleController.java:2866`): a year or more ago gives `dd.MM.yy`; today (or yesterday within 8 hours) gives clock time (`HH:mm` or `h:mm a`); 1 to 6 days ago gives the short weekday; otherwise `MMM dd`.
- Time rule, Web K (K `helpers/date.ts:119`): same day gives hour:minute (2-digit); a different year gives day/month/year numeric; within 7 days and the same week gives the short weekday; otherwise short month and day.
- Time rule, Web A (W `util/localization/dateFormat.ts:193`): today (and any future day) short time; within `WEEKDAYS_IN_CHAT_WINDOW = 7` days short weekday; else short date with the year only when the year differs.
- Badge colour logic: unmuted unread = accent; muted unread = grey. Android also changes the time paint to bold-accent while an unmuted count is showing (A `DialogCell.java:5036`, `Theme.java:7622-7626`).
- Pinned reorder: on Android a pinned row is draggable only while in selection (action) mode; the reorder icon (`list_reorder` 23x23, `pinLeft = W - iconW - dp(14)`) fades in over time and badges (`reorderIconProgress`). Web K shows a grip (`row-sortable-icon`) in the same place, also only in selection mode.
- Row swipe on Android is one-action-per-row, user chosen, with a circular colour reveal and a Lottie icon; the base colour is blue, and it flips to grey/destructive colours once the threshold is passed (A `DialogCell.java:3910-4075`).
- Web A and Web K have no row swipe; Web K has hover, selection mode, and a context menu on right-click or long-press.

## Open questions / NOT FOUND

- Web K divider between rows: NOT FOUND (rows are rounded and hover-filled; the one `border-color` found belongs to column frames, not rows).
- Web A colour of the title/preview in dark and light themes: NOT FOUND (inherits `--color-text`; the actual hex was not read).
- Web K and Web A verified/premium badge sizes: NOT FOUND (not opened).
- Online dot on Android row: NOT FOUND (only the colour key exists; it appears on the avatar in other screens).
- Web A context-menu list: NOT FOUND (not opened).
- Web K draft colour for the "Draft:" prefix: NOT FOUND exact token.
- Android night values for `listSelector` and a few keys are not in `night.attheme`; they fall back to the default (day) values.
- Android has no pinned-row tint in this snapshot (commented out): a parity build must not invent one.
- Pin limits and menu strings are in `12-pinning.md`, not repeated here.
