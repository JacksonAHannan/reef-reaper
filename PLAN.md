# Reef Reaper: roguelite rework plan

Task record for the multi-session rework. Update the checklists as work lands.

## Goal

Turn the fixed-grid shooter into a run-based **fragile power fantasy**:
- Reef-creature swarms fly in formation and swoop in curved dives (all designs are original).
- You draft upgrades that stack and evolve until your ship clears the screen, yet one unshielded hit ends the run.
- Permanent Workshop power carries the long climb to a first win.

## Overnight work (2026-11-30, the owner's standing approval)

The owner, going to sleep: "I'm going to pre-emptively approve whatever
you're doing for the rest of the bosses ... drastically increase the item
variety, adding two more of every kind of body part to every family in the
item pool. I want all art to be queued up for the art bot ... research
visual clarity for enemy projectiles ... You have my approval on all
recommendations."

- [x] Jellyfish boss: mechanics, code drawing, dev key F11 (88a3bf6).
- [x] Projectile clarity: research/projectile-clarity.md; shots drawn last,
  dark halo and rim, magenta hostile fire, meat lit amber, ENEMY SHOTS
  setting (660e38c).
- [x] Art queue: art/QUEUE.md (every art job, in order).
- [x] The card expansion: 126 cards (research/card-expansion.md), part by
  part, each with tests (tests/test_cardfx2_<part>.lua); behaviours in
  cardfx2.lua; cards.lua MORE (Maw 7360efa, Spine 839b222, Fins 35b1ba1,
  Gills 24f7cde, Eyes 999c73d, Belly d36d81c, Hide 20f3365, Heart 2f78f62,
  the Crest after). 232 cards in all. Their pictures: art/QUEUE.md job 5.
  Found on the way: the cards' tick never ran in the meat collection (fixed);
  the Eel's burst tripped on a list shrunk by kills (707750c).
- [x] Jellyfish: its art (7318543), the first depth's boss (1e8960d, e31de10).
  Health 450 (2.1x the old: the lab's dps is an ideal; see the lab's notes).
- [x] Eel boss (f27359f): the oar, the parry; the squid (904432f). Their art
  contracts are in art/STYLE.md (art/QUEUE.md jobs 2 and 3).
- [x] The lab committed; its readings and what is left are under "The
  scaling lab".
- [ ] The owner's playtest of the three bosses (feel, health, the parry),
  and the card expansion in play.

## Itinerary (the owner, 2026-12-01, playtesting)

- [x] Shrapnel Bones: a splinter takes 40% of a fish's health (7a4b157).
- [x] Fish health compounds +20% a wave (41aad1b).
- [x] The dash: 220 px over 0.24 s (b81da9c).
- [x] Bosses as large predators hunting (747242e; the owner's picks): sharp strikes
  after a readable wind-up, attacking more often, slow area patterns rarer;
  a parry on every boss (a dash bite on a limb mid-strike: 5x, the strike
  breaks, the core opens 1.5 s); a close dodge (dashing through a strike as
  it lands opens the core 1 s); stalk, coil, lunge (drifting toward and round
  the creature at a hunting distance, eye or maw following it; the lunge a
  held coil, a committed strike, an overshoot and a punishable recovery).
- [x] The shop: six cards to buy (seven with the Third Eye), and a card for
  an open, empty body part weighs 1.5x there.
- [ ] More variety again: either more families, or more cards per family in
  each body part (the owner's choice to make; after the expansion of 126).
- [x] The shop fills the 16:9 view, its cards in two rows of three (77f8de8).
- [x] The stat pick laid out like the shop: the body's side, each buff's
  stat now > after, the focused card's every change beside the creature
  (d22a1c1).
- [x] The jellyfish reworked (the owner's pick, the drifting net): eight
  flowing tentacles of 40 links; only what crackles hurts (the tips; the
  bell as it jets; every tentacle once the overcharge's telegraphed light
  has run down them); moves jet, lash, double, grab, spin (phase 3
  overcharged), overcharge; the closed bell takes 35% of a hit, open (a
  recoil, a parry, a close dodge, spent) all of it; its bell glows and
  strobes with the music.
- [x] Boss fights that keep you moving (the owner's picks, 2026-12-01;
  bosskit.lua): armor that regrows (30% of the core, after 1 s unhit),
  strings of moves with snap tells and a 2.2 s open recovery, the chase to
  each move's range, from phase 2 marks (0.75 s fuse) and summons (3 at
  most), and a channel each (jelly overcharge, eel gulp, squid ink) that
  three dash bites break, or the boss enrages. Measured: tells 50% of a
  fight (was 75%), 0.67 s on average (was 1.0); open 33-44% (was 12-36%).
- [ ] The owner's playtest of the boss rework; tune the armor share, the
  recovery and the tells by it.
- [x] Arena boss patterns (the owner's picks, 2026-12-01, from
  research/arena-boss-patterns.md): painted lanes, the boss's next string
  chosen by where the creature is, hits where it was, wall ricochets; the
  jellyfish's tip curtain, bouncing jet and stabs; the eel's ricochet lunge
  and triple slam; the squid's position-chosen volleys, ink lanes and its
  turning-beam finisher. (a108276, 8388b16, 416f67c)
- [x] Every level costs the same 80 meat (the owner, 2026-12-01: so that
  +meat means something). (12215cc)
- [x] Level pace (the owner's analysis of a Moray run, 2026-12-01: "Meat
  scaling was the problem, way too many levels"; about 39 levels by wave 5
  where the plan had 6). Their picks: a level costs 80 x (1 + 0.4 a wave
  after the first), the same for every level of a wave; the Moray's Jaw
  kills pay plain meat; Hungrier stops at 5 stacks; the chain's meat at
  x1.5. The wave model's estimate: a Moray about 24 levels a run (36 with
  Hungrier at 5), a Spitfin with Gut 5 about 19; was 87-228.
- [x] The Moray (the owner, 2026-12-01): no spit, its Jaw its weapon
  (every 2 s; damage, rate and speed buffs go to it; Wider Jaw its own),
  and a Jaw cracks a boss's armor off. Extra Dash for everyone (to 3).
- [x] A new post-boss reward screen and the free upgrade (the owner's
  picks, 2026-12-01):
  - [x] The boss's spoils in the shop's layout, headed by the boss's name:
    the body on the left, the three rare or epic cards in the middle, the
    pane on the right; take one free, or pick a grown card on the body to
    upgrade it free instead; reroll and banish as in the shop.
  - [x] The Blood Tide's free upgrade becomes a token for the next shop
    ("1 FREE UPGRADE"; an upgrade there reads FREE until it is used); its
    screen goes.
- [x] Ink: Crossfire (the owner's pick, 2026-12-01, from
  research/item-rework-study.md, local). Inked fish stop firing at the
  creature; their shots hit the nearest other fish instead, for its damage
  (plain hits, 4 a second at most). Rank 2 Deep Ink: ink lasts 50% longer
  and inked fish take 10% more; rank 4 Phantom (was rank 2); rank 6
  Spreading Ink: a crossfire hit inks. (Ambush already pays 20-40% on
  inked fish; left as it is.)
- [ ] Ink: clouds and cover (the owner's rework, 2026-12-04: "if a build is
  strong enough to hit the back line ... its usually just killing them
  before they have an opportunity to hit other creatures"; the design in
  research/ink-rework.md, local; their picks). Built: ink.lua. Ink is on a
  fish or in the water (a cloud), and two rules hold for both: it takes
  enemy shots (they become your plain glob at the nearest fish or the
  boss's nearest open part, 6 a second across all ink, the rest wiped) and
  fish can't see you through it (an inked fish dives where you were as it
  was inked; in a cloud every fish's aimed shots and dives, and a boss's
  aimed shots, go where it last saw you, until 0.3 s after you leave; a
  boss's body attacks still find you). Ranks: 2 Spilled Ink (an inked fish
  that dies spills a cloud), 4 Cover (each dash begins in a cloud; the
  first hit after leaving one deals 50% more), 6 Black Tide (taken shots
  ink what they hit); were Deep Ink, Phantom, Spreading Ink. Card upgrades
  (the owner's pick, one card each): Sepia Spit III, a fish you ink fires
  at once its own attack on its school (a bonehelm's fan, a lanternmaw's
  bolt); Far Sight III, a hit that inks runs on to the 2 fish behind. The
  wipe cards take shots or leave clouds instead (Ghostwater, Shroud Spit,
  Snuffing Gut, Ink Lines III, Ink Trail III, Slipstream III, Escape Reflex
  III, Tidal Heart III; Ink Gland, Ink Heart, Ink Bladder, Sea Hare, Ink
  Gut III, Slip Skin III, Ink Sac III, Sepia Crest III); the Ink Banner
  retiered. Tests: tests/test_ink.lua, test_ranks, the cards' own, and
  test_clear (clouds fade in the clear). Left: the art (your ink cloud,
  drawn now from the elites' ink lobes, thinner and rimmed in Ink's
  colour; the look of you hidden, now a ring; both stand-ins in main.lua),
  a lab pass on the Ink cards, and the owner's playtest.
- [x] Enemy lighting to the jellies' standard (the owner, 2026-12-01): the
  glow layers redrawn (art/QUEUE.md job 10: all eight newer fish light
  35-45% of their bodies), and the newer fish trailing light from their
  tails, fins or spines through the tentacles' system (the owner's pick;
  the riftworm, rooted in the seabed, has none).
- [ ] Creature builds (the owner's picks, 2026-12-01, from
  research/creature-builds-study.md, local):
  - [x] Stat upgrades: Swifter Spit retired; Venomous and Acidic fire from
    the glow and the dash burst too (the glow at half chance) and are
    offered to the Eel and the Anglerfish; Sharper named for what it feeds
    (the Medusa's "sting and poison", the Anglerfish's "glow burn"); each
    creature's own: the Spitfin's Piercing Spit, the Eel's Wider Burst and
    Longer Lunge, the Moray's Deeper Gullet (for Swifter Jaw), the
    Medusa's Lingering Venom and Numbing Sting, the Deepshell's Thicker
    Nacre and Wide Gullet, the Anglerfish's Drawing Glow.
  - [x] The Moray's Jaw marks a ring: fish its strike reaches but does not
    swallow, out to 1.5x its bite, take its on-hit marks; its glob cards
    (the Spine's 14 and Nacre Throat) leave its pool; three Spine cards
    take its Jaw instead (Bursting Globs, Flash Bulbs, Acid Lance), as the
    harpoon takes them, so its Spine keeps 6 cards.
  - [x] Dead cards: the Eel's 9 Spine glob cards get harpoon texts (they
    work on it); Shrapnel Bones reads "your damage" for the creatures with
    no spit.
- [x] The families' missing rank rules (the owner's picks, 2026-12-01):
  Acid 4 Brittle, Acid 6 Corrosive Sea, Light 6 Conduct, Spore 4 Seeded,
  Spore 6 Turncoat Tide, Shell 4 Coral Crown. Every family now has a rule
  at 2, 4 and 6.
- [x] The shop's information (the owner, 2026-12-02: "some way to see what
  the family set bonuses are, the family bonuses go off the screen in the
  shop, ... re-evaluate how the shop is sized for cards"; their picks,
  badges + rules on focus, tidy and enlarge; 26e3b7b): the offers 124 x 156
  (were 106 x 132), the pane narrower; the stats in two columns under the
  creature; all seven families as badges along the bottom (count, pips at
  2/4/6), focusable, the pane showing a family's ladder with the next rule's
  cards to go.
- [x] The lab's rerun on all 232 cards (2026-12-01; lab/out/cards.json):
  - [x] Death Bloom's bursts chained through a school (each big fish a burst
    killed burst again): its bursts are plain now (e12e4f0).
  - [x] Lure Gut's lures piled up with no limit: three at most, the owner's
    pick (2c78c56; the probe, Spitfin wave 4, III: duel 377 to 40 hp/s,
    school 5927 to 55; bare 7 and 11).
  - [x] Pearl Gullet gave any creature the Deepshell's shells, one for
    every fish its dash touched, piercing all (a Spitfin's out-hit the
    Deepshell's own): a borrowed shell hits 3 fish at most, the owner's pick
    (1a50535; the probe, wave 4, III, one fish: Spitfin 93 to 23.5 hp/s,
    Medusa 45 to 15; the Deepshell unchanged at 70). Its text corrected.
- [x] The Anglerfish (the owner, 2026-12-02: "way too weak ... Initial light
  needs to be both wider and kill lvl 1 enemies in two ticks. Attack speed
  stat upgrades should upgrade the ticks"; d91fe0b): measured, a wave-1 fish
  already took two pulses, wave 2-3 three, wave 4 four; their picks: burn
  1.25 (two pulses through wave 2), reach 130 px growing to 227, and Quicker
  Glow (+6% pulse rate). The lab, one fish: wave 2 8.7 to 12.0 hp/s, wave 4
  5.0 to 6.0. Its playtest still to come.
- [ ] The item and family rework: research/item-rework-study.md (local).
- [x] The crackle as every boss's cue for where it hurts (the owner: "some
  kind of consistent visual cue for where bosses do and don't do damage"):
  the eel's jaw (its lethal outer stretch; faint through the tell) and the
  squid's striking arms and club crackle with the jellyfish's arcs, and
  the crackle's sound rises as one nears.
- [ ] Sound design: research/sound-design.md (local) has the inventory,
  principles, mixing and an implementation order.
  - [x] First batch: music and effects volume settings; a minimum gap per
    effect; looped effects (Sound.loop); synth sweeps, electricity, thumps
    and noise in audio/tool; a tell for each attack (beam, pulse, mine,
    hook, ambush, brood); the jellyfish's charge, overcharge, discharge zap
    and its crackle, louder as a live tip nears the creature; the parry and
    close-dodge stingers.
  - [ ] The owner's listening pass on the first batch.
  - [x] Second batch (2026-12-01): the eel's tells (its jaw's creak, the
    lunge's coil, the gulp's suction) and the squid's (its mantle clock's
    tick on every flash, higher on the last; the spear's whine; the ball's
    and the ink's suck).
  - [x] Third batch (2026-12-01): a heartbeat under the mix with no chitin
    left (soft with one of several); a whoosh for fish swimming in,
    panned to their side; one falling sound for a fish attacking you
    (dives, lobs, ambushes, pilferers), panned; the families' voices
    (acid sizzles, ink whooshes, spores puff, Light's arcs crack); the
    music ducks under a boss's tell, a hit on you and a parry. (Effects
    can now pan: Sound.play's third argument.)
  - [ ] Still to come (was the Tier 1 rest): the low-chitin
    heartbeat, enemy dives against the dash, entry warnings panned, hazard
    loops; then the mixer's ducking and the card families' sounds.

Next step: the next unchecked item.

## Decisions (2026-11-27)

| Topic | Decision | Notes |
|---|---|---|
| Run shape | 12 waves, plus a boss after waves 4, 8 and 12 | 15 fights, about 20 minutes for a full run. |
| Meta-progression | Substantial permanent power | A finite Workshop with prestige resets; Threat levels for challenge. |
| Between waves | Free pick of 1 of 3 cards; scrap pays for rerolls | The same screen sells shield layers. |
| Movement | Formation-flying enemies that swoop in curved dives; free 2D player movement in the lower part of the arena | |
| Enemy theme | "Reef creatures" seen from above | Approved after the art pass. |
| Setting | **Ocean descent** (2026-11-27) | Runs start in the sunlit shallows and dive deeper each sector: Shallows (waves 1-4, Bloom Matriarch), Twilight (5-8, Shellwarden), Abyss (9-12, Tidemother). Reef creatures fill the shallows; deeper sectors get deep-sea creatures (new art). |
| Name | **"Reef Reaper"** (2026-11-28; the user's name, replacing the working title "Ocean Roguelike") | Window title, title screen, code headers, docs and save identity (`reef-reaper`; no saves existed yet) renamed. Folder and art file names (for example `orbit-defender.gpl`) are unchanged. |
| Player | **A creature, not a ship** (2026-11-28) | An original abyssal bio-weapon creature. The user gave a reference creature, used as an archetype only: no likeness. Same sprite contract (entity names, frame, pivot, hitbox, animations). The shot becomes a bio glob. |
| Mutations | **Ships and upgrades change the creature's look** (2026-11-28) | Each ship is a distinct creature form. Upgrades grow visible mutations at named sockets (maw, core, spines, gills, fins, tail; `_l`/`_r` mirrored), with three stages: 1-2 stacks, 3-4 stacks, evolved at 5. Sprites are `mut_<upgrade>` with `meta.sockets`, `meta.layer` and `meta.upgrade`; the engine draws them in Phase 3. |
| Backgrounds | **Depth backgrounds** (2026-11-28) | Banded water on the 320x240 art grid in palette colors, light rays in the shallows, and marine snow that glows in the abyss. Blends between sectors. |
| Repo | git, `runtime/` ignored | Branch chain: main → `phase-0-foundations` → `art-set` → phase work. |
| Evolutions | **New behavior** (2026-11-28) | Evolving changes how an upgrade plays, not just its numbers. Pierce → **Skewer** (globs pass through everything and splash acid). Spread → **Spore Storm** (7-way fan plus a 12-glob ring every 2.5 s). Hull Plating → **Living Carapace** (every shield break sets off a free Bomb). |
| Difficulty | **Final difficulty now** (2026-11-28) | Tune toward the 25+-runs-to-first-win target even before the Workshop exists, so a Phase 3 win is expected to be rare. |
| Sharing | **Later** (2026-11-28) | A Windows zip (fused exe) plus a `.love` file, built when the user wants to share. A web build (love.js) needs audio testing first. |
| Theme | **Fish cannibalism** (2026-11-28) | Darker tone: each run you are a small predator killing and eating other fish, growing bigger and more monstrous. Upgrades rename to body parts and organs (e.g. shields become **chitin layers**). Enemies redrawn as predatory, monstrous fish. |
| Economy | **Meat is experience** (2026-11-28) | Scrap becomes **meat**. Eating it fills a growth bar; levels are **banked during a wave and spent at wave end** (1 of 3 mutations per level). This replaces the scrap draft and the shield shop. Rerolls become limited charges. |
| Dash kills | **Dashing through a fish kills it** (2026-11-28) | A dash bite kills any regular enemy it passes through and pays extra meat. |
| Items | **Trophies unlock evolutions** (2026-11-28) | Wave clears grant **trophies**: unique items, one each. Evolutions need a maxed mutation **plus** its partner trophy. |
| Growth | **Molt at each new depth** (2026-11-28) | 3 forms per run: hatchling (Shallows), adult (Twilight), leviathan (Abyss). At each molt the creature grows, the camera pulls back about 1.5x, and enemies return as adult and then elder versions with the same behaviour. Everything on screen ends up about 17% smaller, so the arena holds about 1.5x more fish (about 120 → 180 → 270 per wave). |
| Swarm pressure | **No cap on simultaneous attackers** (2026-11-28, user decision) | Late waves should feel like a bullet hell as power scaling kicks in. Dives go out as **schools** (a leader plus row-mates in a line) every time the dive timer fires, with no limit on how many hunt at once. The enemy-shot ceiling climbs from 8 at wave 1 to 52 at wave 12. Overrides the "cap simultaneous attackers" suggestion in `research/enemy-design.md`. |
| Creatures | **Several starting creatures, each with its own core mechanic** (2026-11-28) | Shared upgrades build on each creature's mechanic differently (each plays differently; research in `research/creatures-and-shots.md`). First one decided: a creature that **kills only by dashing**, sets off an **area burst at the end of each dash**, and **starts with two dash charges**. Its Jaw is dash-flavored (user choice): spending a charge makes the next dash a "gorge" with a much bigger end burst, which also keeps the rescue save. Replaces the earlier ships idea (own weapon plus exclusive upgrades). |

## Design direction (design Q&A, 2026-11-27)

| Topic | Answer | What it implies |
|---|---|---|
| Core feel | **Power fantasy** | Builds are meant to clear the screen. Enemy count, HP and pressure scale up to match. |
| Threat | **Dives first; bosses bring patterns** | Regular waves kill by swooping and ramming plus a few aimed shots. Bosses are the bullet-pattern fights. |
| Getting hit | **One hit + shield layers** | No lives. A hit removes a shield layer; with no layers left, it is fatal. A new profile starts with 1 layer. |
| Shield recovery | **Pickups and scrap only** | Layers never refill on their own. |
| Shield source | **Shop + rare drops** | The draft screen sells a layer for scrap, at a price that rises per purchase in a run. Motherships and bosses drop a shield cell you must catch. |
| Swarm size | **Formations that swell** | About 30-40 enemies early, growing to about 80-120 by wave 12 through mid-wave reinforcement flights. |
| Controls | **Auto-fire; Dash + Bomb** | Guns always fire. Dash darts through danger. The Bomb, charged by kills, wipes bullets and nearby enemies. |
| Bomb save | **Rescue window** | A fatal hit slows time for about 0.3 s; pressing a charged Bomb in that window saves you. |
| Combo | **Pays scrap + Bomb charge** | Consecutive hits multiply scrap drops and charge the Bomb faster. Score is kept for records only. |
| Upgrade growth | **Evolve at max stacks** | Upgrades stack to about 5. Maxing one (sometimes with a partner) evolves it. |
| Ships | **Own weapon + exclusive upgrades** | Each ship has a starting gun and 3-4 upgrades/evolutions only it can draft. |
| Failed-run payout | **Cores by progress + scrap** | Cores come from waves, bosses and kills; unspent scrap converts at a low rate. |
| First win | **25+ runs** | The Workshop is the main progression. |
| Workshop | **Finite + prestige reset** | It maxes out, then can be reset for a permanent multiplier. |
| Long term | **Prestige + Threat; endless later** | Endless mode comes after launch. |
| Run length | **About 20 minutes** | Waves about 60-75 s, bosses about 2 min. Early deaths take 3-8 min, so a 25-run climb is roughly 4-6 hours. |

**Scrap has three competing jobs:** rerolls, shield layers, and banking toward Cores. Balancing that tension is the heart of the economy.

## Run loop

```
Hangar ─► waves 1-4 ─► Boss ─► waves 5-8 ─► Boss ─► waves 9-12 ─► Boss ─► Win
            during a fight: eat meat → levels bank up; dash bites, the Jaw
            after each fight: one mutation pick per banked level (R = reroll, 3 a run),
                              a trophy every 2nd wave; a molt at each new depth
            death or win → Cores (progress) → Hangar
```

## Systems

- **Enemies:**
  - Drone: flies in and dives occasionally.
  - Diver: dives often, with a wind-up.
  - Plated: 3 HP anchor that warps in and never dives.
  - Sniper: anchor that warps in and fires a telegraphed aimed shot.
  - Splitter: splits into 2 minis on death.
  - Mothership: crosses the top and drops a scrap jackpot and sometimes a shield cell.
  - Bosses (Bloom Matriarch, Shellwarden, Tidemother): built from parts that can be destroyed; they bring bullet patterns.
- **Player:**
  - free 2D movement in the lower zone, auto-fire
  - shield layers instead of lives
  - Dash (Shift; brief invulnerability and a cooldown)
  - Bomb (charged by kills, plus the rescue window)
  - scrap pickups that must be caught
  - combo feeding scrap and Bomb charge
- **Draft and shop:**
  - 3 cards; `R` rerolls for scrap; skipping gives scrap. Shield layers are for sale at a rising price.
  - Rarities: common, rare, epic, keystone, shown by label and frame ornament, not color alone.
  - Upgrades stack to about 5 and evolve.
  - Starter upgrades: Rapid Fire, Heavy Rounds, Pierce, Twin Cannons, Spread, Velocity, Ricochet, Hull Plating (+1 max shield), Deflector, Evasive (longer invulnerability after a shield break), Thrusters, Magnet, Salvager, Escort Drone.
  - Keystones: Overcharge (heat builds from auto-fire), Glass Cannon, Chain Reaction.
- **Stats:** always recalculated from ship base + Workshop + run upgrades (`stats.lua`), never edited in place.
- **Meta:**
  - Cores.
  - Workshop: finite power track (Hull, Cannons, Reactor, Engines, Salvage Bay, Reroll Stock, Extra Card, Revive), plus a prestige reset for a permanent multiplier.
  - Ships: own weapon plus exclusive upgrades.
  - Armory: unlocks upgrades into the draft pool.
  - Threat 1-10.
  - Records.
- **Saving:** `save.lua` on the presentation side (uses `love.filesystem`). `game.lua` stays free of LÖVE calls: it takes a plain profile table and reports a run summary. Saves are versioned and keep a backup copy.

## Phases

Each phase ends with the game playable.

The order changed after the design Q&A. Movement, health and controls all changed, so the flight and survival feel comes first; building the draft on the old controls would mean doing it twice.

### Phase 0: Foundations (done)
- [x] git repo + baseline commit `527663c`
- [x] Seeded per-run randomness (`rng.lua`)
- [x] Player stats derived by `stats.lua`
- [x] Enemy `type`/`hp`, bullet `damage`, `hit` event
- [x] Headless test runner (`Test.cmd`): 21 tests
- [x] Committed `05eaa3f` on `phase-0-foundations`

### Phase 1: Flight and survival feel (branch `phase-1-flight`)
- [x] Sprite loader (`sprites.lua`):
  - reads the manifest and draws at 3× with nearest filtering
  - places each sprite by its hitbox center
  - flame layer under the bank and dash frames, mirrored for right
  - falls back to shapes if the art can't load
- [x] Interceptor (idle, bank, dash smear, shield bubble) and Drone sprites on today's fleet. Sprite effects: muzzle flash, hit spark, explosions, shield break.
- [x] Free 2D movement in the lower zone (y 400-656), normalized diagonals, auto-fire
- [x] Shield layers replace lives:
  - Start at 1 layer.
  - A break clears enemy shots within 180 px and gives 1.3 s of invulnerability.
  - Ramming kills the enemy and costs a layer.
  - A hit with no layers is fatal.
- [x] Dash: Shift, 130 px in 0.12 s, untouchable during it, 0.9 s cooldown
- [x] Bomb: Space, charged by 30 kills, clears all enemy shots and hits enemies within 260 px for 6 damage
- [x] Rescue window: 0.35 s after a fatal hit while charged. The simulation holds still and the renderer slows effects to sell it.
- [x] HUD: shield slots, Bomb meter ("BOMB READY"), Dash icon. Controls text updated. Space no longer restarts from game over.
- [x] Synthesized sounds: dash, bomb, bomb ready, rescue
- [x] Controller support (`controls.lua`, joystick module enabled in `conf.lua`):
  - Move: left stick (analog, radial deadzone 0.25) or D-pad.
  - Dash: A/Cross, RB/R1, RT/R2. Bomb: B/Circle, LB/L1, LT/L2. Pause: Start/Options or Back/Share.
  - Start: Start/Options or A/Cross. Restart: Start/Options only.
  - Prompts follow the last device used, with PlayStation names for PS pads. A pad already connected at launch sets them.
  - Checked with 6 headless tests and a fake-gamepad harness run against the real `main.lua` (17 checks).
  - Rumble not added yet.
- [x] Tests: 40 headless (dash, Bomb, rescue, ramming, zone limits, assets). A forced-state render check covered title, shield break, rescue, bomb, wave clear, pause and game over.
- [x] Fixed: the art tool wrote `break` as a bare key, so `manifest.lua` didn't load. Keys are now escaped, and the build fails if the generated manifest doesn't load.
- [x] **Playtest:** done when flying, dodging and bombing feel good against today's fleet. (Reconciled 2026-11-29: the swim and turn feel was approved in playtest; later rounds tune the rest.)
- [x] Fixed (2026-11-29): on a 150%-scaled display the 960×720 window opened at 1440×1080, its footer behind the taskbar, and Windows stretched it blurry.
  - `conf.lua` now declares the process DPI-aware (LÖVE 11.5's `highdpi` does not on Windows).
  - Windowed, the game opens maximized: it fills the monitor above the taskbar on any screen. The user: "scale the window so that it fits the full monitor"; an exact-4× 1280×960 window was too small for them.
  - Measured here: client 1920×974, the 4:3 view 1299×974. It restores to the largest 4:3 window that fits.
  - Fullscreen fills the height (1440×1080), drawn at the real resolution, not stretched.
  - The 4:3 view keeps bars at the sides of a widescreen, as it always has.
  - Other systems keep 960×720.

### Phase 2: the formation swarm (branch `phase-2-swarm`)
- [x] Flight (`flight.lua`): constant-speed, turn-limited steering through waypoints gives smooth arcs.
  - Entry paths "sweep" and "drop", mirrored per side.
  - Enemies home onto their slots.
  - The formation sways (28 px) and breathes (±6%).
- [x] Waves as data (`waves.lua`): letter grids (D/V/P/S) plus a budget and pacing per wave, defined for waves 1-12 and extrapolated beyond.
  - Budgets: 30 → 120.
  - Reinforcement flights refill empty slots, so waves swell.
- [x] Enemies:
  - Drone: dives sometimes.
  - Diver: wind-up, fast homing dives, one aimed shot.
  - Plated: 3 HP, warps in, fires straight down.
  - Sniper: warps in; a 0.85 s telegraph locks the aim, then a fast bolt.
  - Mothership: crosses from wave 3, 4 HP, scrap jackpot, 40% shield cell.
  - Dives exit the bottom and return from the top. The last few enemies of a wave get aggressive.
- [x] Scrap and shield-cell pickups sink like debris and are caught by flying through them (pickup radius stat). The ship can still collect between waves. A spare cell at full shields gives 5 scrap.
- [x] Kill chains: each kill within 1.6 s extends the chain. Multipliers: ×1.5 at 5 kills, ×2 at 15, ×3 at 30, applied to score, scrap and Bomb charge. Losing a shield ends the chain. Diving kills score double.
  - Changed from the plan's "consecutive hits, reset on a miss": with auto-fire, misses are constant, so that rule would never pay out.
- [x] The marching fleet and its invasion line are gone; pressure comes from dives and shots.
- [x] Presentation:
  - Heading frames turned in quarter steps for 16 directions (`Sprites.heading`).
  - Warp-in, Diver wind-up, Plated damage states, Sniper charge and recoil.
  - Telegraph line, rotating bolts, a mirrored Mothership, spinning scrap.
  - HUD scrap counter and combo readout.
- [x] 7 new sound effects (dive, warp, sniper charge and shot, pickup, shield up) plus a looping Mothership rumble.
- [x] Tests: 70 headless tests, plus a render check of entry, formation, dive, warp, telegraph, bolt, Mothership and jackpot.
- [x] Depth backgrounds replace the starfield.
  - Drawn into a 320x240 canvas and scaled 3x: rippling palette-color bands, faint light rays in the shallows, marine snow that glows in the abyss.
  - `Waves.sector` maps waves 1-4, 5-8 and 9+ to Shallows, Twilight and Abyss; the water glides between depths over about 3 s.
  - Verified by render at all three depths and mid-blend.
- [x] Renamed to "Ocean Roguelike" (working title).
- [x] **Playtest (2026-11-28):** the user approved it ("really, really good"); no tuning requested. Committed as `d67dffc`.
- [x] Shield cells use the HUD shield icon as placeholder art (art backlog). (Reconciled: the `chitin_shard` sprite replaced it.)
- [x] Bosses arrive in Phase 4; until then wave 4 leads straight into wave 5. (Reconciled: Phase 4 is done.)

### Phase 3: Run loop (branch `phase-3-run-loop`)
- [x] `upgrades.lua`:
  - 11 upgrades that stack to 5.
  - Common: Rapid Fire, Heavy Rounds, Velocity, Thrusters, Magnet, Salvager, Evasive. Rare: Pierce, Spread, Hull Plating. Epic: Twin Cannons. Weights 10/5/3.
  - Stat effects go through `Stats.derive`. The shot pattern is rebuilt from the stacks after each pick: spitters straight up, the Spread fan from the maw.
  - Twin Cannons and Spread add on odd stacks (2/3/4 spitters, 3/5/7-way fan) and spit 10% faster on even stacks.
  - Deferred: Ricochet, Deflector, Escort Drone, and the keystones (Phase 6).
- [x] Three evolutions at 5 stacks: Skewer, Spore Storm, Living Carapace.
- [x] Draft after every cleared wave:
  - A 2 s catch window, then the world holds still.
  - Take 1 of 3 cards. Reroll costs 5 scrap, +3 per reroll within a draft; it shows different cards while enough remain.
  - Buy a shield layer for 20 scrap, +15 per purchase in the run, up to the maximum. Skip pays 8 scrap.
  - Draft cards draw from their own random stream, so rerolls never change the swarm.
- [x] Clearing wave 12 wins ("victory"). Game over and victory show a run summary: waves cleared, depth, time, kills, best chain, scrap collected, score, mutations.
- [x] Presentation:
  - Draft screen with nine-slice rarity frames (rarity shown by label and frame, not color alone), level pips and an "EVOLVES INTO" line.
  - Keyboard: arrows/WASD, 1-3, Enter, R, B. Pad: D-pad/stick, A/Cross, Y/Triangle, X/Square.
  - A 0.45 s input lock stops a Dash press from taking a card.
  - A toast after each pick; glob art by look (basic, heavy, pierce, spread).
- [x] Mutations drawn on the Spitfin at its sockets (`Sprites:drawMutation`):
  - Under or over the body, mirrored from `_l` to `_r`, following the bank and dash frames.
  - Each shows the stage for its stack count, or the highest stage drawn so far.
- [x] Fractional damage (Heavy Rounds, splash): Plated art rounds HP up; HP within 1e-9 of zero counts as dead.
- [x] Tests: 100 headless (upgrades, draft, shop, victory, weapon patterns, evolutions, summary, mutation placement math, draft controls, Phase 3 assets). A render check covered the draft, a denied purchase, an evolution, mutations in play, evolved fire and both summaries.
- [x] Measured at wave 12, 40 simulated seconds: mean sim tick 0.008 ms (no upgrades) vs 0.007-0.009 ms (maxed: 95 globs on screen), max 0.46 ms, against an 8.3 ms step. Drawing cost not measured.
- [x] **Playtest:** the card values, prices and difficulty are first guesses. Real tuning toward "25+ runs" needs the Phase 6 autopilot bot. (Reconciled: the bot exists; tuning continues under "Next step".)
- [x] **Dash rework (2026-11-28, from `research/dash-feel.md`):**
  - 155 px over 0.17 s (was 130 px over 0.12 s) on an ease-out curve. Full speed on the press, slowing to 120 px/s at the end, integrated exactly so it always lands on its full distance.
  - Full length whatever the stick tilt.
  - Then 0.05 s at 65% move speed. A Dash press is kept for 0.1 s while the cooldown finishes.
  - Invulnerability is still the dash plus 0.06 s (now 0.23 s in all).
  - Presentation:
    - three mint afterimages of the creature, mutations included (start, middle, end; drawn additively, fading over 0.18 s);
    - a rising bubble burst at the start and a bubble trail along the path;
    - a short pad rumble where supported;
    - the smear frames retimed to 67 + 103 ms across all four ships and the shipgen rule.
  - Not added (optional in the research): a start freeze and a screen kick.

### Phase 3b: Predator pivot (branch `phase-3b-predator`)
Checkpoint before the pivot: `4f93452` on `phase-3-run-loop`.

**Stage A (systems; playable with the current art):**
- [x] Meat replaces scrap; every kill drops meat (drone/diver 1, plated/sniper 2, mothership 8, times the chain multiplier). Meat is growth: level n needs 10 + 6(n-1) meat.
- [x] Levels bank during a wave. At wave end: one mutation pick (1 of 3) per banked level, then a trophy pick after every 2nd wave, then the next wave.
  - 3 reroll charges per run; skip passes a pick.
  - The shield shop is gone. Chitin comes from Chitinous Layer, Molt Husk and chitin shards (motherships, 40%).
- [x] Dash bite: dashing through a fish kills it outright (any regular enemy) and drops twice the meat. Tracked as "bitten" in the summary.
- [x] Trophies (`items.lua`), starter set of 8:
  - Barbed Tongue, Spore Pod and Molt Husk (the evolution partners);
  - Second Stomach (+1 dash charge), Lure Light, Blood Frenzy, Gorge, Ink Gland.
  - A partner trophy is offered twice as often once you hold its mutation.
- [x] Evolutions need max stacks plus the partner trophy. An unevolved max keeps its stage-2 mutation art.
- [x] Theme renaming:
  - Mutations: Frenzied Glands, Bone Spit, Jet Gills, Barbed Spines, Spore Sacs, Twin Maws, Chitinous Layer, Ink Sac, Tail Muscle, Blood Scent, Gluttony.
  - Shields are now CHITIN; "WAVE n DEVOURED"; title and summary copy (DEVOURED / VICTORY, fish eaten and bitten, meat, level).
- [x] HUD: level, growth bar and banked levels; one Dash icon per charge.
- [x] **The Jaw replaces the Bomb (2026-11-28, user request):**
  - A second jaw (inspired by moray-eel pharyngeal jaws; the user's reference was the Alien inner mouth, used as an archetype only) fires straight up from the maw like a rocket.
  - It swallows enemy shots it touches and strikes the first fish it meets or at the end of its 560 px reach. Every fish within 120 px of the strike is devoured, each as a bite (double meat). Then it snaps back.
  - Kills grow charges (30 each) that stack up to 3; one Jaw in flight at a time.
  - In the rescue window it also clears shots around the creature and gives 1 s of safety.
  - Living Carapace keeps its radial burst. HUD: JAW pips plus a growth bar; the chain badge moved under the HUD bar.
  - Placeholder shapes until the `inner_jaw`, `jaw_tether` and `jaw` HUD icon art lands.
  - Tune: one strike ate 11 of 24 drones in a render test.
- [x] **Dash past the zone ceiling (2026-11-28, user request):**
  - A dash can now carry the creature above its swimming zone, up to y 96, to bite into the formation.
  - Up there it can't swim higher, sinks back at 360 px/s, and can't be hit on the way down.
  - Ordinary swimming still stops at the zone top. Tests: 119.
- [x] **No wall at all (2026-11-28, user request "the wall halfway to the enemy school seems to be back; fix it for all creatures"):**
  - Every creature now swims freely from just under the HUD (y 96 x world scale) to the bottom of its home band, so it can swim into the school. Ramming still costs chitin.
  - The sink-back and untouchable-while-sinking rule is removed.
  - Dives aim at the creature's real height, so swimming high doesn't dodge them. Tests: 141.
- [x] Tests: 117 headless. A render check covered the HUD, a mutation draft with evolution hints, a trophy draft and the summary.
- [x] Trophy icons (`icons_items`) and re-themed mutation icons: after the synergy research settles the pool. (Reconciled: every one of the 118 items has its own icon in `icons_items`.)
- [x] Art (agent, 2026-11-28): the five enemies redrawn as monstrous predatory fish, with contracts unchanged and no new colours.
  - The fish: gnasher (drone), lancer (diver), bonehelm (plated, its plates breaking away to raw flesh), lanternmaw (sniper; the lure lights for the telegraph) and gulper (mothership, its belly stuffed with meat).
  - Also: `inner_jaw` (strike/snap) and `jaw_tether`; `meat` (tumble) and `chitin_shard` (pulse); the `meat`, `chitin` and `jaw` HUD icons. `--check`: 64 entities.
  - The Jaw head is drawn 9 art px lower so the bite lands on the strike point.
- [x] The Jaw eats meat (2026-11-28, user request): every piece it touches on the way, and every piece within its strike radius (including what its own kills dropped). Meat remembers the fish it came from (`src`). Tests: 131.
- [x] Art (agent): `meat_chunks`, static torn pieces of each enemy type (3 variants each, no tumbling; the code is ready). Then the four player creatures redrawn as dark, eldritch, predatory animals instead of ship shapes: Spitfin, Harpoon Eel, Glass Medusa, Deepshell. Swimming animation, re-placed sockets, no engine flame.
- [x] Art (agent, 2026-11-28 user request): a standard dark blood-and-bone UI kit, documented as a "UI standard" in art/STYLE.md.
  - `ui_panel`, `ui_button` (normal/focus/disabled), restyled `card_frames` (plus trophy and evolution frames), `ui_focus`, `ui_bar` and `ui_pips`.
  - Text: a `logo` sprite, plus pixel fonts (`font_pixel`, `font_pixel_small` with lower case, `font_pixel_large`).
  - Icons: re-themed `icons_upgrades`, a new `icons_items` for the 8 trophies, restyled `icons_evolutions`.
  - Menu screens: `bg_title` (a blood-covered reef with mutated creatures; deterministic generator) and optional `bg_menu`.
  - Committed as 64a5791 (kit and fonts), af7e07b (icons) and d428496 (backdrops). Not done: `icons_keystones` still uses the old energy imagery; the game doesn't draw it.
- [x] **UI kit wired in (2026-11-28).**
  - **Fonts:** `Sprites:font(name)` builds each ImageFont from a 3x nearest-neighbour upscale of its strip, so text measures and wraps in screen pixels. Roles: the caps font for the HUD, labels, buttons and minor headings; the small mixed-case font for body copy and small print; the large font for headings. Vector fonts remain the fallback when the art can't load.
  - **Kit:** bone panels (title, pause, wave clear, summary); bone buttons (normal, focus, disabled); the jaw cursor biting the focused card or button from both sides (on the draft screen replaced 2026-11-28, user request, by the rainbow focus below); `ui_bar` for the growth and Jaw bars (fills clipped through the transform); `ui_pips` on cards. The trophy and evolution card frames mark trophies and evolving mutations by shape. The logo and the `bg_title` reef are on the title. A shadow under text over the playfield.
  - **Layout:**
    - **HUD:** live state stays in the bar. The wave moves to a quiet row under it, mirroring the chain, and warnings (NO CHITIN, GORGE PRIMED) appear there only during play.
    - **Cards:** 330 px tall, holding 4-line bodies and 2-line footnotes.
    - **Title:** a controls table.
    - **Footer:** keys bright and actions dim; MUTED shows inline.
  - **Design library:** its general guidance was applied. It has nothing specific to pixel fonts or game HUDs. Contrast: dimmed ivory text now stays at 60% opacity or more, which is at least 4.5:1, WCAG AA.
  - **Checks:**
    - A scratch UI harness renders every screen with extreme content and flags missing glyphs, wraps and off-screen text.
    - A new test checks that the fonts cover every name and text; it fails when given a planted "→".
    - `Sprites:drawNineSlice` no longer allocates. Garbage is back to the pre-UI level, and draw time and draw calls are unchanged. Tests: 143.
  - **Later:** `bg_menu` behind pause and summary.
- [x] **Settings (2026-11-28, user request: UI scale and reduced motion).** A SETTINGS panel opens on the title or pause screen (O; the gamepad's View or Share button). Choices save to `settings.txt` in the save directory, parsed by the pure `settings.lua` (tested).
  - **HUD scale (100/125/150%):** the HUD, footer, toasts, the rescue prompt and the wave banner grow. The HUD switches to compact counters ("X3") and the footer drops low-priority prompts rather than overlap. Menus already fill the 960x720 canvas and pixel fonts can't reflow, so menus grow with the window instead: hence the fullscreen setting (F11).
  - **Reduced motion:** turns off screen shake, full-screen flashes, the camera glide, the card spring, lift and pulse, the jaw-cursor snap, and pulsing or blinking highlights. The invulnerability flicker becomes a steady see-through body, and eaten meat goes straight into the bar. Freeze frames, particles and dash trails stay. Any new menu motion must check `settings.reducedMotion` (or use `ui.wave` / `ui.t`).
  - Tests: 148.
  - **Fullscreen** (2026-11-28, user request "an option to go from windowed to full screen"; it existed but wasn't found): F11 or Alt+Enter toggle it from anywhere, including inside the settings panel; the pause screen shows "F11 FULLSCREEN"; the setting persists.
- [x] **Menu motion (2026-11-28, user request: menus as dynamic and stylized as possible).** All of it holds still under reduced motion.
  - **Tilted layers (`ui.layer`):** cards, buttons and panels are drawn crisp into their own canvas at the window's pixel density, then drawn smoothly with a lean, a scale and a darkened copy as a drop shadow. Rotating 1x pixel art directly with nearest sampling would shear it.
  - **Cards:** dealt in leaning, an idle sway, and a focus pop (a squash plus a two-frequency wobble that dies away). The shadow lifts with focus.
  - **Buttons:** the face rides above its shadow and presses flat when used; disabled buttons have no shadow. The focused label waves.
  - **Backdrop (`ui.backdrop`):** a psychedelic swirl shader behind the draft, pause, settings and summary. It's a domain-warped field posterised into bands, with glowing veins, rendered at art resolution. There's a palette per screen (draft neon violet and magenta, death blood, victory teal). It spins up when a card is taken. The colours are placeholders until the bioluminescence palette is settled.
  - **Wave headings (`ui.heading`):** letters ride a wave, the colour swings between two hues, and magenta and cyan ghosts split either side.
  - **Also:** the title logo sways with an RGB fringe, and the creature bobs. Panels pop in on a spring. Summary numbers count up, and the HUD score rolls up.
  - The footer now draws above menu backdrops, so the draft's prompts stay readable.
- [x] **Swimming in water, part 1 (2026-11-28, user request: hover, tilt, parallax and shadows as defining features of the main game).** Presentation only; the sim never reads it.
  - **Tilt and hover:** each swimmer's velocity is smoothed per frame (`fx.swim`). Enemies lean into sideways motion; idle fish bob and sway out of step. The creature's whole body (fins, mutations, chitin) leans up to about 24° toward where it swims; dash afterimages keep their lean.
  - **Seabed shadows:** every swimmer and piece of meat casts a dark silhouette offset away from a light at the upper left. Bullets cast none.
  - **Parallax:** the camera seems to follow the creature slightly. The far water (with 8 art px of margin, so no edge shows) and the shadows drift with it; soft near-camera motes drift the other way.
  - **Reduced motion:** no bob, sway or parallax; lean stays.
  - **Cost** (wave-12 benchmark, 2 runs each vs. HEAD): base swarm draw 0.49 → 0.60 ms and draw calls 35 → 44; maxed draw +8%. Garbage unchanged.
- [x] **Swimming in water, part 2: the creature swims on a spine** (`swim.lua`, pure and tested; `research/swim-animation.md`).
  - **The spine:** argonautcode's follow-the-leader chain, with each joint one link behind its parent and the bend clamped. Spitfin, Medusa and Deepshell have 5-6 joints; the Harpoon Eel has 9 joints and an eel wave.
  - **Facing** (revised 2026-11-28 after the user's playtest: "tighter turns", "a bit of resistance"):
    - The creature faces wherever it is actually moving this frame, all the way round, turning at 22 rad/s (an about-face in about 0.14 s). After 0.35 s at rest it settles back to facing up at 7 rad/s.
    - Globs still fly straight up the screen.
    - The sim never had inertia; the resistance was the old drawing (a smoothed velocity, 9 rad/s, a 43° cap).
    - On the spine the sprite uses its swim frames; the bank and dash-smear frames were drawn for an upright creature.
  - **Strafing:** the creature can strafe and a fish can't, so its own movement carries the spine with the tail lagging 10% (`Swim.translate`). Only the head's turning drags the chain into curves.
    - Tuned by measurement: about 23° of trailing curl at full strafe, settling in about 0.5 s.
    - Pure follow-the-leader would lay the body sideways (there's a test for this).
  - **Body wave:** a travelling wave at draw time, from 1.3 Hz at rest to 4.5 Hz at full speed. The fish envelope comes from Videler's saithe fit, scaled 1.4x. The eel's is flatter and shorter.
  - **Dash:** a C-start kick toward the dash side.
  - **Drawing:** the sprite and its bubble wake are drawn bent along the spine as triangle-strip meshes. Mutations ride their sockets on the bent body, and the seabed shadow is the same mesh, darkened.
- [x] **Bioluminescent enemies (2026-11-28, user request: "psychedelic... bioluminescent jellyfish... biopunk deep sea eldritch cyberpunk light").** References: `art/reference/deep-sea/` (30 openly licensed images) and `research/bioluminescence-visuals.md`.
  - [x] Art (agent): 7a, glow palette ramps; 7b, drone (Atolla), diver (comb jelly), plated (Periphylla), sniper (dragonfish or cock-eyed squid), mothership (vampire squid or siphonophore).
  - [x] **Code side of the art-to-code contract (ready before the art):**
    - **Facing:** `meta.faces = "up"` enemies turn to their heading in flight and pulse with the bell instead of bobbing (a quick rise in the first third of the cycle, a slow sink); schools pulse out of step.
    - **Glow:** an `X_glow` animation is drawn additively with a soft halo.
    - **Tentacles:** `meta.tentacles` roots become Verlet chains that trail and sway, drawn as glowing pixel lines in the ramp colour.
    - **Drawing order:** three passes (tentacles, bodies, glow), so draws still batch.
    - Verified under strict globals with stand-in data on the old drone; old art draws exactly as before.
    - **Cost, measured (wave-12 benchmark with ~127 jellies):**
      - The first version made per-segment `love.graphics.line` calls, 27% of the frame, and swarm draw went from 0.60 to 1.75 ms.
      - Now every tentacle segment is written into one vertex buffer through LuaJIT FFI float and int32 views and drawn in one call. Indexed writes only: pointer arithmetic and struct references allocated 45 KB per frame in the first try.
      - Poses are cached per drawn frame.
      - Result: swarm draw 1.16 ms, garbage 2.1 KB per frame, frame about 1.9 ms, roughly 11% of the budget. A full buffer upload costs 0.1 ms; data views were slower (0.5 ms), and the count argument is ignored.
  - [x] `fx.RAMPS` and the menu backdrops use the final palette (e814882): draft glow-blue and violet with magenta veins; pause cyan; death ember; victory cyan on teal.
  - [x] Art 7a: the glow palette (15 colours, prism from existing ones).
- [x] Art 7b: drone (Atolla), diver (Beroe comb jelly), plated (Periphylla), sniper (Malacosteus loosejaw), mothership (siphonophore). Meat chunks for the new bodies are next.
  - **Glow halo:** baked at load (`Sprites.bakeHalo`), with each glow frame blurred 5x5 within its own frame, so the halo hugs every lit pixel.
    - The first version scaled 1.6x about the centre and pushed far-out lights' halos (the siphonophore's float) away from them.
    - Four offset draws fixed that but cost too much.
    - All halos are drawn in one pass and all glows in the next, because the separate halo texture broke every batch when interleaved per enemy (283 draw calls).
    - **Measured** (wave-12 swarm draw, 2 runs each): four offsets 1.62-1.73 ms; baked but interleaved 1.75-2.05 ms (283 calls); baked, split passes 1.37-1.46 ms (61 calls).
  - Art 7b is complete, including meat chunks torn from the new bodies. The adult and elder forms wait for a go-ahead.
  - **HUD:** the wave label and warnings sit in the bar's middle gap when they fit. The quiet row under the bar had covered the mothership's lane (y ≈ 70).
- [x] **Dash recharge bar** (user request): a thin see-through bar over the creature's head while a dash charge regrows. It fades in, fills in mint over a pale trough, flashes when the charge returns, and fades out when all charges are full. It stays screen-up whichever way the creature faces.
- [x] **Local limits:** game.lua was at 193 of Lua's 200 top-level locals.
  - Split (2026-11-29): the swarm moved to `swarm.lua` (formation and waves, every fish's flight and dives, the director), with its constants, bound like traits.lua. game.lua is now at 155; main.lua is at 154.
  - The split changes no behaviour: replaying bot seeds 1-6 for every creature gives byte-identical results before and after.
  - The compile test catches an overflow.
- [x] Synergy research (2026-11-28, Sonnet): `research/upgrade-synergy.md`.
  - Proposes 8 tags (ACID, BITE, CHITIN, MEAT, FRENZY, SPORE, VENOM, INK), 20 mutations (11 existing + 9 new; 6 of them reuse unused `mut_*` art), 26 trophies (including 4 tradeoffs), 10 evolutions, 5 tag duos and offer rules.
  - Build-first list: a tag registry plus 11 items on existing systems. Poison (VENOM) is the first new system after that.
  - Flag: `leech_barb` conflicts with "layers never refill on their own".
- [x] Menu and card feel research (2026-11-28, Sonnet): `research/ui-feel.md`. Ranked techniques:
  1. juice pulse (decaying scale/rotation wobble on HUD values, cards and the player);
  2. spring-chased positions for cards and panels;
  3. per-art-pixel dissolve for deaths, picks and the molt;
  4. a "frenzy" flame meter by the growth bar;
  5. capped trauma shake (HUD excluded);
  6. soft drop shadows;
  7. pull-back rendering: world canvas at 3x, then linear-scaled (sharp bilinear);
  8. an effects settings menu (reduced motion, shake slider).
  - Avoid on the playfield: CRT, bloom, chromatic aberration, foil shines (they hurt bullet readability).
- [x] Playtest: level pacing (about 2 levels in wave 1), trophy cadence, dash-bite strength. (Reconciled: covered by playtest rounds 1-4; growth is now 6 n^2.)

**Stage B (growth and enemy scaling; started 2026-11-28):**
- [x] World scale per depth (`Waves.WORLD_SCALE` 1, 1.2, 1.44).
  - The arena, swimming zone, formation, entry paths and bounds scale.
  - Creatures and shots keep their world size, so on screen everything shrinks about 17% per molt and about 1.44x the fish fit.
  - At a molt the creature and sinking meat shift to keep their screen place, and a "molt" event fires.
- [x] Camera pull-back:
  - The world is drawn into a canvas at full size and shrunk onto the screen with linear filtering, anchored at the bottom centre. At scale 1 it's drawn directly, unchanged.
  - `viewScale` glides to the new scale over about 1.5 s, with a "MOLT: ADULT/LEVIATHAN FORM" moment.
- [x] Formations widen and gain rows with the depth (layouts resampled); budgets scale by the area: wave 5 is 101, wave 9 is 216, wave 12 is 249 (126 in formation at once).
- [x] Adult and elder forms (form = depth): 1.5x and 2x health, plus one trick each, from `research/enemy-design.md`:
  - gnasher: adults dive as a mirrored pair of schools; elders send three.
  - lancer: adults loop back up through the zone for a second pass; elders also drop a 3-pellet wake.
  - bonehelm: adults fire a 3-pellet fan; elders die in a ring of 6 slow shards.
  - lanternmaw: adults fire a second bolt 0.2 s later; elders a 3-bolt fan after a 1.0 s warning, with all three lines drawn.
- [x] Until their art exists, adults are tinted redder and elders darker.
- [x] Tests: 141, including a new `test_growth.lua` covering the molt, the world, health per form and every trick. Renders: the molt, Twilight, the Abyss and the rescue ring under the camera, all with no undeclared globals.
- [x] Measured at wave 12 (Abyss, 126 enemies), 40 simulated seconds: mean sim tick 0.02-0.05 ms, p99 at most 0.44 ms, against an 8.3 ms step. One 6.4 ms first-run spike (likely JIT warm-up or GC). Drawing cost not measured.
- [x] Art: adult and elder versions of the five enemies (all ten done 2026-11-28).
- [x] Art: the creatures' adult and leviathan forms (with sockets). (Reconciled: all six creatures have `_adult` and `_leviathan` sheets.)
- [x] More of the enemy research: new species per depth (Spineburr, Sporepuff, Lantern Shoal, Hookfang...), elite affixes, environmental threats (current, darkness, giant shadow, Riftworm). (2026-11-29, 9c8cfd4: the Spineburr, Lantern Shoal and Hookfang; Venomous, Ink and Flashstep elites; the Riftworm and the giant shadow with its gape (hazards.lua). The Sporepuff, the current and the darkness came earlier as the splitter and the tides.)
- [ ] Playtest: whether the Abyss density (249 per wave, unlimited schools) is a fun bullet hell or a wall; mid-tween readability of the shrinking art.
- [x] **Feel pass (2026-11-28, user request "maximize dopamine"; techniques from research/ui-feel.md):**
  - Particles are blood and bone, not sparks: blood mist that swells and thins, plus sinking droplets and bone chips. Rings are blood red.
  - Struck enemies flash white for 0.07 s. The kill sound climbs up to an octave with the chain.
  - Freeze frames (with a cooldown so they never stutter) on bites, Jaw strikes, gorges, chitin breaks, molts, mothership kills and evolutions.
  - Capped trauma screen shake (8 px; the world only, never the HUD).
  - Eaten meat flies into the growth bar, which eases and pops; the slurp climbs a note per bite in a feeding streak; level-ups pop the LV text.
  - Draft cards spring in staggered (ease-out-back), lift and pulse on focus with a tick, and burst blood when picked (bigger for an evolution).
- [x] Guard: `main.lua` hit Lua's limit of 200 locals in a chunk (the game would not start). Feel, camera and afterimage state now live in one `fx` table (186 locals), and a new test compiles the game's scripts. Tests: 142.
- [x] Twin Maws and Spore Sacs multiply (user request): every maw spits the whole fan, so 2 maws with a 3-way fan spit 6, and Twin Maws V with Spore Sacs V spits 28 per volley.
- [x] **Optimization pass (2026-11-28, user request: keep it lean for growing scope).**
  - **Method.** A frame benchmark (scratchpad, not in the repo) runs the real `main.lua` at wave 12 in the Abyss with the creature kept alive. Each of the two builds runs twice, and baseline and change alternate. It measures update, sim, draw CPU and present time (vsync off), draw calls, and garbage per frame. LuaJIT's sampling profiler (`jit.profile`) found the hot spots. A seeded old-vs-new equivalence run (maxed, Skewer with 476 acid splashes, and base builds; 40 checkpoints each) confirms the sim gives identical results.
  - **Baseline.** At peak load (126 fish, 463 bullets, 160 meat) a frame cost about 1.4 ms of the 16.7 ms budget, with about 124 draw calls. Most of the time went to the sprite draw calls themselves, the background (13%) and collision (6.5%).
  - **Changes:**
    - Shots vs fish use a uniform grid (64 px cells) once 24 or more globs are in flight, or Skewer is active. Below that, a plain scan is cheaper. Either way the same fish is hit, and Skewer's splash searches only nearby cells.
    - Bullets are culled and dropped with one compaction pass instead of a `table.remove` per bullet.
    - The formation list is reused rather than rebuilt every tick.
    - The water background redraws at 20 Hz of game time. It's art resolution, so it looks the same.
    - Particle tables are pooled.
  - **Result:**
    - Maxed build: frame −11% (sim −20%, draw −13%).
    - Base-weapon swarm: frame unchanged within noise, garbage −48% (4.0 → 2.1 KB/frame).
    - The shot pass now scales with globs times nearby fish rather than globs times all fish.
  - **Later, when there are many species on screen:** every sprite sheet is its own texture, so interleaved species break LÖVE's automatic batching. A texture atlas built by `art/tool` would keep draw calls flat. Not needed at 124 draw calls.
- [x] **Performance pass 2 (2026-12-04, the owner: "Lets revisit optimization and performance now").**
  - **Method.** The frame benchmark is now in the repo (`Bench.cmd`, `tools/bench`): the last commit's game in five scenes (wave 12 with the Spitfin bare and with the Spitfin's and the Anglerfish's lab builds at III, the squid, the shop with two families at 6), off-screen at 1920x1080 (the game's maximized window), vsync off. It times update, sim, draw and present; counts draw calls, draws batched and shader and canvas switches; and measures garbage. Switches: draw layers off (`BENCH_OFF`), garbage by function (`BENCH_ALLOC`), each function's own time in the slow frames against the rest (`BENCH_SLOWT`), LuaJIT's sampler (`BENCH_PROFILE`). Builds alternated, two or more runs each; with the lab's four processes running, single runs varied by about 0.4 ms.
  - **Baseline (9070223), wave 12:** the Spitfin bare 3.9 ms a frame (was 1.0 at the first pass), 305 draw calls (was 35), 28 KB of garbage (was 2); its build 7.0 ms, p99 19.6, 394 draw calls, 91 KB; the Anglerfish's build 7.9 ms, p99 20.6. The squid 1.6 ms; the shop 4.1 ms with 130 KB of garbage a frame. Draw is about two-thirds of a frame. The collector running adds about 0.3 ms.
  - **Where it goes:** about 3,000 sprite draws a frame at wave 12; the CPU's cost per draw is inside LÖVE's draw call (folding the sprite functions into one, and working a particle's look out once, measured no gain: reverted). The slow frames (about 1 in 125 over 14 ms) are a mass kill's many systems at once (the sim's own kill work +0.8-1.5 ms, particles +1 ms, the cards' ticks, tentacles, sprites), not one culprit. Switched off, the fish lights saved 134 draw calls and 0.76 ms, the tentacles 0.64 ms, the status shine 0.46 ms.
  - **Done (eff0e49, the owner's picks):** the fish lights sheet by sheet and the death dissolve in one shader pass: draw calls -20 to 25%, shader switches -40 to 75% (bare 30 to 7 a frame); the shop's garbage 135 to 107 KB a frame (Families.list kept per id, the card shader's sends reusing their vectors). Frame time: no change within the noise on this PC (the cost is the CPU's draws, not the calls); fewer calls and switches lighten weaker graphics chips.
  - **Not done:** the shop's layout, rebuilt three times a frame (most of its garbage), can't be cached safely (an action mid-frame would see the old one). Lighter tentacles (the owner passed on it).
  - **Re-measured (2026-12-05, after the night's fish, their forms and the longer waves; HEAD against 9070223, alternated, the art agent running alongside):** no frame-time regression beyond the noise (the Spitfin's build 6.1-6.7 ms a frame against 6.2-7.0; bare 3.4-3.7 against 3.5-4.2; the Anglerfish's 6.8-7.8 against 6.5-9.9; p99 15-21 ms in the built scenes, the mass kills, as before). But some frames drew 10,000-12,000 sprites against 3,000-5,500: counted by the line that drew them, 6,800 were fx.tellLine's art-pixel squares for the flank sweeps' lanes (two full-width dashed lines a lane, about nine lanes at once). Level and upright lines now draw each dash as one rectangle (pixel for pixel the same: 4,000 random lines, 1.67 million lit pixels, none differ): those frames' draws about halve (the bare scene's worst 10,370 to 5,500-6,300; the build's p99 9,700-11,100 to 5,500-6,100); frame time unchanged within the noise on this PC (fewer draws lighten weaker graphics chips). The benchmark also found the save bug fixed above (cda759b).
  - **Later, if frames need it:** fewer draws a fish (a body, its lights, tentacles, shadow and aura are each a draw), or the sim's kill work at a mass kill.
- [x] Art (agent; 0bc4523): blood-and-bone versions of explosion_*, hit_spark, hurt_burst, muzzle_flash and scrap_sparkle (no fire), then the UI kit and text.

### Phase 3c: Creatures (approved 2026-11-28; roster from `research/creatures-and-shots.md`)
Each creature has one core mechanic that the shared upgrades build on. Pools are tag-gated so no creature is offered cards that do nothing for it.
| Creature | Core mechanic | Art |
|---|---|---|
| Spitfin | Auto-fired acid globs; the Jaw | existing (`interceptor`) |
| Harpoon Eel | Kills only by dashing; an area burst where each dash ends; 2 dash charges; the Jaw primes a "gorge" dash with a much bigger burst (also the rescue save) | existing (`lancer`) |
| Glass Medusa | Weak stinging globs that venom or paralyse; stung fish frenzy and attack neighbours (needs status effects) | existing (`hornet`) |
| Deepshell | Dashing into enemy shots or enemies charges an especially powerful basic ranged attack (user's design) | existing (`bulwark`) |
| Anglerfish | No globs: an orbiting lure damages and pulls fish in (needs orbiters) | new |
| Moray | The Jaw is the main weapon (3 charges, faster recharge) plus a thin weak spit | new |

- [x] Step 1: the creature system (2026-11-28).
  - `creatures.lua`: art, weapon (glob/none), Jaw kind (launch/gorge), dash burst, provided tags, base stat modifiers.
  - Pick on the title screen with left/right or the D-pad; kept between runs.
  - Pools are tag-gated (`needs` on Barbed Spines, Spore Sacs, Twin Maws and Spore Pod).
  - Per-creature card remaps (`alt`); a 0.35 s floor on dash regrowth for every creature.
- [x] Step 2: the Harpoon Eel (2026-11-28).
  - No guns; 2 dash charges; dash bites as for every creature.
  - Every dash ends in a burst: 2 x damage within 80 px.
  - The Jaw primes a gorge dash (2.2x radius, 3x damage, swallows shots); a gorge charge is its rescue save.
  - Remaps: Frenzied Glands regrows dashes 12% sooner per stack; Bone Spit adds 0.8 burst damage; Jet Gills widens bursts 15%. Uses the existing `lancer` art.
  - Tests: 128.
  - Thin spots: only 8 mutations apply to it until dash-focused cards arrive (synergy list: razor_fins, puffer_gland, barracuda_fang, heart_of_the_eaten). Its mutation art rides the lancer sockets.
- [x] Step 3: the Moray (2026-11-28). The Jaw is its main weapon.
  - **Jaw:** regrows from 12 kills instead of 30 (`bombKills` x0.4), 3 charges, a 25% wider bite.
  - **Spit:** thin and weak (half damage, 30% slower).
  - **Remaps:** Frenzied Glands regrows the Jaw 12% sooner per stack; Bone Spit widens the bite 10%.
  - **Art:** draws the Eel's `lancer` art (`fallbackArt`, 10-joint eel spine) until its own `moray` art exists (queued after the adult and elder jellies).
  - Title notes come from each creature's `jawNote` and `spitNote`. Tests: 160.
  - Revised to the research spec (`research/creatures-and-shots.md`): starts with all 3 Jaw charges (`startJaw`), regrows twice as fast (15 kills), spits at half rate (full damage); keeps the 25% wider bite.
- [x] Step 4: statuses and the Glass Medusa (2026-11-28).
  - **Statuses** (game.lua; research table "Status effects"). Venom and frenzy only take HP; their kills resolve after the enemy loop and pay the player.
    - **Venom:** 1 damage per second x glob damage for 3 s, refreshed.
    - **Paralysis:** 1.5 s with no moving, diving, firing or charging; a bite pays +50% meat. The mothership is immune.
    - **Frenzy:** 4 s; bites the nearest fish within 110 px every 0.5 s.
  - **Glass Medusa** (`hornet` art): weak stinging globs (x0.6 damage). Every sting venoms, one in five paralyses (seeded RNG), and every third sting on a fish sends it into a frenzy.
  - **On screen:** a statused jelly's lights burn the status colour (acid, frost white, ember), via a small recolour shader on its glow and halo plus a wash over the body. Paralysed fish hang still, frenzied ones jitter, venomed ones drip. Tests: 170 (`tests/test_status.lua`).
- [x] Step 5: the Deepshell (2026-11-28, the user's design; `bulwark` art).
  - **Charging:** dashing through enemy shots swallows them, and dash bites count too. Each stores a shell charge, up to 3.
  - **The shell:** a stored charge turns the next volley into one huge glob (24x36) that pierces everything and hits 6x as hard. The plain spit is slow (x1.6 cooldown).
  - **On screen:** three amber pips over its head (next to the dash bar); amber sparks and a rising note on each swallow; a boom and a small shake on each shell. Tests: 177 (`tests/test_deepshell.lua`).
- [x] Step 6: the Anglerfish (2026-11-28). It spits nothing.
  - **The lure:** a glowing lure orbits it, 76 px out at 3.4 rad/s. It bites each fish it touches for 1.5 (each fish at most every 0.3 s), draws loose fish (diving, returning) toward itself, and swallows the enemy shots it meets.
  - **Stats and remaps:** new stats `lureCount`, `lureOrbit`, `lureSpin` and `lureDamage`. Frenzied Glands spins the lure faster, Bone Spit makes it bite harder, and Jet Gills widens its circle.
  - **On screen:** a code-drawn bioluminescent orb on a faint filament, flickering irregularly.
  - **Art:** its own `anglerfish` art (2026-11-28): a squat, warty body under a huge fanged gape, with the esca stalk on its snout (the lure's filament hangs from its tip). It bends on a 6-joint fish rig. The Moray's art landed the same day, on its 10-joint eel rig.
  - **Title:** non-spitting creatures show their own `weaponNote`. Tests: 184 (`tests/test_anglerfish.lua`).
  - **Thin spots to playtest:** no-glob offence may be weak against a full formation; Twin Maws for more lures (research) needs its glob gate reworked.
- [x] VENOM cards (Venom Glands, Red Tide Vial, Plague Bloom) and ORBIT cards (more lures) need their art. (Reconciled: every item has its icon and card art.)
- [x] Schools (2026-11-28, user feedback "the Eel feels weak... enemies go one at a time"):
  - Dives launch a leader plus its nearest row-mates, 0.12 s apart, all flying the leader's path in a line. Each swims back to its slot, so the formation keeps reforming.
  - School size by wave: 3, 3, 4, 4, 5, 5, 6, 6, 6, 7, 7, 8. No cap on schools at once. Tests: 130.
- [x] Enemy research (2026-11-28, Sonnet): `research/enemy-design.md`.
  - 18 regular enemies across the three depths (with adult and elder versions) and 8 elite affixes.
  - A wave 1-12 escalation plan and 4 environmental threats (current, darkness, a giant shadow, Riftworm ambushes).
  - Phase plans for the Bloom Matriarch, Shellwarden and Tidemother.

### Phase 4: Bosses
- [x] Part-based boss framework (2026-11-28): `boss.lua`, pure Lua.
  - **Parts:** each part has its own HP and box (from the manifest's `meta.parts`; mirrored parts flip about the centre column). Guards fire their own telegraphed attacks and shield the core while any lives; armour only soaks. Broken parts show their `*_stub`.
  - **Moves:** the core cycles one move list per phase, and phases switch at core HP fractions. Moves: aimed fans, rings, two- or three-arm spirals, and walls whose gap moves one step per volley. Every attack has a tell (part `*_tell` art, plus a closing amber ring).
  - **Size:** a boss grows with its depth's world scale, so deeper bosses loom larger on screen.
- [x] Bloom Matriarch, Shellwarden and Tidemother (2026-11-28), each with tells and bullet patterns.
  - **Simplified from `research/enemy-design.md` 2.7:** no summons (Spineburr, Fry, Bellshell escort), no Shellwarden charge, and no Tidemother decoy lure, thread arms or gulp yet.
  - **HP:** an estimate sized for fights of roughly 45-70 s. Playtest.
- [x] The full 15-fight run (2026-11-28): a boss after waves 4, 8 and 12. Beating the Tidemother wins.
  - **Every creature can hurt a boss:** globs (piercing ones hit each part once), dash bites and the lure (each at most every 0.3 s), dash bursts, and the Jaw (a flat 20).
  - **Contact:** touching a boss costs a chitin layer.
  - **Payout:** a broken part spills 4 meat. A beaten boss spills its meat and a chitin shard and grows a Jaw charge; the world then holds 4 s for eating before the picks.
  - **On screen:** the HUD names the boss, with a health bar under the bar. Tests: `tests/test_boss.lua`.
- [x] The boss art restyle to the bioluminescent direction (2026-11-28, art agent), keeping each sheet's contract.
  - **The bosses:** the Bloom Matriarch is a teal anemone mother; the Shellwarden a violet nautilus with photophores in its plate seams (its turrets are now claws); the Tidemother a black manta with a bone lure.
  - **Glow:** every part animation has an `_glow` layer, drawn additively with baked halos like the jellies (`fx.drawBoss`).
  - **Tells:** each ends on its fullest frame.
  - **Flag to judge in play:** the Tidemother's wing tells light a large area of cyan just before its ring fires.
- [x] The designed extras above, once the core fights are playtested. (Reconciled: superseded by the boss rework in round 2 below: charges, dives, roaming, layered patterns.)

### Phase 5: Meta-progression
- [x] `save.lua` (2026-11-28): the profile holds Cores, run and win counts, bosses beaten, records (best wave, score, chain, fish eaten, fastest win) and per-creature runs, wins and best wave.
  - **Format:** `profile.txt` of "key = value" number lines, parsed and never loaded as Lua, so a file cannot run code. Unknown keys and bad values are skipped.
  - **Safety:** each write first copies the last good file to `profile.bak`, and loading falls back to it.
  - **Structure:** pure except `Save.load` and `Save.write`, which take the filesystem (tests pass an in-memory one). Tests: `tests/test_save.lua`.
- [x] Cores payout (2026-11-28): 2 per cleared wave, 8 per boss, 1 per 25 fish and 20 for a win. These are estimates, to price once the Workshop exists.
  - **Dropped:** the planned scrap conversion, since scrap became meat (experience).
  - **On screen:** banked at game over or victory. The summary shows the Cores earned and held, and tags each new record "NEW" in amber; the title shows Cores, best wave, runs and wins.
- [x] Workshop (finite) + prestige reset (2026-11-28).
  - **Items:** eight (`workshop.lua`), renamed from the plan's ship items: Thick Chitin (+1 starting layer), Serrated Teeth (+8% damage), Spit Glands (6% faster spit and lure), Strong Fins (+5% speed, dashes regrow 5% sooner), Deep Gut (+8% meat), Old Instinct (+1 reroll), Third Eye (the Extra Card: four cards in every pick) and Second Molt (once a run, survive a killing blow). Everything costs 1,532 Cores. Prices are estimates.
  - **Four-card draft:** the draft lays out four narrower cards (210 px) when the Third Eye is bought. REROLL and SKIP have their own focus slots, and the number keys and footer go to 1-4.
  - **Panel:** opens with TAB (gamepad Y) on the title and the run summary. Each row shows level pips and the next price or MAXED; purchases save at once and apply from the next run.
  - **Prestige** (the user's choice: a stronger creature): once every item is maxed, PRESTIGE empties the Workshop for a permanent +10% damage and meat, stacking. It asks for a second press because it is destructive.
  - **Saving:** levels save as `workshop.<id>` and the count as `prestige`.
  - **Focus:** the shared menu focus (`drawFocus`: settings and Workshop rows) is now the rainbow rim too, not the jaw cursor.
  - **Testing:** F9 (dev cheats) gives +500 Cores. Tests: `tests/test_workshop.lua`.
- [x] ~~Ships with their own weapons and exclusive upgrades~~: superseded by the Phase 3c creatures, which each have their own mechanic and card remaps.
- [x] Creature unlocks and records (2026-11-28; the user's choice: milestones).
  - **Unlocks:** the Spitfin and the Harpoon Eel are open from the first run. The Moray opens on beating the Bloom Matriarch, the Anglerfish on beating the Shellwarden, the Glass Medusa on clearing wave 9, and the Deepshell on a win (`Creatures.unlocked(profile)`; reordered by difficulty 2026-11-30; a creature already played stays open).
  - **Title:** a locked creature shows as a slate silhouette, with LOCKED and its milestone; Enter is refused.
  - **Summary:** names any creature a run unlocked.
  - **Profile:** now counts fish eaten in total and bosses beaten by kind. Older profiles are credited with the Bloom if they beat any boss, and with their best run's fish.
  - **Testing:** F10 (dev cheats) opens every creature for the session. Records came with `save.lua`. Tests: `tests/test_unlocks.lua`.

### Pool expansion (2026-11-28, user priority: "a lot of different builds that are viable for each character")
- [x] Batch 1 (`research/build-design.md`): the pool grows from 11 mutations and 8 trophies to 19 mutations and 25 trophies, with 7 evolutions (4 new).
  - **Shared mechanics:** each creature's signature mechanic is now an item any creature can take: Venom Glands (venom on every hit), Lantern Bulb (lures), Pearl Gullet (shells), Burst Bladder (dash bursts), Numbing Barbs (paralysis) and Maddening Toxin (frenzy).
  - **`traits.lua`:** a pure trigger module, called on kill, bite, dash, eat, wave start and each tick. It also answers the damage, tempo and pierce multipliers at the moment of a hit. Game.lua binds a small API for it.
  - **Tags:** nine (ACID, BITE, CHITIN, MEAT, FRENZY, SPORE, VENOM, INK, LIGHT). Offers lean toward held tags, and cards show their tags, bright when held.
  - **Gating:** `provides` is now derived from the run (Venom Glands provides venom), and bite reach is a stat. Tests: `tests/test_traits.lua`.
  - **Art:** every new card has its own icon (29, 2026-11-28), and every new mutation its own 3-stage sprite. Cards can still borrow art with `art =` and `icon =`.
- [ ] Batch 2: duos (two tags held twice each), summons (Remora, Roe Clutch), homing (Ricochet Spit), wake (Razor Wake), keystones and curses, banish. (Reconciled 2026-11-29: Remora, Seeker Barbs (homing), Razor Wake and the keystones are in; duos, Roe Clutch, curses and banish are not.)
- [x] Creature restyle to the glowing psychedelic style (art agent). Creatures get `<anim>_glow`, bent on the swim rig with the baked halo. (Reconciled: every creature sheet carries its `_glow` anims.)

### Phase 6: Depth and balance
- [x] Keystones; the remaining evolutions (2026-11-29).
  - **Keystones** (`keystones.lua`): four rare items, each changing one rule of the game.
    - Undertow: enemy shots that come close turn back as your own.
    - Living Jaw: the Jaw strikes the thickest school on its own, free.
    - Thrall: kills may rise as mint allies that hunt for 8 s.
    - Meat Shield: a hit eats growth instead of cracking the chitin.
    - They come only in a boss's spoils, a run holds one, and each is opened by a milestone. Tiers I-III like every item; the amber keystone card frame.
  - **Evolutions**, the three left from the design, on partners that exist now:
    - Razor Wake (Razor Fins + Serrated Tooth): a cutting wake behind each dash.
    - Cascade Burst (Rupture Cysts + Puffer Gland): each rupture throws a ring of 6 globs.
    - Nacre Bulwark (Plated Hide + Spined Hide): a cracked layer regrows after 12 s and throws its spines again.
  - Tests: `tests/test_keystones.lua`, `tests/test_evolutions6.lua`. Icons: the art agent (4 keystones in `icons_items`, 3 in `icons_evolutions`).
- [x] Threat 1-10 (2026-11-29). See "Threat" below.
- [x] Wave modifiers and elite-wave choice (the tides, 117b1ef; elites, d600f44)
- [x] Splitter (the Sporepuff, d600f44)
- [x] Milestones (2026-11-29; `milestones.lua`): nine goals across runs, read from the profile. Each pays Cores once.
  - Four open the keystones: Into the Abyss (reach wave 9) opens Undertow; Shell Breaker (beat the Shellwarden) opens Meat Shield; Devourer (eat 2,500 fish) opens Thrall; Apex (win a run) opens Living Jaw.
  - Cores only: 50 runs, 10,000 fish, a win at Threat 3 or higher, a win with every creature, a win at Threat 10.
  - Claimed when a run is banked (the summary names it) and once at load, so a profile gets credit for goals reached before milestones existed. Saved as `milestone.<id>`.
  - The Collection has a MILESTONES tab with progress rings; the items tab names each keystone's milestone. F10 (dev) opens the keystones.
  - Tests: `tests/test_milestones.lua`.
- [x] Autopilot bot for balance numbers. Targets: first win after 25+ runs, about 20-minute full runs. (The bot is built; the targets stay open under "Next step".)
  - Done for now (2026-11-29): `lovec bot balance` and `lovec bot report`, with the first read in research/items-design.md, "Balance read, v0.5".
  - The bot can't match the targets (first win after 25+ runs, about 20-minute runs) directly: its wins took 13-18 minutes. The Anglerfish needs a human look against bosses.

### Balance pass (2026-11-29, the 104-item pool)

Bot balance runs at Threat 0 (raw runs in `bot/reports/p6*.csv`). The bot is a crude player, so the numbers compare creatures and items with each other; they are not a person's win rate. 40-run samples swung by up to 20 points between seed sets, so decisions use 150 runs a creature (seeds 101-250).
- **Creatures** (150 runs each, before the last two tunings):

  | Creature | Wins | First-boss deaths |
  |---|---|---|
  | Moray (Jaw regrowth every 20 s) | 61% | 19 |
  | Anglerfish (with the cast) | 46% | 10 |
  | Spitfin | 19% | 59 |
  | Deepshell | 14% | 45 |
  | Glass Medusa | 7% | 82 |
  | Harpoon Eel | 6% | 65 |

- **Moray:** a Jaw charge doubles as a rescue from a killing hit, so a Jaw that regrows on its own is a regrowing extra life. Over 150 runs: no timed regrowth 31%, 30 s 37%, 20 s 61% (6 s won 72% of 40). Now 30 s.
- **Anglerfish:** it had to hug a boss to hurt it (26 of 40 runs died at the first boss). It now casts a lure at prey out of reach (game.lua LURE_CAST). With a x3 bite it won 46%; with x2, 37%. Now x2.
- **Items** (900 runs, each item's deaths against those expected for its creature at the same waves):
  - What helps most is survival: Adrenal Core (its Jaw charges are rescues), Chitinous Layer, Molt Husk, Siphon, Leech Barb, Exposed Nerve. One hit is death, so they stay as they are.
  - The clearly weakest got stronger:
    - Shock Coil: pulses every 1.0/0.85/0.7 s, 220-300 px, 2.5-3.5 damage. It had 12 deaths where 4.6 were expected.
    - Wounded Prey: any fish below 3/4 health, not 1/2.
    - Death Bloom: bursts of 5/6/8, 110-150 px.
    - Barbed Tongue: 2/3/4 damage in 90 px.
    - Detonating Roe: 3 damage in 65 px.
- **Boss fixes** (150 runs each on the same seeds; raw runs in `bot/reports/p6boss-*.csv`):
  - **Glass Medusa:** its poison never touched a boss (boss.lua had no venom), so a boss fight was only its 60%-damage globs. Now a stinging glob poisons a boss part, stacking up to 5 times (game.lua `BOSS.VENOM_STACKS`), and the part shows an acid wash and drips. Wins went from 9% to 28%, and first-boss deaths from 80 to 20.
  - **Harpoon Eel:** it could hurt a boss only by touching it. Now every dash ends by throwing its harpoon on along the dash (game.lua `HARPOON`: 3x damage, through 2 more targets; sprite `harpoon_shot`). Against the same bot, wins went from 5% to 11%.
  - **The bot played the Eel badly at bosses.** It hovered 110 px under the boss. Now it holds back 300 px and dashes in, as a person would with the harpoon. That bot change alone took the old Eel from 5% to 19% (first-boss deaths 66 to 8). With both changes the Eel wins 30% (second-boss deaths 52 to 31).
- **The harpoon's kit and items** (the user, 2026-11-29; harpoon.lua):
  - **Base kit:** the harpoon homes a little (2 rad/s) on the nearest fish, else the boss's nearest open part.
  - **Milestone perk:** Whaler (clear wave 8 with the Harpoon Eel; +80 Cores) gives it an explosive tip for good: a burst of 75% of its damage in 60 px on every fish it hits. A milestone can now open a perk (milestones.lua PERKS; Game:setPerks).
  - **Carried items:** Seeker Barbs, Caustic Burst, Arc Nerve, Brood Sacs, Rebound and Ghostwater work on the harpoon too (items.lua `orNeeds = "harpoon"`), with the Eel's own wording on their cards. The Eel is offered them; Eel Wave, Orbit Eggs and the shot types stay spit-only.
  - **Its own items** (`needs = "harpoon"`):
    - Reel Line: the harpoon swims home on a line, hitting fish again for 50/75/100%.
    - Twin Barbs: a fan of 2/3/3 harpoons, the third tier each piercing one more.
    - Pinning Barb: pins the fish it hits for 0.6/1/1.4 s, and opens the freeze items.
    - Blood Line: a harpoon that kills 3/2/1 fish gives the dash back.
  - **First pick:** until the run's first item is taken, the Eel's offers always hold a harpoon item (creatures.lua `firstPick`, pool.lua `guarantee`).
  - **Fixes it needed:**
    - A homing shot that pierces no longer turns back toward a fish it already went through (Seeker Barbs on piercing globs did this too).
    - Every homing shot (the harpoon and Seeker Barbs globs) homes on a boss's open part when it is nearer than any fish, never on one it already went through (the user's playtest note).
  - **Measured** (bot, 150 Eel runs each, seeds 101-250; `bot/reports/p6eel-*.csv`). The bot picks cards at random and dashes straight at its targets, so homing gives it little:

    | Build | Wins |
    |---|---|
    | Before the kit (last commit) | 30% |
    | The kit | 25% |
    | The kit with the explosive tip | 24% |
    | The kit, homing fixed | 21% |
    | The kit, homing off | 24% |

    - One rate's sampling error is about 3.6 points, so none of these differ clearly.
    - Within the kit runs, most harpoon items carry fewer deaths than expected at the waves they were held: Rebound (0.56), Caustic Burst, Twin Barbs, Arc Nerve, Blood Line. Reel Line, Ghostwater, Seeker Barbs and Brood Sacs show no effect.
    - A likely drag for a random picker: ten more items in the Eel's pool push out the survival items (chitin) that decide most runs.
    - A person's play is the real test.
- **Next, for the deeper checks with Threat:**
  - The Spitfin (19%) and Deepshell (14%) are now the weakest at Threat 0.
  - Keystones are not yet in any measured batch.

### After launch
- [x] Endless mode (2026-11-29): from a win's summary, DIVE DEEPER carries the run on past wave 12 with everything held (`Game:diveDeeper`). The waves keep growing; the giant shadow crosses every other wave and gapes every fourth; the bosses come round again every fourth wave (Bloom, Shellwarden, Tidemother), their health grown by the wave over the wave each first closed (`Game.endlessBoss`). The win stays banked; the dive's end pays 15 Pearls for each wave cleared past the last (times the Threat bonus) and keeps the deepest (`best.endless`; `Save.recordEndless`). Tests: tests/test_endless.lua.

## Art track

- **Pipeline:**
  - Text-grid sources in `art/src/*.lua` are the master copy.
  - Build: `runtime\love-11.5-win64\lovec.exe art\tool` (`--check`, `--no-previews`, `--pxo`, `--pxo-only=<names>`, `--from-pxo=<entity>`). Rebuilds are byte-identical.
  - Style rules: `art/STYLE.md`. Sources: `art/RESEARCH.md`. Checklist: `art/PROGRESS.md`.
- **Pixelorama:**
  - Bridge verified on 2026-11-27.
  - `.pxo` projects for all 42 entities are in `art/pxo/`. `--from-pxo` brings hand edits back into the sources and rejects off-palette pixels.
- [x] Art set done: 42 entities across three tiers (`ceffa06`)
- [x] Polish done: Mothership pods, Lancer/Hornet dash streaks, Tidemother as a manta-like ray (`90ef4ff`). The Tidemother's part hitboxes changed in the manifest.
- [x] Engine notes for Phase 1 (reconciled: all built):
  - mirror the right-bank frames
  - a separate flame layer
  - 4 headings turned in 90° steps
  - per-part boss hitboxes
  - optional pixel font
  - Tidemother's tendril turrets now sit behind the body, so their shots start at the back
- [x] Art backlog from the design Q&A (reconciled: drawn, or retired with the ship era: no shop, ships or prestige emblem now):
  - shield HUD, shield-cell pickup, shield-break effect
  - Bomb blast, charge meter, rescue-window effect
  - evolution icons and effects
  - ship-exclusive upgrade icons (4 ships × 3-4)
  - shop elements
  - prestige emblem
- [x] **Creature player (2026-11-28):** the Interceptor is now the **Spitfin**.
  - An original abyssal larva grown into an acid cannon: gland maw with a glowing bead, violet eyes, a translucent body with a glowing core inside the 5x8 hitbox, membrane fins, and a bioluminescent tail-siphon pulse as the "flame".
  - The shot is an acid glob.
  - Same contract (frames, pivot, hitbox, animations), so no code changed.
  - Verified in game at all three depths, banking and dashing.
- [x] Other ships as distinct species (entity names unchanged): Lancer = Harpoon Eel, Hornet = Glass Medusa, Bulwark = Deepshell (armored isopod). The Escort Drone is the Lumen Remora. Icons that show the player are updated.
- [x] **Mutation art:**
  - Sockets: `meta.sockets` on all four ships (maw, crest, core, spine/gill/fin `_l`/`_r`, tail; per animation frame).
  - 17 `mut_<upgrade>` sprites (`meta.sockets`, `meta.layer`, `meta.upgrade`) at stage 1, plus stages 2-3 for pierce, spread and hull_plating.
  - The build validates sockets; preview in `art/previews/mutations.png`.
- [x] **Phase 3 art (2026-11-28):**
  - Stages 2-3 for the 8 remaining draftable upgrades: rapid_fire, heavy_rounds, twin_cannons, velocity, evasive, thrusters, magnet, salvager. Frame sizes and pivots grew; stage 1 still lands on its socket exactly.
  - New `icons_evolutions` (skewer, spore_storm, living_carapace), shown on evolving cards and in summaries.
  - Several first drafts read as legs at game scale and were redrawn (velocity comet tail, salvager tendrils, thrusters membrane fin).
  - `--check`: 60 entities, 0 warnings. Verified in a render: idle, bank, evolved fire, summary.
- [x] Stages 2-3 for the 6 not yet draftable: ricochet, deflector, escort_drone, overcharge, glass_cannon, chain_reaction. (Obsolete: those upgrades left the pool.)
- [ ] **Spec drift:** `art/tool/drafting/specs/mutations.lua` is behind, so rerunning `mutgen` would erase hand-drawn work. Port both into the spec before using `mutgen` again:
  - the 8 stage 2-3 sets that live only in `art/src/mut_*.lua`;
  - since 2026-11-28, the 8 hand-drawn pool-expansion sprites (`mut_venom_glands`, `mut_razor_fins`, `mut_feeding_frenzy`, `mut_adrenal_core`, `mut_rupture_cysts`, `mut_plated_hide`, `mut_exposed_nerve`, `mut_lantern_bulb`).
- [ ] **Shared sockets:** `spine_l` carries hull_plating, twin_cannons and plated_hide; `fin_l` carries razor_fins (under) and rupture_cysts (over). A build with all eight new mutations at stage 3 looks crowded; a realistic 4-mutation build reads well. Review in play.
- [ ] **Style rule to settle:** STYLE.md says mutations never cover the hitbox, but several stage-1 sprites already overlap its edge pixels in some frames (twin_cannons, hull_plating, chain_reaction, overcharge, magnet, glass_cannon, rapid_fire). The art agent suggests "never cover the core organ or eyes" instead. Nothing covers the core or eyes today.
- [ ] Weak spots to review in play:
  - rapid_fire and salvager change modestly from stage 2 to 3;
  - on the Harpoon Eel, heavy_rounds stage 3 looks like a lollipop and evasive sits low;
  - on the Glass Medusa, twin_cannons stage 3 reads like horns;
  - velocity stage 3 runs 8 px past the tail.
- [x] Engine side (Phase 3): draws active mutations at sockets (under/over the body), mirroring `_l` to `_r` and the pivot x as `w-1-px`.
- [ ] Review note: some stage-1 mutations are very subtle at game scale (rapid_fire, velocity, salvager); revisit once they appear in play.
- [ ] Pixelorama: the older "interceptor" and "hornet" tabs hold the previous designs. Close them without saving.
- [ ] Minor: the `.pxo` writer stores files uncompressed (Tidemother is 1.4 MB versus 61 KB when Pixelorama saves it). Compress it with `love.data.compress("deflate")` to keep history small.

## Audio track

Pipeline and sources: `audio/AUDIO.md`.

- [x] Combat music "Shallows" composed in Strudel (`audio/music/shallows.strudel.js`):
  - Upbeat, dreamy, techno-underwater: 126 BPM, Bm9-Gmaj9-Dmaj9-A6/9.
  - Layers: TR-909 drums, rolling bass, breathing pad, bubbly arpeggio, hook, bubble blips, sonar ping.
  - A `depth` setting for darker sector variants.
- [x] Exported from strudel.cc (64 cycles) and cut into a seamless 61 s loop. Peak −1.6 dBFS; seam verified.
- [x] 11 sound effects from CC0 Kenney packs, processed for an underwater feel (low-pass, pitch, short dark reverb). They replace the synthesized blips, which stay as fallbacks.
- [x] In game:
  - Several copies per frequent sound, with random pitch variation.
  - New sounds for enemy shots and non-lethal hits.
  - Music follows the game mode: muffled on title, pause and game over; pitch dips in the rescue window. Every run restarts the song.
- [x] Checked in the real runtime: audio effects supported, low-pass accepted, music plus overlapping effects playing.
- [ ] **User listening pass:** the effects were picked by measurement, not by ear. Swap any that miss.
- [x] Twilight and Abyss music (2026-11-29). There are now five combat songs and only Shallows has a `depth` setting, so the depth is applied live to whatever song plays: a deeper low-pass and a growing reverb, gliding in at each molt (`DEPTH_MIX` in `sound.lua`; audio/AUDIO.md). It awaits a listening pass.
- [ ] Note: `assets/music/shallows.wav` is 10.75 MB uncompressed. WAV loops seamlessly and needs no encoder; compressed OGG would need a new tool.

## Testing

- `Test.cmd` (or `runtime\love-11.5-win64\lovec.exe tests`) runs the headless tests and exits non-zero if any fail.
- `Bench.cmd` (2026-12-04): the frame benchmark (tools/bench; the performance passes above), off-screen, its own save folder.
- `Walk.cmd` (2026-12-02, the owner's pick): the screen walk. Whole runs of every creature through the real screens' key and mouse handlers, drawn each frame, the fights skipped with the dev tools; any error or a run that does not win fails it (exit 1). It walks the last commit (as Package.cmd builds it) in its own save folder (tools/walk). Run it before each release. It found the graft pick's crash and the shop's drag-and-sell crash, which the bot (playing through the game's functions) cannot reach. `set WALK_GULPER=1` walks the gulper rework.
- Feel and balance still need a human playtest after each phase.
- **Developer cheats** (`dev.lua`, 2026-11-28, for playtests). F1 toggles them, and a line above the footer lists the keys:
  - F2: god mode.
  - F3: clear the wave (or kill the boss).
  - F4: jump to the next boss, keeping the build.
  - F5: bank +1 level.
  - F6: refill chitin, Jaw and dashes.
  - F7: break the boss's guards, then take a quarter of its core per press.
  - F8: game speed x1, x3 or x0.25.
  - Tests: `tests/test_dev.lua`.

## Feel additions (2026-11-28, user requests)

- **Level-up:** a synthesised bell ding (`levelup`). A "+1 LVL" pops where the level came, glows cyan, drifts up and fades; levels gained at once merge into "+2 LVL". The creature ripples harder while a band of internal light runs from head to tail over its own pixels (`fx.drawBodyLight`). With reduced motion there's no ripple or drift.
- **Dash eating:** a dash bite eats the fish whole. Nothing drops, and 4x its meat (`BITE.DASH_XP`) goes straight to growth, streaming into the bar as morsels; a paralysed fish gives 1.5x on top. The Jaw still drops double meat. Balance note: this speeds the Harpoon Eel and Deepshell, which bite often.
- **Pounce:** a dash kill plays an 8-bit growl, then a crunch and a jaw snap (`pounce`).
- **Playtest follow-ups (2026-11-28):**
  - **Level-up:** the bell became a rising jingle (C6 E6 G6, a ringing C7 and a glass sparkle).
  - **Dash feast:** the user asked for it in a stream instead of over the fish. Each dash bite's "+N MEAT  X4 FEAST" slides into a stream under the growth bar, with a short bling (`feast`).
    - **The tag:** "X4 FEAST" strobes through the rainbow letter by letter, and is still with reduced motion.
    - **Stacking:** newer entries push older ones down (at most 4), each fading after 1.8 s; bites within 0.3 s add up. In a boss fight the stream sits below the boss bar.
    - **Morsels:** still fly into the bar, bigger and in amber.
  - **Regrow chitin:** the draft gains a third button, REGROW CHITIN (key C), between REROLL and SKIP. It sacrifices the pick's level to restore one chitin layer, on a mutation pick with a layer missing (`Game:draftChitin`).
  - **Run summary:** two buttons, HUNT AGAIN and MAIN MENU (back to the title on the same creature). Arrows or D-pad choose; Enter, Start or A takes; R hunts again; Esc, Back or B goes to the menu. A 0.6 s lock keeps mashing from skipping the screen.
  - **Summary fix (2026-11-28, playtest: HUNT AGAIN seemed dead, box too tall):**
    - The buttons take the mouse (hover focuses, a click presses), and pad A presses the focused button. Neither worked before, and the mouse did nothing anywhere in the game.
    - Each summary opens focused on HUNT AGAIN; a MAIN MENU pick used to stay focused into the next summary.
    - The panel is 820x548 (was 600x672, which ran under the footer), centred between HUD and footer, its stats in two columns; NEW sits after its label. The footer lists the summary's own keys (it said ESC QUIT, but Esc is MAIN MENU there).
    - Known limit: a dev-cheat build holding all 25 trophies overlaps its icon row. A real run holds at most 6 (one every 2nd wave), which sit apart; all 19 mutations just touch.
- **Audio:** the build tool can synthesise layers (`synth = { kind = "bell" | "growl" }`) for sounds no CC0 sample covers. A rebuild leaves the other effects byte-identical. Both sounds need the user's listening pass.

## Bosses for every creature, and their fall (2026-11-29, playtest)

The user's notes: the dash and Jaw creatures struggle against bosses; the Jaw only hit a boss with the blast from the back wall; killing a boss should release a BIG cloud of meat and break it apart into chunks, with an animation and sound; enemy shots blend in with meat at depth.

- **The Jaw strikes a boss directly:**
  - It strikes the first part its flight meets.
  - If that part is shielded, the bite goes to the nearest part in reach it can hurt.
- **Jaw damage scales with its width:** its boss bite is `BOSS.JAW_DAMAGE` (20) times `jawRadius` over the base. The Moray's bites 25% harder, and Heavy Rounds on the Moray add 10% a stack.
- **Boss damage grows Jaw charges:** every `BOSS.HP_PER_KILL` (4) damage to a boss counts as a kill. Kills were the only source, and a boss fight has no fish, so the Moray's main weapon and the Eel's gorge never refilled mid-fight.
- **Bite and bounce:**
  - A dash bite on a boss rebounds the creature `BOSS.REBOUND` (95 px) off it, away from the bitten part and a little down.
  - The creature is untouchable `BOSS.REBOUND_SAFE` (0.35 s) past the bounce, so a dash never ends inside the body.
  - A burst creature (the Eel) bursts on contact, not where the bounce ends.
- **Lures:** each lure bites a boss on its own timer; all lures shared one.
- **Fix:**
  - The re-bite timers count in `waveTime`, which each wave resets.
  - A long earlier fight's timers therefore locked the next boss's bites for the difference, up to most of a minute.
  - Each fight now starts with fresh timers.
- **The fall:**
  - The boss bursts into a cloud of `BOSS.CLOUD` (3) times its meat, flung outward at up to 420 px/s. The extra growth this gives is a guess to check in playtest.
  - Each breaking part (a guard when it breaks; the core and any armour at the end) is cut into chunks of about 7 art px. Each chunk is a piece of its frame and its glow, flung from the centre to tumble, sink and shed rainbow motes; fully transparent cells are skipped (`fx.breakPart`).
  - The death adds a white-hot flash, two shockwaves, a rainbow burst, a 0.2 s freeze, and a new `bossdeath` sound: a boom under a dying 8-bit roar, three crunches and a shatter, then a rising bell fanfare.
  - The wave-clear panel waits 1.2 s so the break-up plays uncovered.
- **Enemy shots vs meat:**
  - Each enemy shot gets a pulsing hot-magenta halo, a streak back along its flight, and a white-hot core (`fx.drawShotGlow`). Meat stays matte, so luminance and motion separate them, not hue alone.
  - The shot sprites themselves are unchanged; a recolour would go to the art agent if this is not enough.
- **Tests:** 8 new boss cases (270 pass). The stale-timer case fails with the fix removed. A strict-globals render checked the break-up (Bloom, Shellwarden) and the shots at waves 2 and 10.
- **Unverified:** the `bossdeath` sound needs the user's listening pass. Its envelope was checked (4.6 s, peak -2 dBFS).

## Combat songs and music-synced light (2026-11-29, user requests)

- **The 8-bit theme is gone.** The user: "I kind of hate it. The 8-bit is too harsh. It sounds better in the mellower Strudel sound." The chip renderer and its song were removed; they are in git history at 475467a.
- **Several combat themes to compare** (the user: "several different possible fast-paced vaguely futuristic sounding combat themes... bioluminescent rainbow lights and futuristic ocean"). All are in Strudel, in Shallows' palette:
  - Feeding Frenzy: the 8-bit theme's composition re-voiced, a triumphant synth anthem at 140 BPM;
  - Neon Abyss: darksynth, 138 BPM;
  - Lumen Drift: liquid drum & bass, 172 BPM;
  - Tidal Rave: euphoric trance, 140 BPM;
  - Shallows, the original.

  Details, loudness matching and checks are in `audio/AUDIO.md`. They were exported from strudel.cc with playwright-cli as before; a Strudel gotcha is that double-quoted strings are patterns, so build patterns with literals only.
- **Settings:** MUSIC (`settings.music`, saved; COMBAT MUSIC until 2026-12-04) cycles the songs. Changing it plays the song unmuffled while the panel is open, from its top. Every screen plays the choice (the title kept Shallows until the owner, 2026-12-04: "have it select the track that plays even in the start screen"); the title, draft, pause and game-over screens muffle it.
- **Music-synced bioluminescence** (the user's idea):
  - Each song has a pulse map (`audio\tool pulse`): kick flashes, body loudness and hat glints at 60 fps.
  - The enemies' and bosses' halos and glow follow whatever song plays: kicks flare them, and each kick steps their colour round the rainbow across the school.
  - A beat aura blooms behind each glowing fish and each boss.
  - Reduced motion softens it to a gentle glow.
- **Next:** the user's listening pass to pick a song. Then a stylized start screen (PLAY, OPTIONS, COLLECTION, QUIT) and a pause screen with settings (user request, 2026-11-29).

## Boss layers (2026-12-02, the user's request)

The user: "Using LMMS, I want you to make epic and thematically fitting boss songs that incorporate into each of the available soundtracks uniquely when a player faces the bosses... I want the current selection of songs to each have unique elevations added on top of them to play for each boss." Each boss gets a layer for each combat song: 15 loops made in LMMS, each streaming in step over its song during the fight. The design, the build and the checks are in `audio/AUDIO.md`, "Boss layers".
- [x] Playback in `sound.lua` (fade in through the entrance, out at the fall; kept in step; the song's mix, depth and pitch), the `stem` build command, the asset test (now requires all 15 layers).
- [x] Lantern Queen: all five songs (`assets/music/boss/*_jelly.ogg`).
- [x] Rift Gulper (eel): all five songs (`assets/music/boss/*_eel.ogg`).
- [x] Dread Squid: all five songs (`assets/music/boss/*_squid.ogg`).
- [ ] The user's listening pass: the layers' mix and `BOSS_LAYER` levels in `sound.lua`.

**Second pass (2026-12-02, the user: "Research some music theory and take another pass at them").** Research and the audit of the first pass: `research/boss-music-theory.md` (local). Rules: an 8-bar sentence per theme, every pitch fitted to the bar's chord, a countermelody under the song's lead, voice-led pads, nothing pitched under C3 but the root, tuned booms.
- [x] Research; song models read from the Strudel sources (the loop is the second pass: checked on the audio); audit of the first pass.
- [x] The second-pass generator, audited: no hanging dissonances, the lead crowded ≤ 6% (was up to 47%), 15–24 distinct theme bars (was 4–8), no low mud, no untuned booms.
- [x] Racks: the Lantern Queen's and Rift Gulper's booms end on the written note (checked: Shallows' boom follows B-G-D-A).
- [x] Rebuild the 15 layers, check each, commit. Each one: frames equal to the song's, low-band lag 0, seam no worse than its own downbeats, the saved project equal to the score note for note. The Dread Squid's organ pedal moved to C2-B2 (it doubled the pad's C3 in three songs).
- [x] `audio/AUDIO.md`: the second pass (form, countermelody, the rules).
- [ ] The user's listening pass on the second pass (the item above still stands). The rack track volumes date from the first pass.

## Start, pause and collection menus (2026-11-29, user request)

The user asked for a proper start screen and a pause screen with settings to select from, the start screen with big stylized PLAY, OPTIONS, QUIT and COLLECTION buttons.

- **Buttons:** chunky colour buttons (a darker underside, a lit top edge, a shadowed caps label) drawn in tilted layers. They bob and lean, swell, lift and wear the rainbow rim when focused, and a glow in their colour breathes with the music's beat (`ui.placeButton`). Keys, pad and mouse all drive them.
- **Main menu** (the title's first screen):
  - The logo, the chosen creature swimming the open water, and PLAY, OPTIONS, QUIT, COLLECTION in a row (PLAY the biggest).
  - PLAY opens the creature screen (the old title panel), with "< MENU" and WORKSHOP buttons in the corner.
  - Esc on the main menu moves the focus to QUIT; it does not press it.
- **Pause menu:**
  - RESUME, OPTIONS, MAIN MENU, QUIT GAME, over the run's wave, level and creature.
  - Leaving the run asks first: the button turns into "ABANDON RUN?" or "QUIT? THE RUN ENDS", and a second press confirms. Esc takes the question back. An abandoned run is not banked.
- **Collection:** four tabs (creatures, mutations, trophies, evolutions). Each has an icon grid and the focused entry's card: name, tags, text, and evolution or unlock notes. It shows everything; discovery tracking (unseen entries shown as "?") is a possible next step.
- **Esc no longer quits outright** (it quit the game mid-run and from the draft). It pauses a run, steps back from the creature screen, and closes overlays; quitting is a menu choice.
- **Verified (strict-globals harness):**
  - main menu, then collection tabs, then back;
  - PLAY, then the creature screen, then Esc back to the menu;
  - a hunt, then Esc pauses, then MAIN MENU arms, then a confirm returns to the title;
  - Esc on the main menu keeps the game running;
  - the summary's input lock still holds for pad A.
  - Screenshots of each screen were checked.

## Button theme and a layer fix (2026-11-29, user report and requests)

- **Fix (the user's screenshot: a rainbow block beside a menu button, on all buttons):**
  - `ui.layer` cleared each layer canvas while the screen's letterbox scissor was still set, and a clear obeys the scissor.
  - In a window wider than 4:3, every layer canvas's first columns (and rows, if taller) were never cleared, so old frames piled up there. Any tilted layer could show it: cards, panels, buttons.
  - The harness ran at exactly 960x720 (no letterbox), so it never showed. It was reproduced at the user's 1504x1051, drawn to the screen, with the layer canvas dumped; it is now verified clean.
  - The scissor is reset before the clear.
- **Button theme, "bone and lumen":**
  - The user asked for the buttons "in the colors and visual language of the rest of the game", and for the focus highlight "more like the bioluminescent lights of the jellyfish".
  - Menu buttons are now the kit's bone-and-gristle `ui_button` with a pixel photophore naming each action. Every button and row focus wears a jellyfish photophore ring (`ui.lumenRim`); the draft cards keep the rainbow rim.
  - Recorded in art/STYLE.md, "Button theme". The main-menu row scale dropped to 1.2 so the wider buttons fit, and the settings panel widened to 720 for the music row.
- **The main menu shows its footer of key prompts** (it was drawn under the menu's backdrop).

## 16:9 rebuild (2026-11-30, the owner's request)

- **The view is 1280 x 720** (the average monitor's 16:9; was 960 x 720). The owner chose **a wider sea**: the playfield itself widens (Game.WIDTH 1280); the swarm stays its size, centred; the enemy flight paths mirror across the new width (flight.lua Flight.W); the window opens at 16:9 (conf.lua).
- **Screens**: the HUD, pause, the summary and the creature screen centre on the width; the shop's 960-wide stage is centred (SH.OX, SH.VR); the title's background is drawn centred by its own width (dark water beside the old 4:3 sheet).
- **Art to come** (the art agent, after the depth zones): bg_title and bg_menu redrawn at 427 x 240 art px; the code already draws a wider sheet full-width.
- Fullscreen still stretches to fill a monitor of any other shape (16:10, 21:9).

## Depth zones (2026-11-30, the owner's request)

- **Five zones replace Threat 0-10** (`threat.lua`): Sunlight (the base game), Twilight, Midnight, Abyssal, Hadal. The ten rules below are kept and grouped: a zone holds every rule up to the old Threat 0, 2, 5, 8 and 10. Pearls: +15% a rule in force (+30%, +75%, +120%, +150%).
- **Saves**: version 2 moves a profile's old levels to the deepest zone whose rules it had all reached (open zone, creature wins, card badges).
- **The creature screen's DEPTH bar**: the water column, a band a zone (`depth_zones` art, being drawn; plain water colours until then), the chosen band bracketed, locked zones marked; beside it the zone's name, Pearls and short rule labels. Badges print the zone's initial on its colour.
- **Milestones**: Rising Tide = a win in the Midnight Zone or deeper; The Deep Wakes = a win in the Hadal Zone.
- **Fullscreen** (same day): stretches the picture to fill any monitor (the owner chose stretch over square pixels); a window keeps the shape, letterboxed (`fx.letterbox`).

## Threat (2026-11-29, Phase 6; condensed into the depth zones above)

- **The ladder** (`threat.lua`): Threat 0 is the base game, and each level adds one rule on top of those below. Most rules sharpen the swarm, since regular waves pressure you by diving and ramming; one is the bosses'. All numbers are first guesses.

  | Threat | Name | Rule |
  |---|---|---|
  | 1 | Hungry Schools | dives 20% more often |
  | 2 | Sharper Spit | enemy shots 15% faster, the boss's too |
  | 3 | Older Blood | a quarter of the fish one form older, with that form's health and attacks |
  | 4 | Lean Hunting | meat feeds 20% less growth (the pieces dropped are too few to scale evenly) |
  | 5 | Brittle Shell | chitin shards half as often |
  | 6 | Bigger Shoals | 20% more fish |
  | 7 | Boss Fury | bosses +30% health and a 15% faster clock |
  | 8 | Fewer Second Looks | one reroll fewer |
  | 9 | Swift Predators | fish 15% faster |
  | 10 | The Deep Wakes | half the fish older |

- **Unlocks and rewards:**
  - A win at a level opens the next (`profile.threat`; the summary announces it).
  - Each creature keeps its highest Threat won (shown in the collection).
  - Cores pay +15% a level.
- **In game:**
  - Up/down on the creature screen chooses the level once one is open. The Threat ladder then replaces the controls table: the chosen level, its Cores bonus, every rule (those in force in coral) and the chosen rule's text.
  - The HUD, the pause screen and the summary name the run's level.
  - The game reads the run's rules from `state.threatRules`, so `game.lua` gains no local. Threat 0 is unchanged.
- **Testing:** F10 (dev cheats) opens every level. Tests: `tests/test_threat.lua` (10 cases: each rule measured in a real run, plus the profile's unlocks and payout).
- **Fix found on the way:** globs in flight when a wave ended froze in place during the meat pickup. They now fly on (`Game.advanceShots` runs between waves too).
- **Next for Phase 6:** wave modifiers and elite-wave choice, the Splitter, milestones, and the autopilot balance bot, which should tune Threat too.

## Tides: the choice before each wave (2026-11-29, Phase 6)

- **The choice** (`tides.lua`; research/enemy-design.md 2.5-2.6, "wave modifiers and elite-wave choice"):
  - After the picks, before every wave from the second, a screen offers Calm Waters beside one riskier tide.
  - Each card states its danger and its reward.
  - A tide lasts its wave. Waves 1 and the start of a run are calm.
- **The tides:**

  | Tide | Danger | Reward |
  |---|---|---|
  | Calm Waters | the wave as it comes | nothing extra |
  | Blood Tide | 2 more elites (`state.eliteBonus`) | meat feeds 50% more growth |
  | Riptide | a current pushing the creature and the enemy shots sideways | meat feeds 30% more growth, plus a reroll |
  | Deep Dark | the water goes dark; only living light shows | meat feeds 40% more growth |

- **Riptide** (`Game.stepCurrent`):
  - Each surge is warned 2 s ahead (a toast, blinking chevrons at both edges, streaks stirring in the water).
  - Then it pushes for 6 s at 55 px/s, well under the creature's swim speed. Surges come every 9-13 s.
  - The creature's own globs hold their line.
- **Deep Dark** (`fx.drawDark`, the end of `drawWorld`, so it works with and without the camera canvas):
  - A darkness with a soft pool of light round the creature.
  - The enemies' glow, every shot and the snipers' aim lines are drawn again over it, so nothing that can hurt you is hidden.
- **The screen** (`ui.drawTide`; design library, forms.md "choose controls by the decision": a small exclusive set stays visible):
  - Two cards side by side, with name, DANGER and REWARD in the same place on both so they compare straight across.
  - Focus is shown by lift, size and the jellyfish ring, and defaults to Calm Waters.
  - Input waits 0.45 s so a press left over from the draft can't choose.
  - Keys: arrows/A-D and 1-2, Enter; D-pad and A; the mouse.
- **Tests:** `tests/test_tides.lua`, 5 cases (295 pass). The test helpers take Calm Waters after each pick, which is what those tests did implicitly before.
- **Harness:** a `tides` mode in the strict harness renders the screen, a Riptide warning and surge, and Deep Dark at waves 2 and 6.
- **Next:** milestones, then the autopilot balance bot.
- **Then, redirected (2026-11-29):** the user wants distinct items instead of stacking upgrades. The design is in research/items-design.md, awaiting the user's review:
  - one pool of 63 items, each once per run;
  - 2 offers per level-up;
  - stat cards as rare items with a twist;
  - growth retuned to about 16 picks a run (the bot measured 41-53 level-ups today).
  
  The bot moves up to phase 0.

### Items build: checklist (started 2026-11-29; the user: "Start building the items.")

- [x] **Phase 0, the bot** (`bot/`): levels per run per creature; a crash sweep over creatures and Threat levels.
  - Still to come: pick and win rates per item.
- [x] **Phase 1, one pool:**
  - `pool.lua` merges the mutations and trophies;
  - each item once per run, with 2 offers per level-up;
  - the boss pick (rare or epic) replaces trophies every other wave;
  - stat items with twists, an item's "power" in `state.upgrades`, and additive multi-shot;
  - evolutions as pairs;
  - Blood Scent and Gluttony fold into Lure Light and Gorge;
  - the draft screen (2 cards, item and boss headings), the collection (creatures, items, evolutions) and the HUD row;
  - growth retuned with the bot to about 16 picks a run;
  - tests rewritten to the item rules.
  - Not needed: a save migration (the save doesn't record items).
- [x] **Phase 2:** the 16 new modifiers, familiars and verbs (c925bc6). The icons are tracked below.
- [x] **Phase 3:** the 5 shot types (9a6450d).
- [x] **Phase 4:** tag sets (2f5a5d0).
- [x] **The bot plays mortal runs** and reports per-creature and per-item balance: `lovec bot balance` and `lovec bot report`, writing research/balance-report.md.

- [x] **Tiers** (the user's idea, 2026-11-29): every item has I, II and III, and a pick can upgrade a held item instead.
  - The upgrade row on the pick screen; see research/items-design.md, "Tiers".
- **Growth** is now 6 n^2: 14-18 level picks a run per creature with the bot, plus 2 boss picks.

- [x] **Phase 2, code:** the 16 new items, with tiers, tests and visuals (2026-11-29).
- [x] **Phase 2, art** (the art agent, Pixelorama; reconciled: the icons and the four companions are drawn, and `icons_upgrades` is retired in code):
  - every item icon redrawn (the user's request) into one `icons_items` sheet, plus `icons_evolutions`;
  - the four companion sprites (remora, pilot_fish, bait_fish, cleaner_shrimp);
  - then retire `icons_upgrades` in code.

- [x] **Pick three, and the Anglerfish's ring** (the user, 2026-11-29): picks offer 3 cards (4 with the Third Eye); the Anglerfish starts with a ring of six lures (19afe0a).
- [x] **Phase 5, code:** 41 more items, all new sources of damage (`arsenal.lua`; research/items-design.md, "Phase 5"), with tiers, tests (`tests/test_arsenal.lua`) and visuals. The pool is 104.
- [x] **Phase 5, art** (the art agent, Pixelorama, a786be4): 41 icons in `icons_items` (104 in all), and four ally sprites (`hatchling`, `louse`, `anemone_sprout`, `halo_jelly`). Weaker icons to revisit: Vampire Squid, Electric Organ, Blood Scent, Stinging Cells.
- [x] **Refills keep up with strong builds** (the user's playtest, 2026-11-29: late waves "take forever... just waiting on the enemies to spawn"). A refill beat sent at most 4 fish every 1.3 s, so the deep waves (98-123 fish in reserve) took 37-45 s even when every fish died the moment it arrived. Each beat now sends half the empty slots (at least 4), in flights of up to 8 from alternating sides (`REINFORCE` in game.lua). The swarm is never larger than its formation. `lovec bot pace` measures it: wave 12 at the floor (every fish killed on arrival) went from 45 s to 11 s, and with the bot from 61 s to 34 s. Mortal bot runs show no clear change in danger. See research/enemy-design.md 2.6, "Built: refill pacing".
- [x] **The creature screen, reworked for clarity** (the user, 2026-11-29). It was one creature behind arrows, its text colliding at the foot.
  - A roster of all six creatures runs across the top, with the chosen one lit and alive in its well and locked ones as silhouettes. A click chooses, and a second click hunts.
  - On the left: the name, the description and what sets the creature apart (spit, dash, Jaw). On the right: the controls, or the Threat ladder (now one column) once a level is open.
  - The call to hunt and the one-hit warning sit below. Everything is measured first and the panel fits it; the warning gives way when the ladder needs the room.
- [x] **The Harpoon Eel's dash** (the user, 2026-11-29): 40% farther (217 px) and untouchable for 0.37 s instead of 0.23 s (`stats.dashGrace`). Other creatures keep the base dash.
- [x] **No more downsides, status gates, the Moray's Jaw** (the user, 2026-11-29; research/items-design.md, "Built: no more downsides"). Thirteen old items lost their downsides; Hollow Bones keeps its lost layer, which the user likes. Corrosive Bile and Shock Reflex wait until the run can poison or freeze. The Moray's Jaw regrows a charge every 6 s on its own.
- [x] **Chained dashes** (the user, 2026-11-29: double-dashing felt delayed). With a charge left, the next dash cuts in 0.05 s into the running one, and an early press is held, not lost (`DASH_CHAIN` in game.lua; research/dash-feel.md).
- [x] **Dash charges regrow side by side** (the user, 2026-11-29). Each spent charge regrows on its own timer, started with its dash (`state.dashRegen`), instead of one after another. The dash meter shows a segment per charge.
- [ ] **Phase 5, balance:** a bot balance run over the 104 items.

**Next step:** see "Next step" at the end of this file.

## Elites and the Splitter (2026-11-29, Phase 6)

- **Elite fish** (`elites.lua`; research/enemy-design.md 2.5, the first three affixes):
  - A wave turns some formation fish elite: none in waves 1-3, then 1 (waves 4-6), 2 (7-9), 3 (10-12).
  - **Armoured:** twice the health and half damage taken; a dash bite or the Jaw still kills it. Tell: a bone crust.
  - **Frenzied:** dives 1.5x as fast and leads dives twice as often. Tell: an ember flicker. Anchors roll Armoured instead.
  - **Parasitic:** on death, three parasites crawl out at the creature. Tell: pale growths.
  - Every elite wears a pulsing ring in its affix colour, so it reads in a dense school, and pays double meat and score.
- **Death spawns** (`Game.spawnBrood`):
  - **The Sporepuff (the Splitter):** from wave 4, two to five per wave. It bursts into three fry that swim to the nearest free formation slots.
  - Fry without a slot, and parasites, crawl at the creature ("crawling"): they die to any hit and cost a chitin layer if they reach you.
  - The Sporepuff swells (its `puff` tell) before it dives.
- **Art:** `sporepuff`, `fry` and `parasite` by the art agent (4b530fd). The small fish swim in their idle when a pose asks for a flight anim; a fish without art shows the drone.
- **Tests:** `tests/test_elites.lua`, 7 cases (290 pass). A strict-harness render at wave 6 checked the rings, tells and broods, and caught a crash before it shipped: a Sporepuff entering the screen asked for a flight anim it doesn't have.
- **Next:** done: see Tides above.

## Death: the body breaks and the swarm feeds (2026-11-29, user idea)

- **The body:** when the creature dies, its body, with its glow, cracks into chunks of about 4 art px that burst gently apart and hang in the water (`fx.shatterCreature`).
- **The swarm:**
  - For `Game.DEATH_TIME` (2.4 s), every fish in the water darts to its own spot circling the corpse and mills there, feeding (`Game.stepFeeding`, run while the game is over).
  - A feeding fish that reaches a chunk eats it: a puff of blood and a crunch, the crunches thinned.
  - Then the world holds still under the summary.
- **The run still ends at the fatal hit** (banking and events unchanged). The summary, its count-up and its input lock wait for the feeding (`ui.summaryT0`); the footer hides until then.
- **Tests and checks:** a test checks the fish close in (mean distance to about a third, most within 60 px) and then hold still. A real-time render at 1504x1051 shows the burst, the convergence, the frenzy and the summary.

## Title swimmer (2026-11-28, user request)

- **The title creature swims:** the chosen creature wanders its window in the title panel, easing toward random points with now and then a dart, bending on its swim rig as in play. It drives the game's real player (`Game:placePlayer`), so it is the same creature that plays.
- **Run start:** the reef art fades, the logo rises and the panel drops away (0.65 s). Meanwhile the creature swims from where it was down to its home band, out of the incoming school's lanes, with the controls held back; then it is yours.
- **Reduced motion, or a locked creature:** it holds still in the middle; with reduced motion the title goes at once.

## Swim rig fixes (2026-11-28, playtest: "part of the Spitfin's tail separates")

- **Wake:** the art's wake specks were bent along the spine past the tail and read as a torn-off piece. Every creature now sheds pale bubbles (an `Effects` "bubble" kind) from its tail tip while it swims; the wake meshes are gone.
- **Creases:** on a tight bend (a full reversal, a dash's C-start), the body's cross-sections crossed and its texture folded over, the tail looking detached. Each cross-section now turns at most 0.8 x link / half-width from the one before it. This is drawing only; the spine and the controls are unchanged.

## Draft focus (2026-11-28, user request: no jaws on the choices)

- **The focused card comes forward:** 8% bigger, a deeper shadow, and drawn over its neighbours. The other cards shrink 5% and darken. The REROLL and SKIP buttons get the same rim when focused.
- **The rim:** a deep-sea rainbow round the focused card, like a comb jelly's iridescent rows. Light travels round it, with pulses along it like beating comb plates. It's a shader (`ui.RIM_SHADER`), sampled in art pixels so it stays pixel art.
- **Accessibility:** size, position, shadow and light all mark focus, so it never rests on colour alone (design library: hierarchy, coordinated cues; accessibility, multiple channels). With reduced motion the sizes hold and the colours stand still.
- **Not changed:** the settings rows still use the jaw cursor. Change them too if the jaws should go everywhere.


## The scaling lab (the owner, 2026-11-30)

"A tool for seeing dps curves vs enemy kills and hp ... more objective tools for how we look at scaling of both creatures and enemies." The owner's picks: a report page; damage measured in the simulation; builds: a reference ladder, each card's gain, stat buffs only, and all two- and three-card synergies.
- [x] `lab/` (Lab.cmd; `lovec lab all|quick|report|...`): each creature and build attacks respawning target fish (one at a time, and a 4x4 school at the formation's spacing) at each wave's health in the real game code for 30 s, with a fixed script (auto-aimed spit, a dash at the nearest fish every 1.2 s, the Jaw when charged, a crack every 6 s), averaged over two seeds. Deterministic, not bot play. Damage is the health the fish lose (so a bite that eats a fish whole counts); kills a second; the game's own damage credits by source.
- [x] The enemy side from the game's tables (waves.lua build, swarm.lua newEnemy, threat.lua rules): fish, health and meat per wave and depth zone; the levels a run reaches (game.lua levelNeed, eating `MEAT_EATEN` of the meat).
- [x] Assumptions in `lab/ladder.lua` (seeds, meat eaten, the stat-buff order, the card wave, the ladder's cards and tiers by wave); results and `lab/out/report.html` git-ignored.
- [ ] The trios (about 830,000 measurements, about 4 hours on 6 processes): run when the machine is free (`Lab.cmd`).
- [x] The pairs on the card expansion (2026-12-02; all 140,363 pairs of 232 cards, one seed, at 2e12b35, 164 min on 4 processes): the median pair adds up (x1.0 base); the outliers: Skewer carried by spores (Fruiting Body or Spore Puff + Skewer: a school at 11,161 hp/s, Skewer alone 66) and Toxic Bloom's bursts cascading (+ any poison: a school at 7,166 hp/s, alone 8): both fixed under the owner's chain rule (a spore takes none of the attack's pierce or Skewer's splash; a burst's stacks set off no burst), now 72 and 23. Brood kills breeding brood (Carrion Lice + Spore Queen: a duel x8 on the Spitfin, x20 on the Moray's low base): the owner's pick, leave it (bounded; judge it in play). A brood cap was tried and dropped: the brood never passes 12 alive in the lab, and a cap that low breaks Spore Storm III and Husk Pod III (16 and 18 spores by design).
- **The Anglerfish on bosses** (the owner's playtest, 2026-12-02: "too little damage"): a boss probe (scratch, the lab's ladder builds, held under the boss or dashing in every 1.2 s, 60 s) found its glow hits a boss at an area attack's burn (2.6 hp/s raw to the bare spit's 6.2), its armor soaks all of it outside the openings (about 40% of the fight), and its build's strength (Lure Gut, Blood Scent: meat and kill chains, 93% of its lab damage) never reaches a boss: 1 hp/s holding, 6 dashing; no boss beaten in 60 s (the Spitfin: the first in 25 s). The owner's pick: the glow burns a boss part 2.5x (`AURA.BOSS_BURN`; the bare glow then matches the bare spit). After: the three bosses in 53, 54 and 37 s dashing (the Spitfin: 25, over 60, 40). Not chosen: 4x; bosses feeding the kill cards (a bigger change for every creature).
- **The Moray on bosses** (the same probe redone for every creature, the lab's script: it swims back to its place, dashes at the core every 1.2 s, uses the Jaw whenever charged; 2026-12-02): the Moray beat every boss in 4-7 s (the others 21 to over 90). Damage to a boss grows Jaw charges (every BOSS.HP_PER_KILL a kill), so the Jaw's own strikes (34-80 damage) refilled it, about half a charge each, on top of its regrowth: about 1.6 strikes a second. The owner's pick: the Jaw's own damage and Jaw Volley's spores grow no charge (game.lua hitBoss). After: 15, 18 and 17 s (the Spitfin: 25, 80, 42). Not looked into: the Harpoon Eel and the Deepshell over 90 s at the first boss in this script (it never swallows shots, the Deepshell's way of fighting). The Moray's Heart of the Eaten pairs (x9 in the pair run) are a one-shot threshold under one seed's stat buffs, not a bug (two seeds: 7.67). Was: Rerun with the card expansion (232 cards; 2026-12-01): `lovec lab cards` and `ladder` are minutes; the pairs grow to about 27,000 and the trios past reach, so they need sampling first.
- Readings so far (2026-12-01, before the expansion): the duel dps is an ideal (a stationary fish, no dodging, no shields), about 15x what a boss fight sees (the old first boss: 210 HP in 45-70 s against about 68 dps). Boss health is calibrated from the old fights instead (boss.lua, jelly.lua). In the school, kill-chain cards (Death Bloom, Predator Scent) read thousands a second because the school respawns at once: a measuring artefact, not the game. Only 2 of the 6 pair shards finished (the run's hour ran out).

## Boss rework (the owner, 2026-11-30)

"Rework the bosses": a giant jellyfish whose whip tentacles are its main attack; a gulping eel that lunges and swings its jaw like an oar; a giant squid; "modular, highly detailed, and large enough to justify being called bosses ... significantly more health". Research: `research/boss-rework.md` (local). The owner's picks (2026-11-30): the jellyfish first, built and playtested before the eel and the squid; fights 2x, 2.5x and 3x as long as today's (about 100, 140 and 180 s), each boss's health set from the lab's single-target damage for the reference build at its depth; the eel's jaw sweep can be parried with a dash bite on the jaw.
- [x] `rig.lua`: chains (follow, swing, capsule hits).
- [ ] The jellyfish's art (art agent, in progress): the bell (idle, squeeze, jet, recoil, damaged; sockets for 4 whips, 2 oral arms and the core), whip pieces (root, mid, thin, tip, stump), oral-arm pieces, a crack and a sting cloud; a hand-drawn mock for approval.
- [ ] The engine for rigged bosses: limb parts on chains with capsule hits, a lethal zone (a whip's last 30%) apart from the part's hit zone, a window flag that opens a shielded core, a track-then-freeze lane, the contact rules (a part's safe zone does not hurt).
- [ ] The jellyfish's moves (research/boss-rework.md 4.2): Lash, Drop-lash, Pincer, Reaching, Curtain, Bell lunge, Sting volley, Alarm, Net drop; phases; whip and arm breaks; its health from the lab; every timed effect keeps updating in the meat collection (tests/test_clear.lua).
- [ ] The owner's playtest; then the eel, then the squid.

## Systems synthesis (2026-12-02, the owner's request and picks)

The owner: "Evaluate the item-evolution-body part-family mechanics ... give suggestions on how to synthesize everything", "take into account all relevant mechanics, the transitions between them". The review: research/systems-review.md (local). The model: the body is the build, and the molt is evolution. The owner's picks: attune and fuse; keystones as the legendaries; Currents; start with the language, then the Den.
- [x] **Phase 1, the language** (2026-12-02; e865203, ff70db1): family gems on every card (a bridge one to each family, Iridescent two) and a badge in focus lighting the cards that make its count; each part's job (body.lua JOB) on its slot, "1 of 2 places grown"; Gut out of the interface; the Crest flashes moved to every 10th hit (as Thunderclap counts). The audit found the parts' jobs kept but for those flashes (the dash as a condition on another part's trigger is fine). Frames by family: wired (ui.frameFor), the art agent drawing them and the ui_gems sprites. Was: **Phase 1, the language:** family colour everywhere (frames: the art job; marks, flashes, badges); family pips on every card and badge (a bridge 1 + 1, Iridescent 2), a badge in focus lighting the cards that make it; each part's job written down and audited; the words (tier, rarity, family rank, level, depth; Gut out of the interface); the Crest flashes off the dash (the Fins' job).
- [x] **Phase 2, the Den** (2026-12-02; 8dbe025): a cleared wave opens the shop; its banked levels wait as GROW, their picks over the shop and back (Esc backs out); leaving takes them first; before a boss the picks still come first; the meat phase's last second pulls every piece in. The Blood Tide's kept upgrade already shows in the shop's header. The boss's keystone pick moves to phase 3 (with the grafts). Was: **Phase 2, the Den:** one screen between waves: the level-up picks as growth picks inside the shop screen, the Blood Tide's upgrade as a button, the boss's keystone pick in the offers row; the meat phase's last pull.
- [ ] **Phase 3, evolution** (in progress, 2026-12-02): done: keystones gated by family (pool.lua keystoneOpen: a family grown at the first boss, rank 4 from the second; Twin Maws always; a2c1158); attunement (a part whose cards share a family counts one gem more, f2eb906; a part, not each card, so rank 6 stays a capstone); fusions (fuse.lua: two cards in a part whose families make one of the 7 duos fuse at the molt, one place between them, the duo's rule on; selling either breaks it; the body screen marks a pair TO FUSE and a fused one by its duo's name; Caustic Rot reworded for poison that runs by the second, Decoy Brood for Crossfire's ink). The grafts (2026-12-02, the owner: "Build as drafted"): grafts.lua (the six creatures' 3 paths and 2 variants each, as cards: Pool.def falls back to them; a crowned frame in the family's colours; a graft counts one gem toward its family, two with its variant) and graftfx.lua (three shared mechanics: the bell, before the chitin, a layer's cost, refilled by dash bites, the Eel's chain, the Deepshell's shells, the Moray's barnacles a bite at a time; the overcharge, three dash bites in 3 s for 3 s, the attack's hits paralysing and each creature's own; the lash on a dash). After bosses 1 and 2 the boss's parts come first (no reroll or banish), then its spoils are a keystone pick (gated by family; none open, none shown), then the molt. The HUD shows the bell's charges. Tests: tests/test_grafts.lua. The molt's moment (576e740): as a molt's shop opens, THE MOLT over the creature with the graft taken, the fusions, the parts grown and the depth ahead; a bell's cost never takes the last layer. A graft draws on the creature as mutations do (graft_<creature>_<path>, stage1 the path, stage2 and stage3 its variants), once its art exists. Left (art): the 18 graft plates (a path's plate shared by its variants) and the 18 graft overlays; fusion plates are not needed (a fused pair shows as its two cards and the duo's name). Was: **Phase 3, evolution:** the molt scene (the graft, then fusions, then the form); keystones gated by family (any held at boss 1, rank 4 at boss 2), the 7 legendaries cut; attunement (a part's two cards of one family count a pip more each), then fusions (two cards of a duo's families fuse at the next molt into one organ, freeing a place; the 7 duos).
- [x] **Phase 4, Currents** (2026-12-02): a run has 4 families in the water (families.lua rollWater: the creature's 2 natives and 2 drawn, from the draft's rng); the shop's Native and Wild cards weigh a family neither in the water nor grown at 0.25 (about one card in six from outside; pool.lua); each tide brings a family not in the water (the shop's tides show BRINGS ...), swapped in for the drawn family grown least, the natives staying; the badges of families in the water wave along their foot, and a family's pane says IN or OUT OF THE WATER. (Named "the water" in the game: Riptide's push is already called a current.) Tests: tests/test_water.lua. Was: **Phase 4, Currents:** 4 families in the water each run (the 2 natives and 2 drawn), the shop dealing mostly from them and families grown (a share from the rest), each tide adding or swapping one.
- [x] **Phase 5, the body shows the build:** the creature's glow in its leading family's colour, rank 6 patterns (art). Done (code, 2026-12-02): the creature's own light turns toward its leading family's colour, 30% at 2 gems, 58% at 4, 85% at 6, a tie keeping the leader it had (main.lua fx.familyGlow: a draw-time recolour of the hand-drawn glow, as the card variants' looks). The patterns (the owner's pick, 2026-12-03: one for each family; code 8094f76, 7571092): at rank 6 an `<anim>_<family>` row on the run's current art (hatchling, adult or leviathan sheet) replaces the plain glow (fx.glowPattern), with a halo baked as the glow's (1ac5328). Art (art/QUEUE.md job 17): the Spitfin's seven (f990a4c); the Glass Medusa's (1537a14, a first pass: acid, light, spore and venom faint). The owner's picks after it (2026-12-03): patterns on every form of all six creatures; the swim frames only from here (the rig draws `idle`); one hand-placed grid with a colour mapping per frame counts as hand-drawn. Done (2026-12-03; art/QUEUE.md job 17, closed 925f01f): all 18 sheets, the hatchlings, adults and leviathans of all six creatures, seven patterns each (the Medusa's faint first pass redrawn, 8282ad0). Weakest read: acid, whose family colour sits near the mint bodies (the tint keeps 15% of the drawn colour); ink the heaviest.
- [x] **The lab's boss step and its fixes** (2026-12-02): `lovec lab boss` (lab/bossfight.lua): each creature with the ladder's build at each boss, untouchable, two seeds; `lab boss eager` with every creature dashing whenever it can. Found: dash bites are most of everyone's boss damage (dashing whenever possible about halves every fight); the Deepshell slowest at every boss, the Anglerfish at the first two; the Spitfin slow on the eel where its build swaps the spit for Shock Coil (a ring's small hit, once on a boss); the Moray fastest at most; the Harpoon Eel 6 s at the squid dashing constantly; the gulper (switch off) slower than the eel for the ranged creatures, to tune before it goes live. The owner's picks: Shock Coil's ring hits a boss part 2.5x (shots.lua COIL_BOSS); the Deepshell's own shells 1.5x (game.lua BOSS.SHELL_DEEPSHELL); the Moray's Jaw 0.8x on a boss (BOSS.JAW_MORAY); the rest for playtests. Re-measured after those and the tired fins (6265da8), dashing every 1.2 s / whenever ready: first boss 18-56 s / 16-29 s, the eel 19-65 s / 18-37 s, the squid 7-38 s / 7-25 s; still out: the Harpoon Eel at the squid (7 s), the Spitfin at the eel (37-58 s), the gulper for the Deepshell and Anglerfish (52 s and 34 s dashing; tune it before its switch goes on). On the shared dash refill (b246f22), dashing every 1.2 s / whenever ready: first boss: Moray 18/17 s, Spitfin 30/23, Medusa 29/39, Deepshell 31/34, Eel 33/33, Anglerfish 56/30; the eel: 18-72 s / 18-52 s; the squid 8-38 s / 8-37 s (the Eel 8 s). Under the lock (1006496) the Eel's first boss had been 69 s and the Deepshell's over 90.
- [x] **Dashes from the Fins** (2026-12-02, the owner: "Instead of having dashes as a stat upgrade, lets have each fin part give +1 dash. Also, get rid of the 'pull you in' stat upgrade for the angler, it doesn't improve your run and if anything makes it harder"): Extra Dash and Drawing Glow out of the level picks (statbuffs.lua); each card grown in the Fins (a negative one too) is +1 dash (traits.lua mods, body.lua Body.grown); the Fins' job line says so.
- [x] **The shared dash refill** (2026-12-02, the owner: "why don't we just start the cooldown after the last dash each time? Instead of having them independently recharge"; their picks: all charges back at once, replacing the lock below, and, told the ceiling, as is): every dash is untouchable; the spent charges regrow on one timer that every dash restarts, all coming back stats.dashCooldown s (0.9 at base) after the last dash (game.lua `Game.spendDash`; the dash bar's spent segments fill together). A parry or a close dodge at a boss cuts the shared wait by half a cooldown (`CardFx.refundDash`). Ceiling, dashing again as each dash's untouchable time ends (60 s): the Spitfin 33% with 1 charge, 50% with 2, 59% with 3, 71% with 5; the Eel 49%, 65%, 74%, 82% (the owner chose it knowing this; not chosen: a wait growing per dash spent, about 38% whatever the charges; the lock kept too; a 1.5 s wait for all). Found first: the lock's 1 s rest also locked a relaxed dash every 1.2 s, the Harpoon Eel's first boss 23 s -> 69 s. Tests: tests/test_dash_refill.lua (was test_dash_lock.lua), tests/test_creatures.lua. The spent fins below were replaced by it.
- [x] **Spent fins: the dash lock** (2026-12-02, the owner: "spamming dashes is a bit too strong and basically makes any creature invulnerable permanently"): a creature was untouchable a share of N x 0.30 s / 0.9 s with N charges regrowing side by side, so 3 charges (two Fins cards) were untouchable all the time, the Eel 97% from its start (0.44 s each), and a boss bite's 0.74 s bounce and half dash back made it so at a boss with fewer. First built as tired fins (6265da8: a third dash in a row swam unprotected; cap 55%), then replaced the same day by the owner's rule: "three dashes still makes you invulnerable, but if you dash three times in a row you have a two second cooldown minimum until you can dash again". Every dash is untouchable; the third in a row locks the dash 2 s from its start (game.lua `Game.DASH_LOCK`: CHAIN 3, LOCK 2.0, REST 1.0). A row ends once the creature has been touchable 1 s (the owner's pick: with 0.5 s, pairs of dashes slip past the lock at 55%). Inside the gulper its dashes bite out whatever the lock. Shown on the dash bar over the head: one grey bar refilling, then the flash; a low dash sound as it locks (main.lua). At a boss only a parry or a close dodge gives half a dash back (`Game.dodgeRefund`), and the bounce is untouchable 0.5 s from the bite in place of the dash's rest. The dash's length, speed, chaining and side-by-side regrowth are unchanged. Ceiling, dashing again just as the untouchable time runs out (tests/test_dash_lock.lua, 60 s): the Spitfin 35% into the lock, 37% in pairs that never lock; the Eel 46% and 47% (were 99% with 3 charges and 97% with 2). At the first boss, dashing whenever a charge is up (a scratch probe, one seed, chitin damage off): 24-30% (the Eel 29-36%), were 99-100%. Tests: tests/test_dash_lock.lua, tests/test_clear.lua (the lock runs out in the clear), tests/test_boss.lua (a plain bite gives nothing back). Not chosen: charges regrowing one at a time again; untouchability on its own clock. Left: the owner's playtest (the 2 s is the number to watch: no dash, no dash bites); the lab's boss numbers move (`lovec lab boss`).
- [ ] **The final boss rework: the Dread Squid** (2026-12-02, the owner: "Its the final boss, so it should be the most difficult boss to fight and be pretty unique and powerful ... come up with a boss fight sequence that feels appropriately epic"; research/squid-rework.md, local). Found: by the lab's boss step it was the easiest boss (8-38 s; the eel 18-72), the size of the others, no defining idea, no climax. The owner's picks: all three acts (the Watcher: hidden in the dark, the Gaze's light marks where its arms strike, the Club Spear, Ink Bloom's decoy eyes as its channel; It Rises: it hauls into view, two arms gripping the walls narrow the arena; the Grapple: sever the anchored arms to win the space back, the Beak's pull and chomp to parry, the Clubs, its skin's patterns on the beat telling the sweeps; Into the Abyss: it inks the whole screen; Last Light: seen only by its photophores, lunges from the dark, arms lit only by their suckers, white flares), the dark acts, about two minutes for a good build (health from the lab, about 2.5x), and the climax, the Embrace (from 10%: eight arms spiral in, three bites on the eye through the turning gaps; the eye bursts in light, it sinks). Built (2b4db39, e902c58): dreadsquid.lua behind boss.lua `Boss.DREAD` (off), the game's hooks (the arena its gripping arms narrow, `Game.finishBoss` for the finale, its darkness setting the light map's level and its own lights), stand-in drawing (main.lua fx.drawDread), tests/test_dreadsquid.lua; the lab's boss step measures it as dread. Tuned (the eye 1900, from 1250): dashing every 1.2 s with the ladder's builds, untouchable, the Spitfin 107 s, the Medusa 109, the Anglerfish 116 (the middle, about the owner's two minutes; real fights with dodging run longer), the Moray 45, the Harpoon Eel 32 (dashing whenever ready, its weapon), the Deepshell 207; the old squid 8-38 s. Next: its art after the gulper's; a dev key to fight it; the switch on.
- [ ] **The gulper rework** (2026-12-02, the owner: "rework the gulper eel boss ... a hinge that elongates and extends like a snake eating an egg, like how gulper eels behave in real life. The animation is kind of clunky and it feels unfinished"; research/gulper-rework.md, local; their picks: swallowed, bite out; the moves rebuilt around the mouth; ultra-black with lit lines; the code now, its art after the graft plates). Done (code, behind boss.lua Boss.GULPER, off; dev key F12 turns it on): gulper.lua, the jaw in two bones that unfold and lengthen, the pouch between snout and jaw that stretches and balloons, the head turning to aim its mouth; its moves: lash (the outer bone kills, a dash bite parries), engulf (its channel: unfold, balloon pulling you in, the snap; three bites on the pouch break it), lungefeed (a lane, the mouth opening at its end), scoops (three snaps where you were, the head darting), the lure's V and the knot kept; swallowed (game.lua Game.swallowedTick): the swallow is the hit, you ride the bulge down its throat, each dash (a charge) bites from inside past the armor, the third bursts you out (it is stunned, open), not out in 2.5 s you are digested (another layer) and spat out with the gill jets; drawn on the eel's pictures with a code-drawn pouch and jaw as stand-ins (main.lua fx.drawGulperArt); tests/test_gulper.lua. Its art: six of nine sheets drawn (body, head, the two jaw bones, pouch, lure; the art agent), drawn on them (062d71f: the head's 80x40 frame, the pouch's folded skin in the shut mouth, the body strip following its drawn taper on a smoothed spine). Tuned (2026-12-02, the lab's boss step, two seeds): its drawn head let shots through outside a skull circle of radius 20 (3a99995: now its whole frame soaks a shot as the maw, as the eel's); the owner's pick, the throat 300 and the coils 50 (from 400 and 80; 14d797d): seconds by creature Spitfin / Harpoon Eel / Moray / Medusa / Deepshell / Anglerfish 53 / 22 / 20 / 16 / 57 / 72, the old eel 59 / 24 / 20 / 24 / 72 / 65. A bot sweep with both reworks on (`GULPER=1 DREAD=1 lovec bot sweep 1`): no crashes; its god runs stalled in the Dread Squid's Embrace (the bot now bites the eye there, 8bd6245) and the Deepshell's in its first act (not a lock: the eye takes damage almost only while open, its armor of 570 regrowing in about 3 s; with no dash bites the Spitfin still wins in 220 s, the Deepshell's 1 dps does not). Swept again on 8bd6245: no crashes; 15 of the 18 god runs win (were 3); the Deepshell's three still run out of time, slow and not locked (the gulper at Threat 4 down to 21 of its throat after 1179 s; the Dread Squid in its first and second acts). Next: its last three sheets (the tail organ, the bulge, the effects), then the switch on and the old eel retired.
- [x] **The Moray after a review** (2026-12-02, the owner: "jaw speed should be travel speed instead of regeneration speed, as the cap on the moray is how fast its jaw returns. We might also want to rethink the jaws clearing projectiles and auto-eating the meat, as it makes the moray very strong"; a review agent's report, research/moray-review.md, local). Found: the Jaw's speed is its cap only in a thick school, where kills paid 89% of its strikes through the chain's multiple on charges (at bosses and in ordinary waves its cap is its regrowth); its strike cleared about 13% of fish shots; a rescue every 2 s with charges regrowing every 2 s was an extra life every 2 s (survived a hit every 2 s for 4 minutes); the Jaw took 76-87% of all meat at the strike; bugs: stored shells never fired (no spit), a rescue while a Jaw was out replaced it, no pick raised Jaw speed, the lab's Moray was all Sharper. The owner's picks, built (d68f217, a9b9d09): its speed is its flight and its return (the 0.16 s snap back scales with it), Swifter Jaw offered again to it alone, Quicker Jaw named Jaw Regrowth; its kills refill a flat share, not the chain's multiple (the Eel's gorge unchanged); a strike swallows only its devoured fish's shots (the overcharged gulping graft still all in its bite); a rescue tires the Jaw 4 s (`Game.JAW_TIRED`); its meat is pulled home over 0.4 s (`Game.JAW_MEAT_HOME`); its stored shells ride the strike; the rescue's Jaw-out fix; the lab names the creature for its stat picks (its Anglerfish now takes Quicker Glow too). Tests: tests/test_moray_jaw.lua, test_clear. Left from the review: Sharper Jaw does nothing to fish (ring fish take no hit), Wider Jaw uncapped, charges wasted at the cap, the hit-count cards slow on it, nothing on screen says a tired Jaw; the owner's playtest.
- [x] **Poison faster; the Medusa's Quicker Venom** (2026-12-02, the owner: "buff poison tick speed and add it as a stat buff for the medusa"): poison burns continuously, so its speed is its damage a second. The owner's picks (f06bdf9): every poison burns 1.5x as fast (`VENOM_DPS` 0.75, from 0.5): on one tough fish the Medusa's poison passes the Spitfin's spit at about 2 s (was 3), still behind it at 1 s (dealt by 1/2/3/4/6 s: 2.7/11.0/24.0/41.7/77.1; the spit 4.8/12.0/16.8/24.0/36.0); Quicker Venom, the Medusa's own stat upgrade, burns all its poison 10% faster a stack (`stats.venomRate`), beside Venomous.
- [x] **The Medusa's opening** (2026-12-02, the owner: "Medusa still feels very weak ... a hard time getting through the first few waves"; 29b2df5). Measured (bare, standing still, untouchable, 5 seeds; a scratch probe): from wave 3 she was already safer and faster than the Spitfin, but in waves 1-2 a stung fish lived long enough to dive into her (wave 1: 35 fish reached her, 5 the Spitfin; fish and shots 56 against 21; wave 2, 98 against 69), and a quarter of her hits landed on fish her poison had already doomed. Not the cause: doomed fish's shots (1-7 a wave), her globs' damage alone (0.9x: 33 fish still), freezing more of them. The owner's pick: a fish's first sting bites at once, one second of its poison (`Game.STING_BITE`), and her aim passes over fish her poison has doomed (`Game.doomed`). Now: wave 1, 21 against the Spitfin's 21, in the same 23.6 s; wave 2, 74 (69); wave 3, 89 (163); wave 4, 150 (234). R4 holds (behind the spit at 1 s, past it by 4). Tests: tests/test_medusa.lua. Left: the owner's playtest; from wave 3 she may now be strong.
- [x] **Hit counts to chances; the variants as stat buffs** (2026-12-02, the owner: cards that need several hits on the same fish rarely fire, the fish dead first; the variants "just stat buffs of various kinds", Abyssal keeping its slot; 8ffa8b5). Found: three cards counted hits on one fish (Mindrot, Static Spit, Puppet Master II-III) and the Medusa's frenzy its stings on one; 13 others count across every fish (the Crests, Thunderclap, Flash Bulbs, Lamprey Globs, Orbit Pearls, Cone Snail Dart, Clamshell Lip, Pearl Bite) and fire whatever dies. The owner's picks: the four to a chance on any hit (Static Spit 20/25/25%, Mindrot 15/20/20%, Puppet Master 10%, the Medusa's frenzy 15% a sting); the 13 stay counts; the variants while grown: Glowing +20% damage, Nacre +1 chitin layer (`Cards.variantMods`), Abyssal no slot; gone: every variant's +25% card power and Nacre's tier up. README updated. Iridescent was +20% meat for a moment; the owner then had its double family count back ("I liked that"; 0184ee3).
- [x] **The bosses' area effects, all drawn** (2026-12-02; art/QUEUE.md job 11, 8dd38e7): its four sheets (2026-12-01) were already wired for the marks, lanes, curtain, shadows and channel counter; now the markers too (the eel's and gulper's arcs, slam and gulp rings, the coil's gapped ring; the jellyfish's ring; the old squid's ball; the Dread Squid's Gaze mark and beak marker: track pieces following, lock pieces set; `fx.markerRing`, `fx.markerArc`), the Dread Squid's shadows (boss_shadow and the lock ring) and its spear (the live lane's tiles). Plain lines remain only for a missing sheet and the curtain's gap. The job is ticked when the owner has seen them in play.
- [x] **The graft overlays in the game** (2026-12-03, dbef245; art/QUEUE.md job 13 step 2): the art agent drew all 18 (stage1) and the tentacle path's variants (Oar, Lure), but art/tool/load.lua took an overlay's socket list only on mut_ sheets; with the owner's go-ahead it takes graft_ sheets too (needing meta.graft), the 18 are indexed and built, and main.lua's mutationLayers draws them (checked in the game through the built sprites: the Spitfin's three, the Moray's Oar). Left: 17 isolated-pixel warnings from these sheets (the art agent), the lantern and bell variants (the art agent, now), overlays have no glow layer (drawMutation draws the base frame only).
- [x] **The Moray: the review's last two** (2026-12-03): aiming its Jaw at the thickest school in reach measured no gain (a scratch probe, bare, standing still, the Jaw pressed when charged, 4 seeds: fish a strike 2.42 to 2.61 at wave 3, 2.58 to 2.60 at 6, 4.05 to 4.01 at 9; the Jaw stops at the first fish in its line), so dropped; Armoured elites stay eaten whole by the Jaw (the owner's pick: as designed, the counter for every creature). The screen walk on 1f35a4d: clean.
- [x] **Fix: a quick restart kept the last run's depth** (2026-12-03, the owner: "The arena doesn't fully reset properly if you quickly start a new game"; 1803aeb): the game reset its world, but the camera's zoom, the water's depth and the dark glided back from the last run's (after a deep run, HUNT AGAIN drew the arena 1.58x out on its first frame, the water taking about 6 s); a run from the title or game over now snaps them. Checked in the render harness (a scratch scene: a deep run, HUNT AGAIN half a second into the summary; the zoom 1.00 from the first frame); the tests do not load main.lua.
- [x] **The lab's boss outliers** (2026-12-03, the owner's picks; 2a891fa; the lab rebuilt on 2ef70b7, cards, builds and boss tables, the old sets in lab/out/stale-*). Found (damage by source): the Glass Medusa's x0.6 damage cut its bites and cards too (at the Dread Squid its Shock Coil 2.8 dps to the Spitfin's 13.4), its poison capped at 5 stacks on a boss (8 changed nothing); the Harpoon Eel's dashes (burst, bite and harpoon each) beat the squids in 8 s and 32 s; the Deepshell had few shots to swallow at the Dread Squid (204 s). Built: the Medusa's x0.6 on its globs alone (`stats.globMul`; venomMul 2.7, its poison as before); the Eel at the squids x0.6 (`BOSS.EEL_SQUID`; the finale's blow exempt, it had stalled the fight); the Deepshell's every third dash bite on a boss loads a shell (`BOSS.SHELL_BITE_EVERY`; every bite overshot, 98 s). Now, seconds at jelly / eel / gulper / squid / Dread Squid, dashing every 1.2 s (whenever ready): Spitfin 30/59/53/27/97 (23/38/40/17/53); Harpoon Eel 33/24/22/16/46; Moray 14/25/24/26/70 (12/21/22/18/54); Medusa 26/31/27/38/214 (20/28/23/32/124); Deepshell 26/39/36/28/147 (23/26/24/16/75); Anglerfish 26/46/34/42/135 (21/43/34/35/102). Left: the Medusa slowest at the Dread Squid at the 1.2 s pace (its build's cards), the Eel fast at the squids still; the owner's playtest.
- [x] **The graft variants drawn** (2026-12-03; 2a772da, a6d576d, a226010): all 18 grafts' variants on the creatures (the tentacle's Oar and Lure, the lantern's Gulping and Rift, the bell's Plated and Snapping), the 17 warnings marked deliberate (particles). Next art: job 8, the body overlays' stage 3 (the art agent, now).
- [x] **Fix: a run could grow all three shot types** (2026-12-02, found measuring the poison change: the lab's Medusa at the first boss took 25 s or 52 s by launch). The cleanup of 2026-11-30 (a159935) dropped the old items' `shot` flag and the card set's Acid Jet, Spine Burst and Shock Coil never had it, so the pool's one-shot-type rule ran on none: a run could grow all three and fired the first that `pairs()` found, in an order that changed from launch to launch. The flag is back and `Shots.held` looks in a fixed order (c939b68). The lab rebuilt on 6dfe448 (buffs, cards, ladder, boss; the old set in lab/out/stale-2026-12-02, local): the builds now keep one shot type (the Medusa's Shock Coil alone), take each creature's own stat picks (the Moray's Jaw picks, the Anglerfish's Quicker Glow), and the Moray's grow into its Shell family now that its shells fire. Seconds at jelly / eel / gulper / squid / Dread Squid, dashing every 1.2 s: Spitfin 30 / 59 / 53 / 27 / 97; Harpoon Eel 33 / 24 / 22 / 8 / 32; Moray 14 / 25 / 24 / 26 / 70; Medusa 52 / 33 / 29 / 39 / 129; Deepshell 31 / 72 / 57 / 36 / 204; Anglerfish 26 / 46 / 34 / 42 / 135. Out: the Medusa at the first boss (52), the Harpoon Eel at both squids (8, 32), the Deepshell at the Dread Squid (204). With the shot fixed, the faster poison takes the Medusa's first boss from 29.2 to 24.8 s (seed 7).
- [x] **Launch-to-launch audit** (2026-12-02, the owner's pick after the shot-type fix): every `pairs()` in the game's rules read; the rest sum, copy or set flags. Fixed: the familiars (Remora, Pilot Fish, Bait Ball) acted in an order that changed between launches, so with two grown a seeded run could not be played back (`Familiars.ORDER`, 281553d); the damage summary's ties sort by name. Checked: three seeded bot runs (Medusa, Moray, Spitfin), each in two processes, ended identically.
- [x] **The Moray: the review's leftovers** (2026-12-02, the owner's picks; 0925d3f): the fish in its strike's ring take a bite of 1.25x its damage (`Game.JAW_RING_DAMAGE`, an area's hit: a wave-1 drone takes two), so Sharper Jaw grows against fish; at full charges its next charge keeps growing and waits, ready the moment one is spent; the Jaw's bar greys while tired. Wider Jaw stays uncapped (their pick).
- [x] **The boss art wired** (2026-12-02, 7fece3e): the Dread Squid's eye (by the moment; its pupil under the lids, clipped to the sheet's aperture rows, following the creature, narrowing as the Gaze locks), mantle (its skin's pattern on the sweeps, its photophores lit in Last Light and lighting the dark from the drawn lenses), arms (strips on a line: hanging, reaching, the sweeps), walls and clubs; bodies before the dark, their glow over it; then (c6f062f) the beak under the eye (opening through the pull, its chomp, broken), the decoy eyes (slits fixed, gazing as one strikes), the Gaze's cone of light and the slams and chomp scaled to their hazards: all nine of its sheets drawn (art/QUEUE.md job 15 done). The gulper's effects sheet: the snap at its lips, the gill jets as they fire, the water streaking into the ballooning mouth. sprites.lua keeps each sheet's manifest entry (its extras).
- [x] **Phase 6, meta:** discovery in the Collection, the expansion unlocked by milestones or Pearls, aspects in the Workshop. Done: discovery (2026-12-02): a run notes every card offered (game.lua offersFor, run.seen), the profile keeps them (save.lua seen.<id>, Save.see at the run's banking and on leaving from the pause menu; a card badged or found in a variant counts), and the Collection's cards tab shows the rest as "?" with SEEN n OF N; tests in test_save and test_den. The expansion by family (2026-12-02, the owner's picks: rank 4 or Pearls; profiles from before keep it all open): a new profile starts with the 120 core and Crest cards; a family's 18 expansion cards (def.more) open by its milestone, "<Family> Grown" (rank 4 in a run: save.lua famBest from the run's peak, traits.lua refreshRanks; +40 Pearls), or for 150 Pearls on the Workshop's new THE FAMILIES page (after the creatures); closed families' cards stay out of every offer (Milestones.locked, through setLockedItems); save version 4 opens every family for the profiles from before. The Collection's families tab says how each opens, under the grid (its note had run past the panel). The aspect (2026-12-02, the owner's pick: the water, through prestige): a creature's first prestige opens it; on the creature screen F (the pad's Square/X) cycles none and the families not native to it; the one chosen starts in the water every run in place of a drawn one, and no tide swaps it out (families.lua rollWater, bring; save.lua aspect.<creature>, a family's index); tests in test_water.
- [x] **Every 6% stat upgrade is 10%** (2026-12-03, the owner: "Make every 6% stat buff 10% instead"; 51e063c): Quicker Spit, Jaw Regrowth (the Moray), Quicker Glow and Wider Glow (the Anglerfish), +10% a stack.
- [x] **The overlays glow** (2026-12-03; 41bf33d, 82b4c27; art/QUEUE.md job 16, done 92c0dfb): an overlay's `<stage>_glow` is added over it at the music's glow level, on the rig and off it; all nine card overlays drawn with one, and the grafts'. Faint, by the art agent's notes: Feeding Frenzy (a small light at tier III), Razor Fins at tiers I and II, Twin Maws.
- [x] **The bells on the head** (2026-12-03, the owner: "The Second Bell graft should probably go on the creatures head, it looks strange at the bottom and there's some weird clipping going on with the swim movements", then "The bell should be at the top for all creatures"; 33e07b2, 40cf356): every bell graft at the crest or maw socket, drawn under the body (the Medusa's had hung across its tentacles at the core). Checked swimming and turning, the path and both variants.
- [x] **The Deepshell's spit** (2026-12-03, the owner: "Buff the deepshell's basic attacks", their pick; 3ec3dde): its volley hits x2.4 (the Spitfin's field: not its shells or splashes) at 1.3x the Spitfin's gap (was 1 damage at 1.6x, a quarter of the Spitfin's spit). Measured standing still, no dashing, 4 seeds, waves 1-4: 69 / 120+ / 120+ / 120+ s before, 31 / 40 / 87 / 119 after (the Spitfin 24 / 32 / 70 / 98). Lab bosses with the saved builds: 26/36/30/34/156 s before, 23/30/27/24/131 after; the others unchanged.
- [x] **Thicker Nacre: +5% shell damage, +10% size** (2026-12-03, the owner: "Change the deepshell shell damage upgrade to +5% shell damage and +10% shell size"; ec3bf42; an exception to the 10% damage step): a new stat, shellSize, grows a shell's hitbox and its art; the stats list shows SHELL SIZE. Open: with the card in focus, the row's "X1.10 > X1.21" is narrowed hard beside its long label, as VENOM TIME's already is.
- [x] **Fix: HUNT AGAIN kept the last run's graft and stat upgrades** (2026-12-03, the owner: "I just restarted a run and still had an item from the previous run, which leaves pools of acid. Its not showing up on the body diagram but the family indicator is lit up"; e571d7f): HUNT AGAIN restarts the same game (Game:start), which never cleared the graft (its family's gems: the Spitfin's Tentacle Tongue is Acid, Corrosive Maw's pool on every hit), the cards' clocks and counters, the fusions, the boss flow's pending picks, the aim or the swarm's mine and hook timers; and it built the new run's stats before clearing the stat upgrades and variants (after a two-boss run: damage 1.20 and a 0.325 s spit gap on the restarted run, a fresh run's 1.00 and 0.390). tests/test_restart.lua: a run to its second boss, HUNT AGAIN, every field against a fresh run's. Seen on the way, not changed: a pool's timer stops while the shop is open (the shop pauses the water), so pools from the wave's end sit there, frozen, through it.
- [x] **The stat upgrades compared; four fixed** (2026-12-03, the owner: "Are there any that are basically useless and should either be reworked or buffed? How do they compare in power to one another?"; their picks, f54741a). Measured in the lab (each upgrade at 3 more stacks against the ladder's stat buffs, no cards; fish at waves 3 and 8, the eel and squid bosses; scratch probes, local). Strongest: Piercing Spit and Wider Jaw on schools (+50% a stack), Sharper (+6-9% a stack on bosses), the creatures' rate picks and Brighter Glow (+8-16%). Fixed: Longer Lunge made the Eel worse (-18% a stack: its burst goes off where the dash ends, past the fish), now Quicker Lunge (dashes regrow 10% sooner a stack: +7-9% on the bosses); Lingering Venom measured nothing, now Spreading Venom (a poisoned fish's death passes its poison to the nearest fish, 20% a stack: +11% a stack on a school); Venomous and Acidic did nothing on a boss, now they set off on its parts (+1 to +13% a stack by creature; a part's corrode now runs down); Stronger Tail 10% from 5%. Still weak, not changed: Swifter Jaw, Keener Light, Thicker Nacre, Wide Gullet, Acidic on fish for creatures whose hits kill outright.
- [x] **The body panel's crowded parts** (2026-12-03, the owner: "We need to figure out what to do for the card slots when there are more than four of them. It gets compressed too much"; their picks, 15fadb1). A part's cards split its 104 px box evenly (52 px at two, 26 at four with Twin Maws III, 17 at six: unreadable). Now past two they fan like a hand at a two-place card's width (the one in focus whole, the rest edges with their tier); an Abyssal card is a badge in the part's name strip; a fused pair is one card, its second an edge band below it; a fusion's label covers the whole name strip. The shop's side and the stat pick's (one panel). Checked in the render harness (scratch scene) and the screen walk.
- [x] **YOUR BODY with the shop's creature window** (2026-12-03, the owner: "Speaking of the 'your body' screen, it should have the same creature window that the shop has"): its left is the window the shop and the stat pick show (the creature, its parts and cards, stats, family badges, all inspectable; bc03a5e); its right the stat buffs and the details of what is in focus, below them rather than over the window; the D-pad moves across it as in the shop.
- [x] **The creature in view between screens; the graft pick's preview** (2026-12-03, the owner: "I want the creature to be visible and dynamically moving between each screen from startup until a game over or when paused ... add the creature window to the boss graft selection with a preview of what the selection would look like"; dfc5352). Filmed start-up to a boss's picks first (a scratch harness scene, real time): the gaps were the start screen to the creature pick (it appeared in its well), the shop's GROW to its stat picks (it dropped to the water and swam up again), a pick or YOUR BODY back into play (it was simply there), and the graft pick (no creature). Now it swims to its well; one window openness for every screen that shows it (ui.win), so it stays between them and swims home over the water into play; the graft pick has the creature window, the offer in focus grafted on as if taken.
- [x] **Two or more families at rank 6 overlap** (2026-12-03, the owner: "When more than one family set is complete, I want the glowing effects to overlap"; 5fee91f): each complete family's pattern in its own colour, added over the others, sharing the light (each pattern 1/sqrt(n), halo 1/n: four at full washed the body white); a newly complete one fades in.
- [x] **MODIFY CREATURE** (2026-12-03, the owner: "relocate the customization button. It should be under the creature select area and say 'modify creature', it doesn't appear that you can get there with just controller inputs right now"): the Workshop's button in the creature's panel, at the right column's foot under the depth picker (first under the panel: off the screen for the four whose panels fill it, the owner's report), its pad button (Triangle / Y) or Tab under it; the corner keeps < MENU. (The footer that named Triangle lies under that screen's art, unseen.)
- [x] **Seeding Spit and Shock Coil III to a chance on any hit** (2026-12-03, the owner: "For the anglerfish at least, there are still cards that have 'if you hit an enemy three times' effects"; their pick; 939babc): the audit of 8ffa8b5 had missed two per-fish counts. As Static Spit's: Seeding Spit 20% of hits sprout the fish, 25% from II; Shock Coil III 25% of a ring's hits paralyse 1 s. A search for counters kept on one fish finds none left (the Medusa's stings: a chance already).
- [x] **The Nacre Bell worn like a hat** (2026-12-03, the owner: "The Nacre bell should also go on top of the creatures head like a hat"; 264f961): the Deepshell's bell at the crest drawn over the body, its margin on the head (pivot 5,7).
- [x] **A fanned part shuffles** (2026-12-03, the owner: "When more than two cards are in an item slot, I want switching between them to look like physically shuffling the cards back and forth"; 0cebada): the card coming to the front lifts, tilts and slides over the others, the one it replaces dips and slides behind (SH.SHUFFLE 0.28 s).
- [x] **A run the owner could not lose** (2026-12-03, the owner: "Find out what made my last run impossible to lose. I was standing still but wasn't taking any damage"). The profile (its backup against it): a Deepshell win at Threat 4, with Clamshell Lip, Pearl Bite, Calcified Gut, Sea Urchin and nine more; the owner: the Plated Nacre Bell, the god mode not known. Measured (a scratch probe, the cards at III, 4 chitin, wave 10, standing still): the plated bell took 76 of 100 hits, refilling 34 times (its own breaking hit counted toward the rebuild, Clamshell Lip loading the rest), yet the creature still died, so another source is not ruled out (the dev god mode outlives HUNT AGAIN; a card the profile cannot show, as Meat Shield with a full purse). The owner's picks: the plated bell's own hits no longer rebuild it (f664067: 38 of 62, 15 refills), and a run log, lastrun.txt in the save folder (ff196fb): the build, what reached the creature and what stopped it.
- [x] **Ten difficulty levels; the Torchfins a difficulty** (2026-12-04, the owner: "make the sweeping beam enemy part of a difficulty upgrade rather than have them be a base enemy ... break the layers in half like 'Sunlight I' 'Sunlight II' 'Abyssal I' 'Abyssal II' ... to have ten levels of difficulty"; their picks: the Torchfins from Midnight I, a Loosejaw in their places above it, old profiles at each zone's I). threat.lua: ten levels, Sunlight I (the base game) to Hadal II, each adding rules to the levels above: II more dives; Twilight I faster shots, II older fish; Midnight I the Torchfins (their places in waves 5-12 and their beams; above it swarm.lua spawnWave puts a Loosejaw in each place and drops the beam timer), II less growth and fewer shards; Abyssal I bigger waves, II fiercer bosses; Hadal I a reroll fewer and faster fish, II half the fish older. +15% Pearls a rule in force (Hadal II +165%). Save version 5: a profile's open level, each creature's best and each card's badge doubled (a zone at its I); the ten levels of before the zones convert as before, then double. The depth picker: each zone's art band two levels, its I above its II, a faint line between, "LOCKED" once a zone; badges the zone's art and colour with the level's letters ("MII"). Milestones: Rising Tide at Midnight I or deeper, The Deep Wakes at Hadal I or deeper. Tests: test_threat (the ladder, the Torchfins' places, the migrations), test_milestones, test_attackers (the Torchfin's tests with its rule alone in force).
- [x] **Every stat pick at once; the fan shuffle; the stat screen's text** (2026-12-04, the owner: "I wanted the cards taking up the same slot to be able to shuffle past one another to the front when selected. There's also some text collision issues for the stat upgrade screen. In addition, the stat upgrades happen both before and after the shop. I'd prefer to get all of them done at once."; their pick: all before the shop). The picks: every level banked is picked in a row as the wave ends (game.lua continuePicks), then the boss's parts or the shop; they had waited in the Den (the shop's GROW) except before a boss, and the boss's levels waited for the next shop. The Den's GROW stays for a level banked in the shop itself. The fan: a fanned card never moves, only the stacking changes, and it flipped at once. Now the new front card is pulled up out of the stack still behind the others (SH.SHUFFLE_RISE, 0.55 of its height), the stack takes its new order at the arc's top (SH.SHUFFLE_SWAP, 0.45 of SH.SHUFFLE 0.30 s), and it drops in over them. The text: the stats column takes a short label where the whole one leaves no room (SH.STAT_SHORT: VENOM, LUNGE, BITE, CHARGES, SIZE, BURN, GULP...) and a lit row shows only its new value (the card says from what); JAW became JAW EVERY. A stat card's foot drops to its values alone when the text needs the room; Hungrier, Spreading Venom, Venomous and Acidic's texts were trimmed, so every stat card fits at three cards (224 px) and four (168), measured with the pixel font. The heading and subtitle rose 6 px, clear of the focused card's rim. Tests: test_den (rewritten: the picks first, the Den for a level banked in the shop), test_boss, test_dev, test_run; 1026 pass.
- [x] **A Maw card a glob; Spore Sacs a sac** (2026-12-04, the owner: "Make it so that adding a maw part adds a glob source (ie two maws = old double shot, three maws = old fan shot). Adjust for the non-glob based creatures to suit them (moray shoots two jaws at a time, harpoon eel shoots double harpoons, angler gets bigger aoe)"; their picks: each Maw card counts (a fused pair one, at least one), every glob full damage, the glow +20% reach a Maw, Spore Sacs a new effect: every 4th volley a sac). body.lua Body.maws counts them. A spitter's volley (cardfx.lua CardFx.weapon): 1 one glob, 2 side by side (14 px apart, the old double shot), 3 the 3-way fan (10 degrees, the old fan shot), 4 the pair and a fanned pair; the shot types take the shape as they did Twin Maws'. The Eel throws a harpoon a Maw in a fan (harpoon.lua; Spore Sacs no longer does). The Moray throws a Jaw a Maw for its one charge, fanned 0.22 rad (game.lua state.jawsExtra; each strikes on its own, the next throw once all are home). The Anglerfish's own glow reaches 20% further a Maw past the first (Game.MAW_GLOW). Spore Sacs (cardfx.lua CardFx.sac): every 4th volley or harpoon throw (3rd at III) adds a slow sac (0.6x speed, a glob's damage) that bursts on its first hit, a boss too, into 4 hunting spores (6 at II and III). Measured (the lab at wave 12, each level's stat pick greedy, the same tier-I Maw cards with the rule against one source): the Spitfin x1.8 one fish / x1.7 a school with 2 Maws, x2.4 / x2.4 with 3; the Medusa x1.3 / x1.3, x1.5 / x1.6; the Deepshell x1.1 / x1.0, x1.1 / x1.1; the Eel x1.0 / x1.2, x1.0 / x1.4; the Anglerfish x1.0 / x1.1, x1.0 / x1.2. The Moray was x2.1 / x6.0 and x3.0 / x8.8: its Jaws' kills regrew charges, so twice the kills snowballed (with kill regrowth off, x2.0 / x2.0). The owner's pick: its kills a charge scale with the Jaws it throws (game.lua state.jawMaws); measured again, x1.9 / x2.3 and x2.7 / x3.3. Tests: test_maws (new), test_cardfx_spine; 1035 pass.
- [x] **The run summary laid out top down** (2026-12-04, the owner: "Victory screen often gets crowded with items"). The panel was a fixed 548 px: past 10 items a second row's damage shares ran into the line of the other damage and the milestone note. main.lua ui.summaryLayout places the parts in order (the stats, as many rows of items as they need, 13 a row at most, then the other damage, then the note) and the panel grows to hold them, up to the room between the HUD and the footer (630 px), where three rows close up. ui.summaryRect takes its height from it, so the buttons and their clicks follow. Rendered with 8, 14, 20, 24 and 30 items.
- [x] **Pause in a pick and the shop; one MUSIC option** (2026-12-04, the owner: "Allow the player to pause in the stat selection and shop. Also, change the 'battle music' option to just music and have it select the track that plays even in the start screen"). game.lua Game:keypressed pauses from "draft" (every pick) and "shop" too, resuming into the same one. Keys (main.lua): P or Esc, and a pad's Start; Esc first does its own job there (back to the Den from a pick it opened, a carried card put back), which the keyboard never reached before (its Esc branch returned first). The option reads MUSIC and sound.lua plays the chosen song on every screen, the title included (it kept Shallows).
- [ ] **The Harpoon Eel's snap** (its "bite" to the player since the owner, 2026-12-04: "Rename 'snap' to 'bite'": every card, stat, Workshop and milestone text, its first-pick word; the code keeps "snap"; 2026-12-04, the owner: "Lets do a rework of harpoon eel. Instead of a harpoon that shoots out on a dash, have a cone extended out for a "bite" on each dash, keeping its identity as a dasher"; their picks: the snap replaces the harpoon and the round burst; it executes fish under 25% health; a Maw past the first snaps once more, 0.12 s apart; its harpoon cards rewritten for the snap). The snap is the Eel's dash-end burst reshaped (game.lua dashBurstInner): a cone 70 degrees wide, burstRadius x 1.9 long (152 px), hitting for 5x damage (the burst's 2 and the harpoon's 3); a gorging dash makes it a half-circle 2.2x as long, 3x as hard. Checklist:
  - [x] the snap: cone, damage, execute, its direction (the dash's aim), the Maws' extra snaps (Traits.queueSnaps, with the Jaw's echoes; test_clear). It snaps the moment the dash reaches its first fish, else at the dash's end (the owner's pick: at the end, a fish the dash ran through was left behind the cone; the lab's bare Eel had lost 34% on one fish)
  - [x] the harpoon off the Eel (creatures.lua: no harpoon, its blurb, firstPick "snap"; harpoon.lua and the harpoon stats left in place, unused)
  - [x] its cards (cardfx2.lua X.snapHit, X.snapDone, the dash's trails and wake in X.spineTick): Barbed Spines, Spore Sacs, Ghostwater, Rebound, Reel Line, Venom Streamers, Acid Lance, Bursting Globs, Static Wake, Flash Bulbs, Budding Globs, Ink Lines, Bloodhound Spit, Heavy Pearls, Nacre Throat; "burst" to "snap" in Barbed Fins, Thrashing Jaw (its II's longer echo now real: the echo's reach passed on), Cold Light, Bone Crusher, Jaw Volley, Gastric Jaw; Wider Burst is Longer Snap; the Whaler's perk is Explosive Snap (its kills burst; the id kept); its graft's lure on the snap; its Workshop's three (Barbed Teeth +20% bite, Long Neck +15% reach, Hunter's Eye +20% width; the ids kept). A fix found on the way: a gorge the snap primed (Nacre Throat) was cleared as the snap returned
  - [x] the screen: the snap drawn (main.lua fx.drawSnaps, interim) and art job 19 queued; the stats column's SNAP row
  - [x] tests (test_harpoon retired for test_snap; 1047 pass), the screen walk, the lab against the old Eel: wave 12, each level's stat pick greedy, damage a second one fish / a school. Bare with its levels: the old Eel 6.2 / 65, the end-only snap 4.1 / 58, the snap on contact 12.3 / 113. With its ladder build: 96 / 1495, 86 / 1627, 88 / 1946
  - [x] Its gorge resized (the owner's playtest, 2026-12-04: "Something weird is up with the maw extensions for the tiger bite. One is waaay bigger than the other, it almost takes up the whole screen"; their pick): measured, the gorging bite was a 334 px half-circle, Thrashing Jaw II's echo 30% longer (434 px), Bone Crusher's and Gastric Jaw's circles the bite's length round the creature (268 and 334 px, sized for the old 176 px burst). Now the gorge is 1.6x a bite (243 px), Thrashing Jaw II's echo 30% wider, and the gorge's cards take an area of their own (Traits.onJawStrike's area: the old burst's 176 px, mid-cone where the bite lands): 141 and 176 px. test_snap pins it.
  - [x] The harpoon's code cleared out (the owner's pick, 2026-12-04): harpoon.lua deleted, its stats (harpoonDamage, harpoonPierce, harpoonSeek), its throw and drawing, every harpoon branch (the shot pass, the swallow pass, the Spine's guards, the hazards, the Collection's notes). Reel Line's glob reel, which still ran through it, moved to traits.lua (Traits.reelGlob, Traits.REEL). Tests: the harpoon's two in test_maws dropped (test_snap holds the bites and Spore Sacs), test_boss's homing test on a spitter's glob, test_cardfx's Nacre Throat for the Tiger (its globs never swallow), test_cardfx_spine's Reel Line on the glob reel; 1048 pass.
  - Next step: the owner's playtest; then art job 19 (the snap's sprite, an Opus art agent drawing it).
- [ ] **The Harpoon Eel becomes Tiger, a tiger shark** (2026-12-04, the owner: "Lets rework the art and creature model for the harpoon eel to a tiger shark called 'Tiger'"; their pick: glowing tiger stripes). Done: its name in every player-facing text (creatures.lua, milestones.lua, main.lua's notes, the README); creatures.lua art "tiger_shark" falling back to lancer; a fish's swim rig (main.lua fx.RIGS tiger_shark, 7 joints; the eel's was 9, anguilliform); its id stays harpoon_eel (profiles, its Workshop and milestones key on it); 9f03aa5. The art (art/QUEUE.md job 20): three sheets hand-drawn in Pixelorama by an Opus art agent to lancer's contract (frame 19x34, pivot, hitbox, idle, bank, dash with the jaws open, wake, their glows, the seven family idles, sockets on every posed frame): tiger_shark d709cf6, tiger_shark_adult e1bc3e6, tiger_shark_leviathan edc9f74. Rendered in the game: the title, swimming on its rig, the lunge and snap, the adult at wave 5, the leviathan at wave 9, the shop's window. Its weak spots (the agent's): the open jaws read a little like a grin from above, the forms' family idles are the pup's with small additions, the glow share (0.18 to 0.27) is under the jellies'. Next step: the owner sees it in play (job 20 ticks then).
- [x] **Fusions at III + III, with fanfare and signs** (2026-12-04, the owner: "For the part transformations, it shouldn't be when the creature molts, the player should be able to fuse the parts by getting both to tier 3. And there should be an animation with a lot of fanfare when this happens. There should also be some kind of indication of which parts creation fusions together."; their picks: a full-screen moment, the same part as before, all four signs). fuse.lua Fuse.check fuses a pair (two cards in one part whose families make a duo) once both are at III; game.lua applyUpgrades runs it after any card change (a shop upgrade, a tier-III card, the Deep Dark's tier up) and emits "fusion"; the molt no longer fuses. The fanfare (main.lua ui.drawFusion, queued one at a time): the screen dims, the two cards fly in and circle tighter and faster as a light charges between them, crash in a white flash, a shake and a burst of their families' colours (art-pixel squares), then FUSION and the duo's name over the pair, fanned, with both names and its rule; any key or click goes on (to the crash, then out); reduced motion and flashes soften it. Built from the cards' own art and the game's sounds (a sting of its own would be audio work). The signs: an offer that would pair with a grown card in its part has amber dashes crawling round it, and in focus a dashed line to that card; its pane and inspect name both and the duo ("FUSES WITH YOUR VENOM GLANDS: CAUSTIC ROT, ONCE BOTH ARE AT III"); a pair's part shows its duo and both tiers in turn ("CAUSTIC ROT" / "III + II"), brighter as it nears; a grown card's inspect says paired (and its tiers) or fused; every card's inspect lists the duos its families make; the Collection's Families tab charts the seven duos after the families. Tests: test_fuse (rewritten: III + III, not at the molt, the signs); 1048 pass.
- [x] **A fusion is one combined card** (2026-12-04, the owner: "When a fusion happens, turn them into one combined card with an alternating color scheme of both families"; their pick: it acts as one card). main.lua SH.fusedFace: the two cards' own frames in diagonal bands (fx.BAND_SHADER masks the second frame to every other band, crawling; still with reduced motion), both families' gems, III, both icons side by side, the duo's name; SH.drawCard draws it for any grown card in a standing fusion (the body, the fan, the card in hand, the fanfare's reveal; the fanfare's run-up draws the two apart). In the shop it acts as one card: SELL sells both (their two values) and ends the fusion; it never goes to the tray (no tray target; a toast says why) and a purchase never replaces it (body.lua Body.replaces); its pane and inspect show the fusion (inspect.lua Inspect.fusion). Rendered in the fanfare and the shop. Tests: test_fuse; 1050 pass.
- [x] **Crash reports** (2026-12-05, overnight: a 1.0 release basic; LOVE's blue screen kept nothing). crash.lua: an error saves `crash-<date>-<time>.txt` to the save folder (the build, the date, the system, the screen, wave, creature, difficulty, seed and boss, the error and its traceback without LOVE's frames) and shows it in the game's colours: C copies, O opens the folder, Esc quits (a pad: A, Y, B). version.lua: the build's commit and date, stamped by git archive (.gitattributes export-subst; "dev" from the repo). tests/test_crash.lua; checked by crashing a scratch copy on purpose (its own save identity).
- [ ] **Control remapping** (2026-12-04, noted overnight: a 1.0 release basic). Done overnight, the keyboard's dash and Jaw: DASH KEY and JAW KEY in the settings (Enter, then the new key; Esc keeps it; keys the game uses elsewhere are refused, controls.lua Controls.RESERVED), saved in settings.lua (keyDash, keyJaw; "shift" either Shift), the prompts and the tips reading them (Controls.applyKeys); tests/test_keys.lua. The pad (2026-12-05): PAD LAYOUT in the settings, STANDARD or SWAPPED (the dash and the Jaw trade A/RB/RT with B/LB/LT in play; the menus keep A to choose and B to go back, controls.lua PROMPTS.back; settings.lua padSwap; Controls.applyPad, Controls.padActions). Left: the inspect key (I, read on five screens; kept fixed with the menus' other letter keys, which the mouse also reaches). Other layouts (2026-12-05): W, A, S and D are read by their place on the keyboard (love.keypressed's scancode, controls.lua Controls.positional), so ZQSD moves on AZERTY; a W, A, S or D printed elsewhere does nothing; the move prompt shows the keys as the keyboard prints them (Controls.applyLayout). A RUMBLE row in the settings turns the pad's rumble off (settings.lua rumble; main.lua rumble). The mouse in the settings and the Workshop (2026-12-05): both panels were keys and pad only, though a click opens each; now the row under the pointer takes the focus and a click acts as Enter (a setting's "<" or a right-click steps it back; the Workshop's "<" and ">" turn its page; a click while a key is being bound keeps the old key): ui.settingsHit, ui.workshopHit, checked in the render harness. Fixed with them: YOUR BODY, opened from the pause menu, let a click through to the pause menu hidden under it (a click where RESUME sits set the run going behind the full-screen view; MAIN MENU and QUIT the same), and its hover moved the hidden menu's focus with a tick; now nothing under it takes the mouse (ui.mouseTarget), and a right-click closes it, as it now closes the Collection (which had no way out by mouse). Still fixed: moving (the arrows and WASD by place), pause (P or Esc), mute (M), inspect (I) and the menus' letter keys (R, B, U, X), and the pad's menu buttons; every prompt reads controls.lua PROMPTS. Left for the owner: whether 1.0 wants a full remap of every key and button (a CONTROLS page off the settings: the panel holds 16 rows now).
- [x] **First-time tips** (2026-12-04, overnight on the owner's standing approval; the gap to a 1.0 release named "a first-run path"): tips.lua, a short note the first time each part of the game appears (eating and the spit, the dash, a level's stat pick, the shop, the water, tiers, a family's rank, a fusion pair, a boss, a graft, a molt, a keystone), beside it and never pausing or taking input (the design library: teach through the real task, routine information inline, no repeated tours). Once a profile (save.lua tips.<id>); TIPS in the settings (on by default); the player's own buttons in the text. In play a card under the HUD at the top right (8 s, at the HUD's scale); in the shop the band between the offers and the waters; on a draft under its buttons (until the screen changes, 30 s at most). tests/test_tips.lua. Left for the owner: whether the first run should also hold systems back (fusions, keystones, routes) until later runs.
- [ ] **Content depth: themed waves, wave shapes, routes, new fish, mini-bosses and biomes** (2026-12-04, the owner: "Give suggestions for content depth. I'm thinking more enemies, but also more wave patterns and themed waves that feel distinct and unique"; their picks: all four, in this order). Why: every wave is one template (a grid at the top, two flank columns, schools diving), and waves 9-12 share nearly one layout, differing in count (104-120) and timers. Checklist:
  - [ ] Phase 1, themed waves and new shapes, mostly from the fish there are. First batch done (2026-12-04; the owner's picks: two waves a depth themed, 2, 3, 6, 7, 10, 11 and in endless the second and third of every four, the first wave and those before a boss as they were): waves.lua THEMES (The Ring, Jelly Bloom, Predator Pack, Minefield, Spawning Run, Lantern Gauntlet; each keeps its wave's pacing, its own budget share, roster and shape, its fish by depth), Waves.pool, Waves.drawThemes (the run's, its own stream: game.lua Game:start), Waves.themed; swarm.lua's shapes: "ring" (two rings round the creature, following it slowly, wide as they form and closing over 30 s, kept on screen; its fish dive less and shoot at it), "ball" (a spinning ball of rings mid-water), the pincer (both walls open and fly in at once); a theme's banner (main.lua fx.drawThemeBanner). Game.THEMES_ON (off in tests/helpers.lua: the tests of a wave's own fish); tests/test_themes.lua. Second batch, part one (2026-12-04, overnight on the owner's standing approval): From Below (waves.lua THEMES.rise, every depth: each flight rises from under the seabed in a column at its middle, flight.lua ENTRY.rise, warned Swarm.RISE_WARN 1.3 s at the bottom edge with a column of chevrons; its fish dive less) and the Conga (THEMES.conga, every depth: chains winding a figure-eight, each link on its leader's trail, swarm.lua Swarm.CONGA and Swarm.congaStep; a head shoots at the creature; kill a link and the fish behind leads the rest, so cutting makes more heads; a Bonehelm leads from the Twilight on; reinforcements come as new chains). Kill the Leader is dropped as a theme: the Lantern Gauntlet's shoals already scatter when their leader dies. The Convoy done too (2026-12-04): THEMES.convoy (the Twilight and the Abyss), attackers.lua Attackers.CONVOY: two or three carriers (a Brooder grown 1.8x, 6x its health, 10x its meat) cross the water from 3 s and every 11 s, ringed by an escort of six or eight that shoots at the creature; one eaten pays its hold (a free upgrade kept for the shop, game.lua killAlien), one that reaches the far side is gone; carriers and escorts hold no place (the wave does not wait), and an escort whose carrier is gone hunts the creature; a bar over each carrier. The Vent Field done too (2026-12-04): THEMES.vents (the Twilight and the Abyss), attackers.lua Attackers.VENT: three or four vents across the seabed erupt in turn, one every 2.6 or 2.1 s: 1.2 s of rumble (the column marked in coral dashes, bubbles rising: the tell), then 1.1 s of scalding water up the whole water, 46 px wide; caught costs a layer (a dash through is untouched), and fish caught lose 35% of their health a second (champions and carriers a fifth of that), so a dive can be led through it; in the clear a column finishes harmless and none start (Attackers.settle); interim look on the art-pixel grid (main.lua fx.drawVents). Left: Whale Fall (needs its carcass drawn).
  - [x] Phase 2, the themed route (2026-12-04; the owner's pick: each route a theme and a water): Waves.drawThemes draws each themed wave's other route's theme too (run.themeAlts); Waves.routes offers them with the waters, Calm's first (the shop: shop.routes; the water screen: state.tideRoutes); Game:chooseTide takes the route's theme (Waves.takeRoute: a later themed wave of the depth that had it takes the one left). On screen: each shop water card names its route's theme on its title row, its label "NEXT WAVE: CHOOSE THE ROUTE"; the water screen names each route and what it does above its card. Rendered both; test_themes; 1058 pass.
  - [ ] Phase 3, new fish built around the dash (the Coiler eel, Chain jellies, the Shieldback, the Cleaner wrasse; then the Mantis shrimp, the Latcher, the Mirror scale, the Electric ray), each with its warning in the warning language, tests, the lab, and hand-drawn art to the jellies' bar (art agents). Done (2026-12-04, overnight on the owner's standing approval): the Shieldback (game.lua `shieldback`, Game.SHIELD: a shell turned to the creature at 1.1 rad/s; globs from within 62 degrees of its face glance off, spent, so it screens the fish behind; bites and everything not a glob go through; the auto-aim takes a shell turned to you last; letter K: waves 9 and 12's front rows and the new Shield Wall theme, Twilight and Abyss) and the Cleaner Wrasse (`wrasse`, attackers.lua Attackers.MEND: leaves its slot for the most wounded fish within 340 px no other wrasse tends, mends 30% of its health a second beside it, then the next, then home; letter C: waves 8, 9 and 12 in the Spineburrs' places, and the Shield Wall in the Abyss). Both stand in as older art, tinted (Game.ART_STANDIN; the shell and the mending drawn as interim arcs and motes); art jobs 21 and 22. And the Coiler (`coiler`, attackers.lua Attackers.COIL, its own timer `coil`: rears in its slot 0.7 s, swims to the creature and rings it, round at 3.2 rad/s, the ring closing to nothing over 2.6 s, its middle chasing the creature at 1.2x its swim speed so swimming never gets out; out of the ring (a dash, once it has tightened below about 100 px) breaks it, dazed 1.4 s; left alone its head meets the creature, a ram; letter E: waves 8, 9 and 12 and the Abyss's Predator Pack; art job 23). And the Chain Jellies (`chainjelly`, Attackers.CHAIN, timer `chain`: a pair, a Chain Jelly in its slot and its nearest neighbour in its row, drifts down at 80 px/s spreading to 240 px apart; the current between them dim 0.9 s (its warning), then live 1.2 s and dim 0.9 s by turns, 14 px wide; one end eaten, no current; off the bottom each swims home from above; letter N in pairs: waves 8, 9 and 12; drawn live as the hand-drawn bolt over a cyan glow, dim as violet dots; art job 24). Waves.build had not copied the coil timer (found by the soak: no coils in waves 8, 9 and 12); it copies coil and chain now, tested. The suite caught the Chain Jellies' timer first named chainTimer, the kill chain's own (the reset cleared it: a crash); it is chainJellyTimer. tests/helpers.lua H.calm stops the coils, the chains and the wrasses' look (one clock, mendTimer, no draw on the swarm's rng). tests/test_fish.lua (16); the suite 1082; a soak (every new fish's wave, 90 s, three creatures) clean; the screen walk clean. And the Latcher (`latcher`, a remora: dives as a Comb Jelly does; touching the creature it clings instead of ramming (game.lua's ram check), each slowing it 22% (to 40% at most, state.latchSlow), a coral arc filling round it; left on 3 s it bites a layer and is gone; a dash flings every one off, bitten, dazed 0.6 s; letter R: waves 5, 8, 9 and 12; a first-time tip; art job 26). And the Electric Ray (`eray`, attackers.lua Attackers.RAY, timer `ray`: charges 1 s in its slot, crackling, then a line of current runs down the whole width of the water at 230 px/s, 16 px thick, one line at a time; touching it costs a layer, so a dash through it is the answer; in the clear a line runs on out harmless (Attackers.settle); letter Z, the ends of waves 9 and 12's back rows; drawn as the bolt chain edge to edge over a cyan glow; a first-time tip; art job 27). The Mantis shrimp and the Mirror scale dropped (overnight, on the owner's standing approval): a charged line strike is the Torchfin's and the Loosejaw's, and a reflecting shell the Shieldback's. The benchmark (tools/bench, wave 12, 1080p, two rounds alternated, the art agent running alongside: noisy): the Spitfin bare 3.39 and 3.52 ms a frame this morning (f685770), 4.14 and 3.91 tonight (p99 6.6 and 7.4 against 12.4 and 10.7); the lab build no clear change (7.29, 7.23 against 7.85, 6.64). The profile's new cost was fx.tellRing (4.3%): the Coiler's warning drew two rows of dashes and a body square every 2 art px; it draws one row now, and the body from its art (inconclusive against the noise: 3.83 and 3.30). Still far inside a 60 fps frame here; a weaker PC wants a look. A second sweep after the shell fix: no crash, no Shieldback softlock; one stuck run, a mortal Tiger at wave 4 with a lone Bonehelm in the left wall's column (x 82) that the bot never swims to (the Tiger has no spit): the bot's limit, not the game's (a player bites it). The fish book done (2026-12-04): the Collection's fifth tab, FISH (fishbook.lua): all 25 fish in the order a run meets them and the three champions, each with what it does and the answer, in its own art (a stand-in tinted); a fish shows once a run has met it (swarm.lua newEnemy marks run.seen.fish_<type>, a champion champ_<id>; save.lua keeps them as the cards' seen), the rest as dim silhouettes, MET n OF 28; tests/test_fishbook.lua (every fish in the book). Still worth a fix for players too: stragglers (swarm.lua Swarm.STRAGGLE): once the budget is spent and three or fewer fish have held their places 12 s, they leave them and come for the creature, crawling at 110 px/s (a champion keeps its own moves; tests/test_swarm.lua). The bot's crash sweep (2026-12-04, 72 runs, every creature at Threat 0, 4 and 9, god and mortal) found no crash but two softlocks, both Shieldbacks a spit build could never get through (wave 7's Shield Wall, 2,815 s; wave 12, 2,020 s): every glob that glances off now chips the shell, 8 chips crack it open 3 s, and the chips mend once it is left alone 1.5 s (Game.SHIELD CRACK, OPEN, MEND; tested).
  - [x] **The new fish grow with the depth and the difficulty** (2026-12-05, the owner's playtest: "The new enemy attack patterns don't appear to be buffed in the same way that previous levels were, and don't seem to get any of the speed bonuses from higher difficulties"; then "Make sure new attack patterns also adopt the quantity and speed of replenishment that the previous waves exhibited"). Found: the six new fish had no adult or elder trick (game.lua's rule: "tougher, with one new trick each"; they only got the health), their attacks ran on fixed clocks the difficulty never touched (Sharper Spit reached pellets only, Swift Predators their swimming only), each ran one at a time at every depth, and a themed wave set its own clocks (mines, pulses, coils, chains, rays, vents, carriers) fixed per depth, so they never quickened wave by wave nor in endless. The owner's pick, the trick set (attackers.lua, game.lua Game.SHIELD; an elder keeps its adult's): the Latcher adult clings tighter (30% a Latcher, was 22%), elder bites at 2 s (was 3); the Coiler adult closes in 0.8x the time, elder rears where it is and rings once more after a break; the Chain adult's current live 1.5 s a turn (was 1.2), elder three jellies 1.6x as wide, two currents (an end eaten takes its own); the Shieldback adult 12 chips to crack (was 8), elder turns a glancing glob back at the creature (a pellet, at most every 0.3 s; the summary: "a Shieldback's shell, turning your spit back"); the Electric Ray adult's line 1.25x as fast, elder a second line 0.7 s behind; the Wrasse none yet (its mending is the first suspect for the long waves). The pace: a Ray's line at the difficulty's shot speed (Sharper Spit), a Coiler's spin and close at the swarm's (spec.speed: the wave's +3% a wave and Swift Predators). The numbers: Rays' volleys, Chains and Coilers out run up to half the wave's diving schools at once (Attackers.liveCap: 1 at wave 8, 2 from 9, more in endless; were 1); a Ray charges only once every line has passed the creature (each line wants a dash, and a third in a row locks it). Themed waves' clocks come 5% sooner a wave past their depth's first themed wave (waves.lua Waves.themePace), the plain waves' pace past wave 12. The fish book names each form's trick. tests/test_fish_forms.lua (12); test_fish's juvenile tests pinned to form 1. Rendered in the harness (an elder Chain of three, an elder Ray). Left for the owner's playtest: all the numbers; the Wrasse's trick after the wave-length tuning; no adult or elder art for these six yet (the older fish's forms differ in their art).
  - [ ] Phase 4, a mini-boss (a champion with its own mechanic) and a biome per depth (kelp, vents, a brine pool: its own fish and themed waves), and a non-combat beat between depths. Champions done (2026-12-04, overnight on the owner's standing approval): champions.lua, one a depth in its third wave (3, 7, 11; endless every fourth from 15), arriving when the budget is spent and the wave's fish are down to a quarter of its places (6 at least), warped in over the water with a banner, a bar under the HUD and a first-time tip; the wave holds till it is eaten. Each is one of the swarm's own fish grown huge (drawn scaled: a.drawK), armoured (every hit x0.4, a dash bite x2.5 of that, no execute), worth 10x; touching one costs a layer and it lives (game.lua's ram). The Bellwether (a Bellshell, 86 hp at wave 3, warding as Bellshells do): tolls a slow ring of 18 pellets every 3.4 s, every other one with a gap toward the creature. The Lantern Tyrant (a Lanternfish, 335 hp at wave 7): flares a five-bolt fan, then lunges along a lane marked 0.9 s (aimed till its last 0.25 s), by turns. The Great Coiler (a Coiler, 1,114 hp at wave 11): a Coiler's ring 290 px wide closing over 3.4 s; dashed out of, it reels open (x1.25 damage). Its fall is killAlien's (the wave can end the same tick). Champions.ON (off in tests/helpers.lua). tests/test_champions.lua (7); a soak of every champion in every theme its wave can draw, three creatures, clean. Art job 25. Their health wants the owner's playtest. The descent done too (2026-12-04): descent.lua, after the first and second bosses, between the spoils and the molt's shop (state.descentDue with moltPickDue; Game:chooseDescent), three of five drawn from the draft's rng: A Whale Fall (every layer mended, 25 meat a depth left), A Nursery (a free upgrade kept for the shop), A Wreck (60 meat a depth left, two more elites the next wave: state.descentElites, spent by Swarm.makeElites), A Bone Shrine (three rerolls and a banish for a layer; only with a layer to spare), A Pearl Bed (60 Pearls); its screen in the water screen's style (main.lua ui.drawDescent, keys, pad, mouse, the footer), a first-time tip; the screen walk and the bot take its first. Descent.ON (off in tests/helpers.lua). tests/test_descent.lua (5). Left in Phase 4: a biome per depth.
  - [ ] **Biomes, a proposal for the owner** (2026-12-05, overnight; not built: a biome changes every wave of its depth, and none of the night's fish, champions or descent has been played yet, with the waves already 2-3x longer). Today each depth has its own water (background.lua: the Shallows, Twilight, the Abyss) but not its own play: depth 1 draws its themed waves from 5 themes, depths 2 and 3 from 11 and 10 that are almost the same (waves.lua THEMES sectors). Three steps, each the one before plus more:
    - **A. Each depth its own themes** (no art, an evening): the Shallows (kelp): the Ring, Jelly Bloom, Minefield, From Below, the Conga; Twilight (bioluminescence): Lantern Gauntlet, Predator Pack, Shield Wall, the Convoy, the Conga; the Abyss (vents and brine): Vent Field, Spawning Run, Predator Pack, Shield Wall, From Below. A banner naming the biome as the depth opens.
    - **B. A standing feature each** (art: kelp stands, a chimney, a brine pool's surface): the Kelp Forest's stands hide the creature from aimed shots (snipers and divers fire at where it was last seen) and slow the fish swimming through; the Twilight's vent chimney erupts slowly in every wave, scalding fish and creature alike (the Vent Field's column, one chimney, every 8 s); the Abyss's brine pool lies across part of the seabed: the creature swims slowly in it, and a fish diving into it dies (as real brine pools kill), so a diver can be led into it. Two of the three speed waves up rather than lengthening them.
    - **C. A biome fish each**, after a playtest of B.
    Recommended: A now, B after the playtest of the night's fish.
    - Done (2026-12-05, the owner: "go ahead and start on the biomes and Whale Fall event"): **A**. waves.lua Waves.BIOMES names each depth (THE KELP SHALLOWS, THE LANTERN TWILIGHT, THE VENT ABYSS) and THEMES' sectors split the themes between them as above, the Whale Fall in the Abyss's; a depth's first wave (1, 5, 9) shows its biome's banner (swarm.lua, the "biome" event). Endless (past wave 12, all depth 3) draws from every theme with a deep form (Waves.poolFor), 11, not the Abyss's 6. tests/test_themes.lua: each depth's pool, no theme in more than two, endless's mix; the banner on 1, 5 and 9 only.
    - Done (2026-12-05): **the Whale Fall**, a themed wave of the Abyss (waves.lua THEMES.whalefall; attackers.lua Attackers.WHALE, updateWhale; main.lua fx.drawCarcass; art job 29). A carcass rests on the seabed's middle; every 1.6 s (paced as the themes are) a Drone, Diver or Lanternfish in its place swims down to feed on its top for 4 s, up to 6 at once, worth twice its meat from then, and swims home. A dash low over the carcass bites into it: 5 meat torn away, its `bitten` animation, at most 6 bites a wave, 0.8 s apart. A tip names it the first time. The carcass rests on the control bar's top (34 x the world's scale above the world's bottom), since the bar covers the world's bottom: found in the render, where at depth 3 only its ribs showed. The same was true of the Vent Field's mouths and From Below's warning rings: main.lua fx.floorY (the world's bottom less the bar, at the HUD's scale) now places them, rendered at waves 10 and 11 above the bar. tests/test_themes.lua: fish feed on it, worth more, at most 6, then go home; a dash low over it tears meat, 6 bites at most. Rendered at wave 10: the carcass whole on the floor, a bite giving 5 meat. Not yet played by the owner.
    - Done (2026-12-05, the owner's playtest: "The new attack patterns still haven't been buffed. Conga comes in slow and easy to kill with few enemies"): **themed waves as big as plain ones** (waves.lua Waves.PARITY). Measured against a plain wave at waves 2, 6 and 10, the themes held 25-90% of its fish at once (Predator Pack 27 places against 106; the Ring 24 against 48; the Conga 20 against 48, 10 of them in the water at 3 s against 32) and spent 61-91% of its budget. Now a themed wave holds at least 90% of a plain wave's places (short of them, the plain wave's own rows join behind the theme's, then its walls if it has none; a jellies-only theme's rows are jellies) and spends at least its budget; each theme's own shape and trick are unchanged. Measured after: 90-106% of the places, the whole budget, as many in the water at 3 s or more. The Conga also has a formation of shooters above its eight, a chain more, its chains 1 s apart (was 2.4), its heads faster (200 px/s, was 165, before the waves' speed-up) and its eight lowered below the formation. Predator Pack's and Minefield's blurbs no longer promise fewer or thin schools. tests/test_themes.lua: the Conga as many as a plain wave and in as soon; the Ring's own fish still a ring among the rows it is given.
    - Done (2026-12-05, the owner: "Do 5 next"): **the Sardine Run**, a themed wave of the Shallows (waves.lua THEMES.sardines; attackers.lua Attackers.SARDINE, updateSardines). A bait ball of fry (32 at depth 1, 40, 48) streams in from a wall 1.5 s into the wave and wheels mid-water above the creature's zone, drifting across the water; each fry a meat, outside the formation (the wave never waits for it; what is left swims off with it). Touched, a fry rams as any fish does, so the ball is eaten by dashing through it: one dash eats a mouthful. A tip names it the first time. Rendered at wave 2. tests/test_themes.lua: the ball forms above the creature and drifts; the wave does not wait for it; a dash through it eats 4 or more and costs nothing.
    - Done (2026-12-05): **Cold Seep**, a themed wave of the Abyss (waves.lua THEMES.seeps; attackers.lua Attackers.SEEP, updateSeeps; main.lua fx.drawSeeps). Three columns of bubbles from the seabed to the top. A dash that reaches one turns straight up it, 1.6x as far, untouchable 0.25 s longer: once a dash (game.lua startDash clears p.seepRode), a lift into the formation that bites what it passes. A fish out of its place in a column swims at half speed (the swarm's slowT); the formation is not slowed. Drawn in code: a faint mint column, dotted edges crawling up, rising bubbles of an art pixel or two, a mound at its foot. A tip names it. tests/test_themes.lua: a dash into a column rides it up, further, every dash its own ride; a fish out of its place slowed, the formation not. Rendered at wave 10 (the columns read, faintly, at depth 3's zoom).
    - Done (2026-12-05): **Ghost Net**, a themed wave of the Twilight (waves.lua THEMES.ghostnet; attackers.lua Attackers.NET, updateNet; main.lua fx.drawNet). 2 s in, a net a third of the water wide sinks from above the top, swaying, to rest on the seabed as seen. Each fish whose middle it sweeps over is caught, up to 14: stuck in it, carried with it, never firing (only the formation fires), still holding its place, so the wave waits for it: easy meat. Inside it the creature swims at 40% (game.lua movePlayer, state.netSlow). A dash through it tears a 66 px hole (once a dash): no slow there, and the fish caught there go free, so tearing it is a choice. In the clear it sinks and sways on, harmless (Attackers.settle; tests/test_clear.lua). Drawn in code: a square mesh of pale art-pixel cords broken at its holes, a head rope with amber floats. A tip names it. tests/test_themes.lua: it sinks and catches 3 to 14 that ride in it, still in their places; it slows the creature, a dash tears a hole that frees the fish there and is not slowed in. Rendered at wave 6 (14 caught from the formation's side; the tear).
    - Next: the brainstorm's others after the owner plays these four; art jobs for the seep's bubbles and the net if the code-drawn ones fall short.
  - Next step: Phase 1's second batch (above), then Phase 3's first four fish.
- [ ] **The attack warnings scaled to the attacks** (2026-12-04, the owner: "some of the indications for targeting are coming from attacks that aren't that hard to dodge, while the sweeping lazer has little indication and is reasonably hard to dodge. Lets re-evaluate the indicator to the scale of the attack and try to make things more visually coherent"; their picks: the full scale, the Torchfin's 0.3 s lock kept with its sweep shown, code first then art). Rendered at wave 11, the warnings were interim vector shapes, as loud for easy attacks (the Bombardier's filled ring, the Hookfang's dark lane, the Bellshell's white ward discs) as for the hardest (the Torchfin's 2 px aim line before a 70-90 degree full-screen sweep). Built (main.lua, the warning language): a warning marks where the attack will hit, as loud as it is hard to avoid; low an outline (the Bombardier's ring, filled only as its fuse burns; the Pulse Jelly's, a Spineburr's), medium an outline filled in its last half second (the Hookfang's lane, now without its dark fill; the Riftworm's column with a crack in the seabed; a flank sweep's lane, once a row; the Shadowfin's spot), high a filled footprint, a bright edge and its direction (the Torchfin: the whole wedge it will sweep, the edge it starts from amber once locked, dashes crawling the way it sweeps, the rest of the sweep shown faintly as it fires). Ember where it hits, amber once locked, a flash in the last half second (the 2026-11-30 rule; now the Loosejaw's line too), dashes crawling the way the attack moves (still with reduced motion), all on the art-pixel grid. The Bellshell's ward: a faint dotted ring. Left (art, in Pixelorama, after the keystones' current batch): the Torchfin's beam (a tiled segment, its glow, a muzzle flare, a tip), the Bombardier's sac and burst, the Riftworm's seabed crack, the Shadowfin's shadow, a direction chevron; then wiring them in. The art drawn (2405179, ceaed7f, 12e887a, 29875fd, bd1e887) and wired (2026-12-04, art/QUEUE.md job 18): the beam in pixels, the sac and its burst, the crack, the shadow growing by progress, chevrons marking each attack's way (the lanes' edge dashes still). Rendered at wave 11 with the Torchfins on. Left: the owner seeing them in play.
- [x] **The lab on 10.5, followed up** (2026-12-04; the trios stopped after 13 h at about 500 combinations a shard, the owner's pick; the other steps' results in a scratch copy). Measured with each level's stat upgrade picked greedily (the owner: "Make sure you're measuring with stat upgrades per level in addition to items"; the lab's L.BUFF_ORDER is generic, never a creature's own picks, and its "swifter" is retired). Wave 12, the lab's late builds (10 cards at III) and 7 levels, damage a second against one fish / a school: Spitfin 272 / 984, Harpoon Eel 96 / 1,420, Moray 159 / 5,662, Medusa 121 / 707, Deepshell 713 / 5,048, Anglerfish 189 / 546. Cards over the bare creature with its levels: the Deepshell x40 / x45 (its cards stack with its shells; its build holds Death Bloom), the Moray x10.6 / x29 (its Jaw swallows schools bare), the Medusa x6.4 / x16 (her gains are generic damage cards; Sharper beats her own upgrades), the Anglerfish x23 / x6.7 (its glow's burn is fixed while fish toughen). The owner's calls: leave the spread; the Medusa as she is; Shock Coil as it is (on her it stings once a ring, every 0.65 s, against her spit's 0.39 s, so one fish takes x0.79 and a school x4.75; a prototype stinging twice a ring hit gave x1.11 and x7.0, not taken).
- [x] **The reworked Ink in real waves** (2026-12-04; the lab's fish never fire, so its cards step saw only Sepia Spit III, +6 to 56% on schools). A probe: the Spitfin with Sharper at each level, a dash at the nearest fish every 1.2 s, 120 s, 3 seeds. Six Ink cards at III (Ink rank 6) against none and against six damage cards: wave 8, the hits that would land 229 none, 101 Ink, 17 damage (cleared in 107, 96 and 26 s); wave 11, 408, 213, 115 (only the damage build cleared, in 51 s); Ink took 516 to 712 enemy shots. Ink halves the hits; a damage build still clears 4x sooner and takes fewer. The owner: Ink stays a defensive family.
- [x] **Death Bloom III's chain kept** (2026-12-04, the owner's pick: "Leave it"). The lab on 10.5 found it the strongest card on every creature (a school 6-22x the bare creature's damage; tiers I and II about 2x). Measured in a real wave (the Spitfin standing still, 120 s, 3 seeds): III's 4 poison stacks kill fish whose last hit was your shot, so they burst again (26-38% of bursts set off by another): wave 10, 316 kills at III against 25 at II. A prototype making a burst's poison kills plain (they set off nothing, as the burst's own kills do since 2026-12-01) cut the chains to none, III still ahead of II (wave 10: 66 kills against 25); not taken.
- [x] **An upgrade's preview** (2026-12-04, the owner: "a player needs to be able to see what an upgrade is going to do for a card before committing to the upgrade"): a card's inspect lists every tier to come (at I it showed only III, so the shop's upgrade to II was blind); in the shop a grown card below III shows its own text, UPGRADED TO II (its price), then the next tier's text whole, the panel going tall over the tray when it does not fit (as a family's ladder does; not while a card is carried). The draft's upgrade row already showed the next tier.
- [x] **The small fixes** (2026-12-03, the owner's picks): a pair ready to fuse says FUSES AT THE MOLT (it read as an order; 11f9886); Acid's light on the creature chartreuse, its family colour being the creatures' mint (fx.GLOW_COLOR, 11f9886); the weak stat upgrades (327ba30, measured: Swifter Jaw ~0 at +12% and +25%, retired; Keener Light folded into Hungrier, +10% meat and +30% reach; Thicker Nacre +20% size, +6.6% a stack on a school; Wide Gullet +20%).

## Next step

Updated 2026-11-29 (reconciled with the repo). Commit IDs from before the history rewrite (2026-11-29) no longer exist; the tags are current.
- **The road to 1.0 (the owner, 2026-12-05).** Their decisions: release on **Steam**, and Epic as well ("as many avenues as possible"); 1.0 has **mid-run saves**; **no F1 cheats** in release builds; **full key remapping**; the credits name **Ulysses Bloom** (a nom de plume) and the studio **Ulysses Bloom Studios**, its logo a pixel-art James Joyce, stylized but recognizable, a flower for an eyepatch (art job 32). The order of work:
  - [x] 1. Pacing and balance measurement tools (the playtests' numbers: each wave's length, what hurt, where the time went). Done (2026-12-05): pacelog.lua keeps a record a wave (and a boss fight) as it plays: its time; the tail after its last fish set out (the hunt for the last ones); the wait while the water stood thin with fish still to come (spawn-bound); kills, kills a second and the longest stretch without one; layers lost and what cost them; hits met untouchable; dashes; damage dealt; the Wrasses' mending; globs glanced off shells; damage the Bellshells' wards took away; seconds slowed by Latchers; a champion's fight from its arrival. Every run that ends (a death, a win, or one left from the menu or by closing the game) adds its waves to the save folder's playtest/waves-v1.csv and the run to runs-v1.csv (each wave once: an endless dive appends only its new ones), and lastrun.txt gets the wave-by-wave table. PaceReport.cmd (tools/playtest, headless) sums every logged run, and any folder named (a friend's), into research/playtest-report.md: per wave its median time, tail and its share, wait, kills a second, the longest no-kill stretch, layers lost, mending against damage dealt, blocks, latching; themed waves against plain; bosses and champions; what cost layers; how runs ended. With the F1 cheats on, a PACE line shows the wave's numbers live. tests/test_pacelog.lua (6). Next: the owner's playtests fill it; tune from the report (the Wrasse's mending first).
  - [ ] 2. The expected features, all: save and quit mid-run; credits (Ulysses Bloom) and a studio splash; erase progress; the settings in tabs (Video, Audio, Controls, Accessibility); full key remapping (a CONTROLS page); a colourblind option (the families told apart by more than colour); a slower game speed (accessibility); a run history and stats screen; the F1 cheats out of release builds.
    - Done (2026-12-05): the settings in tabs (GAME, VIDEO, AUDIO, CONTROLS, ACCESSIBILITY; Tab, Q/E, PageUp/PageDown, a pad's LB/RB or a click change the tab; each row one entry of main.lua ui.SETTING, a tab a list of them; the design library: group by purpose, familiar labels, the current tab always in sight); GAME SPEED (ACCESSIBILITY: 100% to 50% in tens, the whole game's clock; settings.lua gameSpeed; logged with each run in the pace log); ERASE PROGRESS (GAME: from the title only, asked twice within 3 s; save.lua Save.erase keeps the old profile aside as profile-erased-<stamp>.txt, never read again, so a mistake can be put back by hand); CREDITS (GAME: a panel, "A GAME BY ULYSSES BLOOM", Ulysses Bloom Studios, the tools and sources with their licences; it shows the studio logo once art job 32 lands); the F1 cheats only outside a store release (build.lua release, false in the repo and playtest builds; tests/test_build.lua keeps a release flag from being committed).
    - Done (2026-12-05): full key remapping. KEYBOARD: every play action (MOVE UP, DOWN, LEFT, RIGHT, DASH, JAW, PAUSE, YOUR BODY, MUTE; Enter, then the key; Esc keeps it; a key another action has swaps the two; RESET KEYS). The game reads canonical keys (controls.lua Controls.translate: w a s d, p, i, m; the dash's and Jaw's keys as pressed), so every menu follows a moved key; a canonical letter no action holds now does nothing; moving keys default to WASD by place ("@w": ZQSD on AZERTY); the arrows, Enter, Esc and the menus' letters never move (Controls.FIXED), so no binding locks a player out. CONTROLLER: what A, B, X, Y, LB, RB, LT and RT each do in play (the dash, the Jaw, YOUR BODY, nothing; RESET BUTTONS); the menus keep their own buttons; it replaces PAD LAYOUT (an older file's SWAPPED carries over as its map). The prompts follow every binding. settings.lua keyUp ... keyMute, padMap; tests in test_keys (4 new) and test_settings; driven through real presses in the harness (bind, swap, refuse, play obeys, reset).
    - Done (2026-12-05): the studio's splash at boot (main.lua ui.drawSplash: ULYSSES BLOOM STUDIOS over the game's dark, the logo blooming above it once art job 32 lands; 2.4 s, any key, click or button skips it to its fade and does nothing else; the walk, the benchmark and the harness clear it after loading).
    - Done (2026-12-05): FAMILY COLOURS (ACCESSIBILITY: STANDARD or COLOURBLIND). The standard family colours, measured with the dataviz validator on the game's navy, fail colour-blind separation: Spore's lime and Light's amber are one colour to a deuteranope (OKLab Delta E 0.6), and Acid and Spore are near even to full colour vision (7.2, under the floor of 15). The colour-blind palette (families.lua Families.COLOURBLIND: mauve, teal, yellow, orange, blue, red, ivory) was searched in OKLCH and scored by the validator: every pair at least 14.2 apart under deutan and protan, 7.6 under tritan (the families' names stand beside them on every badge and card), 19.4 to full colour vision, all at least 3:1. Swapping ui.TAG_COLOR's entries recolours badges, outlines, glows and texts; the art's own gems keep theirs. The studio logo (art job 32) shows on the splash and in the credits.
    - Done (2026-12-05): RECORDS, the Collection's sixth tab (main.lua ui.drawRecords): the profile's lifetime totals (runs, wins, bosses, fish, Pearls, best wave, best chain, best time, deepest endless wave, the depth open) and each creature's runs, wins and best wave; the recent runs, newest first, from the pace log's runs file (the creature, how it ended, the day, the depth, the time). The Collection's tab labels squeeze to fit their tab.
    - Done (2026-12-05): mid-run saves (runsave.lua). A checkpoint at the start of every wave and every boss fight (game.lua Game.onCheckpoint, just before the fish or the boss arrive) writes run.sav: the game's whole state, as a token stream parsed, never loaded as Lua; shared tables and cycles kept, the random generators restored; RunSave.snapshot refuses a function or a foreign metatable, so a field that would not come back whole is found at once. Measured through a whole run: 10-45 KB, written in at most 3 ms and read in 4. MAIN MENU, QUIT GAME, closing the window or a crash keep the run; CONTINUE on the title restores it and starts that wave or fight again (Game.resumeCheckpoint). A run that ends, a new run, or an erase deletes it; PLAY over a saved run asks first (START OVER?); before the first save (wave 1) MAIN MENU still asks (ABANDON RUN?). tests/test_runsave.lua (5): a game resumed from a checkpoint plays on exactly as the game it was taken from (a wave 25 s, a boss fight 15 s: score, kills, meat, fish, positions, the swarm's random place), plus the refusals, the shapes, and damaged or foreign files. Driven in the harness: a checkpoint at wave 2, MAIN MENU, CONTINUE (the same meat as at the wave's start), START OVER.
    - Fixed (2026-12-05): saves were refused for state keyed by a table, so about one checkpoint in six was never written: found by the frame benchmark ("The run was not saved: a table key at state.cardfx2.lures.1.bit", a Spitfin with Lure Gut). Swept with the bot (6 creatures x 3 seeds, every checkpoint saved, read and saved again): with the old runsave.lua 39 of 246 failed (state.player.bitten 33, a pool's cor 6, besides the lures); RunSave now keeps a table as a key, the same table as wherever else it is held, and all 246 round-trip at the same size (the largest 55 KB). tests/test_runsave.lua: a fish kept as a key comes back as the fish itself.
    - Left in step 2: nothing; on to step 4 (content).
  - [x] 3. Audio (dispatched to a sound agent, 2026-12-05): the new fish's and hazards' own sounds; the songs' drums from cleared sounds (research/music-sample-licences.md); the owner's listening pass after. Done: sixteen synthesised effects (16597f3; wired to their events, with a new shellreflect event for an elder Shieldback's turned-back glob), a sound-tool fix that had left the mine's tell silent (5414d98), and all five songs' drums synthesised in Strudel at the same tempos and loop lengths, so the boss layers stay in step (5a143c6; tests/test_assets.lua fails if a song uses a sample bank again). Left: the owner's listening pass (the effects and the drums were designed by measurement, not by ear; tell_mine may still be quiet), and the boss layers' seven LMMS samples (permitted by LMMS's FAQ; replace them if no unclear provenance at all is wanted).
  - [ ] 4. Content: biomes (the proposal under Phase 4), the Whale Fall event (its carcass drawn, art job 29), and a brainstorm of other events that suit the deep.
  - [ ] 5. Release package: exe icon proposals now; full store builds (Steam, Epic: achievements, cloud saves, their SDKs) only when the owner calls the release.
    - Done (2026-12-05): the exe icon. Four proposals put to the owner (a reaper skeleton with a scythe tail, recommended; job 30's Spitfin maw, already drawn; the anglerfish's lure; a neon R); the owner picked **the neon R**: art queue job 34 (16, 32 and 48 px hand-drawn, a 64 px master for the .ico's 256). The .ico is assembled and embedded only by the release build.
  - Meanwhile the art agents work the queue (job 5's borrowed pictures, the studio logo, job 33's forms of the new fish, job 4).
- **Overnight, continued (2026-12-05; the same standing approval; all local, nothing pushed):** the keyboard's dash and Jaw keys rebindable; the run summary names the night's dangers (a vent's eruption, a Ray's current, a Latcher's bite, a Coiler's coil, a champion's bulk); first-time tips for the Coiler, Chain Jellies, the Wrasse, the Shieldback, vents and carriers; a crash report and screen (crash.lua, version.lua); a pause when the pad in use disconnects; the window's icon wired for art job 30; the pad's layout (dash and Jaw swapped); closing the window or QUIT GAME mid-run keeps the run's discoveries (love.quit, as MAIN MENU already did); the build at the left of the title's footer (hidden when a big HUD leaves no room); three footers named Xbox buttons for every pad (A, B, Y), now each pad's own, and the Collection's told a pad ARROWS and TAB (now D-PAD and LB/RB or L1/R1); a flash check: the Chain Jellies' and the Electric Ray's glow pulsed at 6 Hz whatever the settings (now still with reduced flashes or motion: fx.flickerK), and the eel's lure flash, a tell, pulses at about 1.3 Hz with them instead of 5 Hz (the champions' light already used fx.strobeK); at a big HUD (125% up) the in-play tip covered a champion's or boss's bar and the WAVE readout: it now sits below the bar (ui.tipPlace), and waits out a theme's or champion's banner (ui.updateTips); and whenever the wave readout or a status (NO CHITIN, GORGE PRIMED) drops to the row under the HUD's right end (a big HUD, a boss's name, a long meat count), the tip sits below that row instead of over it (drawHUD sets ui.hudSubRight). Art agents drew ten more card pictures (Apex Predator, Bloodlust, Pearl Cannon, Turtle Shell, Pestilence, Skewer, Stilling Light, Endless Hunger, Thornback, and Etcher's Eye, the first of the Eyes on the new plate-style sheet card_hd_26), so every new keystone has its own art, and the window's icon (job 30: the Spitfin's maw on deep water; ticked once the owner has seen it on the taskbar). The Convoy's carrier drawn (job 28: a gravid fish whose round hold is packed with lit roe) and wired: it draws from its own sheet at its size, turned to its heading, its box the art's 60x57 (attackers.lua CONVOY.W, H; the Brooder grown 1.8x stays only as the fallback without the art: a.ownArt, fx.formArt). Job 7's card effects drawn and wired (cardfx_bits: Acid Bubbles' spheres and their burst, Roe Drop's sacs, the Ink Veil's ring laid from its pieces; main.lua drawBit, each with its old shapes as the fallback; left for the owner: the Shadow Twin's and Husk Pod's look, the Pounding Heart's cue), and job 6's enemy pellet repainted magenta (no code). The descent's five pictures drawn and wired (job 31: each card grows 92 px for its scene under the title, ui.descentH; the whale fall, the nursery, the wreck, the bone shrine, the pearl bed). The whale carcass drawn (job 29, `whale_fall`: idle and bitten), waiting on the Whale Fall theme, not built (a new system: after the owner's playtest). Left in the effects jobs, each for the owner: the Shadow Twin's and Husk Pod's look, the Pounding Heart's cue, the bolt's optional ember trail. The Eyes drawn (job 5: card_hd_26 full, nine more plates: Flash Eye, Eye of the Storm, Hive Eye, Puppeteer's Eye, Far Sight, Calm Eye, Chain Focus, Killer's Eye, Pearl Eye). A long-session check (a scratch copy of the bot, invulnerable, the Spitfin, seed 1, into endless to wave 40): the game's live memory after a full collection stays between 2.3 and 6 MB from wave 1 to 40 (no leak; the run's pick and stat logs grow by one a pick), and an update costs 0.2-0.9 ms a tick with no upward trend (the bot's own decisions included); the late waves only take long in game time (260-700 s each past wave 20 for its random picks; information only, not for tuning). Then card_hd_27 (job 5, full): Bastion, Toxic Carcass, Bile Sac, Digestive Acid, Acid Reflux, Flash Gut, Lure Gut, Brood Feast, Fruiting Body and Snuffing Gut. Next in the art queue: the 33 cards that still borrow a picture (the rest of the Belly from Ink Reserve on a new card_hd_28, the Hide and the Heart), then job 4's 21. Biomes: a proposal above (Phase 4), not built. For the owner, the release decisions left: an in-game credits screen (it needs your name and a place in the main menu; the README has the credits); the build's exe icon (Package.cmd fuses love.exe, whose icon stays LOVE's; it needs a resource editor, a new tool); whether F1's playtest cheats stay in release builds (anyone can turn on god mode; version.lua could keep them to "dev" runs, but the playtest builds use them); an erase-progress option in the settings (not built: destructive, its confirmation is yours to design); and biomes (the proposal above); and **the music's samples** (checked overnight, research/music-sample-licences.md, local): the five songs' drums are Strudel's RolandTR909 bank, from a sample library with no licence (no right to redistribute granted), and the boss layers use seven LMMS factory samples (LMMS's FAQ allows selling songs made with them; their origins are unknown). Recommended: re-render the songs' drums from cleared sounds (Strudel synth drums or CC0 one-shots; the tempos and loops stay, so the boss layers and light maps line up) before any paid release; fine as they are for free playtest builds.
- **Overnight, 2026-12-04 (the owner: "continuously work to get this game as close to industry standard 1.0 release as possible. Any decision you feel you must make I automatically approve ahead of time"; all local, nothing pushed):** themed waves (The Ring, Jelly Bloom, Predator Pack, Minefield, Spawning Run, Lantern Gauntlet, From Below, the Conga, Shield Wall, the Convoy, the Vent Field) and themed routes; first-time tips (TIPS in the settings); six new fish (the Shieldback, the Cleaner Wrasse, the Coiler, the Chain Jellies, the Latcher, the Electric Ray) and the champions, one a depth, all in their own art and wired; the descent between depths; stragglers that come for you; the fish book in the Collection; the Tiger's bite drawn from its sprites. Art agents drew card pictures (Galvanic, Spore Queen, Puppet Master, Blackwater, Smoke Body), all six new fish, the three champions and the Shieldback's cracked shell, and are back on the card pictures (job 5). Checked: the suite (1,107), the screen walk after each step, soaks of every new wave, the bot's crash sweep three times (no crash; the softlocks it found are fixed), the benchmark (wave 12 bare about 0.4 ms a frame slower on average). A draft of build 11's notes: research/release-notes-v0.11-draft.md (local). **Flag, for the owner's playtest: the waves are much longer.** bot pace (invulnerable, random picks, one seed a creature; information only, not used to tune, per the bot-for-bugs rule), seconds a fish wave, this morning (f685770) against tonight (ed4f1bb): wave 3 32 to 61, 5 39 to 66, 7 35 to 84, 8 43 to 94, 9 53 to 129, 11 46 to 136, 12 42 to 126 (the Deepshell's wave 12: 497 s). Suspects, by design reading: the Cleaner Wrasse's mend (30% of a fish's health a second, Attackers.MEND.RATE: it all but cancels focused damage; 10% would slow rather than negate), the champions' health (Champions.DEFS hp: 86, 335 and 1,114 at their waves), the Shieldbacks' screen (Game.SHIELD.CRACK 8). For the owner: a playtest of all of it (the champions' health, the Convoy's carriers, the Latchers' bite, the Ray's line, the vents), control remapping's scope, the Wrasse's mint motes (the player's colour), and whether to cut a playtest build.
- **Shipped:** playtest build 10.4 (`v0.10.4-playtest`, e15c2ae, 2026-12-03, the owner's go-ahead: the Moray after its review, the Glass Medusa's opening and globs, faster poison and Quicker Venom, chance-on-hit cards, the variants as stat buffs, the lab's boss fixes, the shot-type fix, the grafts on the creatures, the card overlays' tier III, the reworked bosses fully drawn (still behind F12); built in a worktree pinned to the tested commit (tests 1005, the screen walk clean), the branch pushed only to it; notes in research/release-notes-v0.10.4.md, local). Playtest build 10.3 (`v0.10.3-playtest`, ca2c12f, 2026-12-02, the owner's go-ahead: the shared dash refill, the boss fixes, the family glow, every graft drawn; both boss reworks inside behind F12; built in a worktree pinned to the tested commit and the branch pushed only to it; notes in research/release-notes-v0.10.3.md, local). Playtest build 10.2 (`v0.10.2-playtest`, 20545b4, 2026-12-02, the owner's go-ahead: the shop's drag-and-sell crash, with everything since 10.1: the Jaw's boss refill, the glow on bosses, dashes from the Fins, Drawing Glow gone, discovery, the expansion by family, aspects, seven graft pictures; the gulper rework inside, its switch off; notes in research/release-notes-v0.10.2.md, local). Playtest build 10.1 (`v0.10.1-playtest`, d44be35, 2026-12-02, the owner's go-ahead: build 10 crashed when a graft was taken; with the lab's two fixes, the bell's floor, the molt's moment and the first graft pictures; notes in research/release-notes-v0.10.1.md, local). Playtest build 10 (`v0.10-playtest`, 8045be7, 2026-12-02, the owner's go-ahead: "Go ahead and push what we currently have as the latest playtest build"): the Den, families with gems, attunement and fusions, the water, keystones by family, grafts, the Crest cards, family frames, the new bosses and the rebuilt card set; notes in research/release-notes-v0.10.md (local). Before it, playtest builds 5 to 9 (`v0.5-playtest` to `v0.9-playtest`; build 8 is f20aaf4; build 9 is f2fcbf0, 2026-11-30: the shop, the body screen, stat-upgrade levels, body parts and families, inspecting, auto-aim, the new attackers and support fish). The owner on build 9: "This is a fun game. Probably overtuned the difficulty, but the fun is there."
- **Since build 8 (committed, not yet pushed):** full-detail card art for all 118 items (216x84 at 1:1), fish that grow sturdier every wave (5fb038b), and the design review's PLAN notes and bot batch. Pushing or a build 9 waits for the user's go-ahead.
- **Design review (2026-11-30;** the user: "Take a holistic look at this entire project... and suggest a system-wide overhaul for all items"): written up locally in `research/design-review.md` (the whole game: problems ranked, a staged plan) and `research/item-overhaul.md` (all 118 items mapped to a new structure), from a four-seat review panel (`research/review-*.md`) and a fresh bot batch (`bot/reports/ov-*`). The user answered every recommendation on 2026-11-30 (recorded in `research/design-review.md` section 12); the build order is in "Design review decisions" below.
  - Measured overnight, in throwaway copies (the game is unchanged; `research/design-review.md` section 11), 1,200 bot runs each on the `ov` seeds. 40% of deaths are diving Divers ramming the creature (two thirds at wave 5); very few boss deaths come at a phase change (7%). Softening wave 5 or thinning the Bloom's spiral only moved deaths later (wins 82 to 85, and to 78). A dash bite that grows with each molt helped only the Eel and Moray. A free pick after each of the first two bosses took wins from 82 to 130; with the softened wave 5 as well, 135, and the fewest deaths at waves 5 and 6 (13% and 17%). The review proposes the two together as the first change; the second boss (half the runs that reach it die there) is the next wall.
  - Bugs found on the way, not yet fixed: Dying Breath is offered to every creature but does nothing without a Jaw (4 of 6); taking a shot type (Acid Jet, Shock Coil, Roe Mortar, Tongue Lash) silently switches off the spit cards already held; Heart of the Eaten never spends its charges on the Anglerfish, so its lures keep double damage for the rest of the run.
- **Next, in order** (the user, 2026-11-29: "implement the content in 4"):
  1. **Done: content** (9c8cfd4 and the endless commit): the new species, elite traits, the Riftworm and the giant shadow, endless mode; art for all five new entities (the Riftworm and the shadow drawn from reference photos).
  2. **Playtest feedback** on the boss rework and the card shaders (round 2's open items below).
  3. **Creature balance and the item pool:** at Threat 0 the bot wins 27 of 60 with the Harpoon Eel but 2 of 60 with the Deepshell (`bot/reports/boss12-*`). Run `lovec bot balance` and `bot report` on the 118 items, tune what dominates, then the weak creatures.
  4. **Smaller tracks:** a listening pass (the music's `DEPTH_MIX`; the boss charge and slam reuse "pounce" and "bomb"); the release downloads with pre-rewrite comments (rebuilt copies wait for the user's go-ahead); the local-only branches (`main`, `phase-0` to `phase-3-run-loop`, `art-set`) carry the old history and must not be pushed as they are; `shallows.wav` (10.75 MB) and the uncompressed `.pxo` writer.

### Design review decisions (2026-11-30): checklist

The user went through every recommendation of the design review and the item overhaul. The full answers are in `research/design-review.md` section 12 (local). Standing rules from it:
- **Bosses are built around managing and timing the dash.** Every new boss move, variant or window says how the dash answers it.
- **Items in a build are "grown"**, never "held": "win with 3 Acid items grown", "EVOLVES: grow it with X".
- **Power, not softening:** the fish stay as sturdy as they are; the creature gains power at the molt. Chains stay, but one-shotting mid- and late-game fish should need a strong build.

**Stage 1 (now):**
- [x] Cause of death: every hit records its source (`hurtPlayer(state, cause)`; fish shots carry the fish's type, boss shots the boss and its move, a split shell's pieces their parent's); a death keeps it as `run.cause`. The summary finishes DEVOURED with it: "By a Comb Jelly's ram, at wave 5.", "By the Bloom Matriarch's spiral, at wave 4." (`Game.causeText`). Fish have player-facing names after their reference animals (Crown Jelly, Comb Jelly, Bonehelm, Loosejaw, Siphon Colony, and the rest by their species names). The bot CSV has a `cause` column (`Game.causeCode`). Checked: tests (tests/test_cause.lua), 12 bot runs on the overnight seeds identical to before with causes filled, and the summary rendered in the game.
- [x] Dying Breath offered only to creatures with a Jaw (`needs = "jaw"`: the Moray and the Eel; a pool test holds it).
- [x] Shot types (Acid Jet, Shock Coil, Roe Mortar, Tongue Lash) keep the spit cards working: **the cards shape the shot type** (the user's choice; shots.lua `SHAPE`, Estimates). Twin Maws adds one per extra maw: a beam beside the first, a ring just after, a sac, a lash back the other way. Spore Sacs spread it: a wider beam (+30% a tier), rings that reach further (+15%), sacs that burst into spore globs (2 a tier; globs, so the glob cards ride on them), a longer, wider lash (+15%). The two stay offered with a shot type (`orNeeds = "shottype"`), and the cards say so ("SHAPED BY TWIN MAWS", "SHAPES YOUR ACID JET"). Tests in tests/test_shots.lua; rendered on the pick screen and in play.
- [x] Pools stack freely: the shared limit for Blood in the Water, Corrosive Maw and Scalding Wake is gone (Bone Crusher had none). Measured (wave 11, the Moray with all four at III, 60 s): mean update 0.028 to 0.052 ms a tick, at most 21 to 105 pools; 311 pools on a school of 126 fish, 0.144 ms mean, 0.45 ms worst (a tick has 8.3 ms).
- [x] Each pool its own look, drawn in code like the glob effects (main.lua `fx.drawBlood`): Blood in the Water a dark-red cloud billowing in lobes with motes sinking through it; Corrosive Maw a green pool with bubbles that swell and pop; Scalding Wake a small glowing-hot pool, its rim shimmering, steam rising; Bone Crusher jagged ivory cracks running out under a pale spreading ring. Shapes come from a hash of the pool's place (no rng); reduced motion holds them still. Rendered in the game. (If hand-drawn sprites are wanted instead, the art agent can draw them.)
- [x] Skip mends a chitin layer (the old REGROW CHITIN button is gone); at full chitin it pays 3 Pearls (`Game.SKIP_PEARLS`, an Estimate; a wave pays 2), added to the run's payout. A boss pick's skip pays nothing, as before. The button says what it pays (+1 CHITIN LAYER / +3 PEARLS).
- [x] Banish, 2 a run (`Game:draftBanish`): the BANISH button (B on the keyboard) takes the card last in focus out of the run's pool and draws a new card in its place; the line under the buttons names it. Rendered on the pick screen.
- [x] The special molt pick after the first and second bosses (after the boss's spoils, before the tide; not in endless): THE MOLT banner swelling in with a low bell, a chime, a shake, a flash and a shockwave; four cards (`Game.MOLT_CARDS`); better odds (`Pool.MOLT_RARITY`: commons x0.4, rares x1.5, epics x2.5, Estimates); one card that shares a tag with the build (`opts.build`). It spends no level and its skip pays nothing. Tests: tests/test_molt.lua. Rendered in the game.
- [x] Offer log: `bot balance` also writes `<label>-offers.csv`, every pick's cards and what was done (taken, `upgrade:<id>`, or `skip`). The report skips these files.
- [x] A bot picker that follows a build: `bot balance <label> <creature> <runs> <threat> <firstSeed> build` takes the offer sharing the most tags with what it has grown (+3 for an evolution partner), and upgrades only when nothing fits.
- [x] A damage-by-item screen for players on the summary: every hit credits its source (game.lua `credit`, e1a3391), and the summary shows each grown item's share of the run's damage under its icon ("-" for none, "<1%"), with the rest on one line ("SPIT 25% / CORROSIVE MAW 14% / POISON 6% / BITE 2%"). Rendered with one and two rows of items.
- [x] Tides pay their own rewards (tides.lua `mend`, `spoils`, `banishes`, `tierUp`), shown on each card: Calm Waters mends a chitin layer as the wave begins (3 Pearls at full chitin); the Blood Tide adds a pick of rare and epic items after its wave ("THE BLOOD TIDE'S SPOILS"); Riptide a banish (in place of its reroll); the Deep Dark makes the next item taken arrive a tier higher ("THE DEEP DARK'S GIFT"). Each keeps its meat bonus. Tests in tests/test_tides.lua; the tide screen renders with the longer texts.
- [ ] Bot-test harder risky tides (2x fish health, 2 more elites, Riptide's stronger current), then decide.
- [x] Rewrite the on-screen hold/held text as grown: the variant line ("+10% damage while grown"), the Collection's evolution and set notes ("EVOLVES: grow it with X", "GROW 3 ITEMS WITH THE ACID TAG.", "grown with"), and the README. "Pearls held" and "chitin layers you hold" are not items and stay.
- [x] Unlock order by difficulty: Moray (beat the Bloom Matriarch), Anglerfish (beat the Shellwarden), Glass Medusa (clear wave 9), Deepshell (win a run). A creature a save has already played stays open.

**The swarm presses harder** (the user, 2026-11-30, mid-playtest: "You should constantly be getting swarmed with enemies. AOE items still completely one shot and clear early waves."):
- [x] Checked first: nothing in the attack patterns had changed since build 8 (the only fish change was the per-wave health growth, 5fb038b); dives per second in waves 1-5 were the same with or without it.
- [x] All four of the user's picks (waves.lua `Waves.PRESSURE`, swarm.lua `Swarm.DIVE_PACE`): the school dives at the fast pace from the start instead of half pace while full; one more fish in every dive; every wave's dive and fire intervals x0.7; wave budgets x1.3. Measured (invulnerable, plain spit, 6 seeds): dives a second in waves 1-5 from 0.86 / 0.97 / 1.45 / 1.68 / 2.31 to 2.51 / 3.47 / 3.61 / 3.65 / 4.87.
- [x] The damage model (research/damage-scaling.md, from verified data on four genre games; the user approved each rule; tests/test_damage_model.lua holds them):
  - R1 direct: the Spitfin's volley hits x2.4 (creatures.lua `volley`), one-shotting fish through the Shallows; procs that key off a glob (arcs, splashes, brood) use its damage without that x.
  - R2 area: every area hit at tier I is at most half a wave-1 fish (1.0), +25%/+50% at II/III; cards that lost damage gained rhythm or reach (Reef Heart every 10/8/6.5 s, Roe Mortar 2/2/3 sacs, Shock Coil and Tongue Lash faster, Leviathan's Call every 10/8/6 s, Rupture Cysts 10% chance). Death Bloom 5 to 1, Living Carapace's burst 6 to 1.5, and the rest in the commit.
  - R3 orbitals: lure bite 1.0, re-bite 0.3 s; Hatchlings and Carrion Lice bite 1.0. **Caution:** lure re-bite 0.3 s was measured once before (2026-11-29) and a diving fish crossing a lure then took one bite: 85 of 150 Anglerfish bot runs died in waves 1-5, against 37 at 0.15 s. Playtest the Anglerfish early waves.
  - R4 poison: venom stacks (8 at most, 4 s, refreshed by each sting); the Glass Medusa's venom bites x4.5 (a stack 1.35 a second), so on one fish it trails the Spitfin's spit at 1 s and passes it by 4 s (measured in the test: about level at 2 s).
  - [x] R5, the damage law: general damage bonuses add into one sum (`stats.damageBonus`: Exposed Nerve, Bitter Bile, the foil variant, the Eel's Heavy Rounds; and as they apply, Momentum, Still Water, Bloodlust, Last Stand, Fat Reserves, Slipstream, Giant's Bane, Close Quarters); each family's payoff (Plated Hide, Heart of the Eaten, Corrosive Bile, Shock Reflex, Wounded Prey, Ambush) and the crit (Predator's Eye) multiply. Heavy Rounds (Bone Spit) and Velocity (Jet Gills) now strengthen only the spitters' globs, as their cards say ("+1.5 damage per glob"), so one common card no longer multiplies every area effect x2.5. Workshop and prestige damage stay multipliers on the base.
  - The Moray's Jaw (it devours whole) and the Eel's dash burst (2) are the creatures' own verbs and are left as they are.
  - [x] The scaling half (the user, playtest: "It still just feels too easy. Scaling from the good items is just too powerful ... especially with the homing shots"; the research showed the genre's upgrades are +15-30% a step against ours +50-150%, and its enemy health grows faster): fish health +12% a wave (was 6%; the spit still one-shots waves 1-2); every damage card about +20% / +35% / +50% by tier (Bone Spit, Exposed Nerve, Bitter Bile, Momentum, Still Water, Bloodlust, Last Stand, Fat Reserves, Slipstream, Plated Hide, Giant's Bane, Close Quarters, Corrosive Bile, Shock Reflex, Wounded Prey, Ambush; Heart of the Eaten x1.5), texts to match; Seeker Barbs homes gently at I (1.0 rad/s), full at III (6).

**The Anglerfish's aura** (the user, 2026-11-30: "Instead of orbitals, the anglerfish should have an AOE aura type attack, similar to the garlic in [a genre game] ... This should scale and get bigger with levels"):
- [x] game.lua `AURA`: every 0.5 s it burns each fish within 70 px for 1.0 (two pulses on an early fish, the area rule) and slows them; +5% reach and +4% burn a level (reach up to x2.5); x1.5 reach while a boss is up, burning its nearest open part. The lure stats now shape it: Bone Spit +50/75/100% burn (was +1.5 a bite), Jet Gills wider, Frenzied Glands faster; the Workshop's Second Esca pulses 15% faster, Bright Bait burns 10% harder, Wide Ring reaches 10% wider (ids kept, so bought levels carry over). Lantern Bulb still gives any creature a lure ring, and the lure cards come with it. Tests: tests/test_anglerfish.lua, test_boss.lua, test_clear.lua. Interim look: a soft glow with a rim that swells on each pulse, until its pixel-art sprite is drawn.

**Auto-aimed spit** (the user, 2026-11-30, after playing the aimed spit: "Change it so that the spit auto-aims for the nearest enemy instead of having to control it, but make the rate of fire start slower. On a controller, it is impossible to fire and dash at the same time"):
- [x] The spit fires on its own at the nearest solid fish in the water or open boss part (`Game.autoAim`; straight up when there is none); the shot types and the Moray's Jaw follow the same aim; Roe Mortar lobs at the thickest school anywhere again. The base spit rate is 0.39 s (`Stats.BASE.fireCooldown`, was 0.26: a third fewer shots; the shot types keep their own cycles). The mouse and right-stick aiming, the reticle, the pad's spit assist and the AIM prompt are gone. Tests: tests/test_aim_spit.lua (rewritten). Watch in the playtest: a creature that never moves cleared wave 1 in about 20 s in the render harness.

**Aimed spit** (superseded by the auto-aim above; the user, 2026-11-30: "Lets change the game so that you have to aim your spit to fire it"):
- [x] The spit fires only while aimed: a controller's right stick aims and spits while pushed (with a gentle assist: up to 10 degrees toward a fish in line, `Game.assistSpit`); on PC the cursor aims and the left button spits (a reticle stands in for the cursor while playing; interim look, until its sprite). Every spitter aims; the maws sit across the aim and the fan spreads round it; the Deepshell's shells, Acid Jet's beam, Spine Burst's cone, Tongue Lash's sweep and Roe Mortar's lob follow it; the Moray's Jaw strikes where you aim. The footer shows MOUSE / RIGHT STICK: AIM AND SPIT. (`input.fire == nil` keeps the old straight-up auto-fire for the tests and tools; the game always sends it.) Tests: tests/test_aim_spit.lua. The bot aims at the nearest fish; its crash sweep is clean.

**Encounters and items, the next build** (the user's playtest notes, 2026-11-30: "too easy once you get a few of the limited number of good items, and getting these items is too consistent"; "you can usually just passively kill enemies"; "enemies coming on screen to create formations and attack you from the top, right, and left"; "drastically increase the variety of enemies as well as their attack patterns". Design: research/encounter-redesign.md, from a study of how a well-regarded action roguelite designs its enemy attacks, read from its installed files):
- [x] Items: the molt pick at normal odds (keeps 4 cards and a build card; `Pool.MOLT_RARITY` removed); the Blood Tide's spoils are a free upgrade of a card grown ("THE BLOOD TIDE'S SPOILS: UPGRADE A CARD FREE"; no cards, no reroll; nothing to upgrade, no spoils); rare and epic weights fall (`Pool.RARITY_WEIGHT` rare 4 to 3, epic 1.5 to 1). Tests in tests/test_molt.lua and tests/test_tides.lua.
- [x] Formations on three sides: the top plus a flank column on each wall at mid-height (waves.lua `flank` layouts: D V P L U only; swarm.lua `Swarm.FLANK`). A wave comes in pulses: the top, then one flank, then the other (`Swarm.PULSE`: after 60% of the last pulse's fish are killed and 6 s have passed, at the latest 18 s on, or when nothing is left alive after 5 s); the flanks' fish wait in the budget, so reinforcements cannot spend them. Every flight is warned 0.8 s ahead by a ripple where it enters (`entrywarn`; interim look until its sprite). The top's entry loops stay above y 250 (they dipped to 385, through the spit); a flank's flight swims in from its wall. Flank fish shoot straight across at their own height and dive across at the creature's height and out the far wall, then swim back in from their own. Tests: tests/test_flanks.lua. Crash sweep clean; rendered in the game.
- [x] New attackers (attackers.lua; waves.lua letters O J T A and the timers lob, pulse, beam, ambush, sweep): the Bombardier lobs a sac at the creature, a ring marking where it lands, bursting 0.35 s after (adults add a ring of 6 slow pellets, elders a second sac where the creature is heading), from wave 2; the Pulse Jelly swells 0.7 s, then fires a slow ring that takes turns, a spoke on the creature then a gap (elders a second ring), from wave 3; flank sweeps (a flank column swims straight across at its height, 2 rows left home as the gap), from wave 4; the Torchfin (the proposal's beam fish, renamed: the old snipers were once called lanternmaws) charges 1 s with its aim line following the creature until 0.3 s before, then sweeps its beam 70 degrees (adults 90, elders sweep back), from wave 5; the Shadowfin swims up out of the water, its shadow following the creature 0.6 s then holding, and strikes there after 1 s (0.8 s for elders), then lies exposed 1 s, from wave 7. Every one telegraphs and flashes in its last half second; dash grace passes through the sac and the beam. Interim looks: tinted stand-in sprites (`Game.ART_STANDIN`) and drawn telegraphs until their pixel art. Tests: tests/test_attackers.lua and tests/test_clear.lua (a sac in flight lands harmlessly in the clear). Crash sweep clean; rendered at wave 7.
- [x] Hunting divers (the user, 2026-11-30: "divers should be more aggressive about diving AT the player to try and get them. Make it feel like the player is being hunted"): a diving Comb Jelly makes a short hook, then swims straight at where the creature is going (0.3 s of its swimming ahead, smoothed, so a dash is a dodge), turning at 4.6 rad/s (other dives 3.2) and 10% faster; a miss brings it back in from wherever it left the water, 2 passes in all for a juvenile, 3 for adults and elders (it was 1, and 2 for adults); a pass gives up after 2.2 s. Its school follows it in. Every other dive now follows the creature's height as well as its x. `Swarm.HUNT`; tests/test_hunt.lua. Crash sweep: no crashes, the same 3 stuck runs as before the change (pre-existing; to look at).
- [x] Wave pacing (the user, 2026-11-30: "we're back to the enemies collecting and attacking too slowly, so the player waits while clearing a wave. Increase the number of enemies and if they get cleared quickly load in enemies faster"): budgets x1.6 (was x1.3) with the flanks' fish on top (wave 1: 39 to 60 fish; wave 10: 294 to 403); entries swim at 400 (was 300); a wave's first flights at 0.7 s, rows 0.45 s apart (were 1.0 and 0.85); the entry warning 0.6 s (was 0.8); refills from 2 s (was 5). Thin water (fewer fish alive than 35% of the open slots, or 6): refills every 0.35 s and fill the whole gap, the next flank opens after 2 s, and a fish still swimming in may break off and dive. Pulses: minimum gap 4 s (was 6), latest 12 s (was 18). Measured with research/pace-measure (local; a simulated build killing the nearest fish in the water every 0.1 s): wave 1 empty water 6.1 s to 1.0 s and "3 or fewer fish" 8.4 s to 2.7 s; wave 3 4.3 s to 0.9 s and 5.7 s to 1.4 s; every wave's empty time now about 0.9 s, the opening. Waves run longer with more fish (killing every 0.3 s: wave 1 13 s to 19 s, wave 10 86 s to 116 s). Tests: tests/test_pace.lua. Crash sweep clean, the same 3 stuck runs (since fixed: the bot held the Anglerfish back at the old lure cast's range, outside its aura, so its god runs never beat the first boss; it now holds inside the aura's reach and they win; no stuck runs left). Riftworms no longer surface in boss fights (they kept the last wave's spec and drew the spit's aim off the Tidemother a fifth of the time). The god-mode sweep still sticks on a few late bosses: without items the Moray and the Deepshell can't finish the Tidemother (a still Moray: 212 s, 417 s, then over 900 s), because the bot never dash-bites bosses with them and the slower spit (0.39 s) cut every creature's boss damage by a third while boss health stayed. The owner (2026-11-30): leave boss health as it is and judge the fights in play.
- [ ] **The UI and item overhaul** (research/ui-shop-overhaul.md; the owner's answers in research/design-review.md): meat as experience and currency; level-ups pick a stat buff; a shop after every wave where meat buys part cards that snap onto a body diagram (sell, a tray of 2, pay to upgrade, reroll); inspecting everything (mouse hover; a pad's inspect button); the card set scrapped and rebuilt, about 12 per part, keeping families and ranks, tiers, variants, stat buffs and grafts; a card frame per body part. Phases: A inspect, B the loop, C the body screen, D the card set (designed part by part with the owner), E art.
- [x] **Difficulty eased** (the owner after playing build 9, 2026-11-30: "Probably overtuned the difficulty"; too hard in the early waves; they chose smaller waves): Waves.PRESSURE BUDGET 1.6 to 1.35, TIMERS 0.7 to 0.8. Not chosen: slower health growth, two chitin to start, cheaper cards. The pressure was set when levels dealt about five cards a wave.
- [x] **Visual polish**, the four the owner chose (research/visual-polish-plan.md), first passes done 2026-11-30:
  - [x] The shop comes alive: one spring for every shop thing (hover, click, place, sell, buttons, tides; a reroll deals in), the purse counting with a pitch ladder, changed stat lines flashing mint or coral. Still to do from the plan: gliding cards, the creature reacting, the purchase beat.
  - [x] Dissolving deaths: a dead fish burns away art pixel by art pixel with a cyan edge (0.42 s). Still to do: spawn-ins and sold cards dissolving.
  - [x] The depth light map: ambient 1 / 0.74 / 0.52 by sector, lights for you, lures, fish, shots, meat and bosses; glows and enemy shots drawn over the dark (about 0.07 ms a frame).
  - [x] MOTION (0-100%) and FLASHES (full / reduced) in the options.
- [ ] **Phase D, the card set** (cards.lua; research/card-set.md, local, reviewed by the owner 2026-11-30: all 11 answers in its last section and research/design-review.md). Each step leaves the game playable; a part goes live when its behaviours are built and tested, and its old cards leave the pool.
  - [x] D0, the data: cards.lua, all 106 cards (12 a part, 10 Crest keystones; 46 common, 32 rare, 18 epic, 10 keystone), generated once from the reviewed draft by research/card-set-to-lua.py (local) with the owner's answers applied: "paralyse" everywhere; inked fish can't aim at you (Sepia Spit III adds half speed); damage in 10% steps; per-stack ramps 10% a stack (Caustic Spit II lasts 6 s, Stonefish Gaze II stacks to 10 and III passes stacks on, Fever Sight II caps at +100%, Nautilus Eye II a layer more and III counts shells). Tests: tests/test_cards.lua (counts, families in every part, 6 usable a creature a part, 20 words a tier, the owner's words and numbers). Not live yet.
  - [x] D1, the foundation: the live switch (cards.lua Cards.setLive; Pool, Body and Families follow it; a live part's old cards retire, b522ee7); marks as their own statuses (marks.lua: poison, corrode 10% a stack up to 5, paralyse, ink = can't aim at you, turn with a bite of 2x your damage, the Medusa's frenzy too; 931ed46); one on-hit hook for every attack (cardfx.lua CardFx.onHit, from globs, shells, the harpoon, shot types, the glow and the Eel's burst; the old Traits.onHit unchanged).
  - [x] D2 Maw, live (2026-11-30): all twelve built and tested (tests/test_cardfx.lua): the five marks (Venom Glands, Caustic Spit, Numbing Spit, Mindrot, Sepia Spit), Rending Teeth (its old bleed, new numbers), Nacre Throat (shells for every creature: the spitters' globs swallow and load shells, the Deepshell's shells hit harder, the Eel's harpoon primes a gorge, the Anglerfish's pulses swallow and widen), and the five Jaw cards (the Moray's Jaw, the Eel's gorge). New ids borrow an old card's icon and picture (cards.lua art). Tests of the old Maw cards run with the Maw switched off (H.withPart) until D11 removes that code. The old shot types (Acid Jet, Shock Coil, Tongue Lash, Roe Mortar, Spine Burst) left with the old Maw; they return as Spine epics in D3.
  - [x] D3 Spine, live (2026-11-30): all twelve built and tested (tests/test_cardfx_spine.lua): Barbed Spines, Arc Nerve (every attack), Spore Sacs (the fan; the Eel's harpoons), Ghostwater (III inks), Rebound (III swallows), Reel Line (globs too), Nettle Burst; the shot types (Acid Jet, Shock Coil, Spine Burst) as epics, their numbers pinned while live (III keeps II's and adds a behaviour); the Anglerfish's glow shapes (a beam, a rolling ring, edge arcs, edge spores, Tidal Glow's shove, nettles on fish that leave), the beam and ring drawn as stand-ins until effects batch 2. New ids borrow pictures (Sporing Glow, Tidal Glow, Nettle Burst). The Eel's first shop still guarantees a harpoon card (a new card whose own Eel text names the harpoon). Tongue Lash and Roe Mortar left with the old Maw (not in the new set). Old-card tests run under H.withOld until D11.
  - [x] D4 Fins, live (2026-11-30): all twelve built and tested (tests/test_cardfx_fins.lua): Barbed Fins, Acid Wake (pools that corrode), Glow Decoy (divers chase it: swarm.lua preyAt), Charged Fins (the rested dash; its cue is a stand-in, the refund sparkle), Spore Puff (III hatches hatchlings), Roe Drop (drawn as an ink mine until it has art), Ink Gland, Slip Skin (once a dash), Razor Fins (reach 40/55), Barracuda Fang, Pearl Gullet (the Deepshell's own numbers), Quill Trail (one fish a quill; III swallows shots). New ids borrow pictures (Serrated Tooth, Scalding Wake, Cuttle Decoy, Flare Gland, Puffer Gland, Detonating Roe, Slipstream). Retired with the old Fins: Serrated Tooth, Scalding Wake, Puffer Gland, Burst Bladder, Cuttle Decoy, Ink Mines, Death Roll.
  - [x] D5 Gills, live (2026-11-30): all twelve built and tested (tests/test_cardfx_gills.lua): Stinging Cells (poison stacks, not a burn), Jellyfish Halo, Remora (III corrodes), Acid Bubbles (new), Lantern Bulb (lures from the card, not the old upgrade), Bait Ball (III darts out), Pilot Fish (its swallow loads a shell; III on a crack), Bone Shards (III splinters), Ink Veil (new: shots slow once), Shadow Twin (new: fireAlien aims some shots at the double), Leech Tendrils (III bleeds), Pack Hunter (III executes the wounded). Returning cards' numbers pinned while live (cardfx.lua pinGills). Stand-in drawings: the bubbles, the veil's ring, the twin as your creature in ink. New ids borrow pictures (Bitter Bile, Ghostwater, Vampire Squid). Retired: Electric Organ. Fixed on the way: Leech Tendrils' and Pack Hunter's damage was credited to other cards, and every bleed to Rending Teeth.
  - [x] D6 Eyes, live (2026-11-30): all twelve built and tested (tests/test_cardfx_eyes.lua). Payoffs multiply (Stonefish Gaze, Giant's Bane, Shock Reflex, Brood Eye, Ambush, Wounded Prey, Nautilus Eye); stances add (Fever Sight, Predator's Eye, Slipstream, Heart of the Eaten, Still Water); per-stack ramps 10% a stack. The requirement gate is on (pool.lua: a live card whose mark the run can't cause is not offered). Slipstream charges on a real slip (shared with Slip Skin). The Anglerfish's pulses spend attack charges. New ids borrow pictures (Venom Bulb, Bloodlust, Hatchlings, Plated Hide). Retired: Corrosive Bile, Close Quarters, Plated Hide, Momentum, Frenzied Glands, Bloodlust.
  - [x] D7 Belly, live (2026-11-30): all twelve built and tested (tests/test_cardfx_belly.lua): Red Tide Vial (2 stacks), Death Bloom (III 4 stacks), Acid Bloat (new), Storm Gut (new), Rupture Cysts (the card's chance; III spores), Carrion Lice (III's spores breed no lice), Ink Gut (new), Ink Bladder (new), Blood Scent (III bleeds), Feeding Frenzy (wounded fish drop more meat; III tempo), Shrapnel Bones (III a splinter a layer), Leech Barb (III a spare layer). New ids borrow pictures (Second Stomach, Electric Organ, Tapeworm, Siphon). Retired with the old Belly: Spore Pod, Detonating Roe, Lamprey Mouth, Maddening Toxin, Barbed Tongue, Blood in the Water, Eel Coil, Siphon, Tapeworm, Cleaner Shrimp, Second Stomach, Vampire Squid.
  - Offers (the owner, 2026-11-30): a family is drawn by its lean times what it can deal (its cards' rarity weights summed), so a family thinned to one epic (Gut: Twin Maws, with the Belly live) no longer deals that epic more often than any rare. Measured per offerable card for a Spitfin's first shop: common 245, rare 77, epic 28 (was 208, 83, 113).
  - [x] D8 Hide, live (2026-11-30): all twelve built and tested (tests/test_cardfx_hide.lua): every family's crack through one hook (CardFx.crackCards) and a queue for later pulses. Toxic, Fevered (Game.poison counts double/triple), Caustic, Static, Brood and Husk Pod (new); Ink Sac (the old Evasive's id); Cuttle Ghost (new: every aimed shot at the double); Last Stand (III regrows a layer); Blood Oath (new: a crack keeps the chain, wounds fish); Spined Hide; Nacre Bulwark (new: a layer regrows, once a wave; III sets the crack cards off again). New ids borrow pictures. Retired: Dying Breath, Molt Husk, Hollow Bones.
  - [x] D9 Heart, live (2026-11-30): all twelve built and tested (tests/test_cardfx_heart.lua). Pulses keep R2: the Vent (3 to 1.0 an eruption) and the Maelstrom (2 a second to 1.0 over its life) cut. Acid Rain, Spore Storm, Pounding Heart (the beat: a dash bite in its second hits triple; stand-in cue ring) and Coral Heart (a coral layer over the rest) are new; Hatchery moved from each wave to a clock. New ids borrow pictures. None retired: all seven old Heart cards return.
  - [x] D10 Crest, live (2026-11-30): the ten keystones built and tested (tests/test_cardfx_crest.lua): Pestilence, Skewer, Stilling Light and Thornback new; Endless Hunger and Skewer new as keystones (the old evolutions' ids); Twin Maws a keystone with no family (2 Maws, 3 at III; II halves Maw upgrades); Thrall, Undertow, Living Jaw and Meat Shield (purse meat, the owner's answer 8) return with III behaviours. The chain's meat bonus capped at x2 for everyone (the owner's answer 9). New keystones borrow pictures. The six new keystones are open from the start (the owner, 2026-11-30); only the original four stay milestone-locked.
  - [ ] D11 cleanup (the owner, 2026-11-30: "Go ahead and cleanup"), in stages, each tested, swept and committed:
    - [x] Stage 1 (d49f80e): the new cards' behaviour is the only behaviour. The pinned numbers baked into their tables, the pin blocks and every Cards.live() old branch gone; 44 old-behaviour tests removed, three live rules ported to new cards.
    - [x] Stage 2a (104d998): no part switches. Cards.LIVE/setLive/onChange, the old part and family lists, BRIDGE, MERGED and FOLDED gone; the pool is cards.lua's order.
    - [x] Stage 2b (91331e3): the 57 retired ids' code paths and the old evolutions gone from traits, game, arsenal, shots, harpoon, familiars, swarm and main.lua; their tests removed, shared rules kept on new cards.
    - [x] Stage 2c: items.lua and upgrades.lua keep only what the cards read (the shared numbers, Items.tier, the variants; the default shot pattern); their DEFS, ORDER, modifiers, evolutions and retired numbers are gone. Pool, Body and Inspect read cards.lua only (no mutation or trophy paths, no evolution partners). main.lua: the fusion fanfare and the evolution notes, toasts and marks gone (its art stays in the assets); the Collection's EVOLUTIONS tab gone; the body overlays read a list of the nine cards that kept an old mutation's art (fx.BODY_CARDS; the seven with an old evolution stop at stage 2 until redrawn). The bot's evolution weighting gone. tests/test_upgrades.lua and tests/test_items.lua removed (all old cards); the font coverage test now reads the cards' text.
    - [ ] Next: the new cards' own pictures (art).
  - [x] The shop's Crest cards (2026-12-02; the owner: "We need to create more 'crest' cards"; their picks: shop cards, the 14 as drafted in research/crest-cards.md, local, banners rare): the Crest held only keystones (one a run from a boss), so its second place never filled. Two a family, bought like any part's: the crest flashes (common; a dash's first bite flashes your crest, marking the fish around you with the family's mark: Wasp, Bile, Lamp, Puffball, Sepia, Red and Pearl Crest) and the banners (rare, offered from the family's rank 2, pool.lua needsRank; each tier strengthens one more of the family's three rank rules, from its rank: crestfx.lua Crest.banner, read by traits.lua, cardfx.lua, marks.lua and game.lua). Pictures borrowed until their plates (art). Tests: tests/test_crest_shop.lua; the card counts count them apart (crestShop).
  - [ ] Card frames by family (2026-12-02, the owner: "change the borders to the color of the card family"; their pick, the ornament ladder): every frame in its family's colours, rarity shown by ornament (plain, corner gems, gems and studs, a crown on keystones) and the rarity word; 4 shapes in 8 colour sets (7 families and Gut; Twin Maws neutral), Acid's and Spore's greens pulled apart, hand-drawn in Pixelorama (art job, after the plate agent's batch); then main.lua drawFrame by family.
  - [x] D11, the rest (2026-12-02; the owner: "Finish card cleanup"): the rank rules were re-fit with the owner's picks on 2026-12-01 (Living Reef's text now says paralyses, the one word); Meat Shield takes purse meat and Twin Maws II halves Maw upgrades (both already built, keystones.lua and cardfx.lua upgradeMul). Acidic (the owner's pick): each stack a hit's 20% chance to corrode a stack, Acid's mark, as Venomous poisons (the glow's at half); it was a flat 15% a stack apart from the mark; the offers count it as a cause of corrode. The Collection starts fresh (the owner's pick): save version 3 clears a profile's card badges and variants found once, keeping Pearls, milestones and creature records (the owner's profile was copied first to profile.before-collection-reset.txt in the save folder). items.lua and upgrades.lua retired: each number moved to its reader (shots.lua the shot types, familiars.lua the companions, traits.lua the kept cards', game.lua the meat drift and Ink Gland, cardfx.lua the spit's base shape), a card's tier and the variants to cards.lua. Also Brighter Glow's pick card shows GLOW BURN (it showed DAMAGE; measured: a stack is +10% on a pulse, not double). Tests: test_statbuffs, test_save, test_threat.
  - [x] The owner, during the cleanup (2026-11-30): every part holds two cards (Body.PLACES; "double the amount of body slots per creature"), Twin Maws one more Maw (two at III); family ranks step at 2, 4 and 6 again; the Deepshell loads a shell from every fish its dash touches, killed or wounded ("a charge for dash-kills"); the shop's tooltips (hover, I, or the pad's Y) and each part's name over its cards; a fix: an offer leaving the shop's row (bought, to the tray, banished) left the others' variants behind (the variants list has holes, which table.remove did not shift past), also in the pick's banish; the zone badges drawn by the art agent (zone_badges_small/large, 1:1, b3d0579) replace the plain pills; the title's lower coral detailed (2305627). Tests: test_body, test_shop, test_variants, test_ranks, test_deepshell, test_cardfx_crest, test_inspect.
- [ ] **Art direction, restated (the owner, 2026-11-30; art/STYLE.md "The standard, restated" and "Effects and area attacks"):** the bioluminescent jellies and comb jellies are the bar for most of the game's art, enemies first: translucent bodies, strobing colours and lights, the shading and layering that make them pop. Bosses get the same feeling, more extreme, their colour patterns strobing and changing with the music (build on fx.light). Every particle and area effect is redone in the pixel style, the poison clouds first ("completely out of step ... cheap").
  - [x] Phase A, inspecting (inspect.lua; main.lua ui.inspectable, ui.drawTooltip, ui.drawInspect): anything registered as it draws gets a tooltip under the mouse (when the mouse is in use) or for a pad's inspect focus. Cards say their part, family, rarity, text at their tier and at III, their variant's job, the rank they would reach and their evolution partner; stat buffs their effect and stacks; family ranks their rules, marking those reached; parts whether they hold a card or when they grow. On the pick: cards, the Skip (its stat buff) and the items grown; a pad's Y / Triangle toggles the tooltip on the focused thing (reroll moved to X / Square). In play: I, or Y / Triangle, opens YOUR BODY (also the pause menu's entry, was YOUR ITEMS), pausing the run: every part with its cards (or empty, or when it grows), the stat buffs with stacks, the family ranks, each inspectable, the focused one always showing its tooltip. Tests: tests/test_inspect.lua; tests/test_controls.lua updated. Rendered.
  - [x] Phase B, the loop (shop.lua; game.lua continuePicks, offersFor "stat" and "shop", Game:shop*; main.lua ui.drawShop and the shop's keys, pad, stick and mouse; tests/test_shop.lua). Meat is experience and currency: every meat eaten fills the purse (state.purse) as it grows you; spending takes no level. A level is a pick of three stat upgrades (statbuffs.lua; reroll yes, banish no; Skip mends a layer). After every wave (after the boss's pick and the molt) the shop opens, before the tide: 4 offers (Third Eye +1, at most 4), each bought for its price, growing on its part; a full part's card goes to the tray (2 spaces) or, the tray full, is sold. A grown card upgrades for its price (I to II) or twice it (II to III); any card sells for half of all paid (a free one, half its price); a tray card grows back, trading places. Reroll 14 meat, +9 each time in a shop; banish as before (2 a run). Prices by rarity, common 45, rare 80, epic 135, keystone 180 (halved after the owner's play, "Prices are too high", 2026-11-30; keystones stay boss-only), x(1 + 0.4 a wave), an offer at II or III x1.75 or x3.25, a variant x1.25: the plan's ratios scaled so wave 1 buys about one common and a reroll (the invulnerable bot ate about 145 meat in wave 1, 450 by wave 4, 850 by wave 8). Every price is an Estimate for the owner's playtest. The molt's pick is now the molt's shop: every offer for the parts it grew, rerolls too, (too few such cards: all of them first, the rest filled). The Deep Dark's gift: every offer a tier up, free, the first card bought spends it. The HUD shows the purse; the shop's heading, purse, offers with price tags and footnotes (REPLACES, a rank reached, an evolution), the body row, the tray, a line saying what the focused thing does, REROLL, BANISH, LEAVE; everything inspectable. The bot buys what it can afford and sometimes upgrades. Rendered. (Before the halving, the invulnerable bot's builds held 3 to 9 cards by waves 8 to 12 and some god runs ran out of time.)
  - [x] The owner after playing phase B (2026-11-30): prices halved; the Anglerfish's aura starts at 100 px (was 70; at most 175, as before; game.lua AURA); damage buffs in 10% steps: Sharper +10%, Acidic +10% a stack (statbuffs.lua). Today's stand-in cards keep 20/35/50 until the card-set rebuild, which follows the rule (research/card-set.md has about 25 numbers to round or raise). Tests: test_anglerfish (the aura's reach), test_statbuffs (the 10% rule).
  - [x] The owner, later the same day: Acidic +15% a stack (their exception to the 10% steps). The Moray's Jaw regrows a charge every 4 s on its own (kills still grow them; it had no timed regrowth) and bites 0.8 of the base radius (96 px; was 1.25, 150 px): "the moray eels jaw replenishes too slowly ... Also make the AOE smaller" (the 0.8 is Claude's estimate). Its Workshop perk Regrowth, which added 60/45/30 s, now speeds it: every 3.5, 3 or 2.5 s. The shop's game side for phase C: it rolls the next wave's two tides as it opens, and leaving by one begins the wave in it (Game:shopLeave(i); with none, the tide screen as before); a card can be bought straight into the tray (Game:shopBuyToTray) and a grown card moved to it free (Game:shopToTray); a card for a part not grown yet cannot go onto it. Tests: test_shop, test_creatures, test_boss, test_workshop.
  - [x] Phase C, the body screen (main.lua, the SH table; the owner's vision, 2026-11-30: "on the left side is a big picture of the player's creature along with the card slots around where the body part attaches to ... On the right side is the shop with the selections. I want to be able to pick up and move around the cards ... current stats displayed somewhere ... After moving to the next wave from the shop screen, we should get the same effect of the fish swimming out and going to its regular size"). Left: the creature at up to 3x, swimming up in place (the rig as if at 260 px/s, fx.inPlace; bubbles streaming past), each part's slot beside it (MAW, GILLS, SPINE, BELLY, HIDE down its left; CREST, EYES, FINS, HEART down its right) with a line to its socket on the bending body (manifest sockets, fx.rigPoint), locked parts saying when they grow; its stats (damage, spit, globs, aura, swim, dash, chitin, meat, reach) and family ranks under it. Right: the purse, the offers as small cards with prices, a panel saying what the card in focus or under the mouse does (inspect.lua) with buttons (BUY, TO TRAY, UPGRADE, SELL, GROW BACK), the tray, SELL, REROLL, BANISH, and the next wave's two tides (the owner put the tide choice in the shop: choosing one leaves; tides.lua dangerShort and rewardShort). Cards are picked up and moved: dragged with the mouse (tilting as they go, flying back from a place they cannot go), or taken with Enter / A, carried with the arrows / D-pad among the places they can go (lit), put down with Enter / A, put back with Esc / B; U / pad X upgrades; X or a right-click sells. When the shop opens the creature swims up from its place in the water into the view, growing, and the shop slides in; leaving, it swims back to its place at its own size as the shop slides away, and the wave begins (the world's creature is hidden meanwhile). A click or pad button during an evolution's fanfare cuts it short, as a key does. Rendered (the swim in and out, a pick-up by keys, a drag and drop that bought and evolved, the panel, leaving by a tide). Also: the Glass Medusa's Venomous is +20% poison damage a stack (the owner: "The poison stat upgrade for the medusa should be to increase poison damage"; statbuffs.lua StatBuffs.def), and the tides say "more meat" (meat is also money).
- [ ] ~~Card art production~~ held (2026-11-30): the item set is being rebuilt; the plate style, palette and the Thrall action style carry over (076563d, 89bf466, af06fd3), and 8 work-in-progress plates wait in art/pxo/card_plates_batch01_wip.pxo (4cf47e6).
- [ ] **Card art production** (the owner, 2026-11-30: plates approved, the Thrall action style redone first; three palette colours added): the plate style for every card, in batches, replacing the card_hd sheets; the action style for the keystones (approved by the owner 2026-12-04 on the round-3 Thrall frame, art/previews/card-style/thrall_B_action_r3@4x.png: "Looks good, approved"; the 14 Crest keystones next in it).
- [ ] Art for the four new fish and their effects (sac and its ring, the beam, the shadow, the swelling ring, the sweep lane), in Pixelorama after the card style frames.
- [x] (Done 2026-12-01: the eight newer fish's glow layers redrawn and
  trailing light added; the seven stand-ins drawn as their own fish, their
  moves played in the art: art/QUEUE.md jobs 9 and 10.) **Enemy art standard** (the user, 2026-11-30: "I absolutely LOVE our initial enemy designs with the glowing undulations and light effects. They look amazing. I want every new enemy to also be as cool and vibrant and dynamic as those. The new enemies look very static and low-quality in comparison."): the bar is the five original fish (drone, diver, plated, sniper, mothership), which have undulating glowing tentacles (`tentacles` in the manifest, main.lua fx.drawTentacles), up-facing art, glow layers and the beat aura. Redraw to that standard: the four new attackers (Bombardier, Pulse Jelly, Torchfin, Shadowfin), the three support fish (Bellshell, Brooder, Pilferer) and the seven newer fish with no tentacles (Sporepuff, Fry, Parasite, Spineburr, Lanternfish, Hookfang, Riftworm), each with undulating appendages, moving light and multi-frame animation, checked side by side with the originals.
- [x] Bellshell, Brooder, Pilferer (approved in the grilling; attackers.lua; research/review-combat.md I7): the Bellshell (wave 6+, letter W) wards every fish within 90 px of it, which take half damage while it lives, a ring showing the ward; the Pilferer (wave 4+, spec.pilfer, one at a time, no slot) swims in from the top or a side when 4 or more pieces of meat lie in the water, grabs up to 6 within 70 px of the thickest and swims off: caught, it drops its meat and the loot doubled; escaped, the meat is lost; the Brooder (wave 8+, letter Y) swells 0.6 s every 4 s, then lays 2 fry, while fewer than 12 fry swim. Tinted stand-in art meanwhile (`Game.ART_STANDIN`). Tests: tests/test_support.lua. Crash sweep clean; rendered at wave 8.
- [ ] (Was: then Bellshell, Brooder, Pilferer.) Telegraph rules (a wind-up of 0.4 s or more, a flash, tracking or locked, a recovery) only for fast or special attacks: "Basic projectiles should still fire as is. It is a bullet hell." Art in Pixelorama as each design settles.
- [ ] The item overhaul (research/item-overhaul.md, as decided in the grilling). Phases 0 (logging, the build bot, cause of death) and 1 (bonuses add; no proc firewall, the owner's call) were done earlier.
  - [x] **Phase 2, families and ranks** (families.lua): every item in one of seven families (Venom, Acid, Light, Spore, Ink, Blood, Shell) or Gut, by research/item-overhaul.md section 9; six bridge cards count for two (Corrosive Bile Venom+Acid, Death Bloom Venom+Spore, Jellyfish Halo Venom+Light, Lantern Bulb Light+Spore, Pearl Gullet Shell+Acid, Ink Mines Ink+Spore). Ranks at 2/4/6 grown cards (a holographic card counts twice) replace the tag sets: Venom 2 Virulence (+2 poison stacks), 4 Contagion (a poisoned fish that dies passes half its poison on), 6 Plague Carrier (the old VENOM set); Acid 2 Corrosive Maw; Light 2 Abyssal Lantern, 4 Stunning Light (paralysed fish take x1.5); Spore 2 Spore Mother; Ink 2 Phantom; Blood 2 Blood Frenzy (the card folded into the rank, never offered), 4 Bloodrush, 6 Apex Jaws (plus a dash bite kills a wounded fish, below 3/4); Shell 2 Living Reef, 6 Return to Sender (a swallowed shot is spat back at the nearest fish). Glutton (the old MEAT set) is gone until Leech Barb absorbs it (phase 4). Offers draw a family first: card 1 Build (families grown, by count), card 2 Native (the creature's two natives x1.5), the rest Wild; the pity rule (after 3 level picks with no rare or better, the Wild card is one); the card's label shows its family and its count to the next rank (ACID 1/2), amber when it ranks up, and the footnote names the rule ("ACID 2: CORROSIVE MAW"). The Collection's SETS tab is FAMILIES. Rank toast on reaching one. Tests: tests/test_ranks.lua (was test_sets.lua) and tests/test_pool.lua. Crash sweep clean; the pick rendered.
  - [ ] Still to come in later phases: the rank rules that need the marks (Acid 4/6, Light 6, Spore 4/6, Ink 4/6, phase 4) or the evolutions' move (Cascade Burst to Spore 6, Nacre Bulwark to Shell 4, phase 5); the first two picks as slot cards (phase 3, with the slots). The Wild card stays at normal rarity (the owner, 2026-11-30: leave the "rarity one step up" out; the pity rule stays).
  - [x] **Phase 3, the body** (body.lua): every slot card in one organ (Maw 9, Fins 11, Gills 10, Hide 5, Heart 7, Crest 4; research/item-overhaul.md section 9); a slot holds one card, and a new card for a full slot replaces the old one and inherits its tier (the higher kept), shown on the pick as "REPLACES INK GLAND II" and announced; Hide opens after the first boss, Heart after the second, and the molt pick offers cards for the slot just opened; Twin Maws grows a second Maw; a card never replaces its own evolution partner (Razor Wake's halves are both Fins); a run's first two picks are slot cards. Variants' jobs: foil arrives a tier up, holographic counts twice for its family, negative takes no slot (the old +10% damage, +15% growth and free pick are gone). Tests: tests/test_body.lua, tests/test_variants.lua; others updated for slots (same-slot pairs split, the fuzz's all-at-once build grown as negative cards). Not built yet: an organ strip on the HUD.
  - [ ] **The owner's system** (research/design-review.md, "The body, stat buffs and variants"): split the 66 passives (behaviour cards become part cards, pure numbers become stat buffs), add 2-3 body parts (Eyes, Spine, Belly proposed), one stat buff in every pick, deep-sea variant names and filters (Glowing, Nacre, Iridescent, Abyssal; Abyssal grows an extra slot). The mapping: research/body-system.md (Spine 19 cards, Eyes 14, Belly 21, the Jaw cards in the Maw, Hollow Bones in the Hide; 9 pure-number cards fold into stat buffs, their art reused). The owner's answers: keep the three parts; stat buffs as proposed plus family-flavoured ones (poison potency; acid: enemies take more damage from every source); rank steps 2/3/4; Spine and Belly open at the start, Eyes around the first boss; the stat buff a slim card under the part cards.
  - [x] Built (step 1): Spine, Eyes and Belly in body.lua as mapped (Maw 15 with the Jaw cards, Hide 6 with Hollow Bones); Hide and Eyes open after the first boss; rank steps 2/3/4 (families.lua, traits.lua); stat buffs (statbuffs.lua: Sharper, Quicker Spit, Swifter Spit, Stronger Tail, Thicker Shell one a depth, Hungrier, Keener Light, Wider Glow for the Anglerfish, Venomous 20% a stack to poison, Acidic +5% damage taken from everything for 3 s a stack), drawn favouring the least stacked and gated to the creature; one in every level pick, on the Skip button since the owner's playtest (2026-11-30: "the stat boost should be placed on the 'skip' button"; Skip also mends a missing layer, shown as SKIP + MEND, and no longer pays Pearls), its icon borrowed from the card it folded; the nine pure-number cards never offered now. Tests: tests/test_statbuffs.lua, tests/test_body.lua, tests/test_ranks.lua and others updated (same-part pairs split, the rank tests on cards in different parts). Crash sweep: no crashes.
  - [x] Step 2: the deep-sea variants (items.lua VARIANTS; the keys stay for saves): Glowing (a bioluminescent pulse, strongest at the edges, motes drifting up), Nacre (mother-of-pearl: softened to pearl, a pink-and-green sheen sweeping as the card tilts; arrives a tier up), Iridescent (a comb jelly's rainbow running down its comb rows; counts twice for its family), Abyssal (its colours turned to their opposites at the same brightness, cold, edges lit pale, slow motes; grows an extra slot in its part). The card shader and the small icons' shader both. Rendered in a four-card pick.
  - [ ] Found while rendering: in the narrow four-card pick a long card text (Rupture Cysts) runs into its footnote.
  - [ ] **Evolution paths: Devour the Boss** (research/evolution-paths.md; the owner's answers in research/design-review.md, "Evolution paths"): after bosses 1 and 2 the boss's body breaks into edible parts; the part taken grafts onto the creature through the molt, replacing the boss pick (cards first; dashing into the part later). Paths form a tree: 3 parts at boss 1, each locked once taken and branching into 2 variants at boss 2. A path counts as one card of its family (ranks and duo prerequisites). A duo is offered at boss 1, a legendary at boss 2 (boss-only). Some grafts carry a stated cost, some don't. Aspects fold into the Workshop's per-creature prestige rules. Balanced by playtests and rule tests. The graft tables (2026-12-02, research/graft-tables.md, local; the owner's picks): each creature its own 3 paths from the Lantern Queen's parts (tentacle offence, lantern overcharge risk, bell defence with a cost) and 2 variants each from the Rift Gulper's (one with a cost): 54 grafts on about 18 shared mechanics; after the part, one free special from up to 3 (boss 1: duos qualified for and keystones; boss 2: legendaries qualified for and keystones), so keystones keep a home; seven duos first (a ring, each family in two), seven legendaries (rank 4). Next: the owner's read of the per-creature tables, then build (the graft state and socket draw, the part pick on the spoils screen, the three shared mechanics, rule tests; art: 18 graft drawings and 14 plates).

**Wait for a playtest (no change until then):** the Diver's last-second turn, the Bloom's spiral, the Shellwarden.

**Then:** research evolution paths (a choice of three paths at each molt and very powerful boss-only rewards), with creature aspects, boss parts as loot, and the duos and legendaries; then the item overhaul (families, organ slots opened by the molts, ranks, the damage law without a proc firewall, offers, tier III behaviours, variants with jobs); then the Space verbs (all four together, Heart of the Eaten fixed with the Anglerfish's Reel), boss windows and variants, setpieces, new fish, champions, contracts, Nerve, Deep Bite, Cornered, terrain, the Carcass (the bargain: a dried shark corpse that asks to be devoured); then the meta (Workshop, heirlooms, the Archive, build-goal milestones, Threat as a menu of rules with a mirror rival, per-creature Threat, Descent Deals, a local daily dive). Art is drawn as each design is settled.

### Playtest notes (2026-11-29): checklist

The user's notes, with their decisions. Done items are ticked when committed.

**Bugs first**
- [x] The freeze class: during the meat collection after a clear ("waveclear"), only movement, meat and shots in flight updated. Lure orbitals, familiars, pools, wakes, timers and dash recharge froze in place ("Orbitals stay as paused projectiles", "Poison clouds also have the freeze"). Now the clear runs them all; `tests/test_clear.lua` holds it. **Rule for new effects:** anything with its own update runs in the clear too, with a case in that test.
- [x] Some enemies still drop the old meat art: the spore puff, fry and parasite had no meat chunks (art b8a2182); a test now needs chunks for every fish type.
- [x] Adult fish look wrong when they rush in to feed after a game over. Found in a render of mixed adult and elder schools: plated and sniper fish slid in backwards, upright, and motherships flew sideways, while the rest turn crown first. Now every up-facing fish turns to its heading while swimming free. (If the user meant something else, a screenshot will tell.)

**Small changes**
- [x] Poison clouds (Corrosive Maw's green acid pools) bigger and lingering longer: 56 px and 2.5 s, from 36 px and 1 s.
- [x] Tapeworm gets its old downside back: after 3 s without a kill, 1 meat a second drains. It no longer drains in a boss fight or in the meat collection, where there is nothing to kill.
- [x] Meat: pickup radius 36 to 48 px; meat within twice that drifts in at 90 px/s. Lure Light (the item) now pulls from 3/4/5 times, fast.
- [x] Lure Light also lights the Deep Dark: the pool of light round the creature opens 1.4/1.7/2 times wider, with a warm glow.
- [x] Anglerfish: orbitals do not one-shot early fish (two bites); they grow while a boss is up.
  - Lure bite 1.5 to 0.75, and its wait on the same fish 0.3 to 0.15 s, so the damage over time is unchanged. At 0.3 s a diving fish crossed a lure with one bite: 85 of 150 bot runs died in waves 1-5.
  - While a boss is up, the lures grow 1.75 times and bite its parts twice as hard, which keeps the boss damage.
  - Bot, 150 runs: 37% before, 44% now (`bot/reports/p6notes-angler-*.csv`); final-boss deaths 49 to 11.
- [x] Homing shots home on a boss's open parts (5a5fb36).

**Larger**
- [x] Frenzy: a fish turned on its school attacks one fish until it dies; one frenzied bite does not one-shot, except a bigger fish's bite on a small one. It leaves the school and chases the nearest fish within 320 px at 260 px/s, biting every 0.35 s for half its prey's health (an older form kills a younger in one bite). The frenzy ends with its prey (at most 6 s) and the fish swims home. Motherships never frenzy.
- [x] A toggled view of what the held items and upgrades do: I in a run (or YOUR ITEMS in the pause menu) opens the Collection on one tab, THIS RUN's items, each at its tier in the creature's own words, with what III does and its evolution. The run pauses under it and goes on when it closes (I or Esc).
- [x] More precision in the dash's direction (the user, 2026-11-29). A stick already aimed it exactly; the keyboard and D-pad gave 8 ways. The user chose aim assist: a dash bends up to 22.5 degrees toward the fish or open boss part most in line within 2.2 times its length (game.lua Game.assistAim), the Eel's harpoon with it. DASH AIM ASSIST in Settings turns it off.
- Note (2026-11-29): the Spitfin now wins 33% of 150 bot runs, from 19% in the earlier batch (the item buffs, the bigger meat pickup and its pull). Re-measure every creature before the Threat checks.
- [x] The currency is renamed Pearls (the user's choice), on screen and in the README. The profile's key stays `cores`, so saves keep their balance.
- [x] The Jaw becomes the Moray's alone (the user's choice). The others lose it and its rescue from a killing hit; the Eel keeps its gorging dash on that button.
  - The Moray's Jaw starts much weaker: 1 charge (was 3), 20 kills a charge (was 15), no timed regrowth (was 30 s). Its own upgrade tree is to restore it.
  - The Jaw items need a Jaw (`needs = "jaw"`: the Moray and the Eel's gorge): Thrashing Jaw, Cold Light, Jaw Volley, Bone Crusher, Adrenal Core and the Living Jaw keystone. Twin Jaw needs a launched Jaw (the Moray).
  - Leviathan's Call and Living Carapace's free blast are item effects, so every creature keeps them.
  - The HUD's Jaw meter, the footer's JAW prompt and the creature screen's Jaw rows show only for a creature with one.
  - Next: measure what losing the rescue costs the others, and propose compensation if needed.
- **Shipped:** playtest build 6 (`v0.6-playtest`, 919dd11); playtest build 7 (`v0.7-playtest`, 9f4b281).
- [x] Each creature gets its own Workshop tree, on one shared currency (the user's choice).
  - The tree leads with two or three signature items (workshop.lua `SIGNATURE`), then the shared eight, each bought per creature.
    - The Moray's three restore its old Jaw when fully bought: Deep Marrow (+1 starting charge), Regrowth (60, 45, 30 s) and Hungry Jaw (18, 16, 15 kills).
    - The others tune their signature: the harpoon (damage, pierce, homing), the lures (+1 lure, bite, ring), venom (bite, length, freeze chance), the spit (damage, speed, pierce) and shells (store, damage).
  - Prestige is per creature.
  - The old shared levels and prestige carried over to every creature once (`Workshop.migrate`).
  - The panel shows one creature's tree; left/right switches.
- [x] Difficulty badges: a coloured badge for each Threat level won, for each creature and for each item (the highest Threat won while holding it). A numbered pill in a cool-to-hot ramp (ivory at 0 to gold at 10; the number keeps colour from being the only cue) on the roster's creature cards and the Collection's creature and item cells, with "BEST WIN: THREAT N" on the card. Saved as `badge.<id>`; a creature's is its `threat`.
- [x] Anglerfish: many ways to upgrade the orbitals, and special items for single powerful orbs. Glow Swarm (+1/2/3 lures), Venom Bulb (lure bites poison; opens the venom items), Kingly Esca (epic: the first lure is a great orb, twice the size, biting 3/4/5 times as hard) and Storm Lure (rare: a lure arcs to the 3 nearest fish every 1.2/1/0.8 s for two lure bites, or a boss's open part). Offered with lures (`needs = "orbit"`: the Anglerfish, Lantern Bulb). Icons bb8b3db. More orbital synergies are in round 2.
- [x] Compensation for losing the Jaw: measured (+1 chitin layer for the four: Spitfin 9 to 14%, Medusa 15 to 24%, Deepshell 8 to 13%, Anglerfish 23 to 41%); the user chose to leave them harder.

**Playtest notes, round 2 (2026-11-29)**
- [x] Homing shots don't turn toward fish on screen: the glob art stayed pointing up (the homing did turn them). Globs now draw turned to their flight.
- [ ] Only the first boss bursts into meat. Not reproduced: in the simulation every boss spills its full cloud (54/78/108 pieces) for the Spitfin and the Anglerfish, and renders of the first two bosses' deaths both burst. Asked the user for which boss and creature, or a screenshot.
- [x] Spend the banked levels (picks) before a boss arrives, not after: a boss wave's clear opens its picks, then the boss arrives (no tide before a boss).
- [x] Dashing at bosses (the user, 2026-11-29): the aim assist reaches a boss's open parts from anywhere on screen in a 30-degree cone; a dash bite hits 5x damage (4 before), gives back half a dash, and the bounce out stays untouchable 0.5 s (0.35 before).
- [x] Carrion Lice are too strong for chaining kills: a kill the lice make no longer releases more lice (they bred on their own kills) and does not carry the kill chain; it still counts as the run's kill and pays its meat.
- [x] Anglerfish: lures no longer block shots in the base kit; an item does it. The user (later): the orbitals' pull "shreds everything... I like that as an end state, but it's an instant win right now". Both left the base kit (and Lantern Bulb's lures) for items: Warding Lights (common: lures swallow enemy shots, catching 30/60% wider at II/III) and Gravity Well (rare: lures draw loose fish in, 80/110/140 px/s from 90/110/130 px). With the lure items of round 1, that is six orbital items.
- [x] Tongue Lash sweeps across in an arc, like a sword swing: it snaps out, sweeps a 200-degree arc in front (0.26/0.23/0.2 s; each lash the other way, eased like a swing), and snaps back, hitting each fish it crosses once a lash; a boss part under its tip once a lash. A fading pink swathe follows its tip.
- [x] Every glob effect gets its own visual (main.lua `fx.GLOB_FX`, `fx.drawGlobsUnder`): an outline in the first effect's colour (the recolor shader over four offset copies), a glow per effect, a tapering trail (long for Seeker Barbs, Eel Wave, Rebound and a circling Orbit Egg), and a motif: Caustic Burst drips acid, Arc Nerve crackles with white sparks (electric blue), Ghostwater leaves pale afterimages, Rebound wears a springing amber ring, Brood Sacs circle three yolk eggs, a stinging creature's globs drip violet venom. Drawn in passes (every trail, every glow, every outline), so 80 globs with three effects each take 31 draw calls and 0.95-1.06 ms a frame (80 plain globs: 17 calls, 0.11-0.26 ms); drawn one glob at a time it was about 1,185 calls and 1.23-1.30 ms. Reduced motion stills the pulse, flicker and drips; trails hold still while paused.
- [x] Shaders, filters and other effects on everything else on screen: a filter over the whole playfield (main.lua `fx.WORLD_SHADER`, `fx.screenBegin`/`fx.screenEnd`). The water, the world, its motes and flashes render into a window-sized canvas, drawn back through one shader; the HUD, footer and menus stay crisp above it.
  - Shockwaves: a big impact sends a ring through the water that bends what is behind it, its edge split into colour (`fx.SHOCK`: a boss falling 1, a boss part 0.7, game over 0.9, the Jaw 0.5, a shell breaking 0.45, a level-up 0.4; up to six at once, 0.65 s each).
  - A colour split from the view's centre as the shake (trauma) runs high.
  - Caustics: a faint web of light drifting over the water and everything in it, worked out per art pixel, brightest near the surface and fading with depth (not on the title, whose reef has its own).
  - Reduced motion turns the filter off (the playfield draws straight). Cost measured in the harness (960x720): 80 plain globs 0.12-0.14 ms a frame, 19 draw calls (17 before); no measurable change.
  - [ ] Playtest: the colour split during heavy shake. The feel research earlier advised against chromatic aberration on the playfield for bullet readability; this one appears only while the shake runs high. Drop it if shots get harder to read.
- [x] Bosses: dynamic attackers with complex bullet patterns, not samey (boss.lua).
  - **Movement:** each boss roams between its anchors (the Tidemother orbits); a telegraphed **charge** draws a lane at the creature, lunges down it, bursts and swims home; the Tidemother **dives** out of sight and rises on the creature's far side, bursting.
  - **Shots with behaviour** (`pat`, moved by `Boss.moveShot`): curving, braking to a stop then turning on the creature (pollen), weaving (rain), bursting into rings (shells), heavy orbs. Each boss's shots wear its colour (petal pink, shell amber, abyss violet), drawn in one recolor pass; hanging pollen pulses before it strikes.
  - **Patterns** (each tells first): fan, ring, petals, flower, pollen, shells, wall (its gap opens beside the creature, on alternate sides), spiral, vortex, stream, rain, charge, dive. Three phases per boss (at 66% and 33% of the core). At most 220 boss shots in the water (`Boss.SHOT_CAP`).
  - **Voices:** the Bloom Matriarch drifts, crossing petals from its arms, unfolding flowers, curving spirals and pollen, and charges at the last (no walls: the first boss teaches curving shots); the Shellwarden rolls side to side, a turret raking streams, rotating beams, splitting shells, rams, crossing beams and a wall; the Tidemother circles, its wings casting pollen and its tendrils whipping streams, vortices, a weaving tide, shells, dives and a final flower.
  - **On screen:** the charge's lane (a band with chevrons running down it); a charge's slam and a dive's rise shake the water with a shockwave.
  - **Measured** (bot, 60 runs per creature, same seeds; `bot/reports/boss0-*` vs `boss12-*`): 63 wins in 360 runs against 71 before (17.5% vs 19.7%). The share of runs that reach each boss wave and die on it: the Bloom 17% (32% before), the Shellwarden 44% (29%), the Tidemother 37% (29%). The first boss is gentler and the second harder than before; the Deepshell finds the Bloom harder (50% vs 28%), the Anglerfish far easier (3% vs 57%). It took 11 rounds: walls and the densest flowers and beams killed the bot most, and a wall's gap left at the boss's line after a charge had sent the creature away was unfair.
  - **The bot** now reads a charge's lane and a curving shot's arc (as a person sees them drawn); it predicted every shot in a straight line before.
  - Tests: every core move of every boss tells first; pollen brakes, hangs and turns; shells burst; a charge's lane, lunge, burst and return; a dive leaves sight and rises across; every boss roams within the water; the shot cap holds in a real fight. The phase tests follow three phases.
  - [ ] Playtest: whether each boss reads and feels distinct; the Shellwarden's difficulty against the bot's numbers; the Deepshell at the Bloom.

**Playtest notes, round 5 (2026-11-29, during the content pass)**
- [x] "We need enemies to just be overall more durable. There's too many things that can chain to clear an entire wave without any upgrades in damage just because most enemies are 1 hp": HP about doubled (school fish 1 to 2, the Bonehelm 3 to 5, snipers 2 to 4, the mothership 4 to 8, Spineburr 3, Hookfang and Riftworm 4; fry and parasites stay at one hit). The Bonehelm's cracks follow thirds of its health.
- [x] "We also might've made chain dashing too strong": a dash bite now wounds (3x damage, each fish once a dash) instead of killing whatever it touches; it still kills a young school fish in one, and an Armoured elite outright. The chain's timing (a 0.05 s cut-in) is the controls feel, so it is unchanged; to propose if dashing still feels too strong.
- [x] Collection text overlapping: the card's name and text sat tight against the art and each other (now 10 px clear; every item's text re-measured to fit), and the chosen variant chip's glow spilled over its neighbours (now a crisp outline).
- [x] The threat level text on the creature screen overlapped; rework the screen. Reworked: the creature (name, description, traits, its record) on the left; a Threat picker on the right (the level in big type with up/down arrows, its Pearls bonus, ten pips for what is in force, the rule it adds in full); the call to hunt and the warning always fit. The controls table is gone: a run's footer shows every key it uses.
- [x] Measured (bot, 60 runs per creature; `bot/reports/hp0-*`, `hp2-*`): the content pass took the bot from 63 wins in 360 (`boss12`) to 18, as it could not read the new telegraphs. Taught to read them (a Hookfang's lane, a Riftworm's seam, the gape, venom clouds), with sturdier fish and the wounding bite: 38 wins in 360. Deaths gather at waves 4-6 (73, 57, 59), where fish are sturdier before damage items and the Twilight's species arrive.
- [x] "Enemies should have slowly scaling health at each level as well. We need some resistance for the kind of power curve we're giving" (2026-11-30): every wave after the first adds 6% of a fish's health, on top of its depth's form (`Waves.hpScale`: x1.18 by wave 4, x1.42 by 8, x1.66 by 12, on through endless). The small brood keeps its one hit; bosses keep their own sizing. Bot (`hp3-*`): 26 wins in 360 against 38, the extra deaths mostly at wave 5.
- [x] Art from references (the user: "for every card and asset, try and find a reference picture online for the agent to use"): `art/REFERENCES.md` holds 1-3 verified Wikimedia Commons (or Wikipedia) references for 177 of 178 entries: every asset and all 118 cards, each with what to take from it (no reference fits `meat_chunks`). Some effects have no animal behind them (arcs, ink clouds, a whirlpool); those entries name the nearest real thing. The art agent draws from references from now on (the Riftworm and the leviathan shadow were).
- [x] Card art fidelity (the user: "maybe we just need a version of the assets that has more pixels to work with"). Decided: full detail, every card illustration redrawn at 216x84 shown 1:1 (nine times the pixels), from `art/REFERENCES.md`. Done: all 118 cards, in sheets `card_hd_01` to `card_hd_12` (51038af to 3751e65), each scene drawn from its reference, plus a touch-up pass on six weak reads (4cfd83f). Checked: every item id has its frame (118 of 118), the tests pass (481), and the cards draw in the game's pick screen.

**Playtest notes, round 3 (2026-11-29)**
- [x] A way into a creature's Workshop from its card on the creature screen: hovering a card shows an UPGRADES button that opens that creature's Workshop (the corner WORKSHOP button and Tab still work).
- [x] Item text overlaps on the cards. The text now stops clear of its footnote: a long one starts higher, in the tier pips' place. Every item's text at every tier, for every creature, was measured against its card in the game's font; only Lure Light's was too long, and it is shorter now.
- [x] Fusion (an evolution): a fanfare when it happens, and on the pick screen a dancing rainbow FUSION label and a special highlight on a choice that fuses.
  - The card wears a FUSION! pill in dancing rainbow letters, and in focus a breathing rainbow halo with sparks; its footnote reads INTO <EVOLUTION>.
  - Taking it plays a 2.6 s fanfare while the world holds still: the two items spin in and collide, then a flash, shake, rumble, sound, shockwaves, wheeling rainbow rays and sparks, and the evolved icon bounces in under a dancing FUSION! with its name. A key after the impact cuts it short. Reduced motion keeps the colours without the dance.

**Playtest notes, round 4 (2026-11-29)**
- [x] Card variants: each item can come shiny, foil, holographic or negative, each with its own buff and look; the Collection tracks the variants found, separately from the difficulty badges.
  - The odds: shiny about 1 in 12, foil 1 in 30, holographic 1 in 60, negative 1 in 120.
  - Every variant makes its item 25% stronger: its damage and its stat bonuses (whole counts such as a chitin layer stay whole; items that work by chance or reach gain nothing from it).
  - Foil also adds +10% damage while held, holographic +15% growth, and a negative card is free (the pick is not spent).
  - The look (reworked after the user: "The card effects should be done through lua filters and shaders... The current shiny effect looks terrible"): each card renders into its layer's canvas, then draws through `fx.CARD_SHADER` on a subdivided mesh. The vertex stage tilts it in perspective (toward the mouse in focus, a gentle sway otherwise; `ui.cardTilt`, none with reduced motion); the pixel stage lays the variant over the whole card, snapped to art pixels, its light moving with the tilt. Shiny: a gold lustre on the bright parts, a crisp glint, pixel stars twinkling off the text. Foil: brushed metal under two bands of light. Holographic: a rainbow that shifts with the tilt on a fine grid. Negative: inverted, with a cool shine. The variant pill and FUSION mark are left unshaded (holes); receding cards darken in the shader. Held icons use the same looks in miniature (`fx.VARIANT_SHADER`).
  - A pill names it; the line under the cards says what it does; held icons wear it. Found variants are saved as `variant.<id>` (found when taken, won or not).
  - The Collection (the user: "The cards should also be part of the collection"; "the item collection doesn't appear to scroll"): the items tab (and YOUR ITEMS) shows the focused item's real card, tilting, in the variant viewed. Chips under the grid choose the view (BASE, SHINY, FOIL, HOLOGRAPHIC, NEGATIVE; V, Y or a click): the card shows that variant (faded, NOT FOUND YET, if not found), the grid's found items wear it and the rest fade, and the column counts them (2 / 118 FOUND). Every grid scrolls: the arrows keep the focus in view, the wheel scrolls, a scrollbar shows where. Every item's column measured to fit (worst 346 of 370 px).
- [x] Rarer cards can come already levelled up: rare II 15%; epic II 20%, III 5%; keystone II 20%. The card shows its tier (TAPEWORM II) and that tier's text.
- [x] Every item has its own card art: an illustration (72x28 px at 3x) in a window across the card's upper part; the icon moves to a corner. The art agent drew them in batches (commons first); a card without art keeps the old layout. Layout done (main.lua drawCardShell): the window under the frame's top border, the rarity and tags on a dark band over its top edge, the icon a corner mark, the name and text below; every item's text measured to fit it. All 118 drawn (batches 1-12, finished 6f751f6).

(The older "Next, in order" list that stood here is folded into "Next step" above: the balance pass, the Anglerfish (now strong against bosses), the game.lua split and Phase 6 content (both done), and the smaller tracks.)
