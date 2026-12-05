# 14 - Forum topics view (a group chat split into topics)

Numbers read from the three open-source clients. A value that was not read is marked NOT FOUND. No code is copied.

Path shorthands:

- `A:` = `/home/user/drklo/telegram/TMessagesProj/src/main/java/org/telegram/` (Android; dp = px at 1x)
- `K:` = `/home/user/morethanwords/tweb/src/` (Web K; 1rem = 16px)
- `W:` = `/home/user/ajaxy/telegram-tt/src/` (Web A; 1rem = 16px)

## Which layout exists in the snapshot (stated first, as required)

Android has THREE forum layouts in this snapshot, and which one opens depends on a per-chat flag (routing at `A:ui/DialogsActivity.java:8165-8215`):

1. Classic topic LIST: `TopicsFragment` (`A:ui/TopicsFragment.java`). A full-screen list of topic rows (no avatar column; a coloured topic icon instead). On a tablet it can slide in from the right as a two-column container (`LiteMode.FLAG_CHAT_FORUM_TWOCOLUMN`). This is the layout when none of the flags below is set.
2. Forum as TABS inside the chat: `TopicsTabsView` (`A:ui/Components/TopicsTabsView.java`, 2362 lines). Used when `ChatObject.areTabsEnabled(chat)` is true = `SharedConfig.forceForumTabs || chat.forum_tabs` (`A:messenger/ChatObject.java:2631`). Three positions: TOP strip (36dp), LEFT side strip (64dp wide), BOTTOM strip. The position is stored per dialog in preferences (key `topicssidetabsb<dialogId>`).
3. SIDE PANEL: `TopicsSidePanel` (`A:ui/Components/TopicsSidePanel.java`), a 288dp panel sliding in from the right over the chat. Used when `ChatObject.isSidebarEnabled(chat)` = forum with `forum_sidebar`, or a monoforum (`ChatActivity.java:10135-10180, 10538-10560`).

A monoforum (channel direct messages) does not open topics at all; it opens a chat in "suggestions" mode.

An "avatar strip" in the sense of one avatar per topic exists ONLY as the 64dp side tabs of layout 2 (30dp icon, 10dp label). There is no separate avatar strip in the chat list.

Web K: ONE layout, a topic list that replaces / floats over the chat list (`forumTab`), described below. No tabs layout was found.
Web A: ONE layout, a slide-in panel over the chat list leaving a 76px strip of the list visible (`ForumPanel`). No tabs layout was found.

## Sources

| Client | File | Contents |
|---|---|---|
| Android | `A:ui/TopicsFragment.java` (2977, 3036-3039, 3099-3170) | classic list, topic row (`TopicDialogCell`), icon placement |
| Android | `A:ui/Cells/DialogCell.java` (2518-2540) | base row the topic row extends |
| Android | `A:ui/DialogsActivity.java:8165-8215` | routing between the three layouts |
| Android | `A:ui/Components/TopicsTabsView.java` (82-83, 134-140 and more) | tabs layout |
| Android | `A:ui/Components/TopicsSidePanel.java` | side panel |
| Android | `A:ui/Components/Forum/ForumBubbleDrawable.java:43-65` | topic icon colours |
| Android | `A:ui/Components/Forum/ForumUtilities.java` (111-158) | General-topic icon vs emoji vs coloured bubble |
| Android | `A:messenger/ChatObject.java:2631` | `areTabsEnabled` |
| Android | `A:messenger/AppGlobalConfig.java:256-275`, `MessagesController.java` | pin limits |
| Web K | `K:components/forumTab/forumTab.ts`, `groupForumTab.ts`, `monoforumTab.ts`, `botforumTab.ts`, `communityForumTab.tsx` | the topic list tabs, row sizes |
| Web K | `K:scss/partials/_topics.scss` | container, floating mode, topic name chip, icon |
| Web K | `K:scss/partials/_chatlist.scss:280-330` | topic icon inside a row |
| Web A | `W:components/left/main/forum/ForumPanel.tsx`, `ForumPanel.module.scss` | panel |
| Web A | `W:components/left/main/forum/Topic.tsx`, `Topic.module.scss` | topic row |
| Web A | `W:components/common/TopicIcon.tsx`, `TopicDefaultIcon.module.scss` | topic icon |
| Web A | `W:util/forumColors.ts` | colour set |
| Web A | `W:config.ts` | `TOPIC_HEIGHT_PX = 65`, `GENERAL_TOPIC_ID = 1`, etc. |

## Numbers

### Topic row (list layouts)

| Property | Android (TopicsFragment) | Web K | Web A | Source refs |
|---|---|---|---|---|
| Row height | 64dp (`heightDefault`), 76dp three-lines; monoforum rows 72 / 78; General-topic icon height 64 | 64px (`itemSize: 64` for group forum and bot forum; 72 for monoforum); override `.topic-dialogs-override .chatlist-chat` min-height 4rem | 65px (`TOPIC_HEIGHT_PX`) | A `TopicsFragment.java:2977,3036-3039,3099-3110`; K `groupForumTab.ts:34`, `botforumTab.ts:33`, `monoforumTab.ts:26`, `_topics.scss`; W `config.ts` |
| Row left padding | text starts at `messagePaddingStart = 50`dp (11dp in preview); no avatar (`drawAvatar = false`) | `.topic-dialogs-override .chatlist-chat` padding-inline-start .75rem | `.ListItem-button` padding .5rem .75rem | A `TopicsFragment.java:3099-3110`; K; W `Topic.module.scss` |
| Topic icon size | 28dp, drawn at 10dp left, 10dp top | `.row-title .topic-icon` --size 1.375rem (22px), margin-inline-end .25rem; emoji icon full size 22px, glyph 20px | 1.25rem (20px) (`TopicDefaultIcon`) | A `TopicsFragment.java:3140-3170`; K `_chatlist.scss:292-300`; W `TopicDefaultIcon.module.scss:9-12` |
| Topic icon in a topic chip (header of a message) | NOT FOUND | `--size: 1.25rem`, chip height 1.5rem, padding 0 .5rem, radius 1.5rem (pill), text bold, colour primary, tint background at `$hover-alpha` (.08), x2 on hover | NOT FOUND | K `_topics.scss` (`.topic-name-button`) |
| Edit-topic big icon | NOT FOUND | 4rem icon in a 100x100 container | NOT FOUND | K `_topics.scss` |
| Title and preview typography | same as chat row (see `03-chat-list-row.md`) | same as chat row (16px / 22px) | name 1rem medium line-height 1.375rem; sub-line .875rem line-height 1.125rem (the panel header, not the row) | K; W `ForumPanel.module.scss` |
| Divider left inset | `dp(messagePaddingStart)` = 50dp; line after the last pinned topic is full width (`fullSeparator`) | NOT FOUND (no row dividers) | `::after` left .75rem | A `TopicsFragment.java`; W `Topic.module.scss` |
| Time line | same as chat row | same | `.LastMessageMeta` margin-top -.5rem (lifted) | A; W `Topic.module.scss` |
| Preview line height | same as chat row | NOT FOUND | 1.5rem for `.last-message`, `.status`, `.typing-status` | W `Topic.module.scss` |
| Emoji in name | n/a | n/a | 1rem x 1rem | W `Topic.module.scss` |

### Topic icon colours (user-created topics without a custom emoji)

| Slot | RGB id (server) | Android gradient pair (dark, light) | Web A asset |
|---|---|---|---|
| blue | 0x6FB9F0 | 0xff015EC1, 0xff4BB7FF | `blue.svg` |
| yellow | 0xFFD67E | 0xffEA5800, 0xffFFDB5C | `yellow.svg` |
| violet | 0xCB86DB | 0xffA438BB, 0xffE57AFF | `violet.svg` |
| green | 0x8EEE98 | 0xff11B411, 0xff97E334 | `green.svg` |
| rose | 0xFF93B2 | 0xffE4215A, 0xffFF7999 | `rose.svg` |
| orange / red | 0xFB6F5F | 0xffC61505, 0xffFF714C | `red.svg` |
| none | (no colour) | n/a | `grey.svg` |

Refs: A `ForumBubbleDrawable.java:43-57`; W `util/forumColors.ts:10-17`. Android bubble: intrinsic 24dp, 1dp stroke (`ForumBubbleDrawable.java`), in dark theme both gradient colours are blended 20 percent toward white (`moveNexColor`). The General topic uses a separate drawable (`createGeneralTopicDrawable`, scale 0.75, colour `actionBarDefaultIcon`; `ForumUtilities.java:111-158`); Web K draws General with `.topic-icon-general` filled `--secondary-color`.

### Counters, pins, state icons

| Property | Android | Web K | Web A | Source refs |
|---|---|---|---|---|
| Unread counter colour | `topics_unreadCounter` day #4ecc5e, fill alpha 40 (muted: alpha 30; `topics_unreadCounterMuted` #8b8d8f) | same as chat row badge | same as chat row badge | A `ThemeColors.java`, `TopicsFragment` / `DialogCell` topic path; K, W |
| Unread counter position | `countTop = dp(35)` for topic rows | badge row | badge row | A `DialogCell.java:2518-2540` |
| Muted rule | muted topics use the muted counter alpha | `.no-unmuted-topic .unread` hides unread colour when no topic is unmuted | `Boolean(notifySettings.mutedUntil)` shows the muted icon | K `_chatlist.scss:564-565`; W `Topic.tsx:221` |
| Pinned topic | `setPinForced(topic.pinned && !topic.hidden)` | a pinned block like folder pinned chats (`groupForumTab.ts:64`) | pinned icon in badge slot | A `TopicsFragment.java`; K; W |
| Pinned topics limit | `topicsPinnedLimit` 3 (fallback) | 5 (`topics_pinned_limit`) | NOT FOUND | A `AppGlobalConfig.java:256-275`; K `config/limitDefaults.ts` |
| Closed topic | NOT FOUND (action "close/restart topic" exists in the menu) | action "close / open topic" in context menu | `lock-filled` icon (`closedIcon`) | A `TopicsTabsView.java`; K `dialogsContextMenu.ts`; W `Topic.tsx:224` |
| Hidden topic | swipe "Hide" / "Unhide" (hidden = General topic hidden) | "hide topic" in context menu | NOT FOUND | A; K |
| General topic | topic id 1, special drawable, hide/unhide by swipe; icon height 64 row | id 1, grey filled icon | `GENERAL_TOPIC_ID = 1`; `AllMessagesTopic.tsx` is the first entry; an empty forum shows `EmptyForum` when only General exists | A `TopicsFragment.java:2977`; K; W `config.ts:480`, `ForumPanel.tsx:337` |

### Container and panel geometry

| Property | Android | Web K | Web A | Source refs |
|---|---|---|---|---|
| Container | full-screen fragment (list); tablet: right-sliding two-column | `.topics-container`, full column width; floating mode slides in from the inline end with `--offset: 5rem` (width = 100% - 5rem), border-inline-start 1px | absolute panel, `left: 4.75rem` (76px of the chat list stays visible as a strip), full height, glass surface | A; K `_topics.scss`; W `ForumPanel.module.scss:6-33` |
| Panel enter animation | NOT FOUND for the list | `transition: transform var(--transition-standard-in)` (out uses `-out`) | `transform var(--layer-transition)` | K `_topics.scss`; W |
| Header | action bar with topic count / chat title | `.sidebar-header` padding 0 .75rem, title/subtitle padding-inline-start .625rem | header margin-left .4375rem, title 1rem medium line-height 1.375rem, subtitle .875rem line-height 1.125rem, colour `--color-text-secondary` | K; W |
| Scroll-top divider | NOT FOUND | NOT FOUND | 1px line fades in over 0.1s | W `ForumPanel.module.scss:66-76` |
| Window size / slice | NOT FOUND | NOT FOUND | `TOPICS_SLICE = 20`, `TOPIC_LIST_SENSITIVE_AREA = 600` | W `config.ts` |
| Open / selected marker | NOT FOUND | active row = primary background (desktop) | `::before` 0.3125rem wide, top/bottom .625rem, left -.4375rem on the selected forum row | W `Chat.scss` |

### Tabs layout (Android only): `TopicsTabsView`

| Property | Value | Source refs |
|---|---|---|
| Top tabs height | 36dp (`TOP_TABS_HEIGHT`) | `A:ui/Components/TopicsTabsView.java:82` |
| Side tabs width | 64dp (`SIDE_TABS_WIDTH`) | `TopicsTabsView.java:83` |
| Container margins | 7 / 7 / 7 / 7 dp | `TopicsTabsView.java:134-140` |
| Positions | TOP, LEFT, BOTTOM; bottom/top stored per dialog in prefs | `TopicsTabsView.java` (`Position` enum) |
| Show / hide | 380ms `EASE_OUT_QUINT` | `TopicsTabsView.java` |
| Glass backgrounds | top radius 18, side radius 16, padding 7 | `TopicsTabsView.java` |
| Top-tab indicator | round rect radius 14, inset dp(1) horizontal and dp(4) vertical | `TopicsTabsView.java` |
| Top tab | text 14dp, padding 11dp each side, counter height 16.66 radius 8.33, counter text 11dp, gap 4.66, max title width 150dp | `TopicsTabsView.java` |
| Side tab | icon 30dp (mono icon 28), label 10dp, counter 11dp, selection line radius 2.33, select animation 320ms `EASE_OUT_QUINT` | `TopicsTabsView.java` |
| Pinned tab look | top: black-text alpha 0.06 pill 28dp tall radius 14; side: `chats_pinnedOverlay` radius 6, 56dp wide, with a pin icon | `TopicsTabsView.java` |
| Scroll-edge fade | 12dp gradient, 320ms | `TopicsTabsView.java` |
| Long-press menu | pin / unpin (`DialogPin` / `DialogUnpin`), reorder (pinned only), edit topic, mute (submenu), close / restart topic, delete topic | `TopicsTabsView.java` |

### Side panel (Android only): `TopicsSidePanel`

| Property | Value | Source refs |
|---|---|---|
| Panel width | 288dp (`PANEL_WIDTH`) | `A:ui/Components/TopicsSidePanel.java` |
| Panel radius | 24dp (`PANEL_RADIUS`) | same |
| Entry | slides in from the right over the chat with a dim layer; has a search field and a "new topic" island | same |

## Behaviour

- Which layout opens on Android: monoforum, then tabs flag, then the classic list or tablet two-column (A `DialogsActivity.java:8165-8215`). The side panel is a separate affordance used inside a chat when the sidebar flag is set.
- Classic list: topic rows have no avatar; the 28dp coloured bubble (or custom emoji, or the General drawable) sits at the left padding; the pinned topics come first with the pin rule `pinned && !hidden`; a full-width separator closes the pinned block (A `TopicsFragment.java:3140-3170`).
- Topic icon decision order (A `ForumUtilities.java:111-147`; the same in Web A `TopicIcon`): id 1 gives the General drawable; a custom emoji id gives an animated emoji; otherwise the coloured bubble from `iconColor`.
- Web K topic list is the same `AutonomousDialogList` as the chat list with a 64px item size and the topic icon inline at the start of the title (K `components/forumTab/groupForumTab.ts:34`, `_chatlist.scss:292-300`). On a narrow layout the container is full width; on a wide layout it floats over the chat list leaving 5rem (80px) of it visible (K `_topics.scss`).
- Web A topic panel slides over the list; the last 76px of the chat list stay visible as a strip of avatars (`left: 4.75rem`). This is the nearest thing in the web clients to an "avatar strip beside the topics" (W `ForumPanel.module.scss:6-8`).
- Unread counters, mute icon and a lock icon for closed topics follow the chat row rules; Web A hides the preview time lift with a negative margin so topic rows are 65px (W `Topic.module.scss`).
- Pinning a topic: see `12-pinning.md`.
- Swipe between topics: NOT FOUND (tabs are tap-only; the side panel opens by a swipe whose threshold was not read).

## Open questions / NOT FOUND

- Sixth topic colour as drawn by Web K: not read (`K:components/topicAvatar.ts` exists, not opened). The 6 server colours are confirmed from Android and Web A.
- Web K topic row details beyond the 22px icon: NOT FOUND (`row`/`chatlist-chat` rules apply; no dedicated topic row stylesheet apart from `_topics.scss`).
- Web A pinned-topic limit, and the Web A closed-topic icon size: NOT FOUND.
- Android `TopicsSidePanel` swipe-to-open threshold and the General topic row's exact drawn size: NOT FOUND.
- Android classic-list header (topic count text, toolbar buttons): NOT FOUND.
- Android topic unread colour in the night theme: NOT FOUND in `night.attheme` (falls back to the default).
- The tablet two-column container sizes (`LiteMode.FLAG_CHAT_FORUM_TWOCOLUMN`): NOT FOUND.
- Whether Web K ever shows a tabs layout: not found in the files opened (`forumTab/*`).
