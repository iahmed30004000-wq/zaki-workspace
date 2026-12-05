# 06 — Message bubble and everything inside the message list

> Numbers only, own words. Android = `DrKLO/Telegram`; Web K = `morethanwords/tweb`; Web A = `Ajaxy/telegram-tt` (snapshot of 2026-12-05).
> Paths are repo-relative. Android: `TMessagesProj/src/main/java/org/telegram/` prefix is dropped (`ui/Cells/ChatMessageCell.java`, `ui/ActionBar/Theme.java`, `messenger/MessageObject.java`). Web K and Web A under `src/`.
> Android dp = css px at 1x; Android defaults: message font 16 (`SharedConfig` default), bubble radius 17. Web: root 16 px. Phone follows Android, desktop Web K, then Web A.
> Line numbers are given where the line was read; a path without a line means the file was read but the line was not recorded.

## Sources

| Client | File | What is in it |
|---|---|---|
| Android | `ui/Cells/ChatMessageCell.java` (~10270 photo radius, ~11125-11160 and ~20595 highlight, ~13316 link line, ~13856 text position) | text/reply/forward offsets, media sizes, highlight |
| Android | `ui/Components/MessageDrawable.java:360, 484` | bubble radius, near radius, tail geometry |
| Android | `messenger/MessageObject.java` (~8766 `getMaxMessageTextWidth`) | max text width |
| Android | `ui/ActionBar/Theme.java:7761-8142` | all message text sizes |
| Android | `ui/ActionBar/ThemeColors.java` | default colours of the bubble set |
| Android | `ui/Components/ReplyMessageLine.java`, `SeekBarWaveform.java`, `Reactions/ReactionsLayoutInBubble.java` | reply bar, waveform, reaction chip |
| Android | `ui/Cells/ChatActionCell.java`, `ChatUnreadCell.java` | service pill, unread divider |
| Web K | `scss/partials/_chatVariables.scss`, `scss/base.scss`, `scss/partials/_chatBubble.scss` | margins, radii, paddings, tail, time, service pill, date, unread, highlight, checkbox |
| Web K | `scss/mixins/_floatingTime.scss`, `scss/partials/_quote.scss`, `scss/partials/_reaction.scss`, `scss/partials/_audio.scss` | floating time, quote bar, reaction block, voice row |
| Web K | `components/audio.tsx:90`, `helpers/mediaSizes.ts`, `helpers/themeController.ts:130` | waveform, media sizes, theme colours |
| Web A | `components/middle/message/Message.scss`, `_message-content.scss`, `MessageMeta.scss` | widths, margins, radii, paddings, meta |
| Web A | `components/common/embedded/EmbeddedMessage.scss`, `PeerColorWrapper.module.scss` | reply quote |
| Web A | `components/middle/MessageList.scss`, `ActionMessage.module.scss` | date/service pills |
| Web A | `components/middle/message/media.module.scss`, `calculateAlbumLayout.ts`, `Album.scss`, `components/common/helpers/mediaDimensions.ts`, `waveform.ts`, `TrackRow.tsx:569` | media, album, sticker, voice |
| Web A | `styles/_variables.scss`, `config.ts`, `assets/themes.json` | radii, widths, sticker constants, colours |

## Numbers

### Bubble body

| Item | Android | Web K | Web A |
|---|---|---|---|
| Corner radius (outer) | `SharedConfig.bubbleRadius` default 17 dp (`MessageDrawable.java:360, 484`) | 15 px (`$bubble` big radius, `_chatVariables.scss`) | `--border-radius-messages` .9375rem = 15 px (`styles/_variables.scss`) |
| Corner radius (inner, in a run) | near radius = min(6, bubbleRadius); small radius 6 dp | medium 5 px | `--border-radius-messages-small` .375rem = 6 px |
| Tail | body inset 8 dp, tail point at 2.6 dp | box 11 × 20 px, clip-path shape, translateY 1 px, margin-inline-start −8.4 px; only on the last bubble of a run; that corner radius becomes 0 (`_chatBubble.scss`) | `.svg-appendix` .5625rem × 1.125rem = 9 × 18 px, bottom −.0625rem, own right −.551rem, incoming left −.562rem (`_message-content.scss`) |
| Radius rule in a run | n/a (Android rounds the near side by `near radius`) | incoming: start-start 5, start-end 15, end-end 15, end-start 5; first of run: start-start 15; last of run with tail: end-start 0 (15 without). Outgoing mirrors it (`_chatBubble.scss`) | first: flat bottom-left; middle: both left corners small; last: top-left small + bottom-left (appendix zeroes it) (`Message.scss`) |
| Max width | text: parent width − 80 dp; − 52 dp more with a group avatar; − 14 dp (40 dp saved-outgoing) with a share button; − 10 dp game; emoji-only with reply/forward capped at 65 % of width (`MessageObject.java` ~8766) | `--max-width` 85 % (desktop); phones `calc(100% − 5.5625rem)` = 89 px margin (`_chatBubble.scss`, `base.scss`) | 29rem = 464 px incoming, 30rem = 480 px own (30vw ≥ 1921 px); phones `min(29rem, 100vw − 6.25rem)` / `min(30rem, 100vw − 3.75rem)` (`Message.scss`) |
| Min width | NOT FOUND | `.bubble-content` min 56 px | NOT FOUND |
| Inner padding | text x: +11 dp outgoing, +17 dp incoming (11 when pinned-bottom, no media bg); text y 8 dp + names offset; emoji-only y 6 dp (`ChatMessageCell.java` ~13856) | `.message` margin 4 px 8 px 5 px (`$message-padding`) | `.has-solid-background` padding 5 / 8 / 6 px (.3125rem .5rem .375rem), iOS bottom .4375rem |
| Gap between bubbles | NOT FOUND | 2 px (`$bubble-margin`); 6 px after the last of a run (`$bubble-margin-big`) | margin-bottom .375rem = 6 px; last in run .625rem = 10 px (.4375rem = 7 px on mobile) |
| Group avatar | 42 dp at x = 6 dp; compact "name-avatar" 26 dp (`ChatMessageCell.java`) | NOT FOUND (see `15-avatars.md`) | incoming padding-left 2.5rem = 40 px (2.875rem on mobile) |
| Share / side button | 48 dp; | `$bubble-beside-button-width` 38 px; size 2.375rem = 38 px (`_chatVariables.scss`, `base.scss`) | NOT FOUND |
| Shadow | n/a | `0 1px 2px 0 rgba(16,35,47,.15)` (`.bubble-content`) | NOT FOUND |

### Text

| Item | Android | Web K | Web A |
|---|---|---|---|
| Message text | 16 sp default (`Theme.java:7761-8142`) | 16 px, line-height 1.3125 (`base.scss`) | `--message-text-size` 1rem, line-height 1.3125 (`_message-content.scss`) |
| Sender name | 14 sp (= smallerDp (2 × fontSize + 10) / 3), admin tag 13 | 14 px bold, line-height 18 px, margin 4 px 8 px 0, colour `rgb(var(--peer-color-rgb))` | title font −.125rem (15 px), weight 500, line-height 1.25; admin title .75rem = 12 px |
| Time / meta | 12 sp | 12 px, height 12 px, `.time-inner` bottom −1 px | .75rem = 12 px |
| Links | colour `0xff2678b6` | NOT FOUND constant | NOT FOUND |
| Emoji size inside text | emoji-only sizes: one 46 dp, two 38 dp, three 30 dp; big-emoji factors .68 / .46 / .34 / .28 / .22 / .19 × 120 dp | custom emoji = text size + 4 px | emoji 1.25em; custom emoji `max(1.25em, 20px)` |
| Other Android sizes (`Theme.java`) | doc name 15; audio title 16; audio performer 15; audio time 12; contact name 15, phone 13; location title 15, address 13; instant view 13; bot button 15; game 14; sticker comment count 11 | — | — |

### Meta (time, ticks)

| Item | Android | Web K | Web A |
|---|---|---|---|
| Time colour | in `0xffa1aab3`, out `0xff70b15c`; sent check `0xff5db050`; error `0xffdb3535` (`ThemeColors.java`) | night: out time rgba(255,255,255,.6), out status #fff (`_chatBubble.scss`) | own meta `#4FAE4EFF` light / `#FFFFFF88` dark (`assets/themes.json`) |
| Floating time on media | bg `0x66000000` | pill height 18 px (time size + .375rem), radius .75rem = 12 px, padding 0 .3125rem, white on `--message-time-background` rgba(0,0,0,.35); inset .1875rem = 3 px (`mixins/_floatingTime.scss`, `base.scss`) | height 1.125rem = 18 px, padding 0 .3125rem 0 .375rem, right/bottom .25rem; in-text meta height 1.25rem, padding 0 .25rem, radius .625rem, bg rgba(#999,.6) (`MessageMeta.scss`) |
| In-text placement | NOT FOUND | float end, inside the last line | float right, margin-right −.375rem, margin-left .4375rem, top .375rem; signature max 16ch; icons .75rem / 1.125rem |

### Reply quote, forward header, link preview

| Item | Android | Web K | Web A |
|---|---|---|---|
| Reply block start | replyStartY 12 dp (+ name height + 1 dp); x +12 dp outgoing, +18 dp incoming (12 if pinned-bottom or media) | block margin 0 8 px .5rem; `.reply` 14 px / 18 px; min-height 42 px (`calc(font × 2 + .875rem)`); content padding 3 px 0, padding-inline-end .375rem, margin-inline-start .5rem; thumb 2rem radius .125rem | padding-block .1875rem, radius 6 px, 14 px (text −.125rem) / line-height 1.125rem, margin-bottom .0625rem; with thumb padding-inline-start .5rem and title indent 2.375rem; thumb 2rem radius .25rem; multi-line clamp 5 lines at 1.0625rem (`EmbeddedMessage.scss`) |
| Bar | width 3 dp, alpha .10 light / .12 dark; pattern emoji 20 dp (`ReplyMessageLine.java`); line colours in `0xff599fd8`, out `0xff6eb969` | width .1875rem = 3 px, bg rgba(peer colour,.1), radius .25rem, hover .2; collapsible max-height = secondary line-height × 3 + 2 px (`_quote.scss`) | bar 3 px; padding-inline-start .5625rem, end .375rem, radius .25rem (`PeerColorWrapper.module.scss`); bg `--accent-background-color` |
| Layout cost | `namesOffset += 20 dp + replyTextSize + replyNameSize` (+5 / +12 extras) | — | — |
| Forward header | height 4 dp + 2 × forward text size; name y 12 dp (or 7 dp + name height + 1 dp); name colours in `0xff3886c7`, out `0xff55ab4f` | NOT FOUND | subheader chip padding .1875rem .4375rem, max 10rem, font −.125rem |
| Link preview | image small 48 dp, margin 10 dp; line 3 dp bar, radius 4 dp (`ChatMessageCell.java` ~13316) | webpage media width 420 × 380 (`mediaSizes.ts`); handhelds 340 × 200 | NOT FOUND |

### Media

| Item | Android | Web K | Web A |
|---|---|---|---|
| Photo / video width | landscape photo/video/GIF: min(parent width, screen height) − 64 dp (−10 with share button); else 70 % of the min side; height = photoWidth + 100 dp; both capped at `getPhotoSize()` 1280 (2560 hi-quality); GIF min height 120 dp; fallback 150 dp square | desktop 420 × 400; handhelds 340 × 340 (`mediaSizes.ts`) | max-height 27rem = 432 px, min-width 12rem = 192 px, min-height 5rem = 80 px; wide media min-width 20rem (14rem mobile) (`media.module.scss`) |
| Photo corner radius | `bubbleRadius − 2` (when > 2) (`ChatMessageCell.java` ~10270) | NOT FOUND | NOT FOUND |
| Album grid | NOT FOUND | desktop width 420, handhelds 340 | internal width 464, min item 100, spacing 0, max 3 per row (last row 4) (`calculateAlbumLayout.ts`); `Album.scss` is aspect-ratio based |
| Story | width min(53 % of screen, 300 dp) at 9:16 | n/a for Zaki | n/a for Zaki |
| Round video | 60 % of the min screen side, inset 2 dp (`roundMessageSize`) | 280 desktop, 240 handhelds | 240; recording size 400 (`ROUND_VIDEO_RECORDING_SIZE`) |
| Document row | doc name 15 sp | row height 54 px; `--max-content-width` 325 px; documentName 240 desktop / 200 handhelds | document margin calc(.5rem − .3125rem) |
| Poll / invoice | NOT FOUND | poll 330 / 240; invoice 320 / 340; extended invoice 420 × 400 | NOT FOUND |

### Sticker and emoji-only

| Client | Value |
|---|---|
| Android | sticker max = 50 % of min(parent width, screen height) (tablet 40 %) |
| Web K | animated and static sticker 200 px desktop / 180 handhelds; emoji sticker 112 px; custom emoji 20 px; emojiStatus 18 px; popup sticker 80 / 68 (`mediaSizes.ts`) |
| Web A | inline sticker 13rem = 208 px desktop / 11rem = 176 px mobile (`config.ts` factors 13 / 11, `mediaDimensions.ts`) |

### Voice message

| Item | Android | Web K | Web A |
|---|---|---|---|
| Waveform bar | width 2 dp, pitch 3 dp (`dpf2(3)`), 5-bit samples 0-31 scaled to half-height 7 × value / 31 dp around the centre, plus 2 dp round caps; row y = (height − 14 dp) / 2 (`SeekBarWaveform.java`) | width 2, margin 2 (pitch 4), height min 4 max 23, rx 1; decoded from at most 63 values (`audio.tsx:90`) | spike width 2, step 4, radius 1, height 23, rest alpha .5 (`waveform.ts`) |
| Waveform width | NOT FOUND | clamp(duration / 60 × max, min, max): min 152 mobile / 190 desktop, max 190 mobile / 256 desktop | bars: min 25 desktop (20 mobile, 16 tiny), max 75 desktop (45 / 40 / 35 mobile); average duration 10 s (`TrackRow.tsx:569`) |
| Play button / row | audio title colours in `0xff4e9ad4`, out `0xff55ab4f` | icon 3rem = 48 px; padding-left 4.5rem (4rem inside a bubble); row height icon + 1rem; unread dot .5rem; progress line 2 px, thumb .75rem (`_audio.scss`) | audio min-width 20rem (17rem mobile); duration .875rem tabular |

### Reactions chips

| Client | Value |
|---|---|
| Android | button height 26 dp, gap 4 dp, width = 8 + 20 + (4 or 6) dp + counter + 8; counter 13 dp; emoji 20 dp; small variant 14 dp (`ReactionsLayoutInBubble.java`) |
| Web K | emoji 1.375rem = 22 px, extra height .5rem so chip is 30 px, radius full, padding 0 .5rem, bg = highlight colour, counter #fff; inline reaction .875rem; hover-reaction button 1.875rem × 1.625rem (`_reaction.scss`) |
| Web A | quick reaction emoji 1.75rem, right −.875rem, bottom −.5rem; swipe translate −2.5rem (`Message.scss`); chip colours light `#ebf3fd` (hover `#c5def9`, own `#c6eab2`), dark `#2b2a35` (hover `#343147`, own `#675CAF`) (`themes.json`) |

### Service pill, date pill, unread divider

| Item | Android | Web K | Web A |
|---|---|---|---|
| Service text | 14 sp (max(16, fontSize) − 2); small 3 less | 15 px, line-height 20 px | 15 px (message size − .0625rem) |
| Pill padding | vertical 7 dp (height = text + 14 dp); horizontal NOT FOUND (only indirect) | 4.5 px × 10 px (`.28125rem .625rem`) | 3 px × 8 px (`.1875rem .5rem`) |
| Pill radius | 11 dp, inner corner 8 dp (small 6 dp, offset 3 dp) | .875rem = 14 px | 15 px |
| Pill colours | text `0xffffffff` | white on `--message-highlighting-color` | white on `--action-message-bg` (text `#ffffff`, media bg `#000000b3` in `_variables.scss`) |
| Max text width | width − 30 dp (− 82 dp with side margin, capped 272 dp) | wrapper padding 0 2rem | contentBox max-width 15rem, padding .5rem .75rem, gap .5rem; root padding-block .125rem (`ActionMessage.module.scss`) |
| Date pill | NOT FOUND | sticky, top `calc(--chat-padding-top + overflow)`, fade .3 s, bold, same pill | sticky, weight 500, line-height 1.25, margin 1rem (mobile .5rem / .75rem), fade .3 s ease, top 1rem + inset (`MessageList.scss`) |
| Unread divider | 40 dp tall, text 14 dp (`ChatUnreadCell.java`) | height 30 px, width 200vw, text 15 px bold, line-height 2.1, primary colour, surface background (`is-first-unread:before`) | NOT FOUND |

### Selection and jump highlight

| Item | Android | Web K | Web A |
|---|---|---|---|
| Checkbox | NOT FOUND | round 1.5rem = 24 px, inset-inline-start 0, bottom .1875rem, shadow `0 0 3px rgba(0,0,0,.4)`; colour #61c642 (day) / primary (night), border #fff | NOT FOUND |
| Selected tint | `0x280a90f0` (`selectedBackground`); in-bubble selected `0xffecf7fd`, out `0xffd9f7c5` | full-width band, fade-in .2 s linear | selected incoming `#e6e6e6`, outgoing `#cbe6b3` (light) |
| Jump highlight | animated progress 1000 ms: full alpha 700 ms then linear fade over the last 300 ms; quote highlight 2500 ms (`ChatMessageCell.java` ~11125-11160, 20595) | `bubbleSelected` keyframes 2 s linear, opacity 0 → 1 at 25 % → 0; band 100vw of `--message-highlighting-color` (default hsla(85.5319,36.9171%,40.402%,.4), derived from the wallpaper) | NOT FOUND |

### Bubble colours

| Theme | Value |
|---|---|
| Android classic light | in `0xffffffff`, out `0xffefffde`, in selected `0xffecf7fd`, out selected `0xffd9f7c5`, text `0xff000000`, in reply line `0xff599fd8`, in-seekbar `0xffe4eaf0` (`ThemeColors.java`) |
| Web K day | primary #3390ec; surface/message #ffffff; out-primary #5CA853; danger #df3f40; text #000; secondary text #707579; green #70b768; background #f4f4f5; border #dfe1e5 (`themeController.ts:130`) |
| Web K night | primary #8774E1; message/surface #212121; danger #ff595a; text #fff; secondary #aaaaaa; background #181818; border #0f0f0f |
| Web K tinted / light | tinted primary #3685FA, message #232E3B, surface #1D2733; light primary #2D7ED5, message #F0F0F0 |
| Web A light / dark | primary #3390EC / #8774E1; background #FFFFFF / #212121; own #E1FFC7 / #766AC8; own selected #d0ffac / #6549d4; secondary #707579 / #AAAAAA (`themes.json`) |
| Avatar gradients (Web K) | red #FF845E → #D45246; orange #FEBB5B → #F68136; violet #B694F9 → #6C61DF; green #9AD164 → #46BA43; cyan #53edd6 → #28c9b7; blue #5CAFFA → #408ACF; pink #FF8AAC → #D95574 (`base.scss`) |

## Behaviour

1. Messages of one sender within a run share corners: only the first keeps the full outer radius on the top, only the last has the tail and the full radius at the bottom; the gap inside a run is small (2 / 6 px), between runs larger.
2. Time and ticks sit at the end of the last text line (inline) or in a dark pill over media; a short last line leaves room for them on the same line.
3. The unread divider is a full-width band at the first unread message; the date and service pills are centred and sticky.
4. A jump to a message highlights it with a tint that fades (Android ≈ 1 s, Web K 2 s).
5. Selection: tapping a message in select mode toggles the round checkbox on the start side.

## NOT FOUND (do not invent)

- Web K outgoing bubble colour (cloud-theme derived at runtime); Android per-theme dark colours.
- Peer / sender name colour palettes (server-driven in all three).
- Android service pill horizontal padding; Android min bubble width; Android group-gap numbers.
- Web A unread divider, checkbox and link-preview numbers.

## Zaki notes

- RTL: the tail, the avatar side, the checkbox side and reply bar swap sides; own messages sit on the start side by the app's own convention to be decided in phase 2 (NOT specified by these files).
- Prices never appear in a bubble for a partner (AGENTS.md rule); this spec says nothing about money content.
- No Latin text on screen: tick marks and time are digits and icons only.
