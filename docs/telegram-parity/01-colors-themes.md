# 01 - Colours and themes

Scope: every colour token a chat screen needs (window, chat list, bubbles, composer, avatars, stories, wallpaper and service pill), per theme, in the three reference clients, plus how a theme is chosen and layered. Numbers only; wording is ours. All three sources are GPL, so nothing here is copied code: values, key names and behaviour are recorded with `path:line` references and the client named. Nothing here is a UI string proposal.

Notation used in the tables:
- `#RRGGBB` is opaque. `#RRGGBB/aXX` carries an alpha byte in hex (`a80` is about 50 percent). Android stores colours as signed ARGB ints; they were decoded to this notation.
- `*` after a value means the theme file has no entry for that key, so the Classic default from `ThemeColors.java` applies (this is Android's fall-through rule).
- "Classic" is Android's built-in default palette (`ThemeColors.createDefaultColors`). "Day", "Dark Blue", "Night", "Arctic Blue" are four of the five stock `.attheme` files (the fifth, Blue Bubbles, only sets a wallpaper in the tables) in `TMessagesProj/src/main/assets/`.
- Each Android key row carries its `ThemeColors.java` line; theme-file lines are found with `grep -n '^<key>=' assets/<theme>.attheme`.

## Sources

| Client | File | Contents |
|---|---|---|
| Android | `TMessagesProj/src/main/java/org/telegram/ui/ActionBar/ThemeColors.java` | `createDefaultColors()`: the Classic default for every key (each key table below has a line column) |
| Android | `TMessagesProj/src/main/java/org/telegram/ui/ActionBar/Theme.java` | key constants, `colorKeysMap` (key to file name), auto-night settings (`:1928-1931`, `:4034-4037`), `DEFAULT_BACKGROUND_SLUG = "d"` (`:154`) |
| Android | `TMessagesProj/src/main/assets/day.attheme`, `darkblue.attheme`, `night.attheme`, `arctic.attheme`, `bluebubbles.attheme` | key=signed-int overrides, one per line |
| Web K | `src/helpers/themeController.ts` | `colorMap` (`:125-197`): base tokens for day (`:130`), night (`:148`), tinted (`:168`), light (`:194`); runtime derivation of outgoing bubble (`:958-1005`); system dark-mode listener (`:296-310`) |
| Web K | `src/scss/base.scss` | CSS variables: avatar gradients (`:191-199`), story ring (`:204-205`), chat-list tokens (`:264-269`, `:346-348`), bubble/status tokens (`:365-403`), night block (`:332`) |
| Web K | `src/config/state.ts` | `DEFAULT_THEME` (`:329-445`): accent, outgoing message colour and default wallpaper gradient per base theme |
| Web K | `src/lib/appManagers/utils/peers/getPeerColorById.ts`, `dialogColors.ts` | seven-colour sender-name fallback, index = abs(peer id) mod 7 |
| Web A | `src/styles/themes.json` | 79 tokens, each `[light, dark]` (line of each cited below) |
| Web A | `src/styles/_variables.scss`, `src/styles/index.scss` | non-themed tokens (error, warning, white), font stack |
| Web A | `src/util/theme.ts` | runtime palette: server peer colours become `--color-peer-N` (`:411-458`) |
| Web A | `src/components/left/main/ChatBadge.module.scss` | badge colours |

## Numbers

### Cross-client core tokens (the ones to build the first token sheet from)

Android values are from the Classic default or the named stock theme; Web K values from `colorMap`; Web A from `themes.json`. Web A has two themes (light, dark), Web K four (day, night, tinted, light), Android five stock plus user themes.

| Token | Android Classic | Android Night | Web K day | Web K night | Web A light | Web A dark | refs |
|---|---|---|---|---|---|---|---|
| Accent / primary (`windowBackgroundWhiteBlueText`) | #4092CD | #64B5EF | #3390EC | #8774E1 | #3390EC | #8774E1 | Web K `themeController.ts:131,149`; Web A `themes.json:2` |
| Page / surface (`windowBackgroundWhite`) | #FFFFFF | #181819 | #FFFFFF | #212121 | #FFFFFF | #212121 | Web K `:134,152`; Web A `themes.json:8` |
| Page background (`windowBackgroundGray`) | #F1F1F3 | #000000 | #F4F4F5 | #181818 | #F4F4F5 | #0F0F0F | Web K `:141,159`; Web A `themes.json:12` (`--color-background-secondary`) |
| Primary text (`windowBackgroundWhiteBlackText`) | #1A1D21 | #FFFFFF | #000000 | #FFFFFF | #000000 | #FFFFFF | Web K `:136,154`; Web A `themes.json:23` |
| Secondary text (`windowBackgroundWhiteGrayText`) | #808384 | #FFFFFF/a6E | #707579 | #AAAAAA | #707579 | #AAAAAA | Web K `:137,155`; Web A `themes.json:26` |
| Danger (`text_RedRegular`) | #CC2929 | #EE686F | #DF3F40 | #FF595A | #E53935 (`--color-error`) | #E53935 | Web K `:135,153`; Web A `_variables.scss:33` |
| Divider (`divider`) | #D9D9D9 | #000000 | #DFE1E5 | #0F0F0F | #DADCE0 | #303030 | Web K `:143,161`; Web A `themes.json:29` |
| Incoming bubble | #FFFFFF | #1F2123 | #FFFFFF | #212121 | #FFFFFF | #212121 | Web K `:133,151`; Web A `themes.json:8` (bubble equals surface) |
| Outgoing bubble | #EFFFDE | #366CAF | derived (see Behaviour), about #E3FFE0 | #8774E1 mixed with surface at alpha 1 (see Behaviour) | #E1FFC7 | #766AC8 | Android bubble tables below; Web A `themes.json:15` |
| Outgoing bubble text | #000000 | #FAFAFA | #000000 (`primary-text-color`) | #FFFFFF | #000000 | #FFFFFF | Web A `themes.json:24` |
| Outgoing time / status | #70B15C | #94D3F6 | `--message-out-time-color` = `--message-out-status-color` = `--message-out-primary-color` (`base.scss:382-383`) | status `#fff`, time `rgba(255,255,255,.6)` inside the night chat block (`base.scss:398-399`) | #4FAE4E | #FFFFFF/a88 | Web A `themes.json:49` |
| Selected row overlay (`chats_tabletSelectedOverlay`) | #000000/a0F | #FFFFFF/a0F | NOT FOUND (not traced) | NOT FOUND (not traced) | #3390EC (`--color-chat-active`) | #766AC8 | Web A `themes.json:19` |
| Press / hover (`listSelector`) | #000000/a0F | #000000/a0F | NOT FOUND (computed from tokens) | NOT FOUND | #F4F4F5 | #2C2C2C | Web A `themes.json:18` |
| Link (`chat_messageLinkIn` / `Out`) | #2678B6 / #2678B6 | #79C4FC (in), #AEDFFF (out) | `--link-color` = primary at runtime (`themeController.ts:918`) | same | #3390EC | #8774E1 | Web A `themes.json:33` |
| Online dot (`chats_onlineCircle`) | #4BCB1C | #37A4F9 | `--avatar-online-color` = primary (`base.scss:264,343`) | same | NOT FOUND in `themes.json`; `.online::after` in `Avatar.scss:126` | | |
| Unread badge (`chats_unreadCounter`) | #229AF0 | #399EF3 | `--primary-color` (`_badge.scss:46`) | same | `--color-active` #00C73E light, #8774E1 dark (`ChatBadge.module.scss:59-60`) | | |
| Unread badge muted (`chats_unreadCounterMuted`) | #BEC3C7 | #454545 | `--secondary-color` #C4C9CC day / #707579 night (`_badge.scss:50`) | | `--color-badge-muted` = `--color-list-icon` #ABAFB1 / #A2A2A2 (`_variables.scss:77`, `themes.json`) | | |
| Mention icon (`chats_mentionIcon`) | #FFFFFF | #FFFFFF | `--chatlist-status-color` (`_chatlist.scss:541`) | same | mention same as unread; reaction #ED504F (`ChatBadge.module.scss:86`) | | |
| Pinned icon (`chats_pinnedIcon`) | #919294 | #646464 | `--chatlist-pinned-color` #A2ABB2 day (`base.scss:268`), `--secondary-color` night (`:347`) | | `--color-list-icon` | | |

Android columns are exact values read from `ThemeColors.java` (Classic) and `night.attheme` (Night); the per-key tables below give all five themes. Web K day uses a different grey (#707579) than Android Classic (#808384): the clients do not share one palette.

Web K tokens by theme (`themeController.ts`, `colorMap`). `tinted` is Web K's port of Android Dark Blue, `light` its port of Android Day:

| Token | day (`:130`) | night (`:148`) | tinted (`:168`) | light (`:194`) |
|---|---|---|---|---|
| primary-color | #3390EC | #8774E1 | #3685FA | #2D7ED5 |
| message-out-primary-color | #5CA853 | #8774E1 | #3685FA | #2D7ED5 |
| message-background-color (incoming) | #FFFFFF | #212121 | #232E3B | #F0F0F0 |
| surface-color | #FFFFFF | #212121 | #1D2733 | #FFFFFF |
| danger-color | #DF3F40 | #FF595A | #FF595A | #DF3F40 |
| primary-text-color | #000000 | #FFFFFF | #FFFFFF | #333333 |
| secondary-text-color | #707579 | #AAAAAA | #7D8B99 | #8C8E91 |
| saved-color | #359AD4 | #8774E1 | #3685FA | #2D7ED5 |
| green-color | #70B768 | #5CC85E | #61D36B | #04AC35 |
| background-color | #F4F4F5 | #181818 | #151E27 | #F4F4F5 |
| body-background-color | #FFFFFF | #181818 | #151E27 | #FFFFFF |
| border-color | #DFE1E5 | #0F0F0F | #0F151B | #DFE1E5 |
| secondary-color | #C4C9CC | #707579 | #7D8B99 | #C4C9CC |
| input-search-background-color | #FFFFFF | #181818 | #212D3B | #FFFFFF |

Web A tokens (`themes.json`, `[light, dark]`; line numbers in the file, one token per line):

| Token | light | dark | line |
|---|---|---|---|
| --color-primary | #3390EC | #8774E1 | 2 |
| --color-primary-opacity / -hover | #50A2E91E / #50A2E940 | #8378DB1E / #8378DB40 | 3-4 |
| --color-primary-tint / -shade / -shade-darker | #3390EC1A / #4A95D6 / #2B79C6 | #8774E11A / #7B71C6 / #7161BD | 5-7 |
| --color-background | #FFFFFF | #212121 | 8 |
| --color-background-secondary | #F4F4F5 | #0F0F0F | 12 |
| --color-background-secondary-accent | #E4E4E5 | #191919 | 13 |
| --color-background-own | #E1FFC7 | #766AC8 | 15 |
| --color-background-selected / -own-selected | #F4F4F5 / #D0FFAC | #2C2C2C / #6549D4 | 16-17 |
| --color-chat-hover | #F4F4F5 | #2C2C2C | 18 |
| --color-chat-active / -greyed | #3390EC / #60A7F0 | #766AC8 / #9288D3 | 19-20 |
| --color-text / --color-text-own | #000000 / #000000 | #FFFFFF / #FFFFFF | 23-24 |
| --color-text-secondary / -own | #707579 / #707579 | #AAAAAA / #AAAAAA | 26,25 |
| --color-borders / -input / --color-dividers | #DADCE0 / #DADCE0 / #C8C6CC | #303030 / #5B5B5A / #3B3B3D | 29-31 |
| --color-links / --color-own-links | #3390EC / #3390EC | #8774E1 / #FFFFFF | 33,51 |
| --color-gray / --color-list-icon | #C4C9CC / #ABAFB1 | #717579 / #A2A2A2 | 34-35 |
| --color-green / --color-active | #00C73E / #00C73E | #00C73E / #8774E1 | 40,38 |
| --color-accent-own / --color-message-meta-own | #45AF54 / #4FAE4E | #FFFFFF / #FFFFFF88 | 48-49 |
| --color-reply-hover / -active | #F4F4F4 / #E8E9E9 | #272727 / #2E2F2F | 44-45 |
| --color-reply-own-hover / -active | #CFF5B8 / #BEECAA | #8775DA / #917DEA | 46-47 |
| --color-message-reaction / -own | #EBF3FD / #C6EAB2 | #2B2A35 / #675CAF | 57,59 |
| --color-chat-username | #3C7EB0 | #E9EEF4 | 75 |
| --color-borders-read-story | #C4C9CC | #737373 | 76 |
| --color-toast-background | #202020 | #000000 | 80 |
| --color-default-shadow / -light-shadow | #72727240 / #7272722B | #1010109C / #00000040 | 36-37 |

## Android per-key tables (exact)

The five columns after the key are, in order: the Classic default and the four stock themes. A name ending in a number is the Android key without the `key_` prefix.

### Window / action bar / generic

| key (Android) | line | Classic (default) | Day | Dark Blue | Night | Arctic Blue |
|---|---|---|---|---|---|---|
| `windowBackgroundWhite` | 79 | #FFFFFF | #FFFFFF* | #1D2733 | #181819 | #FFFFFF* |
| `windowBackgroundGray` | 133 | #F1F1F3 | #F1F1F3* | #151E27 | #000000 | #F1F1F3* |
| `windowBackgroundWhiteBlackText` | 107 | #1A1D21 | #333333 | #FFFFFF | #FFFFFF | #333333 |
| `windowBackgroundWhiteGrayText` | 99 | #808384 | #808384 | #7D8B99 | #FFFFFF/a6E | #8B949F |
| `windowBackgroundWhiteGrayText2` | 100 | #82868A | #82868A* | #F1FDFF/a6F | #FDFDFF/a6E | #82868A* |
| `windowBackgroundWhiteBlueText` | 85 | #4092CD | #238AE3 | #64B5EF | #64B5EF | #2187EF |
| `windowBackgroundWhiteLinkText` | 110 | #298ACF | #298ACF | #5EABE1 | #57A7E0 | #298ACF |
| `windowBackgroundWhiteValueText` | 109 | #298ACF | #298ACF | #79C4FC/aE0 | #69B6FD/aE0 | #3795EB |
| `divider` | 136 | #D9D9D9 | #E6E6E6 | #000000/a95 | #000000 | #E6E6E6 |
| `actionBarDefault` | 192 | #FFFFFF | #FFFFFF | #242D39 | #232326 | #FFFFFF |
| `actionBarDefaultTitle` | 197 | #1A1D21 | #333333 | #FFFFFF | #FFFFFF | #333333 |
| `actionBarDefaultSubtitle` | 198 | #79817E | #79817E | #DBF2FF/a7D | #F2F2F2/a73 | #8B929A |
| `actionBarDefaultIcon` | 193 | #1A1D21 | #404E56 | #FFFFFF | #FFFFFF | #404E56 |
| `actionBarDefaultSelector` | 199 | #1A1D21/a12 | #1A1D21/a12 | #CFE8FF/a1E | #FFFFFF/a16 | #2A2F35/a10 |
| `actionBarDefaultSearch` | 201 | #1A1D21 | #000000 | #FFFFFF | #FFFFFF | #000000 |
| `actionBarDefaultSearchPlaceholder` | 202 | #79817E | #7B7B7B/a88 | #DCF4FF/a78 | #FFFFFF/a82 | #7B7B7B/a88 |
| `actionBarTabActiveText` | 211 | #298ACF | #298ACF | #6ABFFF | #5CC1FF | #309EED |
| `actionBarTabLine` | 213 | #298ACF | #298ACF | #64ADFF | #43B7FF | #2FA2F7 |
| `actionBarDefaultSubmenuBackground` | 205 | #FFFFFF | #FFFFFF* | #283848 | #282829 | #FFFFFF* |
| `actionBarDefaultSubmenuItem` | 203 | #1A1D21 | #1A1D21* | #FFFFFF | #FFFFFF | #1A1D21* |
| `actionBarDefaultSubmenuSeparator` | 206 | #F5F5F5 | #F5F5F5* | #1F2E3F | #1E1E1F | #F5F5F5* |
| `listSelector` | 129 | #000000/a0F | #000000/a0F* | #000000/a0F* | #000000/a0F* | #000000/a0F* |
| `text_RedBold` | 97 | #CC4747 | #E6555E | #EE686F | #EE686F | #E6555E |
| `text_RedRegular` | 96 | #CC2929 | #CC2929* | #EE686F | #EE686F | #CC2929* |

### Chat list (key_chats_*)

| key (Android) | line | Classic (default) | Day | Dark Blue | Night | Arctic Blue |
|---|---|---|---|---|---|---|
| `chats_name` | 237 | #1A1D21 | #1A1D21* | #E9EEF4 | #F1F1F1 | #1A1D21* |
| `chats_nameArchived` | 238 | #1A1D21 | #1A1D21* | #1A1D21* | #AAAAAA | #1A1D21* |
| `chats_secretName` | 239 | #00A60E | #00A60E | #71D756 | #71D756 | #00A60E |
| `chats_secretIcon` | 240 | #19B126 | #19B126 | #71D756 | #71D756 | #19B126 |
| `chats_message` | 242 | #75787A | #75787A* | #7D8B99 | #828282 | #75787A* |
| `chats_message_threeLines` | 244 | #8E9091 | #8E9091* | #7D8B99 | #828282 | #8E9091* |
| `chats_draft` | 245 | #DD4B39 | #E32246/aFA | #FC474A/aD9 | #FC474A/aD9 | #E32246/aFA |
| `chats_nameMessage` | 246 | #298ACF | #298ACF | #E9EEF4 | #EBEBEB | #3588D4 |
| `chats_attachMessage` | 250 | #298ACF | #2E8CCF | #7D8E98 | #828282 | #3588D4 |
| `chats_actionMessage` | 251 | #298ACF | #2E8CCF | #64AFE9 | #64AFE9 | #3588D4 |
| `chats_date` | 252 | #848688 | #848688* | #737F8B | #787878 | #848688* |
| `chats_pinnedIcon` | 241 | #919294 | #919294* | #586D80 | #646464 | #919294* |
| `chats_pinnedOverlay` | 254 | #000000/a08 | #000000/a06 | #FFFFFF/a08 | #FFFFFF/a0B | #000000/a06 |
| `chats_tabletSelectedOverlay` | 255 | #000000/a0F | #000000/a0F* | #FFFFFF/a0F | #FFFFFF/a0F | #000000/a0F* |
| `chats_unreadCounter` | 230 | #229AF0 | #24AEF7 | #64B5EF | #399EF3 | #0BABFF |
| `chats_unreadCounterMuted` | 231 | #BEC3C7 | #BEC3C7* | #3E5263 | #454545 | #BEC3C7* |
| `chats_unreadCounterText` | 232 | #FFFFFF | #FFFFFF* | #FFFFFF* | #FFFFFF* | #FFFFFF* |
| `chats_sentCheck` | 256 | #46AA36 | #1A9FEF | #64B5EF | #46ADF3 | #2AA4F6 |
| `chats_sentReadCheck` | 257 | #46AA36 | #1A9CEF | #46AA36* | #46ADF3 | #46AA36* |
| `chats_sentClock` | 258 | #75BD5E | #96B4C6/a7B | #4C5F6A | #6E6E6E | #2E96FE/a7B |
| `chats_sentError` | 259 | #D55252 | #FF0000 | #D55252* | #D55252* | #FF0000 |
| `chats_sentErrorIcon` | 260 | #FFFFFF | #FFFFFF* | #FFFFFF* | #FFFFFF* | #FFFFFF* |
| `chats_verifiedBackground` | 261 | #33A8E6 | #52ADF8 | #64B5EF | #46AAF7 | #39A9F8 |
| `chats_verifiedCheck` | 262 | #FFFFFF | #FFFFFF* | #FFFFFF* | #FFFFFF* | #FFFFFF* |
| `chats_muteIcon` | 263 | #BDC1C4 | #BDC1C4* | #4E5F6A | #555555 | #BDC1C4* |
| `chats_mentionIcon` | 264 | #FFFFFF | #FFFFFF* | #FFFFFF* | #FFFFFF* | #FFFFFF* |
| `chats_onlineCircle` | 229 | #4BCB1C | #29A8E7 | #4BCB1C* | #37A4F9 | #4BCB1C |
| `chats_archiveBackground` | 233 | #229AF0 | #53A6F3 | #5796CC | #458AD2 | #53A6F3 |
| `chats_archivePinBackground` | 234 | #9FAAB3 | #BBC2CF | #2E3E4B | #303030 | #BBC2CF |
| `chats_archiveIcon` | 235 | #FFFFFF | #FFFFFF* | #FFFFFF* | #FFFFFF* | #FFFFFF* |
| `chats_archiveText` | 236 | #FFFFFF | #FFFFFF* | #FFFFFF* | #FFFFFF* | #FFFFFF* |
| `chats_archivePullDownBackground` | 276 | #C6C9CC | #C6C9CC* | #C6C9CC* | #282828 | #C6C9CC* |
| `chats_archivePullDownBackgroundActive` | 277 | #229AF0 | #229AF0* | #229AF0* | #229AF0* | #229AF0* |
| `chats_actionBackground` | 273 | #65A9E0 | #51A2E8 | #5FA3DE | #5EA0DB | #50A4F5 |
| `chats_actionPressedBackground` | 274 | #569DD6 | #368DE8 | #569DD6* | #70BCE6 | #3283D8 |
| `chats_actionIcon` | 272 | #FFFFFF | #FFFFFF* | #FFFFFF* | #FFFFFF* | #FFFFFF* |
| `chats_menuBackground` | 265 | #FFFFFF | #FFFFFF | #1B242F | #242426 | #FFFFFF |
| `chats_menuItemText` | 266 | #444444 | #444444* | #FFFFFF/aF4 | #FFFFFF/aF4 | #444444* |
| `chats_menuItemIcon` | 268 | #889198 | #8D9194 | #7E8D9A | #828282 | #889198* |
| `chats_tabUnreadActiveBackground` | 214 | #66ADE1 | #66ADE1 | #66ADE1* | #66ADE1* | #66ADE1 |
| `chats_tabUnreadUnactiveBackground` | 215 | #C5C9CC | #2FA2F7 | #C5C9CC* | #C5C9CC* | #2FA2F7 |
| `topics_unreadCounter` | 869 | #4ECC5E | #4ECC5E* | #4ECC5E* | #4ECC5E* | #4ECC5E* |
| `topics_unreadCounterMuted` | 870 | #8B8D8F | #8B8D8F* | #8B8D8F* | #8B8D8F* | #8B8D8F* |

### Bubbles, text, ticks, reply bar, links, reactions (key_chat_*)

| key (Android) | line | Classic (default) | Day | Dark Blue | Night | Arctic Blue |
|---|---|---|---|---|---|---|
| `chat_inBubble` | 307 | #FFFFFF | #F0F0F0 | #232E3B | #1F2123 | #FFFFFF |
| `chat_inBubbleSelected` | 308 | #ECF7FD | #EAEAEA | #314A61 | #314A61 | #E5F4FF |
| `chat_inBubbleShadow` | 309 | #1D3753 | #1D3753/a00 | #000000/a32 | #000000/a32 | #1D3753/a76 |
| `chat_outBubble` | 353 | #EFFFDE | #2D7ED5 | #3E618A | #366CAF | #3490EB |
| `chat_outBubbleSelected` | 355 | #D9F7C5 | #4280D1 | #4B7DAF | #4B7DAF | #3490E1 |
| `chat_outBubbleShadow` | 356 | #1E750C | #09376C/a00 | #000000/a32 | #000000/a32 | #0D4073/a00 |
| `chat_outBubbleGradientSelectedOverlay` | 354 | #000000/a14 | #000000/a14* | #FFFFFF/a14 | #FFFFFF/a14 | #000000/a14* |
| `chat_messageTextIn` | 361 | #000000 | #000000* | #FAFAFA | #FAFAFA | #000000* |
| `chat_messageTextOut` | 362 | #000000 | #FFFFFF | #FAFAFA | #FAFAFA | #FFFFFF |
| `chat_messageLinkIn` | 363 | #2678B6 | #127ACA | #79C4FC | #79C4FC | #0183E8 |
| `chat_messageLinkOut` | 364 | #2678B6 | #FFFFFF | #9ACDFF | #AEDFFF | #E6F7FF |
| `chat_inTimeText` | 444 | #A1AAB3 | #939599 | #8091A0/aD9 | #7D7F81 | #A1AAB3* |
| `chat_outTimeText` | 446 | #70B15C | #C7E6FF | #8FBCDF | #94D3F6 | #FFFFFF/aC0 |
| `chat_inSentClock` | 375 | #A1AAB3 | #B0BAC4 | #5D6F80 | #576063 | #B0BAC4 |
| `chat_outSentClock` | 373 | #75BD5E | #FFFFFF/a70 | #82ABCB | #99C9EF | #FFFFFF/a70 |
| `chat_outSentCheck` | 369 | #5DB050 | #FFFFFF/aF5 | #87C7FF | #C9F0FF/aE1 | #FFFFFF/aC8 |
| `chat_outSentCheckRead` | 371 | #5DB050 | #FFFFFF/aF5 | #5DB050* | #C9F0FF/aE1 | #FFFFFF/aC7 |
| `chat_inViews` | 379 | #A1AAB3 | #9DA0A3/aEF | #798997 | #787C80 | #A1AAB3* |
| `chat_outViews` | 381 | #6EB257 | #C7E6FF | #8FBCDF | #8FBCDF | #FFFFFF/aB4 |
| `chat_inReplyLine` | 410 | #599FD8 | #3E91E0 | #79C4FC | #79C4FC | #4197E9 |
| `chat_outReplyLine` | 411 | #6EB969 | #FFFFFF | #9ACDFF | #7ECEFF | #FFFFFF |
| `chat_inReplyNameText` | 414 | #298ACF | #3186DF | #79C4FC | #79C4FC | #328AE5 |
| `chat_outReplyNameText` | 415 | #55AB4F | #FFFFFF | #9ACDFF | #9FD9FF | #FFFFFF |
| `chat_inReplyMessageText` | 417 | #000000 | #000000* | #FFFFFF | #FFFFFF | #000000* |
| `chat_outReplyMessageText` | 418 | #000000 | #FFFFFF | #FFFFFF | #FFFFFF | #FFFFFF |
| `chat_inForwardedNameText` | 403 | #3886C7 | #3083DA | #79C4FC | #77BCFC | #328AE5 |
| `chat_outForwardedNameText` | 404 | #55AB4F | #FFFFFF | #8CC6FF | #ACDDFF | #FFFFFF |
| `chat_inViaBotNameText` | 407 | #298ACF | #3083DA | #79C4FC | #79C4FC | #328AE5 |
| `chat_inQuote` | 578 | #459BD8 | #3E91E0 | #79C4FC | #79C4FC | #4197E9 |
| `chat_outQuote` | 579 | #6AB860 | #6AB860* | #6AB860* | #6AB860* | #6AB860* |
| `chat_inAdminText` | 440 | #C0C6CB | #C0C6CB* | #C0C6CB* | #C0C6CB* | #C0C6CB* |
| `chat_outAdminText` | 442 | #70B15C | #70B15C* | #70B15C* | #70B15C* | #70B15C* |
| `chat_inPreviewLine` | 424 | #70B4E8 | #3C9AEF | #79C4FC | #79C4FC | #3D9DF4 |
| `chat_inSiteNameText` | 426 | #298ACF | #1D7ED6 | #79C4FC | #79C4FC | #328AE5 |
| `chat_inTextSelectionHighlight` | 701 | #62A9E3/a50 | #6BC7FF/a51 | #62A9E3/a50* | #4EB4F3/a5A | #1E96ED/a28 |
| `chat_outTextSelectionHighlight` | 700 | #3F9923/a2E | #72C9FF/a96 | #3F9923/a2E* | #7EC0ED/a7E | #73BFED/a6B |
| `chat_inReactionButtonBackground` | 841 | #229AF0 | #229AF0* | #229AF0* | #229AF0* | #229AF0* |
| `chat_inReactionButtonText` | 842 | #298ACF | #298ACF* | #FFFFFF | #FFFFFF | #298ACF* |
| `chat_outReactionButtonBackground` | 840 | #78C272 | #78C272* | #FFFFFF | #78C272* | #78C272* |
| `chat_outReactionButtonText` | 843 | #55AB4F | #55AB4F* | #FFFFFF | #55AB4F* | #55AB4F* |
| `chat_inLoader` | 568 | #229AF0 | #48A7F6 | #609DD2 | #5098E9 | #48A7F6 |
| `chat_outLoader` | 570 | #78C272 | #FFFFFF | #68A3D7 | #FFFFFF | #FFFFFF |
| `chat_inFileBackground` | 482 | #EBF0F5 | #A1D9FF/a00 | #2F3C4A | #2C2C2C | #EBF3FC |
| `chat_outFileBackground` | 483 | #DAF5C3 | #7FB3E7/a00 | #47709A | #FFFFFF/a1E | #8AC4F5/a50 |
| `chat_inVoiceSeekbar` | 466 | #DEE5EB | #BAC0C8 | #5D6F80 | #636363 | #CBD2DA |
| `chat_inVoiceSeekbarFill` | 470 | #229AF0 | #379BEF | #64B5EF | #64B5EF | #379BEF |
| `chat_outVoiceSeekbar` | 467 | #BBE3AC | #A5D5FA/aE6 | #6591C3/aE6 | #63AAE2 | #FFFFFF/a70 |
| `chat_outVoiceSeekbarFill` | 471 | #78C272 | #FFFFFF | #86C4FB | #FFFFFF | #FFFFFF |
| `chat_inAudioProgress` | 435 | #FFFFFF | #FFFFFF* | #FFFFFF | #FFFFFF | #FFFFFF* |
| `chat_outAudioProgress` | 436 | #EFFFDE | #4686D1 | #FFFFFF | #FFFFFF | #598EDE |
| `chat_selectedBackground` | 395 | #0A90F0/a28 | #000000/a08 | #5F9DE3/a2A | #5F9DE3/a2A | #13A1FF/a2D |
| `chat_mediaTimeText` | 439 | #FFFFFF | #FFFFFF | #FFFFFF* | #FFFFFF* | #FFFFFF* |
| `chat_mediaTimeBackground` | 368 | #000000/a66 | #000000/a66* | #000000/a66* | #000000/a66* | #000000/a66* |

### Composer, reply panel, top panels, emoji panel, record UI, service/unread/go-down

| key (Android) | line | Classic (default) | Day | Dark Blue | Night | Arctic Blue |
|---|---|---|---|---|---|---|
| `chat_messagePanelBackground` | 532 | #FFFFFF | #FFFFFF* | #212D3B | #1E1E1F | #FFFFFF* |
| `chat_messagePanelText` | 533 | #000000 | #000000* | #FFFFFF | #FFFFFF | #000000* |
| `chat_messagePanelHint` | 534 | #858A84 | #858A84* | #DBEFFF/a6E | #FFFFFF/a64 | #858A84* |
| `chat_messagePanelCursor` | 535 | #54A1DB | #459DE1 | #54A1DB* | #54A1DB* | #54A1DB* |
| `chat_messagePanelShadow` | 536 | #000000 | #000000/aE5 | #000000/a43 | #000000/a79 | #000000/aE5 |
| `chat_messagePanelIcons` | 537 | #8E959B | #8E959B* | #E0F0FF/a6E | #FFFFFF/a64 | #8E959B* |
| `chat_messagePanelSend` | 545 | #229AF0 | #229AF0 | #229AF0 | #229AF0 | #229AF0 |
| `chat_messagePanelVoiceBackground` | 558 | #229AF0 | #3799E7 | #229AF0* | #448BCC | #2991E7 |
| `chat_messagePanelVoicePressed` | 557 | #FFFFFF | #FFFFFF* | #FFFFFF* | #FFFFFF | #FFFFFF* |
| `chat_messagePanelVoiceLock` | 546 | #A4A4A4 | #A4A4A4* | #A4A4A4* | #A4A4A4* | #A4A4A4* |
| `chat_messagePanelVoiceDelete` | 559 | #737373 | #737373* | #FFFFFF | #FFFFFF | #737373* |
| `chat_messagePanelVoiceDuration` | 560 | #FFFFFF | #FFFFFF* | #FFFFFF* | #FFFFFF | #FFFFFF* |
| `chat_recordedVoiceBackground` | 540 | #5DADE8 | #4DA2EB | #5DADE8* | #4D9EEE | #3E97EB |
| `chat_recordedVoiceProgress` | 542 | #B1DEFF | #B1DEFF* | #B1DEFF* | #B1DEFF* | #B1DEFF* |
| `chat_recordTime` | 549 | #8E959B | #8E959B* | #FFFFFF | #FFFFFF/a78 | #8E959B* |
| `chat_recordVoiceCancel` | 544 | #3A95D4 | #3A95D4* | #73B9EE | #5DA9EC | #3A95D4* |
| `chat_replyPanelIcons` | 528 | #229AF0 | #229AF0 | #229AF0 | #229AF0 | #229AF0 |
| `chat_replyPanelClose` | 529 | #8E959B | #8E959B* | #DCF4FF/a6E | #FFFFFF/a64 | #8E959B* |
| `chat_replyPanelName` | 530 | #298ACF | #298ACF | #79C4FC | #62B4F9 | #298ACF |
| `chat_replyPanelLine` | 531 | #E8E8E8 | #E8E8E8* | #171A1D/a5E | #000000/a32 | #E8E8E8* |
| `chat_topPanelBackground` | 562 | #FFFFFF | #FFFFFF* | #212D3B | #1A1A1B | #FFFFFF* |
| `chat_topPanelClose` | 563 | #818786 | #818786* | #DCF4FF/a6E | #FFFFFF/a64 | #818786* |
| `chat_topPanelLine` | 564 | #3FA8EF | #47A1FE/aEA | #5E9DD4 | #5BA3E3 | #47A1FE/aEA |
| `chat_topPanelTitle` | 565 | #298ACF | #4196E5 | #6BB2E6 | #60AFF4 | #328AE5/aEF |
| `chat_topPanelMessage` | 566 | #767E7C | #767E7C | #DCF4FF/a6E | #FFFFFF/a64 | #808689 |
| `chat_emojiPanelBackground` | 494 | #F0F2F5 | #F0F2F5* | #1D2733 | #1E1E1F | #F0F2F5* |
| `chat_emojiSearchBackground` | 495 | #E5E9EE | #E5E9EE* | #E5E9EE* | #E5E9EE* | #E5E9EE* |
| `chat_emojiPanelIcon` | 499 | #9DA4AB | #9DA4AB* | #677687 | #6E6E6F | #9DA4AB* |
| `chat_emojiPanelIconSelected` | 501 | #5E6976 | #5E6976* | #64B5EF | #64B5EF | #5E6976* |
| `chat_emojiPanelBackspace` | 504 | #8C9197 | #8C9197* | #677687 | #6E6E6F | #8C9197* |
| `chat_serviceText` | 365 | #FFFFFF | #383838 | #FFFFFF* | #FFFFFF* | #FFFFFF |
| `chat_serviceLink` | 366 | #FFFFFF | #268DE0 | #FFFFFF* | #FFFFFF* | #FFFFFF |
| `chat_serviceIcon` | 367 | #FFFFFF | #303E49 | #FFFFFF* | #FFFFFF* | #FFFFFF |
| `chat_unreadMessagesStartBackground` | 515 | #FFFFFF | #3499E6 | #253442 | #212122 | #FFFFFF* |
| `chat_unreadMessagesStartText` | 514 | #5695CC | #FFFFFF | #FFFFFF/aDA | #FFFFFF/aDA | #228DE1 |
| `chat_unreadMessagesStartArrowIcon` | 513 | #A2B5C7 | #C6E7FA | #5A6B7A | #6D6D6F | #A2B5C7* |
| `chat_goDownButton` | 553 | #FFFFFF | #FFFFFF* | #212D3B | #212122 | #FFFFFF* |
| `chat_goDownButtonCounter` | 554 | #FFFFFF | #FFFFFF* | #FFFFFF | #FFFFFF | #FFFFFF* |
| `chat_goDownButtonCounterBackground` | 555 | #229AF0 | #229AF0 | #51AAEE | #51AAEE | #329EEB |
| `chat_status` | 302 | #298ACF | #0785D9 | #73BBF7 | #74BDF9 | #048FE2 |
| `chat_secretChatStatusText` | 525 | #7F7F7F | #7F7F7F* | #798997 | #FFFFFF/a6E | #7F7F7F* |
| `chat_lockIcon` | 305 | #222222 | #333333 | #FFFFFF | #FFFFFF | #737373 |

### Avatars, name-in-message palette, stories rings (key_avatar_*, key_stories_*)

| key (Android) | line | Classic (default) | Day | Dark Blue | Night | Arctic Blue |
|---|---|---|---|---|---|---|
| `avatar_text` | 155 | #FFFFFF | #FFFFFF* | #FFFFFF* | #FFFFFF* | #FFFFFF* |
| `avatar_backgroundSaved` | 157 | #69BDF9 | #45B6FF | #69BDF9* | #4FA1E8 | #45B6FF |
| `avatar_background2Saved` | 158 | #409FE1 | #409FE1* | #409FE1* | #1A88E7 | #409FE1* |
| `avatar_backgroundArchived` | 159 | #B8C2CC | #B8C2CC* | #384B5A | #3C3C3C | #B8C2CC* |
| `avatar_backgroundArchivedHidden` | 160 | #229AF0 | #229AF0 | #229AF0* | #44A1E8 | #229AF0* |
| `avatar_backgroundRed` | 161 | #FF845E | #FF845E* | #E86C6A | #DC805B | #FF845E* |
| `avatar_background2Red` | 162 | #D45246 | #D45246* | #E14747 | #D9614F | #D45246* |
| `avatar_backgroundOrange` | 163 | #FEBB5B | #FEBB5B* | #F2BC64 | #F2BC64 | #FEBB5B* |
| `avatar_background2Orange` | 164 | #F68136 | #F68136* | #E58943 | #E58943 | #F68136* |
| `avatar_backgroundViolet` | 165 | #B694F9 | #B694F9* | #B694F9* | #B694F9* | #B694F9* |
| `avatar_background2Violet` | 166 | #6C61DF | #6C61DF* | #6C61DF* | #6C61DF* | #6C61DF* |
| `avatar_backgroundGreen` | 167 | #9AD164 | #9AD164* | #9AD164* | #9AD164* | #9AD164* |
| `avatar_background2Green` | 168 | #46BA43 | #46BA43* | #46BA43* | #46BA43* | #46BA43* |
| `avatar_backgroundCyan` | 169 | #5BCBE3 | #5BCBE3* | #5BCBE3* | #5BCBE3* | #5BCBE3* |
| `avatar_background2Cyan` | 170 | #359AD4 | #359AD4* | #359AD4* | #359AD4* | #359AD4* |
| `avatar_backgroundBlue` | 171 | #5CAFFA | #50A5E6 | #5CAFFA* | #5CAFFA* | #50A5E6 |
| `avatar_background2Blue` | 172 | #408ACF | #408ACF* | #408ACF* | #408ACF* | #408ACF* |
| `avatar_backgroundPink` | 173 | #FF8AAC | #FF8AAC* | #FF8AAC* | #FF8AAC* | #FF8AAC* |
| `avatar_background2Pink` | 174 | #D95574 | #D95574* | #D95574* | #D95574* | #D95574* |
| `avatar_backgroundGray` | 175 | #A1ABB5 | #A1ABB5* | #A1ABB5* | #A1ABB5* | #A1ABB5* |
| `avatar_nameInMessageRed` | 184 | #CC5049 | #CC5049* | #E88878 | #E88878 | #CC5049* |
| `avatar_nameInMessageOrange` | 185 | #D67722 | #D67722* | #E8AB5A | #E8AB5A | #D67722* |
| `avatar_nameInMessageViolet` | 186 | #955CDB | #836FE6 | #8C8DEA | #8C8DEA | #836FE6 |
| `avatar_nameInMessageGreen` | 187 | #40A920 | #40A920* | #7DD071 | #7DD071 | #40A920* |
| `avatar_nameInMessageCyan` | 188 | #309EBA | #309EBA* | #53CCC6 | #53CCC6 | #309EBA* |
| `avatar_nameInMessageBlue` | 189 | #368AD1 | #2586D6 | #5CADEA | #5CADEA | #328AE5 |
| `avatar_nameInMessagePink` | 190 | #C7508B | #CB4F86 | #E8749A | #E8749A | #CB4F86 |
| `avatar_backgroundInProfileBlue` | 178 | #FFFFFF | #3496EC | #549CDD | #549CDD | #3496EC |
| `avatar_backgroundActionBarBlue` | 179 | #F5F5F5 | #FFFFFF | #212D3B | #1F1F20 | #FFFFFF |
| `stories_circle1` | 874 | #2C9EFC | #2C9EFC* | #39DF3C | #39DF3C | #2C9EFC* |
| `stories_circle2` | 875 | #2FC183 | #2FC183* | #4DBBFF | #4DBBFF | #2FC183* |
| `stories_circle_dialog1` | 876 | #2C9EFC | #2C9EFC* | #4AED55 | #4AED55 | #2C9EFC* |
| `stories_circle_dialog2` | 877 | #2FC183 | #2FC183* | #4DC3FF | #4DC3FF | #2FC183* |
| `stories_circle_closeFriends1` | 878 | #81CE2D | #81CE2D* | #C9EB38 | #C9EB38 | #81CE2D* |
| `stories_circle_closeFriends2` | 879 | #18BD36 | #18BD36* | #09C167 | #09C167 | #18BD36* |

### Chat wallpaper and service pill (set only by the theme files)

`chat_wallpaper` and `chat_serviceBackground*` are not in `defaultColors` (no default entry in `ThemeColors.java`); they come from the attheme files or from the wallpaper chosen.

| Theme | chat_wallpaper | chat_serviceBackground | chat_serviceBackgroundSelected | source |
|---|---|---|---|---|
| Day | #FFFFFF | #FFFFFF/aF4 | #000000/a10 | Android `assets/day.attheme:235,137,219` |
| Dark Blue | #151E27 | #354251/a82 | #477BAE/a96 | Android `assets/darkblue.attheme:380,209,355` |
| Night | #0F0F10 | #373737/a96 | #9BA5AE/a59 | Android `assets/night.attheme:394,218,369` |
| Arctic Blue | #D8E4F3 | #547897/a55 | #547897/a75 | Android `assets/arctic.attheme:216,126,202` |
| Blue Bubbles (extra file) | #5390D1 | not set | not set | Android `assets/bluebubbles.attheme:139` |

Android also holds `chat_serviceBackgroundSelector` default #FFFFFF/a20 (`ThemeColors.java:577`). The default wallpaper is the server slug `"d"` (`Theme.java:154`).

Web K default wallpapers are four-colour gradients with a pattern, intensity as a percentage (`config/state.ts`, `DEFAULT_THEME`):

| Base theme | Colours 1 / 2 / 3 / 4 | Pattern intensity | Out bubble message colour | Accent |
|---|---|---|---|---|
| Classic (day) | #DBDDBB / #6BA587 / #D5D88D / #88B884 | 50 | #5CA853 | #3390EC |
| Night | #FEC496 / #DD6CB9 / #962FBF / #4F5BD5 | -50 | #8774E1 | #8774E1 |
| Tinted | #1E3557 / #182036 / #1C4352 / #16263A | -40 | from `TINTED_DEFAULT_PRESET` | `TINTED_DEFAULT_PRESET.accent_color` |
| Day (Android Day) | #B1E0FA / #82B0D8 / #A0D8E8 / #E5F0F8 | 50 | #2D7ED5 | #2D7ED5 |

The rows are in `state.ts` in the order day, night, tinted, light inside the block `:329-445`; a negative intensity marks a dark pattern whose absolute value is the overlay opacity (comment at `state.ts:412-414`). Web A: wallpaper is not in `themes.json`; NOT FOUND in the colour file (the chat background is an image/pattern asset, not a token).

### Sender-name palette and avatar gradients

Seven slots, chosen by `abs(peer id) mod 7` (Web K `getPeerColorById.ts:11-13`, order from `dialogColors.ts:2`: red, orange, violet, green, cyan, blue, pink). The same order is used by Android (keys `avatar_nameInMessage<Colour>`, `avatar_background<Colour>`, `avatar_background2<Colour>`). Both clients override this with server colours (`help.getPeerColors`) when the account has them; Web A has no static fallback and takes everything from the server (`util/theme.ts:411-443`).

| Slot | Name colour Android Classic | Name colour Web K fallback | Avatar gradient top, Web K | Avatar gradient bottom, Web K |
|---|---|---|---|---|
| 0 red | table above, `avatar_nameInMessageRed` | #CC5049 | #FF845E | #D45246 |
| 1 orange | see `avatar_nameInMessageOrange` | #D67722 | #FEBB5B | #F68136 |
| 2 violet | see `avatar_nameInMessageViolet` | #955CDB | #B694F9 | #6C61DF |
| 3 green | see `avatar_nameInMessageGreen` | #40A920 | #9AD164 | #46BA43 |
| 4 cyan | see `avatar_nameInMessageCyan` | #309EBA | #53EDD6 | #28C9B7 |
| 5 blue | see `avatar_nameInMessageBlue` | #368AD1 | #5CAFFA | #408ACF |
| 6 pink | see `avatar_nameInMessagePink` | #C7508B | #FF8AAC | #D95574 |
| archive | `avatar_backgroundArchived` | n/a | #B8C2CC | #9EAAB5 |

Web K refs: name fallback `getPeerColorById.ts:8`; gradients `base.scss:191-199` via the mixin in `functions.scss:15-18`. Saved messages avatar in Web K uses `--light-filled-saved-color` to `--saved-color` (`base.scss:201-202`), i.e. theme-dependent (#359AD4 day, #8774E1 night).

Web K story ring colours: unread gradient #34C76F to #3DA1FD at 215.87 degrees (`base.scss:204-205`, `_avatar.scss:208`); Web A read ring `--color-borders-read-story` (see table). Android ring keys are in the avatar table above.

## Behaviour

- **Android layering.** A theme file only lists keys that differ; a missing key resolves to the Classic default in `ThemeColors.createDefaultColors()` (this is why the `*` entries exist). A theme can hold an accent variation, a chosen wallpaper (colour, gradient up to three extra colours plus rotation: keys `chat_wallpaper`, `chat_wallpaper_gradient_to*`, `chat_wallpaper_gradient_rotation`, `ThemeColors.java:1427-1431`) and per-chat overrides.
- **Android auto night.** Default brightness threshold 0.25 (`Theme.java:1929`), scheduled mode default window start 22:00 (`autoNightDayStartTime = 22 * 60`, `:1930`) and end 08:00 (`autoNightDayEndTime = 8 * 60`, `:1931`), with a by-location option default off (`:1928`).
- **Web K theme source.** Four base themes (day, night, tinted, light). It listens to the system dark-mode query (`window.matchMedia('(prefers-color-scheme: dark)')`, `themeController.ts:296-310`) and sets the system theme to night or day, re-applying when it changes.
- **Web K derivation.** Only a handful of tokens are written by hand (table above). The rest are computed: `--light-filled-*` are mixes of a colour with the surface, `--link-color` is set at `:918`, the secondary/danger/green tokens are corrected for text contrast (`:634-639`). In night base the computed outgoing bubble is run through `ensureTextContrast` against white (`:634`).
- **Web K outgoing bubble (formula, own words).** Take the accent colour of the outgoing message gradient, blend it with the surface colour at weight 0.12 in day and 1.0 in night (`messageLightenAlpha`, `:958`), and in day raise the HSL saturation by 63 points (capped at 100); in night the code path has the same `+8` branch disabled by the `if(!isNight)` guard (`:997-1001`). With the Classic accent #5CA853 over #FFFFFF this lands near #E3FFE0 - **derived by hand from the formula, not read from a file; verify in a browser before use.** If the theme gives two or more message colours they are averaged and an accent is derived from the result.
- **Web K selection / highlight.** `--selection-background-color` is the primary colour at alpha 0.4 (`base.scss:155`); a message jump highlight is `hsla(85.5319, 36.9171%, 40.402%, .4)` (`:365`) with hover alpha plus 0.24 (`:366`).
- **Web A runtime.** Colours come from `themes.json` and are applied as CSS variables (the dark theme sets `html.theme-dark`, `index.scss:69`); peer (sender) colours are written at runtime from server data, with a background opacity suffix `1a` (about 10 percent) and active `2b` (about 17 percent) (`config.ts:494-495`) and a 5 px gradient step (`:496`).
- **Alpha usage worth copying as ratios, not names:** selection of text in a bubble is about 20-35 percent alpha of an accent (Android `chat_inTextSelectionHighlight` #62A9E3/a50 in Classic; see table), out-bubble check marks use 0xE1-0xF5 alpha white over the blue themes, and the muted badge in a selected Web A row is white at alpha 0x33 (`ChatBadge.module.scss:122`).
- **Selected-row inversion (Web A).** In a selected chat row the unread badge turns white with chat-active text colour (`ChatBadge.module.scss:117-118`), muted badge turns text white on #FFFFFF33.

## Open questions / NOT FOUND

- Android `chat_wallpaper` and service-pill colours have no Classic default entry in `ThemeColors.java`; the Classic look comes from the wallpaper image the server serves (slug `d`), which is not in the repository. NOT FOUND.
- Web K day outgoing bubble final hex: only derivable (about #E3FFE0), not stored. Night: the `mixColors(accent, surface, 1)` result equals the accent (#8774E1), then contrast-adjusted at `:634`; the final value after `ensureTextContrast` was not computed.
- Web K hover / pressed row colours: computed from tokens in many places; no single hex. NOT FOUND.
- Server peer colours (`help.getPeerColors`): values come over the network. NOT FOUND in any client.
- Web A dark message-bubble text on gradient themes and per-chat themes: runtime-generated, not static. NOT FOUND.
- Web K `--link-color` for each base theme: assigned at runtime from the primary colour (`themeController.ts:918`); no separate hex in `colorMap`.
- Android Classic has no single accent: `windowBackgroundWhiteBlueText` #4092CD, `chats_unreadCounter` #229AF0, `chats_actionBackground` #65A9E0 differ; the core-token row quotes the first.
- Android "Classic" is a default, not a shipped `.attheme`; the five shipped files are Day, Dark Blue, Night, Arctic Blue and Blue Bubbles.
- Web A: the repository is a fork snapshot with `--color-*` tokens only; tokens not listed above exist (79 in total) and were not needed for the first token sheet.
