# 17 - Sounds and haptics

Scope: every bundled sound the three reference clients play for chat and call events, what triggers it, the volume, throttles and loop rules, plus haptic feedback on Android. The audio files are GPL-covered assets: they are NOT to be copied or re-used. This file records measurements (duration, format, tone) only, so that our own sounds can be recorded to a matching spec. Nothing here is a UI string proposal.

How the numbers were obtained: durations, formats and bit rates were read with `ffprobe`; the dominant tone and the length of the audible part were measured by a small script (FFT per 10-50 ms window, audible = above 5 percent of peak). Byte-identical files across clients were found with `md5sum`. All measured values are marked "measured".

## Sources

| Client | File | Contents |
|---|---|---|
| Android | `TMessagesProj/src/main/res/raw/sound_in.wav`, `sound_out.wav` | in-chat incoming / outgoing ticks |
| Android | `TMessagesProj/src/main/res/raw/voip_*.mp3`, `voicechat_*.mp3` | call and group-call sounds (12 files) |
| Android | `TMessagesProj/src/main/java/org/telegram/messenger/NotificationsController.java` | in-chat sound (`:3402-3446`), outgoing sound (`:6002-6040`), system notification sound and vibration (`:4576-4590`, `:4751-4801`) |
| Android | `TMessagesProj/src/main/java/org/telegram/messenger/voip/VoIPService.java` | call sound pool (`:5078-5094`), ringtone and vibration (`:4345-4410`), per-state playback |
| Android | `TMessagesProj/src/main/java/org/telegram/ui/Components/ChatActivityEnterView.java`, `messenger/AndroidUtilities.java` | haptic feedback calls |
| Web K | `public/assets/audio/*.mp3` (14 files) | notification, sent, call and group-call sounds |
| Web K | `src/helpers/audioAssetPlayer.ts` | player: autoplay, loop, volume, throttle, delayed play |
| Web K | `src/lib/uiNotificationsManager.ts`, `src/lib/appImManager.ts`, `src/config/state.ts` | when the sounds fire and their settings |
| Web K | `src/components/call/getAudioAsset.ts`, `src/components/groupCall/getAudioAsset.ts`, `src/lib/calls/*.ts`, `lib/calls/constants.ts` | call sound map and rules |
| Web A | `public/*.mp3` (11 files) | notification and call sounds |
| Web A | `src/util/notifications.tsx`, `src/global/actions/ui/calls.ts`, `src/config.ts`, `src/global/initialState.ts` | notification sound, call sounds |

## Numbers

### Inventory (all measured unless marked)

Android (`res/raw`):

| File | Format | Rate / channels | Duration (s) | Notes (measured) |
|---|---|---|---|---|
| `sound_in.wav` | PCM 16-bit WAV | 44100 Hz, mono | 0.142 | audible about 18 ms starting at 15 ms, peak 0.38 of full scale, centre near 940 Hz; a click, louder than the outgoing tick |
| `sound_out.wav` | PCM 16-bit WAV | 44100 Hz, mono | 0.099 | audible about 16 ms from 0 ms, peak 0.08, tone about 1040 to 1130 Hz |
| `voip_ringback.mp3` | MP3 | 8000 Hz, mono, 8 kbit/s | 6.192 | outgoing-call ring-back, played in a loop |
| `voip_connecting.mp3` | MP3 | 11025 Hz, mono, 16 kbit/s | 3.536 | connecting / reconnecting loop |
| `voip_busy.mp3`, `voip_end.mp3` | MP3 | 8000 Hz, mono, 8 kbit/s | 1.152 each | byte-identical files |
| `voip_failed.mp3` | MP3 | 11025 Hz, mono, 16 kbit/s | 1.092 | failure tone |
| `voip_onallowtalk.mp3` | MP3 | 48000 Hz, stereo, about 119 kbit/s | 1.056 | group call: allowed to speak |
| `voip_recordstart.mp3` | MP3 | 48000 Hz, stereo, about 133 kbit/s | 1.056 | group call: recording started |
| `voicechat_join.mp3` | MP3 | 48000 Hz, stereo, 320 kbit/s | 0.432 | group call: join |
| `voicechat_leave.mp3` | MP3 | 48000 Hz, stereo, 320 kbit/s | 0.216 | group call: leave |
| `voicechat_connecting.mp3` | MP3 | 48000 Hz, stereo, about 151 kbit/s | 3.480 | group call connecting loop |

Web K (`public/assets/audio`):

| File | Format | Rate / channels | Duration (s) | Notes |
|---|---|---|---|---|
| `notification.mp3` | MP3 | 44100 Hz, stereo, about 41 kbit/s | 2.038 | measured: two-note chime, first about 390 Hz for 0.1 s then about 523 Hz for about 1 s, audible about 1.06 s, peak 0.50; byte-identical to the Web A file |
| `message_sent.mp3` | MP3 | 44100 Hz, stereo, 320 kbit/s | 0.104 | measured: audible about 16 ms around 30 ms, peak 0.08, tone about 1050 Hz; a tick close to Android `sound_out` |
| `call_incoming.mp3` | MP3 | 44100 Hz, stereo, 192 kbit/s | 2.064 | looped as the incoming ring |
| `call_outgoing.mp3` | MP3 | 44100 Hz, stereo, 192 kbit/s | 2.743 | looped as ring-back; byte-identical to Web A `call_ringing.mp3` |
| `call_connect.mp3` | MP3 | 44100 Hz, stereo, 192 kbit/s | 1.123 | |
| `call_end.mp3` | MP3 | 44100 Hz, stereo, 192 kbit/s | 1.045 | |
| `call_busy.mp3` | MP3 | 44100 Hz, stereo, 192 kbit/s | 3.553 | |
| `voip_connecting.mp3`, `voip_failed.mp3`, `voip_onallowtalk.mp3`, `voip_recordstart.mp3` | as Android | as Android | 3.536 / 1.092 / 1.056 / 1.056 | byte-identical to the Android files |
| `group_call_connect.mp3`, `group_call_start.mp3`, `group_call_end.mp3` | as Android `voicechat_connecting`, `voicechat_join`, `voicechat_leave` | | 3.480 / 0.432 / 0.216 | byte-identical to the Android files |

Web A (`public`): `notification.mp3` (= Web K, 2.038 s), `call_incoming.mp3` (2.064), `call_ringing.mp3` (2.743), `call_connect.mp3` (1.123), `call_end.mp3` (1.045), `call_busy.mp3` (3.553), `voicechat_join.mp3` (0.432), `voicechat_leave.mp3` (0.216), `voicechat_connecting.mp3` (3.480), `voicechat_onallowtalk.mp3` (1.056), `voicechat_recordstart.mp3` (1.056). The call files match Web K by md5; the voice-chat files match the Android ones.

The three clients therefore share one set of recordings; the two message ticks (Android `sound_in` and `sound_out`, Web K `message_sent`) and Web K's `notification.mp3` are the only chat sounds; the rest are call sounds. There is no Web A tick for sending.

### Event to sound, per client

| Event | Android | Web K | Web A | source refs |
|---|---|---|---|---|
| Message arrives in the open chat (screen on) | `sound_in` | NOT FOUND as a separate sound; the general notification chime when sound is enabled | the notification chime when the notification is shown (or at once when web notifications are off) | Android `NotificationsController.java:1252-1256`; Web K `uiNotificationsManager.ts:962-963`; Web A `notifications.tsx:352,445` |
| Message arrives in another chat | system notification sound (`Settings.System.DEFAULT_NOTIFICATION_URI`) or the chat's chosen sound | `notification.mp3` | `notification.mp3` | Android `NotificationsController.java:4760-4782`; Web K `uiNotificationsManager.ts:1090`; Web A `notifications.tsx:105` |
| I send a message (confirmed) | `sound_out` unless the message is silent | `message_sent.mp3` | none | Android `ChatActivity.java:23813-23815`; Web K `appImManager.ts:878-897`; Web A NOT FOUND |
| Incoming call | system ringtone, looping (the default ringtone, or the account or chat custom one) | `call_incoming.mp3`, loop | `call_incoming.mp3`, loop | Android `VoIPService.java:4345-4380`; Web K `callsController.ts:606-611`; Web A `calls.ts:75-76` |
| Outgoing call ringing | `voip_ringback`, loop | `call_outgoing.mp3`, loop | `call_ringing.mp3`, loop | Android `VoIPService.java:2152`; Web K `callsController.ts:606-611`; Web A `calls.ts:77-78` |
| Call connecting / reconnecting | `voip_connecting`, loop | `voip_connecting.mp3`, loop (only after the call had connected once) | `voicechat_connecting.mp3`, loop (group) | Android `VoIPService.java:3831`; Web K `callsController.ts:618-623`; Web A `calls.ts:68-69` |
| Call connected (key exchange) | NOT FOUND as a separate chime | `call_connect.mp3` once | `call_connect.mp3` | Web K `callsController.ts:612-614`; Web A `calls.ts:73` |
| Call ended | `voip_end` | `call_end.mp3` | `call_end.mp3` | Android `VoIPService.java:5859`; Web K `callsController.ts:603` |
| Busy | `voip_busy`, loop flag set | `call_busy.mp3` | `call_busy.mp3` | Android `VoIPService.java:2070`; Web K `callsController.ts:603` |
| Call failed | `voip_failed` once | `voip_failed.mp3` | NOT FOUND | Android `VoIPService.java:5725`; Web K `callsController.ts:595` |
| Group call join / leave | `voicechat_join` / `voicechat_leave` (leave delayed 100 ms) | `group_call_start.mp3` / `group_call_end.mp3` | `voicechat_join` / `voicechat_leave` | Android `VoIPService.java:3822,5861`; Web K `groupCallsController.ts:274,444`; Web A `calls.ts:67,70` |
| Group call connecting | `voicechat_connecting`, loop | `group_call_connect.mp3`, loop, starts 2500 ms after the request | `voicechat_connecting.mp3`, loop | Android `VoIPService.java:3573`; Web K `groupCallsController.ts:326`; Web A `calls.ts:68-69` |
| Allowed to speak / recording started | `voip_onallowtalk`, `voip_recordstart` at volume 0.5 | `voip_onallowtalk.mp3` | `voicechat_onallowtalk.mp3`, `voicechat_recordstart.mp3` | Android `VoIPService.java:5806,5810`; Web K `allowedToSpeakCue.ts:9`; Web A `calls.ts:71` |

### Volume, stream, throttle

| Property | Android | Web K | Web A | source refs |
|---|---|---|---|---|
| In-chat ticks | `SoundPool` of 3 voices on the system stream, volume 1.0 left and right, priority 1, no loop, rate 1.0 | message tick at volume 0.2 | none | Android `NotificationsController.java:3426-3430,6020`; Web K `appImManager.ts:897` |
| Notification chime volume | system notification volume | setting 0 to 1, default 0.5 | setting 0 to 10 divided by 10, default 5 (so 0.5) | Web K `config/state.ts:546`; Web A `notifications.tsx:111-114`, `config.ts:284`, `initialState.ts:332` |
| Chime default on / off | system | OFF by default (`sound: false`), on only when the user enables it and volume is above 0 | on | Web K `config/state.ts:541`, `uiNotificationsManager.ts:962`; Web A `initialState.ts:332` |
| Sent-message tick default | on (`EnableInChatSound` true) | on (`sentMessageSound: true`) | none | Android `NotificationsController.java:209`; Web K `config/state.ts:544` |
| Throttle: incoming tick | 500 ms window is coded, but the timestamp is never assigned, so it never throttles (dead code) | n/a | n/a | Android `NotificationsController.java:152,3421` |
| Throttle: outgoing tick | 100 ms between plays | 300 ms (and only in the focused tab, see below) | n/a | Android `NotificationsController.java:6015-6018`; Web K `appImManager.ts:897` |
| Throttle: chime | none found | 1000 ms, same options only | 1000 ms debounce that fires on the first call; the same message id is not replayed for 3 s | Web K `uiNotificationsManager.ts:1091`; Web A `notifications.tsx:103,135` |
| Call ringing volume | stream ring (stream voice-call when a headset is plugged) | 1.0; 0.3 when another call is active (call waiting) | element default 1.0 | Android `VoIPService.java:4366`; Web K `callsController.ts:525,608-611`, `constants.ts:58` |
| Call sound pool | one voice on the voice-call stream | one `<audio>` element per player | one `<audio>` per sound | Android `VoIPService.java:5083`; Web K `audioAssetPlayer.ts:23-43` |
| Incoming ring timeout | NOT FOUND | request timeout 45 s | NOT FOUND | Web K `constants.ts:33` |

### Vibration and haptics (Android)

| Case | Value | source refs |
|---|---|---|
| Incoming call ring vibration | pattern: wait 0, vibrate 700 ms, pause 500 ms, repeating; the short setting halves 700, the long setting doubles it; off or "only on silent" are separate settings | `VoIPService.java:4396-4408` |
| Message notification vibration | off `{0,0}`; short `{0,100,0,100}` (two 100 ms pulses); default uses the system default; long `{0,1000}` | `NotificationsController.java:4786-4801` |
| In-app (app open) toggles | `EnableInAppSounds` and `EnableInAppVibrate`, both default true | `NotificationsController.java:4581-4584` |
| Composer haptics (key tap type) | mode switch between voice and video or dictation, voice-delete, lock transition of the recording, bot-commands button, send-as picker | `ChatActivityEnterView.java:2743,4543,6362,7016,7212,6706` |
| Cursor and generic tick | key-tap type with the "ignore view setting" flag | `AndroidUtilities.java:6577-6591` |

## Behaviour

- **Incoming tick is only for the open chat.** The in-chat sound is played while a chat is open and the screen is on, instead of a system notification (`NotificationsController.java:1252-1256`); it is skipped when the in-chat sound switch is off, when a voice message is being recorded, when the phone is on silent, and when the open chat is muted (`:3403-3420`).
- **Outgoing tick is played when the server confirms the send**, not when the button is pressed (`ChatActivity.java:23813-23815`), and skipped for silent messages and when recording or on silent (`NotificationsController.java:6003-6010`).
- **Web K gates the sent tick by tab.** It plays only in the tab that has been idle the shortest (or the only one), so two open tabs do not both tick (`appImManager.ts:888-898`).
- **Web K chime needs two things**: the sound switch (off by default) and a volume above zero (`uiNotificationsManager.ts:962`). The test button in settings plays the same chime through the same one-second throttle (`:1090-1091`).
- **Web A chime is de-duplicated by message id** for 3 seconds and debounced to one play per second (first call wins), and is skipped for silent chats, silent messages and reactions (`notifications.tsx:103-135,347-352,441-446`).
- **Calls loop what must loop.** Android sets the loop flag to forever for ring-back, connecting, busy and group connecting, and plays the failed, end, join, leave, allow-talk and record-start sounds once (`VoIPService.java:2070,2152,3573,3831,5725,5806-5861`). Web K loops incoming, outgoing, reconnecting and group connecting, and plays connect, end, busy and failed once (`callsController.ts:595-623`).
- **Reconnect tone only after a first connection.** Web K plays the reconnect loop only if the call had connected at least once, because the one-shot connect chime restarts every 1.1 s under a loop (`callsController.ts:615-623`).
- **A second call rings softly.** Web K plays the incoming ring at 0.3 of volume when another call or live stream is already active (`callsController.ts:608-611`, `constants.ts:58`).
- **The system, not the app, owns the incoming-message sound on Android.** No message-notification recording is bundled; the app uses the phone's default notification sound unless the user picked another (`NotificationsController.java:4760-4782`).
- **Autoplay unlock (web).** Web A plays each sound once, muted at volume 0.0001 from a silent source, after a user gesture so Safari allows later sounds (`calls.ts:40-56`). Web K's player creates and primes one audio element (`audioAssetPlayer.ts:66-78`).
- **Haptics are a short key-tap, not a long buzz**, except the call ring and the long notification setting.

## Open questions / NOT FOUND

- Sounds for message delete, pin, reaction, mention, scroll to bottom, voice-recording start and stop, voice-message play and pause, and send-failure: no bundled sound for any of these in any of the three clients (the Android `raw` folder holds only the files listed above plus animations, shaders and scripts).
- Web K in-chat incoming tick: no separate file; the behaviour when the chat is already open and focused was not traced (the chime path has a `noSound` flag whose callers were not followed).
- Web A sent-message sound: none found in `util/` and `global/actions/`.
- Web A call-failed sound and call-connect chime for one-to-one calls: Web A holds a connect file but the one-to-one call path was not traced.
- The Android incoming-ring timeout and the Web A ring timeout: not found.
- Exact waveform, envelope or musical note of any file other than the dominant frequencies above: not measured; for our own sounds record to the duration, loudness class (tick = very short, quiet; chime = about 1 s, two notes) and format rather than to the waveform.
- Android system notification default sound and ringtone: provided by the phone, not by the repository; no value.
