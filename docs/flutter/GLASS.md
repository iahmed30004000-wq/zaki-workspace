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

## The pieces

- `Glass` — any shape: a rounded rectangle, a pill, a circle; `tone` clear or accent; `content` words or icons.
- `GlassButton` — the round button of the bars: 44 (46 for the mic, 56 for «new»), an icon, a label that a screen reader says and a long press shows,
  an icon colour (the call buttons are the accent), an optional count on its starting corner.
- `GlassPill` — a pill holding a row: the picture and the name; the call buttons sharing one pill; the folders.
- `PillIcon` — an icon inside a pill, the same 44 target without a glass of its own.
- `CountBadge` — the count of a tab or of the jump button (the Kotlin app's `CountPill`).

## Settings of the phone

- **High contrast** (the system's setting): the glass is solid `surface-1`, with no blur and no sheen.
- **Remove animations** (reduced motion): nothing moves — a press does not shrink the button (150 ms otherwise). The glass itself stays: it is not a
  movement, and a phone set to «no animations» for speed must still see the look the owner asked for.
- **Direction**: the light comes from the top, so a piece is the same in RTL and LTR; the places of the pieces follow the Kotlin app (back at the right).

⚠️ A blur costs the phone's graphics: four pieces on one screen are fine on a recent phone, an old one may stutter while scrolling.
🔧 The blur is one widget (`BackdropFilter` in `Glass`); if a real phone stutters, the fix is to share one backdrop for the screen
(`BackdropGroup`) or to switch the frost off for that phone — the tint alone still reads as glass. «مش مفحوص على جوال حقيقي».
