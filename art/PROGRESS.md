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
- [ ] Stages 2-3 for the remaining 14 mutations (NOT STARTED; stage1 only)
- [x] 27 .pxo regenerated with --pxo-only (10 changed + 17 new mut_*), 32 untouched; interceptor.pxo verified in Pixelorama (23x19, 10 frames, 4 tags, durations)
