# Brand and decoration assets — origin and licences

Everything in `public/brand/`, `public/fonts/` and `public/icons/` is listed here (and the Apple icon and the favicon in
`src/app/`, the owner's approved logo in `docs/brand/`, and the launcher icons and the launch screen logo of `flutter_app/`). A file that is not listed does not belong in the repository (the repository is public).

| File | What it is | Origin / licence |
|---|---|---|
| `brand/decor/islamic-epic.{rosette,corner,skyline}.webp` | Geometric ornament masks for the "إسلامي ملحمي" theme (white on transparent, tinted by the theme colour in CSS) | The owner's own artwork, made for the OMS and copied from `MKory18/Zaki-ai-CRM` (`public/brand/decor`). Geometry and architecture only: no calligraphy, no text, no people. No third-party material. |
| `brand/decor/neon-coast.{door,door-tall,strip}.webp` | Opaque backgrounds for the "ساحل النيون" theme: a night coast road with neon light (wide, tall and a thin strip) | The owner's own image generations for the OMS (copied from the same place). Original work: not taken from any game or film, no logo, no text. |
| `brand/hero/workspace-dusk.svg` | The picture behind «المهمّة الجاية» on «اليوم» (the "ليل" and "نهار" themes): a dusk scene with the star on the horizon, a road leading to it and three task cards, drawn as a vector, about 3 KB | The project's own original drawing, made for Zaki Workspace: no photograph, no third-party material. |
| `sounds/ring.mp3` | The ring of a call, heard by the person being rung and by the caller until somebody answers (a short chirp that loops with a pause), 20 KB mono mp3 | «Modern Ringtone [Chirptone]» by Zane Little Music, **CC0** (public domain dedication), https://opengameart.org/content/modern-ringtone-chirptone. Modified: converted from WAV to a mono mp3. The same file is copied to `flutter_app/assets/sounds/ring.mp3` for the Windows program's ring (`tests/windows-stays-by-the-clock.test.ts` pins that the two are the same bytes). |
| `sounds/sent.mp3`, `sounds/received.mp3` | The chat's two soft pops: a message of mine went / somebody else's arrived (the second one twice when it mentions me); about 1 KB each, mono mp3 | «pop2» and «pop6» from «Pop sounds» by cogitollc, **CC0** (public domain dedication), https://opengameart.org/content/pop-sounds. Modified: converted from OGG to mono mp3. The phone app carries the same two files (`flutter_app/assets/sounds/`). |
| `fonts/zaki-digits-{400,500,600,700}.woff2` | "Zaki Digits": the ten Arabic-Indic digits (٠-٩) of IBM Plex Sans Arabic at four weights, also mapped to 0-9, about 1 KB each. Drawn in place of 0-9 when a person picks «الأرقام: ١٢٣» (src/lib/digits.ts) | A Modified Version of IBM Plex Sans Arabic, SIL OFL 1.1 (Copyright 2017 IBM Corp., Reserved Font Name "Plex", so it is renamed); text in `fonts/zaki-digits-OFL.txt`. Built by `scripts/make-digits-fonts.py`. |
| `fonts/reem-kufi-var.woff2` | Reem Kufi (variable, Arabic subset) for the Islamic themes' headings | SIL Open Font License 1.1, text in `fonts/reem-kufi-OFL.txt`. The Reserved Font Name is "Josefin Sans": keep the name "Reem Kufi" and do not rename the font. |
| `docs/brand/zaki-team-logo-1024.png` (outside `public/`, never served) | The approved logo of «Zaki Team»: a white dolphin with a paper plane on a blue field, a 1024x1024 full square, opaque PNG, 927 KB. The one source of the logo and of every icon below: `scripts/make-icons.mjs` cuts them from it | The owner's own logo for his own product, approved by him on 2026-12-13 (it replaces the first picture he supplied on 2026-12-06, an older render of the same dolphin); nothing of a third party's is known to be in it. Kept exactly as he approved it. |
| `brand/logo/zaki-team-512.webp` | The logo the site draws: the mark in the top bar, the side menu and the sign-in door, a 512x512 full square, lossless WebP, 174 KB | Cut from `docs/brand/zaki-team-logo-1024.png` by `scripts/make-icons.mjs`: only resized, pixel for pixel the approved picture at that size, never redrawn or recoloured. |
| `icons/icon-192.png`, `icons/icon-512.png` (in `public/`) | The app icon for "any" use (the web app manifest): the logo at that size | Cut from `docs/brand/zaki-team-logo-1024.png` by `scripts/make-icons.mjs`, only resized. |
| `icons/icon-maskable-512.png` (in `public/`) | The maskable app icon. The tip of the dolphin's tail reaches just past the 80% safe zone a round or squircle mask keeps, so here the logo is set a little smaller (484 of 512, a pixel to spare inside the circle), exactly in the middle, and its field is carried to the edges by repeating the logo's own edge pixels: nothing redrawn, no colour added | Same as above. |
| `src/app/apple-icon.png`, `src/app/icon.png` (served by Next at `/apple-icon.png` and `/icon.png`, outside `public/`) | The iPhone home-screen icon (180x180, fitted inside the same circle as the maskable one: the rule this repository's test held before the approved logo, not iOS's, which only rounds the corners and never reaches the dolphin. ⚠️ So the iPhone shows the logo about 7% smaller than it could. 🔧 The owner's word to show it whole: the kind «apple» takes the whole logo in `scripts/make-icons.mjs`) and the favicon of the tab (512x512, the whole logo), opaque | Same as above. |
| `flutter_app/android/app/src/main/res/mipmap-*/ic_launcher.png` | The plain launcher icon of the Flutter app, five densities: the whole logo. No phone that can install the app shows it (the floor is Android 8, which takes the adaptive icon below); Flutter's template keeps it | Same as above. |
| `flutter_app/android/app/src/main/res/mipmap-*/ic_launcher_foreground.png` (named by `mipmap-anydpi-v26/ic_launcher.xml`) | The layer of the adaptive launcher icon (Android 8 and later, so every phone the app installs on), five densities: 108dp, of which a launcher always shows the middle circle of 66dp, so the logo is set smaller in the same way as the maskable icon | Same as above. The colour under it (`values/colors.xml`, `ic_launcher_background`, the average of the logo's own edges) is written by the same script. |
| `flutter_app/android/app/src/main/res/drawable-*/splash_logo.png` | The logo on the app's launch screen before Android 12 (`drawable/launch_background.xml`), five densities of 112dp: the whole logo with the site's rounded corners (22%) on the default theme's colour, `#050F1F` | Same as above: only resized; the corners are the launch screen's colour. From Android 12 the system shows the launcher icon on that colour instead (`values-v31`, `values-night-v31`). |
| `flutter_app/assets/brand/logo-192.png` | The logo inside the Flutter app: its sign-in door draws it at 56 (192x192, sharp up to a density of 3.4) | Same as above. |
| `flutter_app/assets/brand/dusk.png` | The dusk scene behind «المهمّة الجاية» on «اليوم» inside the Flutter app («ليل» and «نهار», as on the site): `brand/hero/workspace-dusk.svg` rasterised at 1600x800 by `scripts/make-flutter-art.mjs` (the app cannot draw an SVG), about 24 KB | The project's own original drawing (the row of `brand/hero/workspace-dusk.svg`), not redrawn or recoloured. |

IBM Plex Sans Arabic (the body font) and Lalezar (the wordmark «ذكي» of «نجمة وطريق») are loaded
through `next/font/google` at build time and served from this site; both are SIL OFL 1.1.

The whiteboard («الصبورة») is Excalidraw (`@excalidraw/excalidraw`, MIT). Its fonts are copied from that package
into `public/excalidraw/fonts` at build (`scripts/copy-whiteboard-assets.mjs`, not tracked) and served from this site:
Excalifont, Virgil, Nunito, Cascadia Code, Assistant, Liberation Sans and Lilita One are SIL OFL 1.1, Comic Shanns is
MIT; the Chinese / Japanese face Xiaolai is left out.

The field of eight-pointed stars of the "ليل" and "نهار" themes is no file: it is drawn in code
(`patternTileSvg` in `src/lib/themes/decor.ts`), plain geometry, the project's own.

Rules for new files: say who made it and under what licence, keep photos and masks under 150 KB,
and never add anything that reproduces a third party's game, film, brand or character.

## Tooling

`sharp` (a dev dependency, Apache-2.0) is what cuts the logo and the icons above from the approved logo (`docs/brand/zaki-team-logo-1024.png`)
(`node scripts/make-icons.mjs`; the pictures are committed and the build never runs the script) and what
`tests/pwa-icons.test.ts` and `tests/pwa-manifest.test.ts` read them with. Its native image library comes as
separate binary packages (`@img/sharp-libvips-*`), licensed **LGPL-3.0-or-later**.

- ⚠️ The Docker image installs every dependency (`npm ci`) and its runner stage copies the whole
  `node_modules`, so those LGPL binaries ship inside the production image, and the app uses them: the chat
  reads an uploaded image's width and height with sharp (`src/server/chat/attachments.ts`, a runtime
  `import("sharp")`; without it the dimensions are left out and the upload still works). 🔧 Give the runner stage production dependencies only (then none of it ships), or keep the binaries
  unmodified, as npm installs them, and put the LGPL-3.0 text beside them in the image (their `package.json`
  names the licence; the package folders carry no licence file of their own).
- ⚠️ On a machine where sharp's binary cannot be loaded, the icon checks are skipped instead of failing.
  🔧 On CI they are never skipped: `tests/pwa-icons.test.ts` fails there when sharp does not load.

## Chat wallpapers (`brand/wallpapers/`)

The library of the chat (the owner, 2026-12-06, made with Google Flow and checked one by one; the list, names and numbers are in `src/lib/chat/wallpaper-config.ts`):
`zaki-blue.webp`, `zaki-green.webp` and `zaki-dark.webp` are square 1024 px tiles of the Zaki Team pattern (dolphin, paper plane, bubble, star) that repeat at 300 px;
`doodle-lines.webp` is the transparent drawing of the Telegram-style option (black lines, drawn through a mask at 0.2 opacity over a CSS gradient). Supplied by the
owner for this app and used with his permission. They replace every earlier wallpaper (the in-house SVG patterns and the fifteen pictures).
