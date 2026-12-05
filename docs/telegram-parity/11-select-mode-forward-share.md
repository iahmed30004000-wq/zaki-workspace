# Select mode, forward, share, delete dialog, toasts

> Numbers only, from the three open-source clients read on 2026-12-05. Android = phone (dp = css px at 1x), Web K / Web A = desktop (px; `rem` = 16 px).
> `NOT FOUND` is an answer. Source paths are repo-relative inside each client's repository: Android `TMessagesProj/src/main/java/org/telegram/…`
> (written `ui/…` below), Web K `src/…`, Web A `src/…`.

## Sources

| Client | File | Contents |
|---|---|---|
| Android | `ui/ChatActivity.java` | selection counter (`selectedMessagesCountTextView`), action-mode buttons, the 100 limit and its feedback |
| Android | `ui/Cells/ChatMessageCell.java` | the round checkbox drawn beside a bubble (size, position, slide) |
| Android | `ui/Components/CheckBoxBase.java`, `ui/Cells/CheckBoxCell.java` | checkbox animation duration; the row used in the delete dialog |
| Android | `ui/Components/ShareAlert.java`, `ui/Cells/ShareDialogCell.java` | the share / forward sheet: grid, avatar, name, search, send button |
| Android | `ui/Components/MessagePreviewView.java` | the forward preview with "hide sender" / "hide caption" switches |
| Android | `ui/Components/AlertsCreator.java`, `ui/ActionBar/AlertDialog.java` | delete-messages dialog and the dialog frame |
| Android | `ui/Components/Bulletin.java`, `ui/Components/BulletinFactory.java`, `ui/Components/Easings.java` | toast ("bulletin") size, duration, enter/exit |
| Web K | `components/chat/selection.ts`, `scss/partials/_chatBubble.scss`, `scss/partials/_chat.scss`, `scss/partials/_checkbox.scss` | selection logic, the checkbox, the bottom selection plate |
| Web K | `components/popups/forward.tsx`, `scss/partials/popups/_forward.scss`, `scss/partials/_selector.scss`, `components/chat/input.ts` | the forward popup, its selector/search chips, forward options |
| Web K | `components/popups/deleteMessages.ts`, `scss/partials/_chat.scss` (`popup-delete-message`) | delete dialog and its "for everyone" checkbox |
| Web K | `components/toast.ts`, `scss/base.scss`, `components/chat/chatToast.tsx`, `scss/partials/_chatToast.scss`, `scss/partials/_tooltip.scss` | the two toast kinds |
| Web A | `components/middle/MessageSelectToolbar.tsx/.scss`, `components/middle/message/Message.scss` | the selection toolbar and the per-message select control |
| Web A | `components/main/ForwardRecipientPicker.*`, `components/common/RecipientPicker.*`, `components/common/pickers/*` | forward picker, chips, confirm button |
| Web A | `components/common/DeleteMessageModal.tsx/.module.scss`, `components/ui/Checkbox.scss` | delete dialog |
| Web A | `components/ui/Notification.tsx/.scss`, `styles/_variables.scss` | toast |

## Numbers

### Selection mode: entry, header, counter, limit

| Property | Android | Web K | Web A | Source refs |
|---|---|---|---|---|
| Entry (touch) | NOT FOUND as a single line (the selection is started from the long-press menu and from ChatActivity's row-select path; not traced further) | long-press (touch) starts selection directly; the finger-hold hook runs only while not yet selecting | NOT FOUND | Web K `components/chat/selection.ts:156-195` |
| Entry (desktop) | n/a | once selecting, a click toggles (the bubble is the click target) | once selecting, a click toggles; Shift-click selects a range (`withShift`) | Web A `components/middle/message/hocs/withSelectControl.tsx` (toggleMessageSelection with `withShift`) |
| Header while selecting | the action bar swaps to an action mode: count on the left, buttons on the right | the bottom input is replaced by a plate (delete icon, "N selected" centre button, forward icon) | a floating pill at the bottom replaces the composer (delete, count, forward) | Android `ui/ChatActivity.java:10967-10990`; Web K `scss/partials/_chat.scss:886-899`; Web A `components/middle/MessageSelectToolbar.scss:1-60` |
| Counter text | bold 18 sp, animated text (digits roll), right padding 8 dp, max width 300 dp | bold, primary text colour | secondary text colour, centred, ellipsised, padding-inline 1 rem | Android `ui/ChatActivity.java:10967-10975`; Web K `_chat.scss:888-892`; Web A `MessageSelectToolbar.scss:70-82` |
| Action-bar button width | 48 dp each (save, edit, favourite, copy, forward, share …) | icon buttons of the plate | icon buttons (`--composer-icon-button-padding`) | Android `ui/ChatActivity.java:10984-10996` |
| Selection limit | **100** messages (both lists summed) | none: the old limit check is commented out | NOT FOUND (no limit constant in `src/`) | Android `ui/ChatActivity.java:20362`; Web K `components/chat/selection.ts:674` |
| Feedback when the 101st is tapped | the counter shakes and the phone vibrates 200 ms; nothing is added | n/a | n/a | Android `ui/ChatActivity.java:20362-20367` |
| Drag-select across rows | yes: a touch-drag over rows applies "limitReached" per row | yes (`selection.ts` drag helper, first processed element decides select/deselect) | NOT FOUND | Android `ui/ChatActivity.java:1820-1835`; Web K `selection.ts:232` |
| Leaving | NOT FOUND (action-mode close not traced) | last deselect leaves (`toggleSelection` when the size reaches 0); selection plate fades | NOT FOUND | Web K `selection.ts:545-552` |

### The checkbox beside / on a bubble

| Property | Android | Web K | Web A | Source refs |
|---|---|---|---|---|
| Size | 21 dp (round, `CheckBoxBase(this, 21)`) | 1.5 rem = 24 px (`.checkbox-round --size`) | NOT FOUND (the control's size rule is not in the snapshot's stylesheets; only a 1.25 rem inner ring for document rows) | Android `ui/Cells/ChatMessageCell.java:20610, 18138`; Web K `scss/partials/_checkbox.scss:27-30`; Web A `Message.scss:591-596` |
| Position (text bubble) | left edge, x = 8 dp − 35 dp + slide, bottom = bubble bottom − 8 dp − 21 dp | start edge, `bottom: .1875rem` (middle of a one-line bubble) | message content shifts `translateX(2.5rem)` and the control sits in the freed gutter | Android `ChatMessageCell.java:18139`; Web K `_chatBubble.scss:531-539`; Web A `Message.scss:398-406` |
| Bubble slide-in distance | 35 dp (own bubbles do not slide; only incoming) | no slide of the bubble; the checkbox appears at the start edge | 2.5 rem (40 px) for incoming bubbles and their avatar | Android `ChatMessageCell.java:18293`; Web A `Message.scss:401-405` |
| Slide curve | in = `EASE_OUT` (0, 0, .58, 1); out = `EASE_IN` (.42, 0, 1, 1) | token transition (see below) | `--select-transition` = 200ms ease-out | Android `ChatMessageCell.java:18291`; Web A `styles/_variables.scss:402` |
| Check animation duration | 200 ms (`CheckBoxBase.animationDuration`) | `--transition-standard-in` 200–300 ms | 200 ms | Android `ui/Components/CheckBoxBase.java:278`; Web K `scss/base.scss:66-67,517` |
| Media (album item) checkbox | drawn on the photo, top-right inside, 21 dp | top-right inside the item: `top: .5rem`, inset-inline-end `.5rem`; the item shrinks while selected (`scale(.883333)`) | top-right: `top: .4375rem; right: .4375rem`; the image scales by `--select-message-scale` | Android `ChatMessageCell.java:20620`; Web K `_chatBubble.scss:1227-1231, 1268-1272`; Web A `Message.scss:500-518` |
| Colour of the tick disc | theme key (checkbox colour) | `#61c642` in one declaration block and the accent (`--primary-color`) in a later one (which themes each belongs to was not traced); border `#fff`; soft shadow `0 0 3px rgba(0,0,0,.4)` | `--color-active` | Web K `scss/base.scss:369-370, 391`; `_chatBubble.scss:541-543`; Web A `Message.scss:421-453` |
| Selected-row highlight | row tint across the full width | `is-selected` same highlight as the context-menu target | `--message-selected` | Web K `_chatBubble.scss:392, 465-466`; Web A `Message.scss:14-15` |
| Content is inert while selecting | taps toggle, links and media do not open | media, links, audio, documents, polls get `pointer-events: none` | media viewer blocked on Android web | Web K `_chatBubble.scss:544-560`; Web A `Message.scss:157-170` |

### Forward / share sheet

| Property | Android | Web K | Web A | Source refs |
|---|---|---|---|---|
| Container | bottom sheet; content height = 103 dp (header row) + 48 dp + max(2, ceil(n/4)) rows x 103 dp; if it does not fit, the list starts at 40 % of the available height (padding = avail − avail/5·3) | centred popup, width 420 px, height 80 % | modal (picker modal), `90vh` fixed height variant; island radius 2.5 rem | Android `ui/Components/ShareAlert.java:688-698`; Web K `_forward.scss:5-8`; Web A `components/common/pickers/PickerModal.module.scss:6-8, 14-26` |
| Grid | 4 columns, cell 103 dp tall | list rows with checkbox (Web K selector list) | list rows with checkbox | Android `ShareAlert.java:1184`, `ShareDialogCell.java:205`; Web K `scss/partials/_selector.scss` |
| Avatar in a cell | 56 dp circle (radius 28), top margin 7 dp, tick overlay checkbox 24 dp frame (21 dp ring) at top, x offset 19, y offset 42 | selected people become chips: height `--selector-user-size` = 1.875 rem (30 px; 32 px in the left-sidebar variant), radius 1.5 rem, max width 11.25 rem | chips: pill row 3 rem tall (padding .5 rem .625 rem), a chip appears with scale .8 | Android `ShareDialogCell.java:131-135, 162-172`; Web K `_selector.scss:98-118`, `scss/base.scss:221`, `_leftSidebar.scss:401`; Web A `PickerSearchField.module.scss:1-45` |
| Avatar shrink when ticked | avatar scales to 0.857 | n/a | n/a | Android `ShareDialogCell.java:166-168` |
| Name under avatar | 12 sp, 2 lines, centred, side margins 6 dp, top margin 66 dp | in-row (name beside avatar) | in-row | Android `ShareDialogCell.java:147-154` |
| Search field | 36 dp tall, radius 18, margin 14 dp each side, inside a 58 dp header (111 dp with the dark link row) | text input row on top of the popup; chips wrap inside it up to 132 px, then scroll | search row = a 3 rem island with an icon (1.5 rem, .75 opacity) | Android `ShareAlert.java:262-270, 1351`; Web K `_selector.scss:37-45`; Web A `PickerSearchField.module.scss:35-58` |
| Search row growth | n/a | row height transition .15 s ease when chips wrap | chip appear/disappear keyframes (scale .8, fade) | Web K `_selector.scss:29-31`; Web A `PickerSearchField.module.scss:1-27` |
| Comment ("add a message") field | multi-line field above the bottom bar, grows with lines, offset animation 200 ms `DEFAULT` (.25, .1, .25, 1) | a message input at the bottom of the popup, same input component as the chat (carries a top shadow `0 -1px 4px 1px`) | composer-like layer fades in 0.2 s ease | Android `ShareAlert.java:1596-1622`; Web K `_forward.scss:93-95`; Web A `ForwardRecipientPicker.module.scss:10-21` |
| Send button | round "write" button, circle 52 dp with 38 dp inner, container 110 x 50 dp at bottom-right; starts scaled .2 and grows in; shows the number of picked chats as a badge | full-width primary button in the footer; footer slides up (`translateY(100%)` to 0) when a chat is picked | full-width confirm button, height 3 rem, radius `--border-radius-island` 1.5 rem; a badge slot grows beside it (`--slide-transition`) | Android `ShareAlert.java:1722-1760`; Web K `_forward.scss:12-24`; Web A `PickerModal.module.scss:28-44` |
| Send button animation | show/hide 180 ms (`setDuration(180)`) | footer `--transition-standard-in` (300 ms standard curve), only at animation level 2 | NOT FOUND (`--slide-transition` value not read) | Android `ShareAlert.java:2830`; Web K `_forward.scss:19-22` |
| Footer button height | bottom bar 44 + 7 + 7 = 58 dp | `$button-height` (primary), plus a second row when an option sits above | 3 rem | Android `ShareAlert.java:1415`; Web K `_forward.scss:42-46, 123-126` |
| "Copy link" / second action | a row in the bottom bar | a "copy link" button shown while nobody is picked | NOT FOUND | Android `ShareAlert.java:1351-1415`; Web K `forward.tsx:103-107` |
| Top people / recents | first rows of the grid | collapsible section (max-height + padding + opacity .3 s ease) | "recent contacts" block, margin-block 1 rem | Web K `_forward.scss:60-72`; Web A `RecipientPicker.module.scss:1-9` |

### Forward options (hide sender, hide caption)

| Property | Android | Web K | Web A | Source refs |
|---|---|---|---|---|
| Where | the preview screen shown before sending: a floating menu under the preview | a menu on the forward bar above the composer | NOT FOUND for the picker; the composer's forward bar carries the same switches | Android `ui/Components/MessagePreviewView.java:1008-1100`; Web K `components/chat/input.ts:475-480, 987-1005` |
| Choices | "show / hide sender name(s)" (plural text when several people) and "show / hide caption"; hiding caption forces hiding the sender, showing the sender un-hides the caption | two radio groups: author (show / hide) and caption (show / hide) | NOT FOUND | Android `MessagePreviewView.java:1020-1100`; Web K `input.ts:987-1005` |
| Menu box | radius 12 dp, padding 8 dp | the shared `.btn-menu` look | n/a | Android `MessagePreviewView.java:831-833` |
| Preview column | margin 8 dp top/bottom, width = screen − 16 dp, sheet max height 80 % of the screen | n/a | n/a | Android `MessagePreviewView.java:1389-1412, 1497` |
| Hiding sender is blocked | when any message disallows it, the switch shows a bulletin instead of toggling | `canToggleHideAuthor()` check | NOT FOUND | Android `MessagePreviewView.java:1008-1017, 1065-1070`; Web K `input.ts:1043` |
| Sent flag | `hideForwardSendersName`, `hideCaption` | `dropAuthor`, `dropCaptions` in the forward call | NOT FOUND | Web K `input.ts:5481, 5969` |

### Delete confirmation

| Property | Android | Web K | Web A | Source refs |
|---|---|---|---|---|
| Frame | alert dialog, max width 356 dp, dim 0.5, title 20 sp, message 16 sp, button text 16 sp bold, button height 40 dp, button padding 12 dp | popup (`popup-delete-message`), header margin-bottom 1 rem | modal, max width 22.5 rem, max height 90 vh | Android `ui/ActionBar/AlertDialog.java:268, 562, 704, 926, 985, 1201, 1261-1267`; Web K `_chat.scss:1740-1745`; Web A `DeleteMessageModal.module.scss:1-9` |
| "Also delete for X" row | a checkbox row 48 dp tall, padding 8 dp start / 16 dp end (mirrored in RTL), square checkbox 18 dp (round variant 21 dp), unchecked by default | checkbox list inside the popup; checked state means "revoke" | a checkbox row, min height 3 rem, padding-inline-start 3.25 rem; hover tint | Android `ui/Components/AlertsCreator.java:3189-3200, 2756-2760`, `ui/Cells/CheckBoxCell.java:199-209`; Web K `components/popups/deleteMessages.ts:66-80, 126-155`; Web A `components/ui/Checkbox.scss:6-20`, `DeleteMessageModal.tsx:556-560` |
| Label | a string with the other person's first name (private chat); a different string for groups; "delete for all" for channels | same family of strings | same, with a fallback "for everyone" when the name is unknown | Android `AlertsCreator.java:2756, 3192-3194`; Web A `DeleteMessageModal.tsx:559-560` |
| When shown | one-to-one chat with another user; or own messages inside the revoke window; hidden for saved messages and scheduled | only if every selected message can be revoked, or some of them (then split into two calls) | `canDeleteForAll` | Android `AlertsCreator.java:3188`; Web K `deleteMessages.ts:75-80, 110-155`; Web A `DeleteMessageModal.tsx:65, 556` |
| Checkbox text hint | none | none | an explanatory paragraph under the title when delete-for-everyone is possible | Web A `DeleteMessageModal.tsx:542-552` |
| Button | the positive button text changes with the checkbox in the channel/group case | primary danger button | NOT FOUND | Android `AlertsCreator.java:2766-2785` |

### Copy / toast feedback

| Property | Android (bulletin) | Web K toast | Web K chat toast | Web A notification | Source refs |
|---|---|---|---|---|---|
| Text | "copied" with a 36 x 36 copy animation | plain text, white | plain text, white | text, optional icon, optional action button | Android `BulletinFactory.java:1073-1081` |
| Box | min height 48 dp, padding 16 dp / 8 dp, radius 16 dp, full width on a phone (wrap-content pill style exists) | padding .5 rem 1 rem, radius 16 px, max width min(30 rem, 100vw − 2 rem), font 1 rem | padding .5625 rem 1 rem, font 15 px, line 20 px, radius 15 px, width max-content up to min(100% − 1 rem, 400 px) | padding .9375 rem, radius 1.5 rem, font .9375 rem, line 1.25, icon 1.75 rem, width 22 rem | Android `Bulletin.java:817-821, 851`; Web K `base.scss:832-840`; `_tooltip.scss:3-9, 36-43`; `_chatToast.scss:6-17`; Web A `Notification.scss:5-12, 28-60` |
| Background | theme key `undo_background` | `rgba(0,0,0,.66)` + blur 25 px | `rgba(29,29,29,.74)` + blur 25 px, shadow `0 2px 16px rgba(0,0,0,.23)` | `#202020` glass fill, white text | Web K `base.scss:834`; `_tooltip.scss:35-47`; Web A `styles/_variables.scss:116` |
| Position | bottom of the screen, above the input / bottom bar | fixed overlay centred on screen (`.toasts-container`: flex centre) | absolute, top = `--chat-padding-top` (under the topbar and pinned bar), horizontally centred | top margin 4.25 rem, centred, stacked ones 0.25 rem apart | Android `Bulletin.java:937-941`; Web K `base.scss:819-830`, `_chatToast.scss:6-13`; Web A `Notification.scss:5-14` |
| Duration | `DURATION_SHORT` 1500 ms, `DURATION_LONG` 2750, `DURATION_PROLONG` 5000; copy uses SHORT | default 3000 ms | caller passes `duration`; none = stays until closed | 3000 ms default, a round timer shows the remainder | Android `Bulletin.java:93-95`; Web K `components/toast.ts:37`, `chatToast.tsx:82`; Web A `Notification.tsx:42` |
| Enter | slides up from its own height, 255 ms, easeOutQuad (.25, .46, .45, .94) | fade in with `--transition-standard-in` | `--slide`: slides down from behind the topbar (translate −100 % − 10 px to 0); `--fade`: rises 1 rem while fading | 150 ms | Android `Bulletin.java:1134-1144`, `Easings.java:12-13`; Web K `_chatToast.scss:35-60`; Web A `Notification.tsx:43` |
| Exit | 175 ms, easeInQuad (.55, .085, .68, .53) | 200 ms fade, node removed after 200 ms | reverse of enter | 150 ms + a short end delay | Android `Bulletin.java:1169-1172`; Web K `components/toast.ts:25-33`; Web A `Notification.tsx:107` |
| Swipe to dismiss | horizontal swipe, 200 ms | none | none | NOT FOUND | Android `Bulletin.java:668-675` |
| Pressed feedback | the bubble scales by .02 while pressed | none | none | none | Android `Bulletin.java:824` |
| One at a time | a new one replaces the visible one | yes (`x.close()` first) | yes (new hides previous) | stacked | Web K `toast.ts:38`, `chatToast.tsx:30` |

## Behaviour

- Android selection: tapping a row while any row is selected toggles it; the counter is the only place the limit is announced, as a shake plus a 200 ms vibration (Android `ui/ChatActivity.java:20362-20367`). A drag across rows keeps adding until 100 (`ui/ChatActivity.java:1828`).
- Android forward and share are the same sheet (`ShareAlert`); the forward action of the action mode opens the chat picker, and the chosen chat then shows the preview with the "hide sender / hide caption" switches (`MessagePreviewView.java:1008-1100`).
- The checkbox slides the incoming bubble 35 dp to the right on Android; an own (outgoing) bubble does not move, only the checkbox fades in at the left edge (`ChatMessageCell.java:18293-18297`).
- Web K: while selecting, the chat input plate is replaced by the selection plate through an opacity swap only (`$input-half-transition-time`), the "N selected" label is bold (`_chat.scss:541-556, 886-892`). A touch long-press starts selection immediately, a pen or mouse press works too (`selection.ts:156-195`).
- Web K deleting your own messages in a private chat: the checkbox means revoke; if only some of the selected can be revoked the messages are split into two delete calls (`deleteMessages.ts:75-80`).
- Web A's select toolbar slides and fades with `--select-transition` (200 ms ease-out), and turns off its transition when page transitions are disabled (`MessageSelectToolbar.scss:48-58`).
- Toasts are never stacked on Android and Web K: showing a new one removes the old (`Bulletin.java` visible bulletin handling, `toast.ts:38`); Web A stacks.
- The delete checkbox is unchecked by default on every client; the destructive button is a text/danger button, not a filled one.
- Album tiles: on Web A each tile has its own control (`withSelectControl.tsx`); on Web K each tile carries its own checkbox (`_chatBubble.scss:1227-1231`); Android draws one media checkbox per grouped item (`ChatMessageCell.java:12985, 13117`).

## Open questions / NOT FOUND

- Web A: the pixel size of `.message-select-control` (no rule found in `src/**/*.scss` or `src/styles`); the selection limit; the forward options (hide sender / caption) in the picker; `--slide-transition` value; the toast action-button text colour of its dark variant beyond `--color-toast-action`.
- Android: the toast's side and bottom margins (the bulletin layout is `MATCH_PARENT` width, and the container's insets are set by each fragment); the exact shadow of the share sheet's top handle; the delete dialog's corner radius (a 9-patch).
- Web K: the base size of the toast's close timing on touch (only the 3000 ms default found); the exact selected-bubble tint (colour comes from the theme variable, not read here).
- Platform facts not in the repos: the Android vibration for the limit uses the system vibrator (200 ms), no haptic constant; a 24 px (Web K) vs 21 dp (Android) checkbox is a platform scale difference, not a design choice.
- Stars / paid-message price chip on the share cell (Android `ShareDialogCell.java:386-404`) and the premium lock overlay are `n/a for Zaki`.
