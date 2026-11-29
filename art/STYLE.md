# Orbit Defender art style

The rules every Orbit Defender sprite follows, distilled from `RESEARCH.md`.
Each rule names its source.

## Rebuild

From the repo root:

```
"runtime\love-11.5-win64\lovec.exe" art\tool
```

- **What it does:** validates every source, then writes
  `assets/sprites/*.png`, `assets/sprites/manifest.lua`, the palette files and
  the previews in `art/previews/` (git-ignored).
- **Options:**
  - `--check` validates only.
  - `--no-previews` skips the review images.
  - `--pxo` writes missing `.pxo` files. `--pxo-force` overwrites all of them.
    `--pxo-only=a,b` overwrites only the named entities and rejects unknown
    names. `--from-pxo=<entity>` reads one back (see the round-trip section).
  - A path argument overrides the repo root.
- **Exit codes:** 0 means ok, 1 means validation failed (nothing is written),
  2 means the tool crashed.

## Bioluminescent enemies (2026-11-28)

The user's direction: a bit more psychedelic. Enemies are bioluminescent
jellies and deep-sea animals with vibrant, colourful light: "a biopunk
deep-sea eldritch version of cyberpunk light styles". The player's creatures
stay the eldritch mint fish. Source: `research/bioluminescence-visuals.md`
Part 2, and the reference photos in `art/reference/deep-sea/` (reference
only, never traced).

**Colour is a signal** (*real deep-sea light is nearly all blue-green, so
the rare colours carry meaning*):
- **Blue-green is home.** The `glow` ramp is the ambient light of
  every enemy: rims, canals, pinwheels. It sits at 193-214 degrees, bluer
  than the player's mint (141), so it never reads as friendly.
- **Magenta, acid and ember are signals:**
  - `magenta`: lures, wind-up telegraphs, elites.
  - `acid`: toxic things and bombers, used sparingly and never next to the
    player's mint (it shares mint_light's hue).
  - `ember`: danger. Red means danger, and it is the only red light: use it
    for aimed shots and their sources, never decoratively.
- **Rainbow only on comb rows.** The `prism` ladder (ember, amber_mid,
  amber, acid, glow, glow_mid, violet, magenta) travels along a
  ctenophore's comb rows and appears nowhere else. It reuses existing
  colours.
- **The player stays brightest.** No glow colour is brighter than ivory.
  The light steps were lowered from the research values so mint-and-ivory
  player globs stay the brightest small things on screen. The engine's
  additive halos should stay faint for the same reason (the research
  suggests an alpha cap of about 0.35).
- **Dark body, light as accent:** most of a body is dark or translucent
  (coral_deep, glow_deep, panel), and the light sits in a few organs. The
  edge rule still holds: glow_deep, magenta_dark and ember_dark are
  interior-only.
- **Light follows events:** it flashes on a hit, a wind-up, a spawn or a
  death. A hit flash jumps the lit organs to their `_light` step for a
  frame or two. It never whitens the whole sprite.
- **One travelling light per sprite:** a rotating pinwheel, scrolling comb
  rows or a flickering lure.

**Art-to-code contract for redrawn enemies** (`meta.faces = "up"`):
- **Orientation:** the enemy faces up (crown or head up, tentacles hanging
  down). The code rotates it to its swim heading about the hitbox anchor, so
  `flight` is a short up-facing swim cycle with no heading frames.
- **Hitboxes** keep their exact manifest values: the code anchors on them.
  Frames may grow (about 16 to 32 px), so they grow downward or around the
  body, which stays centred on the old anchor.
- **Glow layer:** for any animation `X`, `X_glow` has the same frame count,
  durations and size, and holds only the emissive pixels on transparent.
  The code draws it additively: a halo of 4 copies offset 1 art px on each
  diagonal at alpha 0.16, then 1x at 0.95. The plain body still reads on its own: a dark body with dim versions
  of the lit parts (glow_dark rims), so the silhouette passes the edge rule.
- **Tentacles are code-drawn:** `meta.tentacles = { { x, y, n, spacing,
  ramp, width }, ... }` gives the root points in art px on the up-facing
  frame. The code simulates Verlet chains from them. Sprites paint only short
  stubs at the roots.
- **Statuses recolour the glow:** a venomed, paralysed or frenzied enemy has
  its glow and halo recoloured by a shader (acid, frost white, ember) that
  keeps each pixel's brightness. So give a glow layer a range of steps
  (dark, mid, light), not flat areas of one value.
- **Pulse:** `idle` is the bell's pulse: 4-6 frames over 0.9-1.4 s, with a
  fast contraction (about a third) and a slow relaxation. The code lifts
  the sprite in sync during the first third.

| Entity | Creature | Body | Light (`_glow`) |
|---|---|---|---|
| drone | Atolla-like medusa (swarmer) | dark red dome, stomach, coronal groove, scalloped lappets, glow_dark rim | rim ring, lit groove, radial canals that brighten on the squeeze, the pinwheel running round the rim |
| diver | Beroe-like comb jelly (mouth first) | translucent thimble (glow_deep), red gut sac, dark mouth at the leading end | four comb rows faintly lit with a prism run scrolling down each; every row flares in full rainbow on the windup |
| plated | Periphylla-like helmet jelly (armoured anchor) | tall pointed helmet of dark red plates over a deep red stomach, coronal groove, lappets, glow_dark rim | rim and lappets glow blue, a light climbs the canals; cracked: the cracks leak blue-white; broken: plates gone, magenta pours out of the holes |
| sniper | Malacosteus-like dragonfish (loosejaw) | long black spindle rimmed in glow_dark, a loose jaw of bone rami with ivory fangs, violet eyes, a forked tail | the ember light organ on the hitbox centre (where the bolt spawns) builds through `charge` and flashes on `recoil`; blue postorbital lights; a photophore chase down the flanks |
| mothership | siphonophore colony (elite) | a gas float at the head, four pairs of translucent swimming bells alternating down a stem, feeding polyps swollen with meat (the jackpot) | the float burns magenta (elite signal), the stem glows, a contraction wave runs down the bell pairs; drawn up-facing and turned to lie along its travel, float first |
| sporepuff | puffer-like spore bladder (Shallows splitter: pops into 3 fry). 15x15, pivot (7,7), hitbox 3,3 9x9 | a round dark bladder (glow_deep mottled coral_deep) in a glow_dark rim, dusted with spore spots, eight bone spines, a small face at the top and a fan tail | the spore spots glow acid (toxic spores), one brightening at a time; `puff` (the tell, 0.3 s, 3 frames, fullest last) blazes every spot and lights the spine tips magenta |
| fry | the small fish a Sporepuff bursts into (1 HP). 7x7, pivot (3,3), hitbox 1,1 5x5 | a dark blue-green fry rimmed glow_dark, a forked tail; `idle` is a 3-frame tail wiggle | two bright eyes and a spore carried from the puff |
| parasite | pale isopod-leech released by a Parasite-carrying elite (homes slowly, dies to any hit). 7x7, pivot (3,3), hitbox 1,1 5x5 | pale segmented plates (haze, steel) with short legs; `idle` is a 3-frame wriggle | faint and sickly: a dim acid gut and two eye pits |

**Adult and elder forms** (`<type>_adult` for form 2, `<type>_elder` for
form 3; the code falls back to the base with a tint when one is missing).
Every creature keeps its world size, so a form never scales up. It keeps
the base's hitbox, pivot, animation names, frame counts and durations
(every `_glow` too) and roughly its frame size. It escalates through detail,
light and signal colour, and its look hints at its trick:
- **Adult:** fuller and brighter. More lights, a second travelling light or
  a faster chase, and magenta accents (the elite signal).
- **Elder:** older and stranger. A darker, scarred or overgrown body, ember
  accents (danger), longer inner tentacles (outer chains stay at n 5-6), and
  one eerie feature. Elders carry less light than adults, not more.
- Meat chunks stay the base type's.

| Form | Trick | Body | Light (`_glow`) | Tentacles |
|---|---|---|---|---|
| drone_adult | launches a mirrored second school | the base dome, every rim socket lit, a magenta stomach core | a second pinwheel light (magenta) chasing opposite the blue one, the groove burns magenta, canals always lit | 5: outer n 6, inner pair magenta n 6, centre n 7 |
| drone_elder | launches a third school | blackened, scarred dome knobbed with amber growths; one staring eye with a slit pupil in the stomach | three ember lights 120 degrees apart round a dim rim, no canals; the slit burns ember on the squeeze | 5: outer pair ember n 6, inner n 8, centre n 9 |
| diver_adult | loops back up after a dive | the base thimble, a magenta lip, brighter comb plates | every comb row carries a falling and a climbing prism run; the lip and gut flush magenta | 3: glow n 5 either side, magenta n 4 in the middle |
| diver_elder | drops a trail of pellets | a dark husk with a thin translucent skin, the inner comb rows dead, two healed scars, a crown of ivory macrocilia teeth round the mouth, a string of ember beads from the tail (15x20) | only the outer comb rows light, sparsely; the gut smoulders ember; the beads glow in turn; the wind-up flares ember instead of rainbow | 2: glow and ember, n 7 |
| plated_adult | fires a 3-pellet fan | the base helmet with three dim canals fanning up it, a magenta apex, stomach core and middle lappets | three magenta lights rise up the canals together and flare the apex as they arrive; one brighter light runs round the rim; cracks and holes as the base | 6: glow n 6 outer, magenta n 6, glow width 2 n 7 in the middle |
| plated_elder | dies in a ring of 6 shards | blackened plates, a black stomach window, six bone thorns (three a side), an amber barnacle; eerie feature: two pin eyes looking out of the stomach | little light: a dim rim, a dim light climbing two canals, the pin eyes glowing ember and blinking once a pulse; cracks and holes leak ember, not blue or magenta | 6: outer pair ember n 6, the rest glow n 8 (middle pair width 2) |
| sniper_adult | fires a second bolt | the base dragonfish with a second ember organ socket below the first, a magenta dorsal finlet, six photophores a flank | the second organ lights as the charge peaks and still burns in the spent recoil frame; two chase lights (glow and magenta) run the flanks; magenta postorbitals | the chin barbel, magenta n 6 |
| sniper_elder | fires a fan after a longer charge | a wasted body with ribs and spine showing (eerie feature), milky eyes, a jaw bristling with needle fangs | less light: dull ember postorbitals, the upper photophores dead; the charge throws a fan of three ember rays forward, held on the last charge frame | an ember chin barbel n 7, two glow fin rays n 6 from mid-body |
| mothership_adult | free to escalate | a magenta float with a crest, a fuller siphosome swollen with more meat | two contraction waves run down the bells at once and the flaring pairs burn magenta; a magenta bead runs down the stem | 4: glow n 6 and n 5, magenta n 6 and n 5 |
| mothership_elder | free to escalate | a blackened, wounded float, darkened bells, one bell torn away (a stump that weeps ember); eerie feature: feeding polyps clutching bones | little light: the float smoulders ember, one ember bead creeps down the dark stem, the bells barely glow | 3: glow n 9 and n 8, ember n 6 |

## Theme

**Player family: the creatures.** Mint and ivory (with violet eyes and
veins): the four playable creatures, the Escort Drone (Lumen Remora), the
chitin deflector, the acid shots and the inner jaw. They began as the Orbit
Defense ships and were redrawn as creatures (see Player creatures below).

**Enemy family: predator fish (Reef Reaper, 2026-11-28).** Since the fish
cannibalism theme, the regular enemies are juvenile monstrous predators the
creature hunts and eats: coral and amber flesh, ivory teeth, coral_deep
gullets, hot eyes. They are seen top-down, with the head pointing along the
heading (south in formation) and the tail trailing behind. Mouths use one
shared 3/4 view: the gape faces the heading as a dark gullet ringed by ivory
teeth. (They replace the first Reef designs: glimmer jelly, lancet ray,
shellback, lens urchin and reef barge.)

| Entity | Name | Silhouette and key read | Grows up by (Stage B) |
|---|---|---|---|
| Drone | gnasher | a fry that is mostly jaw: round coral head with a zigzag-toothed gape, heavier corner fangs, a scowling brow over amber_light eyes, swept fins, forked tail | longer corner fangs, more teeth, wider gape |
| Diver | lancer | slim darker-amber torpedo (amber_dark rims, amber ridge), blade-like swept pectorals, red eyes, a long beak with needle teeth jutting past the lips; the wind-up gapes the beak into an ivory-lined slot | longer beak, more and longer needles |
| Plated | bonehelm | coral flesh trunk and tail behind a bone helmet (neutral ramp, see Palette), ivory crest, seams that run into the eye sockets so it scowls, toothed jaw; cracks bleed, then the left cheek plate sheds to raw flesh | more plates, heavier crest, spines |
| Sniper | lanternmaw | 3/4 front view of a lumpy coral_dark angler head with crooked fangs; the lure hangs in front of the gullet on the hitbox centre, where the bolt spawns, and heats to ivory as the telegraph | longer stalk, bigger lure, more fangs |
| Mothership | gulper | a "<" pouch mouth with needle teeth, an eye at the hinge, a coral_mid body, a belly stretched pale over a bone and raw chunks (the meat jackpot), a 1 px whip tail with a bioluminescent tip | not planned |
| Splitter (Tier 2) | twin cell | peanut-shaped cell with two nuclei (not re-themed yet) | |

**Readability lessons from the predator critique** (scratch sheets at 3x on
all three depths; each was a real first draft):
- Vertical seams on a round orange body read as a pumpkin; a midline seam on
  an oval reads as beetle wing covers; stripes across one read as a wasp or a
  pill bug. Armour seams instead follow the face (brow lines into the eyes).
- Fangs hanging below the outline read as legs or tentacles, and fangs
  curving inward read as mandibles. Keep teeth inside the mouth's outline, or
  splay them outward along the jaw.
- A stalk that breaks a round outline reads as a bomb fuse, and a stalk
  whose two ends touch the body reads as a bag handle. The lanternmaw's
  illicium stays inside the head.
- Thin tail lobes read as antennae or antlers; use 2-3 px solid lobes.
- A pale belly with three dark lumps reads as a face. Stomach contents read
  best as one clear form (a bone) plus irregular chunks.
- In the 22.5° and 45° heading frames, sampled teeth merge into solid bars.
  Place teeth by hand so they alternate along each tilted jaw line.

**Proposed boss names (Tier 2), one per sector, rising in complexity:**
1. **Bloom Matriarch** (48x32): a giant anemone polyp. An eye-core flanked
   by two petal arms that are destroyable turrets.
2. **Shellwarden** (56x40): an armored nautilus. A core shell, two cannon
   turrets and breakable armor plates.
3. **Tidemother** (64x48): the reef's manta queen. A manta body with a broad
   flat head, a crest and a whip tail. Two triangular pectoral wings merge
   into the body with their tips swept back. The two tendril turrets are
   fringes of wavy strands trailing off the wings.

**Originality:** no insects, no saucers, nothing traced from any other game. The swarm's swooping
formation flight is the only borrowed idea, and it is motion only.

## Player creatures (Reef Reaper)

The player family is now living bio-weapons from the abyss: deep-sea animals
grown into acid artillery. They are still mint and ivory, so they read
against the coral/amber reef; violet appears only as small eyes, ink and
veins.

### Eldritch creatures (2026-11-28)

The four creatures were redrawn so they no longer read as spaceships: dark,
eldritch, predatory versions of the animals they come from. No aircraft
wings, engines, cockpits or hull plating.
- **Shared language:** dark translucent flesh (mint_deep inside, mint_dark
  and mint_mid rims) over glowing organs (mint, mint_light, an ivory core
  inside the 5x8 hitbox), ivory needle teeth, and the wrong number of violet
  eyes.
- **Generation:** each creature is one straight base pose in
  `art/tool/drafting/specs/creature_<entity>.lua`. The `creaturegen` helper
  derives every frame by shifting rows sideways (the body bends) and, for the
  lunge, repeating rows (the body stretches). Sockets ride the same transform.
  The old `ship_*.lua` specs are retired stubs that stop shipgen with an
  error, so a stray shipgen run cannot overwrite these sources.
- **Motion reads as swimming:**
  - `idle` loops a body wave: the tail undulates, or the tentacles, or the
    legs ripple on the isopod.
  - `bank_left` leans the head into the turn while the tail swings out.
  - `dash_left` is the lunge: the head reaches 1-2 px forward, the body
    stretches 1-3 rows and leans hard, held 67 ms; then a 103 ms settle.
  - `flame` is no engine: a bubble wake shed by the tail, drawn under bank
    and dash. It stays because the asset test requires `interceptor.flame`.
- **Contract:** entity and animation names are kept. Every creature now uses
  the simulation's 5x8 hitbox, centred horizontally in an odd-width frame, so
  mirroring keeps the body on its anchor. The pivot is the core organ.

| Entity | Species | Body plan | Frame | Pivot | Hitbox |
|---|---|---|---|---|---|
| `interceptor` | Spitfin | larval predatory fish: a gaping ring of needle teeth around a mint_light acid glow, six violet eyes, paddle pectorals and gill frills, a long finfold tail | 21x27 | 10,9 | 8,5 5x8 |
| `lancer` | Harpoon Eel | dark eel behind a barbed bone harpoon grown from the skull; three eyes, jaw needles, glowing organs down a ribbon-finned body | 19x34 | 9,15 | 7,11 5x8 |
| `moray` | Moray | dark moray, mouth agape: a gape ringed with needle fangs, a needle-lined throat and, deep inside, the pharyngeal jaw (a second tooth row over a glowing gullet) that shoots up into the mouth on the dash; two small violet eyes and a smaller pair; mottled flesh (violet_dark and mint_mid blotches) with the dorsal fin as a ridge down its length into a tail fin | 19x36 | 9,15 | 7,11 5x8 |
| `anglerfish` | Anglerfish | squat, round deep-sea anglerfish: a huge dark gape with long needle fangs (haze roots, ivory tips) slanting in from both jaws and a jutting lower jaw; the esca stalk rises from the snout to a small mint tip (the code draws the orbiting lure orbs and filaments, never the sprite); tiny violet eyes, warty violet_dark skin, stubby pectorals, a short fan tail | 21x27 | 10,12 | 8,8 5x8 |
| `hornet` | Glass Medusa | predatory jellyfish, bell first: a gut glowing through the bell, a rim of violet eyes and ivory stinging hooks, beaded stinging tentacles | 21x26 | 10,5 | 8,2 5x8 |
| `bulwark` | Deepshell | giant isopod: four violet eyes, needle mouthparts, dark chitin tergites with glowing joints, four pairs of hooked legs, a forked tail fan | 19x27 | 9,10 | 7,5 5x8 |
| `escort_drone` | Lumen Remora | small symbiote fish with a glowing spitter (unchanged) | 9x9 | 4,4 | 2,2 5x5 |

The Spitfin's reference creature stays an archetype only: no legs, no tongue,
no purple void spikes, no likeness.

**Bioluminescent restyle (2026-11-28).** The creatures share the enemies'
glowing, dark look, but stay the player: mint is still their light.
- **Contract kept:** frame sizes, pivots, hitboxes, every animation and frame
  count, and every socket position (the restyle only recolours the base pose,
  so `creaturegen` moves the sockets exactly as before).
- **Glow:** `creaturegen` bends an optional `glow` pose (the body's size)
  with the body into `idle_glow`, `bank_left_glow` and `dash_left_glow`; a
  frame's `glowEdits` move a travelling light. `flame_glow` copies the wake
  (the game draws the wake itself).
- **Dark body:** black and deep violet inside, a thin teal rim lit on the
  edges facing up or left; the inner rim layer stays edge-safe (violet_dark),
  because bending exposes it.
- **Sparse light:** the glow sits on dark pixels, in mid steps (mint_mid,
  glow_mid, violet, magenta_mid, coral_mid, amber_mid) so the additive pass and
  its halo don't wash the body out; only the signature organ uses the light
  steps. An iridescent rainbow runs down fin "comb plates" and scrolls in idle.

| Creature | Body | Signature light |
|---|---|---|
| Spitfin | violet body, teal rim, dark eye sockets | the acid-mint maw; six violet eyes; the gut line and ivory core; a bead down the tail's nerve cord; rainbow plates on the paddles and finfold |
| Harpoon Eel | black body in a teal rim, teal vertebrae | the harpoon: a mint-white tip and a light down the shaft, flaring white on the lunge; three violet eyes; separate organs and the ivory core; rainbow plates down the ribbon finfold and tail; a light sliding down the spine |
| Moray | black flesh mottled violet_dark, teal rim | a rainbow scrolling down the dorsal ridge; the mint gullet under the pharyngeal jaw, blazing on the lunge; four violet eyes; a small cross of light round the ivory core |
| Glass Medusa | dark violet glass bell in a teal rim, mint tentacles | four comb rows of iridescent plates scrolling down the bell; the gut glowing mint through the glass; the ring of violet eyes; glowing nematocyst beads, a row brightening as it walks down |
| Deepshell | black armour plates in a teal rim | an iridescent rainbow sheen sliding across every tergite; one mint light per joint down the middle, a pulse walking down them (every joint blazes on the dash); four violet eyes |
| Anglerfish | black warty body (violet_dark bumps), teal rim | the amber esca at the stalk's tip, flickering unevenly (the code hangs the lure orbs there); tiny violet eyes; the ivory core; a rainbow lateral line and tail rays; the throat lights on the lunge |

**Critique record:**
- The first Spitfin had separate fin spikes on its body and tail, which read
  as legs; now its fins are solid paddles and the tail has a continuous
  finfold.
- The first eel read as a sword: the harpoon plus a sideways row of teeth
  made a crossguard. Then a bright, unbroken nerve line read as a feather
  quill. Now its head is broad and its organs are separate glows.
- The medusa's first tentacles read as a comb, so their lengths now vary.
- The isopod's first legs were ivory dots that read as studs; now they are
  hooks.

### Sockets (mutation attachment points)

`meta.sockets[anim][frame] = { name = {x, y} }` for `idle`, `bank_left` and
`dash_left`, in frame pixels:
- **Generation:** `creaturegen` moves each socket with its row's sideways
  shift (and the lunge's stretch), in every frame.
- **Right side:** the engine mirrors x for right-facing frames and swaps
  `_l`/`_r`.
- **Validation:** the build checks positions are inside the frame, that each
  animation has one table per frame, and that every frame has the full set.
- **Names:**
  - `maw`, front weapon
  - `crest`, top of the head; added for the lure
  - `core`, the organ; mutations there leave the organ and hitbox clear
  - `spine_l`/`spine_r`, back or shoulders
  - `gill_l`/`gill_r`, flanks
  - `fin_l`/`fin_r`, rear sides or fin tips
  - `tail`

Idle positions:

| Socket | Interceptor | Lancer | Hornet | Bulwark |
|---|---|---|---|---|
| maw | 10,2 (the toothed maw) | 9,3 (harpoon tip) | 10,1 (bell apex) | 9,5 (mouthparts) |
| crest | 10,4 | 9,10 | 10,2 | 9,3 |
| core | 10,9 | 9,15 | 10,5 | 9,10 |
| spine_l / spine_r | 7,6 / 13,6 | 7,14 / 11,14 | 6,4 / 14,4 (bell flanks) | 6,7 / 12,7 |
| gill_l / gill_r | 6,10 / 14,10 | 6,13 / 12,13 | 5,6 / 15,6 | 5,10 / 13,10 |
| fin_l / fin_r | 4,10 / 16,10 (paddles) | 6,20 / 14,20 (finfold) | 5,8 / 15,8 (bell rim) | 4,12 / 14,12 (legs) |
| tail | 11,15 (mid-tail) | 9,25 | 10,10 (tentacle root) | 9,17 (tail fan) |

(Idle frame 1; the tail moves with the wave in the other frames.)

Moray (idle frame 1): maw 9,3 (the gape), crest 9,10, core 9,15,
spine 7,12 / 11,12, gill 5,11 / 13,11, fin 7,21 / 13,21 (the body's
flanks), tail 8,28. Its spec is `specs/creature_moray.lua`.

Anglerfish (idle frame 1): maw 10,3 (the snout, at the stalk's root),
crest 10,11 (behind the gape), core 10,12, spine 7,14 / 13,14, gill
4,12 / 16,12, fin 3,13 / 17,13 (the pectorals), tail 9,20. Its spec is
`specs/creature_anglerfish.lua`.

### Mutations (`mut_<upgrade>`)

Each upgrade visibly grows onto the creature. One entity per upgrade, with:
- animations `stage1` (1-2 stacks), `stage2` (3-4) and `stage3` (5 stacks:
  the evolved form for upgrades that evolve, otherwise the fullest growth of
  the same mutation)
- `pivot` as the attachment point
- `meta = { upgrade, sockets = {name}, layer = "under"|"over" }`

An `_l` sprite is authored for the left side; the engine mirrors it onto
`_r`.

**Pool expansion (2026-11-28):** the 8 new mutations (`venom_glands`,
`razor_fins`, `feeding_frenzy`, `adrenal_core`, `rupture_cysts`,
`plated_hide`, `exposed_nerve`, `lantern_bulb`) are hand-drawn in `art/src`
(all three stages), not in `specs/mutations.lua`; they too would be lost by a
mutgen rerun. Each first draft that splayed off the body was redrawn to hug it.

**Where the grids come from:** stage 1 of every mutation, and stages 2-3 of
pierce, spread and hull_plating, come from `art/tool/drafting/mutgen` and
`specs/mutations.lua`. Stages 2-3 of rapid_fire, heavy_rounds, twin_cannons,
velocity, evasive, thrusters, magnet and salvager were drawn by hand in
`art/src`, the master copy, and are not in the spec yet: rerunning mutgen would
drop them. Their frames grew to fit stage 3, and stage 1 kept its exact pixels
relative to the pivot.

**Rules:**
- Mutations stay within about 6 px of the body. Trailing growth may run a
  little further, like the pierce lance (9 px) and the velocity comet (8 px
  past the Spitfin's tail tip).
- They never cover the core organ or hitbox.
- Each one shows what the upgrade does.
- Stage 1 must separate from the body by value. Ivory and mint_light accents
  are needed, because mint on mint vanished at 3x.
- Stages 2 and 3 change the silhouette, not just the colours. Stage 1 of
  rapid_fire, velocity and salvager was barely visible in play.
- Round glands and beads need at least 4x4 px with the corners cut. At 3x, a
  3x3 bead reads as a plus sign or a sparkle.
- The appendage rule (see Pixel rules) applies to mutations below the body:
  - A mirrored pair of strands reads as legs. Use one tapering centre mass
    (the velocity comet) or a fringe that sways to one side (salvager).
  - Flat blobs at the bottom corners read as feet on the Harpoon Eel and the
    Glass Medusa. Let sacs climb the flank instead (evasive).
  - A long thin diagonal fin reads as a leg on the Harpoon Eel and the
    Deepshell. Use a broad membrane (thrusters).
  - A closed loop with bright tips reads as the horseshoe in the Magnet icon.
- Check every new stage on all four ships, in the bank and dash frames as well
  as idle.

| Upgrade | Growth | Socket | Layer |
|---|---|---|---|
| rapid_fire | pulsing extra acid glands (stage 2: two round glands; stage 3: a cluster of three, the charge cycling) | gill_l | over |
| heavy_rounds | swollen heavy gland bulb (stage 3: a huge bulb on a muscle collar, throbbing) | maw | over |
| pierce | barbed lance (stage 3: serrated, glowing tip) | maw | over |
| twin_cannons | extra spitting maws on each shoulder (stage 1: a siphon; stage 2: a toothed maw on a short neck; stage 3: one broad, low maw and a small one at its base, gaping in turn). Kept wide and low, because tall tubes read as horns on the Glass Medusa | spine_l | over |
| spread | fanned gill vents (stage 3: glowing frills) | gill_l | under |
| velocity | long tail streamers (stage 2: a lit centre streamer; stage 3: a long comet tail that ripples) | tail | under |
| ricochet | curved mirror-scale on the fins | fin_l | over |
| hull_plating | chitin plates (stage 3: spiked carapace) | spine_l | over |
| deflector | membrane hood in front of the head | core | under |
| evasive | violet ink sacs (stages 2-3: sacs climb the flank; stage 3 leaks a curl of ink) | fin_l | under |
| thrusters | finlets like a tuna's (stage 1: a small fin; stages 2-3: a row of finlets running back along the flank and slanting in with the body; stage 3: more of them, rippling front to back). Never broad membranes: those read as wings | fin_l | under |
| magnet | anglerfish lure on a stalk (stage 3: a large lure with a glowing filament that flares) | crest | over |
| salvager | hooked feeding tendrils (stages 2-3: a hooked fringe swept by the current; stage 3 sways) | tail | over |
| escort_drone | glowing brood sac (the symbiote's nest) | tail | under |
| overcharge | violet veins along both flanks, outside the hitbox | core | over |
| glass_cannon | brittle glassy crystal shards | gill_l | over |
| chain_reaction | volatile glowing spore pods | spine_l | over |
| venom_glands | acid-green venom glands on a bone duct (stage 2: two, dripping; stage 3: a cluster of three, venom running off in turn) | gill_l | over |
| razor_fins | a fin running back down the flank, slanting in, its edge serrated with ivory razor teeth (stage 3: four teeth, blood at the tip, the lit tooth running back) | fin_l | under |
| feeding_frenzy | hooked ivory mandibles at the corners of the maw, curling inward (stage 3: big, bloodied, gnashing). Kept low and wide: tall hooks read as ears on the Glass Medusa | maw | over |
| adrenal_core | two amber adrenal glands beating on the flanks either side of the core, outside the hitbox (stages 2-3: red veins, a faster beat) | core | over |
| rupture_cysts | flesh cysts climbing the flank from the rear (stage 2: a mint cyst swelling; stage 3: it ruptures in a puff of spores and swells again) | fin_l | over |
| plated_hide | bony scales down the shoulder over the body's edge, an acid sheen (stage 3: spiked). Narrow: scales sticking out read as wings | spine_l | over |
| exposed_nerve | a tear in the skin of the head bares a glowing nerve knot (stages 2-3: fibres crawl out and spark). Kept low: tall branches read as antlers | crest | over |
| lantern_bulb | violet glass bulbs lit amber hanging off the tail on flesh stalks (stage 2: a second, off to one side; stage 3: three, flickering) | tail | under |

`art/previews/mutations.png` shows each mutation at stage 1, the stage
progressions, and fully mutated builds at 3x on BG.

## Palette (41 colors, `art/palette.lua`)

| Ramp | Dark to light |
|---|---|
| navy / neutral | `void #060910`\*, `panel #0E1324`\*, `bg #101629`\*, `rule #252F4A`\*, `slate #3B4569`, `steel #66719A`, `haze #A3ABC6`, `ivory #EDF0DF`\* |
| mint (player) | `mint_deep #183A55`, `mint_dark #1E6A71`, `mint_mid #36A68A`, `mint #80E0A2`\*, `mint_light #CFF5A6` |
| coral (enemy) | `coral_deep #3D1A47`, `coral_dark #79264F`, `coral_mid #C63F5B`, `coral #FF847C`\*, `coral_light #FFC7A1` |
| amber (enemy, rewards) | `amber_dark #94453B`, `amber_mid #D47F42`, `amber #F1C66A`\*, `amber_light #FDF0A6` |
| violet (Cores, epic) | `violet_deep #2C2466`, `violet_dark #5A3FB0`, `violet #9D7FF2`, `violet_light #E9CCFA` |
| glow (enemy light: home) | `glow_deep #0A2E5C`\*, `glow_dark #0F5A99`, `glow_mid #1FA0E6`, `glow #4FD8FF`, `glow_light #A8E6FF` |
| magenta (signal: lures, wind-ups, elites) | `magenta_dark #7A1A7E`\*, `magenta_mid #D63BD0`, `magenta #FF5FE0`, `magenta_light #FFB8F0` |
| acid (signal: toxic, bombers) | `acid_dark #2E6A1E`, `acid_mid #5FC22A`, `acid #9BFF3C` |
| ember (signal: danger, the only red light) | `ember_dark #7A0F22`\*, `ember #FF2E3F`, `ember_light #FFC4CC` |
| prism (comb rows only; shared colours) | `ember`, `amber_mid`, `amber`, `acid`, `glow`, `glow_mid`, `violet`, `magenta` |

\* = anchor color from the original game.

**Hue shifting:** shadows lean blue/violet and highlights lean warm.
- mint runs 207° to 89°
- coral runs 287° to 24°
- amber runs 7° to 51°
- violet's highlight moves toward pink

Saturation peaks mid-ramp and drops at high brightness. *Source: Slynyrd
Pixelblog 1; Saint11 Shading.*

**Families:**
- player = mint and ivory
- enemy = coral and amber
- violet only for Cores and the epic rarity, plus eyes and ink
- glow, magenta, acid, ember = enemy light (bioluminescence; see
  "Bioluminescent enemies")
- steel/haze for neutral UI and metal
- bone (the bonehelm's armour, bones in meat) = the neutral ramp: ivory lit
  edge, haze face, steel shadow, slate seams. Bone on an enemy always sits on
  coral flesh, so it never reads as UI.
- the inner jaw is the creature's own inner flesh: coral ramp gums and
  muscle, ivory teeth, violet veins. It only ever appears tethered to the
  Spitfin.

No colours were added for the predator pass: blood is coral_mid and
coral_dark, gullets coral_deep, raw flesh coral and coral_light.

**Edge contrast (enforced):** every pixel on a silhouette edge must reach at
least 2.3:1 contrast against BG. The darker colors are interior-only:
`void`, `panel`, `bg`, `rule`, `slate`, `mint_deep`, `coral_deep`,
`coral_dark` and `violet_deep`. *Source: skeddles, "an outline should always
increase contrast". On a near-black field that means the edge itself must be
lit.*

**Swatch:** `art/palette/orbit-defender-swatch.png` shows each chip with its
contrast against BG. Other formats: `.gpl` (GIMP and Pixelorama), `.hex`
(Lospec), `-1x.png`.

## Pixel rules

1. **Scale:** 1 art pixel = 3x3 screen pixels, square, fully opaque or fully
   transparent. Glow and hit-flash are done by the engine.
2. **Silhouette first:** each enemy type has its own outer shape, so roles read
   at 3x before color does. *Saint11 Character Design, Spaceships.*
   - **Appendages must read as sea fauna.** Trailing parts (fringes, cilia,
     tendrils) stream behind as several wavy, tapering strands.
     - Never two thin lines with knobs on the end: they read as insect
       antennae.
     - Never straight stalks hanging below the body, with or without
       "feet": they read as legs.
     - Front appendages hug the head as short rounded paddles or lobes.
     *Learned in the Tidemother critique passes; reinforces the
     no-insects originality rule.*
   - **Cargo and props read as forms, not spots.** Light top-left, a dark
     rim, and a hard projected shadow onto the surface below (the first
     Mothership's egg sacs; the gulper's bone and chunks keep light on top
     and a dark under-edge). *Saint11 Shading: projected shadow, hard edge.*
3. **No black outlines:** use selective rims instead.
   - The lit side takes the light ramp step.
   - The shadow side takes the ramp's mid-dark, never the interior darks.
   - Internal seams are one step darker than the surface they cut.
   *Derek Yu; Lospec outlines 1 and 2; Saint11 Outlines.*
4. **Light:** a single source at the upper left, for static sprites (ships at
   rest, Plated, Sniper, Mothership, icons, pickups).
   - **Rotating sprites** (flight headings, bolts) use overhead light: a
     symmetric centre ridge or core highlight with a darker rim all round. The
     engine's 90° rotations then never put light on the wrong side.
   - **Bank frames** light the raised wing, so the engine's mirroring stays
     correct.
   *Derek Yu; Saint11 Shading; deviation documented below.*
5. **Shading by facets, not pillows:** forms get a lit face, a mid face and a
   dark face, not concentric bands that follow the outline. Plates are bevelled:
   light top-left edge, dark bottom-right. *Pixel Parmesan (banding leads to
   pillow shading); Saint11 Shading "faces"; Saint11 Metals.*
6. **Clusters over noise:** few, large clusters.
   - Isolated pixels only for particles and dotted paths, which must be flagged
     with `particles = "reason"` (the build warns otherwise).
   - No dithering.
   *Saint11 Fundamentals 1; Derek Yu.*
7. **Lines and curves:**
   - Straight lines use equal steps, or a repeating 2,2,3 pattern.
   - Curve steps shrink toward the "corner", then grow.
   - Corners connect diagonally, with no doubled pixels.
   *Saint11 Fundamentals 2; Derek Yu.*
8. **Anti-aliasing:** none on outer edges, because sprites cross starfield,
   bullets and explosions. Inside a sprite, AA only where a long edge needs it.
   At these sizes that has rarely been needed. *Pixel Parmesan; Derek Yu.*
9. **Projectiles are the highest-contrast thing on screen:** a hot core (ivory)
   and cooler, darker borders, elongated along travel. Enemy pellets blink
   between a hot frame and a cool frame. *Saint11 Bullets.* Projectiles are
   organic, never energy: acid globs (player), venom globs with an ivory wet
   glint (`enemy_pellet`), a barbed bone needle with a blood trail
   (`sniper_bolt`).

## Animation rules

- **Timing:** per-frame durations in ms, deliberately uneven. Holds sit where
  the eye needs to read a pose.
  - Drone gnash: 460/240 (the gape holds, the snap is quick).
  - Diver wind-up: 100/**240**/60.
  - Inner jaw snap: 60/40/**150**/110 (the bite holds longest).
  - Slynyrd 53 holds the hit frame longer; Cooper says "the faster a move, the
    less weight".
- **Anticipation:** enemy telegraphs are long, player actions short. *Cooper:
  NPC telegraphs "desirably longer"; player anticipation must not feel
  unresponsive.*
  - The Diver squashes back and holds, its beak gaping, before it stretches
    into the dive.
  - The Sniper's lure heats over 4 frames that shorten (260, 220, 160, 120),
    and its lower jaw pulls in on the last one.
  - Anticipation squashes opposite to the action. *Saint11 Squash.*
- **Squash and stretch keep mass:** when a shape widens, it also gets shorter.
  - The inner jaw's snap squashes wide as the jaws slam shut.
  - The Diver squashes for the wind-up and stretches for the dive.
  - Flight frames are stretched along the heading.
  *Saint11 Squash ("mass never changes"); Wikipedia 12 principles.*
- **Follow-through and overlap:** parts move on their own clocks.
  - The Drone's fins flare as its jaws snap.
  - The Mothership's whip tail ripples while its tip light pulses.
  - The creature's bubble wake is a separate layer on its own clock under
    bank and dash.
  - Bosses are built from independently animated parts.
  *Cooper: "all elements ... start or arrive at the same time" is the junior
  mistake.*
- **Smears:** one smear frame per fast move. *Slynyrd 9; Wikipedia Smear
  frame; Saint11 Motion Blur.* The creatures' dash is now a lunge instead: an
  elongated in-between (the body stretches and leans) held 67 ms, then a
  103 ms settle. The trail rules below are kept for effects and for any future
  smear.
  - **Clusters over lines:** the trail is one contiguous streak. It is drawn
    behind every row's trailing edge with no rows skipped, so its outline
    follows the ship's outline (an elongated in-between, not tines).
  - It starts a ramp step darker than the hull and darkens with distance,
    because darker colours read as fading.
  - Interior gaps in the hull stay open, so the ship's structure still reads.
  - The ship-era Lancer and Hornet used this rule (`smear = "stretch"` in
    the retired `shipgen`).
- **Effects are blood and bone, never fire (2026-11-28):** the game is
  underwater and nothing burns.
  - **What is gone:** no flame shapes, no yellow or amber fire ramps, no
    bright cores, no starburst flashes, no energy rings.
  - **Deaths** (`explosion_small`, `explosion_medium`, `explosion_large`): a
    cloud of blood blooms and thins as it curls outward, in coral_mid,
    coral_dark and coral_deep. Bone chips (ivory, haze), a tooth and a flesh
    scrap are flung out and sink.
  - **The player's death** (`hurt_burst`): the same, in mint ichor with chitin
    shards.
  - **Small effects:**
    - a hit (`hit_spark`) is a spurt of blood;
    - a shot (`muzzle_flash`) is a mint acid puff that breaks into bubbles;
    - eating (`scrap_sparkle`) is a bite: ivory jaws snap, then blood mist;
    - an anchor arriving (`warp_in`) blooms out of an ink cloud with a few
      bioluminescent specks.
  - **Edges:** clouds fade at their edges into dark reds, which the edge rule
    normally forbids, so those animations set `darkEdges` ("blood thins into
    the water").
  - **Timing still eases out:** the dense frames are short and the thin
    wisps hold longest, so a cloud never hides bullets for long. Small
    death: 40, 50, 70, 90, 110, 140.
  - **Source:** the clouds are drawn by a scratch generator (noise-textured
    blobs plus sinking particles); art/src is the master copy.
  *Saint11 Explosions, Easing, Impact (timing and debris); the look is our
  own.*
- **Sub-pixel life:** idles mostly move light, not shape (the Escort Drone core
  blink, the Mothership's tail light, the Sniper's lure). *Saint11 < 1 Pixel Movement, Character
  Idle.*

## Conventions

- **Facing:** the player faces up. Enemies face down in formation.
- **Headings (flyers and aimed bolts):**
  - Frames are `S, SSW, SW, WSW`, each 22.5° clockwise from S.
  - For the other 12 directions, rotate by 90° steps clockwise in screen space:
    S, then W, then N, then E.
  - Frames are square with a centred pivot, so rotations line up.
  - WSW is SSW reflected across the SW diagonal, and SW is symmetric about it.
    This keeps the set consistent and the overhead lighting valid.
- **Mirroring:** `bank_left` and `dash_left` mirror for right. The Mothership
  mirrors to fly right.
- **Layers:** a creature's `flame` (its bubble wake) is drawn under
  `bank_left` and `dash_left` only; `idle` carries no wake.
- **Plated and Sniper** never fly. They appear through `warp_in`; draw the
  enemy from its last frame on.
- **No text** inside sprites.

## Sizes

| Kind | Size (art px) |
|---|---|
| Creatures | Spitfin 21x27, Harpoon Eel 19x34, Glass Medusa 21x26, Deepshell 19x27 (room to bend, lunge and shed a wake); hitbox 5x8 |
| Drone, Diver, Sniper | 15x15 frames, bodies about 11-13 wide |
| Plated | 15x13 |
| Mothership | 24x10 |
| Escort Drone | 9x9 |
| Shots | 1-5 wide |
| Sniper bolt | 9x9 heading frames |
| Pickups | 7x7 (scrap, core, meat); 9x9 (chitin shard) |
| Inner jaw | 15x15, pivot (7,14) at the stalk; jaw tether tile 3x4 |
| Effects | 7 to 24 square |
| Upgrade, evolution and keystone icons | 16x16 |
| HUD icons | 8x8 |
| Card frames | 24x24 nine-slice (9 px corners) |
| UI panel / button | 32x32 nine-slice (12 px) / 12x12 nine-slice (4 px) |
| UI bar, pips, focus | 12x7 three-slice (4 px caps), 7x7, 11x9 |

## UI

**Icon grammar** (*Saint11: repeating patterns read faster*), organic since
2026-11-28:
- **One subject per icon:** a body part or organ, never a gun, machine or
  tool.
  - Mutation icons (`icons_upgrades`) show the organ the mutation grows:
    glands, a bone spit, a barbed thorn, maws, a spore sac, gills, chitin
    plates, an ink sac, a tail, blood scent, a gluttonous maw.
  - Trophy icons (`icons_items`, named by item id) show the part taken from
    a kill: a tongue, a pod, a husk, stomachs, a lure, an eye, a belly, ink.
- **How they're drawn:** a 16x16 frame with a 1 px margin. Each form is a
  shaded volume lit from the upper left on a 4-step ramp. Any shadow-rim
  pixel that would be an interior-only colour is lifted one step, so there
  are no black outlines.
- **Colour roles:**
  - mint and ivory: the creature's own (acid, chitin, glands);
  - coral: flesh and blood;
  - haze and ivory: bone;
  - violet: ink and eyes;
  - amber: lures and keystones only.
- **Extending the set:** one organ, one ramp, one accent (a glint, droplets
  or teeth). New trophies follow the same recipe.
- Keystones (`icons_keystones`) are bolder and hotter (amber, coral,
  ivory), still one organ each:
  - `overcharge`: a straining heart with veins running amber-hot;
  - `glass_cannon`: a thin, cracked glassy sac holding a fierce acid core;
  - `chain_reaction`: cysts on a sinew chain, the first bursting.
- Evolution icons (`icons_evolutions`) escalate their base icon:
  - Skewer runs the barbed thorn through two chunks of flesh, with acid
    splashing.
  - Spore Storm rings the spore sac with spores.
  - Living Carapace spikes the chitin plates and bursts an inner jaw out of
    them.
  - Plague Bloom rings the venom glands with blooming venom; Storm Heart
    crackles the adrenal core with lightning; Abyssal Constellation strings
    lantern bulbs together with threads of light; Endless Hunger is a fanged
    maw that never closes, meat spiralling in.
- **Pool expansion (2026-11-28):** the 8 new mutations, 17 new trophies and
  4 new evolutions were appended to their sets (existing frames unchanged,
  so existing names keep their frame numbers). Two signal colours joined
  the icon roles there: acid green for venom and bile (`venom_glands`,
  `bitter_bile`, `serrated_tooth`), and frost white for paralysis
  (`numbing_barbs`).
- HUD icons are the same motifs at 8x8: `meat` is the meat chunk, `chitin`
  the chitin plate, and `jaw` the inner jaw gaping on its stalk (the charge
  pips). New icon names are appended to `hud_icons`, so existing names keep
  their frame numbers.

**Card kind is shape first, then colour** (`card_frames`, restyled
2026-11-28 to the UI standard below):

| Kind | Shape | Colour |
|---|---|---|
| common | square corners, a double bone rule, a bone stud | haze, steel |
| rare | chamfered corners holding a vertebra | mint |
| epic | a double border with a lidded eye in each corner | violet |
| keystone | a heavy border with ivory fangs bursting from each corner | amber |
| trophy | round bone knuckles over a gristle band, blood running from the top ones | ivory, haze, coral_dark |
| evolution | notched corners (a shell splitting open) with a curl in each notch | mint, mint_light |

**9-slice:** edges are plain and uniform along their length, so they stretch
cleanly, and the corners carry the detail. *Saint11 UI 9-Slice.* The lineup
preview shows each frame assembled at 40x54.

## UI standard (Reef Reaper, 2026-11-28)

One dark, blood-and-bone kit for every menu and HUD element. Future UI
follows it.

- **Scale:** everything is drawn at 3x on the 320x240 art grid, like the
  sprites. Text too (fonts below).
- **Palette roles:**
  - *bone* (structure: frames, rims, dividers): ivory lit edge, haze face,
    steel shadow, slate seams.
  - *gristle and flesh* (linings, button fills): coral_dark, coral_deep, with
    coral_mid where it is raw.
  - *blood* (stains, drips, the focused state, danger): coral_mid with
    coral_dark beads; amber_dark for dried blood.
  - *surfaces*: PANEL fill, VOID for wells and troughs.
  - *text*: ivory, tinted with setColor.
  - Mint means the player's own (chitin, pips, growth); violet means epic;
    amber means keystone.
- **Outline rules:** no black outlines. The outer rim is the lit bone step
  on the top and left and the steel step on the bottom and right; one step
  inside it, a seam one step darker. Every outer-rim pixel passes the
  edge-contrast rule.
- **Nine-slices:** margins live in `meta.nineSlice`, as in `card_frames`,
  and are drawn with `Sprites:drawNineSlice`, which stretches the edges and
  centre.
  - Edges and centre are uniform along their length (the generator asserts
    this), so they stretch cleanly. They never need tiling.
  - All detail (knuckles, fangs, eyes, blood) lives in the corners. The cost
    is that long straight edges stay plain.
  - Margins: `ui_panel` 12, `ui_button` 4, `card_frames` 9.
  - `ui_bar` is a three-slice: `nineSlice = { left = 4, right = 4, top = 0,
    bottom = 0 }`. drawNineSlice skips the zero-height rows, so it stretches
    only the middle columns.
- **States:** `focus` adds ivory and blood (lit bone, a coral_mid lining,
  fangs); `disabled` drops all red (steel, RULE, PANEL). The focused item is
  also marked by `ui_focus`, a small jaw that bites at it.
- **Kit entities** (anims in brackets):
  - `ui_panel` [panel, inset]
  - `ui_button` [normal, focus, disabled]
  - `card_frames` [common, rare, epic, keystone, trophy, evolution]
  - `ui_focus` [point], pivot at the jaw tip
  - `ui_bar` [frame, fill_meat, fill_jaw]
  - `ui_pips` [empty, filled, next]
  - `logo` [drip, drip_glow] (the title card, see "Title logo")
  - fonts `font_pixel`, `font_pixel_small`, `font_pixel_large`
- **Text:**
  - `font_pixel` for HUD and labels (caps only, upper-case the text);
  - `font_pixel_small` for body copy on cards (mixed case);
  - `font_pixel_large` for headings;
  - `logo` for the title only.
  - For readability over the busy backdrops, draw text once in VOID 1 art
    px down-right, then in ivory (the large font already has its own
    shadow).
- **Source:** the frames come from a scratch generator that colours each
  pixel by its depth from the border (square, round, chamfer or notch
  corners), then adds corner ornaments. `art/src` is the master copy.

### Button theme: bone and lumen (2026-11-29)

The menus' big buttons (main menu, pause, corner buttons) follow the kit; the user asked for "the buttons ... in the colors and visual language of the rest of the game".

- **Body:** `ui_button` itself, `normal` or `focus`.
- **Photophore:** a 5x5 art-px light organ beside the label (dark rim, lit body, bright core), from one of the bioluminescence ramps, naming the action:
  - glow: go on (PLAY, RESUME, < MENU);
  - amber: options;
  - mint: the player's own (COLLECTION);
  - violet: Cores and ink (WORKSHOP, MAIN MENU);
  - ember: danger (QUIT, and any armed confirm).

  Its halo breathes with the music's beat.
- **Label:** ivory caps over a VOID shadow 1 art px down-right.
- **Focus, on every button and row** (the user: "more like the bioluminescent lights of the jellyfish"): a ring of photophores 3 art px outside the rim, in the glow blue. Two lights chase round it like an Atolla's pinwheel, shifting through the prism like a comb row; they are 2 art px where the light is and carry a soft halo. The ring flares on the beat. Reduced motion keeps it still and even.
- **Draft cards** keep the rainbow rim.

## Title logo (Reef Reaper, 2026-11-29, third design)

The user: "think about the character of the game we've made and create a
fitting title card that has some personality but isn't incongruous with the
rest of the game." The drippy blood letters read as generic horror and the
reef-rock letters as characterless.
- **The idea:** you are a small predator in a sea of them, so the title glows
  mint in the throat of a deep-sea maw, the way the Spitfin's acid glows in its
  own. The jaws close on the word slowly, and a lure dangles in to light it.
  Chosen from three concepts (the maw, the lure, the predator weaving through
  the letters): the maw says "eat everything" at a glance, keeps the word clean
  in the middle, and is built from the game's own parts.
- **Parts:**
  - letters: the 5x7 caps scaled 3x and thickened by a pixel; dark glass with
    a thin mint rim, lit from inside like the jellies (a glowing core in
    `drip_glow`, brightest near the lure). They never move.
  - jaws: blood gums (the UI kit's blood) arcing above and below and pinching
    to lip corners; ivory needle fangs (the UI kit's bone) curving in, drawn
    behind the letters so they can be long without hiding the word; small
    teeth packed along both lips.
  - photophores in the gums carry a deep-sea rainbow round the mouth (the focus
    ring's prism).
  - an amber lure (the Anglerfish's) on a bone stalk from the upper jaw,
    swaying in the gap between the words and flickering.
- **Slot:** `logo`, 210x60 art px, drawn at 3x, pivot (0,0). `drip` and
  `drip_glow` (the names the code and the asset test read): 6 looping frames,
  320/220/160/280/200/300 ms. The jaws close 2 px on the word and open again,
  the lure sways, the rainbow runs round.
- **Source:** a scratch generator; `art/src` is the master copy.

## Menu backdrops (Reef Reaper, 2026-11-28)

- **`bg_title`:** 320x240 art px, drawn at 3x to fill the 960x720 view,
  pivot (0,0). `drift` (3 frames, loops 900/700/800 ms) and `drift_glow`
  (the same frames: the soft lights, drawn additively with the baked halo and
  pulsed to the music). Remade 2026-11-29: the user kept the colour scheme
  but not the blinking eyes ("creepy-alive is good; staring eyes aren't the
  tone any more").
  - **Subject:** a blood-red flesh reef alive with soft bioluminescence.
  - **Calm zones** (dark water banded BG, PANEL and VOID, sparse snow), for
    today's layout: the logo (top centre, y 10-70, about x 42-277 at 1.12x),
    the creature (x 60-260, y 80-180), the button row (y 185-215, x 15-305),
    the footer (the bottom 12 px) and the creature screen's panel
    (x 57-263, y 80-236). Below y 182 the walls hold back and go dark
    (deep flesh only, no coral, worms or blood), so the buttons read.
  - **At the walls** (y 30-178): dark flesh and bone lumps; flesh and bone
    coral; feather-duster tube worms whose crowns of plumes glow; anemones
    with glowing tentacle tips; polyps dotted over the lumps; a big anemone
    in the right wall where the eyes were; a toothy maw and an angler's lure
    in the left wall; tentacles reaching out of the right wall; blood
    running down; growths dripping blood in the top corners.
  - **In the water:** two far jellies in the side water (a dark bell with a
    faintly lit rim), marine snow and blood motes, a little glowing snow
    near the walls; a low whale-fall ribcage and a fish skeleton under the
    footer.
  - **Light (`drift_glow`):** glow-blue and violet with a few magenta and
    mint: the plumes, anemone tips, polyps, the jellies' rims, the lure and
    the glowing snow.
  - **Motion** (slow, few frames): the drips lengthen; tentacles, plumes
    and anemones sway; the jellies pulse; a few polyps blink off in turn;
    the lure pulses; the snow sinks.
- **`bg_menu`:** the calm variant for the draft, pause and summary screens.
  Darker water, the walls pulled back to the edges, no creatures. One
  animation, `still` (1 frame).
- **Source:** both are written by `art/tool/drafting/bggen` (`title` or
  `menu`), which is deterministic: rerunning it reproduces the sources byte
  for byte. Edit the generator, not `art/src`. (The 2026-11-29 title remake
  changed only the title variant; `bg_menu` regenerates unchanged.)
- **Edges:** each animation sets `darkEdges` (the frame border is the screen
  edge, not a silhouette) and `particles` (marine snow).

## Inner jaw and predator pickups (Reef Reaper)

- **Inner jaw** (`inner_jaw`, the Bomb): a second set of jaws launched out of
  the Spitfin's maw on a muscular stalk, based on the moray eel's pharyngeal
  jaws. It faces north and is drawn as the creature's inner flesh (see
  Palette families).
  - **Shape:** two real jaws around an oval gape, with recurved hook teeth,
    on a ribbed neck that tapers into the 3 px stalk. It is broad and fleshy,
    with no tube, no metal and no head of its own (no likeness to the Alien
    films' creature). A funnel-shaped first draft read as a mouth plant.
  - **Animations:** `strike` loops in flight (the hooks flare on the second
    beat). `snap` plays once: full gape, slam shut, a long hold with blood
    spraying out of the sides, then slack.
  - **Pivot:** (7,14), the base centre where the stalk attaches. There is no
    hitbox, so the game anchors the jaw there and the gape's centre sits
    about 9 art px above it.
- **Jaw tether** (`jaw_tether`, anim `tile`): a 3x4 sinew tile the game
  stamps from the maw to the jaw. The pivot (1,3) is the bottom-centre pixel,
  so each tile grows up from its point. The pattern repeats every 4 rows, and
  every colour passes the edge rule because the frame border counts as
  background.
- **Meat** (`meat`, anim `tumble`): replaces the scrap nut as the kill drop.
  A torn raw chunk (coral_mid flesh, a coral_light fat streak, coral_dark
  fibres) with a bone end. It turns 90° per frame while the rim light is
  recomputed, so the light stays upper-left. `scrap` stays in the build. It
  is now only the fallback for `meat_chunks`.
- **Meat chunks** (`meat_chunks`): what a kill drops, a piece torn off that
  creature (the user wants meat to be clearly chunks of what was killed).
  - One animation per enemy type (`drone`, `diver`, `plated`, `sniper`,
    `mothership`). Its 3 frames are static variants labelled with `names`;
    the game keeps one per piece and never cycles them.
  - Redrawn 2026-11-28 for the bioluminescent enemies:
    - drone: a bell wedge, a lappet with its tentacle root, the stomach disk;
    - diver: a comb-row strip, the gut sac in jelly, a lip fragment;
    - plated: a helmet shard, a cracked shard leaking light, a lappet root;
    - sniper: the dying ember organ, the loose jaw bone, a flank strip with
      photophores;
    - mothership: a swimming bell, the deflated float, a meat-swollen polyp.
  - Raw and dark: torn rims in amber_dark for flesh and glow_dark for jelly,
    and at most one to three pixels of fading light, so meat never outshines
    a living enemy.
  - 9x9 frame, pivot (4,4), no hitbox, so the game draws it at the centre.
- **Chitin shard** (`chitin_shard`, anim `pulse`): restores one chitin layer.
  A domed, bevelled mint plate with a chipped corner; an ivory glint sweeps
  across it and the rim flares at the peak. Mint because it is the player's
  armour. Its outline never uses mint_dark, the Shallows water colour. A
  jagged-bottom draft read as a jellyfish, and a kite shape would compete
  with the violet Core crystal.

## Bosses (part-based)

- **One sheet per boss, one frame size per sheet.** Each part animation (for
  example `core_idle`, `arm_tell`, `wing_stub`) is a full-size frame that holds
  only that part, already in position.
  - The engine draws every part's current animation at the same origin, so
    parts animate on their own clocks (overlapping action).
  - A destroyed part switches to its `*_stub` row.
- **Mirrored parts:** a left part is drawn again, mirrored around the centre
  column, for the right side. `meta.mirror` names these.
  - Boss widths are odd (47, 55, 63) so the mirror axis is a pixel column. The
    brief suggested 48, 56 and 64.
- **Hitboxes:** `meta.parts` holds a hitbox per part.
- **Layers:** `meta.layers` gives the layer order for previews and Pixelorama,
  one layer per part.
- **Animations per part:**
  - an idle loop with uneven holds
  - a tell per attack: anticipation, with the glow building and the shape
    drawing back
  - a damaged loop: cracks, or holes in the wings, plus a dimmed eye
  - a stub
- **Complexity escalates:**
  - Bloom Matriarch: core and 2 turrets
  - Shellwarden: core, 2 turrets and 2 armor plates
  - Tidemother: core, 2 wings and 2 tendril turrets, with three-frame wing
    beats
- **Previews:** `lineup_tier2.png` shows every boss frame assembled. The owning
  part plays its animation while the others hold rest.

**Bioluminescent restyle (2026-11-28).** The bosses share the jellies'
language: dark bodies rimmed in a safe edge colour, light only in `_glow`.
- **Contract kept:** frame sizes, pivots, `meta.parts`, `mirror`, the
  `layers` order and every part animation name (`*_idle`, `*_tell`,
  `*_damaged`, `*_stub`; plates have no tell). `tests/test_boss.lua` checks
  them against the manifest.
- **Glow:** every part animation has an `<anim>_glow` twin (same frames,
  durations and size), listed after the body animations in its layer so
  previews and Pixelorama show it in context.
- **Tells end on their fullest, brightest frame:** the engine plays a tell
  once and holds its last frame until the shot. Magenta is the wind-up;
  ember is the eye or muzzle about to fire. The code adds the amber ring,
  the core's ivory shimmer and the hit flash, so the art doesn't paint them.
- **Damaged:** cracks leak blue light, photophores die, eyes dim.

| Boss | Depth | Body | Light (`_glow`) |
|---|---|---|---|
| Bloom Matriarch | Shallows teal | a dark teal anemone bulb with radial ridges, a crown of tapering teal tentacles with coral tips, a coral oral disc ringed with ivory fangs round the great eye, four small violet eyes, a lip hung with fangs; arms are coral petal-pods (a bud of three petals over a fanged mouth) on teal stalks | one light running round the tentacle tips, the eye, a bead down each stalk; tells: the crown lights magenta and the eye heats ember, a pod's three petals open and light magenta (its 3-pellet fan) |
| Shellwarden | Twilight violet | a violet nautilus shell with dark tiger-stripe chamber walls round the whorl and umbilicus, photophores set in the walls; a dark coral hood with the great eye, four small eyes, an ivory beak and violet tentacles; claws (still `turret_*`) are pincers on armour knuckles; armour plates with seams | a light sweeping the shell's photophores; tells: the tentacle tips light magenta and the eye heats ember, a claw opens and its five photophores light magenta (its 5-pellet fan) over an ember knuckle; plates' photophores chase |
| Tidemother | Abyss black | a black manta body rimmed in glow_dark, photophore rows, a crest of bone spines, a siphon of small bells trailing behind, a broad head with a mouth of needle fangs and three eyes, and a bone lure curling off the brow to a dark esca; black wing membranes on dim fin rays; stinger tendrils | the esca flickers magenta, a light climbs the siphon, ripples run out across the wings; tells: the crest lights magenta and the eyes heat ember as the lure flares, a wing lights its rays and kindles five magenta photophores (its ring), the tendril tips burn ember |

## Other Tier 2 conventions

- **Lancer, Hornet, Bulwark:** creatures, generated with the Spitfin by
  `creaturegen` (see Player creatures), so all four swim, turn and lunge by
  one shared rule.
- **Splitter and mini:** headings are generated by rotating the shape
  description (lobe centres, cilia vectors) before rasterizing, so no rotated
  pixels are involved. Amber body with coral nuclei, so it is never confused
  with the coral Drone.
- **Workshop icons** sit in a bone badge ring with four knuckles, so
  permanent power never looks like a run upgrade. Their subjects are organic
  (the Spitfin, a maw, a heart, a tail, a stomach, a coiled tentacle, bone
  cards, an egg); the names are kept for the code. Hangar tab icons have no
  badge: the Spitfin, crossed bone fangs, a needle and sinew, a bloodshot
  eye.

## Pixel fonts

Three LÖVE ImageFont strips. Each has ivory glyphs and VOID separator
columns (the strip's top-left pixel), with the glyph order in
`manifest.<font>.glyphs`.

| Font | Glyphs | Glyph height | Extra spacing | Use |
|---|---|---|---|---|
| `font_pixel` | 62: caps, digits, `.,:;!?'"-+/()%#*<>=_&[]\|$` | 7 | 1 | HUD, labels, buttons (upper-case the text) |
| `font_pixel_small` | 88: mixed case, digits, the same punctuation | 7 (caps 5, x-height 4, descenders 2) | 1 | card body text |
| `font_pixel_large` | the same 62 as `font_pixel`, 10x14 plus a shadow | 15 | 2 | headings |

- **Sources:**
  - `font_pixel` is generated by `art/tool/drafting/fontgen`. The five
    glyphs `&[]|$` were added on 2026-11-28; the existing glyphs are
    unchanged.
  - `font_pixel_large` is those caps smoothed with Scale2x, shaded like bone
    (ivory, haze, steel) with a 1 px slate shadow.
  - `font_pixel_small` is hand-drawn 3x5 caps and digits with lower case.
- **Loading.** The game calls `Sprites:font(name)`, which upscales the strip 3x with nearest sampling before making the ImageFont, so text measures in screen pixels. The equivalent at scale 1, drawn with `sx, sy = 3`:

  ```lua
  local M = require("assets.sprites.manifest").font_pixel   -- or _small, _large
  local img = love.image.newImageData("assets/sprites/" .. M.image)
  local font = love.graphics.newImageFont(img, M.glyphs, M.extraSpacing)
  font:setFilter("nearest", "nearest")
  love.graphics.setFont(font)
  love.graphics.print(text, x, y, 0, 3, 3)   -- 1 art px = 3 screen px
  ```

- **Sizes at 3x:** `font_pixel` is 21 screen px tall; `font_pixel_small`
  has 15 px capitals; `font_pixel_large` is 45 px with its shadow.
- **Colour:** set it with `love.graphics.setColor`. Ivory tints close to
  the requested colour.
- **Preview:** `art/previews/font_pixel__sample.png` (the tool's sample
  lines are caps only).

## Drafting helpers (`art/tool/drafting/`)

Scratch-style LÖVE tools that wrote the first drafts of some sources. Their
output is plain char grids, which then became the sources and stay
hand-editable. Each tool is run with
`lovec.exe art\tool\drafting\<tool> <args>`.

| Tool | What it does |
|---|---|
| `rot` | rotation drafts (scale2x, then rotate) |
| `shear` | rotation drafts (three-shear) |
| `mirror` | exact reflections: WSW from SSW, symmetric SW |
| `fx` | shape compositor for effects |
| `fxsrc` | shape compositor that writes whole sources (bosses, splitter, mini); shapes include `ball`, `disc`, `ellipse`, `poly`, `ring`, `ray`, `dot`, `cut` |
| `shipgen` | retired for the four creatures: their `ship_*.lua` specs are stubs that stop it with an error |
| `creaturegen` | derives creature frames (idle wave, bank lean, dash lunge) and sockets from one base pose; specs `creature_<entity>.lua` |
| `bggen` | writes the menu backdrops `bg_title` (`title`) and `bg_menu` (`menu`), deterministically (its own RNG and noise) |
| `fontgen` | builds the glyph strip |

- **Specs** live in `art/tool/drafting/specs/`.
- **Reproducible:** `fxsrc` on `specs/splitter.lua` with sub-spec
  `splitter` reproduces its source byte for byte, and so does
  `creaturegen` on each `specs/creature_<entity>.lua`.
- **Retired boss specs:** the three bosses were restyled bioluminescent
  (2026-11-28) by a scratch generator, so `art/src/boss_*.lua` is the master
  copy. `specs/boss_*.lua` are stubs that stop `fxsrc` with an error; the
  old shape specs are in git history.
- **Hand edits take priority:** treat `art/src` as the master copy;
  regenerating from a spec overwrites any hand edit. (The creatures are
  generated by `creaturegen`, so edit their specs, not `art/src`.)

## Source format

- **Files:** `art/src/<entity>.lua` returns:
  - `frameW` and `frameH`
  - optional `pivot` and `hitbox`
  - optional `key` overrides
  - optional `meta` (copied into the manifest, for example `nineSlice`)
  - `anims`: an ordered list of
    `{ name, frames, durations | headings | names, loop }`
- **Frames:** arrays of row strings. `.` is transparent.
- **Order and grouping:** `art/src/index.lua` sets the build order, tier and
  lineup group.
- **Shared key** (`art/src/_key.lua`): one character per palette color. Within
  a family, a later character is lighter:
  - `0`-`7`: navy ramp (void, panel, bg, rule, slate, steel, haze, ivory)
  - `a`-`e`: mint (deep, dark, mid, mint, light)
  - `f`-`i`: violet (deep, dark, violet, light)
  - `p`-`t`: coral (deep, dark, mid, coral, light)
  - `u`-`x`: amber (dark, mid, amber, light)
  - `j`-`n`: glow (deep, dark, mid, glow, light)
  - `F`-`I`: magenta (dark, mid, magenta, light), mirroring `f`-`i`
  - `A`-`C`: acid (dark, mid, acid)
  - `R`-`T`: ember (dark, ember, light), mirroring `r`-`t`
- **Validation:**
  - rows have equal width and match `frameW`
  - frame row count matches `frameH`
  - every char is in the key, and the key maps only to palette names
  - durations are positive integers, one per frame (required for multi-frame
    animations)
  - headings and names match the frame count
  - pivot and hitbox lie inside the frame
  - the silhouette edge passes the contrast rule (opt out per anim with
    `darkEdges = "reason"`)
  - written PNGs are decoded again and checked: only palette colors, alpha 0 or
    255
- **Manifest:** `assets/sprites/manifest.lua` has one entry per sheet with
  `image, frameW, frameH, pivot, hitbox, anims{row, frames, durations, loop,
  headings, names}` plus meta. Rows are 0-based.

## Previews (`art/previews/`, git-ignored)

| Preview | Contents |
|---|---|
| `<entity>.png` | 8x sheet with an info cell showing pivot and hitbox |
| `<entity>__<anim>.png` for full-screen art | frames larger than 128x128 px in area (the backdrops) get a 1x strip instead of the 8x sheet and strips |
| `<entity>__<anim>.png` | 8x strip with ms labels, onion skin, 3x row, and a duration timeline |
| `<entity>__wheel.png` | all 16 directions |
| `<set>__icons.png` | icon grids on PANEL |
| `lineup.png` / `lineup_tier2.png` | every frame at 3x on BG |
| `<boss>__assembled.png` | every assembled boss frame at 3x, labelled by animation |
| `*__before.png` | snapshots taken before the polish pass, for comparison |
| `scene.png` | mock gameplay over the game's own starfield; layout in `art/tool/scene.lua` |

## Pixelorama round trip

The text sources in `art/src/` stay the master copy. Pixelorama is a review
surface and the place for hand touch-ups.

### Sources to `.pxo`

```
"runtime\love-11.5-win64\lovec.exe" art\tool --no-previews --pxo
```

- **What it writes:** `art/pxo/<entity>.pxo` for every entity that has no
  `.pxo` yet. Each project has:
  - one layer named after the entity
  - one frame per animation frame, in manifest order
  - per-frame durations from the source (stored as fps multipliers)
  - one tag per animation
  - the 26-color "Orbit Defender" project palette, in RGBA mode
- **Overwriting:** an existing `.pxo` is never overwritten, because it may hold
  hand edits. Use `--pxo-force` to regenerate everything.
- **Format source:** replicated from a project saved by Pixelorama v1.2.4
  (`pxo_version` 8) through the MCP bridge.
- **Verification:** generated files were opened in Pixelorama (`open_file`,
  `get_animation`, `read_pixels`, `get_image`) and re-saved with
  `save_project`.

### `.pxo` back to sources

```
"runtime\love-11.5-win64\lovec.exe" art\tool --from-pxo=<entity>
```

- **What it writes:** `art/pxo/<entity>.from-pxo.lua`, a source draft with one
  block per tag (and per layer). Grids use the shared key, and durations come
  back in ms.
- **What it reads:** both generated files and files saved by Pixelorama
  (deflated entries, cels smaller than the canvas or offset).
- **Off-palette pixels:** any pixel that is not fully transparent or an exact
  palette color stops it with exit 1. The error lists the frame, layer,
  position and color, for example `#FF0000 alpha 255 is not a palette colour`.
- **Merging:** paste the changed frames into `art/src/<entity>.lua` and run the
  normal build. The build re-validates everything and fails loudly on anything
  outside the palette.
- **Verified:** for `interceptor`, `drone` and `enemy_pellet`, the
  sources-to-`.pxo`-and-back trip reproduced every grid row identically, after
  a Pixelorama re-save.

### The MCP-only route

If the tool can't be used, it still works through the bridge:
1. `read_pixels` returns each frame as a char grid plus a hex palette.
2. Map each hex value to its palette name, then to the shared key character.
3. Paste the result into the source and build.

## Deviations from the brief

- **Light on rotating frames:** flight-heading frames use overhead
  (symmetric) light instead of upper-left. The brief asks for nearly flat,
  symmetric shading under rotation, so this is in its spirit. Static sprites
  keep upper-left light.
- **Creature frames:** taller than the bodies and wider than their widest
  bend, to hold the bank lean, the lunge stretch and the wake in one sheet.
  The ship-era 23x19 frame is gone.
- **Sniper bolt:** has 4 heading frames like the flyers, because aimed shots go
  in any direction.
