# The string tables

Player text by key, in English and the sixteen languages of 1.0. `lang.lua`
(repo root) reads these files; `tools/loc/` measures, exports, imports and
checks them (see [tools/loc/README.md](../tools/loc/README.md)).

**State (2026-12-05):** `en.lua` is a starter set copied from the data files
and the settings. Nothing in the game reads it yet, and there are no
translations: they come after content lock.

## Using it

```lua
local Lang = require("lang")
Lang.t("tide.blood.name")                                     -- "BLOOD TIDE"
Lang.t("milestone.grown.text", { family = "Venom", rank = 4 }) -- "Grow Venom to rank 4 in a run."
Lang.t("shop.levels_to_spend", { count = 2 })                 -- "2 LEVELS TO SPEND"
Lang.setLanguage("de")          -- true, or false and why (lang/de.lua missing)
Lang.setLanguage("qps")         -- the pseudo-language
Lang.available()                -- the codes that have a file, for a menu
Lang.upper("Größe")             -- "GRÖSSE" (string.upper skips ö and ß)
```

| Case | What `Lang.t` returns |
|---|---|
| The language lacks the key, or has it as `""` | English, with English's plural rules (noted in `Lang.untranslated`) |
| English lacks the key | the key itself (noted in `Lang.missing`) |
| A placeholder has no value | the `{name}` stays, to be seen |
| `{count}` picks a form the string lacks | its `other` form |

Numbers are written in Western digits in every language. `Lang.t` adds no
thousands separators: a string that needs `2,500` spells it.

## Languages

`en`, `zh` (Simplified Chinese), `de`, `fr`, `es` (one neutral text for both
Steam variants), `ru`, `pt` (Brazil), `ja`, `ko`, `id`, `ur`, `hi`, `te`,
`bn`, `sw`, `ar`, `fa`. `Lang.INFO[code]` has each one's names, the kind of
font it needs (`pixel`, `cjk`, `shaped`), `wrap = "cjk"`, `rtl` and Steam's
code.

Plural categories (Unicode CLDR 49):

| Categories | Languages |
|---|---|
| other | zh ja ko id |
| one, other | en de ur hi te bn sw fa |
| one, many, other | fr es pt (`many` is a round million) |
| one, few, many, other | ru |
| zero, one, two, few, many, other | ar |

`one` is not always the number 1: it covers 0 and 1 in `fr`, `pt`, `hi`, `bn`
and `fa`, and 1, 21, 31 … in `ru`.

## Key names

- Lower-case letters, digits and `_`, joined by dots.
- Named by meaning, never by the English text: `area.id.part`.
- The id is the game's own (`card.venom_glands`, `tide.dark`), so code can
  build the key. Ids, save data and pace-log columns stay English.

| Key | Holds |
|---|---|
| `card.<id>.name`, `card.<id>.text.<tier>` | a card |
| `card.<id>.alt.<creature>.<tier>` | a card's text for one creature |
| `family.<id>.name`, `boss.<id>.name` | names used inside other strings |
| `tide.<id>.name` / `danger` / `reward` / `danger_short` / `reward_short` | a tide; `…_no_banish` for a new player's reward |
| `milestone.<id>.name` / `text`, `perk.<id>.name` / `text`, `system.<id>.name` | goals and what they open |
| `settings.title`, `settings.tab.<tab>` | the settings panel |
| `setting.<row>.label` / `help`, `setting.value.<value>` | its rows |
| `list.and`, `list.comma` | joining names into a list |
| `<screen>.<what>` (`shop.levels_to_spend`) | a screen's own text |

For the areas still to move, follow the same shape: `creature.<id>.…`,
`graft.<id>.…`, `keystone.<id>.…`, `stat.<id>.…`, `tip.<id>`, `fish.<id>.…`,
`workshop.<id>.…`, `hud.…`, `title.…`, `collection.…`, `records.…`.

## Writing a string

- **A whole sentence.** Never join translated pieces with `..`: word order
  differs. Use `{named}` placeholders.
- **A plural** is a table; `en.lua` needs `one` and `other`, and `{count}`
  picks the form. One counted thing per string.
- Placeholder names are letters, digits and `_`. Do not pass these strings to
  `string.format`.
- Store the case it is shown in where practical. If code upper-cases it, mark
  it `upper = true` in the meta and use `Lang.upper` after filling.
- Player text says "grown", never "held".

## `en.lua`

```lua
return {
    lang = "en",
    meta = {      -- for translators and the checker, by key or pattern
        ["card.*.name"] = { note = "A card's name.", max = 22, width = 228, font = "small", upper = true },
    },
    strings = {
        ["card.venom_glands.name"] = "Venom Glands",
        ["shop.levels_to_spend"] = { one = "{count} LEVEL TO SPEND", other = "{count} LEVELS TO SPEND" },
    },
}
```

`*` stands for one part of a key. Every pattern that matches applies; the one
with the most literal parts wins, field by field. A new string under an
existing pattern needs only its line in `strings`.

| Meta field | Meaning |
|---|---|
| `note` | context for the translator |
| `max` | longest translation, in Latin characters; a CJK character counts 2, a combining mark 0 |
| `width`, `lines` | the box it is drawn in, px, and its lines (1 if not given) |
| `font` | `small`, `caps` or `large`: which pixel font draws it (not given: checked against small and caps) |
| `upper` | drawn in capitals though stored in mixed case |
| `sample` | values to measure placeholders with, `{ family = "Venom" }` |

The `width` boxes for cards and settings were read from `drawCardShell` and
`ui.drawSettingsBody`. The other `max` figures are starting guesses: measure
them as each screen moves.

## `<code>.lua`

Written by `tools/loc import` from a translator's TSV; edit the TSV instead.

```lua
return {
    lang = "ru",
    strings = {
        ["shop.levels_to_spend"] = { one = "…", few = "…", many = "…", other = "…" },
    },
    source = { ["shop.levels_to_spend"] = "1a2b3c4d" },   -- the English it was made from, hashed
}
```

When the English changes, the hash no longer matches and the checker reports
the string as stale. The game still shows the old translation.

## The pseudo-language, `qps`

English accented, about 35% longer, in brackets: `[VÉÉNÖÖM …]`.

- Text with no brackets did not come through the table.
- A missing `]` means the text was cut off.
- A bracket-free name inside brackets is a value that bypassed the table.
- `Lang.canDraw(ch)`, when set, limits accents to what the fonts can draw.
  **Set it until the pixel fonts have accented letters** (art job A5), or
  those letters print as nothing.
- `Lang.pseudoAccents = false` turns accents off.

## Adopting it (the main.lua split)

1. **Packaging is ready:** `Package.cmd`, `Walk.cmd` and `Bench.cmd` already
   take `lang/*.lua`. A render harness that copies root `.lua` files must copy
   `lang/` too.
2. **Look strings up when drawing, never when a module loads.** `ui.SETTING`,
   `Milestones.LIST`, `Cards.DEFS` and the like are built at load: a
   `Lang.t` call there would freeze the first language. Keep ids in the data
   and call `Lang.t` where the text is shown (or give the row a function).
3. **A card's text:** try `card.<id>.alt.<creature>.<tier>` with `Lang.has`,
   else `card.<id>.text.<tier>`.
4. **Move, don't copy.** As a string moves into `en.lua`, remove it from its
   data file. Until then `tools/loc check --drift` lists copies that differ.
   `tools/loc extract` counts what is left.
5. **Replace `..` joins and ad-hoc plurals** with one sentence each
   (`shop.parts_grow` and `shop.levels_to_spend` show how).
6. **Replace `:upper()` on player text** with `Lang.upper`, after filling.
7. **Fix the byte-wise loops** (`ui.drawTitle`, the rainbow letters, the
   `:sub(1, 1)` and `:sub(1, 3)` sites, `game.lua`'s title-casing): step by
   `s:gmatch(Lang.UTF8)`, or the first accent is a crash.
8. **One text module** should own printing, width and wrapping: LÖVE's calls
   for pixel and Korean text, `cjkwrap.lua` where
   `Lang.INFO[code].wrap == "cjk"`, and the shaping module (`text.lua`, whose
   language codes match these) where `fonts == "shaped"`. On every change of
   language call `Text.setLanguage(code)` for a shaped one and
   `Text.setLanguage(nil)` for any other; it returns false and why when its
   libraries or fonts are missing.
9. **In the screen walk,** add a switch for `Lang.setLanguage("qps")`, set
   `Lang.canDraw` from the fonts' `hasGlyphs`, and fail the walk if
   `next(Lang.missing)` is not nil.
10. **The language menu and its saved setting** come after the split. Steam
    cannot report six of the languages, so the menu is required.
