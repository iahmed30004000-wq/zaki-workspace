# The glass of the Flutter app

The owner, 13/12/2026: «بدنا شكل خرافي، وموضوع الزجاجي ركّز عليه». Every floating thing of a screen is ONE material, a frosted piece of glass over
what scrolls behind it: the conversation's header and its round buttons, the composer, the button that jumps to the newest message, the strip of
folders, the bar at the bottom, the floating «new» button. Nothing else is glass: lists, rows, bubbles and pages stay flat (D1's «lists, not cards»).

Code: `flutter_app/lib/src/theme/glass.dart`. Proof: `flutter_app/test/glass_test.dart`. Pictures: `flutter_app/test/golden/glass_mocks_test.dart`.

## What it is made of — the theme's tokens only

| Layer | Token | How |
|---|---|---|
| The frost | — | the backdrop blurred, sigma 18 |
| The tint | `surface-1` | at the alpha the words need (below) |
| The sheen | `fx-glass-edge` | from the top, fading out by the middle (8% dark, 42% light) |
| The rim | `fx-glass-edge` → `border` → `fx-glass-glow` | a 1 px line: the edge's light at the top, the hairline down the sides, the warm glow at the bottom |
| The depth | `shadow-card` | D1's one soft shadow level, drawn OUTSIDE the shape only, as CSS draws it (under clear glass a shadow would darken the glass) |
| The accent glass | `accent`, `accent-fg` | the primary round button (the mic, send, «new»): the accent with the same sheen and rim |

`fx-glass-edge`, `fx-glass-glow` and `shadow-card` reach the phone through the generator (`src/lib/themes/flutter.ts` → `palettes.g.dart`), like
every colour: no hex value is written in a screen.

## Words on glass are always readable

A piece of glass is as clear as the theme allows and never clearer:

- with **words** (the header's name, the composer's hint, the call chip), the text and the quiet text keep **4.5:1**;
- with **icons only** (the round buttons, the call pill), the text colour and the accent keep **3:1** (WCAG's contrast for what is not text), so
  those pieces are clearer glass.

«Whatever is behind it» is proven, not sampled: a backdrop is a mix of channels between black and white, and the glass's luminance grows with each
channel, so every backdrop — a photo, a bubble, the wallpaper — lands between the glass over black and the glass over white; the worst contrast is
one of those two ends (or 1:1 when the text's own luminance lies between them, which the alpha is raised to avoid). `glassTintAlpha` raises the
theme's base alpha (56% dark, 40% light) a step at a time until the contrast holds; `test/glass_test.dart` checks it in all eight themes and checks
the bound itself against 400 random backdrops and the theme's own colours.

| Theme | Words | Icons only |
|---|---|---|
| ليل | 83% | 80% |
| نهار | 68% | 46% |
| إسلامي ملحمي | 87% | 77% |
| ساحل النيون | 87% | 72% |
| سماء | 77% | 52% |
| ليل أزرق | 92% | 82% |
| تيليجرام ليلي | 93% | 84% |
| تيليجرام نهاري | 73% | 48% |

On a dark theme the glass stays dense: a light word over a white photo needs it. What makes it read as glass there is the frost, the sheen and the
rim, as on the phones that made the look famous.

**A chosen tab is solid.** The chosen folder, tab or place of the bar is the accent at 15% with the accent on it (Kotlin's `PillTab`). Laid on
glass, the accent over its own 15% does not keep 4.5:1 against whatever may pass behind in any of the eight themes, so the chosen capsule is solid —
the 15% laid on surface-1, the glass's own tint (`selectionOn`) — and keeps 4.8:1 or more, in the accent, in all eight themes. The Material scheme's
`secondaryContainer` is the same capsule on the page, so no chosen chip is ever the gold of `accent-2`.

## The pieces

- `Glass` — any shape: a rounded rectangle, a pill, a circle; `tone` clear, accent, danger or ok (the accent, the danger and the ok are solid, with
  their own text colour on them; the ok is «ردّ» of a ring); `content` words or icons.
- `GlassButton` — the round button of the bars: 44 (46 for the mic, 56 for «new»), an icon, a label that a screen reader says and a long press shows,
  an icon colour (the call buttons are the accent), an optional count on its starting corner.
- `GlassPill` — a pill holding a row: the picture and the name; the call buttons sharing one pill; the folders.
- `PillIcon` — an icon inside a pill, without a glass of its own: a 40 target, the pill's 2 points around it take no tap. ⚠️ Under the 44 of a
  round button. 🔧 Pills 48 high with 44 icons, every screen with a pill in one step of its own.
- `CountBadge` — the count of a tab or of the jump button (the Kotlin app's `CountPill`): «99+» past 99, «9+» on the bar.
- `GlassTabStrip` / `GlassTab` — the folders of the chat list in ONE glass pill (Kotlin's `PillStrip`): tabs 40 high, a count beside the name,
  sideways scrolling when they do not fit (`glass_tabs.dart`).
- `GlassTabBar` — the floating bar of the shell (Kotlin's `FloatingTabBar`): 12 from the sides, 8 above the system's bar, at most 448 wide; places
  48 high with the icon over the name; what scrolls passes behind it.
- The call screen (`call_screen.dart`) uses the same pieces over the people's tiles: the way back and a pill with the call's name and state at the
  top; at the bottom each control its own round `GlassButton` of 56, the accent when on (the microphone, the camera, the loudspeaker), and «اطلع»
  64 in the danger tone; the host's «إنهاء للكل» a pill in the danger tone. A notice there is solid `surface-2`, never glass: its warning colour was
  not measured on glass.
- The door (`door.dart`): the sign-in's and the onboarding's form on ONE clear `Glass` card (radius 16, padding 20) over the theme's stars. Only
  the text and the quiet text are written on it — the labels stay quiet when a field is focused — and a refusal is a solid `surface-2` note.
- The ring (`call_ring_view.dart`): a private call is a solid `surface` page (the caller's picture with two soft rings in `ok`, the words, then
  «رفض» in the danger tone and «ردّ» in the ok tone as 72 round `GlassButton`s with their word under them); any other call is a clear `Glass` card
  at the top, 12 from the sides and at most 448 wide, with the same two buttons at 44. The two tones keep 3:1 for their icons in all eight themes.
- «اليوم» (`today_hero.dart`): the app's only glass over a picture. In «ليل» and «نهار» ONE clear `Glass` panel (radius 12, padding 16×12)
  sits 12 from the card's sides over the last 56 points of the dusk scene, and only the text and the quiet text are written on it; the ribbon, the
  priority capsule and the two buttons are solid, their colours measured on their own fill. The flat themes have no picture and no glass.
  «مهمة جديدة» is a 56 accent `GlassButton` at the bottom end, as the chat list's «جديد»; both stand in the bar's frame's floating place
  (`NavShell`), so a toast floats above them (step 7h).
- «مهامي» (`my_work_screen.dart`): the chat list's head — the title, ONE `GlassPill` with the filter and the search, the search as a glass
  field, the six tabs in a `GlassTabStrip` floating over the rows; its notes are solid `surface-2`.
- One task (`task_screen.dart`): the conversation's head (`GlassPageHead`, `theme/glass_head.dart`, shared by the pages opened from another) —
  the way back, ONE glass pill with the key and the board, «ذكّرني» — floating over
  the page (`GlassHeadedPage`, `theme/glass_page.dart`: the head outside the list, so the stretch past the end never moves it, and a PINNED empty
  room of its height inside it, so what the page brings into sight stops below the head); the comment box is the conversation's composer (a glass pill and the
  round accent send button) riding on the keyboard. Everything coloured on the page is solid: the status, the priority and the day on
  `surface-2` capsules (5:1 or more), «إكمال» the accent with its own text, the comments `bubble-in` bubbles.
- «المشاريع» (`projects_screen.dart`): the chat list's head — the title with its space, ONE `GlassPill` with the filter and the search, the
  search as a glass field in the title's place with the way back kept before it (`GlassSearchPill`, `filters/glass_search.dart`, shared with «مهامي»); the rows are solid, the states on `surface-2`
  capsules (`StateCapsule`, 4.5:1 or more in all eight themes); «مشروع جديد» a 56 accent `GlassButton` at the bottom end.
- One project and one board (`project_screen.dart`, `board_screen.dart`): the task page's head, floating over the project's page with
  `GlassHeadedPage` (one page from its loading note on, so nothing is ever drawn under the head); the tabs in a `GlassTabStrip`; «إضافة عمود» a
  round `GlassButton`. The board's lanes are solid `surface-2` and its cards solid `surface-1` with the theme's one soft shadow (`cardShadow`):
  never glass behind a card's words, a day or a count. A lane's count is the site's accent `CountBadge`, which keeps its own text on it.
- The lists' head (`GlassListHead`, `theme/glass_head.dart`, step 7d): the way back in round glass when the list was opened from another
  page, the title (with its space after a dot), and ONE `GlassPill` with the list's own buttons; while the list is searched
  (`GlassListSearch`, `filters/glass_search.dart`) the `GlassSearchPill` takes the title's and the pill's place and the way back stays.
  The library, the notifications, «مهامي» and «المشاريع» use it; «المزيد», a place of the bar, uses it with no pill and no way back —
  except when the chat list's «⋮» opened it on top of the list (decided as Material's bar decided it: a page under it in its own navigator) —
  so its title stands where the other places' titles stand. The four places' titles grow with the phone's letters only as far as Material's
  bar let its title (`GlassSpec.titleScale`, 1.34), so they keep one size on one line whatever the letters. A list's title takes up to three
  lines before «…», breaking between its words, with the round buttons on its first line (the search opens without moving them), and 6
  points from the pill: a title that would touch the pill takes one more line instead, because a title touching the glass reads as cut
  («مكتبة مساحة» and «العمل» on a phone 360 wide, the golden `library_360`). No run of it is broken: the title is drawn a little smaller
  until the widest run the text engine cannot break fits whole, measured on the spans it is drawn from and in bold when the phone asks for
  bold letters (`GlassListHead.wordsFit`: «الإشعارات» beside a pill of three on a phone 320 wide; a space's name breaks at its hyphens and
  never at a no-break space). For a space's name the title goes no smaller than three quarters of the size the person's letters give it
  (`GlassListHead.minFit`), so a reader of large letters never gets less than the usual size: a name longer than the line is broken there,
  the title's own words never are. Measured with the real fonts in `test/golden/head_fit_test.dart`. «رفع ملف» is a 56 accent `GlassButton` in the page's floating place, so a toast floats above it and it stays where it is (step 7g); it comes in
  whole and at once when the phone asks for less motion (`floatingMotion`).
- The pages opened from «المزيد» (step 7e) keep their Scaffold, body, refresh and floating button and swap only Material's bar for a glass
  head: `GlassHeadBar` (`theme/glass_head.dart`) holds `GlassListHead` on a list and `GlassPageHead` on one thing opened from a list, in the
  app bar's slot. A page head's own buttons are round glass after its pill; a menu opens at its button (`showMenuAt`, the customer's «⋯»);
  a button that cannot be pressed is clear glass, the accent only while it can (the document's «حفظ»: clear while nothing changed and while
  a save is on its way). Every «new» button is a round accent `GlassButton` of `GlassSpec.fab` (56, Material's floating button) in the
  page's floating place, with `floatingMotion`. The title of both heads is a heading that names the page (`namesPage`), as Material's bar
  marked its own, and the status bar's icons follow the theme from the app's root (`statusBarOf`), as Material's bar set them.
- The conversation's other heads (step 7f) take the glass header's place, so the messages pass under them too: while messages are picked,
  `ConversationSelectionHead` — the way out in round glass, the count in one `Glass` pill, forward, copy and delete in one `GlassPill` in
  the glass's text colour (the danger colour is under 3:1 on glass in five themes; deleting asks first in it); while the chat is searched,
  `ConversationSearchHead` — the way out in round glass and the field in a glass pill 44 high that grows with large letters. The picture
  viewer has no bar: the way out in round glass and the picture's place in a glass pill over the picture, the status bar's icons light
  (`statusBarOverPicture`) on a flat band of the scrim at 60%, only as tall as the status bar (`MediaViewer.statusScrim`), so they keep
  4.5:1 over a white picture in all eight themes. Each names the page as Material's bar did (`namesPage`).
- «المزيد» (`home_screen.dart`): the person on a solid accent card, the accent's own text on it; its initial's disc and its job's capsule
  are that text colour at a tenth (`MoreLook.capsule`), so the words on them keep 4.5:1 in all eight themes. The rows are solid. The
  initial keeps the size of its disc whatever the letters (a picture does not grow either) and is silent to a screen reader, as on «حسابي»;
  the @name and the job take what they need, and the job goes under the @name when both do not fit.
- A warning and its fix (`WarnFixNote`, `work_widgets.dart`): ONE solid note, a tenth of the warning colour over `surface`, the warning in
  `fg`, the fix in `fgMuted`, the warning's sign in `warn` (4.5:1 and 3:1 in all eight themes) — never glass. The signs are drawn, and a
  screen reader says them («تنبيه», «الحل»), each line read as one.
- «حسابي» (`account_screen.dart`): the task page's head over `GlassHeadedPage`; everything under it solid.
- A sheet of the four places is never under the bar: it opens over the whole app (`useRootNavigator: true`), so it measures the real
  screen — the keyboard and the phone's own bar — and never the floating bar's room. A popup that still opens on the places' own navigator
  (a menu, a dialog, a list that drops down) makes the bar step aside: neither drawn nor touchable (`PopupWatch`), its room kept.
- What floats but is not glass (step 7g): a dialog, a menu and the toast are solid, as the site draws them, from the theme alone
  (`materialThemeOf`: `dialogTheme`, `popupMenuTheme`, `snackBarTheme`). Their words are what is read, and they stand over anything — the
  dimmed page, a busy list, a picture — where glass cannot promise 4.5:1.
  - A dialog: surface-1, 12 round, with the muted ring (the border alone is under 2:1 against surface-1), over the scrim at 60%; the whole
    width but 16 on each side, up to 448; its title in the headings face at 16 with the site's gap between words, its words fg-muted.
    Material's own pickers keep their own size: every `showDatePicker` and `showDateRangePicker` passes `builder: keepPickerSize`.
  - A menu: surface-1, 12 round with the border, 4 around its lines, under the button that opened it (`showMenuAt` too); a line is 14 on a
    line of 20 at the body's weight (`labelTextStyle`: Material 3 reads no other), and a line that deletes is in the danger colour
    (`dangerMenuItem`).
  - The toast: a floating pill 16 round, 16 from the sides; the text colour with the page's colour on it on a light theme, surface-2 with the
    text colour on a dark one (`toastOf`: 4.5:1 or more in all eight themes, held by `test/floating_test.dart`; 11.6:1 at the lowest today).
    On the four places of the bar the place's round button stands in the bar's frame (`NavShell`), where the app's one messenger shows
    every toast: it floats above that button and above the bar, whichever page said it. With no room above the button for a toast of two
    lines (a phone lying down, the keyboard up) the button steps aside until the keyboard goes (step 7h and its review).

## Settings of the phone

- **High contrast** (the system's setting): the glass is solid `surface-1`, with no blur and no sheen.
- **Remove animations** (reduced motion): nothing moves — a press does not shrink a button or a place of the bar (150 ms otherwise). The glass itself stays: it is not a
  movement, and a phone set to «no animations» for speed must still see the look the owner asked for.
- **Direction**: the light comes from the top, so a piece is the same in RTL and LTR; the places of the pieces follow the Kotlin app (back at the right).

⚠️ A blur costs the phone's graphics: four pieces on one screen are fine on a recent phone, an old one may stutter while scrolling.
🔧 The blur is one widget (`BackdropFilter` in `Glass`); if a real phone stutters, the fix is to share one backdrop for the screen
(`BackdropGroup`) or to switch the frost off for that phone — the tint alone still reads as glass. «مش مفحوص على جوال حقيقي».
