# Reef Reaper: handover (2026-12-06, overnight)

This is the state during the night of 2026-12-05 to 06, for whoever picks the work up next. PLAN.md is still the task record: its "The road to 1.0" entry has the owner's decisions, and every feature has a dated entry. The 1.0 team's live record is `research/BOARD.md` (local, git-ignored): its workstreams, merge queue, the owner's answers and the decisions taken overnight under the owner's delegation. The gap list to 1.0 is `research/1.0-readiness.md` (local).

## Where things stand

- **Repo:** branch `phase-3b-predator`; `origin` is at `421c0e8` (the v0.11 playtest build). Everything since is local. Pushes and releases wait for the owner's go-ahead.
- **Tests:** 1434 pass at `2a20de1` (2026-12-06).
- **Screen walk:** clean at `2a20de1`, both all open and `WALK_FRESH=1` (the agents' `WALK_LANG=qps` walks clean too). Release check: PACKAGE CHECK CLEAN, release and playtest, at `d99906b` (the agents' at `2a20de1`).
- **The owner's delegation (2026-12-05, 22:00):** until the owner is back, agents' questions are decided by the orchestrator's recommendation and logged on the board under "Decided overnight", for the owner to review. Push, tag and release still need the owner.
- **Working tree:** clean of tracked edits (no art agent is running). Untracked files that must never be committed: `art/pxo/Claude MCP connection test.pxo`, `art/pxo/Orbit Defender bridge test.pxo`, `art/pxo/*.from-pxo.lua`, and `.claude/`.

## The owner's road to 1.0 (their order)

1. **Pacing and balance measurement tools: done.** pacelog.lua records each wave and now each choice (`playtest/choices-v1.csv`) and whether cheats were on; PaceReport.cmd writes `research/playtest-report.md` and summarises the choices (take rates per card, keystone, graft, tide and descent stop; cheat runs left out).
2. **Expected features: done** (settings in tabs, game speed, erase, credits and splash, remapping, colour-blind families, RECORDS, mid-run saves, F1 cheats off in release builds).
3. **Audio: done by the sound agent.** Waiting on the owner: the listening pass and the boss layers' LMMS samples call.
4. **Content: done for 1.0** (biomes step A, the four events, themed waves and routes, six new fish and their forms, champions, the descent). The two boss reworks shipped (the owner, 2026-12-06; W40): `Boss.GULPER` and `Boss.DREAD` are on, so the second boss is the gulper (gulper.lua) and the last the Dread Squid (dreadsquid.lua). The old eel.lua and squid.lua stay dormant behind the switches' off: F12 with the dev cheats, the lab's "eel" and "squid" fights, `GULPER=0` / `DREAD=0` for the bot, `WALK_OLD_BOSSES=1` for the walk; tests that use them switch them off with `H.switched` (tests/helpers.lua).
5. **Release package:** `Package.cmd` builds the store release (cheats off, version 1.0.0-rc.1, the neon R icon and file properties via rcedit, THIRD-PARTY-NOTICES.txt); `Package.cmd playtest` keeps the cheats. Steam: achievements.lua (44) and a platform layer that does nothing without luasteam; integration notes in `research/steam-integration.md` (local). The Steamworks account and app ID are the owner's.

## Merged on 2026-12-05 and that night (the 1.0 team; details in BOARD.md's merge queue)

- Boss 2's spoils fallback; a keystone pick's reroll deals keystones; boss health by depth; stragglers rule A2; the per-wave budget table (waves of 60-75 s, the level cost to match).
- The pace log's menu time; unlocks that read old boss ids (a 1.0 blocker); the shop panel; text overlaps; the tides' BRINGS removed and attunement cut; boss pattern tints; Gulper's Bane.
- Readability: the creature marker, fading its own effects, chitin pips, growing at each molt (hitbox half as much); fish forms using their base fish's poses.
- New profiles meet systems in steps (milestones.lua; First Giant pays 60 Pearls; Riptide pays a pick reroll before banish opens); the shop declutter; swap rank lines; Abyssal Maw counts as a Maw; the tier ornament on card frames.
- Text shaping (text.lua, HarfBuzz + SheenBidi through FFI, switch off; `tools/shaping/build.ps1` builds the DLLs); localisation tooling (lang.lua, lang/en.lua, cjkwrap.lua, tools/loc).
- Achievements and the platform layer; the release build lane; dormant shot-type cards no longer offered; unreadable saves kept aside (RunSave.VERSION 2); the choices log.
- The pace refit (W26): shop prices by the fish scale and never falling, Pearls 1 per 65 fish, the descent's meat and Meat Shield scaled. The UI fixes (W29): flashing-lights note, large depth badges, pause on the tide and descent screens, letterbox bars, the achievements list in RECORDS.
- The main.lua split, Part 1 (W27): main.lua from 19,307 lines to about 515, one module per screen; the spawn's light in the dark wired.
- On 2026-12-06: QA sweeps (W28: no crashes in ~640 bot runs, 931/931 save round-trips, no leak over 42 runs, no frame regression) and its chitin tray fix; the core bead and chitin pips drawn from sprites (W30); PaceReport's choices summary and a release gate that refuses a build needing the shaping libraries without them (W31).
- Art: every card has its own picture (job 4 done); the Coiler adult and elder bodies; accented Latin and Cyrillic glyphs in all three pixel fonts; the core and chitin pip sprites; all 44 achievement icons (256 px uploads in `research/steam-achievements/`, local); three Steam capsule concepts in `research/steam-capsules/` (local) for the owner to pick.

## Running or queued (see BOARD.md for the live state)

- **Merged since the morning:** W27 Part 2 (all player text through say.lua and lang/en.lua; HUNT AGAIN after a win resets; a run after a continued one gets the profile's Workshop); W32 (the title's depth column, a Steam Deck prompt family, achievement badges in RECORDS, Gulper's Bane's text without the boss's name); W33 (the LANGUAGE row, the settings hint on a pad, cards two lines taller with cut text and the full text in a widening inspect pane).
- **W34** (Sonnet, running): every screen fits the pseudo-language (the settings tab strip, the four-card pick's buttons and the HUD footer overflow today), and the last strings (crash screen, boss-move causes, per-language hyphenation).
- **Next:** a QA sweep on the final HEAD (bot crashes, save round-trips, walks in qps); short texts for the ~84 cards cut on the four-card pick with a variant (owner or translators); Fusion Pixel and CJK (L4) and translations after content lock.
- **Art waiting on the owner's picks:** the capsule concept before the full Steam set (A3); a look for the Shadow Twin, Husk Pod and the Pounding Heart cue (job 7); ART2's open items (the exe icon's pink bands, the drone thrall's pinkish body, Storm Gut reading as a cloud); redraws of the weakest achievement icons if wanted.

## Waiting on the owner

- A playtest of everything since v0.11 (above), then the outside playtest (5-10 people).
- The listening pass and the LMMS samples call.
- Steamworks account and app ID; the AI disclosure wording; the store page (draft in `research/store-page-draft.md`, local); Next Fest timing and demo scope; paid native reviewers for the 16 languages; who runs the Steam Deck check for the shaped scripts.
- The public repo's future (it hands out the game free), and whether the reference photos stay in it.
- The engine's LGPL libraries: whether to ship a written source offer as well as the notices' links.
- The go-ahead to push and release.
- Review of the decisions taken overnight (BOARD.md, "Decided overnight").
- The Steam capsule concept (A, B or C in `research/steam-capsules/`; ART3 recommends C), and whether locked achievement images are drawn or greyed copies.

## Known weak spots and loose ends

- **Readability:** the Cold Seep's columns read faintly at the Abyss's zoom; the whale carcass reads small at depth 3; at wave 6 the Conga's figure-eight brushes the formation's bottom row.
- **The Tiger's cards:** the Heavy Pearls guard at the width cap never fires with today's cards; Thrashing Jaw II bites three times like III.
- **Mid-run saves:** `RunSave.snapshot` refuses functions and foreign metatables; new state must be plain data (tables as keys are fine). Bump `RunSave.VERSION` by the rules in runsave.lua whenever a save from the build before would not play on rightly.
- **Developer notes** (`ui.devNote`: the cheats' labels) draw only with F1 on, as meant; the one a player needed, the erase confirmation, is the ERASE PROGRESS help line now (`ui.eraseNote`).
- **Spine Burst** could carry the 12 spit cards with a one-line change, but at several times the triggers: measure in the lab first.
- **A leftover folder:** `scratchpad/savesweep` (16 KB) could not be deleted; it is harmless.

## Art agent briefs must say

- Hand-draw in Pixelorama through the MCP. Scripts only measure, check, preview, splice and build. Never `--pxo-only` or `--pxo-force`.
- `lovec art/tool --check`, the build, and the full tests on a scratch copy before every commit; delete the copy after.
- Commit each card or sprite, staging only its own paths; QUEUE.md as a blob built from HEAD plus its own note.
- The game-name scan and the "held" scan before each commit.
- Never touch processes it did not start. Only one art agent at a time (one Pixelorama).

## Standing rules

- **Commits and pushes:**
  - Commit verified checkpoints without asking.
  - Never push or release without the owner's go-ahead.
  - End commit messages with `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.
- **Public text:** no other video game named in files, commits or in-game text. Before each commit, scan your added lines with the banned-names pattern from the assistant's memory note "No game references in public". Never write the names themselves into the repo.
- **Credits:** "Ulysses Bloom" and "Ulysses Bloom Studios" only. Never the owner's real name or contact details.
- **Art:**
  - Every picture is hand-drawn in Pixelorama via the MCP, by Opus art agents.
  - The jellies (`drone`, `diver`) are the bar.
  - Bosses strobe to the music.
- **Design and wording:**
  - Bosses are built around the dash.
  - Player text says "grown", never "held".
  - Damage buffs come in 10% steps.
  - No effect freezes during the meat collection: add each new one to `tests/test_clear.lua`.
- **Balance:**
  - The bot is for bugs only, never balance batches for design.
  - Measure balance with each level's stat upgrades included.
- **Process:**
  - Put decisions to the owner with the question picker.
  - When blocked, start on what can be done.
  - Stage only your own hunks.
- **Processes on the machine:**
  - Never touch love or lovec processes you did not start.
  - Never use `taskkill /IM`.
  - Crash and harness tests use their own save identities; never copy conf.lua as-is.
- **Disk:** C: runs nearly full. Delete each scratch copy right after its run.
- **UI work:** consult the design library (read-only): `D:/Books/08 - Engineering and Technology/09 - Engineering and Technology/04 - Computing and Technology History/UI-UX References/design-library`.

## How to

- **Tests:** `git archive HEAD | tar -x -C $S`, copy your changed files over it, then `runtime/love-11.5-win64/lovec.exe $S/tests`. To test exactly what is staged, use `git archive $(git write-tree)` instead. Delete `$S` afterwards.
- **Screen walk:**
  1. `git archive HEAD ":(glob)*.lua" ":(glob)lang/*.lua" assets` into `$W`.
  2. In `$W`: `mv main.lua gamemain.lua`, `rm conf.lua`, and copy in `tools/walk/*.lua`.
  3. Add `t.modules.joystick = false` to that conf.lua.
  4. Run `WALK_SEEDS=1 lovec $W > $W.out` in the background. It takes 15-25 min.
  5. Check for `SCREEN WALK CLEAN`, then delete `$W`.
  - The walk opens every system. `WALK_FRESH=1` walks each run on a new profile, its systems still closed (milestones.lua).
- **Render harness:** `scratchpad/bossview_mine`, save identity `reef-reaper-harness`.
  - Copy main.lua in as gamemain.lua, and the other root .lua files beside it (the split modules among them), and `lang/` (lang/README.md).
  - Run it with `assert(loadstring(love.filesystem.read("gamemain.lua"), "=gamemain.lua"))()`; then `require("app")` gives the run (`app.game`), `app.ui`, `app.SH`, `app.sprites` and `app.fx`, as tools/walk/main.lua does. Nothing needs appending to main.lua any more.
  - Run `HARNESS_QUIET=offscreen lovec . . <scene>`.
  - Scenes written this session: saveview, whaleview, ventview, sardineview, seepview, netview, themesview.
  - A harness's empty profile is a new player's: set `require("milestones").ALL_OPEN = true` before `love.load` to reach every system.
- **Finding drawing code:** since the split (2026-12-05) main.lua is only the entry point; the screens are in `ui_*.lua`, the world as drawn in `fx_*.lua`, their shared state in `app.lua` (main.lua's header maps them). Docs written before then (PLAN, art/QUEUE.md, art/STYLE.md) and comments in the other modules still say "main.lua `fx.drawJelly`" or "main.lua draws it"; find the module with `git grep -n "function fx.drawJelly"`. The tests that read the drawing code as text read all of it through `tests/source.lua`.
- **Frame benchmark:** `Bench.cmd`, or a copy with tools/bench. Compare builds by alternating runs, more than once. Sprite counts are exact; frame times are noisy while other work runs.
- **Splitting hunks for a commit:** `git diff -U5`, filter the hunks by marker words in Python, then `git apply --cached`. For a mixed doc file, build the staged blob from HEAD plus the wanted lines and `git update-index --cacheinfo`. Python heredocs lose backslashes, so use `chr(92)`.
- **Bot crash check:** `bot sweep 2` from a scratch copy.
