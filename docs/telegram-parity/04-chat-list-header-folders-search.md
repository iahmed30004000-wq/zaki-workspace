# 04 - Chat list header, folder tabs, search, FAB, stories row, archive row, connection status, left menu

Numbers read from the three open-source clients. A value that was not read is marked NOT FOUND. No code is copied.

Path shorthands:

- `A:` = `/home/user/drklo/telegram/TMessagesProj/src/main/java/org/telegram/` (Android; dp = px at 1x)
- `AR:` = `/home/user/drklo/telegram/TMessagesProj/src/main/` (`res/`, `assets/`)
- `K:` = `/home/user/morethanwords/tweb/src/` (Web K; 1rem = 16px)
- `W:` = `/home/user/ajaxy/telegram-tt/src/` (Web A; 1rem = 16px)

Snapshot warnings (these change the answer):

- Android is the new "glass" generation: bottom main tabs replace the side drawer, the folder strip is a floating pill, the search field is a pill (`FragmentSearchField`), the FAB is `FragmentFloatingButton`.
- Web K is the rounded redesign: floating rounded columns, the folder strip is a floating pill, a vertical folders sidebar exists as an option.
- Web A: the folder strip is a glass capsule at the top of the list.

## Sources

| Client | File | Contents |
|---|---|---|
| Android | `A:ui/DialogsActivity.java` | `SEARCH_FIELD_HEIGHT = 48` (299), main-tabs consts (294-296), search frame (5304), folder long-press menu (3590-3790), archive pull (2250-2310), FAB visibility (8887) |
| Android | `A:ui/ActionBar/ActionBar.java` (1880-1950, 2124) | title cross-fade, action bar height |
| Android | `A:ui/ActionBar/DrawerLayoutContainer.java` | drawer removed (plain container) |
| Android | `A:ui/Components/FragmentSearchField.java` (98-290) | search pill |
| Android | `A:ui/Components/FilterTabsView.java` (181-183, 1162, 1649-1663) | folder tab strip |
| Android | `A:ui/Components/FragmentFloatingButton.java` | FAB |
| Android | `A:ui/Components/BottomPagerTabs.java`, `A:ui/MainTabsActivity.java:377-382` | bottom main tabs |
| Android | `A:ui/Components/PullForegroundDrawable.java` | archive pull constants |
| Android | `A:ui/Stories/DialogStoriesCell.java` | stories row |
| Android | `A:ui/LaunchActivity.java:8491-8530` | connection-state titles |
| Android | `AR:res/values/strings.xml:181,182,196` | connection strings |
| Android | `A:ui/ActionBar/ThemeColors.java`, `AR:assets/night.attheme` | colours |
| Web K | `K:scss/variables.scss`, `scss/partials/_leftSidebar.scss:331-377`, `_slider.scss`, `_inputSearch.scss:1-200`, `_button.scss:51-100,1233-1243`, `scss/base.scss:65-92,508-509` | header, folders, search, FAB, easing |
| Web K | `K:components/connectionStatus.ts` | connection status |
| Web K | `K:components/sidebarLeft/index.ts` (723-1153) | menu items |
| Web A | `W:components/left/LeftColumn.scss:8-14`, `W:styles/_variables.scss:318,323` | header |
| Web A | `W:components/ui/SearchInput.scss` | search |
| Web A | `W:components/left/main/ChatFolderTabList.module.scss`, `W:components/ui/TabList.module.scss` | folder tabs |
| Web A | `W:components/left/NewChatButton.scss` | FAB |
| Web A | `W:components/left/ConnectionStatusOverlay.scss` | connection banner |
| Web A | `W:components/left/main/Archive.module.scss`, `W:config.ts:89` | archive |
| Web A | `W:components/left/main/LeftSideMenuItems.tsx` | menu items |

## Numbers

### Header

| Property | Android | Web K | Web A | Source refs |
|---|---|---|---|---|
| Header height | 56dp portrait, 48dp landscape, 58dp tablet | 56px (`$header-height: 3.5rem`; `.sidebar-header` min-height 3.5rem) | 64px (`--column-header-height: 4rem`) | A `ActionBar.java:2124`; K `variables.scss`; W `_variables.scss:323` |
| Header side padding | NOT FOUND | 1rem (.5rem on handhelds) | .5rem top/bottom, .8125rem sides (`.left-header`) | K `_leftSidebar.scss`; W `LeftColumn.scss:8-14` |
| Title | logo-image span in the action bar; title view 20sp bold (18sp landscape) | NOT FOUND (header holds menu button + search; no text title) | NOT FOUND (menu button + search) | A `DialogStoriesCell.java:331` |
| Header content | action bar title + search icon (search is a field below, see next) | menu button, search input, (new-chat) | menu button, search input | K, W |
| Column width | NOT FOUND (full width) | 360px default (`$default-column-width`), max 480px (`$max-sidebar-width`), floating below 925px, collapsed 80px | static left column from 925px (`MIN_SCREEN_WIDTH_FOR_STATIC_LEFT_COLUMN`) | K `variables.scss`; W `config.ts` |
| Column radius | glass pill surfaces | `--main-column-border-radius` 24px (0 on handhelds) | NOT FOUND | K |

### Search field

| Property | Android | Web K | Web A | Source refs |
|---|---|---|---|---|
| Height | 48dp (`SEARCH_FIELD_HEIGHT`); frame MATCH_PARENT x 48, margins left 7, top -2, right 7, padding 4 | 44px (`.input-search`) | 40px (2.5rem) | A `DialogsActivity.java:299,5304`; K `_inputSearch.scss`; W `SearchInput.scss` |
| Radius | pill, dp(20) | height/2 (pill) | 1.375rem (22px) | A `FragmentSearchField.java`; K; W |
| Font | 15dp text, cursor 1.5dp | NOT FOUND (inherits 16px) | 1rem | A `FragmentSearchField.java:98-213`; W |
| Icon | 24dp, 12dp margin, text padding 48dp each side, icon alpha 0.6 | 1.5rem icon at left offset 1rem (.8125rem + .1875rem), part opacity .6 | 1.5rem icon | same |
| Background | `windowBackgroundWhiteBlackText` at alpha 0.05 (light) or 0.07 (dark); hint alpha 0.5 | `--input-search-background-color` day #fff, night #181818 | NOT FOUND | A; K |
| Border | none | 1px, `--input-search-border-color` day #dfe1e5, night #2f2f2f; focus = primary border + transparent bg | NOT FOUND | K |
| Margin | 7dp sides | margin-inline .5rem | NOT FOUND | A; K |
| Filter chips (search results) | 32dp tall | NOT FOUND | NOT FOUND | A `FragmentSearchField.java:264-290` |
| Pull-to-search | the field is the first scroll item and scrolls away: `getMaxScrollYOffset = 48dp (+81dp if stories row)` | NOT FOUND (no pull) | NOT FOUND | A `DialogsActivity.java` |

### Folder tab strip

| Property | Android | Web K | Web A | Source refs |
|---|---|---|---|---|
| Strip height | 36dp (`TABS_HEIGHT_DP`); unread-only banner 48dp | 48px (`$menu-height` 3rem) | tab = .375rem x 2 padding + text line; root at top .25rem | A `FilterTabsView.java:1162`; K `_slider.scss`; W `ChatFolderTabList.module.scss` |
| Container | floating pill (clip pill inset 9dp, radius 16dp; divider inset 9dp) | floating pill: margin .5rem, radius 24px (`$border-radius-big`), box-shadow `--section-box-shadow-big` | container padding-block .375rem, padding-inline .25rem, radius 1.5rem; glass blur capsule | A `FilterTabsView.java:1663`; K `_leftSidebar.scss:331-377`; W |
| Tab horizontal padding | `TAB_PADDING_WIDTH = 24` (total per tab), `TAB_INTERNAL_PADDING = 12.5` | padding 0 1rem, margin 0 .25rem | padding .375rem 1rem, gap .25rem | A `FilterTabsView.java:181-183`; K; W |
| Tab font | 14dp bold (`dpf2(14)`) | 1rem bold | 1rem medium | A; K; W |
| Tab corner | indicator radius 14dp | radius 1.25rem (20px) | `--tab-radius: 1.25rem` | A `FilterTabsView.java:1649-1651`; K; W |
| Active indicator | round rect 28dp tall, radius 14dp, alpha 31/255 of `actionBarTabLine`, width = tab text + 2 x 12.5 | animated `-background` element, `--light-filled-primary-color`; active text `--primary-color` | clip-path copy with `--color-primary-opacity` background | A `FilterTabsView.java:1649-1651`; K; W |
| Indicator animation | `EASE_OUT_QUINT`; colour change 320ms | `--tabs-transition: .2s ease-in-out` (`base.scss:80`) | NOT FOUND | A; K |
| Active / inactive text colour | day #298ACF / #777c7f; night #5CC1FF / #8E8E8F | primary / secondary-text | `--color-primary` / `--color-text-secondary` | A `ThemeColors.java`, `night.attheme` |
| Indicator colour | `actionBarTabLine` day #298ACF, night #43B7FF | primary | primary-opacity | same |
| Counter badge size | height 17.333dp (`TAB_COUNTER_HEIGHT`), radius 11.5dp, text 11dp bold, text colour = `actionBarDefault` bg | margin-inline-start 5px (uses badge style) | min-width 1.25rem, height 1.25rem, padding 0 .3125rem, radius .75rem, font .75rem medium | A `FilterTabsView.java:181-183`; K; W |
| Counter colours | active `chats_tabUnreadActiveBackground` #66ade1, inactive `chats_tabUnreadUnactiveBackground` #c5c9cc | NOT FOUND | active `--color-primary`, inactive `--color-badge-muted` | A `ThemeColors.java`; W |
| List side padding | `dp(23.5 - 12)` | n/a | n/a | A `FilterTabsView.java` |
| Title length cap | NOT FOUND | NOT FOUND | `FOLDER_TITLE_MAX_LENGTH = 12` | W `config.ts` |
| Position | top (under search) | top, or vertical sidebar (`min-width: 3rem` items) | top (`FOLDERS_POSITION_TOP`) or left (`FOLDERS_POSITION_LEFT`) | K; W `config.ts` |
| Edit mode | delete handle radius dp(6) | NOT FOUND | NOT FOUND | A `FilterTabsView.java` |
| Long-press menu | reorder, edit / edit-all, mute-all / unmute-all, mark all read, show-unread-only, share, delete | NOT FOUND (not opened) | NOT FOUND | A `DialogsActivity.java:3590-3790` |

### FAB (new chat)

| Property | Android | Web K | Web A | Source refs |
|---|---|---|---|---|
| Size | 48x48 circle (a 56dp big variant exists) | 54px (46px on handhelds) | 48px (3rem) | A `FragmentFloatingButton.java`; K `_button.scss:51-100`; W `NewChatButton.scss` |
| Icon | `filled_fab_compose_32` 32dp | 1.5rem (24px) | 1.5rem | same |
| Position | right 20dp, bottom 14dp | bottom and inline-end 1.25rem (20px) | right 1rem, bottom 1rem | A; K; W |
| Colours | `featuredStickers_addButton` / `addButtonPressed`, icon `chats_actionIcon` | `--primary-color`, hover `--dark-primary-color`, no shadow | primary button | A `FragmentFloatingButton.java`; K |
| Elevation | `setTranslationZ(dpf2(0.5))` | none | NOT FOUND | A |
| Show / hide | slide 40dp (sub-button 64dp) | slide-in translateY(54px + offset), `--btn-corner-transition: .2s cubic-bezier(.34, 1.56, .64, 1)` | slide-in translateY(5rem), 0.25s `cubic-bezier(0.34, 1.56, 0.64, 1)`, icon grow/hide 0.4s | A; K `base.scss:92`; W |
| Hidden when | searching, in archive, in selection | NOT FOUND | NOT FOUND | A `DialogsActivity.java:8887` |
| Secondary button | stories camera, 48dp, 52dp above, blurred bg radius 18 | NOT FOUND | NOT FOUND | A `FragmentFloatingButton.java` |

### Bottom main tabs (Android only) and left menu

| Property | Android | Web K | Web A | Source refs |
|---|---|---|---|---|
| Side drawer | REMOVED (`DrawerLayoutContainer` is a plain container) | slide-out menu from the menu button | popup menu from the menu button | A `DrawerLayoutContainer.java`; K `sidebarLeft/index.ts`; W `LeftSideMenuItems.tsx` |
| Bottom tabs | `MAIN_TABS_HEIGHT = 56`, margin 8; tab width max 64, active pill 32dp tall radius 16, label 12dp (glass tabs 11-12dp), icon 29dp | n/a | n/a | A `DialogsActivity.java:294-296`, `BottomPagerTabs.java` |
| Tabs | Chats, News, Contacts, Settings, Calls, Profile | n/a | n/a | A `MainTabsActivity.java:377-382` |
| Menu items | (in the tabs) | archived chats, add account, saved messages, my stories, contacts, wallet, calls, settings, dark mode, animations, lite mode, switch to A, features, report bug, install app | my profile, saved messages, archived chats, contacts, wallet (with "New" badge), settings, more (night mode, animations, features, report bug, beta changelog, switch to K, install app) | K `index.ts:723-1057`; W `LeftSideMenuItems.tsx:192-313` |
| Menu panel colours | `chats_menuBackground` day #ffffff, night #242426; item icon night #828282; item text night #F4FFFFFF | NOT FOUND | NOT FOUND | A `ThemeColors.java`, `night.attheme` |
| New-chat menu | NOT FOUND | new channel, new group, call, new private chat | NOT FOUND | K `index.ts:1131-1153` |

### Stories row

| Property | Android | Web K | Web A | Source refs |
|---|---|---|---|---|
| Row height | 81dp (`HEIGHT_IN_DP`) | list at top 56px, `translateY(calc(92px - var(--stories-scrolled, 92px)))` (92px open) | NOT FOUND | A `DialogStoriesCell.java`; K `_leftSidebar.scss` |
| Item width | 70dp (`ITEM_WIDTH`); collapsed distance 16dp; fake top padding 4dp | NOT FOUND | NOT FOUND | A |
| Label font | 11sp / 10sp | NOT FOUND | NOT FOUND | A |

### Archive row

| Property | Android | Web K | Web A | Source refs |
|---|---|---|---|---|
| Collapsed height | row is hidden above the list until pulled; pull row threshold = dp(70 or 76) x 0.85 | `#chats-archived-container` (not opened) | `ARCHIVE_MINIMIZED_HEIGHT = 36` | A `DialogsActivity.java:2250-2310`; K; W `config.ts:89` |
| Expanded height | normal row (70dp) | normal row | normal row | A; W `Archive.module.scss` |
| Title | pull text 16dp bold | NOT FOUND | .8125rem, line-height 1.25rem, centred; unread count right .75rem | A; W |
| Pull constants | `SNAP_HEIGHT = 0.85`, `startPullParallax = 0.45`, `endPullParallax = 0.25`, `startPullOverScroll = 0.2`, `minPullingTime = 200ms`, `getMaxOverscroll = dp(72)` | n/a (click) | n/a (click) | A `PullForegroundDrawable.java` |
| Release animation | `max(100, 350 - 120 x (offset / maxOverscroll))` ms, `EASE_OUT_QUINT`; haptic `KEYBOARD_TAP` | n/a | n/a | A |
| Pull indicator | small circle 18dp, start padding 28dp, margin 8dp | n/a | n/a | A |
| Pull colours | `chats_archivePullDownBackground` day #c6c9cc (active = accent), night #282828; `chats_archiveBackground` #229AF0 / #458AD2 | NOT FOUND | NOT FOUND | A `ThemeColors.java`, `night.attheme` |
| Row divider | none, full separator (`fullSeparator`) | n/a | n/a | A `DialogCell.java:4893-4913` |

### Connection status

| Property | Android | Web K | Web A | Source refs |
|---|---|---|---|---|
| Where shown | action-bar title is replaced by a state string | placeholder of the search input | yellow banner above the list | A `LaunchActivity.java:8491-8530`; K `connectionStatus.ts`; W `ConnectionStatusOverlay.scss` |
| Strings | "Waiting for network...", "Connecting...", "Updating...", plus proxy variants | keys `ConnectionStatus.Reconnecting`, `.Waiting`, `.ReconnectIn` | NOT FOUND (text keys not read) | A `strings.xml:181,182,196`; K |
| Delays | title cross-fade 220ms, new title enters from translationY -dp(20), old leaves to +dp(20) (scale 0.7 when a subtitle exists), animated "..." | `CHANGE_STATE_DELAY = 400`, `INITIAL_DELAY = 2000`, `ANIMATION_DURATION = 250` ms | slide-in `translateY(-3rem)`, 300ms ease on opacity and transform | A `ActionBar.java:1880-1950`; K; W |
| Banner box | n/a | n/a | height 2.9375rem, margin .375rem .5rem, padding 0 .75rem, radius 1rem, spinner 1.75rem, text .9375rem medium, bg `--color-yellow` | W `ConnectionStatusOverlay.scss` |
| Tap action | tap while connecting opens the proxy list | NOT FOUND | NOT FOUND | A `LaunchActivity.java` |
| Test / WIP | `DialogsActivityStatusLayout` (380ms, 30dp logo) is NOT a real status | n/a | n/a | A |

### Easing tokens (web)

| Token | Web K | Web A |
|---|---|---|
| Standard easing | `cubic-bezier(.4, .0, .2, 1)`, in 0.3s, out 0.25s (0.2s / 0.15s at reduced level) | NOT FOUND |
| Overshoot (FAB) | `cubic-bezier(.34, 1.56, .64, 1)` | `cubic-bezier(0.34, 1.56, 0.64, 1)` |
| Source | `K:scss/base.scss:65-67,92,508-509` | `W:components/left/NewChatButton.scss` |

## Behaviour

- Android main screen order, top to bottom: action bar (56dp, title or connection state) - optional stories row (81dp, scrolls away) - search pill (48dp, scrolls away, `getMaxScrollYOffset = 48dp + 81dp`) - floating folder pill (36dp) - list; FAB bottom-right; bottom glass tabs (56dp) replace the old drawer (A `DialogsActivity.java:294-299`, `DrawerLayoutContainer.java`).
- Search and stories scroll with the list on Android; a pull past the top reveals the archive row with parallax (0.45 start, 0.25 end) and snaps open at 85 percent of the row (A `PullForegroundDrawable.java`).
- The Android folder strip is a floating pill; a tap on the active tab scrolls the list to top; a long-press opens the folder menu (A `DialogsActivity.java:3590-3790`).
- Web K shows connection state inside the search input as placeholder text, after a 2000ms initial delay and a 400ms change delay, with a 250ms animation; Web A shows a yellow banner that slides in from above (K `connectionStatus.ts`; W `ConnectionStatusOverlay.scss`).
- Web K collapses the left column to 80px and floats it below 925px; Web A keeps a static left column from 925px (K `variables.scss`; W `config.ts`).
- The Web K and Web A folder pills move their active background with a transition instead of re-rendering the tab (K `_slider.scss`; W `TabList.module.scss`).
- FAB on web enters with an overshoot curve; on Android it slides 40dp and fades; both hide while search or selection is active (A `DialogsActivity.java:8887`).
- Search field on Android has no inner border and is a tinted pill (5 to 7 percent of the text colour); on Web K it has a 1px border and a primary-coloured focus ring (A `FragmentSearchField.java`; K `_inputSearch.scss`).

## Open questions / NOT FOUND

- Left menu / drawer on Android: NOT FOUND (removed; bottom main tabs replace it). The web menus are listed above.
- Web A stories row: NOT FOUND (not opened).
- Web K archive row styling (`archiveDialog.module.scss`, `archiveDialog.tsx`): NOT FOUND (files exist, not opened).
- Web K folder tab counter size and long-press menu: NOT FOUND.
- Web A folder long-press menu and `ChatFolders.tsx` swipe thresholds: NOT FOUND.
- Android header title text beyond 20sp bold and the logo span: NOT FOUND.
- Android pull-to-search threshold apart from the scroll offset: the search field simply scrolls; no separate threshold read.
- Web K and Web A stories-row heights and thresholds: NOT FOUND for Web A, partial for Web K.
- Android search field night-theme exact colour: derived from `windowBackgroundWhiteBlackText` alpha 0.07, no literal hex.
