# Balance bot: raw runs

One CSV per batch, one line per run (`lovec bot balance`). The derived summary
is `research/balance-report.md` (`lovec bot report <labels>`); regenerate it
rather than editing it. Every batch is mortal play at Threat 0, with random
picks, upgrades a third of the time, and random tides.

From 2026-11-30 a 13th column, `cause`, names what landed a death's killing hit
(`Game.causeCode`): `ram:<fish>`, `shot:<fish>/<shot kind>`, `boss:<boss>/<move>`
(`touch` for its body, `charge` or `dive` mid-lunge), `cloud:venom` or `gape`.
Batches before then have 12 columns. Later on 2026-11-30 two more: `damage`, the run's
damage by source (`src=amount`, most first: an item id, `set:<TAG>`, or the creature's
`spit`, `shell`, `harpoon`, `bite`, `burst`, `jaw`, `lures`, and `poison`, `frenzy`),
and `damage13`, the same over waves 1-3.

From 2026-11-30 each batch also writes `<label>-offers.csv`: every pick's offered
cards and what was done (an id taken, `upgrade:<id>`, or `skip`). A batch run with
`build` as the seventh argument uses the build bot (it takes the card that best
fits what it has grown) instead of random picks.

| Label | Build | Notes |
|---|---|---|
| `baseline-*` | after phase 2 (c925bc6), before the shot types and sets | 20 runs per creature, seeds 1-20. The held-items field has no take wave. |
| `v05-*` | phases 3-4 (2f5a5d0 / 4f17fa3) | 25 runs, seeds 101-125. 8 stalls showed the Roe Mortar boss bug. |
| `v05b-*` | after d841d65 (Roe Mortar aims at bosses; the bot plays short-range shots) | 25 runs, seeds 101-125. |
| `v05c-*` | after 95db03b (Roe Mortar aims anywhere; the bot aims at a boss's open parts) | 25 runs, seeds 101-125. The basis of the current report. |
| `v05d-anglerfish-a/b/c` | 95db03b plus the bot holding a boss part inside the Anglerfish's lure ring | seeds 101-125, split across three processes. Replaces `v05c-anglerfish` in the current report. |
| `boss0-*` | 0435138, the bosses before the rework | 60 runs per creature, seeds 1-60. The baseline for the boss rework. |
| `hp0-*` | 9c8cfd4, the content pass (new species, elite traits, Abyss hazards), before sturdier fish | 60 runs, seeds 1-60. 18 wins in 360: the bot could not read the new telegraphs. |
| `hp2-*` | sturdier fish and the wounding dash bite, the bot reading the new telegraphs (lanes, seams, the gape, venom) | 60 runs, seeds 1-60. 38 wins in 360. |
| `hp3-*` | fish health grows 6% a wave (Waves.hpScale) | 60 runs, seeds 1-60. 26 wins in 360 (38 before). |
| `ov-*` | 5fb038b (fish health grows every wave), on fresh seeds for the design review (2026-11-30) | 200 runs per creature, seeds 1001-1200, so independent of the batches on seeds 1-60. 82 wins in 1,200: Harpoon Eel 45, Moray 12, Glass Medusa 8, Spitfin 7, Anglerfish 6, Deepshell 4. Of the runs reaching each wave, 23% die at wave 4, 32% at 5 and 52% at 8. |
| `stage1-*` | Stage 1 of the design review (through c8a3542 and the shot-type shaping): cause of death, Dying Breath gate, free pools, skip mends, banish, the molt pick, tide rewards | 200 runs per creature, seeds 1001-1200 (the `ov` seeds), Threat 0. 156 wins of 1,200 against 82 for `ov`: Medusa 8 to 26, Eel 45 to 73, Moray 12 to 30, Spitfin 7 to 14. Wave 5 hazard 32% to 23%, wave 8 52% to 47%. Before the swarm pressure change (9e6018a). |
| `boss12-*` | the boss rework (boss.lua patterns, roaming, charges, dives), after 11 rounds of tuning; the bot reads a charge's lane and a curving shot's arc | 60 runs, seeds 1-60. Same seeds, so each run matches its `boss0` twin until the first boss. |
| `w68-tiger-*` | W68: the Tiger (`harpoon_eel`), the build bot (`build`), before W65 (`953f9bf`), after it (`f2cb835`), and with W68's bite-kill refill cost (`killregrow`, `BITE.KILL_REGROW` 0.25, with Lampreys at 0.5x) | 240 runs each, seeds 1-240, Threat 0. Past the first boss 150 / 166 / 153, won 92 / 100 / 92. Seeds 1-36 alone gave W65's drop (24 to 18 past the first boss), which the other 204 seeds reverse (126 to 148): seed noise. |

The current report: `lovec bot report v05c-spitfin v05c-harpoon_eel v05c-moray v05c-glass_medusa v05c-deepshell v05d-anglerfish-a v05d-anglerfish-b v05d-anglerfish-c`.

"stuck" means the run hit the bot's one-hour game-time cap; it is not by itself a softlock (the remaining one, Glass Medusa with Roe Mortar on seed 119, was still progressing).
