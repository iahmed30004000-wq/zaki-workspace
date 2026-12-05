# 07 — Composer, send/mic morph, recording, reply/edit panel, attach sheet

> Numbers only, own words. Android = `DrKLO/Telegram`; Web K = `morethanwords/tweb`; Web A = `Ajaxy/telegram-tt` (snapshot of 2026-12-05).
> Paths are repo-relative. Android: prefix `TMessagesProj/src/main/java/org/telegram/ui/` is dropped. Web K and Web A under `src/`. Android dp = css px at 1x; web root 16 px.
> Phone follows Android, desktop Web K, then Web A. ⚠️ All three are "floating pill" composers in these snapshots, not the classic flat bar.

## Sources

| Client | File | What is in it |
|---|---|---|
| Android | `Components/ChatActivityEnterView.java` (10851 `DEFAULT_HEIGHT`, 4477 hold delay, 3125 lock) | bar height, button sizes, send morph, record gesture, reply panel |
| Android | `Components/ChatAttachAlert.java`, `AttachSheetChrome.java`, `ChatAttachAlertPhotoLayout.java` | attach sheet |
| Web K | `scss/partials/_chat.scss`, `_chatVariables.scss` | input plate, buttons, reply helper |
| Web K | `scss/partials/_voiceRecordingPanel.scss`, `components/chat/sendContextMenu.ts` | record pill, send menu |
| Web A | `styles/_composer-primitives.scss` | composer variables |
| Web A | `components/middle/composer/ComposerEmbeddedMessage.scss`, `BotKeyboard.module.scss`, `BotCommandMenu.scss`, `AttachMenu.scss`, `CustomSendMenu.scss`, `VoiceRecordBar.module.scss`, `SymbolMenu.scss` | reply panel, bot keyboard, menus, record bar |
| Web A | `config.ts:176` | draft debounce |

## Numbers

### The bar

| Item | Android | Web K | Web A |
|---|---|---|---|
| Height | 44 dp (`DEFAULT_HEIGHT`, `ChatActivityEnterView.java:10851`); grows with text | `--chat-input-height` 3rem = 48 px (`_chatVariables.scss`) | `--composer-height` 3rem = 48 px (`_composer-primitives.scss:6`) |
| Shape | flat strip | wrapper padding .25rem, radius `--chat-input-border-radius` 24 px, max-height 30rem, shadow `0 1px 8px 1px rgb(0 0 0 / 12%)` | pill radius 1.5rem = 24 px; control radius 1.25rem; padding .25rem; row gap .25rem (`:4-9`) |
| Gap to screen bottom | NOT FOUND | NOT FOUND | 1rem desktop; .5rem mobile (`--composer-bottom-gap`, `-mobile`); top gap .5rem |
| Text field | 18 sp, padding top 9 / bottom 10 dp, max 6 lines, left margin 52 dp, right margin 50 dp (chat) or 2 dp, bottom margin 1.5 dp | font `--messages-text-size` (16 px); min-height = input height − 2 × padding; max-height set by script (`RichMessageInputController.syncHeight`) | grow duration 100 ms (`--composer-input-grow-duration`) |
| Emoji button | 44 × 44 dp at left margin 2 | button size 2.5rem = 40 px (`$chat-input-button-size`), horizontal margin .25rem | icon button padding .5rem, icon 1.5rem (`:17-18`) |
| Attach button | 44 × 44 dp, right side | 2.5rem | main button 2.5rem × 2.5rem (`:19-20`) |
| Send / mic | container 100 × 44 dp, bottom right; send circle = height − 8 = 36 dp (4 dp inset each side); send-price text 15 dp, counter 12 dp; audio/video button 44 × 44 | `.btn-send` 2.5rem circle, primary background, white icon; disabled bg `--secondary-color`; send icon 1.375rem, edit icon 2rem, others 1.5rem | 2.5rem |
| Other buttons | cancel-bot 44; slow-mode 74 × 44; expand-stickers 44; sender-select 36 × 36 (margins 4.66 / 4) | bot-commands button height 2.5rem, radius 1.25rem, padding 0 .75rem; send-as 2.5rem; unified plate button side 2.5rem | NOT FOUND |

### Send / mic morph

| Client | Behaviour |
|---|---|
| Android | send button shows by scale 0.1 → 1 plus alpha, 220 ms `EASE_OUT_QUINT` (.23, 1, .32, 1); hides in 150 ms; slow-mode swap 220 ms. Other durations in the file: input height uses `ChatListItemAnimator.DEFAULT_DURATION`, then 100, 150, 200, 300, 320 (ease-out-quint for the suggest button), 360, 420 (dictation) |
| Web K | icons swap by class (send / record / edit / schedule / stop / forward); transition .2 s (`$input-transition-time`), half .1 s; background transition .05 s |
| Web A | `--composer-button-transition` is set in `components/middle/MiddleColumn.scss:71` (value not recorded: NOT FOUND) |

### Recording (voice / video)

| Item | Android | Web K | Web A |
|---|---|---|---|
| Start | press-and-hold delay 150 ms (`recordAudioVideoRunnable`, `ChatActivityEnterView.java:4477`) | recording shows as a pill; whether it is hold or tap: NOT FOUND in `voiceRecordingPanel.ts` | NOT FOUND |
| Slide to cancel | distance = min(35 % of width, 140 dp) | cancel button 2.5rem, danger colour (`.btn-record-cancel`) | NOT FOUND |
| Lock | upward drag ≥ 57 dp and slide-cancel progress ≥ .7 (`setLockTranslation`, line 3125) | NOT FOUND | NOT FOUND |
| Record UI size | `RecordCircle` container height 194 dp; circle amplitude 30 dp; big wave radii 50 dp and 12 dp; lock icon 36 dp growing by 28 dp; record dot / bin lottie 28 dp; reset animations 200-360 ms | pill: radius 24 px, padding-block 6 px, padding-inline-start .5rem / end .75rem, gap 10 px, tinted `--light-primary-color`; red dot 10 px blinking; play button 24 px; waveform height 1.75rem = 28 px; timer .875rem, min-width 3rem, tabular digits; pause toggle 2.5rem; panel fades .15 s ease (`_voiceRecordingPanel.scss`) | bar gap .25rem; button 2.5rem; main field height 2.5rem, radius 1.25rem, gap .625rem; icons 1.5rem (`VoiceRecordBar.module.scss`) |

### Reply / edit panel

| Item | Android | Web K | Web A |
|---|---|---|---|
| Height | 48 dp (`addTopView(chatActivityEnterTopView, 48)`) | helper size `$chat-helper-size` 3rem = 48 px; reply row min-height 2.5rem, radius .5rem, subtitle height 1.125rem, height transition `--transition-standard-out` | max-height 3.125rem = 50 px; margin-bottom .5rem; open/close 150 ms ease-out; inner gap .25rem (`ComposerEmbeddedMessage.scss`) |
| Parts | icon 52 × 46 dp; name and object text 14 sp (18 dp high) at top 6 / 24, left 52; image 34 × 34 at (52, 6), radius 6 dp; close button 52 × 46 at the right (selector radius 19 dp); container right margin 52 | NOT FOUND (parts) | left icon padding .5rem, font 1.5rem; cancel button padding-inline .5rem; embed radius .5rem (`--composer-embed-radius`) |

### Drafts

| Client | Value |
|---|---|
| Web A | draft saved after a debounce of 10 s (`config.ts:176` `DRAFT_DEBOUNCE`) |
| Android, Web K | NOT FOUND (the draft write timing and the "Draft:" tag were not read) |

### Attach sheet / menu

| Item | Android (phone sheet) | Web K | Web A (desktop menu) |
|---|---|---|---|
| Container | top corner radius `CORNER_DP` 12 dp (corner extent 24 dp); bottom tab strip 70 dp tall, padding 11 dp, tab background radius 28 dp; side fades 8 dp, fade animation 320 ms ease-out-quint; attach item size 85 dp | NOT FOUND (`attachMenuButton.module.scss` not read) | menu max-height 20rem; mobile variant exists (`AttachMenu.scss`) |
| Gallery grid | padding 2, gap 2, tile radius 16; 3 per row (4 on large screens or landscape); tile = (available − 2 × 2 − 2 × 2 dp) / per-row; first cell is the camera | — | — |
| Tab order | Gallery, Money, Document, Location, Music, Poll, Contact, Quick replies, To-do, then bot tabs (`buttonsCount++` order in `ChatAttachAlert.java`) | — | — |

### Send menu (silent / scheduled)

| Client | Value |
|---|---|
| Android | long-press on send: NOT FOUND (menu dims not read) |
| Web K | context-menu listener on the send button; entries silent, schedule, "send when online", effects; the menu bottom offset 8 px; in Saved Messages "schedule" becomes "reminder" (`components/chat/sendContextMenu.ts`) |
| Web A | `CustomSendMenu`: bubble width 16rem = 256 px; with effects, items padding .25rem 0 and opacity fade 300 ms (`CustomSendMenu.scss`) |

### Bot keyboard

| Item | Web A (`BotKeyboard.module.scss`) | Android / Web K |
|---|---|---|
| Button | height 2.5rem = 40 px, radius .625rem = 10 px, padding-inline .75rem, line-height 1.25 | NOT FOUND |
| Gaps | row gap .25rem = 4 px, column gap .3125rem = 5 px, island padding .375rem = 6 px, top gap .875rem | NOT FOUND |
| Island height | min(rows × (40 + 4) − 4 + 12, max-height); max-height min(17rem, 40vh); full-size mode uses the max | NOT FOUND |
| Motion | height via `--layer-transition` (300 ms `cubic-bezier(0.33,1,0.68,1)`), opacity `--select-transition` 200 ms | — |
| Command menu | width calc(100% − 4rem) max 20rem, max-height 40vh (mobile width calc(100% − 3rem)) (`BotCommandMenu.scss`) | NOT FOUND |

### Mention / command suggestions

NOT FOUND for all three (Android panel dimensions, Web K `_autocompleteHelper.scss`, Web A mention tooltip were not read).

## Behaviour

1. Empty field → right button is the mic (hold to record; tap switches voice ↔ video where video exists). Text present → the button morphs into the send arrow with a scale + fade; clearing it morphs back.
2. Recording: hold ≈ 150 ms before it starts; slide toward the start side cancels; slide up locks (so the finger can leave).
3. A reply or an edit shows a 48 px panel above the field with a thin accent bar, name, one line of the quoted text and a close button; closing it clears the mode.
4. Long-press (right-click on the desktop) on send opens silent / scheduled.
5. The attach sheet on the phone is a bottom sheet with a gallery grid on top and a strip of tabs below.

## NOT FOUND (do not invent)

- Android mention and command suggestion panel dims, bot keyboard dims, long-press send menu dims, draft timing.
- Web K attach menu, autocomplete helper, record gesture (hold vs tap).
- Web A: `--composer-button-transition` value, record bar durations, attach menu item sizes.

## Zaki notes

- Voice notes, silent and scheduled send map to existing chat features only; anything without a Zaki feature (money, gifts, stories, effects) is `n/a for Zaki`.
- The attach tab names are Arabic strings in `ar.<feature>.json`; none of the labels above may appear in English.
