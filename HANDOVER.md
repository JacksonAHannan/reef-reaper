# Reef Reaper: handover (2026-12-07, evening)

For whoever picks the work up next. The owner's current direction (2026-12-07): "Proceed to work as far as possible to reach 1.0 release status." Pushing, tagging and releasing still need their explicit go-ahead.

## Where the records are

| Record | What it holds |
|---|---|
| `PLAN.md` | The task record: a dated entry per feature (workstreams to W57), the owner's words and picks, measurements. "The road to 1.0" entry has the release decisions. Some older checkboxes are stale. |
| `research/BOARD.md` | The team's live record (local, git-ignored, in the main checkout): workstreams, merge queue, owner's answers, "Decided overnight". Its last lines are the newest. |
| `research/1.0-readiness.md` | The gap list to 1.0, row by row, with the proposed order and the owner-only items (local). |
| `art/QUEUE.md`, `art/STYLE.md` | Art jobs and the style rules. |
| `audio/AUDIO.md`, `lang/README.md`, `tools/loc/README.md` | Sound, text and translation. |
| `research/` others | Steam integration notes, store drafts, capsules, screenshots, boss trophies (all local). |

## Where things stand

- **Repo:** branch `phase-3b-predator`. `origin` is at `5ae3a4c` (**playtest build 13**, `v0.13-playtest`, 2026-12-08, pushed on the owner's go-ahead); later commits are local. (Sections below were written at `097de71`; PLAN.md has W59-W86.)
- **Tests:** 1561 passed, 0 failed at `097de71`. `tools/loc check`: 0 errors.
- **Walks and package check:** clean at `097de71` (from the board). The owner has a local playtest package of it (the board's "rel12").
- **Version:** `1.0.0-rc.1` (`version.lua`).
- **Running:** W59 (any ready pair fuses; a dash graze pays half; the depth picker moves to the newly opened level), branch `t3/fix-ready-pair-dash-graze-depth`. W60 (boss trophies), branch `t3/implement-boss-trophies`. Check the board for their state.
- **Steam:** the owner applied to the Steamworks partner program on 2026-12-07; no app ID yet.
- **Untracked files in the main checkout that must never be committed:** `art/pxo/Claude MCP connection test.pxo`, `art/pxo/Orbit Defender bridge test.pxo`, `art/pxo/*.from-pxo.lua`, `.claude/`.

## What the game is now

A LÖVE 11.5 roguelite arena shooter: eat the swarm, buy body parts with the meat, survive 12 waves over three depths with a boss at the end of each, then dive on endlessly.

- **Six creatures:** Spitfin, Tiger, Moray, Glass Medusa, Deepshell, Anglerfish.
- **Health and chitin** (`health.lua`): 50 health (W70; the Workshop and Hide cards add more, W73) and a 20-point chitin bar that soaks first and stays broken until mended in the shop (50 meat per 10, by depth), by a chitin shard (10) or by Calm Waters (all of it). Damage depends on the source and rises with depth. Every hit that lands is a crack (W73). Heals are shares of max health (W73: the standard heal 40%, a shard 30%); the shop heals 30%; meat heals nothing; the Tiger's bites heal 5% of the damage they deal.
- **Builds:** cards in nine body parts and seven families, fusions, keystones, stat picks at each level, a finite per-creature Workshop bought with Pearls.
- **Champions** (`champions.lua`): the Bellwether, the Lantern Tyrant and the Great Coiler, each with its own moves and summons.
- **Structured waves from wave 5** (`beat.lua`): every wave themed, volleys on a beat with a tell, one special attack at a time. Waves 1-4 are as before.
- **Grazes:** swimming close past a shot pays a little meat and some of a dash.
- **Allies** wear a mint line or ring; enemy light is kept off mint (`clarity.lua`).
- **Bosses:** the Lantern Queen, the Rift Gulper, the Dread Squid (working names). The old eel and squid stay switched off (`Boss.GULPER`, `Boss.DREAD` on).
- **Depths:** each creature opens its own difficulty levels by winning the one above (`Save.openLevel`; profile version 7).
- **Boss trophies (being built, W60):** 15 boss-themed passives replacing the grafts. Their icons and card pictures are still to draw.
- **Also in:** new profiles meet systems in steps (`milestones.lua`), mid-run saves, remapping, accessibility settings, 44 achievements behind a platform layer that does nothing without Steam (`platform.lua`), a language menu (English only so far).

## Next

Follow `research/1.0-readiness.md` section 3. In short: merge W59 and W60; run the QA sweeps again (bot, save round-trips, upgrade from build 12, benchmark: last done before the health and wave reworks); art (store library pieces, trophy art, health bars, ally sprites); CJK font; the Steam package; then content lock, store page and screenshots, translations.

## Waiting on the owner

- Play the merged build and answer the balance calls parked "until played" (healing, the Abyss's busyness, the champions, the Moray's fast boss kills).
- Content lock date.
- Steamworks fee, tax and identity checks, app ID.
- The listening pass and the LMMS samples call.
- The AI disclosure, the public repo's future (it gives the game away), title and boss names.
- Next Fest timing and demo scope; paid native reviewers; Deck, pads and a clean PC.
- Push and a new playtest build; outside testers.

## Standing rules

- **Never push, tag or release** without the owner's go-ahead. Commit verified checkpoints without asking. Stage only your own hunks. End commit messages with a `Co-Authored-By:` line naming the model that did the work.
- **Never write the owner's save** (save identity `reef-reaper` in AppData). So don't run `Play.cmd` or a copy with the game's `conf.lua`; every harness sets its own identity. Their earlier progress is backed up beside it (see the board): leave it.
- **No other video game named or alluded to** in files, commit messages or in-game text. Scan your added lines before each commit with the memory note "No game references in public". The main checkout's folder name is one such name: don't write its path into a tracked file.
- **Wording:** player text says "grown", never "held", of cards in a build.
- **Art:** no computed pixels in game art. Every picture is hand-drawn in Pixelorama through the MCP; scripts only measure, check, preview, splice and build. The jellies (`drone`, `diver`) are the bar.
- **Credits:** "Ulysses Bloom" and "Ulysses Bloom Studios" only. Never the owner's real name or contact details.
- **Design:** bosses are built around the dash and strobe to the music; damage buffs come in 10% steps; no effect freezes during the meat collection or stays behind the screens after it (a new effect ticks in the clear and is emptied by its module's `settle`; add it to `tests/test_clear.lua`). Design decisions are the owner's: put options and a recommendation to them with the question picker.
- **Balance:** the bot is for bugs only; measure balance in the lab, with each level's stat upgrades included.
- **Processes:** the owner may be playing. Never touch love, lovec or Pixelorama processes you didn't start; never `taskkill /IM`.
- **Disk:** C: runs nearly full. Delete each scratch copy right after its run.
- **UI work:** consult the design library (read-only): `D:/Books/08 - Engineering and Technology/09 - Engineering and Technology/04 - Computing and Technology History/UI-UX References/design-library`.

## How to

`runtime/` is git-ignored, so a worktree has none: use the main checkout's `runtime/love-11.5-win64/lovec.exe`. `Test.cmd`, `Walk.cmd`, `Package.cmd` and `Bench.cmd` expect `runtime/` beside them.

- **Tests:** `git archive HEAD | tar -x -C $S`, then `lovec $S/tests`. To test what is staged, archive `$(git write-tree)`. Delete `$S`.
- **Localisation:** from the copy's root, `lovec tools/loc check` and `lovec tools/loc fit`.
- **Screen walk:** `Walk.cmd [runs-per-creature]` walks HEAD; `WALK_FRESH=1` (new profiles), `WALK_LANG=qps` (pseudo-language), `WALK_OLD_BOSSES=1`. Success prints `SCREEN WALK CLEAN`; 15-25 minutes at one run each. It always uses `%TEMP%\reef-reaper-walk` and the identity `reef-reaper-walk`, so **two walks at once collide**. For a second one, do its steps by hand in your own folder with your own identity: archive the root `*.lua`, `lang/*.lua` and `assets`; rename `main.lua` to `gamemain.lua`; delete `conf.lua`; copy in `tools/walk/*.lua`.
- **Package:** `Package.cmd` (store release, no cheats) or `Package.cmd playtest`, from committed HEAD only. It **deletes and rebuilds `dist\`**: build elsewhere (a pinned worktree) if the owner is running a build from it. `tools/release/`: `shaping.ps1` refuses a build that needs text shaping without its libraries; `stage.ps1` sets the release flag, icon and file properties (downloads rcedit once into `runtime\tools`); `check.ps1` checks the result and runs it off screen (`PACKAGE CHECK CLEAN`).
- **Lab:** `lovec lab <step>`: `pace`, `boss`, `beginner`, `champs`, `chaos` (`lab/main.lua` lists them). `Lab.cmd` with no argument takes hours.
- **Bot crash check:** `lovec bot sweep 2` from a scratch copy.
- **Playtest report:** `PaceReport.cmd [folders...]` writes `research/playtest-report.md` from the logged waves and choices.
- **Benchmark:** `Bench.cmd`; compare builds by alternating runs.
- **Render harness:** a scratch folder with its own identity (for example `reef-reaper-harness`). Copy `main.lua` in as `gamemain.lua`, the other root `.lua` files, `lang/` and `assets/`; run it with `assert(loadstring(love.filesystem.read("gamemain.lua"), "=gamemain.lua"))()`; `require("app")` then gives `app.game`, `app.ui`, `app.SH`, `app.sprites`, `app.fx`. Set `require("milestones").ALL_OPEN = true` before `love.load` to reach every system.
- **Finding drawing code:** `main.lua` is only the entry point; screens are in `ui_*.lua`, the world as drawn in `fx_*.lua`, shared state in `app.lua`. Older notes that say "main.lua `fx.drawX`" mean one of these.
- **Splitting hunks for a commit:** `git diff -U5`, filter hunks in Python, `git apply --cached`.

## Things that bite

- **Mid-run saves:** `RunSave.snapshot` refuses functions and foreign metatables, so new run state must be plain data. Bump `RunSave.VERSION` (now 2) by the rules in `runsave.lua`'s head when an older save would not play on rightly.
- **Boss tests:** all test files share one Lua state; switch `Boss.GULPER`/`Boss.DREAD` only through `H.switched` (`tests/helpers.lua`). Older fish tests play off the beat (`Beat.ON`).
- **PLAN.md** conflicts on almost every merge: keep both entries.
- **Seen on 2026-12-05, not rechecked since:** the Cold Seep's columns read faintly at the Abyss's zoom; the whale carcass reads small at depth 3.

## Art agent briefs must say

- Hand-draw in Pixelorama through the MCP. Never `--pxo-only` or `--pxo-force`.
- `lovec art/tool --check`, the build, and the full tests on a scratch copy before every commit; delete the copy after.
- Commit each card or sprite, staging only its own paths; `art/QUEUE.md` as a blob built from HEAD plus its own note.
- The game-name scan and the "held" scan before each commit.
- Only one art agent at a time (one Pixelorama).
