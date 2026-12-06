# Localisation tools

Run from the repo's root with `lovec` (no window opens). The string format is
in [lang/README.md](../../lang/README.md).

```
lovec tools/loc extract [--list out.tsv]
lovec tools/loc export <code|all> <folder>
lovec tools/loc import <code> <file.tsv> [--out lang.lua]
lovec tools/loc check [codes...] [--partial] [--drift] [--all] [--fonts folder]
lovec tools/loc fit [--growth 0,0.15,0.3] [--list layout]
```

## extract: what is left to move

Counts the string literals in the root `.lua` files that look like player
text, by file: literals, unique ones, words, characters, those joined with
`..`, those already in `lang/en.lua`, and `upper()` calls. `--list` writes
every one with its file and line.

It is a heuristic. It can keep an internal label (a family id such as `VENOM`
used as a value) and miss single lower-case words and text drawn in art.
`dev.lua`, `ui_dev.lua` (the dev overlay), `conf.lua`, `version.lua`,
`build.lua`, `pacelog.lua` and the localisation modules are skipped.

`tools/loc/left.lua` records each file's count; `tests/test_loc.lua` fails
when a file has more, so new player text goes through `lang/en.lua`. Lower a
file's number when its text moves.

## export and import: the translator's TSV

One file a language: `key`, `english`, `translation`, `context`, `max`.
UTF-8 with a byte-order mark, one row a string. A plural takes one row a
category of that language (`shop.levels_to_spend#few`), with sample counts in
its context.

- In a cell, a tab, newline or backslash is `\t`, `\n`, `\\`; a leading
  `= + - @` is written `\= \+ \- \@` so a spreadsheet does not read a formula.
- Import takes the written translations; empty cells keep what
  `lang/<code>.lua` had. Rows for keys English no longer has are left out and
  named.
- A row made from older English is imported and marked stale.
- A stale string is exported with an empty translation and the old one in its
  context, so only writing it again clears the mark.

## check

| Checked | Level |
|---|---|
| English: key form, plural forms, placeholders across forms, its own glyphs and budgets | error |
| A missing key (a warning with `--partial`), an extra key | error |
| Placeholders that differ from the English (`{count}` may be left out only where the form means one number) | error |
| A plural category the language needs | error |
| A character the fonts cannot draw | error |
| Longer than `max`, or more lines than its box holds | error |
| A stale string, a form the language does not use, a translation wrapped in quotes, fonts not found | warning |
| The pseudo-language `qps`, accented and then without accents | warnings only |

With no codes it checks English, every `lang/<code>.lua` present and `qps`.
Exit code 1 when there is an error. `--drift` also lists English strings that
no game file spells out (it was for the starter set's copies; now that the
data files' words live only in `en.lua`, it lists nearly all of them).
`--all` prints every finding.

## fit: what overflows as text grows

Translations run longer than English (German and French by about 15-30%).
`fit` lengthens every string with the pseudo-language (accents off, `--growth`
longer, default English, +15% and +30%) and counts what no longer fits, in
the game's pixel fonts:

- **Card texts**, every card at every tier and for every creature that reads
  its own, the grafts and the stat upgrades, in each room they are drawn in.
  The rooms come from the drawing code (`Fit.SOURCES` reads `ui_cards.lua`,
  `ui_shop.lua` and `app.lua`), so a layout change is measured as drawn:
  `collection` (the roomiest card, the Collection's), `pick` (the three-card
  pick, a footnote), `pick4` (the four-card pick: a card's short text,
  `card.<id>.short.<tier>` or, for a creature's own text,
  `card.<id>.short.<creature>.<tier>`), `graft`, `stat4`, `tooltip`
  (the pick's inspect pane: a card's whole inspect, widening as the game
  does) and `pane` (the shop's pane in one column; the game moves what does
  not fit to a column under the offers). Each also "with a variant", its pill
  on the card's foot. The footnote counted in the rooms above is one line; a
  family rank's ("BLOOD 2: BLOOD FRENZY") is made one (`Fit.note`: squeezed,
  else its short form `card.note.rank_short`, else cut), and so are "REPLACES
  {card} {tier}", "SHAPES YOUR {card}" and "SHAPED BY {card}" (squeezed, else
  `card.note.replaces_short` / `shapes_short` / `shaped_by_short`, else the
  card's name cut with "..."). The rows `rank note`, `replaces note`, `shapes
  note` and `shaped-by note`, each on `pick` and `pick4`, count the cut ones
  (for a card's name, a name cut), with a table of how many notes are as is,
  squeezed, short or cut.
- **Every other string with a box** in `lang/en.lua`'s meta (`width`,
  `lines`), as `check` measures it, by area.

A card face cuts a text that does not fit at a whole line, with `card.cut`
("..."); the whole text is in its inspect pane. `--list <layout or area>`
names what overflows. `tests/test_loc.lua` holds the counts the layout
reached (none in English on any pick, none at +30% on the roomiest card or
in the inspect pane).

## The fonts, and how coverage is read

| Languages | Files | Characters | Widths |
|---|---|---|---|
| en de fr es ru pt id sw | `assets/sprites/font_pixel.png` (caps, 62 characters), `font_pixel_small.png` (mixed case, 88), `font_pixel_large.png` (headings, 62); masters `art/src/font_pixel*.lua` | the `glyphs` string of each entry in `assets/sprites/manifest.lua` | LÖVE's image rasterizer on the strip, at 3x |
| zh ja ko | `assets/fonts/fusion-pixel-12px-proportional-zh_hans.ttf`, `-ja.ttf`, `-ko.ttf` (not in the repo yet) | the font's character map (`Rasterizer:hasGlyphs`) | the rasterizer at 24 px |
| hi te bn ar fa ur | `assets/fonts/NotoSansDevanagari.ttf`, `NotoSansTelugu.ttf`, `NotoSansBengali.ttf`, `NotoNaskhArabic.ttf` (not in the repo yet) | the language's font, else any of the four | not measured: shaped widths need the shaper, so only `max` is checked |

`--fonts <folder>` looks for the TrueType files elsewhere.

The pixel fonts have no accented Latin or Cyrillic letters yet (art job A5),
so the accented pseudo-language reports them missing and cannot measure those
boxes; the second, unaccented pass measures them.
