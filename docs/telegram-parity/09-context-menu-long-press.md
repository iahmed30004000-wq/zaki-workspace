# 09 — Context menu (long-press on mobile, right-click / hold on desktop)

> Numbers only, own words. Android = `DrKLO/Telegram`; Web K = `morethanwords/tweb`; Web A = `Ajaxy/telegram-tt` (snapshot of 2026-12-05).
> Paths are repo-relative. Android `ChatActivity.java` is under `TMessagesProj/src/main/java/org/telegram/ui/`; `res/` is `TMessagesProj/src/main/res/`.
> Row heights etc. in Android are dp (= css px at 1x). Web K root font-size is 16 px (`src/scss/base.scss:481`), so 1rem = 16 px; Web A: same assumption, root font-size NOT VERIFIED here.

## Sources

| Client | File | What is in it |
|---|---|---|
| Android | `ui/ChatActivity.java:32692-32705` | message-menu layout: background drawable, min width, radius, padding |
| Android | `ui/ChatActivity.java:34002-34084` | window flags, popup X/Y placement rules, dim call |
| Android | `ui/ChatActivity.java:11346-11510` | `dimBehindView`: the dim behind the lifted bubble (alpha 0.2, 320 ms) |
| Android | `ui/ChatActivity.java:47291-47860` | the order of menu entries per message type (`options.add(OPTION_*)`) |
| Android | `ui/ChatActivity.java:1250-1290` | `OPTION_*` ids |
| Android | `ui/ChatActivity.java:1738-1768` | what a long press does (menu + start of drag-select) |
| Android | `ui/Components/RecyclerListView.java:1215-1236, 2040-2060` | long-press timeout + haptic |
| Android | `ui/ActionBar/ActionBarPopupWindow.java` | popup layout: item cascade animation, window show/dismiss durations |
| Android | `ui/ActionBar/ActionBarMenuSubItem.java` | one row: height, paddings, icon, text size |
| Android | `ui/Components/ReactionsContainerLayout.java` | reaction bar above the menu: sizes, enter animation |
| Android | `res/anim/popup_context_in.xml`, `res/values/styles.xml:103` | the window enter animation used when there is no reaction bar |
| Web K | `src/scss/partials/_button.scss:107-420` | `.btn-menu` box, `.btn-menu-item`, mobile variant |
| Web K | `src/scss/partials/_button.scss:680-930` | `.btn-menu-reactions*` bar |
| Web K | `src/scss/base.scss:65-81, 135, 252, 277, 355, 508-519` | transition tokens, shadow, menu background |
| Web K | `src/helpers/positionMenu.ts:11-15, 169-260` | placement near window edges |
| Web K | `src/helpers/dom/attachContextMenuListener.ts`, `src/helpers/dom/touchHold.ts` | hold duration |
| Web K | `src/components/chat/messageTap.ts` | tap / double-tap on touch screens |
| Web K | `src/components/chat/contextMenu.ts:1060-1650` | order of entries |
| Web K | `src/components/chat/reactionsMenu.ts:48-52` | reaction size constants |
| Web A | `src/components/ui/Menu.scss`, `src/components/ui/MenuItem.scss` | menu bubble + row |
| Web A | `src/components/middle/message/MessageContextMenu.tsx`, `.scss` | message menu, order of entries, reaction bar slot |
| Web A | `src/components/middle/message/reactions/ReactionSelector.scss` | reaction bar |
| Web A | `src/hooks/useContextMenuHandlers.ts:12-13, 181` | long-tap timer |
| Web A | `src/hooks/useMenuPosition.ts:49-50, 230-280` | placement near edges |
| Web A | `src/styles/_variables.scss:286, 306, 358-359`, `src/styles/_mixins.scss:398-415` | menu radius, glass shadow, z-index |

## Numbers

### The popup box

| Property | Android (dp) | Web K (px) | Web A (px) | Source |
|---|---|---|---|---|
| Min width | 200 (`popupLayout.setMinimumWidth(AndroidUtilities.dp(200))`) | 180 desktop (`min-width: 11.25rem`); `auto` on mobile layout (`.is-mobile`) | 216 (`min-width: 13.5rem`; menu is `fluid`) | Android `ChatActivity.java:32693`; Web K `_button.scss:121, 177-181`; Web A `Menu.scss:5-7, 36-37` |
| Max width | not set on the layout; a row text is capped by `setMaxWidth(dp(200))` in the generic menu item, 240 for an info row | none (`width: max-content`); `.is-multiline/.is-secondary` rows max 240 (15rem) | none; subtitle max 240 (15rem) | Android `ActionBarMenuItem.java:109`, `ChatActivity.java:33430`; Web K `_button.scss:123, 204-208`; Web A `MenuItem.scss:151-153` |
| Corner radius | 12 (`.setRadius(dp(12))`; clip path for gaps also 12) | 16 (`$border-radius-medium`); the menu box and `.btn-menu-items` | 16 (`--border-radius-menu: 1rem`, with `corner-shape: squircle`) | Android `ChatActivity.java:32704`, `ActionBarPopupWindow.java:551`; Web K `variables.scss:3`, `_button.scss:131-134`; Web A `_variables.scss:286`, `Menu.scss:44` |
| Outer padding of the box | 8 on every side (the 9-patch shadow/inset; `.setPadding(dp(8))`) | 4 top+bottom (`--btn-menu-padding: .25rem`), rows inset 4 left/right; mobile: 8 top+bottom, rows full-bleed | 8 top+bottom (`padding: 0.5rem 0`); compact: 4 | Android `ActionBarPopupWindow.java:166`, `ChatActivity.java:32705`; Web K `_button.scss:108, 130, 186-189, 316`; Web A `Menu.scss:40, 133-135` |
| Background colour | theme key `actionBarDefaultSubmenuBackground` (value lives in the theme files — see `01-colors-themes.md`) | `--menu-background-color`: day `rgba(surface, .85)` (`--backdrop-opacity: .85`), night `rgba(surface, .75)`, mobile/old: solid `--surface-color`; `--menu-backdrop-filter: blur(50px)` (none on mobile) | `--color-background-compact-menu`: `#FFFFFFBB` (day); night `rgb(33,33,33,0.867)`; backdrop blur from `$glass-filter` / `blur(10px)` | Android `ChatActivity.java:32700`; Web K `base.scss:135-136, 277, 355, 444`; Web A `_variables.scss:71`, `index.scss:532`, `_mixins.scss:398-415` |
| Shadow | 9-patch `popup_fixed_alert4` (shadow pixels baked in the PNG; the PNG itself is not read here) | `0 0 10px rgba(0,0,0,.15)` (`--menu-box-shadow`, `--menu-box-shadow-color`) | `--shadow-glass` = `0 .25rem 1.25rem -.25rem rgba(0,0,0,.16), 0 0 0 1px rgba(0,0,0,.03)` plus `--shadow-glass-light` (value NOT READ) | Android `ChatActivity.java:32692`; Web K `base.scss:135, 252`; Web A `_variables.scss:306`, `_mixins.scss:401` |
| Blur behind the popup | blurred copy of the screen (`scrimBlur3Factory`) behind the menu background | `blur(50px)` on desktop only | glass filter (`$glass-filter`, value NOT READ); `body.no-menu-blur` turns it off | Android `ChatActivity.java:32700-32705`; Web K `base.scss:136`; Web A `_mixins.scss:407-410` |

### One row

| Property | Android (dp) | Web K (px) | Web A (px) | Source |
|---|---|---|---|---|
| Row height | 48 (`itemHeight = 48`); 56 for an "about" row; 64 for the welcome-revert row (`setItemHeight(64)`); +8 if text wraps (`expandIfMultiline`) | 32 desktop (`height: 2rem`, padding 4 v); **48 on mobile layout** (`height: 3rem`) | 48 normal (padding 12 top+bottom + line-height 24 = 48, derived); compact row: padding 4 + 24 line-height + margin 2 = ~32-36 (derived, NOT a fixed height) | Android `ActionBarMenuSubItem.java:61, 140-143`, `ChatActivity.java:33396, 33466`; Web K `_button.scss:187-203, 189-197`; Web A `MenuItem.scss:14-16, 21` |
| Horizontal padding | 18 left/right (`setPadding(dp(18),0,dp(18),0)`) | 12 left/right (desktop); 16 left / 40 right (mobile) | 16 left/right | Android `ActionBarMenuSubItem.java:97`; Web K `_button.scss:188-190, 188-193`; Web A `MenuItem.scss:21` |
| Icon size | image view is 40 tall, icon centred in a 43-wide slot (text starts at 43) | 20 (`--icon-size: 1.25rem`); mobile 24 (1.5rem) | 24 (`font-size: 1.5rem`); compact 20 | Android `ActionBarMenuSubItem.java:105, 230`; Web K `_button.scss:190-192, 195-197`; Web A `MenuItem.scss:62-65, 190-196` |
| Icon to text gap | text left padding 43 means icon left edge 18 -> text 43 from the row padding edge | `--icon-margin: 1.25rem` = 20 (icon box 20 + 20 -> text at 40); mobile 24 | `margin-right: 2rem` = 32 after the 24 px icon | Android `ActionBarMenuSubItem.java:230`; Web K `_button.scss:191, 196`; Web A `MenuItem.scss:62-65` |
| Text size / weight | 16 sp; 14 sp when `setMultiline`; sub-text 13 sp | 14 px / line-height 18, weight bold (`--font-weight-bold`); mobile 16 px / 21, weight 400 | 16 px (menu `font-size: 1rem`); compact 14 px weight medium | Android `ActionBarMenuSubItem.java:110, 211, 391`; Web K `_button.scss:206-208, 195-199`; Web A `MessageContextMenu.scss:5`, `MenuItem.scss:174-176` |
| Row corner radius | 0 (rows are full-width, the box clips); first/last row get the box radius (`ActionBarMenuSubItem(ctx, top, bottom)`) | 12 (`$border-radius`), rows inset 4 px; mobile: 0 | 0 normal; compact rows 12 | Android `ChatActivity.java:33460`; Web K `variables.scss:2`, `_button.scss:212-214, 198`; Web A `MenuItem.scss:154-156` |
| Icon colour | `actionBarDefaultSubmenuItemIcon` (multiply) ; text `actionBarDefaultSubmenuItem`; destructive row uses a red text key | icon `currentColor`; mobile icon `--secondary-text-color`; danger hover = red tint | `--color-text`; destructive `--color-error` | Android `ActionBarMenuSubItem.java:85-90`; Web K `_button.scss:190-198`; Web A `MenuItem.scss:99-101` |
| Pressed / hover | selector colour `dialogButtonSelector` | hover/active: `--light-secondary-text-color` fill; `:active` scale(.96), 100 ms (level 1+) | hover `--color-chat-hover`; active `--color-item-active`; compact `:active` scale(.98), 150 ms | Android `ActionBarMenuSubItem.java:88`; Web K `_button.scss:222-224, 344-347, hover.scss`; Web A `MenuItem.scss:88-90, 160-166, 204-215` |
| Disabled | alpha 0.5 | `--disabled-opacity: .3` | alpha 0.5 | Android `ActionBarPopupWindow.java:333`; Web K `base.scss:132`; Web A `MenuItem.scss:84` |
| Gap / separator between groups | `GapView` 8 high (6 in ActionBarMenuItem generic menus) , fill = text colour at alpha 0.06 | `separator` rows (thin) — NOT MEASURED | `MenuSeparator` component — NOT MEASURED | Android `ChatActivity.java:32715, 34017`, `ActionBarMenuItem.java:640`; Web K / Web A NOT FOUND (not opened) |

### Reaction bar attached on top of the menu

| Property | Android (dp) | Web K (px) | Web A (px) | Source |
|---|---|---|---|---|
| Bar height | layout height = 52 + top margin (max(20, 7 + hint height)) + 22 (`getLayoutParams().height = dp(52) + margin + dp(22)`); the ChatActivity padding of the bar is 4 top / 22 bottom, i.e. the last 22 is room for the tail circles (interpretation) | 40 (`--height: 2.5rem`) | 40 (`__reactions` height 2.5rem) | Android `ReactionsContainerLayout.java:1772-1776`, `ChatActivity.java:33772`; Web K `_button.scss:705`; Web A `ReactionSelector.scss:122-125` |
| Padding inside | 4 top, 4 side (+24 on the start side for the hint area), 22 bottom | 1 px inner (`$padding: .0625rem`) | 0 top/bottom, 8 side | Android `ChatActivity.java:33771-33772`; Web K `_button.scss:732-748`; Web A `ReactionSelector.scss:123-125` |
| One reaction cell | 36 wide (`dp(36)*n + dp(2)*(n-1) + dp(16)` for total width), icon 34x34 | 36 = 28 icon (`--size: 1.75rem`) + 4+4 padding; JS side: `REACTION_SIZE 28`, `PADDING 6`, container 40 | custom-emoji size 32 (`--custom-emoji-size: 2rem`); "show more" button 32 | Android `ReactionsContainerLayout.java:1552, 2120-2121`; Web K `_button.scss:856-858`, `reactionsMenu.ts:48-52`; Web A `ReactionSelectorReaction.module.scss:2`, `ReactionSelector.scss:127-134` |
| Max reactions shown | by width: `(displayWidth - 36) / 34` columns for the picker; first row is "recent + available" | `REACTIONS_MAX_LENGTH = 7` | NOT FOUND (all enabled reactions scroll) | Android `ReactionsContainerLayout.java:589`; Web K `reactionsMenu.ts:48` |
| Pill radius | blurred background drawable radius 24 (main), 8 and 4 for the two tail circles (`setRadius(dp(24)/dp(8)/dp(4))`); public field `radius = dp(72)` exists (use NOT VERIFIED) | `border-radius: var(--height)` = fully round | 20 (`border-radius: 1.25rem`) | Android `ReactionsContainerLayout.java:159, 630-642`; Web K `_button.scss:719`; Web A `ReactionSelector.scss:95` |
| Tail "bubbles" (the two circles that join the bar to the bubble) | big circle radius 8 (`bigCircleRadius = dp(8)`), offset 36 from the edge (`bigCircleOffset = dp(36)`); small circle radius 4 (`smallCircleRadius = bigCircleRadius / 2`) | big tail 16 wide x 8 tall (`--size: 1rem`), border-radius `0 0 1rem 1rem`; small tail not used in current Web K (commented) | big 16x8 at right 18, bottom -8; small 8x8 circle at right 18, bottom -20; both hidden at <= 600 px | Android `ReactionsContainerLayout.java:160-162`; Web K `_button.scss:775-786`; Web A `ReactionSelector.scss:44-83` |
| Shadow of the bar | NOT FOUND (9-patch/blur) | `drop-shadow(0 .125rem .5rem rgba(0,0,0,.24))` = `0 2px 8px` at .24 | glass shadow as the menu | Web K `_button.scss:690-694`; Web A `ReactionSelector.scss:35-37` |
| Gap bar to menu | the bar is its own window layer stacked above; menu left margin 16, right margin 36 when reactions exist (`createLinearRelatively(... 16, 0, 36, 0)`) | 8 (`--menu-offset: calc((var(--height) + .5rem) * -1)`: bar sits 8 px above) ; mobile 16 | `top: -0.5rem` (8 px) and `translateY(calc(-100% - 0.5rem))` inside the message menu | Android `ChatActivity.java:33847` (margins 16 / 36); Web K `_button.scss:709-711, 183-185`; Web A `ReactionSelector.scss:5-6`, `MessageContextMenu.scss:97-100` |
| Items bar side offset (desktop menus with bar) | n/a | `--bubble-side-offset: -2.5rem`, `--other-side-offset: -1rem` | menu gets `margin-inline-end: 2.75rem` (>= 600 px) so the bar overhangs | Web K `_button.scss:706-707`; Web A `MessageContextMenu.scss:39-41` |

### Dim / lift of the pressed bubble

| Property | Android | Web K | Web A | Source |
|---|---|---|---|---|
| Dim layer | a full-screen `Paint` drawn over the list; target alpha **0.2** (`enable ? 0.2f`); the Paint is created with `new Paint()` and no colour is set, so Android's default (black) is what is drawn — default-colour is an Android API fact, not read from this file | NOT FOUND for the context menu (desktop menus open with no dim; selected bubble gets a selection tint) | the menu has a transparent full-screen `.backdrop` (catches the outside click) and NO dim | Android `ChatActivity.java:11347, 11424-11482, 18995-18998`; Web A `Menu.scss:14-24` |
| Dim in / out animation | 320 ms, `CubicBezierInterpolator.EASE_OUT_QUINT` = `cubic-bezier(.23, 1, .32, 1)` | n/a | n/a | Android `ChatActivity.java:11481-11482` |
| Lift of the bubble | the pressed cell (`scrimView`) is drawn ABOVE the dim, un-dimmed, in place — no scale, no elevation; when the dim runs out the cell is invalidated normally. Other floating buttons (jump-to-bottom stack) fade out (`View.ALPHA` to 0) while dimmed | n/a | n/a | Android `ChatActivity.java:11424-11433, 11473-11476, 19008-19031` |
| Blur variant | when `blur=true`, a blurred bitmap of the screen is drawn at `scrimViewProgress` alpha instead of the flat dim | n/a | n/a | Android `ChatActivity.java:11350-11353, 18985-18991` |
| Scrolling while open | list scrolling is disabled (`chatLayoutManager.setCanScrollVertically(false)`), `chatListView.stopScroll()` | list keeps its scroll (menu is positioned with `position: absolute`) ; `disableScrolling` is applied to the reaction picker only | `disableScrolling(scrollableRef)` while open | Android `ChatActivity.java:34082-34083`; Web A `MessageContextMenu.tsx:424-426` |

## Behaviour

### Triggers and timings

- **Android long-press delay** = the system value, `ViewConfiguration.getLongPressTimeout()` (not hard-coded; the Android platform default is 500 ms, a platform fact not read from this repo). The list re-applies it in `setOnItemLongClickListener` (`ui/Components/RecyclerListView.java:2046-2060`).
- **Haptic**: on a handled long press the row gets `performHapticFeedback(HapticFeedbackConstants.LONG_PRESS)` (`RecyclerListView.java:1223-1231`). A message `ChatMessageCell` also does it at `ChatMessageCell.java:2343` (inside the cell's own long-press path). Web K / Web A: NOT FOUND (no vibration call in the menu path; `vibrate` greps hit only wallet/web-app files).
- **What the long press does on Android** (`ChatActivity.java:1738-1768`): opens the menu (`createMenu(..., longpress)`), and in the same call starts a drag-select session (`startMultiselect(position)`) so that, if the finger keeps moving, the list turns into selection mode and extends the selection by dragging. When selection mode is already active the long press toggles the row instead (`processRowSelect`). A long press is ignored while text selection is active, in preview mode, or inside a container.
- **Web K desktop**: `contextmenu` event (right-click). **Web K touch**: a plain **tap** on a bubble opens the menu (`attachMessageTap`); a second tap within **300 ms** (`DOUBLE_TAP_TIMEOUT = 300`) and **24 px** (`DOUBLE_TAP_SLOP = 24`) sends a quick reaction instead — the first tap only waits those 300 ms where a quick reaction exists, otherwise opens at once (`src/components/chat/messageTap.ts:4-6, 117-125`). A hold on a reaction chip opens that reaction's menu.
- **Web K hold** (iOS-with-touch path, other touch devices use native `contextmenu`): `TOUCH_HOLD_DURATION = .4e3` = **400 ms** (`src/helpers/dom/touchHold.ts:8`), cancelled by `touchmove`, `touchend`, `touchcancel` or a second finger (`attachContextMenuListener.ts:60-92`). After the menu opens the next `touchend` is swallowed so the menu does not close at once (`attachContextMenuListener.ts:96-98`).
- **Web A**: long tap = **200 ms** (`LONG_TAP_DURATION_MS = 200`), cancelled by touchmove/touchend/touchcancel; position taken from the first touch (`useContextMenuHandlers.ts:12, 181-188`). A separate generic `useLongPress` hook uses 250 ms (`src/hooks/useLongPress.ts:5`) for non-menu uses (buttons).
- Menu is closed after **200 ms** `ANIMATION_DURATION` before its reaction bar is "ready" (`MessageContextMenu.tsx:167, 410-418`).

### Positioning near the screen edges

- **Android X**: right edge of the popup anchored to the touch X minus 28 dp (`popupX = v.getLeft() + x - width + paddingLeft - dp(28)`), then clamped to **6 dp** from both screen sides (`ChatActivity.java:34019-34024`).
- **Android Y**: start at the touch Y inside the list; popup height used for the test is `menuHeight + 48 dp`; clamp between `minY = chatList.y + 24 dp` and `maxY = totalHeight - height - 8 dp`; if the menu content (without 9-patch padding) is taller than **240 dp**, the top is pulled up so the first 240 dp stay near the finger. If the menu does not fit on screen at all it sits under the status bar (`ChatActivity.java:34036-34056`). The menu body gets a max-height equal to the space left (`34058`).
- Keyboard is added to the available height when it is open (> 20 dp); the menu is then kept above the keyboard (`keepScrimPopupAboveKeyboard`).
- **Web K**: `positionMenu` — 8 px padding to every window edge (`PADDING_*: 8`), on desktop the menu's start edge is at the pointer X (opens away from the pointer toward the end side); if it does not fit it is not flipped but pinned to `windowWidth - menuWidth - 8` (class `-center`); vertical: top edge at the pointer Y when it fits, otherwise pinned to `windowHeight - menuHeight - 8` (the `bottom` branch of the code is computed but never chosen) (`positionMenu.ts:11-15, 169-262`). Mobile layout mirrors the horizontal side (`side = mediaSizes.isMobile ? 'right' : 'left'`). Floating (trigger-anchored) menus use a **16 px** window margin and may flip sides (`DEFAULT_MENU_WINDOW_MARGIN = 16`, `positionMenu.ts:15, 36-53`).
- **Web A**: 16 px comfort space to window edges (`MENU_POSITION_VISUAL_COMFORT_SPACE_PX = 16`), 12 px bottom margin for max-height (`MENU_POSITION_BOTTOM_MARGIN = 12`); extra top padding = height of the middle header so the menu never covers it (`useMenuPosition.ts:49-50, 245-278`, `MessageContextMenu.tsx:399-407`). Transform origin follows the side it opens on.

### Open / close animation

- **Android popup window (box)**: for menus that show their own animation — back scale Y from 0 to 1 and back alpha 0 to 255 together over **150 + 16 x visibleItemCount ms**; each item cascades in with alpha 0 to 1 and a 6 dp slide (`-6 dp` from the top; `+6` when shown from bottom) — cascade wave length 4 items (`AndroidUtilities.cascade(..., 4)`) (`ActionBarPopupWindow.java:897-899, 884-889`; single-item animator 180 ms, `DecelerateInterpolator` default factor, same 6 dp, at `386-399`). Pivot: right-top (`setPivotX(width)`, `setPivotY(0)`).
- **Android dismiss**: the chat message menu uses **220 ms** (`setDismissAnimationDuration(220)`, `ChatActivity.java:34002`); default is 150 ms (`ActionBarPopupWindow.java:69`). The dismiss slides 5 dp (up if from top) and fades (`ActionBarPopupWindow.java:1068`), or with `scaleOut` goes to scale 0.8 and alpha 0.
- **Android window enter animation when there is no reaction bar** (`PopupContextAnimation`): alpha 0 to 1 over 150 ms + scale 95% to 100% over 200 ms with the platform overshoot interpolator, pivot bottom-right (`res/anim/popup_context_in.xml`).
- **Android reaction bar enter**: transition progress 0 to 1 over **250 ms**, `OvershootInterpolator(0.5)` (`ReactionsContainerLayout.java:1532-1536`); each reaction icon then pops with an overshoot scale over 300 ms (`ReactionsContainerLayout.java:2499-2507`); a selected reaction scales to 0.76 over 240 ms `EASE_OUT_QUINT` (`2042-2043`); pressed-state cancel animation 150 ms `DEFAULT` = `cubic-bezier(.25,.1,.25,1)` (`2381-2382`).
- **Web K**: closed state `opacity 0; scale(.8)`; open state `opacity 1; scale3d(1,1,1)`; transition `.2s cubic-bezier(.4, 0, .2, 1)` on opacity, transform, visibility (`--btn-menu-transition`, `base.scss:81`; `_button.scss:136-140, 218-224`). At reduced animation level the scale is dropped (fade only), at level 0 no transition (`_button.scss:142-148`). Origin = the corner nearest the pointer (classes `bottom-left` / `bottom-right` / `top-*` / `center-*`, `_button.scss:240-296`). Reaction bar standalone: `scale(.8)` to 1 with `--transition-standard-in` (= 300 ms standard, 200 ms in reduced mode) (`_button.scss:696-707`). Hover on a reaction scales it 1.25 (`.1s linear` or standard) on desktop non-Safari (`_button.scss:884-900`).
- **Web A**: `opacity` + `transform` **150 ms** `cubic-bezier(0.2, 0, 0.2, 1)`, start scale **0.85**; closing 200 ms `ease-in`; `.close-fast` 70 ms (`Menu.scss:25-26, 53-58, 60-62`). Menu closes through `MENU_TRANSITION_DURATION = 200` ms constant (`src/config.ts:325`).

### Order of entries (top to bottom)

Android (`ChatActivity.java`, order in which `options.add` runs; every entry is added only when its own condition holds):

- **Ordinary full message (type >= 2, your own or another's)**: Send now (scheduled only) · Call again / rate call (call messages) · **Reply** · **Copy** (text) · View replies / View thread · Copy link (channels) · View in topic · *[type-specific block: Save to downloads / Save to gallery / Share / Add to GIFs / Apply theme-or-language / Add to stickers / favourites / Add contact / Copy phone / Call / poll actions: stats, unvote, stop]* · **Forward** · **Pin / Unpin** · Stop live location · Translate · **Edit** · Edit price/offer · Edit schedule time · Fact-check · **Report** · **Delete** (always last) (`47291-47840`, forward at `47679`, pin `47684-47688`, delete `47738`/`47828`).
- Type 1 (a restricted/pending context): Reply · View replies · View in topic · Unpin/Pin · Translate · Edit · Report · Reply/Copy · Gift · Delete (`47308-47381`).
- Failed to send (type 0): Retry · Delete (`47300-47306`). Still sending (type -1): Copy · Cancel sending (`47291-47298`).
- Header above the list (before the reaction rows): optional "seen by" / reacted-by header (swipe-back sub-menu), then a gap, then the items; a footer bar for "contains emoji pack" style rows (`32715-33041`).
- The reaction bar is above all of it; "Report"/"Delete" red (`Theme.key_text_RedRegular` on the delete row, `ChatActivity.java:33478-33490`).

Web K (`src/components/chat/contextMenu.ts`; line = where the entry is declared): Send now / Edit schedule (1112-1127) · Quote (1142) · **Reply** (1166) · View replies (1177-1194) · Add/remove favourites for stickers/GIF (1210-1215) · Edit (1220) · Edit media (1228) · Add checklist tasks (1235) · Fact-check (1245) · **Copy** variants (1250-1295) · Search selected (1285) · Copy link/username/hashtag (1320-1336) · Translate (1345) · Send money (1380) · Copy message link (1395) · **Pin / Unpin** (1405-1419) · Download (1428) · attached stickers (1447) · copy filename (1452) · profile music (1457-1462) · poll: unvote / stop / stats (1467-1495) · **Forward** (1500) · Selection forward/download (1509-1518) · **Report** (1533) · Block user (1555) · **Select** (1563) · **Delete** (1599-1645). Order is the array order; not every row can be present at once.

Web A (`MessageContextMenu.tsx`): Gift / send grams (486-497) · Send now / Reschedule (501-503) · **Reply** (506) · View thread (511) · **Edit** (517) · Add task (519) · Fave/unfave sticker (524-527) · Translate / show original (530-533) · Language (571) · Copy variants (543-589) · **Pin / Unpin** (599-600) · Save GIF (601) · Retract vote / Stop poll (617-618) · Download (620) · **Forward** (625) · Repost to story (628) · **Select** (630) · **Report** (631) · **Delete** (633, last) — NOTE: in Web A, `Delete` is after `Report`, and the confirmation sits in its own modal (see `11-...`).

### Other behaviour

- The popup row `Delete` is skipped when it is only the "welcome revert" entry (`ChatActivity.java:33452-33454`).
- When forwarding is forbidden for the chat a 14 sp notice bubble (`11 dp` padding on all sides, the same 9-patch background, margin -8 top so it tucks under the menu) is added under the menu (`ChatActivity.java:33875-33882`).
- Item focus for accessibility is set 420 ms after show (`ChatActivity.java:34068-34075`).
- Web A hides the reaction bar glass during the fade by fading its children instead of the container (`MessageContextMenu.scss:31-34`, `_mixins.scss:417-424`) — pure rendering detail.

## Open questions / NOT FOUND

- Android drop shadow of the popup: only a 9-patch (`res/drawable-*/popup_fixed_alert4.9.png`) — pixel values NOT READ (binary); radius 12 and padding 8 are code values.
- Android: the dim Paint colour is the platform default (black) — inferred from `new Paint()` with no `setColor`, not an explicit constant.
- Web K: dim/lift of the pressed bubble on desktop — NOT FOUND in the menu files (a selected bubble uses selection styles, see `11-...`).
- Web A: `--shadow-glass-light`, `$glass-filter` values and the root font-size NOT READ; MenuSeparator thickness NOT READ.
- Haptics in Web K / Web A: NOT FOUND in the context-menu path.
- Android long-press time is the OS default; the 500 ms figure is an Android platform fact and is not in this repository.
