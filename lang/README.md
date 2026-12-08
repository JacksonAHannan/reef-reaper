# The string tables

Player text by key, in English and the sixteen languages of 1.0. `lang.lua`
(repo root) reads these files; `tools/loc/` measures, exports, imports and
checks them (see [tools/loc/README.md](../tools/loc/README.md)).

**State (2026-12-06):** the game reads `en.lua` (the main.lua split, Part 2).
Every data file's words have moved: cards, grafts, creatures, fish, bosses,
champions, elites, tides, the descent, families, milestones, achievements, tips,
Threat, the Workshop, fusions, body parts, stat buffs, themed waves, the
settings and the credits; the data keeps ids and numbers. The screens have
moved too (menus, title, HUD and footers, draft, shop, body, inspect,
Collection, RECORDS, Workshop, summary, toasts), and so have the prompts'
key and button names, the death causes (`Game.causeText`, `cause.*`) and the
crash screen's words (`crash.*`). `tools/loc/left.lua` counts what stays, and
`tests/test_loc.lua` lets no file gain any. Most of what it counts is ids
the extractor takes for words (`VENOM`, `MAW`); `crash.lua` keeps English
literals on purpose (see below). Still in the code: the dev cheats' notes,
the playtest log (`lastrun.txt`), the crash report itself (it goes to the
developer), and the game's and studio's names. Where a word may break across
lines (`Inspect.BREAKS_BY_LANG`) is a language's own and lives in
`inspect.lua`: English's table, none for the rest until a translator
supplies one. There are no translations yet: they come after content lock.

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

| Key | Holds | Read through |
|---|---|---|
| `card.<id>.name`, `card.<id>.text.<tier>` | a card | `Pool.name`, `Pool.text` |
| `card.<id>.alt.<creature>.<tier>` | a card's text for one creature | `Pool.text` |
| `card.<id>.refund.<creature>.<tier>` | a creature's dash-refund line, `{dash}` from `dash.*` | `Cards.refundLine` |
| `card.<id>.short.<tier>` | a card's text in fewer words, for the four-card pick | `Pool.short` |
| `card.note.rank_short` | a family rank's footnote without the rank's name ("BLOOD 2"), for a card too narrow for the whole | `ui.drawItemFace` |
| `card.note.replaces_short` | the footnote that names a card ("REPLACES {card} {tier}") in fewer words: no tier | `ui.drawItemFace` |
| `card.<id>.short.<creature>.<tier>` | the same for a creature that reads its own text (`alt`, `refund`; `{dash}` where its refund line has it) | `Pool.short` |
| `variant.<key>.name` / `job` / `short` | a card's variant | `Cards.variantName` … |
| `graft.<creature>.<path>[.<variant>].name` / `text` | a graft | `Pool.name`, `Pool.text` |
| `family.<id>.name`, `family.<id>.rank.<step>.name` / `text` | families and their ranks | `Families.name`, `rankName`, `rankText` |
| `boss.<kind>.name`, `champion.<id>.name` / `blurb` | bosses and champions | `Boss.name`, `Champions.name` … |
| `creature.<id>.name` / `blurb` / `unlock`, `creature.<id>.<part>_note` | the creatures | `Creatures.name` … |
| `fish.<kind>.name` / `book` | the fish and the fish book | `Game.fishName`, `Fishbook.text` |
| `elite.<affix>.name` / `tell` / `text` | an elite fish's affix: its name, how to spot it, what it does (the Collection's ELITES tab) | `Elites.name`, `tell`, `text` |
| `tide.<id>.name` / `danger` / `reward` / `danger_short` / `reward_short` | a tide; `…_no_banish` for a new player's reward | `Tides.name` … |
| `descent.<id>.name` / `cost` / `gain…` | the descent's choices | `Descent.name` … |
| `theme.<id>.name` / `blurb`, `biome.<id>.name` / `blurb` | themed waves, each depth's banner | `Waves.themeName` … |
| `threat.level.<n>.name`, `threat.rule.<id>.name` / `short` / `text` | Threat | `Threat.name`, `ruleName` … |
| `milestone.<id>.name` / `text`, `perk.<id>.name` / `text`, `system.<id>.name` | goals and what they open | `Milestones.name` … |
| `achievement.<id>.name` / `desc` | Steam achievements | `Achievements.name`, `desc` |
| `tip.<id>.title` / `text` | first-time tips, `{dash}` etc. the player's buttons | `Tips.title`, `Tips.text` |
| `tip.<id>.text.<creature>` | a tip for one creature, where the plain one is wrong about its attack | `Tips.text` |
| `workshop.<id>.name` / `text`, `fusion.<id>.name` / `text`, `part.<id>.name` / `job` | the Workshop, fusions, body parts | `Workshop.name`, `Fuse.name`, `Body.name` … |
| `statbuff.<key>.name` / `short` / `text` | a level's stat buffs | `StatBuffs.name` … |
| `settings.title`, `settings.tab.<tab>`, `settings.footer` | the settings panel | `ui.settingsTabLabel` |
| `setting.<row>.label` / `help`, `setting.value.<value>` | its rows | `ui.settingLabel`, `ui.settingHelp` |
| `music.<id>.name` / `style`, `credits.…` | songs, credits | `Settings.musicName` … |
| `list.and`, `list.comma` | joining names into a list | `Lang.list` |
| `key.<name>`, `pad.<family>.<button>`, `prompt.or` / `either` | key and button names in the prompts | `Controls.key`, `Controls.PROMPTS`, `Controls.PAD_NAMES` |
| `cause.boss`, `cause.fish`, `cause.fish_vowel`, `cause.move.<id>`, `cause.ram.<id>`, `cause.shot.<id>`, `cause.…` | what killed the creature, finishing DEVOURED on the summary; one phrase each, the fish's or boss's name and the move's word as placeholders (a boss move with no word reads as its id) | `Game.causeText` |
| `crash.<id>` | the crash screen's own words | `Crash.words` (English written in `crash.lua` when `lang.lua` cannot be read, or the screen's font lacks a letter) |
| `foot.<id>`, `hint.…` | what a key does, in the footers | `ui_hud.lua` drawFooter |
| `toast.…`, `bossbar.…` | the toasts of play, a boss's bar | `fx_events.lua`, `fx_bosses.lua` |
| `<screen>.<what>` | a screen's own text: `menu.…`, `pause.…`, `title.…`, `hud.…`, `draft.…`, `card.note.…`, `shop.…`, `pane.…`, `molt.…`, `body.…`, `inspect.…`, `collection.…`, `records.…`, `workshop.…`, `summary.…`, `damage.…`, `waveclear.…` | each screen's module |

A new screen's text follows the same shape: `<screen>.<what>`, looked up
where it is drawn.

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
`ui.drawSettingsBody`; a card's text holds 9 lines of 216 px above a
variant's pill on the Collection's card (8 of 188 on the three-card pick),
and a graft's card 8 of 204 px (as `tests/test_layout.lua` measures them).
The other `max` figures are starting guesses: measure them as each screen
moves.

**Fit** (the owner's L6, 2026-12-06): the cards are two lines taller than
they were; `lovec tools/loc fit` counts what overflows each room at +15% and
+30% (tools/loc/README.md). A card face never draws a text past its room: it
cuts it at a whole line with `card.cut` ("{text}..."), and the whole text is
in the inspect pane, which widens when it would run off the screen. On the
narrow four-card pick a card shows `card.<id>.short.<tier>` where it has one
(`Pool.short`): the text in fewer words, its numbers and game terms kept.
Add one when a translation's text is cut there. A creature that reads its own
text for the card (`alt`, `refund`) takes its own short,
`card.<id>.short.<creature>.<tier>`, with `{dash}` where its refund line has
it. In English every card's text fits the four-card pick, with a variant's
pill or without, and `tests/test_loc.lua` fails on a cut one. The footnote
that counts on one line there is always one: a family rank's
(`card.note.rank`, "BLOOD 2: BLOOD FRENZY") is squeezed to its line, and where
that would pass the least squeeze (62%) it takes `card.note.rank_short`
("BLOOD 2": the family and step, without the rank's name), then is cut
(`Fit.note`). The footnote that names a card (`card.note.replaces`)
follows the same rule: squeezed, else its short form (`replaces_short`: no
tier), else the card's name cut with "..." (the game builds the short
form for each cut name, so the verb stays wherever a language puts it). The
whole is in the card's inspect pane.

**Labels and footers** (W34, 2026-12-06): every other screen's text meets a
translation's length by rule, in `ui_kit.lua` (the measuring is `fit.lua`):

- A one-line label in a fixed box (a button, a tab, a row's name beside its
  value, a card's name on the tide and descent screens) is drawn whole when it
  fits and otherwise squeezed evenly, never below 62% of its size, then cut at
  a letter with "..." (`ui.fitPrintf`). A heading does the same (`ui.heading`).
- A text in a box (a footer, a note, a help line, the lines under a card on
  the tide screen) wraps as it did, then is squeezed (`ui.fitBlock`,
  `ui.fitLines` for a line that may take a second, which grows upward from
  the line's own bottom edge, where a footer meets its panel).
- The settings' tab strip takes its padding in first, then squeezes every tab
  by the same amount; the creature screen's trait labels widen their column.
- English that fits is drawn by the same calls as before. There is no `short`
  key for labels yet: if a translation's label is still too small to read at
  62%, give it a shorter text rather than a new key.

A rule that decides by a card's words (`CardFx.canCause`, the Tiger's
first-pick guarantee) reads them with `Lang.english`, so no translation can
change what it decides.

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
   data file. `tools/loc extract` counts what is left, and
   `tools/loc/left.lua` holds the count a file may not exceed: lower it as a
   slice moves text. (Done for the data files and the screens.)
5. **Replace `..` joins and ad-hoc plurals** with one sentence each
   (`shop.parts_grow` and `shop.levels_to_spend` show how).
6. **Replace `:upper()` on player text** with `Lang.upper`, after filling.
7. **No byte-wise loops over text:** step by `s:gmatch(Lang.UTF8)`, or the
   first accent is a crash. (Done: the wave headings `ui.heading`, the
   rainbow letters, the feast tag, the Collection's family initial and the
   shop's `SH.famLabel`; `game.lua`'s title-casing is gone.)
8. **One text module** should own printing, width and wrapping: LÖVE's calls
   for pixel and Korean text, `cjkwrap.lua` where
   `Lang.INFO[code].wrap == "cjk"`, and the shaping module (`text.lua`, whose
   language codes match these) where `fonts == "shaped"`. On every change of
   language call `Text.setLanguage(code)` for a shaped one and
   `Text.setLanguage(nil)` for any other; it returns false and why when its
   libraries or fonts are missing. (Done: `say.lua`. The language menu
   calls `Say.setLanguage(code)`, which does all of this. Package.cmd's gate,
   `tools/release/shaping.ps1`, counts a call that names a shaped language
   outright, `Say.setLanguage("hi")`, as switching shaping on; the menu's
   call passes a value, which can only reach a language whose file is in the
   build, and the gate counts a shaped one of those as offered.)
9. **In the screen walk,** add a switch for `Lang.setLanguage("qps")`, set
   `Lang.canDraw` from the fonts' `hasGlyphs`, and fail the walk if
   `next(Lang.missing)` is not nil. (Done: `WALK_LANG=qps`; the game sets
   `Lang.canDraw` itself, `Say.useFonts` in main.lua.)
10. **The language menu and its saved setting.** (Done: the settings' GAME
    tab, LANGUAGE, first row.) It lists each language whose
    `lang/<code>.lua` is in the build (`Lang.available()`), each in its own
    name (`Lang.INFO[code].native`), and the pseudo-language while the F1
    cheats are on. Left and right change it at once, through
    `Say.setLanguage`; `settings.txt` keeps it as `language = <code>`
    (`auto` until the player chooses). At start: the saved choice, else
    Steam's language (`platform.lua` `Platform.language()`, nothing without
    luasteam; `Lang.fromSteam`), else English (LÖVE 11.5 cannot ask the
    system). Steam cannot report six of the languages, so the menu is
    required. A language's own name must be drawable in the fonts the menu
    uses before that language ships (the CJK and shaped scripts' names).
    (Done for CJK: `say.lua` draws any text with a Han, kana, Hangul or
    full-width character in Fusion Pixel 12 px, `assets/fonts/`, at 24 px
    beside the 21 px pixel fonts and 48 px beside the large one; the crash
    screen draws in it too in zh, ja and ko, `Crash.fonts`, and falls back to
    English in LÖVE's own font if it will not load.)
