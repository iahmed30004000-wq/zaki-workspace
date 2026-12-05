# 15 - Avatars

Scope: avatar sizes per place, shape, the initials fallback (letters, font size, weight, colour choice, gradient), special avatars, the online dot and the story ring. All three sources are GPL: numbers, constant names and behaviour are recorded in our own words with `path:line` references; no code, picture or icon is copied. Nothing here is a UI string proposal.

Units: Android in dp, Web K and Web A in CSS px (`rem` converted at 16 px; Web A reads the real root size at run time, `src/components/common/helpers/mediaDimensions.ts:10`, so 16 is the default assumption). "Computed" marks a number derived by arithmetic from the cited constants, not read from a file.

## Sources

| Client | File | Contents |
|---|---|---|
| Android | `TMessagesProj/src/main/java/org/telegram/ui/Components/AvatarDrawable.java` | colour index (`:180-186`), gradient (`:634`), letters (`:559-587`), initials paint (`:132-133`), scaling (`:764`), avatar types (`:76-96`) |
| Android | `.../ui/Cells/DialogCell.java` | chat-list avatar size and radius (`:2506-2536`, `:3773-3784`), online dot (`:5186-5205`), `avatarStart` (`:173`) |
| Android | `.../ui/Cells/ChatMessageCell.java` | in-chat sender avatar (`:1876`, `:12437`) |
| Android | `.../ui/Components/ChatAvatarContainer.java` | header avatar (`:83`, `:267`, `:680-681`, `:786`, `:1397`) |
| Android | `.../ui/ProfileActivity.java` | profile avatar radius and pull-down scale (`:6577-6588`, `:8758`) |
| Android | `.../ui/Stories/StoriesUtilities.java` | story ring stroke, inset, gradients (`:215-298`, `:620`, `:644`, `:733-743`, `:759-772`) |
| Android | `.../ui/ActionBar/ThemeColors.java` | `avatar_background*`, `avatar_background2*`, `avatar_text`, `stories_circle*` defaults (lines in file 01) |
| Web K | `src/scss/partials/_avatar.scss` | base size 54 (`:2`), font (`:9`), gradients per slot, forum radius (`:141-143`), online dot (`:162-177`), story ring (`:195-213`), size ladder (`:279-436`) |
| Web K | `src/scss/base.scss`, `src/scss/functions.scss` | slot colours (`base.scss:191-199`), ring colours (`:204-208`), forum radius 37% (`:212`) |
| Web K | `src/components/avatarNew.tsx` | ring geometry (`:211-225`, `:375`), stroke and gradient creation |
| Web K | `src/components/dialogElement.ts`, `chat/topbar.ts`, `chat/bubbleGroups.ts`, `peerProfileAvatars.ts` | sizes per place |
| Web K | `src/lib/richTextProcessor/getAbbreviation.ts`, `lib/appManagers/utils/peers/getPeerColorById.ts` | initials rule, colour index |
| Web A | `src/components/common/Avatar.tsx`, `Avatar.scss`, `AvatarStoryCircle.tsx` | sizes (`Avatar.tsx:53-62`), letters (`:313-325`), font, gradient, ring |
| Web A | `src/components/left/main/Chat.scss`, `src/components/middle/message/SenderGroupContainer.tsx`, `src/components/common/PrivateChatInfo.tsx` | row avatar, sender avatar, header avatar |
| Web A | `src/styles/_variables.scss`, `src/styles/_common.scss`, `src/global/helpers/chats.ts` | forum radius, `--color-user`, colour key |

## Numbers

### Size per place

| Place | Android | Web K | Web A | source refs |
|---|---|---|---|---|
| Chat-list row (default layout) | 52 (two-line layout), top 9, start 11 | 54 (`bigger`) | 54 (`large`) | Android `DialogCell.java:2529-2536`, `:173`, `SharedConfig.java:343,639` (three-line default false); Web K `dialogElement.ts:178-182`; Web A `Chat.tsx:485`, `Avatar.tsx:53-62` |
| Chat-list row (alternate layout) | 56 (three-line layout), top 11 | 42 (`abitbigger`) or 32 (`small`) in pickers and search | 44 (`medium`, preview rows) | Android `DialogCell.java:2492-2513`; Web K `dialogElement.ts:178-182`; Web A `Chat.tsx:485` |
| Sender avatar beside a bubble | 42 (36 in a repost preview) | 40 | 34 (`small`) | Android `ChatMessageCell.java:12437`; Web K `bubbleGroups.ts:175-177`; Web A `SenderGroupContainer.tsx:251`, `Avatar.tsx:57` |
| Conversation header | 42 nominal, the image is drawn 40 at offset 1 | 40 | 44 (`medium`, default of the shared info component; the header's own override was not checked) | Android `ChatAvatarContainer.java:83,681,786`; Web K `topbar.ts:1342-1346`; Web A `PrivateChatInfo.tsx:101` |
| Profile / large | about 100 circle at rest (radius 50), pulled down to a 0.96 to 1.38 scale of its 100 box (computed) | 120 | 120 (`jumbo`); `giant` = 90 | Android `ProfileActivity.java:6587`, `:8758`; Web K `peerProfileAvatars.ts:444`; Web A `Avatar.tsx:61-62` |
| Story avatar in a bubble | NOT FOUND here | 100 | NOT FOUND | Web K `bubbles.ts:10409-10412` |
| Web size ladder | n/a | 16, 18, 20, 22, 24, 26, 30, 32, 34, 35, 36, 37, 40, 42, 44, 46, 48, 60, 64, 75, 76, 80, 84, 86, 89, 90, 100, 107, 120, 128, 144, 162 | micro 16, mini 24, tiny 32, small 34, medium 44, large 54, giant 90, jumbo 120 | Web K `_avatar.scss:279-436`; Web A `Avatar.tsx:53-62` |

### Shape

| Property | Android | Web K | Web A | source refs |
|---|---|---|---|---|
| Normal | circle (radius = half) | `border-radius: 50%` | `--radius: 50%` | Android `DialogCell.java:3781`; Web K `_avatar.scss:71`; Web A `Avatar.scss:15` |
| Forum (topics enabled) | rounded square, radius 16 on a 52-56 box (about 29-31 percent, computed); in the header radius 16, or 11 when the chat has stories, on 42 | `37%` | `33.3333%`, squircle corners where supported | Android `DialogCell.java:3779`, `ChatAvatarContainer.java:1397`; Web K `base.scss:212`, `_avatar.scss:141-143`; Web A `_variables.scss:312`, `Avatar.scss:182-185` |
| Profile forum | radius 38 (24 when a story inset is needed) on the 100 box | n/a | n/a | Android `ProfileActivity.java:6584` |
| Community / grouped avatar | radius 12 | NOT FOUND | three stacked rounded squares, radii 22.7% and 24.2%, 74.8% and 86.4% of the box | Android `DialogCell.java:3777`; Web A `Avatar.scss:194-228` |
| Channel-with-direct-messages ("monoforum") | clipped by a bubble path | one corner squared, SVG mask | NOT FOUND | Android `DialogCell.java:4812-4820`; Web K `_avatar.scss:145-149` |
| Topic icon avatar | 24 box default | no background, radius 0 | n/a | Android `ForumBubbleDrawable.java:101,106`; Web K `_avatar.scss:151-154` |
| Message-bubble style (Web A) | n/a | n/a | radius 0 with a mask | Web A `Avatar.scss:242-248` |

### Initials fallback: letters, size, weight

| Property | Android | Web K | Web A | source refs |
|---|---|---|---|---|
| Letters | first character of first name plus first character of the LAST WORD of last name; no last name: first character of the first name plus the first character after the last space of the first name; an emoji at the start counts as one character; upper-cased | first character (or leading emoji) of the first word plus the first character of the LAST word; one word gives one letter; upper-cased by CSS | users: 2 letters; groups and channels: 1 letter; custom peer: 1; free text: 2 | Android `AvatarDrawable.java:431-437,559-587,776`; Web K `getAbbreviation.ts:9-35`, `_avatar.scss:8`; Web A `Avatar.tsx:313-325` |
| Joiner | a zero-width non-joiner is inserted between the two letters (SDK above 17) | none | none | Android `AvatarDrawable.java:569-571` |
| Font size | 18 dp in a 50 dp reference box, scaled by `size / 50`: ratio 0.36 of the diameter (computed) | `1.25rem / multiplier` where multiplier = 54 / size: 20 px at 54, ratio 0.37 (computed) | `max(size / 2 - 4px, 8px)`; mini size `max(size / 2 - 2px, 10px)` | Android `AvatarDrawable.java:133,764`; Web K `_avatar.scss:9,279-436`; Web A `Avatar.scss:17,41-43` |
| Computed at 54 px | 19.4 | 20 | 23 | arithmetic from the above |
| Computed at 40 px | 14.4 | 14.8 | 16 | arithmetic from the above |
| Weight | bold face (Roboto Medium, 500; see file 02) | `--font-weight-bold` (500) | `bold` (700) | Android `AvatarDrawable.java:132`; Web K `_avatar.scss:11`, `base.scss:152`; Web A `Avatar.scss:33` |
| Face | system via the bold face | `--font-regular` stack | `--font-family-rounded` when there is no photo | Web A `Avatar.scss:37-38` |
| Text colour | `avatar_text` #FFFFFF | `#fff !important` | white | Android `ThemeColors.java:155`; Web K `_avatar.scss:4` |
| Centring | `(size - textWidth) / 2` and `(size - textHeight) / 2` after scaling about the centre | line-height equal to the box | flex centring | Android `AvatarDrawable.java:765-766`; Web K `_avatar.scss:7`; Web A `Avatar.scss:61-63` |
| Icon avatars (saved, deleted, etc.) | icon sized to the box; the deleted-account glyph is shrunk by `size/50` when larger than size minus 6 | glyph font sizes 28 to 44 divided by the multiplier | NOT FOUND | Android `AvatarDrawable.java:752-762`; Web K `_avatar.scss:75-98` |

### Colour choice and gradient

| Property | Android | Web K | Web A | source refs |
|---|---|---|---|---|
| Slot count and order | 7: red, orange, violet, green, cyan, blue, pink | 7, same order | 7 keys from the server or `id mod 7` | Android `AvatarDrawable.java:176-182`; Web K `dialogColors.ts:2`; Web A `chats.ts:382-393` |
| Slot rule | `abs(id mod 7)` | `abs(peerId) mod 7` (a server colour overrides) | server colour first, else the id remainder | Android `AvatarDrawable.java:180-182`; Web K `getPeerColorById.ts:11-13`; Web A `chats.ts:393` |
| Fill | vertical linear gradient, top colour to bottom colour, clamped | `linear-gradient(top, bottom)`, vertical | `linear-gradient(white -300%, var(--color-user))`, vertical, so it starts lighter at the top | Android `AvatarDrawable.java:634`; Web K `_avatar.scss:14-16`; Web A `Avatar.scss:70` |

Slot gradients (top / bottom). Android values are the Classic defaults (`ThemeColors.java`, line in brackets), Web K values are `base.scss:191-199`. Web A has no static pair: it uses one colour per slot (`--color-peer-N`, written at run time from server data, `util/theme.ts:411-443`):

| Slot | Android top / bottom | Web K top / bottom |
|---|---|---|
| red | #FF845E / #D45246 (`:161`) | #FF845E / #D45246 |
| orange | #FEBB5B / #F68136 (`:163`) | #FEBB5B / #F68136 |
| violet | #B694F9 / #6C61DF (`:165`) | #B694F9 / #6C61DF |
| green | #9AD164 / #46BA43 (`:167`) | #9AD164 / #46BA43 |
| cyan | #5BCBE3 / #359AD4 (`:169`) | #53EDD6 / #28C9B7 (differs from Android) |
| blue | #5CAFFA / #408ACF (`:171`) | #5CAFFA / #408ACF |
| pink | #FF8AAC / #D95574 (`:173`) | #FF8AAC / #D95574 |
| saved messages | #69BDF9 / #409FE1 (`:157-158`) | theme-dependent: top `--light-filled-saved-color`, bottom `--saved-color` (`base.scss:201-202`; `saved-color` is #359AD4 day, #8774E1 night, file 01) |
| archive | #B8C2CC (`:159`; second colour not in the defaults) | #B8C2CC / #9EAAB5 |
| premium / stars (Web K) | n/a | premium #A767FF / #DB5C9D; stars #FFCD3A / #FFAA00 (`_avatar.scss:59-66`) |

Sender-name colours in the same seven slots are in file 01 (Android Classic equals the Web K fallback to the digit: #CC5049, #D67722, #955CDB, #40A920, #309EBA, #368AD1, #C7508B).

### Special avatars

| Case | Android | Web K | Web A | source refs |
|---|---|---|---|---|
| Saved messages | `AVATAR_TYPE_SAVED`, own gradient | `avatar-saved` glyph 30 px / multiplier, saved gradient | `saved-messages` uses the primary colour as `--color-user` | Android `AvatarDrawable.java:77`; Web K `_avatar.scss:82-84`; Web A `_common.scss:240-245` |
| Archived chats | `AVATAR_TYPE_ARCHIVED` | archive gradient | NOT FOUND | Android `AvatarDrawable.java:78`; Web K `_avatar.scss:55-56` |
| Deleted account | glyph | `avatar-deletedaccount`, glyph 30 / multiplier | `--color-deleted-account` | Android `AvatarDrawable.java:752`; Web K `_avatar.scss:90-93`; Web A `_common.scss:247-249` |
| Hidden author | NOT FOUND | glyph 44 / multiplier | `hidden-user`, same deleted colour | Web K `_avatar.scss:95-98`; Web A `Avatar.scss:234-236` |
| Other types | replies, folder filters (contacts, non-contacts, groups, channels, bots, muted, read, archived), close friends, gift, country | stars, premium | premium gradient `linear-gradient(88.39deg, #6C93FF, #976FFF, #DF69D1)` | Android `AvatarDrawable.java:76-96`; Web K `_avatar.scss:59-67`; Web A `Avatar.scss:14,238-240` |

### Online dot

| Property | Android | Web K | Web A | source refs |
|---|---|---|---|---|
| Diameter | inner 10 (radius 5) on an outer ring of 14 (radius 7) in the page background | 14 including a 2 px ring in the surface colour | 14 including a 2 px ring | Android `DialogCell.java:5198-5201`; Web K `_avatar.scss:170-173`; Web A `Chat.scss:225-231` |
| Position | bottom edge minus 6 (three-line) or 8 (two-line); horizontal: right edge minus 10 or 6 | left 39 px, top 39 px on a 54 px avatar (bottom-right quadrant) | `right: 1px; bottom: 1px` of the avatar badge wrapper (wrapper right 8px, bottom 0) | Android `DialogCell.java:5190-5196`; Web K `_avatar.scss:175-176`; Web A `Chat.scss:203-215` |
| Colour | `chats_onlineCircle`: #4BCB1C Classic, #37A4F9 Night (file 01) | `--avatar-online-color` = primary colour | #0AC630 | Web K `base.scss:264,343`; Web A `Chat.scss:232` |
| Animation | grows or shrinks by 16/150 per frame step (about 150 ms) | NOT FOUND | scale 0 to 1 and opacity .5 to 1 in 200 ms | Android `DialogCell.java:5204`; Web A `Chat.scss:229-241` |
| Shown for | users who are not bots or support accounts, when online | NOT FOUND | NOT FOUND | Android `DialogCell.java:5186` |

### Story ring

| Property | Android | Web K | Web A | source refs |
|---|---|---|---|---|
| Stroke, unread | 2 | `2 x size/54` (2 at 54) | 2 (`0.125rem`); 4 when the avatar is larger than 64 | Android `StoriesUtilities.java:771`; Web K `avatarNew.tsx:218`; Web A `AvatarStoryCircle.tsx:42-46,69-71` |
| Stroke, read | 1.3 | same ring, grey | same, grey | Android `StoriesUtilities.java:620,644`; Web K `avatarNew.tsx:218`; Web A `AvatarStoryCircle.tsx:40-41` |
| Photo inset when a ring is shown | 4 dp (unread), 3 dp (read) | photo drawn at `size x (1 - 6/54)`: 48 at 54, i.e. 3 px each side | inner box inset 3 px each side | Android `StoriesUtilities.java:733-743`; Web K `avatarNew.tsx:212`; Web A `Avatar.scss:79-87` |
| Ring offset from the photo | ring drawn on the avatar rectangle; in a story cell it sits 4 dp (unread) or 2.7 to 3.5 dp (read) outside | svg is `size x (1 + 2/54)`, offset -1 at 54; simple ring is 4 px outside | the ring layer is the size plus 4 px, with a background-coloured layer of exactly the size above it | Android `StoriesUtilities.java:251,289-291`; Web K `avatarNew.tsx:213`, `_avatar.scss:196`; Web A `Avatar.scss:90-108` |
| Segments | one arc per story, 16 animation steps | dashed circle, gap `4 x size/54` | one arc per story up to 45, gap 2 percent of the circle, extra gap 10 percent | Android `StoriesUtilities.java:74`; Web K `avatarNew.tsx:375`; Web A `AvatarStoryCircle.tsx:44-49` |
| Unread colours | diagonal gradient `stories_circle1/2` #2C9EFC to #2FC183; chat-list variant `stories_circle_dialog1/2` same values in Classic | 215.87 degrees, #34C76F to #3DA1FD | 215.87 degrees, #34C578 to #3CA3F3 | Android `ThemeColors.java:874-877`; Web K `base.scss:204-205`, `_avatar.scss:208`; Web A `_variables.scss:245-246`, `AvatarStoryCircle.tsx:38` |
| Close-friends colours | #81CE2D to #18BD36 | #88D93A to #30B73B (vertical) | #C9EB38 to #09C167 | Android `ThemeColors.java:878-879`; Web K `base.scss:206-207`; Web A `_variables.scss:247-248` |
| Read colour | `stories_circle` grey paint (key in file 01) | `--secondary-color` (#C4C9CC day) | #C4C9CC light, #737373 dark | Web K `base.scss:208`; Web A `AvatarStoryCircle.tsx:40-41` |
| State change | cubic bezier default easing, with a 5 dp inset animation | NOT FOUND | NOT FOUND | Android `StoriesUtilities.java:215,253,257` |

## Behaviour

- **Colour is by id, not by name.** All three pick the slot from the numeric id (`abs(id mod 7)`), so a person keeps one colour in every list; the colour never depends on the displayed name. Server-assigned colours (peer colours) override the remainder in Web K and Web A; Android carries the same override through `needApplyColorAccent` and the avatar `color` fields (not read in detail).
- **Letters are cut by words, not by bytes.** Android and Web K take the first character of the first word and of the last word (emoji kept whole). Android has an extra branch for a single-word name that contains a space inside the first-name field; the code there reads the substring from `result.length()`, which looks like an upstream slip but was read as written (`AvatarDrawable.java:578-583`). Web A shows two letters for a user and one for a group or channel.
- **Gradient direction is vertical in all three** (Android a `LinearGradient` from (0,0) to (0,height), Web K a default `linear-gradient`, Web A the same with a white start at -300 percent so the top is lighter).
- **Theme change re-reads the colours.** Android keeps the slot index and re-fetches the themed pair on a theme generation change, unless a custom colour was set (`AvatarDrawable.java:612-619`).
- **A ring shrinks the photo.** In all three, a visible story ring makes the photo smaller by a few pixels (Android 4 or 3 dp, Web K 6/54 of the size, Web A 6 px), and the ring is drawn in the space this frees.
- **The in-list ring is a thin line.** Android uses 2 dp unread and 1.3 dp read; Web K and Web A use 2 px; Web A thickens to 4 px above 64 px.
- **Web K's size ladder is a lookup**, one rule per pixel size, each setting `--size` and `--multiplier = 54/size` so the letters scale linearly (`_avatar.scss:279-436`); sizes 30 and 26 differ slightly (30 keeps 1.6875 because the text "won't be centered", `:405-406`).
- **Online dot animates in.** Android steps its progress by 16/150 each frame while the user is online; Web A uses a 200 ms scale and fade.

## Open questions / NOT FOUND

- Web A has no static slot colours: they are `--color-peer-N` values generated from `help.getPeerColors`-style server data (`util/theme.ts:411-443`). A fallback pair for an offline first paint is NOT FOUND.
- Android `getColorIndex` uses `Theme.keys_avatar_background.length`; I read the key list as seven (Red to Pink) from the colour table, not from the array declaration.
- Android profile avatar resting size: only the radius (50) and the scale range (0.96 to 1.38) were read; the 100 dp box is inferred, not read as a size constant.
- Web K and Web A conversation-header avatar override (Web A `MiddleHeader`) was not checked; the 44 is the shared component's default.
- Web K online-dot visibility rules and animation: NOT FOUND in the files read.
- Android second gradient colour for the archive avatar (`avatar_background2Archived`) has no entry in the default list; whether a single colour is used was not confirmed.
- Web K and Web A avatar in a bubble when the sender has no photo and a hidden name: partial (Web A `hidden-user`); the exact glyph is NOT FOUND.
- Android story ring colour for the read state (`stories_circle` grey paint) is built from a key not extracted for file 01.
