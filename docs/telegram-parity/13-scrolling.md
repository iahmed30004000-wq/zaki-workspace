# Scrolling: jump-to-bottom, sticky date, scrollbars, jumping to a message, loading

> Numbers only, from the three open-source clients read on 2026-12-05. Android = phone (dp = css px at 1x), Web K / Web A = desktop (px; `rem` = 16 px).
> `NOT FOUND` is an answer. Android paths are under `TMessagesProj/src/main/java/org/telegram/` (written `ui/…`); Web K and Web A paths under `src/`.

## Sources

| Client | File | Contents |
|---|---|---|
| Android | `ui/Components/chat/layouts/ChatActivitySideControlsButtonsLayout.java` | the stack of round side buttons (page down, mention, reactions, poll votes, search up/down): size, gap, animation |
| Android | `ui/Components/chat/buttons/ChatActivityBlurredRoundButton.java`, `…PageDownButton.java`, `ui/Components/CounterView.java` | circle size, counter badge size |
| Android | `ui/ChatActivity.java` | show/hide thresholds, floating date, load-more thresholds and page sizes, scroll to message, unread anchoring, highlight |
| Android | `ui/Components/RecyclerAnimationScrollHelper.java` | the animated jump: durations and curves |
| Android | `ui/Components/RecyclerListView.java` (`FastScroll`) | the draggable scroller used by long lists |
| Android | `ui/Cells/ChatMessageCell.java` | message highlight fade |
| Web K | `scss/partials/_chat.scss`, `scss/partials/_button.scss`, `scss/partials/_badge.scss`, `scss/base.scss` | go-down button geometry and transitions |
| Web K | `components/chat/bubbles.ts`, `components/scrollable.ts`, `helpers/fastSmoothScroll.ts`, `helpers/scrollSaver.ts` | thresholds, page sizes, scroll animation, keeping position |
| Web K | `scss/partials/_chatBubble.scss`, `scss/partials/_scrollable.scss` | sticky date, highlight flash, scrollbar |
| Web A | `components/middle/ScrollDownButton.*`, `components/middle/FloatingActionButtons.*`, `components/middle/hooks/useScrollHooks.ts` | the jump button and when it shows |
| Web A | `components/middle/MessageList.tsx/.scss`, `util/animateScroll.ts`, `config.ts`, `global/actions/ui/messages.ts` | thresholds, slice sizes, scroll animation, sticky date, focus time |

## Numbers

### Jump-to-bottom button (and the stack above it)

| Property | Android | Web K | Web A | Source refs |
|---|---|---|---|---|
| Visible circle | 44 dp (`BUTTON_SIZE`), plus a 6 dp click margin all round, so the view is 56 dp square (+ 8 dp extra height for the counter overlap) | 54 px (46 px on handhelds, `respond-to(handhelds)`) | 3 rem = 48 px (2.875 rem = 46 px at max-width 600 px) | Android `ui/Components/chat/buttons/ChatActivityBlurredRoundButton.java:36-37, 129-130`, `ChatActivitySideControlsButtonsLayout.java:233-237, 262`; Web K `scss/partials/_button.scss:1233-1243`, `components/buttonCorner.ts:6`; Web A `components/ui/Button.scss:327-329`, `ScrollDownButton.module.scss:36-40` |
| Icon size | constructor parameters `size 56, iconSize 48` (attach button 50 / 32); the drawn disc is the 44 dp above | 1.5 rem = 24 px icon | 1.75 rem = 28 px icon | Android `ChatActivitySideControlsButtonsLayout.java:231-236`; Web K `_button.scss:62` (`.btn-corner font-size 1.5rem`); Web A `ScrollDownButton.module.scss:46-48` |
| Layout host | 57 dp wide x 300 dp column pinned bottom-right, lifted by the input bar height, bottom inset and 13 dp (`INPUT_BUBBLE_BOTTOM` 9 + 4) | absolute in the input container: `bottom = chat-input-height + .5rem`, `inset-inline-end: 0` | `right: max(1rem, safe-area)`, 0.5 rem at max-width 600 px; `bottom` = composer height + gap | Android `ui/ChatActivity.java:7319, 11562-11567`, `ui/Components/chat/ChatInputViewsContainer.java:31`; Web K `_chat.scss:1712-1717`; Web A `FloatingActionButtons.module.scss:1-19, 56-58` |
| Gap between stacked buttons | 10 dp, 20 dp while the lower one shows a counter | `.625rem` (10 px) per step, step = input height | 0.5 rem (1 rem at max-width 600 px) | Android `ChatActivitySideControlsButtonsLayout.java:187-190`; Web K `_chat.scss:1497, 1664-1668`; Web A `ScrollDownButton.module.scss:16-22` |
| Stack order (bottom to top) | attach, page down, mention, reactions, poll votes (search up/down use the same column) | go-down at the bottom; mention, then reaction, then poll-votes buttons move up by one step each when the one below is visible | scroll-down first; mentions / reactions above it | Android `ChatActivitySideControlsButtonsLayout.java:30-36`; Web K `_chat.scss:1636-1670`; Web A `ScrollDownButton.module.scss:16-22` |
| Background and shadow | blurred / glass disc (colour from theme provider); shadow NOT FOUND | `--surface-color` disc, shadow `0 1px 8px 1px rgb(0 0 0 / 12%)`, hover tint `--light-secondary-text-color` | glass fill, colour `--color-composer-button` | Android `ChatActivityBlurredRoundButton.java:129-130`; Web K `_chat.scss:1675-1710`, `scss/partials/_chatVariables.scss:5`; Web A `ScrollDownButton.module.scss:24-34` |
| Unread badge | counter view 28 dp tall overlay at the top of the view, text 13 sp, pill radius 11.5 dp (23 dp tall), min text width 12 dp, digits roll up/down by 13 dp | `.badge` 1.375 rem (22 px) tall, bold .875 rem, padding 0 .4375 rem; offset top -.25 rem, end -.25 rem (handhelds: top -.75 rem, end .1875 rem) | 1.5 rem tall pill, padding 0 .4375 rem, .875 rem medium, 1 px ring; offset top -.3125 rem, right -.3125 rem (mobile: top -.6875 rem) | Android `ui/Components/chat/buttons/ChatActivityBlurredRoundPageDownButton.java:50`, `ui/Components/CounterView.java:109, 135, 381`; Web K `_chat.scss:1733-1747`, `_badge.scss:3-15`; Web A `ScrollDownButton.module.scss:50-75` |
| Show animation | alpha 0 to 1, scale .7 to 1, rises from 80 dp below; 280 ms `DecelerateInterpolator` (platform default factor); each button's slot is the sum of the visible ones below it | go-down: a pure fade, opacity `--layer-transition` = .2 s cubic-bezier(.4, 0, .2, 1) (its transform is pinned to none); mention / reaction buttons: opacity and transform both `--layer-transition`; the stacked offset of a corner button follows `--transition-standard-in` (.3 s, same curve) at animation level 2 | transform .25 s cubic-bezier(.34, 1.56, .64, 1) from 4.5 rem below, opacity .2 s ease; reduced motion: opacity .15 s | Android `ChatActivitySideControlsButtonsLayout.java:181-185, 215-225`; Web K `_chat.scss:1488-1496, 1637-1643, 1722-1725`, `scss/base.scss:78-82`; Web A `FloatingActionButtons.module.scss:11, 21-29` |
| Hide animation | same factor reversed (visibility animator) | same fade; `visibility` flips after .2 s | transform back to 4.5 rem; in the `hide-scroll-down` state the button only drops to 3.5 rem and its unread badge fades out and stops taking clicks | Android `ChatActivitySideControlsButtonsLayout.java:215-225`; Web K `_chat.scss:1637-1643`; Web A `FloatingActionButtons.module.scss:31-41` |
| When it appears | after the person scrolls toward older messages by a cumulative **100 dp** while it is hidden; hidden again after scrolling back **100 dp** only if it was shown by scrolling; always hidden when the newest message is on screen and the forward end is loaded; shown at once after a jump to an old message | when the distance to the end is >= **300 px** or the bottom is not fully loaded (`SCROLLED_DOWN_THRESHOLD`); hidden during search | when the distance to the bottom is more than **50 px** (`FAB_THRESHOLD`) | Android `ui/ChatActivity.java:6933, 7053-7083, 18191-18208`; Web K `components/chat/bubbles.ts:444, 5541-5568, 6830-6834`; Web A `components/middle/hooks/useScrollHooks.ts:20, 92` |
| Tap | animated jump to the newest message (`scrollToLastMessage`, 16542-16590); a long-press hook exists on Web A (`useContextMenuHandlers`) | jumps to the first unread message when there is one, else the end | jumps to the end / first unread | Android `ui/ChatActivity.java:16542-16590, 18202`; Web K `components/chat/bubbles.ts:15673-15699`; Web A `ScrollDownButton.tsx:44-60` |

### Mention / reaction jump buttons

| Property | Android | Web K | Web A | Source refs |
|---|---|---|---|---|
| Size | same 44 dp disc (56 dp view) as the page-down button | same corner-button geometry (54 / 46 px) | same 3 rem button | Android `ChatActivitySideControlsButtonsLayout.java:231-237`; Web K `_chat.scss:1646-1670`; Web A `ScrollDownButton.tsx` |
| Count badge | the same counter view | `.badge` on the corner button | `unreadCount` pill, `formatIntegerCompact` | Android `ChatActivitySideControlsButtonsLayout.java:35-36`; Web A `ScrollDownButton.tsx:60` |
| Stacking offset | one step = 44 dp + 10 dp gap (20 dp with counter) per visible button below | one step = input height + .625 rem (second visible button: 2 steps) | 0.5 rem margin (1 rem mobile) between buttons | Android `ChatActivitySideControlsButtonsLayout.java:187-190`; Web K `_chat.scss:1497, 1660-1669` |

### Sticky date pill and the floating date

| Property | Android | Web K | Web A | Source refs |
|---|---|---|---|---|
| Mechanism | one floating pill view (the service-message pill cell) fixed at the top of the list; text follows the top visible message | each date group has a sticky pill (`position: sticky`) inside its group; a fake pill avoids a jump | the date separators are sticky (`.sticky-date`), the stuck one fades | Android `ui/ChatActivity.java:7204-7265`; Web K `scss/partials/_chatBubble.scss:693-697`; Web A `components/middle/MessageList.scss:386-398` |
| Top offset | 4 dp from the top of the list area (under the pinned bar when visible) | `top = --chat-padding-top + $bubble-overflow-big` | `margin-top: 1 rem`, `margin-bottom: 1 rem`; height `--sticky-date-height` ~ `1.25 x (text size − .0625 rem) + .375 rem` | Android `ui/ChatActivity.java:7265, 12643`; Web K `_chatBubble.scss:693-697`; Web A `MessageList.scss:35` |
| Pill padding | as the service pill (see file 06) | as the service pill (file 06) | `0.1875 rem 0.5 rem`, font `text size − .0625 rem`, medium weight | Web A `MessageList.scss:349-357, 386-391` |
| Appear | while scrolling: alpha to 1 in **150 ms** | the real pills are always in the list; the sticky one is shown while scrolling | `body.is-scrolling-messages` shows it | Android `ChatActivity.java:14353-14364`; Web K `_chatBubble.scss:712-717`; Web A `MessageList.scss:405-408` |
| Disappear | alpha to 0 in **150 ms** after an idle delay of 500 ms (1000 ms when it was shown without a scroll) | `is-scrolling` class removed **1350 ms** after the last scroll (+ the scroll's duration) | when scrolling stops | Android `ChatActivity.java:14381-14406`; Web K `components/chat/bubbles.ts:5555-5562` |
| Fade timing | 150 ms linear alpha | `opacity .3s ease` | `opacity .3s ease` | Android `ChatActivity.java:14362`; Web K `_chatBubble.scss:697-700`; Web A `MessageList.scss:400-401` |
| Tap | has a click listener (target not traced) | pointer cursor and clicks only when `can-click-date` is set (target not traced) | NOT FOUND | Android `ChatActivity.java:7266`; Web K `_chatBubble.scss:719-722` |

### Scrollbar and fast scroller

| Property | Android | Web K | Web A | Source refs |
|---|---|---|---|---|
| Chat list scrollbar | the system scrollbar, `SCROLLBARS_OUTSIDE_OVERLAY`, off when the blurred bars are on; width is a platform value | custom webkit scrollbar `.375 rem` (6 px) wide, thumb fades in on hover (`.2s ease-in-out`); no overlay on touch | the browser default plus `scrollbar-color` swaps while the layer slides | Android `ui/ChatActivity.java:6585, 6592`; Web K `scss/partials/_scrollable.scss:4-33`; Web A `components/middle/MessageList.scss:625-633` |
| Fast scroller (draggable thumb with a bubble) | **not used in the chat list** (no `setFastScrollEnabled` in `ChatActivity`); the shared list class has one for long lists: thumb 5 dp wide x 30 dp tall, radius 2 dp, 12 dp inset top and bottom, a 88 dp letter bubble (radius up to 44 dp) or a date bubble | NOT FOUND | NOT FOUND | Android `ui/Components/RecyclerListView.java:521-960` (thumb rect `:830-834`) |
| Date bubble while dragging | date-type scroller shows a pill left of the thumb, text fades with `floatingDateProgress` | n/a | n/a | Android `RecyclerListView.java:915-960` |

### Jumping to a message

| Property | Android | Web K | Web A | Source refs |
|---|---|---|---|---|
| Landing position | the message is vertically centred in the free area: `max(-2 dp, (list height − top padding − bottom insets − 53 dp − message height) / 2)` | `scrollToBubble(..., 'center')`; margin from the bars 4 px; the first screen of a deep link puts the message at the middle of what the bars leave | `animateScroll` with position `center` | Android `ui/ChatActivity.java:17785-17787`; Web K `components/chat/bubbles.ts:3086-3095, 6332-6339, 7203-7204`; Web A `util/animateScroll.ts:95-142` |
| Visible target | a plain smooth scroll by the remaining pixels | same animated scroll | same | Android `ChatActivity.java:18091-18097` |
| Target far away / not loaded | the page is loaded around it (20 messages, 30 on tablets) and an animated scroll plays over views already on screen | same | same | Android `ChatActivity.java:18159, 21887, 21939` |
| Animated jump duration | `(distance / list height + 1) x 200 ms`, clamped to **300–1300 ms**, curve `EASE_OUT_QUINT` cubic-bezier(.23, 1, .32, 1); when old and new content share views: 600 ms; in the chat-list (dialogs) variant with shared views 150 ms `EASE_OUT` | `250 + (distance / 1500) x (600 − 250)` ms, i.e. **250–600 ms**; below 500 px the curve is `1 − (1−t)^3.5`, above it `1 − (1−t)^5` | `300 + (distance / 800) x (600 − 300)` ms, i.e. **300–600 ms**; up to 300 px the curve is `1 − (1−t)^3.5`, above it `1 − (1−t)^6` | Android `ui/Components/RecyclerAnimationScrollHelper.java:320-347`; Web K `helpers/fastSmoothScroll.ts:12-15, 288-290, 436-442`; Web A `config.ts:266-269`, `util/animateScroll.ts:185-188, 288-294` |
| Instant jump | `scrollToPositionWithOffset` when nothing is animated (first open, scroll to unread) | NOT FOUND (the first screen is placed by `placeFirstScreen`, whether it animates was not traced) | NOT FOUND | Android `ChatActivity.java:22816-22818` |
| Highlight of the target | the row stays highlighted for **1000 ms** (2500 ms for a quote), then fades over **300 ms** (linear in elapsed time); any touch scroll removes it early | flash of `--message-highlighting-color` (accent at .3, or a green at .4 in the default theme): opacity 0 to 1 at 25 % then to 0, **2 s linear**, off at animation level 0 | the bubble takes `--color-background-selected` for **1500 ms** (`FOCUS_DURATION`); without highlight the focus lasts `SCROLL_MAX_DURATION + ANIMATION_END_DELAY` | Android `ChatActivity.java:17903-17918`, `ui/Cells/ChatMessageCell.java:11131-11158, 20590-20596`; Web K `_chatBubble.scss:6-18, 144-148, 2989`, `scss/base.scss:365`; Web A `global/actions/ui/messages.ts:77-78, 518`, `Message.scss:621-628` |

### Loading older / newer messages, page sizes

| Property | Android | Web K | Web A | Source refs |
|---|---|---|---|---|
| Trigger (older) | when the number of items above the visible ones is <= **25** while scrolling (5 when idle) | when the scroll position is within **300 px** of the top and the scroll direction is up (`onScrollOffset`) | when the viewport reaches the sensitive area of **750 px** (observer margin), debounced 1000 ms | Android `ui/ChatActivity.java:14558-14566`; Web K `components/scrollable.ts:398, 469-471`; Web A `components/middle/hooks/useScrollHooks.ts:51-55, 104`, `util/browser/windowEnvironment.ts:139` |
| Trigger (newer) | first visible item index <= **10** and the forward end is not reached | within **300 px** of the bottom, direction down | same observer, forward | Android `ChatActivity.java:14602`; Web K `scrollable.ts:473-475` |
| Page size | **50** messages per older/newer request; first open 20 (30 on tablets or threads); cache/refresh 30 | first page `min(40, window height / 40)`; later pages `max(35, that)`; channels 20 | `MESSAGE_LIST_SLICE` = **60** on a big screen, **40** otherwise; around-a-message uses half; viewport kept to 2 x slice | Android `ChatActivity.java:14592, 14609, 18159, 21887`; Web K `bubbles.ts:15427-15429`; Web A `config.ts:86-87`, `global/actions/api/messages.ts:2395-2409, 2532` |
| Memory trimming | NOT FOUND (RecyclerView recycling) | `sliceViewport` runs 3 s after scrolling stops (skipped on Safari) | the viewport is limited to 2 x slice | Web K `bubbles.ts:1913, 14935-14976`; Web A `config.ts:87` |
| Loading indicator | a loading row at the top of the list (`loadingUpRow`), shimmering skeleton before the first load | NOT FOUND | NOT FOUND | Android `ChatActivity.java:5656, 22816` |

### Keeping position when new messages arrive, first-unread anchor

| Property | Android | Web K | Web A | Source refs |
|---|---|---|---|---|
| Near the bottom | the list is anchored to the newest end (newest at index 0); a new message animates in via `ChatListItemAnimator` and stays in view when the first visible item is 0 | `scrolledDown` is true within 300 px of the end: the new bubble is revealed with an animated scroll to the end | within **50 px** (7 px while a send is pending): animated scroll to the new message with a bottom margin of .5 rem | Android `ChatActivity.java:17475, 23809`; Web K `bubbles.ts:444, 5541-5560, 6307`; Web A `MessageList.tsx:219-220, 862, 1148, 1170-1180, 229` |
| Scrolled up | the position stays; the page-down badge counts the new messages (`newUnreadMessageCount`) | the position stays (anchor via `ScrollSaver`: remembers elements' rects, then restores the offset after a render); the go-down button stays | the first visible element is the anchor: `scrollTop += newAnchorTop − oldAnchorTop` | Android `ChatActivity.java:17522-17529`; Web K `helpers/scrollSaver.ts:19-31`; Web A `MessageList.tsx:1290-1296` |
| Short chats | n/a | n/a | "few messages" scroll rises at most 4 rem | Web A `MessageList.tsx:230, 1172-1175` |
| First open with unread | the list scrolls so that the unread divider's message is at the top: offset −11 dp, plus 50 dp for a pinned bar (`scrollToMessagePosition == -10000`), `bottom = false`; +48 dp more in a thread | the first unread bubble is scrolled to `start`; it becomes the delimiter | the unread divider is placed **10 px** from the top (`UNREAD_DIVIDER_TOP`) | Android `ChatActivity.java:22796-22812`; Web K `bubbles.ts:15696-15699`; Web A `MessageList.tsx:222, 1296-1300` |
| First open without unread | opens at the newest message | `placeFirstScreen` `at: 'end'` | opens at the bottom | Web K `bubbles.ts:3090-3095` |
| Resizing while at the bottom (keyboard) | stays anchored by the list's own bottom padding / insets | resize handler keeps `isScrolledToEnd` | `BOTTOM_SNAP_THRESHOLD` 7 px keeps the snap | Web K `bubbles.ts:3618-3697`; Web A `MessageList.tsx:741-766` |

### Overscroll

| Property | Android | Web K | Web A | Source refs |
|---|---|---|---|---|
| Edge effect | the platform edge glow (`OVER_SCROLL_ALWAYS`), switched to `NEVER` while a pull-down gesture (channel / topic header pull) is moving and while a smooth scroll to a message runs; top glow offset follows the top bars (padding top − 4 dp) | `overscroll-behavior-y: contain` on scrollables (no bounce chaining) | NOT FOUND | Android `ChatActivity.java:6866-6870, 12683, 18097-18098`; Web K `scss/partials/_scrollable.scss:116-123` |
| Pull at the top of the chat | channel / topic pull-down reveals a "next channel" strip; `n/a for Zaki` | none | none | Android `ChatActivity.java:6836` |

## Behaviour

- Android hides the page-down button while the person is recording audio/video, while text is selected, inside a nested container, and while search results are on screen (the search up/down buttons take its place) (`ui/ChatActivity.java:18195, 18222-18229`).
- Android shows the page-down button at once (no scroll threshold) after a jump to an old message (`ChatActivity.java:18114-18116`); the threshold of 100 dp only governs the manual scroll case.
- Web K: the go-down button also stays visible while the bottom is not loaded, even when the person is at the last rendered message (`bubbles.ts:6830-6834`).
- Web A freezes the scroll tools for 350 ms after sending (the sending animation) so the button does not flicker (`useScrollHooks.ts:24, 182`).
- The animated jump is cancelled by the person's own input on every client: Web K follows the target element for up to 3 s unless a wheel / touch / pointer event arrives (`fastSmoothScroll.ts:16-21`); Android removes the highlight when the user scrolls (`ChatActivity.java:7041-7048`).
- A floating date pill shows the date of the top visible message and hides itself when the scroll stops; while stuck it never overlaps the topbar or pinned strips (Web K `_chatBubble.scss:693-697`, Android `ChatActivity.java:12643`).

## Open questions / NOT FOUND

- Android: the page-down button's shadow and glass blur parameters (they live in the blur drawable classes, not read); the fast scroller on the chat list (not used there).
- Web K: a fast scroller; the value of `$bubble-overflow-big` used for the sticky date's top offset; the unread-badge text on the go-down button (where it is set was not traced).
- Web A: the highlight animation curve inside `.focused` (only the duration was found); overscroll behaviour; tap on the sticky date.
- Platform facts not in the repos: Android's `DecelerateInterpolator` default factor 1.0 and the system edge-glow colour; the web's native scroll inertia and rubber-banding on iOS.
- Stories strip / channel "next channel" pull, forum topic floating header (`floatingTopicSeparator`) are `n/a for Zaki`.
