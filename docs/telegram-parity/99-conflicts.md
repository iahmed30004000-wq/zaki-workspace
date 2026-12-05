# 99 - Where the clients disagree, what the snapshots turned out to be, and what Zaki follows

Written after the 17 files were read together (2026-12-05). It is the list the phase-2 gap analysis starts from. Nothing here is a number: the numbers are in 01-17.

## 1. What the three snapshots are (changes how "to the millimetre" reads)

- **Android** (`DrKLO/Telegram`) is the newest "glass" UI generation: floating pill header and composer, bottom main tabs, no left drawer. Numbers describe THAT, not the flat bars of older releases.
- **Web K** (`morethanwords/tweb`) is the rounded-column redesign. **Web A** (`Ajaxy/telegram-tt`) is a floating-glass fork. Header/composer numbers on the web are floating pills too.
- Decision: Zaki follows these snapshots as written. If the owner means the older flat look, the affected files are 04, 05, 07 and the colours of 01; say so before phase 2 starts.

## 2. Forum groups (the owner's side avatar strip)

- Android has **three** forum layouts chosen by a per-chat flag: the classic topic list, `TopicsTabsView` (tabs on top 36 dp, **on the left side 64 dp**, or at the bottom), and `TopicsSidePanel` (288 dp, slides in from the right). Web K has one (a topic list), Web A has one (a slide-in panel leaving a 76 px strip of the chat list).
- The owner's "groups collapse to a side avatar strip" is Android's **left-side tabs (64 dp)**. Zaki follows that on the phone (file 14). On the desktop Zaki follows Web K's topic list.

## 3. Behaviours that exist on Android only (the phone follows Android, the desktop has none)

Swipe back from a chat, swipe actions on a chat row (archive, pin, mute, delete), pull-down to reveal the archive, fast scroller in lists, haptics. Web K and Web A have none of them (Web A only swipes the left column on iOS). Files 09, 10, 13.

## 4. Things the owner listed that the open source does not contain

- "Unpin for me / for everyone" at unpin time: **no client has it** (the scope is chosen when pinning in a private chat: "also pin for X"). File 12.
- Android pinned rows are **not tinted** (the drawing code is commented out). File 12.
- Sticky date and jump-to-bottom exist on all three; a fast scroller exists in Android's list class but the **chat list does not use it**. File 13.
- Sounds: the files and their durations are in 17; whatever 17 marks NOT FOUND is decided in phase 2 with our own sounds of similar length and character.

## 5. Open NOT FOUND items that block a millimetre claim

Each file ends with its own list. The ones that matter most for the first screens, to be decided (nearest Android value, or the owner's call) in phase 2:

| Area | Missing |
|---|---|
| Colours | Android dark-theme bubble values in some keys; Web K outgoing bubble colour (computed at run time); sender-name palettes (server-driven in all three) |
| Chat header | Android back-button unread badge; Web K/A report-spam, join-request and group-call bar heights |
| Composer | Android mention/command panel, bot keyboard and send-button long-press menu sizes; record gesture on Web K |
| Emoji panel | Android panel-height rule and open animation; Web K grid columns and sticker cell size; both web reactions pickers |
| Chat list | row pin animation and drag-reorder durations (all three); Web K/A row dividers and badge sizes |
| Gestures | Android selection entry/close path (not traced); popup shadow 9-patch; Web A selection checkbox size |

## 6. Conflicts between clients (the phone follows Android, the desktop Web K, then Web A)

The per-property differences are in the tables of each file (the three columns). The structural ones: Android rounds the near side of a grouped bubble by a **near radius** (min(6, bubble radius)), Web K by a fixed 5 px, Web A by 6 px; the bubble outer radius is 17 dp / 15 px / 15 px. Row height is 70 dp (76 with three lines) on Android and 72 px on both web clients.

## 7. Findings from the colour / type / avatar / sound pass (file 01, 02, 15, 17)

- Android colour values are exact for Classic (the built-in default), Day, Dark Blue, Night and Arctic Blue (about 197 keys, each with its line in `ThemeColors.java`); Web K has four themes, Web A one light and one dark token set.
- ⚠️ Not in any client's source, so they cannot be matched to the millimetre: peer / sender-name colours (server-driven; Web A has no static fallback), the chat wallpaper and service-pill colours on Android (they come from theme files), Web K's day outgoing bubble (computed at run time, about `#E3FFE0`, marked "derived, verify"). 🔧 Phase 2 uses the Android Classic/Day/Night values and marks each as derived in the code.
- The default Android cyan avatar gradient (`#5BCBE3` to `#359AD4`) differs from Web K's (`#53EDD6` to `#28C9B7`); the other six slots match. The phone follows Android.
- Sounds: **no client has a sound for delete, pin, reaction, mention, voice-record start/stop or send failure**; Web A has no sent-message tick; Android's incoming-message and ring sounds are the phone's own (nothing to measure). All three share the same call-sound recordings. So the sound set of phase 2 is: message in, message sent, call connect/busy/end/fail, plus whatever the owner asks for beyond what Telegram does.
- Source quirks that must NOT be copied as requirements: Android's 500 ms in-chat sound throttle never fires (`lastSoundPlay` is never assigned); the chat-list font block ends in `|| true`, so the effective sizes are 16 dp title and 15 dp message.
