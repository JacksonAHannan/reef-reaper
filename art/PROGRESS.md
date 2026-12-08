# Orbit Defender art: progress

Goal: one consistent, original pixel-art set (sprites, animations, effects, UI
icons) built from char-grid sources by a Lua tool run with the bundled LOVE.
Spec: the art-lead brief (tiers below). Next step is always the first
unchecked item.

Rebuild: `runtime\love-11.5-win64\lovec.exe art\tool` (from the repo root).

## Foundations
- [x] `RESEARCH.md` written from sources read this session (WebFetch + Saint11 images viewed)
- [x] Palette files: `palette.lua` (26 colors), `palette/orbit-defender.gpl`, `.hex`, `-1x.png`, `-swatch.png`
- [x] Build tool `art/tool/`: validates (row width, frame size, key chars,
      palette names, durations, pivot/hitbox, silhouette-edge contrast,
      isolated-pixel warning), writes sheets + manifest, decodes PNGs back to
      check palette/alpha, writes previews (8x sheets, timed strips with onion
      skin, 16-direction heading wheels, 3x lineup). Failure paths tested.
- [x] `STYLE.md` (rules with sources, conventions, source format, Pixelorama round trip)
- [x] `art/tool/scene.lua` mock gameplay preview (`art/previews/scene.png`)

## Tier 1
- [x] Interceptor: idle flame loop (3), bank_left (2), dash_left smear (2), flame layer (3)
      - plume tapered (pass 1); dash frame 2 trail still a little noisy
- [x] Drone (glimmer jelly): idle (2), flight headings S/SSW/SW/WSW
- [x] Diver (lancet ray): idle (2), windup (3), flight headings (4)
- [x] Plated (shellback): idle x2 for intact / cracked / broken
- [x] Sniper (lens urchin): idle (2), charge (4), recoil (2)
- [x] Mothership (reef barge): running-light loop (3)
      - fluke redrawn as a crescent (pass 1); pods still read as spots
- [x] Escort Drone: idle x2
- [x] Projectiles (9): shot_basic, shot_heavy, shot_pierce, shot_spread, shot_escort, enemy_pellet (blink), sniper_bolt (4 headings), sniper_telegraph (tile), boss_orb
- [x] Effects: muzzle_flash, hit_spark, explosion_small, explosion_medium, warp_in, scrap_sparkle, hurt_burst, deflector (pulse + break)
- [x] Pickups: scrap spin x6, core pulse x4
- [x] UI: icons_upgrades (14), icons_keystones (3), card_frames (4 x 9-slice), hud_icons (7)
- [x] Critique passes on lineup and scene (pass 1: plume taper, shield icon, reroll icon, mothership fluke fixed)
- [x] Pixelorama import of Tier 1: 30 `.pxo` in `art/pxo/` written by `art/tool --pxo`; enemy_pellet, interceptor, explosion_medium, icons_upgrades opened + re-saved in Pixelorama and checked; round trip verified (`--from-pxo`)

## Tier 2
- [x] Bosses (part-based, assembled previews, one .pxo layer per part): boss_bloom 47x32 (core + 2 arm turrets), boss_shellwarden 55x40 (core + 2 turrets + 2 armour plates), boss_tidemother 63x48 (core + 2 wings + 2 tendril turrets); each part has idle, tell(s), damaged, stub
- [x] Lancer (11x17 spear), Hornet (17x10 gull frame), Bulwark (17x14 armoured): idle, bank_left x2, dash_left x2, flame (hand-drawn hulls, frames derived by one shared rule)
- [x] Splitter (idle x2 + 4 headings) and splitter_mini (4 headings), headings from rotated shape specs
- [x] icons_workshop (8, steel badge = permanent) and icons_hangar (4)
- [x] explosion_large 32x32 (8 frames)
- [x] Pixelorama import of Tier 2: 11 more `.pxo` (bosses get one layer per part); boss_tidemother opened, checked (5 layers, 23 frames, 11 tags, durations) and re-saved; reads back with --from-pxo

## Tier 3
- [x] font_pixel: 5x7 proportional caps ImageFont strip (57 glyphs), sample preview, replacement notes in STYLE.md

## Log
- Design library path `D:/Books/.../design-library` does not exist on this
  machine; proceeding without it.
- Enemy faction direction: "reef" creatures seen top-down, head toward the
  heading (S in formation). Literal evolutions of the main.lua grids drifted
  toward plain blocky silhouettes, so the grids were evolved further:
  dome+eyes -> jelly bell with clover core; antennae -> ray's cephalic
  lobes; plated pattern -> bevelled shell plates.
- Heading frames: WSW is SSW reflected across the SW diagonal; SW is
  symmetric about it (scratch helpers rot/shear/mirror, not shipped).
- Pixelorama: create_palette, set_animation_tag, set_frame_duration and
  save_project all work (probe project). Durations are stored as fps
  multipliers; cels can be smaller than the canvas (handled by --from-pxo).
  Tabs opened by me: _probe, enemy_pellet, interceptor, explosion_medium,
  icons_upgrades, _failtest (no tool can close tabs). User tabs untouched.
- Final state (end of session): 42 entities build with 0 errors / 0 warnings;
  all 42 `.pxo` read back with --from-pxo, single-layer grids identical to
  art/src; bosses read cleanly (multi-layer). Next step if work resumes:
  optional polish (mothership pods, Lancer/Hornet dash trails, Tidemother
  tendrils read a little like legs), then a lower-case font set if wanted.

## Polish pass (requested after review; on top of ceffa06)
Before previews: `art/previews/{mothership,lancer,hornet,boss_tidemother,lineup_tier2,scene}__before.png`
(+ `lancer__dash_left__before.png`, `hornet__dash_left__before.png`).
- [x] Mothership: three spaced egg sacs (light top-left, amber_dark rim, coral_dark cast shadow); running lights moved to the flank edges between sacs (critique: first version merged into a band, so sacs were spaced 2 px apart)
- [x] Lancer + Hornet: dash smear is one contiguous streak behind every row's trailing edge (ccbb over 6 px, then cb over 3 px), opt-in `smear = "stretch"` in shipgen; Bulwark byte-identical. Critique: first version filled interior gaps with hull-bright colour and read as a fatter ship; revised to trail only and start darker
- [x] Tidemother: manta silhouette (broad triangular wings merged into the body, tips swept back; flat head with rounded cephalic paddles; whip tail); tendril turrets are fringes of three wavy strands trailing off the wings. Same parts, anim names, frame counts and durations. Critique: round 1 tendrils with end bulbs read as moth antennae, round 2 thin cephalic lobes read as legs; both fixed. Part hitboxes changed (see below)
- [x] Regenerated only mothership, lancer, hornet, boss_tidemother .pxo (`--pxo-only=`; other 38 byte-identical); boss_tidemother (5 layers, 23 frames, 11 tags, same durations) and hornet (10 frames, 4 tags) verified in Pixelorama with get_project, get_animation, get_image; all 4 read back with --from-pxo (single-layer grids identical)
- [x] Build + --check at 0 warnings; STYLE.md updated (appendage rule, form-not-spot rule, contiguous smear rule, new options and previews)
- Drafting: `fxsrc` gained a `poly` shape (existing outputs verified byte-identical).
- Manifest/contract changes: boss_tidemother meta.parts hitboxes only
  (core 21,7,21x28 -> 22,8,19x30; wing_l 0,12,26x22 -> 2,9,23x28;
  tendril_l 15,29,12x16 -> 13,5,13x12). Pivot, frame size, anim names,
  frame counts and durations unchanged for all four entities.
- Pixelorama tabs opened this pass: boss_tidemother (2nd tab with that
  name; the older one holds the pre-polish design, do not save it), hornet.

## Creature ship + mutation system (Ocean Roguelike brief, 2026-11-28)
Contract kept: entity names, interceptor frame 23x19, pivot (11,7), hitbox (9,3,5,8),
anims idle(3)/bank_left(2)/dash_left(2)/flame(3). Player family mint/ivory (+ rare violet).
- [x] Before previews saved (`*__before.png`, 17 files)
- [x] Build tool: validates meta.sockets (per anim/frame, inside frame, full socket set) and mut_* meta (upgrade, layer, sockets, pivot, stage names); previews/mutations.png
- [x] Interceptor = "Spitfin" creature (shipgen spec ship_interceptor.lua) with 10 sockets incl. new `crest`; critique: v1 read as a bug (barbs = legs, needle maw), v2 fixed
- [x] shot_basic = acid glob (same frame/pivot/hitbox)
- [x] 17 mut_* at stage 1 + stages 2-3 for spread, hull_plating, pierce (mutgen + specs/mutations.lua); critique: 6 stage-1 sprites brightened (mint on mint vanished)
- [x] Ship-depicting icons: hud life, upgrade deflector + evasive, hangar ships, workshop hull + revive
- [x] Lancer = Harpoon Eel, Hornet = Glass Medusa, Bulwark = Deepshell isopod; same frames/pivots/hitboxes, full socket sets, stretch smear
- [x] escort_drone = Lumen Remora symbiote (same frame/pivot/hitbox)
- [ ] Stages 2-3 for the remaining 14 mutations: 8 done in the Phase 3 pass below, 6 left
- [x] 27 .pxo regenerated with --pxo-only (10 changed + 17 new mut_*), 32 untouched; interceptor.pxo verified in Pixelorama (23x19, 10 frames, 4 tags, durations)

## Phase 3 art: mutation stages and evolution icons (2026-11-28)
The engine starts drawing mutations in play. Review: `art/previews/mutations.png`.
- [x] Stages 2-3 for rapid_fire, heavy_rounds, twin_cannons, velocity, evasive,
      thrusters, magnet and salvager. They do not evolve, so stage 3 is the
      fullest growth of the same mutation. Drawn by hand in `art/src`.
      - Stage 1 is unchanged: pixels and durations relative to the pivot match
        `specs/mutations.lua` for all 17 mutations (scratch check).
      - Checked at 3x on all four ships, in idle, bank_left and dash_left.
      - No over-layer stage covers an ivory organ pixel or an eye in any frame
        of any ship (scratch check, validated with a probe sprite).
- [x] `icons_evolutions` (16x16, `icons` anim, names `skewer`,
      `spore_storm`, `living_carapace`), registered in `src/index.lua` after
      `icons_keystones`
- [x] `.pxo` written with `--pxo-only` for the 9 entities above; the other 51
      are byte-identical. All 9 read back with `--from-pxo` with identical
      grids and multi-frame durations.
- [x] STYLE.md: readability rules from the critique, the evolution icon
      grammar, and the growth table
- [ ] Stages 2-3 for the last 6: ricochet, deflector, escort_drone, overcharge,
      glass_cannon, chain_reaction (escort_drone stage 1 was also flagged as
      subtle in play)
- [ ] `art/tool/drafting/specs/mutations.lua` lags `art/src` for the 8 above,
      because `art/tool` was out of scope this pass. Copy stages 2-3 (and the
      new frame sizes and pivots) into the spec before rerunning mutgen, or it
      will drop them.

Critique log (scratch review sheets on all four ships):
- rapid_fire: pods of 3x3 read as plus signs or sparkles, and pods spread
  diagonally read as insect legs on the Harpoon Eel. Now round 4x4 glands
  that hug the flank.
- velocity: a forked lyre tail read as two legs, and a fluke read as a stick
  figure. Now one tapering comet tail.
- salvager: two hooked arms read as legs and pincers, and a closed loop read as
  the Magnet horseshoe. Now a fringe of four tendrils swept to one side.
- thrusters: a long diagonal fin read as a leg on the Harpoon Eel and the
  Deepshell. Now a broad ribbed membrane.
- evasive: flat sacs at the bottom corners read as purple feet. Now a chain of
  sacs that climbs the flank, with a thin ink curl.
- twin_cannons: fused block tubes read as organ pipes, and splayed tubes as
  antlers. Now two parallel tubes. Their base was trimmed off the Spitfin's
  and the Harpoon Eel's eye pixel.
- heavy_rounds: a translucent-flesh variant read as an eyeball, so the bright
  bulb was kept.
- magnet: the stalk root was thinned to the socket pixel, matching stage 1.
- Evolution icons: skewer's first acid-stained plates read as a beetle;
  living_carapace's square inner rim read as a screen.

Manifest contract changes (all within the 8 entities; stage 1 placement
relative to the socket unchanged):

| Entity | Frame (was) | Pivot (was) |
|---|---|---|
| mut_rapid_fire | 7x8 (3x4) | 6,3 (2,1) |
| mut_heavy_rounds | 9x8 (5x4) | 4,7 (2,3) |
| mut_twin_cannons | 6x8 (3x5) | 4,7 (1,4) |
| mut_velocity | 9x12 (5x5) | 4,0 (2,0) |
| mut_evasive | 8x8 (3x3) | 6,3 (2,0) |
| mut_thrusters | 9x7 (5x4) | 8,0 (4,0) |
| mut_magnet | 10x10 (6x6) | 9,9 (5,5) |
| mut_salvager | 9x9 (7x5) | 4,0 (3,0) |

Each gained `stage2` (a single frame, except rapid_fire and magnet, which
loop) and a looping `stage3`. `icons_evolutions` is a new entity (60 in
total).

Observation: the hitbox rule in STYLE.md is looser in practice than
written. Stage 1 of twin_cannons, hull_plating, chain_reaction, overcharge,
magnet, glass_cannon and rapid_fire already overlaps hitbox edge pixels in some
frames, though never the organ. The new stages add overlap only in bank and dash
frames, where the body shifts inside its frame. Rapid_fire stages 2-3 touch the
Spitfin's hitbox edge column there, and twin_cannons stages 2-3 touch a corner
pixel on the Spitfin and the Harpoon Eel in dash_left frame 1. Hull_plating's
earlier stages 2-3 do the same on the Harpoon Eel's dash frames.

## Phase 3b art: predator fish, inner jaw, meat and chitin (2026-11-28)
Theme: fish cannibalism. The regular enemies become monstrous juvenile
predator fish; the Bomb becomes a launched second jaw; scrap becomes meat.
Before sheet (scratch, not kept in the repo): the five old enemies at 3x on
the three depths.
- [x] Drone = gnasher, Diver = lancer, Plated = bonehelm, Sniper = lanternmaw,
      Mothership = gulper (designs and the critique lessons in STYLE.md).
      Contract unchanged for all five: entity names, frame sizes, pivots,
      hitboxes, animation names, frame counts, heading order and durations.
      The regenerated manifest entries are byte-identical; the only manifest
      changes are additions.
      - Headings: S drawn first; SW drawn as a half and mirrored across the
        SW diagonal; SSW placed by hand from a per-cell (u, v) map of the S
        frame; WSW is SSW reflected (as before). Shading is overhead.
      - Checked: every frame and the 16-direction wheels at 3x on Shallows
        #1E6A71 (and #183A55, where the formation sits), Twilight #2C2466
        and Abyss #060910, next to the Spitfin.
- [x] `inner_jaw` 15x15, pivot (7,14), no hitbox: `strike` (2 frames,
      loop, 90/70) and `snap` (4 frames, once, 60/40/150/110). `jaw_tether`
      3x4, pivot (1,3), anim `tile` (1 frame). Checked assembled with the
      tether and the Spitfin at 3x on every depth colour.
- [x] `meat` 7x7 (scrap's pivot and hitbox), `tumble` 4 frames
      (150/110/130/110). `chitin_shard` 9x9, pivot (4,4), hitbox (1,1,7,7),
      `pulse` 4 frames (220/80/120/260). `scrap` kept.
- [x] `hud_icons`: `meat`, `chitin`, `jaw` appended (frames 8-10); the
      existing seven names and frames are unchanged.
- [x] Registered in `src/index.lua`: inner_jaw and jaw_tether after
      shot_escort, meat and chitin_shard after core (64 entities).
- [x] No palette change (still 26 colours). Bone uses the neutral ramp.
- [x] `.pxo` written with `--pxo-only` for the 10 entities above (54 kept).
      All 10 read back with `--from-pxo` with identical grids, animation
      names and durations; the `.from-pxo.lua` drafts were deleted.
- [x] `--check`: 64 entities, 0 warnings.
- [ ] Stage B: adult and elder enemies (about 1.25x and 1.56x).
- [ ] Not re-themed yet: splitter, bosses, upgrade and trophy icons,
      `scrap_sparkle`, and `art/tool/scene.lua` (still shows scrap).

Critique log (scratch review sheets; each was a real first draft):
- gnasher: a thin forked tail read as an X or antennae, and a bell-shaped
  head as an onion. Now a round head, solid tail lobes and swept fins.
- lancer: a kite body with a toothy V-snout read as a squid; slim bodies with
  fangs below read as legs; inward fangs read as mandibles. Now a beaked dart
  whose teeth stay inside or splay along the beak. The squashed wind-up first
  read as a crab, so its fins were swept back.
- bonehelm: amber with vertical seams read as a pumpkin, amber with stripes
  as a wasp, grey with a midline seam and thin tail as a beetle, and
  pores as a robot face. Now bone grey with seams that run into the eyes.
- lanternmaw: a lure stalk arching out of the head read as a bag handle,
  then as a bomb fuse; a top-down monkfish read as a pudding. Now 3/4 front
  view with the stalk inside the outline.
- gulper: mottled noise read as scales, and three belly lumps as a face. Now
  smooth shading with a bone and chunks.
- inner jaw: a funnel on a stem read as a mouth plant. Now two jaws on a
  ribbed neck.
- chitin shard: a jagged bottom read as jellyfish tentacles. Now a domed
  shield plate.

Contract note for the game: the inner jaw's gape centre is about 9 art px
(27 screen px) above its pivot. The devour area may want that offset.

## Meat chunks and eldritch creatures (2026-11-28, after play feedback)
User feedback: the tumbling meat looked cartoony and should be pieces of the
fish that were killed, and the creatures still read as spaceships.
- [x] `meat_chunks` 9x9, pivot (4,4), no hitbox: animations `drone`, `diver`,
      `plated`, `sniper`, `mothership`, each 3 static variants named in
      `names` (no durations; the game picks one per piece). Raw, dark and
      ragged; each piece keeps its species' tell. Checked at 3x on every
      depth. `meat` is kept as the fallback.
- [x] The four creatures were redrawn as eldritch animals: Spitfin = larval
      predatory fish, Harpoon Eel, Glass Medusa (predatory jellyfish),
      Deepshell (giant isopod). No wings, engines, cockpits or hull plating.
      Designs are in STYLE.md.
      - New helper `art/tool/drafting/creaturegen` builds idle (body wave),
        bank_left (lean), dash_left (lunge stretch, 67/103 ms) and a `flame`
        bubble wake. Sockets are derived from one base pose per creature in
        `specs/creature_<entity>.lua`; all four reproduce byte for byte.
      - shipgen is retired for these four: `specs/ship_interceptor.lua`,
        `ship_lancer.lua`, `ship_hornet.lua` and `ship_bulwark.lua` are stubs
        that raise an error, so shipgen stops before writing (tested).
      - `flame` is kept, as a wake, because `tests/test_assets.lua` requires
        `interceptor.flame`.
- [x] Contract changes (entity and animation names unchanged; 5x8 hitbox,
      centred horizontally, so mirroring stays on the anchor):

| Entity | Frame (was) | Pivot (was) | Hitbox (was) |
|---|---|---|---|
| interceptor | 21x27 (23x19) | 10,9 (11,7) | 8,5 5x8 (9,3 5x8) |
| lancer | 19x34 (19x22) | 9,15 (9,8) | 7,11 5x8 (8,4 3x9) |
| hornet | 21x26 (25x15) | 10,5 (12,5) | 8,2 5x8 (10,2 5x6) |
| bulwark | 19x27 (25x19) | 9,10 (12,7) | 7,5 5x8 (9,3 7x9) |

      Frame counts and durations: idle 3 (now slower body waves), bank_left 2
      (70/90), dash_left 2 (67/103), flame 3. The other three creatures'
      hitboxes now match the simulation's 15x24 px, as the brief asked.
- [x] All 17 mutations at every stage composed on all four creatures in
      idle, bank_left and dash_left (scratch sheets that mirror
      `Sprites.attach`); every one lands on a sensible part of each body.
      Two still read off-theme: `thrusters` stages 2-3 (broad side
      membranes) read as wings on all four, and `twin_cannons` stage 3
      reads as horns on the Glass Medusa. Candidates for a mutation pass.
- [x] `.pxo` written for interceptor, lancer, hornet, bulwark and
      meat_chunks; all read back with identical grids and durations.
- [ ] The mutation spec (`specs/mutations.lua`) still lags `art/src` for the
      8 hand-drawn stage 2-3 sets (unchanged by this pass).

## Fixes after the creature pass (2026-11-28)
- [x] `mut_thrusters` stages 2-3: finlets along the flank (tuna-style),
      slanting in with the body, instead of broad membranes that read as
      wings. Frame 6x11, pivot (4,0) (was 9x7, (8,0)); stage 1 keeps its
      pixels relative to the pivot. Stage 3 is now 3 frames (140/110/140) of
      a ripple.
- [x] `mut_twin_cannons` stages 2-3: spitting maws (ivory needle teeth around
      an acid glow), with stage 3 wide and low, instead of tall tubes that read
      as horns on the Glass Medusa. Frame 8x8, pivot (5,7) (was 6x8, (4,7));
      stage 1 keeps its pixels relative to the pivot. Durations unchanged.
- [x] The Glass Medusa's spine sockets moved onto the bell flanks (body 2,3
      and 10,3; frame 6,4 and 14,4 at idle), so shoulder growths sit on the
      bell instead of rising above it.
- [x] `deflector`: a tall oval of chitin plates, 25x39 frame, pivot (12,19)
      (was a 23x23 circle, pivot (11,11)). The oval (21x35) encloses all four
      creatures at rest and lunging. `pulse` (3 frames) and `break`
      (4 frames) keep their names and durations. `specs/fx_deflector.lua` is
      stale (the fx helper only prints drafts, so it cannot overwrite).
- [x] Composed on all four creatures in idle, bank and dash; `.pxo` written
      for mut_thrusters, mut_twin_cannons, deflector and hornet.

## FX pass: blood and bone, no fire (2026-11-28)
User: "We need to get rid of assets that look like explosions or fire. It
should be clouds of blood and bone." Same entity names, animation names,
frame sizes, pivots, hitboxes and durations for every effect below.
- [x] `explosion_small`, `explosion_medium` and `explosion_large`
      (`burst`): blood clouds that bloom, curl and thin out, with bone
      chips, a tooth and a flesh scrap flung out and sinking. Dark reds only.
      `explosion_large` is not used by the game yet; it was restyled to match.
- [x] `hit_spark` (`spark`): a small spurt of blood.
- [x] `hurt_burst` (`burst`): the creature bursts into mint ichor, chitin
      shards and bone.
- [x] `muzzle_flash` (`flash`): a mint acid-spit puff breaking into bubbles.
- [x] `scrap_sparkle` (`sparkle`): a bite (jaws snap, then blood mist).
- [x] `warp_in` (`warp`): an ink cloud with bioluminescent specks.
- [x] `enemy_pellet` (`fly`): a venom glob with an ivory wet glint that
      keeps the hot/cool blink. `sniper_bolt` (`fly`, 4 headings): a barbed
      bone needle with a blood trail.
- [x] Cloud animations set `darkEdges` (blood and ink thin into the water at
      their edges). Checked on all three depth colours and in `scene.png`.
      `.pxo` written for all 10 entities.
- Not changed: `sniper_telegraph` (a dashed aim line) and `boss_orb` (still
  an energy orb; revisit with the bosses), plus the `deflector`.

## UI kit and text (groups 3 and 4, 2026-11-28)
The standard is in the "UI standard" and "Pixel fonts" sections of STYLE.md.
- [x] `ui_panel` 32x32, nineSlice 12: `panel`, `inset`.
- [x] `ui_button` 12x12, nineSlice 4: `normal`, `focus`, `disabled`.
- [x] `card_frames` restyled 24x24, nineSlice 9 (was 16x16, 6): `common`,
      `rare`, `epic`, `keystone` plus new `trophy` and `evolution`; the kind
      reads by shape.
- [x] `ui_focus` 11x9, pivot (10,4): `point` (loop 260/80/140).
- [x] `ui_bar` 12x7, three-slice (nineSlice left/right 4, top/bottom 0):
      `frame`, `fill_meat`, `fill_jaw`.
- [x] `ui_pips` 7x7: `empty`, `filled`, `next` (loop 300/200).
- [x] `logo` 181x33: `drip` (loop 700/500/600).
- [x] `font_pixel` +5 glyphs (`&[]|$`) via fontgen (old glyphs unchanged);
      new `font_pixel_small` (88 glyphs, mixed case, height 7, spacing 1) and
      `font_pixel_large` (62 glyphs, height 15, spacing 2).
- [x] Every nine-slice edge is asserted uniform by the generator. Checked
      stretched at 3x in a scratch mock-up. `.pxo` written for all 10.
- Note: long straight edges stay plain, because drawNineSlice stretches. If
  more gore is wanted along edges, either tile the edges or add stampable
  decals (blood splats, barnacles, tendrils) as a separate entity.

## Group 5: organic icons (2026-11-28)
- [x] `icons_upgrades` re-themed; same 14 names in the same order
      (rapid_fire Frenzied Glands, heavy_rounds Bone Spit, pierce Barbed
      Spines, twin_cannons Twin Maws, spread Spore Sacs, velocity Jet Gills,
      ricochet, hull_plating Chitinous Layer, deflector, evasive Ink Sac,
      thrusters Tail Muscle, magnet Blood Scent, salvager Gluttony,
      escort_drone).
- [x] New `icons_items` (anim `icons`), names = item ids in items.lua order:
      barbed_tongue, spore_pod, molt_husk, second_stomach, lure_light,
      blood_frenzy, gorge, ink_gland.
- [x] `icons_evolutions` restyled (skewer, spore_storm, living_carapace).
- [x] Old-ship pictures replaced: `hud_icons` `life` (the new Spitfin),
      `icons_hangar` (ships, armory, workshop, threat) and `icons_workshop`
      (all 8, organic subjects in a bone badge ring). Names unchanged.
- [x] Built with a scratch shape compositor (shaded discs, capsules and
      polygons plus accents; interior-only colours lifted on the rim).
      Critique: first drafts read as a lollipop, a sword, goggles, a
      watermelon, pancakes, a tree, a power button and crossed swords; all
      redrawn. `.pxo` written for the 6 entities.
- [ ] `icons_keystones` (overcharge, glass_cannon, chain_reaction) still use
      the old energy imagery: a lightning bolt, among others.

## Group 6: menu backdrops (2026-11-28)
- [x] `bg_title` 320x240, pivot (0,0), `drift` (3 frames, loop 900/700/800):
      a blood-covered reef with mutated creatures at the edges. The logo band
      and the panel area stay calm and dark (checked with the real logo,
      panel and text laid over it at 3x).
- [x] `bg_menu` 320x240, `still` (1 frame): the calm variant.
- [x] Deterministic generator `art/tool/drafting/bggen` (`title` / `menu`);
      reruns are byte-identical.
- [x] Preview tool: frames over 128x128 px in area get 1x strips instead of
      8x sheets (`art/tool/preview.lua`), so the backdrops build quickly.
- [x] `.pxo` written for both (0.9 MB and 0.3 MB; the writer stores frames
      uncompressed).
- [x] `icons_keystones` restyled in the organic icon standard (see the
      next section).

## Keystone icons (2026-11-28)
- [x] `icons_keystones` restyled; same entity, animation (`icons`), names,
      order, 16x16 frame and pivot (8,8). overcharge: a straining heart with
      veins running amber-hot; glass_cannon: a thin, cracked glassy sac
      holding a fierce acid core; chain_reaction: cysts on a sinew chain,
      the first bursting. No energy, lightning or machine imagery. Critique:
      glass_cannon first read as a ring holding a gem, so a crack now splits
      the wall and the core. `.pxo` written.

## Group 7a: bioluminescent palette (2026-11-28)
Direction: psychedelic bioluminescent enemies (research/bioluminescence-visuals.md).
- [x] 15 new colours (26 -> 41): glow (5), magenta (4), acid (3), ember (3).
      The prism comb-row ladder reuses existing colours (ember, amber_mid,
      amber, acid, glow, glow_mid, violet, magenta), so it adds none.
- [x] Checked with the tool's contrast rule (edge >= 2.3 vs BG): glow_deep
      1.3, magenta_dark 1.9 and ember_dark 1.6 are interior-only; all others
      are edge-safe. Every new colour is darker than ivory (glow_light lowered
      from #D2F8FF to #A8E6FF, magenta_light and ember_light softened, and acid
      has no light step), so player globs stay brightest.
- [x] Keys: j-n glow, F-I magenta, A-C acid, R-T ember (art/src/_key.lua).
- [x] Palette files regenerated (gpl, hex, 1x, swatch). Existing .pxo files
      keep the 26-colour project palette; regenerated ones carry 41.
- [x] STYLE.md: palette table, key list, and the "Bioluminescent enemies"
      colour-as-signal rules.

## Group 7b: bioluminescent enemies (2026-11-28)
Contract (with the code, commit 597d882): meta.faces = "up", `X_glow`
layers, meta.tentacles roots, `idle` as the pulse, hitboxes unchanged.
- [x] drone = Atolla-like medusa. 15x18 (was 15x15), pivot (7,7), hitbox
      3,3 9x9 unchanged. `idle` 5 frames (110/140/220/260/300 = 1.03 s;
      contraction in the first 250 ms), `idle_glow`, `flight` 4 frames
      (90/120/140/120), `flight_glow`. 5 tentacles from the rim (y 13,
      x 3,5,7,9,11; n 5-6, spacing 2, glow, width 1).
- [x] diver = Beroe-like comb jelly. 15x17 (was 15x15), pivot (7,7), hitbox
      3,3 9x9 unchanged. `idle` 5 frames (same timing as the drone),
      `idle_glow`, `windup` 3 frames (100/240/60 as before), `windup_glow`,
      `flight` 4 frames (80 each), `flight_glow`. 2 short filaments from the
      tail (y 16, x 5 and 9; n 4, spacing 2, glow, width 1).
- [x] Previewed with a scratch approximation of the code's additive glow and
      tentacles on all depth colours, next to the Spitfin and a player glob.
- [x] plated = Periphylla-like helmet jelly. 15x17 (was 15x13), pivot (7,6),
      hitbox 1,1 13x11 unchanged. `idle_intact`, `idle_cracked`,
      `idle_broken`: 5 frames each (was 2), 150/200/300/350/400 = 1.4 s, each
      with `_glow`. 6 tentacles from the rim (y 15, x 2-12 step 2; the middle
      two are width 2).
- [x] sniper = Malacosteus-like dragonfish. 15x28 (was 15x15), pivot (7,7),
      hitbox 3,3 9x9 unchanged; the ember organ is centred on the hitbox
      centre. `idle` 5 frames (150/200/250/250/250), `charge` 4
      (260/220/160/120, as before), `recoil` 2 (60/180, as before), each
      with `_glow`. A chin barbel from (7,10), n 5, spacing 2, glow, width 1.
- [x] mothership = siphonophore colony. 12x30 (was 24x10), pivot (6,14);
      hitbox rotated to 3,3 6x22 (was 0,2 22x6), centred on the colony's
      middle (6,14). `fly` 4 frames of 140 ms (was 3: 180/120/120) plus
      `fly_glow`. 3 tentacles from the stem's end (glow, glow, magenta).
- [x] meat_chunks redrawn for all five as pieces of the new creatures (same
      entity, animation names, 3 named static variants each, 9x9, pivot
      4,4); light kept to one to three pixels. The float and comb strip were
      toned down after the first render (they outshone the enemies).
- Stage B: adult and elder forms (`<type>_adult`, `<type>_elder`), same
  hitboxes, pivots and animation contracts as the base (STYLE.md
  "Adult and elder forms").
  - [x] drone_adult, drone_elder (15x18), diver_adult (15x17),
        diver_elder (15x20, grown 3 px down for the ember beads).
  - [x] plated_adult, plated_elder (15x17, all three damage states)
  - [x] sniper_adult, sniper_elder (15x28)
  - [x] mothership_adult, mothership_elder (12x30)
- [x] The Moray player creature (`moray`, 19x36, pivot 9,15, hitbox
      7,11 5x8), generated by creaturegen from `specs/creature_moray.lua`.
- [x] The Anglerfish (`anglerfish`, 21x27, pivot 10,12, hitbox 8,8 5x8),
      generated by creaturegen from `specs/creature_anglerfish.lua`.
- [x] The three bosses restyled to the bioluminescent direction (same
      frames, pivots, parts, mirrors, layers and part animation names), each
      part animation with a `_glow` twin. Their fxsrc specs are retired
      stubs; `art/src/boss_*.lua` is the master copy.
- [ ] Next, on the coordinator's word: the engine's boss glow pass (code).
- Creature restyle (bioluminescent, with `_glow` twins; contract and sockets
  unchanged; `creaturegen` bends a `glow` pose):
  - [x] interceptor (Spitfin)
  - [x] lancer (Harpoon Eel)
  - [x] moray, hornet (Glass Medusa), bulwark (Deepshell), anglerfish
- Pool expansion art (research/build-design.md):
  - [x] icons: 8 mutations (`icons_upgrades`), 17 trophies (`icons_items`),
        4 evolutions (`icons_evolutions`), appended to the existing sets
  - [x] mutation sprites, all eight with three stages: `mut_venom_glands`,
        `mut_razor_fins`, `mut_feeding_frenzy`, `mut_adrenal_core`,
        `mut_rupture_cysts`, `mut_plated_hide`, `mut_exposed_nerve`,
        `mut_lantern_bulb` (hand-drawn; not in the mutgen spec)
- [x] Title logo redesigned (2026-11-29): REEF REAPER as eroded reef rock on a
      shelf, coral up the right end, two drones and a comb jelly; 210x56,
      `drip` + `drip_glow`, 5 frames (STYLE.md "Title logo").
- [x] Phase 6 enemies (2026-11-29): `sporepuff` (idle, puff), `fry` and
      `parasite` (idle), each with `_glow`, facing up (STYLE.md roster).
- [x] Title card, third design (2026-11-29): REEF REAPER glowing mint in the
      throat of a closing maw, bone fangs, blood gums with a rainbow of
      photophores, an amber lure; 210x60, `drip` + `drip_glow`, 6 frames.
- [x] bg_title remade (2026-11-29): the blinking eyes replaced by soft
      bioluminescent life (tube-worm crowns, anemones, polyps, far jellies),
      calm zones for today's layout, a new `drift_glow`; bg_menu unchanged.
- [x] Title card, the lure (2026-11-29, the user's pick of three concepts):
      hand-drawn in Pixelorama (art/pxo/logo.pxo is the master); an Anglerfish
      dangles its lure over the word and the light pool moves with the swing;
      210x60, `drip` + `drip_glow`, 8 frames. Standing rule recorded in
      STYLE.md "How art is made": all art is drawn by hand in Pixelorama.
- [x] Title reef (bg_title, 2026-11-29): redrawn by hand in Pixelorama
      (art/pxo/bg_title.pxo is the master) in the 8fe559c design: flesh walls,
      flesh and bone coral, three tube worms, two anemones, polyps, a tentacle,
      two far jellies, snow; calm zones checked for the lure card, creature,
      panel, stats line and corner buttons. bggen `title` retired; bg_menu
      regenerates byte for byte.
- [x] Title card angler redrawn (2026-11-29, the user: "the angler fish part of
      the logo sucks and is very ugly"): three concepts (house style, lurker,
      no body); the lurker, a near-black silhouette lit only by its own lure
      (warm jaw rim and fangs, cool eyeshine and photophores). Hand-drawn in
      logo.pxo; letters, lure swing and light pool unchanged.
- [x] Item icons redrawn by hand (2026-11-29, the user: "I wanted to redo the
      icons for the items anyway"): `icons_items` now holds all 63 items (25
      former trophies, 17 former mutations, 16 phase-2 items, 5 shot types)
      in one hand-drawn family, after an 8-icon concept pass; `icons_evolutions`
      redrawn to match. icons_upgrades is now only a code fallback.
- [x] Familiars (2026-11-29): `remora`, `pilot_fish`, `bait_fish`,
      `cleaner_shrimp`, hand-drawn, facing up, `idle` + `idle_glow`, in the
      player's mint/ivory/amber so allies read apart from enemies.
- [x] Phase 5 (2026-11-29, "more sources of damage... pick three"): 41 new item
      icons appended to `icons_items` (104 in all), hand-drawn in the same
      family; four allies `hatchling`, `louse`, `anemone_sprout`, `halo_jelly`
      (idle + idle_glow, facing up). The .pxo reader now survives LOVE's
      inflate quirk on large Pixelorama saves.
- [x] Four weak phase-5 icons redrawn (2026-11-29): stinging_cells (a ring of
      pink nettle cells round the creature, no longer like caustic_burst),
      electric_organ (a glowing organ shocking three fish), predator_scent
      (Blood Scent: a blood drop giving off scent trails), vampire_squid (ear
      fins, eyes, a spiked cloak, ink).
- [x] Creature forms (2026-11-29): an adult (the Twilight, waves 5-8) and a
      leviathan (the Abyss, waves 9-12) for all six creatures:
      `interceptor`, `lancer`, `moray`, `hornet`, `bulwark` and `anglerfish`
      `_adult`/`_leviathan`, 12 in all, hand-drawn in Pixelorama over the base
      frames. Each keeps the base's frame, pivot, hitbox, animations, frame
      counts, pose and sockets; rules and a per-creature table are in
      STYLE.md "Creature forms". Checked in game at waves 1, 5 and 9: each
      form draws, bends on the swim rig, carries its mutations at the sockets
      and mirrors on right turns.
- [x] Keystone and evolution icons (2026-11-29): four keystones appended to
      `icons_items` (frames 105-108: undertow, living_jaw, thrall,
      meat_shield) and three evolutions to `icons_evolutions` (razor_wake,
      cascade_burst, nacre_bulwark), hand-drawn in Pixelorama in the icon
      family; every earlier frame is unchanged. The asset test (every item
      has its icon) passes again.
- [x] Harpoon shot (2026-11-29): `harpoon_shot`, the Harpoon Eel's thrown
      harpoon (every Eel dash ends by throwing it), hand-drawn in Pixelorama:
      15x15, `fly` with headings S, SSW, SW and WSW, in ivory, bone and
      mint. Checked through the game's own heading and draw path in eight
      directions.
- [x] Harpoon item icons (2026-11-29): `reel_line`, `twin_barbs`,
      `pinning_barb` and `blood_line` appended to `icons_items` (frames
      109-112), hand-drawn round the same bone harpoon and mint collar; every
      earlier frame is unchanged.
- [x] Meat chunks for the Phase 6 fish (2026-11-29, playtest: "some enemies
      are still using the old meat asset"): `sporepuff`, `fry` and
      `parasite` anims added to `meat_chunks`, three torn pieces each,
      hand-drawn in the same raw palette; the five existing anims are
      unchanged.
- [x] Lure-orb item icons (2026-11-29, "lots of ways to upgrade the
      orbitals"): `glow_swarm`, `venom_bulb`, `king_esca` and `storm_lure`
      appended to `icons_items` (frames 113-116), hand-drawn round the
      amber lure orb with its ivory core; every earlier frame is unchanged.
      `gravity_well` and `warding_lights` followed (frames 117-118) when the
      base lures' pull and shot-swallowing became items.
- [x] Card art (2026-11-29 onward, the user: every item gets its own
      illustrated card art): `card_art`, anim `art`, one 72x28 scene per
      item (drawn at 3x), hand-drawn in Pixelorama, in batches of about ten,
      most-offered first.
  - [x] Batch 1, the ten ungated commons: razor_fins, feeding_frenzy,
        barbed_tongue, lure_light, blood_frenzy, ink_gland, leech_barb,
        dying_breath, eel_coil, barracuda_fang (10 of 116).
  - [x] Batch 2, the next ten ungated commons: still_water, numbing_barbs,
        pilot_fish, cleaner_shrimp, blood_in_the_water, stinging_cells,
        scalding_wake, spined_hide, bone_shards, hatchlings (20 of 116).
  - [x] Batch 3, the next ten ungated commons: cuttle_decoy, detonating_roe,
        shrapnel_bones, rending_teeth, predators_eye, wounded_prey, ambush,
        close_quarters, bloodlust, momentum (30 of 118).
  - [x] Batch 4, the last four ungated commons and the first six gated
        ones: fat_reserves, quill_trail, slipstream, predator_scent,
        adrenal_core, spore_pod, puffer_gland, lamprey_mouth, red_tide_vial,
        serrated_tooth (40 of 118).
  - [x] Batch 5, the last gated commons: shock_reflex, reel_line,
        pinning_barb, glow_swarm, venom_bulb, warding_lights, seeker_barbs,
        rebound, ghostwater, eel_wave, orbit_eggs (51 of 118). Review
        touch-ups in the same commit: cleaner_shrimp, quill_trail and
        rending_teeth redrawn bigger and brighter.
  - [x] Batch 6, the first ten ungated rares: rapid_fire, heavy_rounds,
        velocity, hull_plating, evasive, thrusters, venom_glands,
        rupture_cysts, plated_hide, molt_husk (61 of 118).
  - [x] Batch 7, the next ten ungated rares: second_stomach, gorge,
        heart_of_the_eaten, hollow_bones, tapeworm, bitter_bile,
        burst_bladder, remora, bait_ball, death_roll (71 of 118). Review
        touch-ups in the same commit: ghostwater and hull_plating.
  - [x] Batch 8, the next ten ungated rares: electric_organ, flare_gland,
        leech_tendrils, jellyfish_halo, anemone, carrion_lice, giants_bane,
        last_stand, ink_mines, reef_heart (81 of 118).
  - [x] Batch 9, the last ungated rare and the first gated ones: siphon,
        pierce, spread, maddening_toxin, brood_sacs, arc_nerve, caustic_burst,
        thrashing_jaw, cold_light, corrosive_bile (91 of 118).
  - [x] Batch 10, the last gated rares and the first ungated epics:
        jaw_volley, bone_crusher, twin_jaw, twin_barbs, blood_line,
        storm_lure, gravity_well, exposed_nerve, lantern_bulb, pack_hunter
        (101 of 118).
  - [x] Batch 11, the last ungated epics and the first gated ones:
        death_bloom, leviathans_call, maelstrom, hydrothermal_vent,
        vampire_squid, twin_cannons, pearl_gullet, acid_jet, spine_burst,
        shock_coil (111 of 118).
  - [x] Batch 12, the last epics and the four keystones: roe_mortar,
        tongue_lash, king_esca, undertow, living_jaw, thrall, meat_shield (118
        of 118).
- [x] Card art, full detail (2026-11-30, the user: "Full detail"): every
      card scene redrawn at 216x84, shown 1:1, from its reference in
      `art/REFERENCES.md`. Sheets `card_hd_01`.., one per `card_art` batch,
      hand-drawn in Pixelorama (STYLE.md "Card art, full detail").
  - [x] Sheet 1 (`card_hd_01`, batch 1): razor_fins, feeding_frenzy,
        barbed_tongue, lure_light, blood_frenzy, ink_gland, leech_barb,
        dying_breath, eel_coil, barracuda_fang (10 of 118).
  - [x] Sheet 2 (`card_hd_02`, batch 2): still_water, numbing_barbs,
        pilot_fish, cleaner_shrimp, blood_in_the_water, stinging_cells,
        scalding_wake, spined_hide, bone_shards, hatchlings (20 of 118).
  - [x] Sheet 3 (`card_hd_03`, batch 3): cuttle_decoy, detonating_roe,
        shrapnel_bones, rending_teeth, predators_eye, wounded_prey, ambush,
        close_quarters, bloodlust, momentum (30 of 118). Review touch-up:
        ambush's wobbegong given a lighter rim.
  - [x] Sheet 4 (`card_hd_04`, batch 4): fat_reserves, quill_trail,
        slipstream, predator_scent, adrenal_core, spore_pod, puffer_gland,
        lamprey_mouth, red_tide_vial, serrated_tooth (40 of 118).
  - [x] Sheet 5 (`card_hd_05`, batch 5's first ten): shock_reflex,
        reel_line, pinning_barb, glow_swarm, venom_bulb, warding_lights,
        seeker_barbs, rebound, ghostwater, eel_wave (50 of 118; orbit_eggs
        goes on sheet 12).
  - [x] Sheet 6 (`card_hd_06`, batch 6): rapid_fire, heavy_rounds,
        velocity, hull_plating, evasive, thrusters, venom_glands,
        rupture_cysts, plated_hide, molt_husk (60 of 118).
  - [x] Sheet 7 (`card_hd_07`, batch 7): second_stomach, gorge,
        heart_of_the_eaten, hollow_bones, tapeworm, bitter_bile,
        burst_bladder, remora, bait_ball, death_roll (70 of 118).
  - [x] Sheet 8 (`card_hd_08`, batch 8): electric_organ, flare_gland,
        leech_tendrils, jellyfish_halo, anemone, carrion_lice, giants_bane,
        last_stand, ink_mines, reef_heart (80 of 118).
  - [x] Sheet 9 (`card_hd_09`, batch 9): siphon, pierce (fish spaced
        apart), spread, maddening_toxin, brood_sacs, arc_nerve,
        caustic_burst, thrashing_jaw, cold_light, corrosive_bile (clear
        see-through holes) (90 of 118).
  - [x] Sheet 10 (`card_hd_10`, batch 10): jaw_volley, bone_crusher,
        twin_jaw, twin_barbs, blood_line, storm_lure, gravity_well,
        exposed_nerve, lantern_bulb, pack_hunter (100 of 118).
  - [x] Sheet 11 (`card_hd_11`, batch 11): death_bloom, leviathans_call,
        maelstrom (a true spiral round a dark eye), hydrothermal_vent,
        vampire_squid, twin_cannons, pearl_gullet, acid_jet, spine_burst,
        shock_coil (110 of 118).
  - [x] Sheet 12 (`card_hd_12`, batch 12 plus orbit_eggs): roe_mortar,
        tongue_lash, king_esca, undertow (a wide U-turn in a current),
        living_jaw, thrall, meat_shield, orbit_eggs (118 of 118).
  - [x] Touch-ups: evasive's wipe ring (solid), remora clinging to the
        shark's belly, arc_nerve and brood_sacs filled out, cold_light's
        comb jelly lit, hydrothermal_vent's fish moved off the column.
- [x] Eel boss parts (QUEUE.md job 2, contract STYLE.md "Eel boss (rigged
      parts)"), hand-drawn in Pixelorama, layers body and glow.
  - [x] `boss_eel_head` (72x48, pivot 36,24; d3976e9): idle 2, rear 1,
        gape 2, bulge 1, stunned 1, plateless 1, each with `_glow`; anchors
        hinge, maw, neck per frame.
  - [x] Head polish (the owner's note: round and blobby, below the
        jellies' bar): redrawn as a long wedge skull tapering to a hooked
        snout, a bone helmet with raked crest spines whose front is a brow
        over a slit-pupil amber eye, fangs hung from the upper jaw (longest
        at the front), a gullet ring for the core and a translucent pleated
        pouch below the hinge. The maw anchor moved to (65, 34); rear lifts
        1 px, not 2.
  - [x] `boss_eel_jaw` (124x24): idle 2, tell 2, swing 2, lodged 1.
        `boss_eel_body` (30x30): link 2, coil 2, broken 1, thin 2.
        `boss_eel_lure` (20x20): idle 3, flash 2, dark 1.
        `boss_eel_innerjaw` (28x14): bite 2. `boss_eel_fx` (49x49): impact
        4, clap 3, ring 3 (a tile).
  - References: the gulper eel plate and a giant moray from Wikimedia
    Commons (REFERENCES.md `boss_eel_*`).
  - Lessons: count every long row: one row of the head's first pass came
    out a pixel short and left gaps at the lip, which the edge check found;
    a stray space in a grid shifts the rest of its row. One grid can draw
    several frames at once when each character is a pixel class and each
    frame's palette picks the classes it shows. A row of vertical rays read
    as windows on the jaw's membrane; scalloped lobes read as a frill.
    Radial strands with a rim read as a germ; strands trailing one way read
    as a lure on a tail.
- [x] Squid boss parts (QUEUE.md job 3, contract STYLE.md "Squid boss
      (rigged parts)"), hand-drawn in Pixelorama, layers body and glow.
  - [x] `boss_squid_body` (52x82, pivot 26,62: widened for the fins): idle
        2, flash, bands 5, blanch, jet, stunned, eye_open, eye_shut; a
        crimson mantle in a glow_dark rim, translucent fins, five
        chromatophore bands that flash red and white, the ink sac through
        the skin, one huge eye, the funnel. Sockets in `meta.anchors`.
  - [x] `boss_squid_arm` (18x18): link, tip, tell, strike, stump.
        `boss_squid_tentacle` (20x12): link, tell, strike, stump.
        `boss_squid_club` (22x22, its own sheet): club, spread.
  - [x] `boss_squid_bar` (60x24): tile 3, tip 3: a crimson arm side-on,
        suckers down, a streaked crest, chromatophores and twisted muscle
        folds; an ember chase runs out along the sucker rings.
        `boss_squid_ink` (40x56): churn 3, pop 4: a squid-shaped ink
        pseudomorph with a magenta false eye and luminous specks; it
        cracks, blows open into a torn ring, tears into puffs and wisps.
        `boss_squid_fx` (81x81): snap 4, club_hit 3.
  - Lessons (bar, ink, fx): lay a frame's rows out in a scratch file and
    check every width before drawing (three rows of the ink's first pass
    were a pixel long); a jump from a full mass to a thin ring loses the
    eye, so add a torn thick ring between; a tear cut from a list of
    positions landed inside the rim twice, so check notches by reading
    the pixels back; an ember chase on pale sucker rims barely shows when
    added flat, so it leans on the code's halo.
  - Lessons: two moves of the mantle's halves toward the middle (the
    second over the first) squeeze it cleanly for a breath or a jet; a
    row of plus-shaped spots reads as stitching or crosses, so drop the
    top or bottom dot of alternate spots and the band reads as a wavy
    stripe; a stepped oval leaves dark interior pixels on the edge at
    every step, so check the rim after drawing one.
- [ ] Plate-style pictures for the expansion and the borrowing cards
      (QUEUE.md jobs 4 and 5, 2026-12-01 onward): each card its own icon in
      `icons_items` and its own plate in `card_hd_13`.., one body part at a
      time (STYLE.md "Plate sheets for the expansion"); its `like =` or
      `art =` line in cards.lua removed once both exist.
  - [x] Job 5, Maw (14): lionfish_barbs, cone_dart, acid_drool,
        dissolving_spit, static_spit, photophore_spit, seeding_spit,
        cordyceps_bite, murk_spit, shroud_spit (`card_hd_13`),
        serrated_teeth, gutting_bite, pearl_spit, clam_lip (`card_hd_14`
        1-4); icons 119-132. Water and frame checked pixel for pixel
        against the approved plate; icons pass the edge rule.
  - [x] Job 4, Maw (6): caustic_spit, numbing_spit, mindrot, sepia_spit,
        nacre_throat, gastric_jaw (`card_hd_14` 5-10); icons 133-138; their
        `art =` lines removed from cards.lua. Gems recoloured by family;
        the prey is the round-2 fish copied from clam_lip's plate (mirrored
        and its eye turned acid for mindrot).
  - [x] Copied fish redrawn (2026-12-01): a measurement (each plate's
        glow-ramp fish pixels matched against every other plate at every
        offset, straight and mirrored) found clam_lip's fish 87% the style
        frame's round-2 fish and mindrot's 95% clam_lip's, mirrored. Both
        are now drawn fresh by hand in Pixelorama: clam_lip a long,
        wide-eyed fish drawn in toward the clam's gape; mindrot a hunched,
        acid-eyed fish with a mould tuft on its back where the brain's
        thread lands, its jaws open on its schoolmate. The same measure
        finds the round-2 fish copied (86-98%) on most of sheet 13, the
        rest of sheet 14 and sheet 15 frames 1-3 (QUEUE.md job 12).
  - [x] Job 12, sheet 13's prey redrawn (2026-12-02): every fish drawn
        fresh by hand in Pixelorama on the atmosphere layer, the card's
        marks on it redrawn with it (barbs and poison, the dart's venom
        veins, the puddle's bites, the bored tunnel and five pits, frost
        and static, the amber flash, spore stalks, fungal lesions and the
        bite, the ink drape). Measured (each fish against every other on
        sheets 13-16, straight, mirrored, flipped and turned, fish pixels
        only on both sides): before 0.64-1.00, after 0.24-0.41. The same
        measure found sheet 15 4-10 and sheet 16 1-3, 5-7 sharing a second
        copied fish (QUEUE.md job 12).
  - [x] Job 12, sheet 14's prey redrawn (2026-12-02): serrated_teeth,
        gutting_bite, pearl_spit, caustic_spit, numbing_spit, sepia_spit,
        nacre_throat, gastric_jaw, each a different kind (barracuda,
        triggerfish, pompano, surgeonfish, squirrelfish, parrotfish,
        archerfish, tuna). Before 1.00, after 0.35-0.59.
  - [x] Job 12, sheet 15's prey redrawn (2026-12-02): all ten (John
        Dory, butterflyfish, porcupinefish, mahi-mahi, flying fish, cod,
        snapper, sailfish, remora, sardine). Before 0.68-1.00, after
        0.28-0.53.
  - [x] Job 12 done (2026-12-02): sheet 16 frames 1-3 and 5-7 (anthias,
        Moorish idol, lizardfish, mullet, trevally, bigeye). Every fish on
        sheets 13-16 now measures 0.26-0.59 against every other.
  - Lessons (job 12): tails built the same way (two 1:1 diagonal lobes)
    make two fresh fish measure alike, worst on a small fragment; vary
    the tail (crescent, lyre, lunate, deep fork) with the fish. Two barbs drawn at one slope line up into a single
    stick through the fish (give each its own angle and length); a
    belly-up fish with matching fins above and below reads as swimming
    until its pale belly is on top; a fish behind a ring reads when its
    eye shows in the hole.
  - Lessons (job 4, Maw): a clean ball reads as another card's glob, so
    give each emblem its own verb (drips etching the rim, a spray, a
    thread); a closed inner whorl with a lit centre reads as an eye, an open
    spiral reads as a shell; two lit organs either side of a pair of eyes
    can read as a skull, so give a ray its pelvic fins and tail; a jaw drawn
    closed reads as a clamp, a wide V gape reads as a bite; icon rims must
    pass the edge rule, so the dark steps stay inside.
  - [x] Job 4, Spine (3): sporing_glow, tidal_glow, nettle_burst
        (`card_hd_15` 1-3, a new sheet copied from card_hd_14's master with
        its scenes cleared); icons 139-141; `art =` lines removed. The
        emblems are smaller and plainer than the Maw's: a polish pass
        could enlarge the lure and its glow.
  - [x] Job 5, Spine, first seven: venom_streamers, venom_darts,
        acid_lance, bursting_globs, static_wake, flash_bulbs, seeking_spit
        (`card_hd_15` 4-10); icons 142-148; `like =` lines removed. Gems
        redrawn per family through the MCP; every prey fish drawn by hand
        on its own plate (none copied or mirrored). Reviewed in the real
        card window, wide and narrow.
  - [x] Job 5, Spine, the other seven (`card_hd_16` 1-7): budding_globs,
        siphon_spout, ink_lines, bloodhound, lamprey_globs, heavy_pearls,
        orbit_pearls; icons 149-155; `like =` lines removed.
  - [x] (Paused for QUEUE.md job 10, the enemy lighting; done 2026-12-01,
        all eight fish, so the cards resume here.)
  - [x] Job 4, Fins, first: barbed_fins (`card_hd_16` 8; icon 156; `art =`
        removed): a violet membrane fanned on four bone rays from a root on
        the dish's rim, scalloped and lit along its upper edges, ray
        streaks between, barbed ivory tips over the rim; the longest spine
        runs free of the membrane and skewers a fish drawn fresh for the
        plate, violet venom spreading in its flank. Gems VENOM.
  - [x] Job 4, Fins, next two (2026-12-02): acid_wake (`card_hd_16` 9;
        icon 157): a mint fin knifing through the dish like a fin cutting
        the surface, its acid wake curling back over the rim and along the
        seabed; a moon wrasse (lunate tail, long low dorsal) swims in it,
        pitted where the acid laps its belly. Gems ACID. glow_decoy
        (`card_hd_16` 10; icon 158): a decoy fish of amber light in the
        dish, flashing in eight rays; a grouper lunging at it, frozen with
        its jaws open, frost crackle over it. Gems LIGHT. `art =` lines
        removed. Fish measure 0.31 and 0.25 against every other plate.
  - [x] Job 4, Fins, done (2026-12-02; a new `card_hd_17` 1-4, icons
        159-162; `art =` removed): charged_fins (violet fin on amber-charged
        rays, arcs into a frozen angelfish; gems LIGHT), spore_puff (a warty
        puffball puffing acid spores that hunt a cowfish; SPORE), roe_drop
        (a green roe cluster bursting, eggs flung at a goby; SPORE),
        slip_skin (a slick violet flank splitting a catfish's magenta shot;
        INK). Fish measure 0.26-0.38 against every other plate.
  - [x] Job 5, Fins, first four (2026-12-02; `card_hd_17` 5-8, icons
        163-166; `like =` removed): nettle_wake (a spiny violet stinging burr,
        smaller burrs strewn along the dash path to a poisoned damselfish;
        VENOM), venom_flare (a violet venom splat whose flare ring reaches a
        banded batfish; VENOM), jet_spray (a veined acid gland jetting spray
        from its lip onto a pitted filefish; ACID), melting_fins (a mint fin
        holed and dripping acid, a flounder with a fizzing bite; ACID). Fish
        measure 0.31-0.37 against every other plate.
  - [x] Job 5, Fins, spark_trail and storm_dash (2026-12-02; `card_hd_17`
        9-10, icons 167-168; `like =` removed): a crackling amber spark with
        sparks along the dash path to a halfbeak frozen in frost crackle; a
        forked bolt bursting in the dish, arcs leaping to a mackerel, a
        silverside and a sprat (LIGHT). Fish 0.31-0.44. Sheet 17 is full.
  - [x] Job 5, Fins, seed_pod ... phantom_fins (2026-12-02; a new
        `card_hd_18` 1-4, icons 169-172; `like =` removed): a skate egg case
        glowing in the dish, torn where a mint hatchling burst out to bite a
        tarpon (SPORE); a fangtooth jaw furred with glowing mould, a spawning
        salmon bursting into spores (SPORE); an ink cloud streaming over the
        rim, a snook in it firing on its schoolmate (INK); a ghost fin two
        magenta shots pass through, fired by a tripletail (INK). Fish
        measure 0.31-0.36 against every other plate.
  - [x] Job 5, Fins, hunters_lunge and tearing_fins (2026-12-02;
        `card_hd_18` 5-6, icons 173-174; `like =` removed): a blood-red
        lunate tail kicking in the dish, fed by a blood ribbon from a bite in
        a wounded rockfish (BLOOD); a blood-red fin fanned on five
        claw-tipped rays, a hogfish torn by two bleeding gashes (BLOOD). Fish
        measure 0.41 and 0.43.
  - [x] Job 5, Fins, pearl_bite and coral_wake (2026-12-02; `card_hd_18`
        7-8, icons 175-176; `like =` removed): a glossy tiger cowrie whose
        toothed aperture, prised open at the front, clamps a fleeing
        sweetlips' tail (SHELL); a line of bleached staghorn coral along the
        dash path, a rabbitfish's magenta shots shattering on it (SHELL).
        Fish measure 0.15 and 0.26; sheet 18's others stay at 0.43 or under.
  - [x] Job 5, Gills, urchin and pufferfish (2026-12-02; `card_hd_18` 9-10,
        icons 177-178; `like =` removed): a long-spined violet sea urchin on
        a fading dotted orbit round the dish, pricking a goatfish (VENOM); an
        inflated pufferfish puffing arcs of poison mist onto a jackknife fish
        (VENOM). Fish measure 0.29 and 0.21; sheet 18 is full.
  - [x] Job 5, Gills, acid_mist and sea_cucumber (2026-12-02; a new
        `card_hd_19` 1-2, its gems redrawn for all ten frames; icons
        179-180; `like =` removed): a mint acid cloud billowing out of the
        dish round a pitted bonefish (ACID); an arched, warty sea cucumber
        spewing acid from its rear onto a school of glassy sweepers sinking
        into an acid pool (ACID). Fish measure 0.36 and 0.39.
  - [x] Job 5, Gills, firefly_squid and light_ring (2026-12-02;
        `card_hd_19` 3-4, icons 181-182; `like =` removed): a red firefly
        squid with blazing arm-tip lights zapping a hawkfish (LIGHT); a
        glowing comb ring tilted round the dish holding a cobia that swims
        through its end (LIGHT). Fish measure 0.33 and 0.40.
  - [x] Job 5, Gills, polyp_ring and egg_clutch (2026-12-02; `card_hd_19`
        5-6, icons 183-184; `like =` removed): four glowing acid polyps
        standing round the dish's ring, the lower-left one bursting into two
        spores where a sheepshead noses it (SPORE); three glassy eggs with
        curled embryos and amber yolks on an orbit round the dish, the
        hatchling of the cracked one biting a sculpin's snout (SPORE). Fish
        measure 0.37 and 0.33.
  - [x] Job 5, Gills, ink_halo and sea_hare (2026-12-02; `card_hd_19` 7-8,
        icons 185-186; `like =` removed): a halo of ink billowing round the
        porthole, a unicornfish in its reach darkened, its eye magenta,
        firing on its schoolmate (INK); a spotted sea hare in the dish, ink
        rising from between its parapodia into a lit cloud over the rim
        where a red drum's shots smear out (INK). Fish measure 0.32, 0.42
        and 0.37.
  - [x] Job 5, Gills, lampreys and cookiecutter (2026-12-02; `card_hd_19`
        9-10, icons 187-188; `like =` removed): two grey lampreys clamped
        on a sturgeon, the blood they drain streaming back over the rim into
        the dish (BLOOD); a pale cookiecutter shark, its tail across the
        ring and a wake circling the dish, the plug it bit out of an opah in
        its lips (BLOOD). Fish measure 0.36 and 0.36. Sheet 19 is full.
  - [x] Job 5's last Gills and job 4's Gills (2026-12-02; a new
        `card_hd_20` 1-5, its gems redrawn for all ten frames; icons
        189-193; `like =` and `art =` removed): a lustrous pearl on the rim
        swallowing a lookdown's shot, its orbit trailing round the dish
        (SHELL); a sea turtle across the rim taking a viperfish's shot on its
        shell (SHELL); two glassy acid bubbles on the rim and a third popping
        on a spiny dogfish's head (ACID); a sheer ink band circling the dish,
        a sea robin's shot bunching up inside it (INK); an ink double of the
        porthole beside it, a porkfish's shot arcing over the real one into
        it (INK). Fish measure 0.37-0.43. The Gills are done.
  - [ ] Eyes, Belly, Hide, Heart, Crest (jobs 5 and 4 each), and the shop's
        Crest cards (`CREST_SHOP`, from `card_hd_20` frame 6); the Crest's
        keystones take the action style, no plate.
  - Lessons (sheet 20): a veil drawn as vertical folds over the porthole
    reads as a fence or bars; a band of ink circling the dish (glow_dark
    body, glow_deep streaks, holes, a lit top edge, a frayed underside)
    reads as a sheer ring, and a shot's afterimages wide apart outside it and
    bunched inside it read as slowing. A dark double of the porthole hidden
    behind the real one does not read; beside it, drawn as the same ring
    (plates, recess, lit floor) in deep blues with ink wisps, it reads as an
    ink twin, and a shot arcing over the real porthole into it says "aims at
    it". A turtle shell tiled in equal square scutes reads as a waffle;
    staggered hex scutes under one dome gradient, amber flecks and a blue rim
    light read as a carapace. Bubbles drawn as 1 px rings vanish at 1:1: a
    2 px rim (lit outer step, dark inner step), a highlight crescent and a
    tinted lower-inner crescent read as glassy bubbles. A pearl in haze
    reads as a steel ball; bone_warm over most of it, an ivory highlight, a
    slate core shadow and a pink and blue orient rim read as a pearl. A
    glow_deep fish body drops a fish's similarity (only its lit steps are
    measured) but sinks into the water at 1:1: give it a glow_mid body and
    glow edges instead. Icons: interior holes count as background, so a
    ring icon's inner edge needs edge-safe steps too (no slate, mint_deep or
    glow_deep beside a hole).
  - [x] Job 13, the grafts' first plate (2026-12-02; a new `card_hd_21`
        frame 1, icon 194; `art =` set): graft_moray_bell, the Moray
        across the dish biting a tilefish's tail, three barnacles on its
        flank. Fish 0.40.
  - [x] Job 13, plates 2-3 (2026-12-02; `card_hd_21` frames 2-3, icons
        195-196): graft_glass_medusa_bell (the Medusa under a second violet
        glass bell, a herring's shot bursting on it) and
        graft_spitfin_tentacle (the Spitfin's tentacle tongue crackling on
        a bluefish). Fish 0.44 and 0.42.
  - [x] Job 13, plate 4 (2026-12-02; `card_hd_21` frame 4, icon 197):
        graft_spitfin_bell (the Spitfin under a cracked ink-blue bell, ink
        jetting round a trumpetfish). Fish 0.44. Weak read: the fish in the
        ink is thin and dim at 1:1.
  - [x] Job 13, plate 5 (2026-12-02; `card_hd_21` frame 5, icon 198):
        graft_harpoon_eel_bell (the Harpoon Eel hooded by a murk bell, a
        murk tendril reaching a boarfish). Fish 0.39. Weak read: the bell
        on the eel's head reads as a helmet more than a bell.
  - [x] Job 13, plates 6-7 (2026-12-02; `card_hd_21` frames 6-7, icons
        199-200): graft_glass_medusa_tentacle (the Medusa's long tentacle
        lashed through a triggerfish) and graft_deepshell_tentacle (the
        Deepshell's tail tentacle swallowing a parrotfish's shot). Fish
        0.40 and 0.44.
  - [x] Job 13, plates 8-9 (2026-12-02; `card_hd_21` frames 8-9, icons
        201-202): graft_spitfin_lantern (the Queen's lantern blazing on the
        Spitfin's crest, overcharged globs freezing a squirrelfish) and
        graft_anglerfish_tentacle (the Anglerfish's tail tentacle seeding a
        John Dory with spore pods). Fish 0.35 and 0.44. Weak read: at 1:1
        the Spitfin's long body still leans toward a torpedo.
  - [x] Job 13, plate 10 (2026-12-02; `card_hd_21` frame 10, its gems
        redrawn LIGHT; icon 203): graft_anglerfish_lantern (twin lights on
        the Anglerfish's crest, a Moorish idol frozen by their pulse). Fish
        0.30. Sheet 21 is full. Weak read: nothing draws the pulse reaching
        the idol; only its frost and static say it was struck.
  - [x] Job 13, plates 11-12 (2026-12-02; a new `card_hd_22` frames 1-2,
        its gems redrawn for all eight plates; icons 204-205):
        graft_harpoon_eel_tentacle (the Eel's tail rising into the Queen's
        tentacle, which arcs over its back and lashes down far ahead into
        a mahi-mahi, blood billowing up) and graft_moray_tentacle (the
        Moray's Jaw shot from its gape on the tentacle, clamped on a red
        snapper's back, blood streaming off it). Fish 0.45 and 0.53. Weak
        reads: the Jaw is small at 1:1 and reads as a bone clip; the
        Moray's long body still leans toward a plank; the snapper's 0.53
        is high (it matches the mahi beside it, both plain glow steps).
  - [x] Job 13, plates 13-16 (2026-12-02; `card_hd_22` frames 3-6; their
        icons and `art =` follow): graft_harpoon_eel_lantern (the burst at
        the harpoon's tip, its doubled ring swept past a frozen pompano),
        graft_moray_lantern (the Jaw springing back from a frozen
        stargazer), graft_glass_medusa_lantern (the lantern as the
        medusa's heart, its tentacles stinging a butterflyfish) and
        graft_deepshell_lantern (auger shells, one bored through a giant
        trevally). Fish 0.36, 0.31, 0.42 and 0.33. Weak reads: the burst's
        ring can read as a bubble round the pompano; at 1:1 the stargazer's
        head is a block and the Jaw a small skull; the isopod's seams are
        still nearly upright; the shells read as darts more than shells.
  - [x] Job 13, plates 17-18 (2026-12-02; `card_hd_22` frames 7-8; all 18
        plates drawn): graft_deepshell_bell (a nacre bell over the
        Deepshell's back, a scorpionfish's shot bursting on it) and
        graft_anglerfish_bell (a bell of glass rimmed in light over the
        Anglerfish's back and tail, a mola's shot bursting on it). Fish
        0.41 and 0.33. Weak reads: both bells can read as glass cloches
        over the creature; the mola's dorsal tip and the anglerfish bell's
        crown sit in the label band's dimmed rows.
  - [x] Job 13, the last six icons (2026-12-02; `icons_items` frames
        206-211; their `art =` set): the four lanterns (the creature's head
        or bell with the Queen's bulb blazing over it; a burst star at the
        Eel's harpoon, a spark by the Moray's gape, a pearl shell by the
        Deepshell), the Deepshell under a pearl dome with pearl-beaded
        tentacles, and the Anglerfish's gape beside a flared bell of light.
        All 18 plates and icons are done. Weak read: at 16 px the two
        bells read as domes over the creature, like the earlier bell
        icons.
  - Lessons (plates 17-18): a low wide dome over a long body with a
    straight margin reads as a lid (a cake cover, a car); a taller bell
    whose margin swings low at the sides over the flanks, lappets and
    beaded tentacles hanging, reads as a bell grown over it. A bell the
    same violet as the body, sitting on a round fish's back with a
    straight brim, reads as a cap; one of pale glass rimmed in light,
    flaring to its margin and clear of the face, reads as a bell. A big
    plain prey fish (the mola) matches every smaller one: 0.47-0.50
    against the butterflyfish until its flat glow areas were broken (a
    dark back, a pale belly, skin patches) and the butterflyfish's stripes
    turned dark; then 0.43. Check a frame's layers against its typed
    grids after drawing: copying long rows into draw_pixels by hand once
    slipped five pixels along a row and once dropped a pixel.
  - Lessons (plates 13-16): a Jaw clamped on a fish's back with straight
    fangs evenly spaced reads as a cage or a helmet; flying free between
    the fish and the Moray, gape open, hinge lit, an amber path arcing back
    from punctures in the back, it reads as the Jaw springing back. A moray
    body 13-19 px deep reads as a grouper or a leaf; 15 at the head
    tapering to 9 mid-body and 5 at the tail, on a wave, reads as an eel.
    A jelly bell with a flat underside and comb rows as upright dotted
    lines reads as a helmet or a domed building with a lamp on top; a
    round bell whose margin hangs lower at its sides than under its
    middle, the lantern inside its crown and the dish's ring drawn through
    the glass in violet_dark, reads as a jelly with a glowing heart. A
    butterflyfish's false eyespot by the tail turns it round at 1:1; leave
    it out. Frost drawn as short upright pairs reads as letters; jag it. A
    burst's ring round the prey reads as a bubble until dotted rays lead
    out to it from the core. A shell's path drawn solid through the fish
    reads as a beam; dotted, brighter at the entry and exit, it reads as a
    bore. A rhombic fish measures near the lookdown (0.45) until it is
    shaded round: lit upper front, darker lower rear (0.42).
  - Lessons (plates 11-12): a tentacle arc four pixels thick with a flat
    violet_deep body and a violet top edge reads as a handle; five pixels
    (violet top, two violet_dark rows, two violet_deep) with coral beads
    on its middle every 8-9 px, a rounder top and the tail rising into it
    reads as a tentacle grown from the tail. A blood plume drawn in the
    atmosphere hides behind the plate's arm; in the emblem layer it shows,
    and sitting flush on the fish's back it reads as a crest: raise it on
    a narrow neck and open it in billows of three sizes. A long blood
    ribbon from the wound straight back toward the attacker reads as a
    beam. An eel body filled with panel reads as a hollow tube of rim
    lines; violet_deep mottled with panel and violet_dark pairs reads as a
    body, and jaws filled the same way stop the gape reading as a fork.
    A jaw drawn as two mandibles on a solid hinge bar round the fish reads
    as a box or a helmet with a grill; a small clamp on the back (an
    upper mandible over the dorsal base, the lower inside the flank,
    hooked tips, three teeth down and two up) reads as a bite.
  - Lessons (plate 10): pulse arcs of a large radius drawn across the
    water come out nearly straight and read as rain streaks; two close
    dotted rings round the lights read as pulses. A fish banded in flat
    glow_deep and glow steps measured 0.48 against a deep, thin fish
    (only its lit steps count); shading each pale band round (glow_light
    left, glow, glow_mid right) brought it to 0.30. In an icon, a small
    gape of three teeth over voids reads as a face; a gape the full
    height of the head with alternating fangs reads as a mouth.
  - Lessons (plates 8-9): a long violet body with a hard two-tone split,
    a straight gut stripe and three boxed eyes in a row reads as a
    submarine with portholes; a deep head with a hump tapering to the
    stalk, a blotchy split and small eyes in a curve read as a fish. A
    paddle tail filled in alternating pixels reads as a checkered flag;
    rays alternating with membrane rows read as a fan. A lantern stalk in
    violet_dark vanishes over the dish's ring; light its top edge. A fish's
    eyespot drawn as a void disc reads as a hole or a second eye; a pale
    ring round a dark core with one void pixel reads as a spot. In an icon,
    four panel pixels in a plus read as a cross; scatter the warts.
  - Lessons (plates 6-7): a medusa's strands waving half a period apart
    interlock into a net or a chain-link fence at 1:1; strands waving in
    step (or a quarter period apart, four pixels between them) read as
    tentacles. Iridescent plates scattered over a glass bell read as
    confetti; set on four curved meridians, alternating with violet_dark,
    they read as comb rows. An isopod with even vertical seams reads as a
    barrel: drop the head below the first plate with a notch, give it one
    big compound eye ringed in panel, and slant the seams back toward the
    belly. A swallowed shot drawn as a bright magenta orb in the tentacle
    reads as a lamp; a violet glass rim round a smaller glob with one
    light pixel reads as something inside.
  - Lessons (graft_moray_bell): barnacles drawn as tall cones on the back
    read as teeth or spikes; set on the flank as round rosettes (a bone
    ring lit upper left, a dark opening holding violet glass, a seam or two)
    they read as barnacles on the body. Single violet_dark pixels scattered
    for mottling read as stars on the dark body; pair them into blotches.
    A gaping jaw needs its lips lit (mint_mid) and fangs two or three
    pixels long (haze root, ivory tip), or it reads as a dark wedge.
  - Lessons (plates 2-3): a second bell drawn as a thin outline round the
    medusa reads as a box, and as a dome the size of the porthole it reads
    as the porthole's lining; filled with violet_deep glass (a lit violet
    band upper left, glow_dark on the shadow side, dotted canals) it reads
    as a bell, with the medusa seen through it. A shot drawn as a long
    streak reads as a beam; a glob with a few specks of trail reads as a
    shot. Two slim fish with the same rows of glow, glow_light and
    glow_mid measure alike (a herring 0.48 against a bluefish); a two-row
    glow_mid back and scale dots on the flank brought it to 0.44. A glowing
    maw drawn as a solid oval reads as a lamp; ring it with void and
    alternate the side teeth with dark gaps.
  - Lessons (plate 4): an ink cloud in glow_dark with a glow_mid crest
    swallows a glow_mid fish; a glow_deep body with a glow_dark crest and
    panel holes keeps the fish readable inside it. Round panel blotches in
    a glass dome read as eyes (a face); thin diagonal streaks read as ink
    swirling.
  - Lessons (plate 5): a small deep-bodied fish in plain glow steps (a
    glow back, a glow_light belly) measured 0.53-0.63 against the deep
    fish already drawn; vertical bars two pixels wide down its flank
    brought it to 0.39. Murk drawn in rule and slate vanishes in the
    water; a violet tendril (violet lit crest, violet_deep body, slate
    underside) reads. Pixelorama can finish writing a save a moment after
    save_project returns: wait a second before `--from-pxo`, or the
    import reads the old file.
  - Lessons (the Crest cards, a first sketch of wasp_crest, not drawn in the
    master): a crest fanned from the dish's upper-left rim over the left arm
    has only rows 28-40 between the label band and the arm, so its rays come
    out short and the fan squashes into a lump (banded, it reads as grapes);
    the flash's reach drawn as a thin arc through the prey reads as a whip.
    Give the crest room: a fan standing in front of the dish (a frill or
    collar round the porthole, rays radiating from behind it), or a tall
    crest beside it; show the reach as the mark spreading over the fish
    (blotches, a burst ring round the fish itself), not a line across it.
  - Lessons (lampreys, cookiecutter): grey bodies in slate and steel sink
    into the water and the frame's bone at 1:1; a cookiecutter read once its
    body went steel and haze with a dark collar, a glowing belly and a huge
    amber eye. A wake of slate dots over the ring vanishes (same value);
    glow-blue dots show. Lampreys read by their pores, eye and toothed disc,
    but stay small; a lamprey icon's slate pixel on its edge fails the edge
    rule.
  - Lessons (ink_halo, sea_hare): an ink cloud with a lit outline all round
    and a flat panel or void body reads as a cartoon cloud or a hole; shade
    each billow from a lit crest through glow_dark and glow_deep into panel
    and void in its lower-right folds, and leave the far edges unlined.
    Billows of one size in a row read as a chain. A schoolmate drawn in the
    same bright body steps as other fish matched them at 0.47 (small fish
    match easily): a glow-deep body with one bright stripe brought it to
    0.42. A long fish with straight top and bottom edges and a pale belly
    band reads as a submarine; arch the back and pinch the stalk. A sea
    hare reads by its two rolled rhinophores standing up like ears; its
    parapodia as a wavy hump with a dark opening that the ink rises from.
  - Lessons (polyp_ring, egg_clutch): a polyp lying on its side reads as a
    squid, a torch or a trumpet; standing upright (a column under a fountain
    of tentacles that droop at the edges) it reads as a polyp, so the ring's
    four stand up from it, small at the back and tall in front, which also
    gives the ring depth. A flat-filled cone column reads as a horn: a
    glassy column (dark core, lit left edge, one glowing spore inside) reads
    as a living thing, but two bright blobs in it read as a face. An egg with
    a large embryo eye reads as an eyeball; a small eye on a curled mint body
    over an amber yolk reads as an egg with a baby in it. A hatchling with its
    yolk sac still under it ties it to the eggs.
  - Lessons (acid_mist, sea_cucumber): a mist drawn as solid bright billows
    with tongues reads as a green hand or claw; thin ribbons from a pool read
    as tentacles or vines; separate round puffs read as eggs or grapes, and a
    grid of equal puffs as scales or lily pads. One merged mass with a
    scalloped lit crest, a dark body and an underside breaking into streaks
    reads as a cloud; a bright disc inside it reads as an eye (backlight its
    far edge instead). A smooth amber tube reads as a carrot or a lit cigar,
    and a pale fan at its end as sparks: an arched, dark leathery body with
    lit warts and papillae reads as a sea cucumber. A continuous jet reads as
    a hose; break it into globs where it falls. A 2 px ring of light reads
    as a thin wire at 1:1; an amber_mid halo either side and comb-plate
    ticks through it make it a glowing band, and a tilted ellipse that passes
    behind the porthole above and in front below reads as a ring round it,
    not a second porthole.
  - Lessons (urchin, pufferfish): a large urchin test (19 px) shaded as a
    sphere carries 1 px spines without reading as a star; the orbit trail
    has to run where there is water (over the dish, not under it at the
    plate's edge), and even then it is faint at 1:1. Re-measure the whole
    set after each new fish: a big glow_dark-bodied goatfish matched three
    older fragments at 0.59-0.62, and a glow_deep body (not a measured step)
    with bright stripes fixed it; a glow_mid-bodied jackknife matched the
    rabbitfish at 0.62 until its body went glow_light, as the real fish is
    white.
  - Lessons (pearl_bite, coral_wake): a cowrie drawn as a long flat-topped
    dome tapering to a snout reads as a creature's head or a loaf; an
    elliptical dome stepped bone_warm to haze to steel, an ivory gloss window
    with a dark reflection line under it and a toothed zipper along the base
    reads as a glossy shell. Flat bone_warm with small spots reads as bread.
    Staghorn drawn as 2 px twigs reads as a comb or a row of Y's; 4 px
    branches lit on the left, tapering arms and corallite nubs on both edges
    read as coral. A big fish (500+ glow pixels) with every glow step mixed
    through it is a match for every smaller fish (0.48-0.56): a body in one
    step the others barely use (a glow body with glow_deep stripes) brought
    them all back under 0.45. Save the master before plateround (it
    flattens the saved file), and check typed rows' widths before drawing:
    two extra characters shifted an eye and snout.
  - Lessons (hunters_lunge, tearing_fins): a lone crescent with a straight
    line meeting its middle reads as a bow and arrow; a thick stalk that
    widens toward the body, with finlets above and below and a pale keel,
    makes it a tuna's tail. A long curved blade with teeth along its top
    and lobes under it reads as a shrimp (spines and legs), and without
    the lobes as a leaf: a fan of rays from one root reads as a fin at
    once. Two fish built the same way (a lit second row, a scale lattice
    every 4 px) measured 0.49 against each other; a dark second row, no
    lattice and a few pale spots brought it to 0.43.
  - Lessons (seed_pod ... phantom_fins): a glowing pod drawn as a bright
    window inside a rim reads as a framed box or a phone, and long straight
    corner tendrils hang it in the porthole like wires; a skate egg case
    reads when its body is dark leather, the glow only in its middle, and
    its four horns short, tapering and curved. Two straight ridge lines
    inside a case read as a panel frame. Ink drawn as round billows each
    with a full lit rim reads as black bubbles or roe: light only the
    upper-left crests, fade the far edges into `panel`, put a faint vortex
    inside and light the water behind its far side so the smoke
    silhouettes. A fin drawn as outline and rays alone reads as a wire
    kite; a glow-deep membrane in the dish (left out over the stone) makes
    it a translucent ghost fin. A jaw's lower bar in the frame's cool
    steps sinks into the ring: give it `bone_warm` on top. A tail built as
    1 px lines reads as whiskers: fill the lobes 3-5 px wide. Draw rows
    sent to `draw_pixels` with no spaces in them (a space shifts the rest
    of the row).
  - Lessons (spark_trail, storm_dash): a spark reads as a light, not a sun,
    when its glow is a ramp ball (ivory core, amber_light, amber, amber_mid,
    a broken amber_dark ring) and its arms crackle; a lone 1 px bolt is too
    thin for an emblem, so give it a lit edge and an amber_mid halo on
    alternating sides; a small extra fish of about 55 px matched an old fish
    at 0.62 (small fragments match easily), so draw small fish with their
    own marks (two dorsals, a dotted flank, a lunate tail) and re-measure.
  - Lessons (job 5's first Fins): thin spines or thin rays round a small core
    read as sparkles or a star; an emblem needs a shaded body with mass (a
    spiny ball 11 px across, a splat with thick tongues). A straight ringed
    tube with a flared mouth reads as a syringe (a tool): a veined sac with a
    puckered lip reads as an organ. A fin whose sectors are flat fills of
    different tones reads as folded paper; one membrane tone with a streak
    down each sector, deep U-notches and ray tips poking past the edge reads
    as a fin. A flatfish needs both eyes large on its top edge. Rows sent to
    `draw_pixels` may stop at their last drawn pixel, which halves the
    tokens of sparse grids.
  - [x] Spore Puff's puffball read as a turnip at 1:1 (a pale bulb on root
        threads under a green spray). Redrawn (2026-12-02, plate and icon):
        a matte tan ball studded with warts, a dark pore on top, brown spore
        smoke rising from it in a chain of puffs toward the cowfish, green
        spores glowing in the smoke.
  - Lessons (Spore Puff): any solid green crown over a ball reads as a
    plant (leaves, a sprout, broccoli), and a crown on a narrow neck reads
    as a tree; a smooth tan gradient with a specular reads as a bun, and
    vertical pleats at its base as a muffin's paper cup. What read: a chain
    of separate smoke puffs shrinking and darkening as they drift off (the
    cloud-ink grammar, dense billows shedding luminous motes), and a matte
    surface studded with warts, each a lit tip with a dark pixel below it.
  - Lessons (job 4's last Fins): a fin fanned from one root reads as a
    folding fan until notches are cut between the ray tips; a pale pear
    under a green plume reads as a turnip; a single diagonal band reads as
    a blade until a finfold runs along one edge.
  - Lessons (acid_wake, glow_decoy): a wake textured pixel by pixel in
    alternating steps reads as moss or a rope; a liquid ribbon (a lit
    crest row, a mid row, a dark underside) with a curl every 7-8 px and
    gaps underneath reads as flowing acid. A solid amber fish reads as a
    goldfish until rays burst from a hot core; the glow has to be the
    subject. A grouper's peduncle as tall as its body reads as a box:
    pinch it in before the tail fans out.
  - Lessons (barbed_fins): a membrane filled flat between straight rays
    reads as a folding fan; streaks between the rays and a lit scalloped
    edge help, but the barbs need to be big arrowheads to read at 1:1, and
    the spine that hooks the fish must stay clear of its eye (the emblem
    layer is above the fish).
  - Lessons (job 5, Spine): a glob on a solid line reads as a seed on a
    stem (dash the path); long straight siphons read as a pipe or bar
    (short flared horns with open lips); a coral ring round a dark centre
    reads as an eye (fill it with teeth); a fish under the frame's arm is
    hidden by it (the arm is above the atmosphere layer), so keep fish
    below row 48.
  - Lessons: there is no tab switch in the MCP bridge, so save before
    opening any other file (an unsaved project is lost to reach); the
    frame layer is copied once into a blank base and each sheet starts from
    it; `duplicate_frame` is cheaper than `add_frame` on small sheets.
- [x] Card frames by family (2026-12-02, QUEUE.md job 12; the owner: "change
      the borders to the color of the card family", the ornament ladder):
      `card_frames` `<rarity>_<family>` (28) and `crown_<family>` (7), and
      `ui_gems` (7), hand-drawn in Pixelorama. STYLE.md "Card frames by
      family" is the contract (ladder, palette table, crown placement).
  - The ladder: common plain; rare a wider band and rhombus corner gems;
    epic a doubled line and studs; keystone a lit ridge, big round gems with
    an ivory spark, sparked studs and a crown. Read in grey on 160x220 and
    252x330 panels at the game's scale 3.
  - Lessons: with one colour per family, common and epic only stay apart if
    the epic adds a second line (a dark gap, then a lit inner line) and the
    common has no lit line at all. Acid and spore separate by hue once acid
    takes the teal steps (mint_dark, mint_mid) and spore the grass steps
    (acid_dark, acid_mid) with a warm amber glint. Shell stays pearl if
    bone_warm only lights the outer line and the body is haze; a darkened
    bone_warm reads olive. The card art window starts at art row 5.33, so
    top-corner ornament must stay in rows 0-5. Crowns: a clump of filled
    bubbles read as a lump (hollow rings with a glint read as bubbles), and
    plus-shaped 3x3 pearls on pins read as crosses (round 3x3 pearls fix
    it). Floating single specks (spores, droplets) trip the isolated-pixel
    warning: make each two pixels.
  - Lessons from the bridge: after days of use Pixelorama had about 200 tabs
    open and every frame call returned their names (about 3k tokens each);
    restarting it (after saving) clears them. Adding frames at the end of a
    project extends the last tag over them; reset it. Each tag call returns
    every tag and duration, so plan tag counts.
- [x] New species and hazards (2026-11-29, the user asked for new species and
      hazards): five enemies hand-drawn in Pixelorama, each anim with its
      `_glow` (STYLE.md roster). Until one exists the game draws a drone.
  - [x] `spineburr` (idle, swell): the Shallows' mine, a spiny
        urchin-puffer bladder with a hot core.
  - [x] meat_chunks for `spineburr`, `lanternfish`, `hookfang` and
        `riftworm`, three torn pieces each; the eight earlier anims are
        unchanged.
  - [x] `lanternfish` (idle, bright): a tiny schooling lanternfish with flank
        photophores that flare before the dive.
  - [x] `hookfang` (idle, open, rush): a viperfish lane-charger, its jaw
        unhinging through the lane lock.
  - [x] `riftworm` (strike, exposed, idle): a bobbit worm striking up from the
        seabed, drawn from reference photos.
  - [x] `leviathan_shadow` (swim, gape): a giant deep-fish silhouette for the
        far background, drawn from reference pictures.
- [x] The stand-ins' own art (QUEUE.md job 9, 2026-12-01): the seven fish
      drawn with an older fish's sheet, tinted (`Game.ART_STANDIN`), each
      hand-drawn in Pixelorama to the jellies' standard (STYLE.md roster),
      with its meat chunks; each leaves the stand-in tables as it lands.
  - [x] `bombardier` (idle, throw): a bomber worm with a crown of acid
        bomb sacs.
  - [x] `pulsejelly` (idle, swell): a firework jelly whose eight canals
        are the spokes it fires; they turn magenta on the swell.
  - [x] `torchfin` (idle, charge, beam): a flashlight fish whose cheek
        organs open and heat to ember for the beam.
  - [x] `shadowfin` (idle, strike): a dark violet stingray with glowing
        back spots; the barb burns ember on the strike.
  - [x] `bellshell` (idle): a chambered nautilus whose ward pulses
        outward through its shell.
  - [x] `brooder` (idle, swell): a mouthbrooder whose translucent sac
        shows its fry's glowing eyes.
  - [x] `pilferer` (idle): a firefly squid, arms first, its arm-tip
        lights blazing.
- [x] Effects batch 1 (2026-11-30, the owner: the poison clouds "look
      completely out of step"): hand-drawn in Pixelorama, each with an
      additive light layer; the full design is in STYLE.md "Clouds and pools".
  - [x] `cloud_venom`: a sickly-green bloom; `*_dim` while it arms, `*_glow`
        when armed (a lit rim, a pinwheel light round the cloud, crackle).
  - [x] `cloud_ink`: dense dark billows, wisps curling off and shedding
        luminous blobs, a few blue-green specks.
  - [x] `pool_blood`, `pool_acid`, `pool_wake`: one sprite each at its exact
        radius, translucent, with its own light.
  - [x] `pool_bits`: blood motes, acid bubbles, hot wisps, bone splinters and
        chips (Bone Crusher), venom specks for poisoned fish.
  - Radii, timers, damage, arming and the position hashes are unchanged; the
    old shapes remain as the no-art fallback; reduced motion holds them
    still (checked by rendering).
  - References: Nodularia bloom (Baltic Sea, Wikimedia Commons), ink
    diffusing in water (Commons), the Champagne vent white smokers (NOAA),
    `art/reference/deep-sea/dinoflagellate-flash_nsf.jpg` and the Atolla
    photos (the pinwheel), and the item cards for the pool colours.
  - [x] Polish after the owner's review ("approve, with polish"): scum on
        the acid pool's flat middle, a calmer arming venom cloud (a dim
        streak along each filament instead of scattered specks), fainter
        seams inside the ink cloud.
- [x] Effects batch 2 (2026-11-30, the owner: "update all particle and aoe
      effects to fit with the pixel art style"): hand-drawn in Pixelorama;
      the design is in STYLE.md "Glow, arcs, particles and rings".
  - [x] `aura_rim`: the Anglerfish's glow, a band of lure light with
        shimmering glints and drifting plankton motes, and a wave of light
        on each pulse.
  - [x] `aura_beam`: Acid Jet's beam, acid edges and streaks pouring out.
  - [x] `bolt`: lightning segments for the arcs and Shock Coil's rings.
  - [x] `particles`: motes, blood drops, bone chips, blood mist, bubbles
        and the blood shock-ring pieces.
  - [x] `fanfare`: the fusion fanfare's rays and waves; its sparks and the
        level-up sparks are `particles` motes.
  - Radii, timings and damage are unchanged. The old shapes remain as the
    fallback without the art, and reduced motion holds the glow still
    (checked by rendering).
  - References: a lightning strike over the sea ("Lightning over the
    Atlantic - Flickr - aparlette.jpg") and a Lichtenberg figure
    ("Lichtenberg figure in block of Plexiglas.jpg") for the arcs; a blue
    tide ("Blue Tide- Noctiluca.jpeg") and sea sparkle ("Mareel -
    Bioluminescence in Norra Grundsund harbor 1.jpg") for the glow and the
    motes (all Wikimedia Commons); and `art/reference/deep-sea/` (the
    Atolla photos, the dinoflagellate flash, the Beroe comb rows).
  - Lessons from drawing it through the MCP bridge:
    - Plan frame counts first: every `add_frame` and tag call is one
      round trip.
    - Animate glints cheaply with `draw_pixels_in_frames`: one grid, a
      palette per frame.
    - Count every row's width. A 12-character row in an 11-wide grid
      shifted two pixels; `read_pixels` caught it.
  - [x] The owner's verdict ("approve, tone the inner rim down"; the glow
        "amber, like the lure"): `aura_rim` and `aura_beam` redrawn in
        amber. The pulse wave is faint near the creature, and the resting
        motes give a faint fill.
  - [ ] Second pass: the shot types' own beam and coil in fx.drawShots,
        the entry warnings, the circle's slight facets.
- [x] Depth bar (2026-11-30, the owner: five difficulty zones "with a bar
      going down ... and detailed pixel art for each layer"): `depth_zones`,
      hand-drawn in Pixelorama, five 36x13 bands stacked into one column of
      ocean (STYLE.md "Depth bar"): `sunlight`, `twilight`, `midnight`,
      `abyssal`, `hadal`, 4 frames each at 150-200 ms, each with its `_glow`.
  - Sunlight: the surface line and its caustic net, light tongues narrowing
    into rays, a school of five silver fish with a glint passing through.
    Twilight: the last two rays, a hatchetfish against one, two lanternfish
    with photophore chases. Midnight: a red crown jelly squeezing with a
    pinwheel light, a comb jelly strobing the prism ladder, a small clear
    jelly. Abyssal: an anglerfish lit by its drifting amber esca, violet
    rims, marine snow, the plain's lips. Hadal: blocky walls closing to a
    slot with the faintest glow, a snailfish, two amphipods.
  - References in `art/REFERENCES.md` `depth_zones`.
  - Lessons: the first fish read as pills and the first lanternfish as faces
    (two lights on a dark blob); a round dark-violet anglerfish with a wedge
    mouth read as a generic mouth-blob, not a fish; flat violet haze read as
    bars; void cracks in rock read as windows (a shadow over a lit block top
    reads as a ledge); a contraction with straight sides reads as a bucket.
  - The deep bands share the screen panel's dark steps, so the bar needs a
    frame (a bone rim) to read as one column; checked by rendering.
- [x] 16:9 backdrops (2026-11-30, the view is now 1280x720): `bg_title` and
      `bg_menu` widened by hand in Pixelorama from 320 to 427 art px, from
      their existing `.pxo`. Everything left of x 160 stays put, everything
      from x 160 on moved 107 px right, and the 107 new middle columns are
      open water drawn in the same bands (their stepped or wavy edges
      carried on across), with new snow (sinking across the three `drift`
      frames), blood motes and rubble. Checked by script: the old art is
      unchanged pixel for pixel on both sides of the gap. Animations,
      frame timing and `drift_glow` are as before; the code centres the
      sheet by width (bx = -1). `bg_menu.pxo` is now its master (don't
      rerun bggen `menu`).
- [x] Title lower walls (2026-11-30, the owner: the flat flesh below the coral
      "needs to be detailed so it doesn't look incongruous with the rest"):
      `bg_title` rows 181-227 of both walls drawn by hand in Pixelorama, in
      the upper wall's grammar (lumps lit on the water side, shadowed
      crevices, polyps, feather dusters, anemones, bone sprigs), dimmer
      toward the floor and quiet beside the PLAY and COLLECTION buttons; the
      silhouette is unchanged. Sway, blinks and glow in all three drift
      frames. References: NOAA's Lophelia wall with anemones, Relicanthus,
      a feather duster (art/REFERENCES.md `bg_title`).
- [x] Zone badges (2026-11-30, the owner: "custom detailed badges to label
      which difficulty has been cleared"): `zone_badges_small` (20x20) and
      `zone_badges_large` (30x30), hand-drawn in Pixelorama at each size;
      anim `zones`, frames named sunlight, twilight, midnight, abyssal and
      hadal (zone order 0-4); a flat dark plate (`meta.plate`) for the
      initial and a dark outline. Shapes grow more elaborate with depth
      (STYLE.md "Zone badges"). The code side (ui.drawBadge) wires them in.
- [x] Jellyfish boss parts (2026-11-30, QUEUE.md job 1; the owner: a giant
      jellyfish whose tentacles are the main attack, "kind of like whips",
      modular and large): hand-drawn in Pixelorama, two layers each (body,
      glow). STYLE.md "Jellyfish boss (rigged parts)" is the contract.
  - `boss_jelly_bell` (97x73, pivot 48,29): idle 8, squeeze 3, jet 2,
    recoil 3, damaged 8, each with `_glow`; chain sockets per frame in
    `meta.anchors` (whip1-4, arm_l/r, core); `meta.parts` bell and core.
  - `boss_jelly_whip` (11x11, pivot 0,5, link 8): root, mid, thin, tip,
    stump, 3 frames each. `boss_jelly_arm` (13x13, pivot 0,6, link 9):
    frill, end, stump. `boss_jelly_fx` (21x21, pivot 10,10): crack 5,
    sting 4. The mock `art/pxo/boss_jelly_mock.pxo` (200x200, not built).
  - References: lion's mane, sea nettle (new local copies in
    `art/reference/deep-sea/`), Atolla, Halitrephes, Periphylla, Deepstaria
    (REFERENCES.md `boss_jelly_*`).
  - Lessons: the pulse frames were made from frame A in Pixelorama by moving
    the upper bell and pulling the walls (tapered), then repairing seams,
    whip-root knobs and lappets by hand; check every frame's edges, since
    the moves exposed glow_deep on the outline. A goblet (core on U on a
    stalk) and crossed bones (an X of lobes) both misread; a pinwheel
    reads as one organ. Pleated arms read as worms; let the ruffled edges
    lead.
- [x] The bosses' area effects (2026-12-01, QUEUE.md job 11; the owner:
      every particle and area effect in the pixel style): `boss_mark`,
      `boss_lane`, `boss_ring` and `boss_shadow`, hand-drawn in Pixelorama,
      two layers each (body, glow). STYLE.md "Boss area effects" and each
      source header are the wiring contract.
  - `boss_mark` (45x45, pivot 22,22, the crest at the mark's 60 px
    radius): fuse 4 progress frames, burst 3. `boss_lane` (32x24 tile,
    pivot 0,12, the band the lane's 70 px): warn 4 progress frames, live
    3, ink 3, curtain 3, curtain_end 3. `boss_ring` (11x11 pieces, pivot
    5,5): track, lock and channel for three normals, bite, bite_done,
    stalk. `boss_shadow` (33x15, pivot 16,7): grow 5 progress frames.
  - Lessons: a lightning path drawn in one-pixel diagonal steps reads as
    a regular zigzag; a vertical stack (a kink) every few columns makes it
    crackle. A flat violet fill under the live lane read as a vector
    rectangle; streaks of water with gaps keep it translucent. A void core
    band through the ink lane read as a crack; a few void pockets read as
    ink.

## Retired art (2026-12-08, W72 audit E1, ART10)

Art nothing draws, taken out of the build. **To retire a sheet:** check the
code for its name, built names included (`"mut_" .. id`, `card_hd_%02d`,
`<art>_adult`, `<anim>_glow`, a card's `art =`, a trophy's `borrow =`); drop
its `art/src/index.lua` line, its `art/src` source and its
`assets/sprites` PNG; rebuild, so the manifest follows. The `.pxo` master
stays in `art/pxo`. To bring one back: its source and PNG are in git before
this date (`c89692a`), or `--from-pxo` its master.

- The grafts' (trophies since W60): the 18 `graft_<creature>_<path>`
  overlays, `card_hd_21` (ten plates) and frames 1-8 of `card_hd_22` (eight
  plates). `card_hd_22` keeps `red_crest` and `pearl_crest`; its master
  still holds ten frames.
- 16 body overlays of pre-phase-D cards: `mut_` heavy_rounds, rapid_fire,
  velocity, ricochet, hull_plating, deflector, thrusters, magnet, salvager,
  escort_drone, overcharge, glass_cannon, chain_reaction, adrenal_core,
  plated_hide, exposed_nerve. The other nine are drawn (fx_player.lua
  `fx.BODY_CARDS`).
- `chitin_pips` (`creature_bars` since W52), `harpoon_shot` (the Tiger's
  snap), the icon sheets `icons_upgrades`, `icons_keystones`,
  `icons_evolutions`, `icons_workshop`, `icons_hangar`.
- `escort_drone`, `shot_escort`, `boss_orb` (also out of `art/tool/scene.lua`),
  `explosion_large`, `bg_menu`, `splitter`, `splitter_mini`,
  `cleaner_shrimp`.

Saved: 50 PNGs and one narrower sheet; `assets/` 77,457 bytes smaller, the
packed `.love` 49,556 bytes, about 1.9 MB of textures no longer loaded.

**To retire frames inside a sheet** (a sheet whose frames the game finds by
name): drop the frame and its name from `art/src/<sheet>.lua` and list it
there in `masterRetired = { [master frame number] = "id" }`; rebuild. The
`.pxo` master keeps the frame, and `--from-pxo` skips the listed ones, so a
fresh import still equals the source. New frames go at the end of the
master. To bring one back, take it out of `masterRetired` and import.

Second pass the same day (ART11, the owner: remove these too):

- 65 icons in `icons_items`: the 18 grafts' and 47 retired cards'.
- 57 retired cards' pictures in `card_art`, and the same 57 ids in
  `card_hd_01`-`10` and `12`. A stat upgrade that borrows one of these ids
  (`statbuffs.lua` `art =`) draws its icon only, which stays.
- `boss_jelly_whip`, `boss_jelly_arm`, `boss_jelly_fx`; their masters are the
  jelly tentacles' palette reference (STYLE.md).

No code looked any of these up by frame number. Saved: `assets/` 65,407
bytes smaller (73,609,210 to 73,543,803), the packed `.love` 52,724 bytes
(68,299,618 to 68,246,894), about 4.7 MB of textures no longer loaded.

Still shipping, though nothing draws it today: the other 61 frames of
`card_art`. Every card now has a `card_hd` picture, which `ui.cardArt` takes
first, so `card_art` is only the fallback for a card drawn small before it
is drawn at full detail. `lancer` and its forms are only the fallback art of
the Tiger and the Moray (creatures.lua).
