# Zaki Team for Windows — the Telegram Desktop 7.5.3 reference

> The reference of the owner's order of 2026-12-16 19:10: a detailed inspection of Telegram Desktop 7.5.3 running on Ahmad's machine. The Windows program follows it, phase by phase, one pull request each (pictures of each phase in `docs/screens/desktop/`). Ahmad also confirmed: the Android app and the phone's screens are **exactly** the site's mobile version, with no difference at all. Words are the program's own (Arabic, through `tr()`); this file keeps Telegram's English only to name the thing.

## The reference (14 points)

1. **Folders rail** — dark and narrow; ☰ on top; an icon per folder with its name under it and a blue counter; first «All chats», last «Edit». Right-click on a folder: Edit folder · Mark as read · Remove.
2. **Chats column** — search on top; the first row «Archived chats». Each row: round picture · name with a group/channel icon · last message on two lines with «You:» or the sender's name · time · green ✓✓ · blue counter (grey when muted) · ❤ or @ · topic capsules with › · the coloured folder tag under it; the selected row is blue with white text. Width by dragging the divider; dragged to the far left = pictures only. A group with topics: the list becomes pictures only and a topics column appears (back arrow + name + «X members» + ⋮). Right-click on a chat: Open in new window · Archive · Pin · Mute notifications › · Mark as unread · Add to folder › · Clear history · Delete chat (red).
3. **Conversation bar** — name + status (online in blue / last seen / connecting… / X members, Y online); on the right: search · call · the info panel button · ⋮; a Translate bar under it. Searching in the chat turns the list column into the results («Search messages in: This Chat ⌄»). ⋮: Mute notifications › · View profile · Create Checklist · Set Wallpaper · Disable Sharing · Export chat history · Clear history · Delete chat.
4. **Bubbles** — mine light green on the right, the others white on the left with the sender's picture; time and ✓✓ inside; a date separator capsule; the full date in a tip on the time; a file = green circle + name + size; a video thumbnail with its length and a sound icon; a ⬇ button to the newest message; a pattern wallpaper on a gradient. Right-click on a message: a reactions strip on top (❤ 👍 😁 👎 🔥 🥰 👏 + ⌄), then Reply · Edit · Pin · Copy Text · Forward · Delete · Select, and at the bottom «✓ today at 7:00 PM». Dragging a message = Forward to…; a double click = reply.
5. **☰ menu** — the account's name + Change Emoji Status · My Profile · New Group · New Channel · Contacts · Calls · Saved Messages · News · Settings · Night Mode (a switch) · the version at the bottom; a panel that slides in and dims the rest.
6. **Info panel** (right) — a big picture · Message · Mute · Gift · phone · username + QR · counters (photos / videos / files / audio / links / voice / groups in common) · Share / Edit contact; it disappears by itself when the window narrows.
7. **Emoji** — wide window: a click opens a fixed column on the right; narrow: hovering opens a floating panel; tabs Emoji · Stickers · GIFs + search + categories; recently used first; a packs strip under it; GIFs as a grid of different sizes.
8. **Attachments** — 📎 opens Windows' file picker; dragging a file onto the chat = a layer with two choices (as a file / compressed) then a preview with a caption; Ctrl+V of a picture = the same preview.
9. **Media viewer** — full screen on a dimmed ground; a video bar (sound, play, full screen, picture in picture, speed) + time and progress; dragging up/down closes (the picture follows the mouse and fades), Esc, left/right for next/previous, wheel/Ctrl to zoom and drag; on top: download / forward / delete / ⋮.
10. **Settings** (a window in the middle of the screen) — My Account · Notifications and Sounds · Privacy and Security · Chat Settings · Chat Folders · Advanced · Speakers and Camera · Battery and Animations · Language · Default interface scale (a % bar). Notifications: Desktop notifications · Flash taskbar · Allow sound · Volume · notification preview with Name/Text · by type Private / Groups / Channels / Reactions with exceptions · Contact joined · Pinned · Accept calls · the counter (muted / folders / messages not chats) · Use Windows notifications · Focus mode · the corner and the number of notifications; the notification is a card at the bottom right with the picture, name, message and ×; pressing it opens the chat. Chat Settings: themes Classic / Day / Tinted / Night + 10 colours · name colour · Auto-night · the font · the wallpaper · quick action (middle click / swipe left = Change folder) · Enter / Ctrl+Enter · double click = reply/reaction · reply and reaction buttons · Swipe to next unread · Keyboard shortcuts · Archive settings. Chat Folders: a list (name / count / colour / bin) · Create new folder · suggestions · Show Folder Tags · Tabs view left/top · Tabs appearance (default / text / text and icon / icon).
11. **Responsive** — wide: 3–4 columns → the info panel disappears → the list becomes pictures only → one column. × minimises to the clock (counter + right-click: open / notifications off / quit).
12. **Built like Telegram (not tried live: it would send something)** — 🎤: a long press records (wave + time), drag up = lock, left = cancel, release = send, a quick click = a round video; a voice message: play + wave + speed + «→A» to text. A call: a separate window (picture + name + Requesting / Ringing / duration + camera · screen sharing (a screen or a window) · mic · end) + a ring + a green «Return to call» bar. Translation: a bar on top + translating one message from its right-click menu.
13. **Shortcuts** — Ctrl+F · Esc · Ctrl/Alt+↑↓ between chats · Ctrl+1..9 the folders · ↑ edits the last message · Ctrl+↑ reply · Ctrl+W · Ctrl+Q · Ctrl+L lock · Ctrl+0 Saved Messages.
14. **Motion** — slide/fade 150–200 ms, smooth scrolling, right-click menus open at the mouse and close by pressing outside.

## The phases (the order's 2–4 and what comes after)

| # | Phase | Points | State |
|---|---|---|---|
| 1 | The window: own title bar, remembered place, unread by the clock | 11 (×) | PR open |
| 2 | The columns: folders rail (1), chats column (2) with a draggable divider, pictures-only, one column | 1, 2, 11 | PR open — **not yet**: right-click menus (phase 3), the topics column (needs the group-with-topics model; after phase 3), «Open in new window», the folder tag under a row, topic capsules |
| 3a | Right-click menus on chats (pin · archive · mute › · mark as unread · leave) and on messages (reactions strip · reply · edit · pin · copy · forward · delete · select · sent at) | 2, 4 | PR open — **not on the site, so not here**: «Open in new window» (one window), «Add to folder», «Clear history»; the reactions strip is the site's six, «⌄» (all emoji) comes with phase 6 |
| 3b | The conversation: bar (3), bubbles (4), the info panel (6), message search in the column | 3, 4, 6 | — |
| 2 | The columns: folders rail (1), chats column (2) with a draggable divider, pictures-only, one column; the topics column | 1, 2, 11 | — |
| 3 | The conversation: bar (3), bubbles (4), the info panel (6), right-click menus on chats and messages (2, 4), message search in the column | 2–4, 6 | — |
| 4 | Shortcuts (13) and the motion (14) | 13, 14 | — |
| 5 | The ☰ panel (5) | 5 | — |
| 6 | Emoji, stickers, GIFs panel (7) | 7 | — |
| 7 | Attachments: drag a file onto the chat, paste a picture, the preview with a caption (8) | 8 | — |
| 8 | The media viewer (9) | 9 | — |
| 9 | The settings window (10): account, notifications and sounds, privacy, chat settings, folders, advanced, language, interface scale | 10 | — |
| 10 | The notification card at the bottom right, flash taskbar, focus mode | 10 | — |
| 11 | Voice and round-video recording, the voice message player, the call window and «Return to call», translation (12) | 12 | — |

Each phase ends with pictures of the program next to the points it closes (`docs/screens/desktop/`). A point that needs a real Windows machine says «مش مفحوص على جهاز ويندوز حقيقي».
