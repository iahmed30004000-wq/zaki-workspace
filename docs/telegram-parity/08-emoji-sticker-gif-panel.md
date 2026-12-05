# 08 — Emoji / sticker / GIF panel and the reactions picker

> Numbers only, own words. Android = `DrKLO/Telegram`; Web K = `morethanwords/tweb`; Web A = `Ajaxy/telegram-tt` (snapshot of 2026-12-05).
> Paths are repo-relative. Android: prefix `TMessagesProj/src/main/java/org/telegram/` is dropped. Web K and Web A under `src/`. Android dp = css px at 1x; web root 16 px.
> Phone follows Android, desktop Web K, then Web A.

## Sources

| Client | File | What is in it |
|---|---|---|
| Android | `ui/Components/EmojiView.java` | grid spans, sizes, padding, search field |
| Android | `messenger/Emoji.java:84` | recent emoji cap |
| Web K | `scss/partials/_emojiDropdown.scss` | box, tabs, categories, search |
| Web K | `scss/base.scss:82` | `--esg-transition` (alias of the menu transition) |
| Web A | `components/middle/composer/SymbolMenu.scss`, `EmojiPicker.scss`, `EmojiCategoryPill.module.scss`, `EmojiSearch.module.scss`, `StickerPicker.module.scss`, `GifPicker.module.scss` | box, footer, grids, search, categories |
| Web A | `config.ts`, `styles/_variables.scss` | picker constants, symbol menu size |

## Numbers

### Panel box

| Item | Android | Web K | Web A |
|---|---|---|---|
| Size | NOT FOUND as a fixed height (it follows the keyboard) | width 23.875rem = 382 px, height 26.25rem = 420 px (`.smaller` 20rem); max-height = min(26.25rem, window − topbar − input − 1rem − keyboard) (`_emojiDropdown.scss`) | `--symbol-menu-width` 24rem = 384 px, `--symbol-menu-height` 22.375rem = 358 px; mobile (≤ 600 px) 100vw × 17.6875rem = 283 px; footer 3rem (`styles/_variables.scss`) |
| Shape | NOT FOUND | radius 1.25rem = 20 px, shadow `0 5px 10px 5px rgba(16,35,47,.14)`, z-index 4 | menu bubble padding 0; open transition 200 ms (`SymbolMenu.scss`) |
| Under-input mode (phone) | replaces the keyboard | `.is-under`: height min(282 px, available), width 100 %, top radius 1.25rem, margin-top 8 px | mobile menu slides up from the bottom: `transform` with `--layer-transition` (300 ms `cubic-bezier(0.33,1,0.68,1)`), `.in-keyboard-slot` variant |
| Open | NOT FOUND | scale .85 → 1 with opacity, `--esg-transition`; origin bottom end (100 % 100 %, mirrored in RTL); bottom = input height + .5rem + keyboard height | NOT FOUND (see above) |

### Tab bar / footer

| Item | Android | Web K | Web A |
|---|---|---|---|
| Height | strip 44 dp (`EmojiView.java:3907`); pager top inset 36 dp, bottom inset 44 dp (`:2324`) | `$menu-height` 3.0625rem = 49 px; 1 px top border on the emoji tab strip | footer `--symbol-menu-footer-height` 3rem = 48 px |
| Buttons | NOT FOUND | tab item 1.875rem = 30 px (`--item-size`), icon font 1.5rem, margin 0 .3125rem; non-local pack item 2.375rem, padding .25rem, radius .25rem; active bg 6 % of text colour, opacity .8; sliding highlight 15 px radius, width 1.875rem → 8.5rem when active; width transition .2 s `cubic-bezier(0.42,0,0.58,1)` | buttons 2.125rem = 34 px, margin 0 .25rem (tab buttons 0 .75rem); delete button same size (`SymbolMenu.scss`) |
| Tabs | emoji · stickers · GIFs | emoji · stickers · GIFs (menu items) | emoji · stickers · GIFs, with a delete (backspace) button in the footer |

### Emoji grid

| Item | Android | Web K | Web A |
|---|---|---|---|
| Columns | 8 spans (`GridLayoutManager(context, 8)`, `EmojiView.java:1740`) | NOT FOUND (CSS grid width not read) | NOT FOUND (computed from width) |
| Emoji cell size | 32 dp (40 dp tablet) (`emojiSize`, `:2821`) | NOT FOUND | `--emoji-size` 2.25rem = 36 px; `EMOJI_SIZE_PICKER` 36 and composer emoji `COMPOSER_EMOJI_SIZE_PICKER` 32 (`config.ts:291-292`) |
| Grid padding | NOT FOUND | NOT FOUND | main padding 0 .75rem 2rem (0 .25rem 2rem on mobile) (`EmojiPicker.scss`) |
| Category title | NOT FOUND | font 16 px, line-height 1.1875rem, padding .75rem .875rem .375rem | `.symbol-set-title` gap .5rem, padding 0 .25rem .125rem; set margin-bottom .75rem |
| Recent emoji cap | 48 (`MAX_RECENT_EMOJI_COUNT`, `messenger/Emoji.java:84`) | NOT FOUND | NOT FOUND (status recents `RECENT_STATUS_LIMIT` 20) |

### Category strip and search

| Item | Android | Web K | Web A |
|---|---|---|---|
| Category icons | 36 dp tab strip (`:2496`) | category count NOT FOUND (strip height and item sizes are in the tab bar rows above) | header height `--emoji-picker-header-height` 3rem; symbol-set button margin 0 .25rem radius .5rem; pill variant margin 0 .0625rem radius 50 % (`EmojiPicker.scss`); category pill 2.5rem circle that expands to 10rem × 1.875rem, transition `--select-transition` 200 ms (`EmojiCategoryPill.module.scss`) |
| Search field | search area 50 dp (`searchFieldHeight`, `:1594`); cursor 20 dp | container height 2.375rem = 38 px, margin 0 .5rem .25rem, radius `$border-radius-medium`, bg 6 % text colour; icon 1.25rem; search categories chips 1.75rem circle, gap 7 px | height 2.375rem, radius 1.1875rem = 19 px, margin-block .75rem, padding-inline-start .75rem, input font 1rem; icon 1.5rem; chip 2rem circle (`EmojiSearch.module.scss`); search area `--emoji-picker-search-height` 3.375rem |
| Search open | top strip slides by 36 dp − searchFieldHeight (`:5056`) | content slides under the header (`is-searching`) | header slides by `--select-transition` 200 ms (`EmojiPicker.scss`) |

### Sticker grid and pack strip

| Item | Android | Web K | Web A |
|---|---|---|---|
| Columns | 5 spans (`GridLayoutManager(context, 5)`, `:2273`); stickers per row = width / 72 dp (`:6936`) | `.super-stickers` gap .25rem, padding 0 .1875rem | grid from `STICKER_SIZE_PICKER` 72 px; main padding .5rem .25rem; custom-emoji packs padding .5rem .75rem; `--symbol-set-gap-size` .25rem (`StickerPicker.module.scss`) |
| Cell height | 82 dp (`:6966`) | NOT FOUND | `--emoji-size` 4.5rem = 72 px |
| Pack strip | NOT FOUND | tab item 2.375rem | header 3rem; cover 2.25rem = 36 px, margin .375rem .125rem, radius 6 px; cover sticker 1.875rem = 30 px; `STICKER_SIZE_PICKER_HEADER` 32; shared-canvas max `STICKER_PICKER_MAX_SHARED_COVERS` 20 (`StickerPicker.module.scss`, `config.ts`) |
| Recent stickers | NOT FOUND | NOT FOUND | `RECENT_STICKERS_LIMIT` 20 (`config.ts:306`) |
| Search | pack search top inset 36 dp | same field as emoji | margin .25rem .5rem .75rem; found packs gap .375rem; `STICKER_SIZE_SEARCH` 72; `GLOBAL_STICKER_SEARCH_LIMIT` 100 |

### GIF grid

| Item | Android | Web K | Web A |
|---|---|---|---|
| Layout | rows built from a preferred row height of 100 dp (`:8911`); padding bottom 44 dp + inset (`:2070`); recent rows capped by `maxRecentRowsCount` | masonry margin .25rem .1875rem .1875rem, radius `$border-radius-medium` (`.gifs-masonry`) | 3 equal columns (`repeat(3, minmax(0,1fr))`), gap .125rem = 2 px; padding 0 .5rem .1875rem; top radius 1.125rem; search margin .375rem 0 .75rem (`GifPicker.module.scss`) |

### In-chat sticker size

See `06-message-bubble.md` (Android 50 % of min(width, screen height); Web K 200 / 180 px; Web A 208 / 176 px).

### Reactions picker

| Item | Android | Web K | Web A |
|---|---|---|---|
| Quick reaction bar | NOT FOUND here (see `09-context-menu-long-press.md`) | hover reaction button 1.875rem × 1.625rem; tooltip height 3.25rem (`_reaction.scss`, `_button.scss`) | quick reaction emoji 1.75rem (`Message.scss`) |

Skin-tone picker, custom-emoji sizes beyond those in `06`, long-press sticker preview and open/close curves for Android are NOT FOUND.

## Behaviour

1. Three tabs: emoji, stickers, GIFs; search sits at the top of each and slides the category strip out of the way while typing.
2. Recents come first and are capped (Android 48 emoji; Web A 20 stickers).
3. On the phone the panel replaces the keyboard at the keyboard's height (Web K under-input: at most 282 px); on the desktop it is a floating card above the input that opens with a short scale + fade from its bottom end corner.
4. The pack strip scrolls horizontally; tapping a pack jumps to its section, scrolling the grid moves the highlight.
5. Tapping an emoji inserts it at the caret; tapping a sticker or GIF sends it at once.

## NOT FOUND (do not invent)

- Android panel height rule, open/close animation, tab icons, long-press preview, skin-tone popup sizes.
- Web K emoji grid columns, sticker grid cell size, GIF masonry row height, reactions picker panel size.
- Web A skin-tone picker, reactions picker size, custom emoji picker beyond `--emoji-size`.

## Zaki notes

- Stickers, GIFs and packs need their own Zaki assets; no sticker pack, sound or icon file from these clients is used.
- RTL: the tab bar order, grid fill direction and the open origin mirror; the numbers do not.
