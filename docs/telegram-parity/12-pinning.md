# 12 - Pinning (chats, the pinned-messages bar, topics, menus, confirmations, service message)

Numbers read from the three open-source clients. A value that was not read is marked NOT FOUND. No code is copied; strings are quoted only as short facts about what the source says.

Path shorthands:

- `A:` = `/home/user/drklo/telegram/TMessagesProj/src/main/java/org/telegram/` (Android; dp = px at 1x)
- `AR:` = `/home/user/drklo/telegram/TMessagesProj/src/main/` (`res/`, `assets/`)
- `K:` = `/home/user/morethanwords/tweb/src/` (Web K; 1rem = 16px)
- `W:` = `/home/user/ajaxy/telegram-tt/src/` (Web A; 1rem = 16px)

Rule for Zaki: the source strings below contain the brand name of the origin app in some places. Those words must never be copied into a Zaki UI string; Zaki writes its own Arabic text.

## Sources

| Client | File | Contents |
|---|---|---|
| Android | `A:ui/DialogsActivity.java` (707-717, 8700-8800) | action ids, pin / unpin logic, per-type limit checks, undo toast |
| Android | `A:messenger/AppGlobalConfig.java:256-275`, `A:messenger/MessagesController.java:1645` | limit fallbacks |
| Android | `A:ui/Cells/DialogCell.java` (4108-4113, 4153-4157, 4230-4265) | pinned row look |
| Android | `A:ui/ChatActivity.java` (12031-12262 pinned bar, 12338-12435 list and unpin-all, 29713-29830 bar state, 34864-34886 unpin, 35476-35560 pin dialog) | the pinned-messages bar and the dialogs |
| Android | `A:ui/Components/PinnedLineView.java` (63-220) | the segment indicator |
| Android | `A:ui/ActionBar/ThemeColors.java:562-566` | bar colours |
| Android | `AR:res/values/strings.xml` (261, 318, 472-487, 1389-1399, 1476-1478, 1678-1683, 4964-4965) | menu, dialog and service-message strings |
| Android | `A:ui/Components/TopicsTabsView.java` | pin / unpin / reorder topic menu |
| Web K | `K:components/chat/pinnedMessage.tsx` (41-250), `pinnedMessageBorder.ts` | the bar |
| Web K | `K:scss/partials/_chatPinned.scss` (1-420), `_chatTopbar.scss:49-54` | bar styling and height tokens |
| Web K | `K:components/popups/unpinMessage.ts` (17-100) | pin / unpin / unpin-all / hide popup |
| Web K | `K:components/dialogsPinnedReorder.ts`, `helpers/dom/sortable.ts:23` | drag reorder of pinned chats |
| Web K | `K:components/dialogsContextMenu.ts` | pin / unpin chat items |
| Web K | `K:lib/appManagers/appMessagesManager.ts` (9140-9178, 9404) | limit assertion |
| Web K | `K:config/limitDefaults.ts`, `K:lang.ts` (167, 571-574, 1648, 2134, 2350-2359, 2929-2931, 5059, 5086, 5274-5278, 5301-5302, 5430) | limits and strings |
| Web A | `W:components/middle/panes/HeaderPinnedMessage.tsx`, `HeaderPinnedMessage.module.scss` | the bar |
| Web A | `W:components/middle/PinnedMessageNavigation.tsx`, `.module.scss` | segment indicator |
| Web A | `W:components/common/PinMessageModal.tsx` | pin dialog |
| Web A | `W:components/middle/message/ContextMenuContainer.tsx:613-614` | unpin from the message menu |
| Web A | `W:components/middle/MiddleColumn.tsx` (255, 491, 825) | unpin-all |
| Web A | `W:config.ts:474` | `MAX_ACTIVE_PINNED_CHATS = 5` |
| Web A | `W:components/left/main/ChatBadge.module.scss` | pinned chat icon |

## Numbers

### Pinning chats: limits (all server-driven; these are the client fallbacks)

| Property | Android | Web K | Web A | Source refs |
|---|---|---|---|---|
| Pinned chats in the main list | 5 default (`dialogs_pinned_limit` fallback), premium fallback also 5 in the client file | 5 default / 10 premium | 5 (`MAX_ACTIVE_PINNED_CHATS`) | A `AppGlobalConfig.java:256-275`; K `limitDefaults.ts`; W `config.ts:474` |
| Pinned chats inside a folder | 100 (`MessagesController.java:1645`) | 100 / 200 (premium) | NOT FOUND | A; K |
| Pinned folder tabs (`dialogFiltersPinned...`) | 5 / 10 premium | NOT FOUND | NOT FOUND | A `AppGlobalConfig.java` |
| Number of folders | 10 / 20 premium (`dialogFiltersLimitDefault`) | 10 / 30 premium | NOT FOUND | A; K |
| Chats per folder | 100 / 200 (`dialogFiltersChatsLimitDefault`) | 100 / 200 | NOT FOUND | A; K |
| Pinned topics per group | 3 (`topicsPinnedLimit`) | 5 (`topics_pinned_limit`) | limit string `LimitReachedPinnedTopics` exists, number NOT FOUND | A; K; W `types/language.d.ts:6134` |
| Pinned saved dialogs | NOT FOUND | 5 / 100 premium | `LimitReachedPinSavedDialogs` string, number NOT FOUND | K; W |
| Secret chats counted separately | yes (counts checked separately for secret chats) | NOT FOUND | NOT FOUND | A `DialogsActivity.java:8700-8800` |
| Limit-reached text | NOT FOUND (not read) | "You can't pin more than N chats to the top. Unpin some ... " with a premium variant (`LimitReachedPinDialogs`, `...Premium`, `...Locked`) | same three keys exist | K `lang.ts:2929-2931`; W `language.d.ts:3834-3869` |
| Server error when over limit | NOT FOUND | `PINNED_DIALOGS_TOO_MUCH` (chats), `PINNED_TOO_MUCH` (messages) | NOT FOUND | K `appMessagesManager.ts:9140-9178,9404` |

### Pinning chats: row look and reorder

| Property | Android | Web K | Web A | Source refs |
|---|---|---|---|---|
| Pin icon | `msg_pin_mini` 14x14dp inside a 17dp-tall pill (radius 8.5dp) behind the time; `list_pin` 23x23 asset exists; pin icon colour `chats_pinnedIcon` day #919294, night #646464 | in a time pill: padding 1px 6px, radius 8px, bg `--light-secondary-text-color`, line-height .875rem, icon .875rem at opacity .5 | icon only, 1rem, `--color-list-icon`, transparent background, in the badge slot | A `DialogCell.java:~4230-4265`; K `_chatlist.scss:~690-720`; W `ChatBadge.module.scss` |
| Pinned row tint | none (the pinned drawRect is commented out in this snapshot; colour `chats_pinnedOverlay` 0x08000000, night 0x0BFFFFFF, exists but is unused) | none | none | A `DialogCell.java:4108-4113,4153-4157` |
| Pinned icon colour | day #919294 / night #646464 | `--chatlist-pinned-color` day #a2abb2, night `--secondary-color` | `--color-list-icon` | A; K `base.scss:268` |
| Reorder trigger | long-press to enter selection (action) mode; pinned rows then draggable (UP / DOWN) | selection mode; on touch the same long-press drags | NOT FOUND (not opened) | A `DialogsActivity.java` (`onMove` -> `dialogsAdapter.moveDialogs`); K `dialogsPinnedReorder.ts` |
| Reorder handle | `list_reorder` icon 23x23, at `pinLeft = W - iconW - dp(14)`, replaces time and badges, fades via `reorderIconProgress` | grip `row-sortable-icon` in place of time and badges | NOT FOUND | A `DialogCell.java`; K `_chatlist.scss:226-250` |
| Drag slack / threshold | NOT FOUND | `DRAG_SLACK = 8px`; `PRESSABLE_DRAG_THRESHOLD` 0 on touch, 8 otherwise | NOT FOUND | K `sortable.ts:23` |
| Drag scope | pinned block only | pinned block only, new order saved with `reorderPinnedDialogs` | NOT FOUND | A; K |
| Drag animation timings | NOT FOUND | NOT FOUND (Sortable helper, not read for durations) | NOT FOUND | |

### Pinned-messages bar (above the message list)

| Property | Android | Web K | Web A | Source refs |
|---|---|---|---|---|
| Bar height | 48dp | 48px (`--pinned-container-height: 3rem`; plate `height: 48`; wrapper 2.75rem) | 3rem (48px) | A `ChatActivity.java:12103`; K `_chatTopbar.scss:49-54`, `pinnedMessage.tsx:239`, `_chatPinned.scss:365`; W `HeaderPinnedMessage.module.scss:12` |
| Background | `chat_topPanelBackground` #ffffff | surface colour (`--surface-color`) | pane surface | A `ThemeColors.java:562`; K `_chatPinned.scss:264` |
| Accent line / indicator | 3dp wide, 48dp tall, left margin 13dp (`PinnedLineView`) | `.pinned-message-border` .1875rem (3px) wide, 2.5rem (40px) tall, radius 3px, primary colour | .125rem (2px) wide, 2.25rem (36px) tall, margin .125rem 0, radius .0625rem, `--color-primary` | A `ChatActivity.java:12135`; K `_chatPinned.scss:5-20`; W `PinnedMessageNavigation.module.scss:1-17` |
| Indicator colour | `chat_topPanelLine` #3fa8ef | `--primary-color` | `--color-primary` | A `ThemeColors.java:564`; K; W |
| Segments (cycling indicator) | up to 3 visible segments: segment height = (barHeight - 2 x 8dp padding) / min(total, 3); gap 0.7dp each side (`dpf2(0.7)`); fully rounded; inactive alpha ~76/255 (112 initial paint), active full colour; 6dp fade at top and bottom when more than 3 | one 3px mark that translates inside a track; `.pinned-message-border-mark` height from segment count; mask 6px (.375rem) gradient top / bottom (`--mask-height`); inactive track opacity .4; transform transition .25s ease-in-out | mark with `--translate-y` and `--height`, track background `--color-primary-opacity-hover`, transform 0.25s ease-in-out | A `PinnedLineView.java:146-215`; K `_chatPinned.scss:21-100`; W `PinnedMessageNavigation.module.scss:19-40` |
| Text block left | 23dp (title and message), thumbnail 32x32 at left 22, top 8 | `.pinned-message-content` margin-inline-start .5rem, padding 3px 0 | padding-left .75rem, text block margin-inline-start .375rem, max-width 15rem | A `ChatActivity.java:12143-12207`; K `_chatPinned.scss:196-199`; W `HeaderPinnedMessage.module.scss:72-100` |
| Title line | 14sp bold, colour `chat_topPanelTitle` (TELEGRAM_COLOR_TEXT), height 18dp, top 7dp (7.3 for name view) | 14px (`--font-size-14`) bold (`.peer-title`), primary colour title | .875rem medium, height 1rem, line-height 1rem, `--color-primary`; margin-bottom .125rem | A `ChatActivity.java:12143-12150`; K `_chatPinned.scss:108-170`; W `HeaderPinnedMessage.module.scss:123-134` |
| Message line | 14sp, colour `chat_topPanelMessage` #767e7c, height 18dp, top 25.3dp | 14px, secondary-text colour, row height 1.25rem (`--pm-row-height`) | .875rem, line-height 1.125rem, height 1.125rem | A `ChatActivity.java:12165-12167`; K `_chatPinned.scss:169-170,355-356`; W `HeaderPinnedMessage.module.scss:143-147` |
| Right reserve for buttons | `44 + possibleLeftMargin` dp | wrapper padding-inline-end `--action-button-width` (8rem) when a custom action button exists | text max-width minus 2.625rem when a button shows | A `ChatActivity.java:12150`; K `_chatPinned.scss:373`; W `HeaderPinnedMessage.module.scss:104-105` |
| Thumbnail | 32x32dp (`pinnedMessageImageView`) | 2.5rem (40px) square media, radius .25rem (.125rem inside reply-like blocks), margin-inline-start -.25rem | width `.pinnedThumb` (size not read), round variant for round video | A `ChatActivity.java:12207`; K `_chatPinned.scss:101-103,196-212`; W `HeaderPinnedMessage.tsx:305` |
| Close / unpin button | 36x48dp, right 2dp, icon `miniplayer_close` tinted `chat_topPanelClose` #818786, ripple radius 14dp; shown when only 1 pinned | `ButtonIcon('close pinned-message-unpin')` | NOT FOUND (button present; size 2.25rem width found at `HeaderPinnedMessage.module.scss:179`) | A `ChatActivity.java:12226-12244`; K `pinnedMessage.tsx:216`; W |
| Multi-pin list button | 36x48dp, right 7dp, icon `msg_pinnedlist`; visible when more than 1 pinned; scales/fades between 0.4 and 1 | `PinnedMessages` entry in the bar menu | NOT FOUND | A `ChatActivity.java:12214-12227,29713-29760`; K `pinnedMessage.tsx:191-231` |
| Loading spinner | `RadialProgressView` 16dp, stroke 2 | NOT FOUND | shown after `SHOW_LOADER_DELAY = 450` ms | A `ChatActivity.java:12236-12241`; W `HeaderPinnedMessage.tsx:64` |
| Action button (bot / "view" style) | `PinnedMessageButton` 28dp tall, right 14dp, top 10dp | custom action button: height 2.5rem, pill radius, padding 0 1rem, bold 1rem, max-width 10rem, bg primary, text #fff (hover `--dark-primary-color`) | pill 2rem tall, padding 0 .75rem, radius 1.5rem, max-width 10rem, medium | A `ChatActivity.java:12170`; K `_chatPinned.scss:316-335`; W `HeaderPinnedMessage.module.scss:162-168` |
| Show / hide transition | NOT FOUND (animator sets, not timed) | NOT FOUND (plate visibility) | opacity and transform .25s ease-in-out | W `HeaderPinnedMessage.module.scss:53` |
| Counter ("n of N") | `NumberTextView` 14sp bold, same left 23dp, top 7dp | text keys `PinnedMessagesCount` one/other ("Pinned Message" / "N Pinned Messages") | number = count - currentIndex (counts down from newest) | A `ChatActivity.java:12139-12143`; K `lang.ts:2134`; W `HeaderPinnedMessage.tsx:117-119` |
| Colours (full set) | background #ffffff, line #3fa8ef, title TELEGRAM_COLOR_TEXT, message #767e7c, close #818786 | primary / secondary-text / surface | primary / text-secondary | A `ThemeColors.java:562-566` |

### Pinning topics

| Property | Android | Web K | Web A | Source refs |
|---|---|---|---|---|
| Menu items | pin / unpin (`DialogPin` "Pin" / `DialogUnpin`), reorder (only when pinned), edit topic, mute, close / restart, delete | pin / unpin in the chat-list context menu (`ChatList.Context.Pin` / `Unpin`), close / open, hide | NOT FOUND (not opened) | A `TopicsTabsView.java`, `strings.xml:261`; K `dialogsContextMenu.ts`, `lang.ts:5301-5302` |
| Pinned look | `setPinForced(topic.pinned && !topic.hidden)`; tab pill alpha 0.06 / `chats_pinnedOverlay` radius 6 with pin icon | a pinned block at the top of the topic list | pin icon in badge slot | A `TopicsFragment.java`; K `groupForumTab.ts:64`; W |
| Limit | 3 fallback | 5 | NOT FOUND (string exists) | see limits table |
| Reorder | allowed for pinned topics only | same Sortable block | NOT FOUND | A; K |

### Menus and confirmations

| Item | Android | Web K | Web A | Source refs |
|---|---|---|---|---|
| Pin a chat | menu "Pin" (id 100 / 108), undo toast `UndoView.ACTION_PIN_DIALOGS` 1600 ms; "Pin to top" string exists | `ChatList.Context.Pin` | NOT FOUND | A `DialogsActivity.java:707-717,8700-8800`, `strings.xml:318`; K `lang.ts:5301` |
| Unpin a chat | menu "Unpin" | `ChatList.Context.Unpin` | NOT FOUND | same |
| Pin a message: title | "Pin message" | "Pin message" | `PinMessageAlertTitle` | `strings.xml:1393`; K `lang.ts:2351`; W `PinMessageModal.tsx:86` |
| Pin a message: body in a group | "Do you want to pin this message for all members in the group?" (`PinMessageAlert`); inside a topic `PinMessageInTopicAlert` | "Pin this message in the group?" | `PinMessageAlert` | `strings.xml:1396`; K `lang.ts:2350`; W `PinMessageModal.tsx:75` |
| Pin a message: body in a channel | "Do you want to pin this message in this channel?" | same key | `PinMessageAlertChannel` | `strings.xml:1397`; W `PinMessageModal.tsx:71` |
| Pin a message: body in a private chat | "Do you want to pin this message at the top of the chat?" | same key | `PinMessageAlertChat` | `strings.xml:1398`; W `PinMessageModal.tsx:78` |
| Pin an older message while a newer one is pinned | "Do you want to pin an older message while leaving a more recent one pinned?" (`PinOldMessageAlert`) | NOT FOUND | NOT FOUND | `strings.xml:1395`; `ChatActivity.java:35498-35511` |
| Checkbox in a group | "Notify all members" (`PinNotify`), default checked; unchecked = silent | `PinNotify`, default checked; unchecked = silent | same via "pin and notify all members" label | `strings.xml:1390`; K `unpinMessage.ts`; W `PinMessageModal.tsx:53,89-93` |
| Checkbox in a private chat | "Also pin for %1$s" (`PinAlsoFor`), default unchecked; unchecked = pin on my side only (`oneSide`) | `PinAlsoFor`, same behaviour (`oneSide = !checked`) | "Pin for me and {user}" (`ConversationPinMessagesFor`), default checked in the modal state | `strings.xml:1391`; K `unpinMessage.ts`; W `PinMessageModal.tsx:53-61,92` |
| Saved Messages | pin without the checkbox | pin without the checkbox | NOT FOUND | K `unpinMessage.ts` |
| Unpin one message | title "Unpin message", body "Do you want to unpin this message?", positive "Unpin", negative "Cancel"; unpin is applied at once with an undo bulletin (`createUnpinMessageBulletin`) and committed when the bulletin ends | title `UnpinMessageAlertTitle`, body "Would you like to unpin this message?" (`Chat.Confirm.Unpin`), button "Unpin" (danger) | unpin from the message menu with no dialog (`pinMessage({isUnpin: true})`) | `strings.xml:1394,1399`; `ChatActivity.java:12263-12272,34864-34886`; K `unpinMessage.ts:50-56`, `lang.ts:5059`; W `ContextMenuContainer.tsx:613-614` |
| "Unpin for me / for everyone" choice | NOT FOUND as a choice at unpin time; the scope is chosen at PIN time (the private-chat checkbox) | NOT FOUND at unpin time (unpin popup has no checkbox) | NOT FOUND at unpin time | `ChatActivity.java:35476-35560`; K `unpinMessage.ts` |
| Unpin all | bar button "UNPIN ALL MESSAGES" (`UnpinAllMessages`); bulletin with undo | "Unpin all messages" (`Popup.Unpin.AllTitle`), body "Do you want to unpin all N messages in this chat?" (singular variant exists) | `unpinAllMessages` action from the chat menu | `strings.xml:1678`; `ChatActivity.java:12395-12435`; K `lang.ts:571,5274-5277`; W `MiddleColumn.tsx:491` |
| Hide the bar (when the user may not unpin) | X hides the bar and stores the newest pinned id in preferences (`pin_<dialogId>`); text "HIDE PINNED MESSAGES"; bulletin "Pinned messages hidden" / "You will see the bar with pinned messages only if a new message is pinned." | "Hide pinned messages" / "Do you want to hide the pinned message bar? It wil stay hidden until a new message is pinned." / "Hide" | NOT FOUND | `ChatActivity.java:12256-12260`, `strings.xml:1680-1683`; K `lang.ts:572-574` |
| Who may pin | `ChatObject.canPinMessages(chat)` (and not a monoforum); private chat needs `userInfo.can_pin_message`; secret chats never | `canPinMessage(peerId)` | right `pinMessages` or admin right (`MiddleColumn.tsx:825-826`) | A `ChatActivity.java:12246-12255`; K `unpinMessage.ts:21`; W |
| Haptic on pin | `KEYBOARD_TAP` 550 ms after the pin bulletin | NOT FOUND | NOT FOUND | A `ChatActivity.java:35530-35545` |

### Pin service message (the line in the conversation)

| Case | Android string (`strings.xml`) | Web K key / string | Web A key / string |
|---|---|---|---|
| Pinned with text | `ActionPinnedText`: "un1 pinned "%1$s"" (line 472) | `Chat.Service.Group.UpdatedPinnedMessage`: "%@ pinned "%@"" (`lang.ts:5086`) | `ActionPinnedText`: "{from} pinned "{text}"" (`fallback.strings:2290`) |
| Pinned (no text) | `ActionPinnedNoText`: "un1 pinned a message" (473) | NOT FOUND | `ActionPinnedNotFound`: "{from} pinned a message" |
| By yourself | NOT FOUND (placeholder un1 resolves to "You") | NOT FOUND | `ActionPinnedTextYou`: "You pinned "{text}"", `ActionPinnedNotFoundYou` |
| Media variants | poll, quiz, photo, video, file, sticker, voice message, video message, contact, game, map, live location, GIF, audio file (lines 474-487) | NOT FOUND | `ActionPinnedMedia` / `ActionPinnedMediaYou`: "{from} pinned {media}" |
| Admin log | NOT FOUND | `AdminLog.UnpinnedMessage`: "%s unpinned a message:" (`lang.ts:6486`); topic unpinned `AdminLog.TopicUnpinned` | NOT FOUND |

Refs: A `AR:res/values/strings.xml:472-487`; K `lang.ts:41,5086,6486`; W `src/assets/localization/fallback.strings` lines 2290-2296.

## Behaviour

- Pinned bar, Android (`A:ui/ChatActivity.java:12106-12130`): tapping the bar scrolls the chat to the current pinned message and then makes the NEXT one (the older one, `currentPinned - 1`) the current one; at the last (oldest) it wraps back to the newest (`forceNextPinnedMessageId = pinnedMessageIds.get(0) + 1`, `forceScrollToFirst`). The segment indicator follows (selected segment moves with animation; the line view translates by half the text offset during the text slide) (`ChatActivity.java:12154-12163`, `PinnedLineView.java`).
- Pinned bar right-hand control on Android is a three-way state machine (`updatePinnedListButton`, `ChatActivity.java:29713-29760`): more than one pinned shows the list button; exactly one shows the close X; while loading shows the 16dp spinner; each toggles alpha 0 / 1 and scale 0.4 / 1 together. A custom action button hides all three.
- Tapping the list button opens the full pinned-messages list as its own screen (`openPinnedMessagesList(false)`, `ChatActivity.java:12338`); a long-press on the bar opens the same list as a preview (`openPinnedMessagesList(true)`, `ChatActivity.java:12047`).
- Pinned bar close X: a person who may pin sees the "Unpin message" confirmation, then the message is unpinned immediately with an undo bulletin; a person who may not pin just hides the bar until a newer message is pinned (`ChatActivity.java:12246-12272`).
- "Unpin all" on Android is optimistic: the UI clears first, an undo bulletin runs, and the server call (`unpinAllMessages`, or one `pinMessage(unpin)` per id inside a topic) runs when the bulletin expires without an undo (`ChatActivity.java:12395-12435`).
- Pin dialog logic on Android (`ChatActivity.java:35476-35560`): private chat shows the "Also pin for X" box (default unchecked) except in Saved Messages; a group or megagroup shows "Notify all members" (default checked) unless the message is older than the oldest pinned one, in which case the old-message wording is used and the notify box is skipped; a channel shows no box and is always silent for subscribers. After pinning a bulletin appears and a haptic fires 550 ms later.
- Web K bar (`K:components/chat/pinnedMessage.tsx`): the plate is `modifier: 'message'`, height 48, hidden initially, flagged `is-many` when more than one is pinned, `is-media` when the pin has a thumbnail, `has-custom-action-button` when an action button replaces the unpin X (the unpin button is then visually hidden but kept in layout). A menu on the bar offers "Pinned Messages" (list), "Unpin", and "Hide pinned messages". Pin state refreshes are debounced 100 ms (`setPinnedMessageDebounced`).
- Web A bar (`W:components/middle/panes/HeaderPinnedMessage.tsx`): clicking opens a thread view of type `pinned`; the indicator shows the count and the number is count minus the current index; the loader appears after 450 ms if the message is not yet loaded.
- Chat pinning: pinned chats stay on top in their own block; reordering is a mode, not a plain drag (selection mode on Android and Web K), and it can only move rows inside the pinned block (A `DialogsActivity.java`; K `dialogsPinnedReorder.ts`).
- Pin limits are checked per list (main, archive, each folder) and per kind of dialog; over the limit the server errors (`PINNED_DIALOGS_TOO_MUCH`) and the client shows the limit sheet with a premium upsell variant (K `appMessagesManager.ts:9140-9178`, `lang.ts:2929-2931`).
- Unpinning a single chat shows a short undo toast on Android (1600 ms) (`DialogsActivity.java`, `UndoView.ACTION_PIN_DIALOGS`).
- No "unpin for me / for everyone" choice exists in any of the three clients at unpin time. The one-sided option is chosen when pinning in a private chat ("Also pin for X" unchecked means only on my side). This matters for Zaki: do not build an unpin scope dialog on the assumption that the origin app has one.

## Open questions / NOT FOUND

- Pin animation of a chat row (the row moving up to the pinned block) on all three clients: NOT FOUND (no explicit duration read).
- Android drag-reorder visual (lift scale / shadow / durations): NOT FOUND.
- Web A chat pin menu and pinned-chat drag-reorder: NOT FOUND (not opened); only the 5-chat constant and the icon-only badge were read.
- Web A topic pin limit and topic menu: NOT FOUND.
- Web A bar thumbnail size and close-button size: NOT FOUND exact; only `width: 2.25rem` and `max-width: 15rem` found.
- Android exact format of the counter text ("Pinned Message #n" vs plain number): NOT FOUND; only the `NumberTextView` and the strings `PinnedMessage`, `PinnedMessagesCount` were read. The Web A rule (count minus index) is read.
- Web K "pinned messages list" screen layout, and Web A pinned-messages list view: NOT FOUND (not opened).
- Android night-theme values of `chat_topPanel*`: NOT FOUND in `night.attheme` (falls back to the default).
- Multi-pin panel on Android beyond what `openPinnedMessagesList` opens (it opens a `ChatActivity` in a pinned mode); the panel's own heights: NOT FOUND.
- Android limit-reached sheet text: NOT FOUND (not read).
