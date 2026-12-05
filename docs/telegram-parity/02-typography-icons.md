# 02 - Typography and icons

Scope: typefaces, weights, sizes and line heights for chat text, sender names, time stamps, chat-list rows, headers and badges; and the icon systems (format, grid size, stroke weight, the icons a chat screen needs). All three sources are GPL: numbers, names and behaviour are recorded in our own words with `path:line` references; no font file, icon or SVG is copied or to be copied. Nothing here is a UI string proposal.

Units: Android sizes are `dp` as passed to `AndroidUtilities.dp(...)` (text sizes in these paints are dp-scaled, not `sp`; so the system font-scale setting does not apply unless the app converts it, which was not checked - see NOT FOUND). Web sizes are CSS px; `rem` values are converted at the root size of 16 px (Web K `src/scss/base.scss:481`, Web A `src/styles/index.scss:36` / `:406`, both `font-size: 16px`).

## Sources

| Client | File | Contents |
|---|---|---|
| Android | `TMessagesProj/src/main/java/org/telegram/ui/ActionBar/Theme.java` | message paints `createCommonMessageResources` (`:7721-7775`), time and info paints (`:8111`, `:8134`), chat-list paints (`:7512-7538`, `:7622-7627`) |
| Android | `TMessagesProj/src/main/java/org/telegram/messenger/SharedConfig.java` | `fontSize` default 16 (`:317`), tablet 18 (`:610`) |
| Android | `TMessagesProj/src/main/java/org/telegram/messenger/AndroidUtilities.java` | `bold()` choice of face (`:262-271`), face asset names (`:253-257`) |
| Android | `TMessagesProj/src/main/java/org/telegram/ui/ThemeActivity.java` | text-size slider range (`:311-312`) |
| Android | `TMessagesProj/src/main/java/org/telegram/ui/Cells/DialogCell.java` | chat-list name / message sizes (`:1310-1331`) |
| Android | `.../ui/Components/ChatAvatarContainer.java`, `.../ui/ActionBar/ActionBar.java` | header title / subtitle sizes |
| Android | `TMessagesProj/src/main/assets/fonts/` | bundled faces (listed below) |
| Android | `TMessagesProj/src/main/res/drawable-mdpi/`, `drawable-xxhdpi/` | raster icons (WebP, some PNG); size measured by opening the files |
| Android | `.../ui/ActionBar/BackDrawable.java` | animated menu/back arrow, stroke 2 dp (`:49`, `:51`) |
| Web K | `src/scss/base.scss` | font stack (`:140`), mono (`:150`), weights (`:152-154`), text-size tokens (`:100-108`), line-height and size tokens (`:109-123`) |
| Web K | `src/config/state.ts`, `src/components/sidebarLeft/tabs/generalSettings.tsx`, `src/lib/appImManager.ts` | default and range of the message text size, how it is applied |
| Web K | `src/scss/partials/_badge.scss`, `_button.scss`, `_row.scss`, `_chatlist.scss` | badge and button metrics |
| Web K | `src/scss/tgico/_variables.scss`, `_style.scss`, `src/scss/variables.scss` | icon font `tgico`: codepoints from U+E900, family name (`variables.scss:46`) |
| Web A | `src/styles/index.scss`, `src/styles/_variables.scss`, `src/styles/icons.scss` | font stack, weights, icon font `icons` (private-use codepoints from U+F101) |
| Web A | `src/config.ts`, `src/global/initialState.ts`, `src/components/left/settings/SettingsGeneral.tsx` | message text-size default per platform and slider range |
| Web A | `src/components/middle/message/_message-content.scss`, `src/components/left/main/ChatBadge.module.scss`, `src/components/ui/Button.scss`, `src/components/left/main/Chat.scss` | metrics used below |

## Numbers

### Typefaces

| Property | Android | Web K | Web A | source refs |
|---|---|---|---|---|
| Regular face | system default typeface; no explicit regular face is set on the chat paints | `"Roboto", -apple-system, apple color emoji, BlinkMacSystemFont, "Segoe UI", Roboto, Oxygen-Sans, Ubuntu, Cantarell, "Helvetica Neue", sans-serif` | `"Roboto", -apple-system, BlinkMacSystemFont, "Apple Color Emoji", "Segoe UI", Oxygen, Ubuntu, Cantarell, "Fira Sans", "Droid Sans", "Helvetica Neue", sans-serif` | Web K `base.scss:140`; Web A `index.scss:16-17`; Android: no `setTypeface` on `chat_msgTextPaint` (`Theme.java:7721-7761`) |
| Bold / medium face | `rmedium.ttf` (Roboto Medium), or the system face at weight 500 when `useSystemBoldFont` is on and SDK >= 28 | weight 500 (`--font-weight-bold: 500`) | weight 500 (`--font-weight-semibold: 500` in `index.scss:23`; `--font-weight-medium: 500` in `_variables.scss:413`) | Android `AndroidUtilities.java:262-271`; Web K `base.scss:152`; Web A as listed |
| Normal weight | n/a | 400 | 400 (`--font-weight-normal`) | Web K `base.scss:153`; Web A `_variables.scss:412` |
| Monospace | `rmono.ttf` / `rmono_var.ttf` | `'Roboto Mono', monospace` | NOT FOUND in the files read | Android `AndroidUtilities.java:254`; Web K `base.scss:150` |
| Other bundled faces | `rextrabold.ttf`, `rmediumitalic.ttf`, `ritalic.ttf`, `rcondensedbold.ttf`, `mw_bold.ttf` (serif, for articles), `num.otf`, `gram.ttf` | `Numbers Rounded` (`base.scss:24-29`), a set of decorative faces under `public/assets/fonts` | decorative faces under `public/fonts` (`Chewy`, `CourierPrime-Bold`, `FugazOne` among them) | directory listings |
| Persian override | none | none | `"Vazirmatn"` first when `html[lang="fa"]` | Web A `index.scss:81-85` |

### Message text sizes

| Property | Android | Web K | Web A | source refs |
|---|---|---|---|---|
| Default body size | 16 (tablet 18) | 16 px | 16 px (iOS 17, macOS 15) | Android `SharedConfig.java:317`, `:610`; Web K `config/state.ts:477`, `base.scss:100`; Web A `config.ts:158-160`, `initialState.ts:100-102` |
| User range | 12 to 30, integer steps | 12 to 20, step 1 | 12 to 20 | Android `ThemeActivity.java:311-312`; Web K `generalSettings.tsx:60-62`; Web A `SettingsGeneral.tsx:112-113` |
| Body line height | not set on the paint (layout uses font metrics) | 1.3125 x size (= 21 px at 16) | 1.3125 in the text block (context of the line not fully read) | Web K `base.scss:101`; Web A `_message-content.scss:73` |
| Sender name (in bubble) | `(2*size + 10)/3` dp = 14 at 16, bold | size - 2 px = 14 at 16 (secondary size), weight bold | size - 2 px = 14, weight medium, line height 1.25, coloured | Android `Theme.java:7764-7766`; Web K `base.scss:103`; Web A `_message-content.scss:288-290` |
| Reply name / reply text | same `smallerDp` = 14 | secondary text size 14, line height size-2+4 = 18 | NOT FOUND | Android `Theme.java:7766-7767`; Web K `base.scss:103-104` |
| Quote text | `smallerDp - 1` = 13 | NOT FOUND | NOT FOUND | Android `Theme.java:7768` |
| Time stamp | 12 | size - 4 px = 12 | NOT FOUND in the files read (meta size not located) | Android `Theme.java:8134`; Web K `base.scss:105` |
| Service text (date pill, join notices) | `smallerDp` = 14 (`chat_explanationTextPaint`) | size - 1 px = 15 | `message-text-size - 2px` = 14 in a chip that uses the service-text colour | Android `Theme.java:7769`; Web K `base.scss:107`; Web A `_message-content.scss:14` |
| Custom emoji in text | follows line metrics | size + 4 px = 20 | NOT FOUND | Web K `base.scss:108` |
| Emoji-only messages | one emoji 46, two 38, three 30; a six-entry table of larger sizes is .68/.46/.34/.28/.22/.19 x 120 (which emoji counts map to which entry was not read) | NOT FOUND | NOT FOUND | Android `Theme.java:7753-7760` |
| Media info (duration chip) | 12 | NOT FOUND | NOT FOUND | Android `Theme.java:8111` |
| Bot button text | 15, bold | NOT FOUND | NOT FOUND | Android `Theme.java:7763` |

### Chat list, headers, badges

| Property | Android | Web K | Web A | source refs |
|---|---|---|---|---|
| Row title | 16 dp bold (effective; see Behaviour on `|| true`) | NOT FOUND (not mapped) | NOT FOUND (not mapped) | Android `DialogCell.java:1316,1322`, `Theme.java:7536` |
| Row message line | 15 dp (effective) | NOT FOUND | NOT FOUND | Android `DialogCell.java:1318,1322` |
| Row time | 12 | NOT FOUND | NOT FOUND | Android `Theme.java:7622` |
| Unread badge number | 12 dp bold | 14 px, bold, line height = badge height | 14 px, weight medium, line height 23 px | Android `Theme.java:7520,7512`; Web K `_badge.scss:7-12`; Web A `ChatBadge.module.scss:10-12` |
| Badge height / min width / side padding | NOT FOUND here (see file 03 if it maps the row) | 22 px / 22 px / 7 px | 22 px / 22 px / 7 px | Web K `_badge.scss:4-6,12-13`; Web A `ChatBadge.module.scss:4-8` |
| Badge corner radius | NOT FOUND here | half the height (fully round) | 12 px | Web K `_badge.scss:6`; Web A `ChatBadge.module.scss:8` |
| Archive row label | 13 dp | NOT FOUND | NOT FOUND | Android `Theme.java:7627` |
| Chat header title | 18 dp bold (normal), 17.5 in compact glass mode | NOT FOUND | NOT FOUND | Android `ChatAvatarContainer.java:284-286`, `:721`, `:772` |
| Chat header subtitle | 14 dp (13.5 compact) | NOT FOUND | NOT FOUND | Android `ChatAvatarContainer.java:309`, `:747`, `:775` |
| Generic action-bar title / subtitle | 20 (18 landscape phone), subtitle 14 (tablet 16) | NOT FOUND | NOT FOUND | Android `ActionBar.java:819`, `:1634-1652` |
| Web size tokens | n/a | size tokens 24 / 20 / 18 / 16 / 15 px (`:119-123`); line-height tokens 30 / 26 / 24 / 21 / 20 / 18 / 17 / 16 / 15 px for sizes 24 / 20 / 18 / 16 / 15 / 14 / 13 / 12 / 11 (`:109-117`) | NOT FOUND (tokens by `rem`) | Web K `base.scss:109-123` (smaller size tokens after `:123` not read) |

### Icons: system and grid

| Property | Android | Web K | Web A | source refs |
|---|---|---|---|---|
| Format | raster WebP (some PNG), white on transparent, tinted at draw time | icon font `tgico` (TTF, WOFF, SVG sources), one glyph per name | icon font `icons`, built from SVG files | Android `res/drawable-*/`; Web K `tgico/_style.scss:5-9`; Web A `icons.scss:3-6` |
| Count | 1004 files at xxhdpi, 1002 at mdpi (546 of the xxhdpi names start with `msg_`, `input_`, `menu_` or `ic_`) | 653 `$tgico-*` variables in `_variables.scss` | 454 map entries in `icons.scss`; 428 SVG source files in `src/assets/font-icons` | directory listings and counts |
| Codepoint range | n/a | from U+E900 (`check`) | from U+F101 (`2fa-filled`) | Web K `_variables.scss:1`; Web A `icons.scss:23-24` |
| Grid size | 24 dp for `msg_*`, `ic_ab_*`, `chats_*` icons; 28 dp for composer icons `input_attach`, `input_mic`, `input_smile`; 12 dp for the sent check `msg_check_s` and `msg_halfcheck` | 1.5 rem = 24 px button icon | 1.5 rem = 24 px (SVG viewBox 32 x 32, filled paths) | Android files opened with PIL (mdpi sizes); Web K `_button.scss:26,63`; Web A `Button.scss:292,332` |
| Style | outline, rounded ends, no fill | outline set plus `_filled` variants as separate names | filled glyph set plus `-filled` variants as separate names | `msg_pin`, `msg_delete` etc. rendered and inspected; name lists |
| Stroke weight | about 2 dp: measured stroke runs at xxhdpi are mostly 5 to 7 px of 72 (= 1.7 to 2.3 dp); the animated back/menu arrow draws a 2 dp stroke in code | NOT FOUND (glyph outlines) | NOT FOUND (glyph outlines) | measured by script from `drawable-xxhdpi/msg_search`, `msg_delete`, `msg_forward`, `msg_pin`, `msg_edit`, `input_attach`; `BackDrawable.java:49,51` |

Measured stroke values (xxhdpi px, most common run length): `msg_search` 5-6, `msg_delete` 5, `msg_forward` 6-7, `msg_pin` 7, `msg_edit` 7, `msg_copy` 6, `msg_mute` 5-7, `msg_archive` 5, `input_attach` 7 (of 84), `input_smile` 5-6. These are approximate: curved and diagonal edges inflate a horizontal run.

Button hit sizes in Web A (`Button.scss`): heights 48 px (`:44`), 40 px (`:274`), 36 px (`:301`), a round 28 px (`:307`) variant and 48 px width (`:328`); which class owns which was not mapped.

### Icon names for the chat screen (reference only, to match against our own icon set)

| Meaning | Android file (res/drawable-mdpi) | Web K name | Web A name |
|---|---|---|---|
| Send | `msg_send` (24) | `send2` (`:289`) | `send` (`icons.scss:350`) |
| Attach | `input_attach` (28) | `attach` (`_variables.scss:29`) | `attach` |
| Emoji | `input_smile` (28) | `smile` (`:303`) | `smile` |
| Voice | `input_mic` (28) | `microphone` (`:213`) | `microphone` |
| Sent / read ticks | `msg_check_s` (12), `msg_halfcheck` (12) | `check` (U+E900) / `checks` (U+E901) | `message-pending`, `message-read`, `message-failed` (`icons.scss:236-238`); no sent-only name found |
| Delete | `msg_delete` | `delete` (`:105`) | `delete` |
| Forward | `msg_forward` | `forward` (`:142`) | `forward` |
| Pin | `msg_pin`, `chats_pin` | `pin` (`:242`) | `pin` |
| Mute | `msg_mute` | `mute` (`:223`), `muted` (`:224`) | `mute`, `muted`, `unmute` |
| Archive | `msg_archive` | `archive` (`:22`) | `archive` |
| Back | `ic_ab_back` (24) | `back` (`:53`) | `arrow-left` (`icons.scss:45`) |
| More | `ic_ab_other` (24) | `more` (`:219`) | `more` |
| Close | `msg_clear` | `close` (`:87`) | `close` |
| Edit | `msg_edit` | `edit` (`:120`) | `edit` |
| Copy | `msg_copy` | `copy` (`:93`) | `copy` |
| Reply | not read | `reply` (`:272`) | `reply` (`:334`) |
| Mention | `msg_mention` | `mention` (`:204`) | `mention` (`icons.scss:233`) |

## Behaviour

- **One setting scales the chat.** Android: the single `fontSize` value is read into the message paint (`Theme.java:7761`); sender, reply and quote text are derived from it by the formula `smallerDp = (2*fontSize + 10)/3` (with the older formula `6 + fontSize/2` left in a comment, `:7764`), so at 12 they are 11 and at 30 they are 23.3. Web K and Web A scale in the same spirit by `calc(var(--messages-text-size) - Npx)`; Web K publishes the token on the root element when the setting changes (`appImManager.ts:3081-3084`).
- **Android default reset.** In the appearance screen the "reset" check treats a size different from 16 (18 on tablet) as modified (`ThemeActivity.java:1792-1794`).
- **Chat-list size block is forced.** In `DialogCell` the branch that sets the 16/15 pair is guarded by `useForceThreeLines || SharedConfig.useThreeLinesLayout || true` (`:1310`), so the trailing `|| true` makes it always run and `paintIndex` is always 1. The effective sizes are therefore 16 dp title and 15 dp message; the 17/16 pair in the same block is set but not used for drawing. This is a quirk of the fork read (it has extras such as a compact mode); a clean upstream may differ.
- **Bold face choice.** Android uses its bundled Roboto Medium unless the user turned on system bold and the device is Android 9 or newer, in which case the system face at weight 500 is used (`AndroidUtilities.java:262-271`). So "bold" in this app is weight 500, never 700.
- **Web weights.** Both web clients treat weight 500 as bold (comment in Web A: Roboto is naturally heavy, so 500 reads well, `index.scss:23`). Web A has a second set with 600 at `index.scss:78` (context not read; likely a platform override).
- **Icons are tinted, not coloured.** Android icons are white masks coloured with the theme key at draw time; the web fonts take `color` from CSS. Filled variants are separate glyph names, not a toggled style.
- **Compact header on glass mode (Android).** Title and subtitle drop by 0.5 dp (17.5 and 13.5) in the compact layout (`ChatAvatarContainer.java:721-775`).

## Open questions / NOT FOUND

- Android regular text face: no typeface is assigned to the message or chat-list message paint in the files read, so it is the platform default. Whether `AndroidUtilities` scales text by the system font scale was not checked.
- Web K chat-list row title and subtitle sizes: the row uses shared `row-title` / `row-subtitle` rules and `--font-size-*` tokens in `_row.scss` and `_chatlist.scss`; the final size per element was not mapped. NOT FOUND.
- Web A chat-list row title and subtitle sizes, time stamp size, header sizes: not mapped. NOT FOUND.
- Web K and Web A icon stroke weight: glyph outlines in a font, no number in code. NOT FOUND. Android is approximate (about 2 dp).
- Android icon name for reply and the Web K / Web A names of the sent-only tick were not located.
- Android letter spacing, text shadow and tabular-number settings: not searched. Web K digits use the `Numbers Rounded` face in some places (`base.scss:24-29`); where is not mapped.
- Web A `_message-content.scss:73` (line height 1.3125) and `:160` (1.35): the selector owning each was not confirmed.
- Whether any of the three clients ships an Arabic-specific face: only Web A's Persian override (`Vazirmatn`) was found; none for Arabic.
