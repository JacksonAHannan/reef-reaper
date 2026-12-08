# Art queue

The owner (2026-11-30): "I want all art to be queued up for the art bot." The
jobs in order. An art agent takes the first open job, does it to `STYLE.md`'s
rules (hand-drawn in Pixelorama through the MCP; the `.pxo` is the master;
scripts only check and build; `lovec art/tool --check` passes; only its own
files staged; commit, never push; no game named anywhere), ticks it here in
the same commit, and reports. Each job's contract (sizes, pivots, sockets,
animation names) is in `STYLE.md` or in the job itself; the code is written
to it.

The bar for everything: the bioluminescent jellies and comb jellies
(`drone`, `diver`), translucent and layered, light only in `_glow`, strobing
with the music. Bosses go further.

## Open

41. [x] **The rest of the Steam store art** (2026-12-07, readiness A3, ART6;
   sizes and rules in research/steam-store-assets.md; the owner approved
   capsule concept C with three notes: two overlapping Rs coloured as on the
   start screen when lit; the early jellyfish enemy behind the Rs, framing
   them, with arms from its bell as on its sprite; streams of enemies on
   either side heading toward the Spitfin). Masters and exports live in
   git-ignored `research/steam-capsules/` (one copy on this disk: the owner
   backs it up); nothing of it is committed. Each piece hand-drawn in
   Pixelorama, game sprites and capsule C's own pixels spliced at 1x:
   - `library_hero.pxo` -> `library_hero_3840x1240.png`: 480x155 art px at
     8x. **No text.** Capsule C's scene recomposed wide: the Spitfin in the
     centred safe area (860x380 px: art px 186-293 x 54-101), streams of
     drone and diver jellies from both sides heading toward it, the giant
     jelly rising below, the light shafts and the depth bands.
   - `library_logo.pxo` -> `library_logo_1280x320.png`: 320x80 art px at
     4x on transparency: the mark (the app icon's two Rs, REEF's lit magenta
     in front of REAPER's lit violet, the drone jelly behind them, its bell
     over them and its arms down the sides) and the title's letters lit as
     in the capsules' `title_lit`. (Drawn at 256x64 art px at 5x: the
     same 1280x320.)
   - `app_icon_184.pxo` -> `app_icon_184x184.jpg`: 46x46 art px at 4x,
     **full bleed** (the JPG has no alpha: deep water to the edges, no
     rounded corners), the app icon's two Rs and jelly redrawn at 46.
   - `shortcut_icon_256.png`: `art/pxo/app_icon_64.pxo` exported at 4x
     (PNG, its transparent corners kept; Steam makes the .ico from it).
   - Optional, not drawn: the page background (1438x810).
   - Done (2026-12-07, ART6): all four drawn and exported to
     `research/steam-capsules/` (its README says how each was built). The
     hero's 155 rows cut the giant jelly at its rim; the title's old band is
     left empty for Steam's logo overlay. Preview:
     `research/art6-store/store_preview.png`. For the owner: the logo with
     the mark or letters only (the master's two mark layers hide); back up
     `research/steam-capsules/` (one copy).

42. [x] **Health and chitin bars of their own, a health icon, the bars at
   the creature** (2026-12-07, readiness A8, W52). Today the HUD's health
   bar borrows `fill_meat` (the growth bar's flesh), the chitin bar
   `fill_jaw` tinted mint (ui_hud.lua), there is no health icon, and the
   bars over the creature are drawn rectangles (fx_world.lua
   fx.drawChitinPips, placed by clarity.lua `Clarity.barPlace`).
   - `ui_bar` gains `fill_health` and `fill_chitin`: 12x7 like the other
     fills, the same three-slice (nineSlice left 4, right 4), drawn inside
     the frame's trough with both caps inside it (art/src/ui_bar.lua).
     ui_hud.lua draws the health bar `ui.bar(hp / hpMax, x, midY, HP_BAR,
     "fill_health", fx.hpFlash)` and the chitin bar `"fill_chitin"`
     without the mint tint. Health reads apart from the growth bar's meat.
   - `hud_icons` gains `health` (8x8, pivot 4,4, appended to `names` so the
     older frames keep their numbers), drawn left of the health bar
     (ui_hud.lua; in the compact layout left of the health's number, the
     `full` and `compactW` widths grown by its 26 px).
   - `creature_bars` (new sheet): every anim one 16x6 frame, pivot 0,0, laid
     over each other: `frame` (the void backing, a 1 px rim round both
     bars), `health` (the fill at x 1-14, y 3-4), `chitin` (x 1-14, y 1),
     `chitin_spare` (the same, mint: a spare layer). fx.drawChitinPips draws
     `frame` at (x - rim, chy - rim) scaled to k (Clarity.barPlace's
     numbers unchanged: BAR_W 14, HP_H 2, CHITIN_H 1, a 1 px gap), each fill
     clipped to its share; the alpha, the hit's flash, the low-health pulse
     and the critical coral of the empty part stay the code's.
   - `chitin_pips` is retired but **left in place**: tests/test_assets.lua
     still requires its anims; a code change drops it from the test and
     art/src/index.lua. (Done 2026-12-08, ART10.)
   - Done (2026-12-07, ART6): `fill_health` ember lit pink over
     ember_dark, `fill_chitin` mint lit pale over mint_dark; the `health`
     heart in ember with a coral_mid rim (frame 10); `creature_bars` as
     above (the troughs panel and rule; the health fill ember over
     coral_mid). The backing is drawn one art pixel (k) out, not `rim`, so
     it matches the art's 1 px rim; the hit flash still draws the code's
     ivory rectangles, and the rectangles stand in without the sheet.
     `darkEdges` on `fill_health` and `frame` (drawn inside a frame / a
     VOID backing). Previews: research/art6-health/.

43. [x] **The companions' sprites** (2026-12-07, readiness A11, W56; the
   owner's readability complaint). About 14 companions are drawn in shapes
   (fx_arsenal.lua fx.drawExpansion) and so get a mint ring instead of the
   ally line round their outline (fx_arsenal.lua allyLines). Each gets a
   sheet `ally_<kind>` with a looping `idle` (and `idle_glow` where it has
   light), facing up, pivot at the centre, in the allies' own mint, ivory
   and amber light (as `hatchling`, `louse`). The code then passes `art =
   "ally_<kind>"` in clarity.lua `Clarity.allies` (fx.allyArt falls back to
   the ring while a sheet is missing) and draws the sprite in place of the
   shapes; the mint line then follows the silhouette by itself. Sizes (art
   px; the shapes' radius r is in world px, 3 a pixel):
   `ally_firefly` 5x5 (Firefly Squid, r 4), `ally_polyp` 7x7 (Polyp Ring),
   `ally_egg` 5x5 (Egg Clutch; drawn at 0.25 alpha while it regrows),
   `ally_urchin` 9x9 (Sea Urchin, spines), `ally_puffer` 11x11 with `idle`
   small and `puff` (while `g.puffer.puff > 0`), `ally_cucumber` 9x5 (Sea
   Cucumber), `ally_hare` 9x7 with `squirt` (while `g.hare.squirt > 0`),
   `ally_lamprey` 7x7, `ally_cookiecutter` 7x5, `ally_pearl` 5x5 (Pearl
   Orbit), `ally_turtle` 9x9 (Sea Turtle), `ally_seed_pod` 7x7 (Seed Pod;
   the code scales it as it swells), `ally_fruit` 7x9 (Fruiting Body, a
   bulb on a stalk; scaled as it swells), `ally_lure` 5x5 (Lure Gut, amber
   light). The Comb Ring stays a code-drawn mint ring.
   - `mend_motes` (the Cleaner Wrasse's mending, an enemy's) redrawn in
     rose (fx_enemies.lua fx.MEND, #FF9EC4: coral and magenta_light steps),
     frames, sizes and anims unchanged; the code then drops its recolour
     shader in the normal palette (fx_enemies.lua, the wrasse's mending)
     and keeps it only for the colour-blind one (fx.MEND_CVD).
   - Done (2026-12-07, ART6): all 14 sheets, each one frame of `idle`
     (2 for the Firefly Squid's arms), in mint, ivory, haze and amber;
     `ally_puffer` `puff` and `ally_hare` `squirt` one frame each;
     `idle_glow` on the Firefly Squid and the lure only (tests/
     test_ally_light.lua now asks a glow of the seven older allies and those
     two). Clarity.allies passes `art`, `anim` (puff, squirt) and `k` (the
     Seed Pod's and Fruiting Body's swell, Clarity.podK / fruitK); the line
     (fx_arsenal.lua drawLine) and the glow take `k`. The shapes stay as the
     fallback. mend_motes: mint_dark to coral_mid, mint_mid to coral, mint
     to magenta_light, mint_light to ivory. Previews: research/art6-allies/.

44. [x] **The champions' new moves' poses** (2026-12-07, readiness A9, W53;
   champions.lua; the sheets of job 25, layers `body` and `glow`, frame
   sizes unchanged):
   - `champ_bellwether` `peal`: about 5 frames once, 1100 ms in all
     (Champions.PEAL.TELL): a longer, deeper swell than `toll`, two rings
     drawn in toward the shell, brightest at the end. Code: fx_enemies.lua
     fx.poseOf plays it while `a.tollT and a.peal`, by `a.tollTell -
     a.tollT`; `toll` otherwise.
   - `champ_coiler` `spit`: 3 frames once, 600 ms (Champions.COIL.SPIT and
     SPIT_FIRST): the jaws parting, then wide on the spit. Code: while
     `a.state == "coiling" and a.spitT`, by `COIL.SPIT - a.spitT`.
   - `champ_tyrant` `brake`: 3 frames once, 650 ms (Champions.LUNGE.SNAP),
     `faces = "up"`: fins flared forward, the tail fanned, the lights
     thrown forward, settling as its second lane is marked. Code: while
     `a.state == "lungetell"` after a chained rush braked (champions.lua
     `lunge(state, e, L.SNAP, nil)`: `a.lungeTell == LUNGE.SNAP`), by
     `SNAP - a.lungeT`, turned to `a.lungeAim + pi/2` as `lunge` is.
   - Done (2026-12-07, ART6): `peal` (200 x 4, 300) is the toll's frames
     with its rings run inward (an outer ring at the frame's edge, then two,
     then the inner one, then none, the shell at its brightest); `spit`
     (200 x 3) the rear's jaws with the idle's blue light, the gape coral
     and an ivory flash (no magenta); `brake` (200, 200, 250) the fins
     flared forward past the eyes and the tail fanned, the head's light
     brightest first, the third frame the idle's pose. Wired in fx.poseOf;
     tests/test_form_poses.lua checks all three. Previews:
     research/art6-champs/.

45. [x] **The beat's tells** (2026-12-07, readiness A10, W55; beat.lua):
   - `tell_volley` `pulse`: a softer lane tell for a volley than the
     sniper's coral dashes; 3x6, pivot (1, 0), its long axis pointing south
     (+y), 2 frames looping, tiled along the aim line every 12 px as
     `sniper_telegraph` is. Code: fx_enemies.lua drawTelegraphs uses it for
     a fish with `a.volley`, the sniper's own charge keeping
     `sniper_telegraph`.
   - `tell_column` `wall`: the wall a sweeping column leaves (Swarm.COLUMNS,
     today told by the whoosh alone); 7x12, 3 frames looping, meta
     nineSlice top 3 and bottom 3 (stretched over the column's height),
     chevrons pointing +x, the way it crosses (flipped for a column leaving
     the right wall). Code: fx_events.lua's `sweepwarn` with `e.column`
     keeps it at the column's x from the formation's top to the creature's
     floor for Swarm.COLUMNS.WARN s, until the column starts across.
   - Done (2026-12-07, ART6): `tell_volley` (coral_light caret over two
     coral points, stepping down a half tile on the second frame) reads
     as a chain of small arrows where the sniper's are dashes;
     `tell_column` a coral line with a coral_mid trail, stepping 2 px +x a
     frame, chevron caps top and bottom. sprites.lua drawNineSlice takes an
     optional frame (its quads cached per frame); fx_events.lua `sweepwarn`
     with `e.column` pushes onto fx.columnWarns, which drawTelegraphs draws
     at alpha 0.85 and drops after Swarm.COLUMNS.WARN.
     tests/test_assets.lua requires both. Previews: research/art6-tells/.

46. [x] **The boss trophies' art** (2026-12-07, readiness A12, W60; unblocked: W60 merged; trophies.lua, the
   owner's picks on research/boss-trophies.md: after every boss three of its
   trophies are offered and one is taken; they replace the grafts, job 13).
   Fifteen trophies, five a boss. Each def in `Trophies.DEFS` borrows a
   card's icon and picture (`borrow =`) until its own exist; trophies are
   not drawn on the creature (no overlays, no stages). Two things each:
   1. its **icon** in `icons_items`, named `trophy_<id>` (the body screen's
      TROPHIES row and the HUD's cue row draw it at 40 px and 20 px, so it
      reads small);
   2. its **card picture**, a plate on a new `card_hd_34` (and `_35`), framed
      `trophy_<id>`: the boss's own part, cut free and glowing, on the
      boss's water. The pick draws it in the keystone frame.
   When a trophy's icon and picture are done, set its `borrow =` to
   `"trophy_<id>"` (trophies.lua; the only code edit; `cardArt` falls back
   to the name). Its deepened copy (II) shares them.
   | Boss | Trophy (`<id>`) | What to draw | Borrows now |
   |---|---|---|---|
   | Lantern Queen | Nematocyst Barb (`barb`) | a coiled stinging thread, venom-green tip | stinging_cells |
   | Lantern Queen | Charged Fringe (`fringe`) | the bell's fringe, crackling tips | static_wake |
   | Lantern Queen | Clear Mesoglea (`mesoglea`) | a glassy, near-clear lump of bell | phantom_fins |
   | Lantern Queen | Polyp Bud (`polyp`) | a polyp on a stalk, budding a tiny medusa | coral_heart |
   | Lantern Queen | Flaring Rhopalia (`rhopalia`) | a light organ, amber, flaring | lantern_bulb |
   | Rift Gulper | Distending Stomach (`stomach`) | a stretched pouch, shots glowing inside | gulping_hide |
   | Rift Gulper | Elastic Gullet (`gullet`) | the throat ring, stretched wide | gastric_jaw |
   | Rift Gulper | Loose Hinge (`hinge`) | the two jaw bones, unhinged | thrashing_jaw |
   | Rift Gulper | Caudal Lure (`lure`) | the tail's pink lure | lure_gut |
   | Rift Gulper | Cranial Plate (`plate`) | the skull plate, dark with lit lines | nacre_bulwark |
   | Dread Squid | Deep Eye (`eye`) | the giant eye, its pupil fixed | predators_eye |
   | Dread Squid | Photophore Belt (`belt`) | a band of photophores, some lit | photophore_spit |
   | Dread Squid | Lateral Line (`line`) | a line of sensing pores along flank skin | calm_eye |
   | Dread Squid | Embracing Arms (`arms`) | eight arms curling in round a point | leech_tendrils |
   | Dread Squid | Jet Funnel (`jet`) | the siphon, a burst of water out | escape_reflex |
   The grafts' plates and icons (job 13) stay in the sheets and the `.pxo`
   masters, unused by the game since W60; a trophy may reuse a plate's
   drawing of the same boss part where it fits.
   Done (2026-12-07, ART7): pictures on `card_hd_34` (the Queen's five on
   Shallows water, the Gulper's five on Twilight) and `card_hd_35` (the
   Squid's five on Abyss water; master frames 5-9 are water only, unused),
   icons `icons_items` frames 322-336; every `borrow =` is now
   `"trophy_<id>"`. Previews: research/art7-trophies/.

47. [x] **The companions' idles animated and lit** (2026-12-08, the owner's
   picks on ART6's questions: "idles animated before 1.0" and the companion
   glow "stronger now"). The 14 `ally_<kind>` sheets of job 43 each have a
   one-frame `idle` (two for the Firefly Squid), and only the Firefly Squid
   and the lure have an `idle_glow`.
   - Every sheet gets a looping `idle` of about 3 to 4 frames (a swim
     beat, pulse, wobble or spine sway that fits the kind), sizes, pivot
     and facing unchanged; `ally_puffer` `puff` and `ally_hare` `squirt`
     get 2 to 3 frames each.
   - Every sheet gets an `idle_glow`, frame for frame with its `idle`: the
     allies' mint lit contour and amber eyes (as `hatchling`, `louse`),
     brighter than ART6's two so a companion reads clearly in the Deep
     Dark. fx_arsenal.lua fx.drawAllyLight draws it additively at 0.9 when
     the water is dim; tests/test_ally_light.lua then asks a glow of all 14.
   - Same palette (mint, ivory, haze, amber); no computed pixels.
   - Done (2026-12-08, ART8): all 14 `idle`s loop 4 frames (167 ms), `puff`
     and `squirt` 2 each, all looping (the code picks frames by the clock,
     so a one-shot would sit on its last frame); every pose has its glow
     frame for frame, `puff_glow` and `squirt_glow` included. Code:
     fx.drawAllyLight draws `<anim>_glow` on that anim's frame (it drew the
     idle glow on the puffed body) and fades it with the ally (the Egg
     Clutch's regrowing egg). tests/test_ally_light.lua asks a glow of all
     21 allies, 3+ looping idle frames of the 14, and every `*_glow` with its
     body's frame count. A Deep Dark preview caught the Fruiting Body's glow
     going cyan (mint over haze, STYLE.md "The companions"); fixed.
     Previews: research/art8-allies/.
   - Follow-up (2026-12-08, the owner's picks on ART8's previews; done the
     same day, ART9): (1) the Puffer's and Seed Pod's glows fill the body
     faintly in its amber, so in the Deep Dark they read by their colour,
     not as a lit outline round a dark middle: `idle_glow` and `puff_glow`
     amber_dark over the amber body, amber_mid over the Puffer's belly;
     the Egg Clutch and Pearl stay outlines. Hand-drawn in Pixelorama.
     (2) Quicker swimmers, picked by eye: the Firefly Squid 100 ms a frame
     (the hatchling's), the Cookiecutter 110, the Lamprey 120 (at 100 its
     S-wave thrashes); glows alike. (3) Companions of a kind no longer swim
     in lockstep: clarity.lua Clarity.allyPhase(i) puts the i-th of a kind
     0.29 s ahead of the one before, by its place in its list (never
     random); its body (fx_arsenal.lua allySprite), glow and line add it,
     so they keep one frame. tests/test_ally_light.lua runs the draws:
     two polyps, eggs and lampreys on different frames, each glow on its
     body's. Previews: research/art9-allies/.

48. [x] **The Shapeshifter badge** (2026-12-08, ART12; the owner's pick:
   W75 renamed the `cards_won` achievement from its old name, so its badge,
   a cabinet of cards, no longer fits). `cards_won` in
   `art/src/achievement_icons.lua` and frame 38 (from 0) of its master redrawn
   on the same 64x64 frame: a creature caught mid-change, left half a violet fish,
   right half a cyan jelly, a zigzag of light down the seam, motes crossing,
   and four families' cards in the corners. Hand-drawn larger than a game
   sprite (a 1x splice of two creatures was tried and was too small to read).
   Id, Steam id and the other 43 badges unchanged. The 256 px upload and its
   locked copy (grey, 0.4 of the luma, as the other 43) are replaced in
   research/steam-achievements/ (the old pair in its v1/ folder). Previews:
   research/art12-badge/.

40. [x] **The drone jelly's tentacles attached to its bell** (2026-12-06,
   ART5; the owner: its tentacles "aren't attached to its bell"). The
   code hangs each tentacle under the body from its `meta.tentacles` root
   (row 13), but `_glow` lit only the stub's top row (12) on `drone` and
   `drone_adult` and neither row on `drone_elder`, so the root row showed
   as bare glow_dark between the lappets and the bright tentacle. Every
   `idle_glow` and `flight_glow` frame of the three forms now lights the
   stub down to the root, in the colour of its tentacle: glow_dark on the
   glow tentacles, magenta_mid on the adult's magenta pair, coral_mid on
   the elder's ember pair (glow_dark and coral_mid on both stub rows of the
   elder, keeping its travelling lights). Bodies, silhouettes, roots,
   frames and timings unchanged. Glow coverage: drone 0.46 to 0.50, adult
   0.49 to 0.53, elder 0.10 to 0.19. Preview: research/art5-jelly/
   (game render, mock and sheets at 1x and 4x, before and after;
   git-ignored).

39. [x] **Achievement icons** (2026-12-05, readiness A4, ART3; the list is
   `Achievements.LIST` in achievements.lua). One 64x64 badge per achievement
   in `art/src/achievement_icons.lua` (master `art/pxo/achievement_icons.pxo`),
   the anim named by the achievement's id, uploaded at 4x (256x256, nearest:
   Pixelorama's export at scale 4). Every badge shares one hand-drawn frame,
   copied: a glow_mid rim, a glow_dark inner rim, void cut corners (the
   store shows the square), deep water darkening downward. Creatures and
   bosses are their own sprites spliced in at 1x, rows unchanged; the rest is
   drawn by hand. Commit in batches.
   - Batch 1, the progression row (done): first_dive, past_shallows, abyss,
     first_giant, gulpers_bane, third_depth, apex. The 256 px uploads are in
     research/steam-achievements/ (git-ignored).
   - Batch 2, the creature row (done, 2026-12-06): win_spitfin, win_tiger,
     win_moray, win_medusa, win_deepshell, win_angler (one template: amber
     rays and a small fang crown round the creature's own sprite) and
     every_predator (all six in two rows).
   - Batch 3, the depth wins (done, 2026-12-06): twilight_win, rising_tide,
     abyssal_win, deep_wakes, the_bottom, one depth gauge (the five zones
     lit down to the depth won, an arrow there) beside the zone's own badge
     with its letters drawn on the plate.
   - Batch 4, the hunt row (done, 2026-12-06): feast, devourer, bottomless
     (fish skeletons: one, three, three sinking into a pit), unbroken (an
     amber chain), quick_kill (an hourglass run down), old_hunter (fifty
     tallies on a slab), endless_16 and endless_24 (the depth gauge lit and
     broken through at the floor, with the depth's digits), whaler (a
     harpoon over a rising tail fluke).
   - Batch 5, families, pearls and growth (done, 2026-12-06):
     family_ties and pure_blood (a big venom gem, a big step-cut ruby, over
     six level pips: four lit, all six lit), all_families (the seven family
     gems on a cord ring round a 4), pearls_1000 (a pearl in an open clam),
     pearls_10000 (a heap of pearls), fully_grown (the Workshop's bone ring,
     every knuckle lit, round the Spitfin), second_skin (the Spitfin beside
     its shed skin).
   - Batch 6, the cards row (done, 2026-12-06): first_variant (a
     gold-framed card glowing, amber rays), all_variants (four small cards
     in the GLOWING, NACRE, IRIDESCENT and ABYSSAL looks), cards_seen (a
     watching eye over three cards), cards_won (a trophy case of cards on
     two shelves), first_fusion (two cards streaming into one).
   - Batch 7, the book and the bosses (done, 2026-12-06): field_notes
     (an open notebook, a fish sketched in it), whole_book (the closed
     book, a fish on its cover), all_champions (the three champions' own
     sprites together), flawless_boss (a whole chitin plate over five full
     chitin pips).
   - For the owner: 44 confirmed; no locked images made. (achievements.lua
     lists 44; readiness A4 and O9 still say 43.) The locked state: if the
     store needs its own locked image, the owner picks whether that is
     drawn or a greyed copy of the badge.
   - Not wired: nothing in the game shows these yet (the RECORDS page's
     ACHIEVEMENTS grid is text). They could sit beside each name there at
     1x through sprites.lua (entity `achievement_icons`, anim = the id).
   - Reworked (2026-12-06, ART4), the seven the owner named weak, all
     hand-drawn on the same frame; new 256 px uploads in
     research/steam-achievements/ (the old ones kept in its v1/ folder),
     before and after in research/art4-badges/preview.png:
     gulpers_bane draws the reworked gulper (boss_gulper_head stunned +
     glow, spliced) with its jaw broken and pouch torn, not the old eel;
     pearls_1000 is a ribbed scallop fan with a pearl in it (the saucer
     dome gone); second_skin has the Spitfin rising out of a pale, hollow
     copy of its own outline, split down the back (no flaps at the head);
     all_champions puts the bellwether lit in front and the coiler and
     tyrant behind as dim shapes, eyes lit; fully_grown has the leviathan
     Spitfin pushed through a tight bone hoop, knuckles lit, a crack in it,
     amber rays; apex sets the fang crown on a pile of prey bones with rays
     behind; whaler is a raised fluke with a barbed harpoon driven through
     it, its rope and a splash. Weak spots: gulpers_bane is still dark at
     1x (the gulper is a dark boss); second_skin's pair stays small, since
     the Spitfin is spliced at 1x like every other badge.

38. [x] **The creature's readability sprites** (2026-12-05, readiness A6,
   ART3; W9's prototypes, clarity.lua and PLAN.md "The readability
   prototypes"). Hand-drawn, each `.pxo` the master:
   - `creature_core` (4x4, anim `core`): a 2x2 mint bead with an ivory
     glint in a rounded VOID rim; its hitbox is the bead, so Sprites
     centres it there.
   - `chitin_pips` (5x6, pivot {2,2}): a domed plate like the HUD's chitin
     icon in a VOID rim. Anims `full`, `empty` (the socket, haze and steel),
     `crack` (3 frames x 300 ms = Clarity.CRACK: an ivory flash split by a
     coral crack, the plate in two, the socket with coral flecks; no loop),
     `empty_low` (the socket in coral: none left).
   - Not drawn, decisions for the owner: (1) **no per-creature marker rim.**
     fx.drawCreatureMarker already draws the rim from the rig's own mesh in
     this frame's pose, one art pixel out, so it is the "shared 1-px rim
     rule" PLAN.md offers; a drawn rim row per creature and form could not
     follow the rig's bends and would be a sheet per creature and form to
     keep in step.
     (2) **No adult and leviathan forms at grown size.** The code scales
     them (growK 1.32, 1.74) and needs no new art to run; drawing them
     grown means a rig change and redrawing every form, a job of its own if
     the playtest finds x1.74 too blocky.
   - Wired 2026-12-06 by W30 (856d222, fx_world.lua and clarity.lua).
   - For the code (not art; fx_world.lua, a code agent): draw both in world
     units at k = Sprites.SCALE * worldPerPx(state), so one art pixel is a
     wave-1 art pixel on screen at every depth, snapped to whole pixels,
     with the present rectangles kept as the fallback when the sprite is
     missing. **Core** (drawCreatureMarker "core"): the frame's middle
     (2, 2) on the hitbox's middle, `love.graphics.draw(e.image, quad,
     cx - 2k, cy - 2k, 0, k, k)`. **Pips** (drawChitinPips): pitch 5k + k
     (the gap stays one art pixel), the row centred as now, its bottom row
     where the squares' bottom was. Kind `full` -> `full` at pa; `empty`
     -> `empty` at pa (the art is already dim, so no 0.35); `low == 2` ->
     `empty_low` at the beat; `crack` -> `crack` frame
     1 + floor((Clarity.CRACK - P.crack) / 0.3), clamped 1-3, so the
     flash's off beats (pipKind "empty") still blink it and a steady
     flicker plays it through. The pulse of the last plate (low == 1) is
     the alpha, as now. tests/test_assets.lua's anim list can take
     `chitin_pips = { "full", "empty", "crack", "empty_low" }` and
     `creature_core = { "core" }`.

37. [x] **Pixel glyphs for translation** (2026-12-05, readiness A5; W11's
   count in research/localisation-feasibility.md 2.1: the accented Latin,
   Cyrillic and typographic punctuation German, French, Spanish,
   Brazilian Portuguese, Indonesian, Swahili and Russian need; 72 in the
   caps and large fonts, 131 in the small). Drawn into each strip after
   its ASCII glyphs, in meta.glyphs order (UTF-8), keeping the 7-row (15
   for large) line. The `.pxo` is now each font's master.
   - Progress (2026-12-05, ART3): **`font_pixel` and `font_pixel_small`
     drawn** (the commit that adds this line). Caps: a 2-row accent over a
     5-row body, baseline unchanged; Ç a 6-row C over its tail; Æ Œ full
     height; Cyrillic full height. Small: accented letters take a 1-row
     accent, an empty row and a 3-row body, as the i, so no accent runs
     into a stem (an acute on a's right stem would be a d); è é ë ё keep
     the full e, ê's circumflex replaces its top, Й/й's breve sits in its
     open top, the cedillas hang in the descender rows; Cyrillic с у р as
     the Latin, д ц щ with tails, б ф with ascenders. Checked in a scratch
     render of French, German, Spanish, Portuguese and Russian sample text
     in the game's own fonts (ui_kit.lua buildFonts), wrapped at the
     game's line height: nothing crosses the line above (an ImageFont
     glyph can't); in the caps font an accent sits right under the line
     above's baseline row, as every capital's top already does.
   - Progress (2026-12-05, ART3): **`font_pixel_large` drawn** (the commit
     that adds this line): the same 72 at 2x with the ASCII glyphs' rounded
     corners, bone bands by row and slate shadow; a 4-row accent over a
     10-row body. Checked in a scratch render through Sprites:font (French,
     German, Spanish, Russian, tinted): the accents stay inside their line.
     All three fonts are done; the code notes below remain.
   - For the code (not art): Lang.canDraw is still nil (lang.lua: main.lua
     should set it from the fonts' hasGlyphs, so the pseudo-language
     accents only what draws); tests/test_layout.lua's font() and
     tests/test_assets.lua's glyphSet walk meta.glyphs a byte at a time
     (gmatch "."), which is right for the ASCII glyphs and wrong for the
     new ones (use utf8 iteration); art/tool/preview.lua fontSample does
     the same (its sample lines are ASCII only, so it still draws them).
     ui.drawTitle and the rainbow text print a byte at a time
     (localisation-feasibility.md 2.2).

36. [x] **A tier ornament on the card frame** (2026-12-05, the owner's pick:
   the card's tier, I, II or III, shown by a family-coloured ornament on
   the frame, not on the plate). `card_tiers`, anim `tier`, frames named
   `I`, `II`, `III` (24x6 each): a clasp set in the frame's bottom band
   holding one, two or three photophores, drawn once in a grey reference
   ramp that the code maps to the family's gem steps (STYLE.md "Tier
   ornaments"). Count carries the tier and colour the family, so it reads
   in grey like the rarity ladder.
   - Progress (2026-12-05, ART2): **drawn** (art/pxo/card_tiers.pxo, the
     master); preview for the owner in research/art2-tier-ornament/
     (drawn by a harness-only copy of the code below). Approved as drawn.
   - Progress (2026-12-05, W16): **wired** (sprites.lua Sprites:drawTier,
     main.lua ui.drawTierMark; tests/test_tier_ornament.lua). A fused
     card tall enough for the clasp lifts its name clear of it. A card
     face's variant label sits above the clasp and its footnote above the
     label (the owner, 2026-12-05; sprites.lua Sprites.cardFoot).
   - **For the code** (as wired):
     - **Colour:** at load, for each family, copy the sheet's ImageData and
       map its four reference colours exactly (#A3ABC6 haze -> glint,
       #66719A steel -> lit, #3B4569 slate -> body, #252F4A rule ->
       shadow) to the family's gem steps in STYLE.md's "Card frames by
       family" table (venom violet_light, violet, violet_dark,
       violet_deep; acid mint_light, mint, mint_mid, mint_dark; light
       amber_light, amber, amber_mid, amber_dark; spore amber_light, acid,
       acid_mid, acid_dark; ink glow_light, glow, glow_mid, glow_dark;
       blood coral_light, coral, coral_mid, coral_dark; shell ivory,
       bone_warm, haze, steel). Void and ivory stay. One Image per family,
       nearest filter, built once. These are the frame art's own colours,
       not the FAMILY COLOURS setting (the frames don't follow that
       setting either; the count reads without colour). A card with no
       family draws the greys as they are. (A plain multiply tint by the
       family's colour also works, as a fallback, but leaves the colours
       off the palette.)
     - **Place:** the family from `Pool.def(id).family`, the frame
       `tier` (1-3). Anchor the frame's centre (12, 3) at
       (x + w/2, y + h - 3 * 3): at Sprites.SCALE 3 its top-left is
       (x + w/2 - 36, y + h - 18), rows 2-5 lie exactly on the frame's
       4-art-px bottom band and rows 0-1 rise 6 px into the card. Draw it
       right after the frame, before the card's text.
     - **Where and how big:** the pick cards (ui.drawItemFace) and shop
       offers 120 wide or more (SH.miniFace): scale 3, on the frame's own
       pixel grid. Narrow offers (a shop of seven, under 120 wide): scale
       2 (top-left x + w/2 - 24, y + h - 12; at 3 the III clasp, 60 px,
       overruns the corner slices of a 90-wide frame). Not on short cards
       (h < SH.TALL_H: the tray's 84x82, where the name sits on the foot
       and the clasp covers it) nor the fanned stacks on the body (too
       small; their numerals stay). A fused card (SH.fusedFace) is always
       III: the first card's family, or skip it.
     - The amber numeral in the shop's label strip and the name's numeral
       on a pick card can stay (the owner's call); the pips under a
       picture-less pick card's name become redundant.

33. [ ] **The six new fish's adult and elder forms** (2026-12-05, the owner
   asked that the new fish be buffed as the older ones are; each form now
   has a trick, attackers.lua and game.lua Game.SHIELD, but draws its base
   art tinted). Sheets `<type>_adult` and `<type>_elder` for `shieldback`,
   `wrasse`, `coiler`, `chainjelly`, `latcher` and `eray` (main.lua
   fx.formArt picks them up by name: no code), each to its base sheet's
   contract (frame size, pivot, hitbox, every animation and its frames,
   `_glow`, sockets), the way `drone_adult` and `drone_elder` grow from
   `drone`: bigger, older, more light, and showing its trick. Latcher:
   adult a wider, ridged disc (it clings tighter); elder heavy jaws round
   it (it bites sooner). Coiler (its head; `coiler_body` too if the bands
   should match): adult more chevrons; elder a scarred, crowned head.
   Chain Jelly: adult a brighter, longer-burning nerve ring; elder a
   heavier bell with trailing filaments (it chains three). Shieldback:
   adult a thicker shell with more plates; elder a mirror-bright nacre
   shell (it turns spit back). Electric Ray: adult larger organs; elder a
   double honeycomb (two lines). Wrasse: aging only (no trick yet). The
   fish book shows the base art; the forms appear from the Twilight on.
   - Progress (2026-12-05, W2): **started**; nothing drawn yet. The
     base contracts every form must keep (frame size, then animations,
     each with a `_glow`): `latcher` 13x13 (idle, cling, flung);
     `shieldback` 17x17 (idle, block, cracked); `chainjelly` 14x13
     (idle, live); `eray` 17x18 (idle, charge); `coiler` 13x18 (idle,
     rear) and `coiler_body` 5x8 (segment, tail); `wrasse` 9x15 (idle).
     Precedent: `drone_adult`/`drone_elder` keep the base's 15x18 and
     pivot (7,7); `diver_elder` grows to 15x20 at the same pivot, so an
     elder may take extra rows below if its base's pivot and hitbox stay.
     Order: latcher first (its master `art/pxo/latcher.pxo` exists; start
     each form's .pxo as a file copy of the base master, clear the art,
     draw it bigger, older and lit, then from-pxo, check, build), then
     shieldback, chainjelly, eray, coiler, wrasse. Next: `latcher_adult`
     idle frame 1.
   - Progress (2026-12-05, W14): **Latcher drawn**: `latcher_adult` (a
     wider disc with three ridges, the pulse brighter, a magenta bead
     running down the disc's rims, a magenta gut; cling grips with 7 px of
     disc, a magenta light walking the contact row; glow 41-49%) and
     `latcher_elder` (heavy bone jaws curled round a dark, scarred disc,
     closing over the snout through the idle; milky eyes, an ember gut,
     fang glints only on the bite; glow 10-16%), both to the base contract
     (13x13, hitbox 2,3 8x7, idle/cling/flung with `_glow`). For the code:
     main.lua fx.poseOf plays cling and flung only when the art's name is
     `latcher` (and the Shieldback's facing, block and cracked only for
     `shieldback`), so the forms swim while clinging until that test reads
     the type; `coiler_body` has no form lookup.
   - Progress (2026-12-05, W14): **Shieldback drawn**: `shieldback_adult`
     (the crescent a row deeper and wider at its foot, five plates and a
     magenta_dark crest split by steel seams; a magenta light walks the
     plates horn to horn over the base's travelling light, the block's
     flare has a magenta heart, the cracked halves leak magenta; glow
     37-55%) and `shieldback_elder` (the fish darkened, a slate scar, dead
     grey gills, pearls grown along its back, one blinking ember, behind a
     mirror-bright nacre crescent; ember eyes and gut, one reflection
     gliding horn to horn; a block flashes the shell pale and throws
     magenta sparks back; glow 7-13%, the block 37%), both to the base
     contract (17x17, hitbox 2,3 13x12, faces down, idle 6, block 3,
     cracked 4, each with `_glow`). Weak spot: the elder's shell is the
     brightest body colour on any fish (its trick), so its glint reads
     faintly.
   - Progress (2026-12-05, W14): **Chain Jelly drawn**: `chainjelly_adult`
     (magenta gonads; the nerve ring lit end to end at rest with a magenta
     knot; a magenta crackle opposite the blue one each frame; live, the
     gonads flush magenta and magenta sparks fly; the inner tentacles
     magenta; glow 41-51%, live 82-84%) and `chainjelly_elder` (a heavier
     bell, a second margin row and trailing filaments; dead gonads, two
     scars, three eyes a side; three ember knots on the ring burning in
     turn, the eyes opening one at a time, all of them at once in the calm
     frame; live, an ember ring with ember_light knots; outer tentacles
     ember, inner n 9; glow 11-19%, live 50-52%), both to the base
     contract (14x13, hitbox 2,1 10x10, idle 5 and live 3 with `_glow`).
   - Progress (2026-12-05, W14): **Electric Ray drawn**: `eray_adult` (the
     organs spread over the disc's flanks to its pelvic edge with magenta
     cores, every cell lit and trading, a magenta light down the tail's
     fins; the charge blazes them to glow_light; glow 43-50%, charge 63-64%)
     and `eray_elder` (a darkened disc with a double honeycomb, two organs
     a side split by a dark seam, the cells dull slate and steel, its
     spiracles a second pair of eyes; ember eyes, one cell glinting at a
     time; the charge burns the front pair, the back pair, then both ember;
     glow 13-19%, charge 43-59%), both to the base contract (17x18, hitbox
     2,1 13x10, idle 6 and charge 4 with `_glow`). Weak spot: at rest the
     elder's organs read as a grey grille.
   - Progress (2026-12-05, W14): **Coiler drawn** (its head; `coiler_body`
     stays the base's, since main.lua draws no form of it): `coiler_adult`
     (two more cranial chevrons in magenta_dark, nested above and below the
     base's, flaring magenta as the running light passes; glow 49-53%) and
     `coiler_elder` (bone horns crowning the skull, riding to the jaw
     corners as it gapes, two slate scars; ember eyes and one dim running
     light; the rear flares ember instead of magenta; glow 6-7%, rear
     42-44%), both to the base contract (13x18, hitbox 1,2 11x11, neck 10,
     idle 4 and rear 3 with `_glow`).
   - Progress (2026-12-05, W14): **Wrasse drawn**: `wrasse_adult` (a
     magenta stripe end and tail tips; a magenta pulse climbs the streak
     against the base's falling one and flashes the eyes; magenta
     streamers; glow 39-45%) and `wrasse_elder` (the stripe broken, two
     scars, a parasite clinging at its gill with a blinking ember eye,
     milky eyes, one dim pulse; glow 16%), both to the base contract (9x15,
     hitbox 0,4 9x7, idle 6 with `_glow`). **All twelve forms are drawn.**
     Ticked when main.lua plays the Latcher's and Shieldback's poses for
     their forms (see above) and the owner has seen them in play.
   - For the code, done (2026-12-05, W15): forms match their base fish by
     name (main.lua `fx.baseName`, `fx.sheetFor`), so the Latcher's and
     Shieldback's poses play from the forms' sheets; a future form needs no
     code. The Coiler's body draws `coiler_body_adult` / `_elder` when a
     sheet of that name is drawn, else `coiler_body`. Left: the owner sees
     them in play.
   - Progress (2026-12-05, ART3, readiness A2): **Coiler bodies drawn**:
     `coiler_body_adult` (the base's ring with a magenta_dark chevron
     across it, pointing at the head like the adult head's; it flares
     magenta at the light's peak and fades magenta_mid, so a magenta pulse
     runs down the coil with the blue; the tail's taper carries a second
     chevron and a magenta spark before the lit tip) and
     `coiler_body_elder` (the wine band grown a row broader, a slate scar
     in the band above it; an elder's light, two flank pixels at rest, the
     rim glow_dark as the light passes, the flanks glow_mid at its peak;
     the tail tip lit only glow_mid), both to coiler_body's contract (5x8,
     pivot 2,2, faces up, link 4, segment 4 frames 120/100/140/100 and
     tail 1 frame 167, each with `_glow`). fx_enemies.lua fx.coilBody
     already draws them: checked in a scratch render of a coiling Coiler
     in each form (juvenile base, adult and elder each with its own body).
     Weak spot: the elder's scar is one slate pixel a ring and reads only
     close up; the elder reads as darker and dimmer rather than scarred.

35. [ ] **The creature's own spawn, lit for the dark depths** (2026-12-05,
   the owner: "creatures spawning from the player, like brood or undead,
   need their own glow art for dark levels"). In the Abyss and the dark
   waters (main.lua fx.drawDark: only light shows) the creature's allies
   must read at a glance, and read as its own, not as the swarm's. The
   game's language for an ally is the creature's mint (#80E0A2: the code
   already tints the risen fish and a stand-in fry mint, "so it reads as a
   friend, not a shadow").
   - First, a survey: render each spawn at depth 3 in the dark (the render
     harness, scratchpad/bossview_mine in the session's temp folder, its
     own save identity) and list which read and which do not: hatchlings
     (`hatchling`: Hatchery, Brood Hide), lice (`louse`: Carrion Lice),
     the hunting spores (Hatchery III, Husk Pod: find their art via
     cardfx/arsenal), the familiars (`remora`, `pilot_fish`, `bait_fish`,
     `halo_jelly`, `anemone_sprout`), and the Thrall keystone's risen fish
     (the undead: today any fish's own sprite drawn additively in mint).
   - Then, for each that fails, its `idle_glow` (and any other `_glow`)
     redrawn in Pixelorama: the mint ally light, strong enough to read at
     1x in the dark, its shape telling it from the swarm's glows (a ring,
     eyes, a crown of light: the artist's call, one language for all).
   - The undead get their own sheet `risen_glow`: a hand-drawn ghost-light
     overlay in three sizes for the fish's size classes (animations
     `small`, `medium`, `large`, 4 frames looping, pivot at the middle),
     drawn over the risen fish so any kind reads as risen. The coordinator
     wires `risen_glow` into main.lua fx.drawThralls when it lands.
   - Ticked when every spawn reads in the dark in a render and the owner
     has seen them in play.
   - Progress (2026-12-05, ART2): **drawn**; waits on the code pass below
     and the owner's look in play. The survey (render harness, wave 9 and
     the Deep Dark, every spawn near the creature and out in the dark;
     research/art2-spawn-dark/before_after.png): **none read.** Two causes:
     (1) code: the allies, the risen and the creature's spores are drawn
     before the depth light and the Deep Dark (main.lua drawWorld), and
     unlike the fish (fx.drawEnemyGlow) nothing of theirs is drawn again
     over the dark, so beyond the creature's pool they go dim or black;
     (2) art: their `idle_glow` was a pixel or two of eye light, specks
     even when redrawn over the dark. Redrawn (one language, STYLE.md
     "Familiars", "In the dark"): every ally's `idle_glow` is now a mint
     lit contour of its own body with amber eyes (`hatchling`, `louse`,
     `bait_fish`, `pilot_fish`, `remora`, `halo_jelly`, `anemone_sprout`;
     `cleaner_shrimp` left as it was: nothing in main.lua draws it). New
     sheet `risen_glow` (small, medium, large; 4 frames, 120 ms, looping,
     31x31, pivot 15,15): a halo of soul-light with a chasing pair of
     motes. With a harness-only pass drawing them over the dark, every
     ally and risen fish reads at 1x in both.
   - **For the code** (not wired): after fx.drawDepthLight and
     fx.drawDark in drawWorld, draw the allies' light again, additively,
     as fx.drawEnemyGlow does the fish's: each familiar, hatchling,
     louse, halo jelly (S.orbit) and anemone's `idle_glow` at the same
     frame, place and heading drawFamiliar uses; then the risen
     (fx.drawThralls's mint body again, and `risen_glow` over each,
     additive, its anim by the fish's manifest hitbox: max(w, h) <= 7
     small, <= 14 medium, else large; alpha fading with h.life as the
     body does). The creature's hunting spores are player globs (cardfx
     spores): in the Deep Dark draw them again over the dark too (the
     fx.drawDark comment says every shot is; only the enemies' are).

34. [ ] **The game's icon: a neon R** (2026-12-05, the owner's pick of four
   proposals: the neon R, over a reaper skeleton, the Spitfin's maw and the
   anglerfish's lure). It replaces job 30's Spitfin maw as the window and
   taskbar icon, and at release becomes the exe's icon and Steam's client
   icon. One letter R in the title logo's neon tubes (sheet `logo`,
   `assets/sprites/logo.png`: match its R's strokes and its violet, blue
   and pink) on a deep-water rounded square (`glow_deep`, a `glow_dark`
   rim, the corners transparent, as job 30's). Hand-drawn at each size,
   never scaled: `app_icon` 32x32 (the frame main.lua already loads with
   love.window.setIcon), `app_icon_16` 16x16, `app_icon_48` 48x48, and a
   64x64 master `app_icon_64` (the .ico's 256 px entry is it at 4x,
   nearest, made by the release build). Each must read on a light
   (#F3F3F3) and a dark (#202020) taskbar; at 16 px the tube is 2 px wide
   with a 1 px gap between strokes, and the glow never blurs the letter.
   Keep the maw's master in the repo under a new name (it may serve the
   store art later). Ticked when the owner has seen it on the taskbar.
   - Progress (2026-12-05): **drawn** (the commit that adds this line), by
     hand at each size in Pixelorama: `art/pxo/app_icon.pxo` (32),
     `app_icon_16.pxo`, `app_icon_48.pxo` and `app_icon_64.pxo` (the
     master), their `art/src/` files, the three new sizes registered in
     `art/src/index.lua` after `app_icon` (tier 3, no lineup), built to
     `assets/sprites/`. The R follows the logo's R: a stem, a square bowl
     with its outer corners cut, and a leg at 45 degrees that turns down
     into a foot under the bowl. The logo itself has no pink (its letters
     are blue tops and violet sides, lit by the lure), so the tubes run in
     three bands from top to bottom: blue (`glow_mid`, core `glow_light`)
     through the top bar, violet (`violet`, core `violet_light`) through
     the middle bar, pink (`magenta`, core `magenta_light`) down the legs.
     Dark edges (`glow_dark`, `violet_dark`, `magenta_mid`) at 32, 48 and
     64 keep each tube crisp on the water; no halo sits outside the letter.
     At 16 the tube is 2 px, one colour a band, a 1 px gap between the leg
     and the stem. The maw's master is kept as `art/pxo/app_icon_maw.pxo`
     (not built). Checked by preview at 1x and 4x on a light (#F3F3F3) and
     a dark (#202020) taskbar (`research/art2-app-icon/taskbar.png`,
     git-ignored), each PNG at its size with clear corners. Weak spots: the
     bands meet in hard lines across the stem and bowl (a neon sign's
     coloured sections, not a gradient); at 16 the blue reads lighter than
     the violet and pink. For the release build: pack the four PNGs into
     the exe's .ico (its 256 px entry is `app_icon_64` at 4x, nearest).
   - Redrawn (2026-12-06, ART4; the owner: "have two overlapping Rs that
     are colored the same as in the start screen when they're lit up"):
     the title's initials, two of the logo's R, at all four sizes, hand-drawn
     in Pixelorama again (same files, same sizes, so main.lua and the
     release's .ico packing are unchanged). The colours are the start
     screen's, measured on a title render (research/w29-renders): the title
     shader's hue drift turns drip_glow's lit letters magenta on the left
     and violet in the middle (REEF's R rims #A43FB0; REAPER's R, the one
     the lure lights, fill #38108F, rims #504CF6, tops #A89EF4), and the
     beat lifts them a step. In the palette: REEF's R in front, lower left,
     magenta (magenta_dark fill, magenta_mid rim, magenta_light on the
     edges that face up, as the logo lights its letters' tops); REAPER's R
     behind, upper right, violet (violet_dark, violet, violet_light). A
     ring of water (2 px at 64 and 48, 1 at 32) cuts the front R out of the
     back one; the square is unchanged. At 16 the Rs are 6x9 with solid
     2 px strokes, side by side, the front bowl biting 1 px out of the back
     stem, so both read as letters. Preview: research/art4-app-icon/
     taskbar.png (1x and 4x on #F3F3F3 and #202020; the old neon R is
     taskbar_v1_neon_r.png; git-ignored). Weak spots: at 32-64 the back R
     shows only the top of its stem, so it reads as an R by its bowl and
     leg; the front R's dark magenta fill is darker than the back R's
     violet, so the back one catches the eye first.
   - The jelly behind (2026-12-06, ART5; the owner: "Put the jellyfish
     enemy behind the two Rs to frame them"): the drone jelly, with job
     40's attached tentacles, drawn large behind the Rs at 64, 48 and 32 on
     a new `jelly` layer: its dome arches over the letters (coral_dark, a
     coral_deep inner rim, glow_mid radial canals, the rim lit from the
     upper left, the lit nub on top), the coronal band crosses behind them,
     and its tentacles (8, 6 and 4) hang from the lappets down both sides
     and through the gaps. The Rs sit on an `rs` layer above it, their
     pixels unchanged, keeping a 1 px ring of water and their counters
     (the back R's open counter filled with water so the dome doesn't show
     through its bowl); the masters are read with `--from-pxo --flatten`.
     At 16 there's no room behind the Rs, so the jelly is the icon's
     outline instead: a domed top with the nub and a patch of coral dome,
     the band, the lappet fringe and four tentacle tips, the Rs redrawn
     6x7 (2 px strokes, the same colours) side by side with 1 px of water
     between them. Preview: research/art5-icon/taskbar.png (1x and 4x on
     #F3F3F3 and #202020, before and after; git-ignored). Weak spots: the
     16 px Rs are two rows shorter than ART4's; at 32 the dome shows mostly
     at the upper left.

32. [x] **The studio logo: Ulysses Bloom Studios** (2026-12-05, the owner:
   "a pixel art version of James Joyce with a flower as an eyepatch for the
   logo, somewhat stylized but still recognizable"; credits as Ulysses
   Bloom, a nom de plume). Sheet `studio_logo`: a head-and-shoulders
   portrait, about 64x64 art px, shown 3x on a boot splash: round wire
   glasses, swept-back hair, moustache, bow tie or high collar, the long
   face and chin; a flower worn as the eyepatch over his left eye (a
   bloom: the name). Stylized to the game's pixel language and palette
   (the import holds to it), recognizable at a glance. Animations: `idle`
   (one frame) and `bloom` (about 6 frames at 10 fps: the flower opening,
   for the splash), with a `_glow` on the flower and the lenses. The
   wordmark ULYSSES BLOOM STUDIOS is set in the game's pixel font by code
   (no lettering in the art). The coordinator adds the splash; it falls
   back to the wordmark alone until the art lands. Do it after sheet 28's
   last cards, before card_hd_29.
   - Progress (2026-12-05): **drawn** (the commit that adds this line):
     `art/pxo/studio_logo.pxo` (layers `body` and `glow`, tags `idle` and
     `bloom`), `art/src/studio_logo.lua`, registered in `art/src/index.lua`
     after `app_icon` (tier 3, no lineup); 64x64, pivot (32,32). Joyce's
     head and shoulders in a medallion: a bone ring lit like the plates'
     dish ring round a violet_deep ground, the portrait carved in the bone
     ramp with the key light from the upper left: hair combed straight
     back from a high forehead, round wire glasses, a long face and narrow
     chin, a moustache and a small tuft under the lip, a wing collar, a
     violet bow tie, a dark coat. Over his left eye (the right-hand lens)
     a five-petalled coral flower with an amber heart on a dark patch
     filling the lens, its stem the patch's strap up to his temple with a
     mint leaf. `idle` one frame (full bloom); `bloom` 6 frames at 100 ms,
     once: a closed bud swells, parts round its heart and opens (the last
     frame is idle's); `idle_glow` and `bloom_glow`: a glint on the left
     lens, the lit petals and the heart. No lettering. Checked at 3x and
     1x by preview, body alone and with the glow added. Weak spots: the
     hair reads as a close cap more than a swept-back mass; the face is
     split sharply into a lit and a shaded half, more mask than modelled;
     the ears are faint; at 1x the flower is a coral dot. The medallion
     ring is an addition to the brief (it gives the logo one clean edge
     and passes the edge rule; the portrait alone would need darkEdges).

31. [ ] **The descent's five stops** (2026-12-05, the coordinator: the
   descent screen, descent.lua and main.lua ui.drawDescentCard, shows
   three text-only cards between depths in every run that beats a boss;
   every other choice in the game has a picture). One sheet
   `descent_events`, 5 frames of 84x28 art px (shown 3x on the card,
   252x84), in order whalefall, nursery, wreck, shrine, pearlbed (the
   subjects in descent.lua DEFS): a small scene each in the card plates'
   water and light, the plate style, no text and no border; each card's
   lamp colour hints at its key light (whale fall mint, nursery and pearl
   bed glow-blue, wreck amber, shrine violet). The code places the picture
   under each card's title rule and moves GAIN and COST down.
   - Progress (2026-12-05): **all five drawn** (the commit that adds this
     line): `art/pxo/descent_events.pxo` (layers `water`, `scene`,
     `light`; the water shared by all five), `art/src/descent_events.lua`
     (flattened), one animation `scene` with named frames `whalefall`,
     `nursery`, `wreck`, `shrine`, `pearlbed` (static; draw by name, as
     the card plates are). Whale fall: the skull, jaw, bared spine and
     ribs, the fleshed rear and flukes on a seabed mound, hagfish and bone
     worms, mint bacterial mats glowing round it. Nursery: translucent
     glow-blue eggs piled on a boulder, an embryo and a lit eye in each,
     two drifting up. Wreck: a hull broken in two, the bow raised, the
     stern settled with its cabin and a leaning mast, a lantern hung from
     it, meat spilling from the breach lit amber. Shrine: an altar of
     stacked long bones with a dark niche, a slab, two vertebra pillars
     and a great skull, violet light in the sockets and the niche,
     spilling on the seabed. Pearl bed: a great open clam, its nacre fan
     raised behind a pearl in its bowl, two small open shells with pearls,
     a closed one, loose pearls, the orient magenta_light and glow_light.
     Checked at 3x and 1x in previews; the flattened import matched the
     typed passes pixel for pixel. Weak spots: the wreck's bow reads as a
     long slanted plank more than a curved hull; the shrine's bones are
     close to stone at 1x; the nursery's eggs can read as blue bubbles.
     The whale fall shares no pixels with job 29's carcass (a different
     size and view); its design (skull left, ribs bared, fleshed rear,
     mint mats) is the carcass's starting point. Ticked when the code
     shows them and the owner has seen them.

30. [ ] **The game's window and taskbar icon** (2026-12-05, the coordinator's
   priority: the window still showed LÖVE's default heart; a release shows
   its own). One frame, 32x32, built to `assets/sprites/app_icon.png`;
   main.lua already loads that path with love.window.setIcon when it exists.
   It must read at 32 px in the taskbar and at 16 px in the title bar, on
   light and dark taskbars: one bold silhouette, few colours, strong edge
   contrast, no fine detail or text.
   - Progress (2026-12-05): **drawn** (the commit that adds this line):
     `art/pxo/app_icon.pxo` (one layer), `art/src/app_icon.lua`, registered
     in `art/src/index.lua` after `bg_menu` (tier 3, no lineup). The Spitfin,
     the starting creature, seen from above as the game shows it, its head
     filling a rounded square of deep water (`glow_deep`, a `glow_dark` rim;
     the corners transparent): violet flesh lit mint on the left, its gaping
     maw ringed with great ivory fangs, the acid glow deep in its throat,
     three violet eyes down each side, paddle pectorals, its body running
     off the bottom edge. Checked by preview on a light (#F3F3F3) and a dark
     (#202020) taskbar at 32 px and box-shrunk to 16 px, and loaded with
     love.image.newImageData (32x32, corners clear). Weak spots: below the
     maw the body is a plain violet trunk; at 16 px the fangs merge into a
     pale ring, so it reads as a monster's mouth more than as the Spitfin.
     Ticked when the owner has seen it on the taskbar.
   - Replaced (2026-12-05) by job 34's neon R; the maw's master is kept as
     `art/pxo/app_icon_maw.pxo` for the store art.

29. [ ] **A whale carcass** (2026-12-04, overnight; for the Whale Fall
   theme, still to be built in code: the content-depth plan's second
   batch). A whale fall on the seabed in the middle of the water, its
   scavengers feeding round it. One sheet `whale_fall` (layers `body` and
   `glow`), about 90x40 art px, pivot at its middle on the seabed: the ribs
   arching up out of a slumped body, bone and torn flesh, hagfish and
   snails on it, a few lit bacterial mats and bioluminescent worms in
   `_glow`; `idle` (4-6 frames looping: the mats' light breathing, specks
   of marine snow drifting down) and `bitten` (3 frames, once: a chunk
   torn away, flesh and light spilling, for when the creature feeds on it).
   The code then builds the theme on it.
   - Progress (2026-12-05): **drawn** (the commit that adds this line):
     `art/pxo/whale_fall.pxo` (layers `body` and `glow`), sheet
     `whale_fall`, 90x38 frames, pivot (45,33) at the middle of its
     sediment mound's top line (the seabed), no hitbox, no `faces` (seen
     from the side, skull to the left; mirror it for variety). The skull
     with its eye socket and rostrum, the lower jaw on the mound, the spine
     and six ribs bared and arching back, flesh shreds, the rear still
     fleshed and torn raw at its front, the flukes (one raised), hagfish,
     snails, bone worms' red plumes, mint bacterial mats and little blue
     worms on the mound, marine snow. `idle` 5 frames looping (260 ms
     each, 1.3 s): the mats breathe mint (one hand-placed grid coloured
     per frame), the worms flicker out of step, the snow sinks a pixel a
     frame. `bitten` 3 frames once (80, 120, 200 ms): a chunk torn from the
     rear's top, raw flesh and fat in the notch lit amber and fading, the
     chunk flung up and away with specks, the mats flaring; it ends on the
     notch. For the code: draw it with the pivot on the seabed line; its
     `_glow` additive as the fish's; play `bitten` once per feed, then
     `idle` (the notch heals between bites, as idle is whole). Weak spots:
     the rear flesh is one flat coral_dark mass (no folds); the mats are
     small at 1x; the shared design with job 31's picture is by eye only.
     Ticked when the theme uses it and the owner has seen it in play.
   - Used (2026-12-05): the Whale Fall theme draws it (main.lua
     fx.drawCarcass), its frame's foot on the control bar's top at the
     middle of the seabed (W87, 2026-12-08: its pivot there hid the mound),
     `bitten` once a bite, mirrored at random, its `_glow` drawn again
     over the depths' dark as the fish's (W88, 2026-12-08). At depth 3's
     zoom it reads small and dark: the owner's playtest will say whether
     it wants a larger master.

28. [ ] **The Convoy's carrier** (2026-12-04, overnight). attackers.lua
   Attackers.CONVOY: a laden carrier crossing the water ringed by its
   escort; it is drawn as the Brooder grown 1.8x (blocky). One sheet
   `carrier` at its size (about 26x24 art px), `faces = "up"` (the code turns
   it to its heading as it crosses): a big slow fish, its belly swollen
   with a hold of glowing roe or stolen meat lit in `_glow` (the prize),
   `idle` (4-6 frames looping). When it lands, the code draws it unscaled
   (attackers.lua's drawK goes) and sets `faces`.
   - Progress (2026-12-05): **drawn** (the commit that adds this line):
     `art/pxo/carrier.pxo` (layers `body` and `glow`), sheet `carrier`,
     28x30 frames, hitbox 4,5 20x19 (60x57 at 3x), anchor (14, 14.5) on
     the hold, pivot (14, 14), `faces = "up"`, two code-drawn tail
     streamers (meta.tentacles, glow, rooted at 10,26 and 17,26). A big
     gravid fish from above: a blunt head with eyes on its edges and a
     coral_dark lip, three lateral photophores a side, short violet paddle
     fins behind the eyes, a body swollen into a round translucent hold
     packed with roe (eggs of three sizes, amber_dark on coral_deep) either
     side of a backbone of glow_dark vertebrae, the membrane's sheen on its
     upper left and its shadow on its lower right, and a deep forked tail.
     `idle` 6 frames looping (200 ms each, 1.2 s): the pectorals row in
     pairs (out, half, back, back, half, out), the tail beats left and
     right, a band of amber light runs down the roe front to back in four
     steps with the backbone lit beside it, then the hold dims a beat and
     comes back (glow 34-36% of the body; the dim beat 29%). The light
     stays in `idle_glow` only. For the code: draw `carrier` at its own
     size (attackers.lua's drawK and the 0.8 box scaling go; cr.w, cr.h =
     60, 57 match the hitbox), turned to its heading as the jellies are
     (rot = heading + pi/2), `idle` throughout (the pulse lift falls on the
     fins' power stroke); its meat stays the Brooder's. Weak spots: upright
     and at 1x, the round hold over a narrow tail can read as a goblet or a
     turtle; the head's dark back stripe is plain; each side's roe is still
     close to a lattice. Ticked when the code draws it and the owner has
     seen it in play.

27. [ ] **The Electric Ray** (2026-12-04, Phase 3). game.lua `eray`
   (attackers.lua Attackers.RAY): charges in its slot, then sends a line of
   current down the whole water. It stands in as the Bombardier tinted
   yellow; its charge is interim sparks, its line the `bolt` chain over a
   glow (main.lua fx.drawRayLine). To the jellies' bar: a torpedo ray
   (round disc, two pale kidney-shaped electric organs either side of its
   head lit in `_glow`), `faces = "up"`: `idle` (4-6 frames looping, the
   disc's edge rippling), `charge` (3-4 frames looping: the organs
   brightening, sparks crawling the disc's rim). About 13x10 art px (39x30
   at 3x). If the bolt chain reads thin as a line across the whole water, a
   `ray_current` sheet the code tiles edge to edge (`run` 3 frames).
   - Progress (2026-12-04): **drawn** (the commit that adds this line):
     `art/pxo/eray.pxo` (layers `body` and `glow`), 17x18 frames, hitbox
     2,1 13x10 (ENEMY_TYPES eray, 39x30 at 3x), anchor (8.5, 6), pivot
     (8, 6), `faces = "up"`. A torpedo ray from above: a round dark disc
     in a glow_dark rim with violet mottles, the two kidney-shaped
     electric organs pale honeycomb (haze cells in steel) either side of
     the head, eyes and spiracles, a red gut showing through, pelvic lobes
     and a short tail with two dorsal fins and a caudal fin. `idle` 6
     frames looping (150 ms each, 0.9 s): the disc's margin ripples, a bump
     of the edge running front to back down both sides with its crest the
     only lit stretch of rim; the organs' cells shimmer, alternate cells
     trading (glow 40% of the body). `charge` 4 frames looping (70 ms
     each): the organs blaze glow_light, the whole rim lit dim, violet and
     blue-white sparks crawling down the rim from the snout on both sides
     (49%). Meat chunks `organ`, `wing`, `tail`. Its stand-in is gone from
     Game.ART_STANDIN. For the code: play `charge` while a.rayT (the
     charge), `idle` otherwise; the line stays the bolt chain over its
     glow. No `ray_current` sheet yet; draw one if a playtest says the
     line is thin. Weak spots: charging, the pale organs and their light
     read close to white; the tail's fins are single pixels.
   - Wired (2026-12-04, the code session): main.lua fx.poseOf plays `charge`
     while a.rayT. Ticked when the owner has seen it in play.

26. [ ] **The Latcher** (2026-12-04, Phase 3). game.lua `latcher`
   (attackers.lua Attackers.LATCH): a remora that dives at the creature and
   clings to it, slowing it, until a dash flings it off. It stands in as the
   Pilferer tinted pale green. To the jellies' bar: a remora (its sucking
   disc on its head is the reference: ridged like a sole), slim, its disc
   and fin edges lit in `_glow`, `faces = "up"`: `idle` (4 frames looping),
   `cling` (3 frames looping: flat to a surface, its disc pulsing, drawn
   with the disc toward +y so the code turns it onto the creature), and
   `flung` (2 frames: tumbling). About 8x7 art px (24x21 at 3x).
   - Progress (2026-12-04): **drawn** (the commit that adds this line):
     `art/pxo/latcher.pxo` (layers `body` and `glow`), 13x13 frames, hitbox
     2,3 8x7, anchor (6, 6.5), `faces = "up"`. A slim translucent remora,
     its disc on top of its head (violet_dark ridges over violet_deep
     grooves). `idle` 4 frames looping (160/120/160/120 ms: pectorals out,
     back, in, back, the tail beating each way; a pulse climbs the disc's
     ridges, glow 39-40%); `cling` 3 frames looping (120/90/140 ms): in
     profile, head to +x, the disc along its underside toward +y and
     pressed flat (its contact row 3 art px below the anchor), pulsing dim,
     bright, mid, the tail flicking; `flung` 2 frames (80/80 ms): tumbling
     belly-up along +x then head down, dazed and dim (15-19%). Meat chunks
     `disc`, `gut`, `tail`. Its stand-in is gone from Game.ART_STANDIN. For
     the code: `cling` turned so +y points into the creature, its anchor
     about 9 px out from the creature's edge; `flung` while dazed (spin it
     too if it reads stiff); `idle` swimming, turned to its heading. Weak
     spots: in `cling` the fish is a thin profile and the disc reads as a
     striped belly; `flung` has only two poses.
   - Wired (2026-12-04, the code session): main.lua fx.poseOf plays `cling`
     turned so its disc (+y) presses into the creature (rot = latchA +
     pi/2), clinging 9 px out from the creature's edge (attackers.lua), and
     `flung` spinning while dazed; swimming it turns to its heading as the
     jellies do. Ticked when the owner has seen it in play.

25. [ ] **The champions** (2026-12-04, the content-depth plan's Phase 4;
   champions.lua): one a depth, each one of the swarm's fish grown huge,
   now drawn as that fish's sprite scaled up (2.4x, 3.6x, 2.0x: blocky).
   Each its own sheet at its size, to the bar the bosses set (whole-body
   colour patterns strobing with the music, fx.light): `champ_bellwether`
   (a great Bellshell, its bell cracked with age and hung with barnacles;
   `idle`, `toll` 4 frames: the bell swelling and ringing), 
   `champ_tyrant` (a great Lanternfish, its photophores a crown of lights,
   `faces = "up"`; `idle`, `flare` 3 frames, `lunge` 2 frames streaked),
   `champ_coiler` (the Great Coiler's head, `faces = "up"`; `idle`, `rear`;
   its body reuses job 23's `coiler_body` segments, larger). The code then
   draws them unscaled (main.lua drawEnemy's a.drawK goes).
   - Progress (2026-12-04): **`champ_bellwether` drawn** (the commit that
     adds this line): `art/pxo/champ_bellwether.pxo` (layers `body` and
     `glow`), 37x35 frames, hitbox 7,5 23x23 (Champions.spawn's 69 px box
     at 3x), anchor (18.5, 16.5), pivot (18, 16), `faces = "up"`, five
     code-drawn tentacles from its stubs (meta.tentacles), meta.champion
     `"bellwether"`. A great nautilus: a dark red shell, coral_deep tiger
     stripes radiating from a coil that spirals out to the aperture, a
     coral_mid gloss on the upper left, two void cracks with chipped lips,
     six barnacles (three standing off the silhouette), an amber_dark hood
     with two eyes, five stubs. `idle` 8 frames looping (130 ms each, 1.04
     s): the light swings across the shell like a clapper, left to right
     and back; every stripe is lit, blue-white where the light is and
     violet where it is not, the rim and the bell's lip with it; the coil
     and siphuncle flare as it passes the middle, the cracks flicker
     violet, the barnacles' cirri glint in turn, the stubs lean against the
     swing. Glow 34% of the body. `toll` 4 frames once (200/200/200/300 ms,
     Champions.TOLL.TELL): the heart kindles magenta, the stripes go
     magenta_mid, magenta, magenta_light, a ring of light leaves the rim,
     then a second broken one; it ends brightest, held until the pellets.
     For the code: for a champion, draw `champ_<sheet>` unscaled when it
     exists (no a.drawK; its hitbox is already the champion's box); play
     `toll` by TOLL.TELL - a.tollT, `idle` otherwise; light it as the jelly
     bell is lit (fx.drawJellyBellArt: the body washed in the beat's hue,
     the glow in the opposite hue with a 4-way halo) so the pattern changes
     with the music; its meat stays the Bellshell's. Weak spots: the hood
     is a plain brown band; the glow share is at the jellies' low end; seen
     small, the stripes and coil can read as a wheel.
   - Progress (2026-12-04): **`champ_tyrant` drawn** (the commit that adds
     this line): `art/pxo/champ_tyrant.pxo` (layers `body` and `glow`),
     33x37 frames, hitbox 3,4 26x26 (Champions.spawn's 77 px box at 3x),
     anchor and pivot (16, 17), `faces = "up"`, meta.champion `"tyrant"`.
     A lanternfish from above: a blunt head with great silver eyes, its
     photophores grown into a crown of five lit spikes over a brow of
     lights, a dark back with a red gut showing through, a slate band of
     scales down each flank set with photophore sockets, swept translucent
     violet fins and a forked tail. `idle` 6 frames looping (180/140/180/
     180/140/180 ms, 1.0 s): the tail wags each way, a blue-white light
     runs down the photophore rows head to tail, the magenta crown pulses
     outward from its middle spike twice a loop (glow 39% of the body).
     `flare` 3 frames once (260/260/280 ms, Champions.FLARE.TELL): every
     light goes magenta, then ember, then ember_light with an ivory crown
     and the whole outline lit; it ends brightest, held until the bolts.
     `lunge` 2 frames looping (70/70 ms): fins folded flat, tail closed,
     the lights smeared down the body and dashes of light streaming behind
     it (48%). For the code: draw it unscaled (no a.drawK); `flare` by
     FLARE.TELL - a.flareT; `lunge` while state is "lunging" (turned to
     its heading, rot = heading + pi/2, as the small fish swim); `idle`
     otherwise, including the lunge's tell (the coral chevrons mark it);
     the jelly bell's music-tinted light, as for the Bellwether; its meat
     stays the Lanternfish's. Weak spots: the back is one dark shape (the
     light is all at its edges and crown); the crown spikes are single
     pixels in the body and read only through the glow.
   - Progress (2026-12-04): **`champ_coiler` drawn** (the commit that adds
     this line): `art/pxo/champ_coiler.pxo` (layers `body` and `glow`),
     27x36 frames, hitbox 5,5 17x17 (Champions.spawn's 52 px box at 3x),
     anchor (13.5, 13.5), pivot (13, 13), `faces = "up"`, meta.champion
     `"greatcoiler"`, meta.neck 22, meta.bodyK 2. A sea krait's blunt head
     marked with six nested chevrons from the snout back over the jowls,
     an amber lip, nostrils, ringed eyes on its edges, and a neck ringed in
     wine-red bands. `idle` 6 frames looping (240/100/140/200/220/260 ms,
     1.16 s): a tongue flicks out and forks, the throat swells a pixel
     either side; every chevron is lit and one light runs down them snout
     to neck (blue-white, a violet wake), into the neck's bands (glow 45%
     of the body). `rear` 3 frames once (200/200/300 ms,
     Attackers.COIL.REAR): all magenta_mid, then the jaws part on a coral
     gape with ivory fangs, then the gape wide with the chevrons banded
     magenta_light and magenta_mid; it ends brightest. For the code: draw
     it unscaled (no a.drawK); `rear` through coilrear as the Coiler's;
     lay coiler_body's segments at 2x (meta.bodyK) from meta.neck (22 art
     px behind the anchor), every coiler_body meta.link x 2, phased so the
     light runs on down from the neck; the jelly bell's music-tinted light,
     as for the other two; its meat stays the Coiler's. **All three
     champions drawn**; the job is ticked when the code draws them and the
     owner has seen them. Weak spots: at 2x the body segments are blockier
     than the head (a `champ_coiler_body` at this size would fix it); the
     head's outline is lit all round, so at rest it is close to a lit tube.

   - Wired (2026-12-04, the code session): champions.lua Champions.ART;
     main.lua fx.formArt draws each from its own sheet at its size (the
     grown fish only until it exists), fx.poseOf plays `toll`, `flare`,
     `lunge` (turned to its heading) and `rear`, fx.drawChampionLight lights
     it as the jelly bell is (a wash of the beat's hue, its glow haloed in
     the opposite hue), and fx.drawCoil lays the Great Coiler's body from
     its meta.neck and meta.bodyK. Ticked when the owner has seen them in
     play.
24. [ ] **The Chain Jellies** (2026-12-04, Phase 3). game.lua `chainjelly`
   (attackers.lua Attackers.CHAIN): pairs that leave their slots together
   and drift down, a current between them live and dim by turns. They stand
   in as the Pulse Jelly tinted cold; the current is the `bolt` chain over a
   cyan glow (main.lua fx.drawChain). To the jellies' bar: a small
   electric jelly (a box jelly's square bell is the reference), its rim and
   the knot of nerve under its bell crackling in `_glow`, `faces = "up"`:
   `idle` (4-6 frames, looping) and `live` (2-3 frames looping, the bell
   lit and sparking while its current runs). And, if the `bolt` pieces
   read too thin for a hazard across 240 px, a `chain_current` sheet the
   code chains between the pair (`live` 3 frames, a thick braided arc;
   `dim` 2 frames, a faint thread).
   - Progress (2026-12-04): **drawn** (the commit that adds this line):
     `art/pxo/chainjelly.pxo` (layers `body` and `glow`), 14x13 frames,
     hitbox 2,1 10x10, anchor (7, 6), `faces = "up"`, four code-drawn
     tentacles from the corners (meta.tentacles). A square box-jelly bell:
     its stomach hanging down the middle, gonads on its faces, an eye low on
     either side, the nerve ring along the margin. `idle` 5 frames looping
     (110/140/220/260/300 ms, the Crown Jelly's pulse: contracted, flared,
     relaxed), a crackle jumping round the bell a new place each frame, the
     knot under the stomach lit; glow 41-48%, body luminance 0.064. `live`
     3 frames looping (60/50/70 ms): the bell held contracted and lit
     through, the ring glow_light, its knot ivory, sparks thrown off.
     Meat chunks `bell_corner`, `stomach`, `tentacle`. Its stand-in is gone
     from Game.ART_STANDIN. For the code: play `live` while
     Attackers.chainLive(D), `idle` otherwise (the pulse lift applies, as
     for the jellies). No `chain_current` sheet yet: the bolt chain over its
     cyan glow may read well enough; draw one if a playtest says it is thin.
     Weak spots: the stomach reads as a straight red bar; at rest the bell
     is a plain box (no top curve).
   - Wired (2026-12-04, the code session): main.lua fx.poseOf plays `live`
     while Attackers.chainLive. Rendered. Ticked when the owner has seen it
     in play.

23. [ ] **The Coiler** (2026-12-04, Phase 3, with the Shieldback and the
   Wrasse). game.lua `coiler` (attackers.lua Attackers.COIL): an eel that
   rears in its slot, swims to the creature and rings it, the ring closing
   as it swims round; the creature dashes out as it tightens. It stands in
   as the Hookfang tinted warm, its ring and body drawn as interim coral
   dashes and ivory segments (main.lua fx.drawCoil). To the jellies' bar: a
   banded sea snake or a moray's long body (a banded sea krait is the
   reference), translucent, its bands strobing in `_glow`. Two sheets:
   `coiler` (the head, `faces = "up"`: `idle` 4 frames looping, `rear` 3
   frames, once: jaws open, bands flaring, the tell) and `coiler_body` (the
   pieces the code chains round the ring: `segment` 4 frames looping, a
   round body piece about 5x5 art px with a band; `tail` 1 frame). The code
   lays the segments round the ring behind the head, turning each along it.
   - Progress (2026-12-04): **drawn** (the commit that adds this line):
     `coiler` (art/pxo/coiler.pxo, layers `body` and `glow`): 13x18 frames,
     hitbox 1,2 11x11, anchor (6.5, 7.5) on the head, `faces = "up"`, a
     banded neck behind the head; `idle` 4 frames looping (300/120/160/320
     ms: a tongue flick, the throat swelling; one light runs snout, chevron,
     jowls, neck band), `rear` 3 frames once (200/200/300 ms, 0.7 s: it draws
     back, the jaws part on a coral gape and ivory fangs, the bands and eyes
     flare magenta). Glow 44-49% of the head. `coiler_body`
     (art/pxo/coiler_body.pxo): 5x8 frames, pivot (2,2) at the ring's
     centre, drawn like the head (toward the head is up); `segment` 4
     frames looping (120/100/140/100 ms: a banded ring 5 px across, its light
     strobing dim to blue-white), `tail` 1 frame (the ring tapering to a lit
     tip). Meat chunks `jaw`, `band`, `tail`. Its stand-in is gone from
     Game.ART_STANDIN. For the code: play `rear` through coilrear
     (REAR - a.rearT); lay the first segment 10 art px behind the head's
     anchor (coiler meta.neck), the rest every 4 art px (coiler_body
     meta.link), each turned along the ring, its frame phased by its index
     so the light runs down the coil, then the tail; drop fx.drawCoil's
     ivory squares (the coral ring of dashes stays: it is the warning).
     Weak spots: chained, the segments read as a string of rings more than
     a smooth body; the head is darker than its glowing segments.
   - Wired (2026-12-04, the code session): main.lua fx.poseOf plays `rear`
     through coilrear; fx.drawCoil lays `segment` round the ring behind the
     head (meta.neck, then meta.link), each turned along it, its frame
     phased by its index, then `tail`, at a champion's size for the Great
     Coiler; the coral dashes stay. Rendered. Ticked when the owner has seen
     it in play.

22. [ ] **The Cleaner Wrasse** (2026-12-04, Phase 3, with the Shieldback).
   game.lua `wrasse` (attackers.lua Attackers.MEND): a small quick fish that
   leaves its slot to mend the most wounded fish near it, beside it, then
   the next, then swims home. It stands in as a Lanternfish tinted mint,
   its mending drawn as interim mint motes and a ring (main.lua drawAliens).
   To the jellies' bar: a slender cleaner wrasse (the blue-streak cleaner
   wrasse is the reference: a black stripe nose to tail on pale blue), its
   stripe and fins lit in `_glow`. One sheet `wrasse`, `faces = "up"` like
   the jellies (it turns to its heading while it swims): `idle` (4-6
   frames, looping), and a sheet `mend_motes` (or frames on an existing
   effects sheet) for the mending: `mote` (3-4 frames, a mint speck that
   the code chains from the wrasse to its patient) and `ring` (a soft mint
   rim the code scales round the patient). About 9x7 art px (27x21 at 3x).
   - Progress (2026-12-04): **drawn** (the commit that adds this line):
     `wrasse` (art/pxo/wrasse.pxo, layers `body` and `glow`): 9x15 frames,
     hitbox 0,4 9x7, anchor (4.5, 7.5) at the body's middle (the fish is
     longer than its box), `faces = "up"`, two code-drawn streamers from
     the tail's tips. A slender translucent fish, its dark stripe the light
     (the blue streak) with a pulse running eyes to tail; `idle` 6 frames
     looping (120/100/140/120/100/140 ms: the pectorals row twice while the
     tail wags each way), glow 39-43%. `mend_motes` (art/pxo/mend_motes.pxo,
     group effects): 15x15 frames, pivot (7, 7); `mote` 4 frames looping
     (80/60/80/100 ms: a mint speck twinkling to a cross and back), `ring` 3
     frames looping (90 ms: a mint_dark rim 13 px across, a light chasing
     clockwise round it). Meat chunks `head`, `flank`, `tail`. Its stand-in
     is gone from Game.ART_STANDIN. For the code: chain `mote` from the
     wrasse to its patient (each its own phase, moving along the line) and
     scale `ring` round the patient, body then glow added, as the interim
     motes and ring are drawn now. Weak spots: mint is the player's colour,
     as the job asked; if the mending reads as the creature's, re-tint the
     motes in code (a glow or violet tint) or ask for them redrawn; at 3x
     the wrasse is a thin sliver, its fins single pixels.
   - Wired (2026-12-04, the code session): main.lua drawAliens chains
     `mote` from the wrasse to its patient every 5 art px, each on its own
     phase and drifting toward it, and scales `ring` round the patient
     (1.25x its size), each with its glow. Left mint (the job's ask) for the
     owner to judge against the player's colour. Ticked when the owner has
     seen it in play.

21. [ ] **The Shieldback** (2026-12-04, the content-depth plan's Phase 3,
   overnight on the owner's standing approval: fish built around the dash).
   game.lua `shieldback` (Game.SHIELD): a fish with a shell over its face
   that it turns toward the creature (about 1.1 rad/s); spits from within
   62 degrees of where it faces glance off, so it screens the fish behind
   it, and a dash bite goes through. It stands in as the Bonehelm's helm
   (Game.ART_STANDIN, tinted pale) with an interim arc drawn on the
   art-pixel grid (main.lua fx.drawShell). To the jellies' bar (translucent,
   layered, its light only in `_glow`, strobing with the music): a squat
   armoured fish, its face one curved plate of nacre (an armoured
   boxfish's or a pillbug's plates are references), soft glowing gills and
   fins behind it. One sheet `shieldback` (layers `body` and `glow`), drawn
   facing DOWN (+y) with its shell at the bottom, pivot at its body's
   centre, so the code turns it to its face (rot = face - pi/2):
   `idle` (4-6 frames, looping: fins sculling, the gills' light breathing),
   `block` (3 frames, once: the plate flaring where a glob glanced off).
   About 13x12 art px (the formation's 39x36 at 3x). When it lands, the code
   drops its stand-in and the interim arc and turns the sprite.
   - Progress (2026-12-04): **drawn** (the commit that adds this line):
     `art/pxo/shieldback.pxo` (layers `body` and `glow`), 17x17 frames,
     hitbox 2,3 13x12 (anchor (8.5, 9), the body's centre), pivot (8, 9),
     drawn facing +y, `meta.faces = "down"`. `idle` 6 frames looping
     (150/120/120/140/200/170 ms): the pectorals scull in turn and the tail
     sways a pixel; one light travels from the tail down the two plate
     seams into the shell and sweeps its crest blue-white to violet at the
     horns; the gills breathe. Glow 36-48% of the body, body luminance
     0.081 (the jellies' range). `block` 3 frames once (70/110/160 ms): the
     shell flares blue-white from its middle throwing sparks, the flare runs
     out to the horns, then settles; the fins flinch back. The shell is dark
     nacre (a steel rim, a violet_dark crest, a violet_deep inner edge), its
     iridescence all in `_glow`, not pale. Meat chunks `shell_shard`,
     `plate`, `fin`. Its stand-in is gone from Game.ART_STANDIN. For the
     code: turn it with `rot = a.face - pi/2` about the anchor; play `block`
     once from fx.shellFlash; drop fx.drawShell's interim arc (the shell is
     in the sprite: its front rim 5.5 art px ahead of the anchor, its horns
     wrapping about 80 degrees either side, a little wider than ARC's 62).
     Weak spots: the seams' travelling light is subtle at 3x on frames 2-3;
     `block`'s first frame whitens the whole shell for its 70 ms.
   - Wired (2026-12-04, the code session): main.lua fx.poseOf turns it to
     its face (rot = face - pi/2) and plays `block` once from fx.shellFlash;
     fx.drawShell keeps only the cracked-open marker (dim shards, the shell
     cracking under spit since b2497f8). The job is ticked when the owner
     has seen it in play.
   - Asked (2026-12-04, the art agent, after b2497f8): a `cracked` loop
     (with its `_glow`) for the Game.SHIELD.OPEN seconds the shell is
     cracked open (a.shellOpen > 0), in place of fx.drawShell's interim
     shards: the crescent split down its middle with a piece gone, dark
     cracks across both halves leaking light, the face and mouth behind it
     exposed and lit as the weak point, the halves jittering apart; same
     frame, pivot and hitbox as `idle`.
   - Progress (2026-12-04): **`cracked` drawn** (the commit that adds this
     line), on `art/pxo/shieldback.pxo` after `block`: 4 frames looping
     (120 ms each), same 17x17 frame, pivot, hitbox and facing (+y). The
     crescent split down its middle with its front piece gone, void cracks
     across both halves leaking blue-white light in turn, the mouth behind
     exposed and lit coral round an ivory heart, the halves a pixel further
     apart every other frame and a chip falling; the shell's own light is
     out. `idle` and `block` are unchanged. For the code: play `cracked`
     while a.shellOpen > 0 (turned like `idle`) and drop fx.drawShell's
     dim shards. Weak spot: the break is small at 3x (the gap is 1-3 art
     px); the fins keep idle's first pose.
   - Wired (2026-12-04, the code session): main.lua fx.poseOf plays
     `cracked` while a.shellOpen (turned like `idle`); fx.drawShell draws
     nothing once the art has it.

18. [ ] **Attack effects** (the owner, 2026-12-04: the late-wave attackers'
   attacks "more visually coherent with the rest of the style of the
   game"). main.lua `fx.drawAttackTells`, `fx.drawNewTells` and
   `fx.drawLobs` (e482ccd) draw the warnings on the art-pixel grid and the
   attacks as interim shapes. Five sheets, hand-drawn in Pixelorama (layers
   `body` and `glow`), registered in `art/src/index.lua` (effects); the
   code wires them (not the art job). In order:
   1. `torchfin_beam`: `segment` (a tile laid along the beam) and `muzzle`;
   2. `bombardier_sac`: `fly` (the lit sac in flight) and `burst` (filling
      the 58 px landing ring);
   3. `rift_crack`: `tell` (the seabed crack the Riftworm strikes from);
   4. `shadowfin_shadow`: `grow` (the shadow under the creature, no glow);
   5. `tell_chevron`: `mark` (an ivory arrowhead the code tints ember or
      amber).
   Each with its `_glow` where it shines; each source header is the wiring
   contract (STYLE.md "Attack effects").
   - Progress (2026-12-04): **`torchfin_beam` done** (the commit that adds
     this line): `segment` 3 looping frames, 16 px tiles (an ember rim,
     an ember_dark sheath, a magenta body, an ivory core; the streaks pour
     outward 5 px a frame), `muzzle` 3 (the bloom at the fish, the middle
     frame the flash). Next: `bombardier_sac`.
   - Progress (2026-12-04): **`bombardier_sac` done** (the commit that adds
     this line): `fly` 2 looping frames (a magenta sac in an ember rim,
     wobbling 7x9 to 9x7), `burst` 5 (rupture, a spore cloud, nine lobes
     reaching the 58 px ring with an ember rim in dashes, wisps, specks),
     one 39x39 frame. Next: `rift_crack`.
   - Progress (2026-12-04): **`rift_crack` done** (the commit that adds
     this line): `tell` 3 looping frames, a jagged seam 24 px across
     between dark lips, its ember and amber hot clusters jumping along it,
     sparks rising. Next: `shadowfin_shadow`.
   - Progress (2026-12-04): **`shadowfin_shadow` done** (the commit that
     adds this line): `grow` 4 progress frames, a soft dithered blob
     growing and sharpening into the ray's own silhouette (23x14), void
     with a dithered rim, no glow. Next: `tell_chevron`.
   - Progress (2026-12-04): **`tell_chevron` done** (the commit that adds
     this line): `mark` 2 looping frames, a 5x5 chevron along +x in the
     neutral steps for the code's ember or amber tint. **All five sheets
     drawn.** Next: the code wires them (each header is the contract); the
     job is ticked when the owner has seen them in play.
   - Wired (2026-12-04, the commit that adds this line): main.lua
     `fx.effectSprite` (a body, then its halo and glow added at the depth's
     light) draws the beam's muzzle and segments (every other one flipped
     across the beam), the sac in flight, the Riftworm's crack and the
     Shadowfin's shadow by progress; `Effects.addSprite` takes a scale,
     alpha and glow for the sac's burst at its ring; `fx.tellChevrons` and
     `fx.tellChevronArc` lay chevrons down the Hookfang's lane, up the
     Riftworm's column, along a flank sweep's lane and along the Torchfin's
     two arcs, the lanes' edges still. Each falls back to the old shapes
     without the art. Left: the owner seeing them in play. The agent's
     weak spots to look at: the burst reads as a wreath of puffs, the
     muzzle's flash frame is mostly white, the crack is a little noisy.

20. [ ] **Tiger, the tiger shark** (the owner, 2026-12-04: "rework the art and
   creature model for the harpoon eel to a tiger shark called 'Tiger'"; their
   pick: glowing tiger stripes). It replaces `lancer` as the creature
   `harpoon_eel` (creatures.lua `art = "tiger_shark"`, falling back to
   `lancer` until it is built; `lancer` stays, the Moray's fallback too).
   Three sheets, hand-drawn in Pixelorama (layers `body` and `glow`), each a
   growth form: `tiger_shark` (the pup: the title, the roster, the Shallows),
   `tiger_shark_adult` (the Twilight), `tiger_shark_leviathan` (the Abyss).
   The contract is `lancer`'s, so nothing in play changes but the look:
   frame 19x34, pivot (9, 15), hitbox (7, 11, 5, 8) (the dash and every
   collision keep it), `faces` up; animations and timings as lancer's:
   `idle` 3 frames looping (160, 130, 170), `bank_left` 2 (70, 90),
   `dash_left` 2 (67, 103: the lunge, its jaws open for the snap), `flame` 3
   (the bubble wake, kept for the contract), each with its `_glow`, and the
   seven family idles (`idle_venom`, `_acid`, `_light`, `_spore`, `_ink`,
   `_blood`, `_shell`: the stripes in each family's light, as lancer's carry
   theirs); `meta.sockets` on every frame (core, crest, fin_l, fin_r, gill_l,
   gill_r, maw, spine_l, spine_r, tail), placed on the shark's own anatomy
   (the maw at the snout's tip, the fins at the pectorals, the tail at the
   caudal fin). The look: a tiger shark seen from above, facing up, a dark
   slate body with layered shading, its tiger stripes its light organs
   glowing amber across its back and fins (in the glow, strobing in places
   as the jellies' lights do: the art bar, STYLE.md), pale eyes, a broad
   blunt snout; the adult longer-finned and more striped, the leviathan
   scarred and its stripes brighter. Its swim rig is a fish's (main.lua
   fx.RIGS tiger_shark: 7 joints), so the tail does the swimming. Its three
   grafts (graft_harpoon_eel_*) stay unless they clash with it.
   - Progress (2026-12-04): **`tiger_shark` (the pup) done** (the commit
     that adds this line): a slate shark in a teal rim, broad blunt snout,
     pale eyes on the head's edges, swept pectorals, a steel dorsal blade
     with its shadow, a forked tail; amber_dark bars swept back at the
     flanks, lit amber_mid in the glow with a pulse running down them, the
     dorsal tip the core light; the lunge gapes ivory teeth round a coral
     throat that flash amber_light; the seven family idles draw the bars as
     each family's pattern. Next: `tiger_shark_adult`.
   - Progress (2026-12-04): **`tiger_shark_adult` done** (the commit that
     adds this line): drawn over the pup; each pectoral a row longer with a
     second bar, a taller dorsal blade, the bars crossing the midline with
     thin bars between them and banding the tail; magenta gill slits (the
     adult's signal); a brighter pulse with an amber_light centre. Next:
     `tiger_shark_leviathan`.
   - Progress (2026-12-04): **`tiger_shark_leviathan` done** (the commit
     that adds this line): drawn over the adult; the darkest body, healed
     haze scars across the head and through the back bars (the glow breaks
     where a scar cuts a bar), a notch torn from the dorsal, long
     interlocking fangs on the lunge, magenta_light eyes; the bars' pulse
     peaks white-hot over darker resting steps. **All three sheets drawn.**
     Left: the owner seeing the Tiger in play. The agent's weak spots to
     look at: the open jaws read a little like a grin from straight above;
     the adult's and leviathan's family idles are the pup's patterns (with
     small additions) on the same outline; the swim rig's bend was not seen
     in the game, only in previews.

19. [ ] **The Harpoon Eel's snap** (the owner, 2026-12-04: "a cone extended
   out for a 'bite' on each dash", in place of its harpoon and round burst;
   game.lua dashBurst). main.lua `fx.drawSnaps` draws an interim cone on the
   art-pixel grid: a coral wedge, ivory jaw edges that snap shut down its
   middle in about 0.1 s, then fade (0.22 s; a gorging snap amber and 0.32 s).
   One sheet, `eel_snap`, hand-drawn in Pixelorama (layers `body` and
   `glow`): `snap` (the jaws opening along a cone 70 degrees wide and closing,
   about 5 frames, not looping; teeth on both edges, the bite's flash where
   they meet) drawn pointing along +x, its pivot at the cone's point, so the
   code turns it to the dash's aim and stretches it to the snap's length
   (152 px, and the gorge's 334 px half-circle: a `gorge` animation of its
   own, wider). The Eel's palette (art/src/lancer.lua). Then the code wires
   it in place of the interim cone.
   - Progress (2026-12-04): **drawn for Tiger as two sheets** (the commit
     that adds this line), the Tiger's own jaws (art/src/tiger_shark.lua):
     `tiger_bite` (54x63, pivot 1,31) `bite` 5 frames once (50, 30, 50, 50,
     40): the jaws open on the cone's edges (+-33.7 deg, reach 51 art px),
     swing (+-18.4, smear trails), shut down the midline with the flash in
     the glow, dissolve, specks; `tiger_gorge` (90x171, pivot 5,85) `gorge`
     5 frames once (70, 40, 80, 70, 60): the jaws flung open to 180 deg
     (reach 81), sweeping in at +-45, shut with an amber flash, dissolving,
     specks. Each with its `_glow`; `meta.reach`, `meta.edge` (the jaws'
     angle per frame) and `meta.split`; each header is the wiring contract
     (scaling, and turning each half as its own quad for a wider bite).
     Next: the code wires them in place of `fx.drawSnaps`; ticked when the
     owner has seen them in play.
   - Wired (2026-12-04, the code session): main.lua `fx.drawBiteSprite`, by
     the headers' contract (turned to the aim, k = reach over the drawn
     reach, the open frames stretched across up to 20 degrees past their
     drawn edge, wider bites as two halves turned outward; the gorge never
     stretched across); fx.drawSnaps keeps its interim wedge only without
     the art. Rendered at every frame: a plain bite, an 80-degree bite, a
     gorge and a 130-degree gorge. The job is ticked when the owner has seen
     it in play.

14. [x] **Gulper boss art** (the eel boss reworked, 2026-12-02;
   `research/gulper-rework.md` section 6 is the contract; the owner's look,
   "ultra-black, lit lines"). Nine sheets, hand-drawn in Pixelorama
   (`art/pxo/boss_gulper_*.pxo`, layers `body` and `glow`, every animation
   with its `_glow`), registered in `art/src/index.lua` (tier 2, bosses).
   The code (gulper.lua `Gulper.T`, main.lua `fx.drawGulperArt`) draws each
   from its sheet as soon as it exists. In order, most visible first:
   1. `boss_gulper_body` (28x308): the skin strip the spine bends;
   2. `boss_gulper_head` (80x40, pivot 40,20): the anchors in
      `meta.anchors` (snout, hinge, throat, plate, gill, neck, eye); any
      that miss the spec's numbers are reported for the code;
   3. `boss_gulper_jaw1` (34x10) and 4. `boss_gulper_jaw2` (38x10): the
      bones, `idle`, `tell`, `lit`;
   5. `boss_gulper_pouch` (64x32): `idle`, `full`;
   6. `boss_gulper_lure` (24x24): `idle`, `flash`, `dark`;
   7. `boss_gulper_organ` (20x20): `idle`, `broken`;
   8. `boss_gulper_bulge` (32x32): `idle`;
   9. `boss_gulper_fx`: `snap`, `jet`, `suck`.
   Each is checked in the render harness (the reel and the swallow) and
   committed on its own. STYLE.md "Gulper boss (rigged parts)" has the
   contract and what is drawn.
   - Progress (2026-12-02): **`boss_gulper_body` done** (the commit that
     adds this line): `idle` 2 frames, 26 px at the neck to a 4 px whip,
     the violet back rim, fin-ray fringes, myomere chevrons and the
     lateral organs pulsing in turn. In the harness reel it bends smoothly
     and keeps its back up; on the tightest bends the mesh (the full 28 px
     wide) folds, a code matter. Next: `boss_gulper_head`.
   - Progress (2026-12-02): **`boss_gulper_head` done** (the commit that
     adds this line): `idle` 3, `tell` 2, `stunned` 1, `plateless` 3; every
     anchor lands on the spec's numbers (STYLE.md). Checked in the reel and
     the swallow. For the code: `Gulper.T.head` still holds the eel's
     72x48 (the neck reads -0.45 x w); shut, the mouth's triangle under the
     beak shows water unless the pouch's `idle` is drawn at gape 0. Next:
     `boss_gulper_jaw1` and `boss_gulper_jaw2`.
   - Progress (2026-12-02): **`boss_gulper_jaw1` and `boss_gulper_jaw2`
     done** (one commit: the code draws them only as a pair): `idle` 1, `tell`
     2, `lit` 2. In the lash the outer bone heats ember with white-hot
     teeth while the hinge bone stays steel (only its joint knob warms),
     so the safe pocket reads. Next: `boss_gulper_pouch`.
   - Progress (2026-12-02): **`boss_gulper_pouch` done** (the commit that
     adds this line): `idle` 1, `full` 2. On the fan it reads as a slack
     dark skin, then a violet-lit balloon with veins branching to a lit
     lip (the reel's engulf, the swallow's balloon). Next:
     `boss_gulper_lure`.
   - Progress (2026-12-02): **`boss_gulper_lure` done** (the commit that
     adds this line): `idle` 3, `flash` 2, `dark` 1; it flashes ember at
     the whip's tip through the V's tell. Next: `boss_gulper_organ`
     (20x20, `idle`, `broken`), then `boss_gulper_bulge` (32x32, `idle`)
     and `boss_gulper_fx` (`snap` 48x48, `jet` 16x16, `suck` 24x8: one
     sheet has one frame size, so 48x48 frames with the jet and the suck
     centred, their boxes in `meta`; the code does not draw it yet).
   - Progress (2026-12-02): **`boss_gulper_organ` done** (the commit that
     adds this line): `idle` 3, `broken` 1. In the reel the three clusters
     read as lit swellings on the strip, apart from the lateral dots. Next:
     `boss_gulper_bulge` (32x32, `idle`), then `boss_gulper_fx`.
   - Progress (2026-12-02): **`boss_gulper_bulge` done** (the commit that
     adds this line): `idle` 3. In the swallow render it reads as a glossy
     egg in the widened strip with the creature dim inside. Next:
     `boss_gulper_fx` (48x48 frames: `snap` 3, `jet` and `suck` centred,
     their boxes in `meta`).
   - Progress (2026-12-02): **`boss_gulper_fx` done; all nine sheets
     drawn** (the commit that adds this line): `snap` 3, `jet` 3, `suck` 2,
     every frame 48x48 with the jet's and the suck's boxes in `meta.boxes`
     and the snap's centre in `meta.snapFrom`. **For the code:** main.lua
     doesn't draw `boss_gulper_fx` yet (the snap at the lips, a jet at each
     gill slit as it fires, suck streaks aimed at the mouth while the pouch
     balloons).

15. [x] **Dread Squid art** (the final boss reworked, 2026-12-02;
   `research/squid-rework.md` section 9 is the contract: the design, the
   three acts and the palette are in the sections before it). Nine sheets,
   hand-drawn in Pixelorama (`art/pxo/boss_dread_*.pxo`, layers `body` and
   `glow`, every animation with its `_glow`), registered in
   `art/src/index.lua` (tier 2, bosses). The code (dreadsquid.lua
   `Dread.T`, the geometry; main.lua `fx.drawDread`, stand-ins until then)
   is wired to each sheet by the code side after it lands, so until then
   each is checked on its own at 1:1 and 2x. In order:
   1. `boss_dread_eye` (64x48, pivot 32,24): `shut`, `watch`, `open`,
      `stunned`, `burst` 4;
   2. `boss_dread_pupil` (12x28, pivot 6,14): `idle`, `narrow`;
   3. `boss_dread_mantle` (100x220, pivot 50,210): `idle` 2, `code_left`
      4, `code_right` 4, `flare` 2; its glow carries the photophore rows;
   4. `boss_dread_arm` (24x120, a strip on a mesh): `idle`, `lodged`,
      `dark`, `severed`;
   5. `boss_dread_wall` (52x64, tiling): `idle`, `flash`;
   6. `boss_dread_club` (32x32, pivot 16,16): `idle`, `strike`, `retract`;
   7. `boss_dread_beak` (40x40, pivot 20,20): `closed`, `opening` 3,
      `chomp` 2, `broken`;
   8. `boss_dread_decoy` (40x30, pivot 20,15): `idle`, `gaze`;
   9. `boss_dread_fx`: `slam` (48x48, 3), `chomp` (40x40, 2), `cone`
      (48x160).
   Each is committed on its own. STYLE.md "Dread Squid (rigged parts)" has
   the contract and what is drawn.
   - Progress (2026-12-02): **`boss_dread_eye` done** (the commit that adds
     this line): `shut` 1, `watch` 2, `open` 2, `stunned` 2, `burst` 4,
     the pupil's clip rows in `meta.aperture`. Next: `boss_dread_pupil`.
   - Progress (2026-12-02): **`boss_dread_pupil` done** (the commit that
     adds this line): `idle` 2, `narrow` 2. Checked over the eye at 3x,
     centred, followed off-centre and clipped to `watch`'s aperture. Next:
     `boss_dread_mantle`.
   - Progress (2026-12-02): **`boss_dread_mantle` done** (the commit that
     adds this line): `idle` 2, `code_left` 4, `code_right` 4, `flare` 2;
     the eye's centre in `meta.eye` (the pivot plus 10 rows), the 16
     photophores in `meta.photophores`, the chevron field in `meta.code`.
     Checked on its own at 1:1 and 2x, body with the glow added and the
     glow alone (Last Light). For the code: the head's flesh stops at the
     eye's centre row, so the arm bases or the beak's ring cover the sides
     below it. Next: `boss_dread_arm`.
   - Progress (2026-12-02): **`boss_dread_arm` done** (the commit that adds
     this line): `idle` 2, `lodged` 2, `dark` 2, `severed` 1, the torn end's
     last row in `meta.stump`. Checked on its own at 1:1, 2x and 3x, body
     with the glow added and the dark act's glow alone (a chain of pink
     rings). Next: `boss_dread_wall`.
   - Progress (2026-12-02): **`boss_dread_wall` done** (the commit that
     adds this line): `idle` 2, `flash` 3 (once), one seamless tile with
     `meta.tile`, pivot on the wall's line. Checked on its own at 1:1, 2x
     and 3x and tiled. For the code: nothing in dreadsquid.lua marks the
     moment a ring fires, so `flash` needs a hook (or a short magenta tell
     before the ring, if one is wanted). Next: `boss_dread_club`.
   - Progress (2026-12-02): **`boss_dread_club` done** (the commit that
     adds this line): `idle` 2, `strike` 1, `retract` 2, pointing along +x
     with `meta.stalk` and `meta.tip`. Checked on its own at 1:1, 2x and 4x.
     Next: `boss_dread_beak` (40x40, pivot 20,20: `closed`, `opening` 3,
     `chomp` 2, `broken`).
   - Progress (2026-12-02): **`boss_dread_beak` done** (the commit that adds
     this line): `closed` 2, `opening` 3 (progress frames), `chomp` 2,
     `broken` 1; the crown's radius in `meta.ring` and the arm bases in
     `meta.bases`. Checked at 1:1 and 4x, and at 3x in place under the eye
     and the mantle. Next: `boss_dread_decoy` (40x30, pivot 20,15: `idle`,
     `gaze`).
   - Progress (2026-12-02): **`boss_dread_decoy` done** (the commit that
     adds this line): `idle` 3 (an uneven flicker), `gaze` 2. Checked at 1:1
     and 6x, and at 3x on dark water beside the real eye. Next:
     `boss_dread_fx` (`slam` 48x48 3, `chomp` 40x40 2, `cone` 48x160).
   - Progress (2026-12-02): **`boss_dread_fx` done; all nine sheets drawn**
     (the commit that adds this line): `slam` 3, `chomp` 2, `cone` 3, every
     frame 48x160 with each effect's box in `meta.boxes` and the beam's ends
     in `meta.beam`. Checked at 1:1 and 4x, the chomp over the beak's
     `chomp` and the cone stretched from the eye. **For the code:** main.lua
     draws the eye, pupil, mantle, arm, wall and club sheets (7fece3e); the
     beak, the decoy and the fx are still stand-ins.

12. [ ] **Card frames by family** (the owner, 2026-12-02: "change the borders
   to the color of the card family"; their pick, the ornament ladder):
   `card_frames` anims `<rarity>_<family>` (common, rare, epic, keystone x
   venom, acid, light, spore, ink, blood, shell; 28 frames) and
   `crown_<family>` (7), and a new `ui_gems` (one 11x11 gem a family) for
   ui.drawGems. Colour by family, rarity by ornament, in grey too; acid and
   spore pulled apart, shell a pearl. The code wires them (main.lua
   drawFrame and ui.frameFor already look for them).
   - Progress (2026-12-02): **frames, crowns and gems done** (the commit that
     adds this line): all 28 frames, the 7 crowns and the 7 gems hand-drawn
     in Pixelorama (`art/pxo/card_frames.pxo` is now the master, frames
     6-40; `art/pxo/ui_gems.pxo`); `ui_gems` registered in
     `art/src/index.lua`. STYLE.md "Card frames by family" has the ladder,
     the palette table and the crown contract. Review sheets (scratchpad
     report, 160x220 and 252x330 panels, colour and grey) checked at 1:1.
     Next: the code wires them; then the owner's review. The job is ticked
     when the owner has seen them in play.

13. [ ] **The grafts' art** (retired with the grafts, W60, 2026-12-07: the
   boss trophies, job 41, take their place; the plates and overlays drawn
   left the build 2026-12-08, PROGRESS.md "Retired art"). (grafts.lua, 2026-12-02: after the first boss its
   body breaks into parts offered as cards; each creature has three paths, a
   tentacle, a lantern and a bell, and after the second boss the path grows
   one of two ways). Each def's `art =` borrows a picture until its own
   exists. In order:
   1. the 18 plates, one per creature path (a path's two variants share
      it), on `card_hd_21` and `card_hd_22`, frames named
      `graft_<creature>_<path>`; the boss part grafted on that creature,
      doing its work on a prey fish drawn fresh; icons in `icons_items` from
      frame 194, named the same. When a path's plate and icon are done, set
      its `art =` to `"graft_<creature>_<path>"` (the only code edit);
   2. the 18 overlays drawn on the creatures (`graft_<creature>_<path>`
      entities, stage1 the path; the tentacle at the tail, the lantern at
      the crest, the bell over the back), as the `mut_*` sprites are;
   3. the variants' stages (stage2 variant a, stage3 variant b).
   STYLE.md "Graft plates" has the contract.
   - Progress (2026-12-02): **plate 1, graft_moray_bell** (a new
     `card_hd_21` frame 1, copied from sheet 20's master with its scenes
     cleared and registered in `art/src/index.lua`; `icons_items` frame
     194; its `art =` set; the commit that adds this line). Its prey (a
     tilefish) measures 0.40. Next: sheet 21 frames 2-10 in their gems'
     order (2 SHELL glass_medusa_bell, 3 ACID spitfin_tentacle, 4 INK
     spitfin_bell, 5 INK harpoon_eel_bell, 6 VENOM glass_medusa_tentacle,
     7 ACID deepshell_tentacle, 8 LIGHT spitfin_lantern, 9 SPORE
     anglerfish_tentacle, 10 anglerfish_lantern with its gems redrawn
     LIGHT), then `card_hd_22` for the other eight (two BLOOD, four LIGHT,
     two SHELL), icons from 195.
   - Progress (2026-12-02): **plates 2-3, graft_glass_medusa_bell and
     graft_spitfin_tentacle** (`card_hd_21` frames 2-3, `icons_items`
     frames 195-196; their `art =` set; the commit that adds this line).
     Their prey (a herring, a bluefish) measure 0.44 and 0.42. Next:
     `card_hd_21` frame 4 (INK, spitfin_bell), icons from 197.
   - Progress (2026-12-02): **plate 4, graft_spitfin_bell** (`card_hd_21`
     frame 4, `icons_items` frame 197; its `art =` set; the commit that
     adds this line). Its prey (a trumpetfish) measures 0.44. Next:
     `card_hd_21` frame 5 (INK, harpoon_eel_bell), icons from 198.
   - Progress (2026-12-02): **plate 5, graft_harpoon_eel_bell**
     (`card_hd_21` frame 5, `icons_items` frame 198; its `art =` set; the
     commit that adds this line). Its prey (a boarfish) measures 0.39.
     Next: `card_hd_21` frame 6 (VENOM, glass_medusa_tentacle), icons from
     199; then frames 7-10 as listed above, then `card_hd_22`.
   - Progress (2026-12-02): **plates 6-7, graft_glass_medusa_tentacle and
     graft_deepshell_tentacle** (`card_hd_21` frames 6-7, `icons_items`
     frames 199-200; their `art =` set; the commit that adds this line).
     Their prey (a queen triggerfish, a parrotfish) measure 0.40 and 0.44.
     Next: `card_hd_21` frame 8 (LIGHT, spitfin_lantern), icons from 201;
     then 9 (SPORE, anglerfish_tentacle) and 10 (its INK gems redrawn
     LIGHT, anglerfish_lantern), then `card_hd_22`.
   - Progress (2026-12-02): **plates 8-9, graft_spitfin_lantern and
     graft_anglerfish_tentacle** (`card_hd_21` frames 8-9, `icons_items`
     frames 201-202; their `art =` set; the commit that adds this line).
     Their prey (a squirrelfish, a John Dory) measure 0.35 and 0.44. Next:
     `card_hd_21` frame 10 (redraw its INK gems as LIGHT, then
     anglerfish_lantern), icons from 203; then `card_hd_22`.
   - Progress (2026-12-02): **plate 10, graft_anglerfish_lantern**
     (`card_hd_21` frame 10, its INK gems redrawn LIGHT; `icons_items`
     frame 203; its `art =` set; the commit that adds this line). Its prey
     (a Moorish idol) measures 0.30. Sheet 21 is full. Next: a new
     `card_hd_22` (copy sheet 21's master with its scenes cleared, register
     it in `art/src/index.lua`, redraw its gems: BLOOD, BLOOD, then LIGHT
     ×4, then SHELL, SHELL) for harpoon_eel_tentacle, moray_tentacle, the
     harpoon_eel, moray, glass_medusa and deepshell lanterns, deepshell_bell
     and anglerfish_bell; icons from 204. Then the 18 overlays (step 2).
   - Progress (2026-12-02): **sheet 22 begun; plates 11-12,
     graft_harpoon_eel_tentacle and graft_moray_tentacle** (a new
     `card_hd_22`, copied from sheet 21's master with its scenes cleared,
     registered in `art/src/index.lua`, its gems redrawn BLOOD, BLOOD,
     LIGHT x4, SHELL, SHELL; frames 1-2; `icons_items` frames 204-205;
     their `art =` set; the commit that adds this line). Their prey (a
     mahi-mahi, a red snapper) measure 0.45 and 0.53. Next: `card_hd_22`
     frames 3-6 (LIGHT: the harpoon_eel, moray, glass_medusa and deepshell
     lanterns), then 7-8 (SHELL: deepshell_bell, anglerfish_bell), icons
     from 206; then the 18 overlays (step 2).
   - Progress (2026-12-02): **plates 13-16, the harpoon_eel, moray,
     glass_medusa and deepshell lanterns** (`card_hd_22` frames 3-6; the
     commit that adds this line). Their prey (a pompano, a stargazer, a
     butterflyfish, a giant trevally) measure 0.36, 0.31, 0.42 and 0.33.
     Their icons and `art =` are not done yet (they borrow `lantern_bulb`).
     Next: `card_hd_22` frames 7-8 (SHELL: deepshell_bell, anglerfish_bell),
     then the six icons in `icons_items` from frame 206 and their `art =`.
   - Progress (2026-12-02): **plates 17-18, graft_deepshell_bell and
     graft_anglerfish_bell** (`card_hd_22` frames 7-8; the commit that adds
     this line). All 18 plates are drawn. Their prey (a scorpionfish, a
     mola) measure 0.41 and 0.33; with them the sheet's fish measure 0.43
     (pompano), 0.38, 0.43 (butterflyfish), 0.37. Next: the six icons in
     `icons_items` from frame 206 (the four lanterns, deepshell_bell,
     anglerfish_bell) and their `art =`; then the 18 overlays (step 2).
   - Progress (2026-12-02): **the last six icons** (`icons_items` frames
     206-211: the harpoon_eel, moray, glass_medusa and deepshell lanterns,
     deepshell_bell, anglerfish_bell; their `art =` set; the commit that
     adds this line). Step 1 is done: all 18 plates and icons, every path's
     `art =` its own. Next: the 18 overlays (step 2), after the gulper
     boss's art if the owner keeps that order.
   - Progress (2026-12-03): **step 2 begun; the Spitfin's three stage1s**
     (`art/pxo/graft_spitfin_{tentacle,lantern,bell}.pxo` and their
     `art/src` imports; the commit that adds this line). STYLE.md "Graft
     overlays" has the contract. **Blocked for the game:** `art/tool`
     validates only `mut_*` names as overlays, so a `graft_*` source fails
     `--check`; the sheets stay out of `art/src/index.lua` (checked in the
     render harness from their sources) until the tool accepts the
     `graft_` prefix, then one index line each makes them live. Next: the
     Harpoon Eel's three.
   - Progress (2026-12-03): **the Harpoon Eel's three stage1s** (the commit
     that adds this line; same build note). Next: the Moray's three.
   - Progress (2026-12-03): **the Moray's three stage1s** (the commit that
     adds this line; same build note). Next: the Glass Medusa's three.
   - Progress (2026-12-03): **the Glass Medusa's three stage1s** (the
     commit that adds this line; same build note). Next: the Deepshell's.
   - Progress (2026-12-03): **the Deepshell's three stage1s** (the commit
     that adds this line; same build note). Next: the Anglerfish's.
   - Progress (2026-12-03): **the Anglerfish's three stage1s; step 2's 18
     overlays drawn** (the commit that adds this line; same build note).
     Next: step 3, the tentacle path's variants on all six (stage2 Oar,
     stage3 Lure), then the lanterns', then the bells'.
   - Progress (2026-12-03): **step 3 begun; the tentacle path's variants on
     all six** (stage2 Oar, stage3 Lure, in each `graft_<creature>_tentacle`
     sheet; the commit that adds this line; same build note). Next: the
     lantern path's variants on all six (stage2 Gulping, stage3 Rift), then
     the bells' (stage2 Plated, stage3 Snapping).
   - Progress (2026-12-03): the graft sheets are in the build now (dbef245);
     their 17 isolated-pixel warnings were deliberate rays, sparks and
     threads, flagged `particles` (2a772da; 0 warnings). **The lantern
     path's variants on all six** (stage2 Gulping, stage3 Rift, in each
     `graft_<creature>_lantern` sheet; STYLE.md "Graft overlays"; the Moray's
     pivot is now 13,0; a6d576d). Next: the bell path's variants on all six
     (stage2 Plated, stage3 Snapping).
   - Progress (2026-12-03): **the bell path's variants on all six; step 3
     is done** (stage2 Plated, stage3 Snapping, in each
     `graft_<creature>_bell` sheet; the Moray's frame two rows taller; the
     commit that adds this line). All 18 overlays and their 36 variants are
     drawn and built. Left: the owner's look in play, then tick the job.

4. [ ] **Card pictures for the cards that borrow an old card's** (`cards.lua`
   `art = "<old id>"`, about 150 lines naming 35 old pictures): each card
   its own icon in `icons_items` (16x16, by the card's id) and its own
   plate in the `card_hd_*` sheets (216x84 at 1:1), in the approved plate
   style (`STYLE.md`). When a card has its own picture, remove its `art =`
   line in `cards.lua` (the one code edit an art job makes).
   - Progress (2026-12-05, ART2): 21 cards still borrowed (`grep -n 'art = "'
     cards.lua`): the Eyes' stonefish_gaze, fever_sight, brood_eye,
     nautilus_eye; the Belly's acid_bloat, storm_gut, ink_gut, ink_bladder;
     the Hide's toxic_hide, fevered_hide, caustic_hide, static_hide,
     brood_hide, husk_pod, cuttle_ghost, blood_oath, nacre_bulwark; the
     Heart's acid_rain, spore_storm, pounding_heart, coral_heart. Plates
     on `card_hd_31` frames 4-10 (gems redrawn VENOM, VENOM, SPORE, SHELL,
     ACID, LIGHT, INK), then a new `card_hd_32` and `card_hd_33`; icons
     from `icons_items` frame 301.
   - Progress (2026-12-05): **stonefish_gaze done** (`card_hd_31` frame 4,
     `icons_items` frame 301, its `art =` removed; the commit that adds
     this line). A stonefish's hooded violet slit eye in warty rust-and-
     amber skin fills the dish, a stony brow over the rim; the striped grunt
     it watches is poisoned, each venom welt crusted to grey stone and
     cracking into its flesh. Icon: the slit eye in a warty lump. Its fish
     measures 0.46 (a striped grunt; 0.59 before its stripes). Weakest:
     the plate's right half is empty water; the stone crusts are small at
     1:1; the eye reads as a monster's eye more
     than a stonefish's (no mouth or fins).
   - Progress (2026-12-05): **fever_sight done** (`card_hd_31` frame 5,
     `icons_items` frame 302, its `art =` removed; the commit that adds
     this line). A fevered eye bulges in the dish, bloodshot, its violet
     iris flushed magenta round a dilated pupil, three violet veins lit
     for the three poisoned fish round it (a two-spot bream, a mullet, a
     cardinalfish), heat shimmering up over the rim. Icon: the bloodshot
     eye, its magenta-ringed pupil, heat rising. Its fish measure 0.34.
     Weakest: the heat strands are thin single pixels; the eye sits
     inside the ring (only the heat breaks the rim); the welts are small.
   - Progress (2026-12-05): **brood_eye done** (`card_hd_31` frame 6,
     `icons_items` frame 303, its `art =` removed; the commit that adds
     this line). The brood mother's eye, a lit mint eyeball with an acid
     slit iris, its clutch of acid eggs heaped against it over the rim,
     one hatching; three hatchlings biting a snapper and a dead jack
     belly-up with a spore bursting out. Icon: the eyeball with three
     eggs at its foot. Its fish measure 0.41. Weakest: the eye sits left
     of centre, leaving the dish's upper right empty; the spore ball is
     half under the right arm; the hatchlings are small.
   - Progress (2026-12-05): **nautilus_eye done** (`card_hd_31` frame 7,
     `icons_items` frame 304, its `art =` removed; the commit that adds
     this line). A nautilus in the dish, its bone shell striped amber,
     its coral hood and lensless pinhole eye out over the rim, tentacles
     reaching; a grouper struck on the flank by a shell shot and a
     goatfish chipped the same way. Icon: the striped shell, the hood
     and pinhole eye. Its fish measure 0.50. Weakest: the stripes still
     read a little like wheel spokes; the grouper's dorsal is half under
     the left arm; the shell's shaded half reads grey.
   - Progress (2026-12-05): **acid_bloat done** (`card_hd_31` frame 8,
     `icons_items` frame 305, its `art =` removed; the commit that adds
     this line). A stomach bloated with acid over the dish, its gas
     bubble dark in the fundus, the acid glowing mint through the
     stretched coral wall, a blister burnt through and dripping; a dead
     fish pitted with acid belly-up over the pool it left, a live fish
     corroding in the haze. Icon: the coral stomach full of glowing acid,
     dripping. Its fish measure 0.53. Weakest: the gas region is a
     large flat dark area with a near-vertical right edge; the fish's pits
     are small.
   - Progress (2026-12-05): **storm_gut done** (`card_hd_31` frame 9,
     `icons_items` frame 306, its `art =` removed; the commit that adds
     this line). A storm in the gut: a violet thunderhead filling the
     dish, a bolt striking down through it and forking out over both
     rims, the forks arcing on to three paralysed fish, flashed white and
     crackling, an arc chaining on. Icon: the thunderhead with a bolt
     striking down out of it. Its fish measure 0.49. Weakest: it reads as
     a storm cloud more than a gut (no organ in it); the forks are thin.
   - Redrawn (2026-12-06, ART4; the owner: "Redraw"): **storm_gut** as a
     gut with a storm inside (the commit that adds this line; `card_hd_31`
     frame 9 and `icons_items` frame 306 only). A coral stomach over the
     dish, its 2 px wall lit from the upper left, a ringed gullet curling
     up over the top rim and a cut duct at its foot; inside, the violet
     thunderhead billows over a dark floor of folds; the bolt, 3 px, forks
     low in the sac and both forks burst out through the wall (scorched
     amber round each breach), 3 px wide and jagged, on to the big fish
     and the fish on the right, the chain arc to the small fish 3 px too
     (the atmosphere's 1 px arcs removed). Icon: the coral sac, the storm
     inside it, the bolt forking out through both sides. Preview with
     acid_bloat and ink_gut, and the old one: research/art4-storm-gut/
     preview.png (git-ignored). Weakest: the sac is round and about the
     dish's size (the gullet, the duct and the folds carry the organ read;
     STYLE.md warns a round sac can read as a porthole); the right fork's
     run outside the wall is short (the fish sits by the rim).
   - Progress (2026-12-05): **ink_gut done** (`card_hd_31` frame 10,
     `icons_items` frame 307, its `art =` removed; the commit that adds
     this line). A pink gut coiled through the dish, lumps of ink passing
     dark through it, its vent spewing an ink cloud over the right rim;
     a fish stained with ink, its eye turned magenta, and a fish cut in
     two by the dash's mint wake. Icon: the coiled gut with its ink lumps
     and a puff. Its fish measure 0.42. `card_hd_31` is full; the next
     cards start `card_hd_32`. Weakest: the coil's straight stretches are
     stiff; the gut's ink cloud covers the cut fish's tail; the ink blots
     read a little like spots.
   - Progress (2026-12-05): **ink_bladder done** (`card_hd_32` frame 1,
     a new sheet in art/src/index.lua; `icons_items` frame 308, its
     `art =` removed; the commit that adds this line). An ink sac in a
     steel sheath, its duct over the top rim, an ink cloud billowing over
     the right rim; a fish stained with ink, its eye magenta, on the
     left, and a smaller fish firing blind into the cloud on the right.
     Icon: the sac in its sheath with ink spilling out. Its fish measure
     0.42. `card_hd_32` frames 2-10 hold the Hides' gems. Weakest: the
     sac's dark body is close to the cloud's tone; the right fish is
     small.
   - Progress (2026-12-05): **toxic_hide done** (`card_hd_32` frame 2,
     `icons_items` frame 309, its `art =` removed; the commit that adds
     this line). A hexagonal chitin scute over the dish, cracked through
     with venom glowing in the crack and a venom cloud bursting out of
     its top; venom mist reaching a poisoned surgeonfish and damselfish.
     Icon: the cracked scute with its venom burst. Its fish measure
     0.57. Weakest: the venom cloud is small against the scute; the
     mist puffs are faint.
   - Progress (2026-12-05): **fevered_hide done** (`card_hd_32` frame 3,
     `icons_items` frame 310, its `art =` removed; the commit that adds
     this line). Toxic Hide's scute with a jagged hole broken out of it,
     raw fevered flesh flushed magenta and veined violet in the hole,
     heat rising over the rim, shards falling; a triggerfish and an
     anthias poisoned with welts in pairs. Icon: the scute broken open
     at the lower right, flesh bared, heat rising. Its fish measure
     0.52. Weakest: the heat strands are thin; the shards are small.
   - Progress (2026-12-05): **caustic_hide done** (`card_hd_32` frame 4,
     `icons_items` frame 311, its `art =` removed; the commit that adds
     this line). The scute struck in its middle, a star of cracks from a
     crater of glowing acid, acid flung out of every crack's end; a
     sweetlips and a goby pitted by it; an acid pool on the seabed under
     the dish. Icon: the struck scute with acid bursting out along its
     cracks. Its fish measure 0.51. The acid is in the acid ramp, not
     the mint, so it stands off the mint chitin. Weakest: the cracks
     still read a little like a web; the pits are small.
   - Progress (2026-12-05): **static_hide done** (`card_hd_32` frame 5,
     `icons_items` frame 312, its `art =` removed; the commit that adds
     this line). The scute split by a bolt-shaped crack, arcs leaping
     off it, the pulse ring going out round the dish; a trevally and a
     chromis locked stiff and crackling. Icon: the scute split by the bolt,
     sparks round it. Its fish measure 0.56. Weakest: the bolt is close
     to a stock lightning sign; the ring's dashes are faint.
   - Progress (2026-12-05): **brood_hide done** (`card_hd_32` frame 6,
     `icons_items` frame 313, its `art =` removed; the commit that adds
     this line). The scute hatched open like an egg, two yolks glowing in
     the cavity; three hatchlings out of it, one swimming up over the
     rim, two biting a porgy and a butterflyfish. Icon: the hatched
     scute, a hatchling bursting out. Its fish measure 0.53. Weakest:
     the cavity sits high on the scute; the hatchlings are small at 1:1.
   - Progress (2026-12-05): **husk_pod done** (`card_hd_32` frame 7,
     `icons_items` frame 314, its `art =` removed; the commit that adds
     this line). The scute left behind as a pale husk split down its
     back, six acid spores bursting out of it, two bursting on a
     spadefish and a grunt. Icon: the pale split husk, spores flying off.
     Its fish measure 0.44. Weakest: the husk's ivory face is the
     brightest thing on the plate; the split is a plain V.
   - Progress (2026-12-05): **cuttle_ghost done** (`card_hd_32` frame 8,
     `icons_items` frame 315, its `art =` removed; the commit that adds
     this line). The scute as a dark ink double, a dashed pale crack
     echo down its face, ink billows tearing off it, shots from a
     squirrelfish and a wrasse striking it in pink sparks. Icon: the
     dark ink scute, its pale crack echo, an ink curl and a pink spark.
     Its fish measure 0.32. Weakest: the double reads as a dark gem
     more than as ink; the icon reads as a dark orb.
   - Progress (2026-12-05): **blood_oath done** (`card_hd_32` frame 9,
     `icons_items` frame 316, its `art =` removed; the commit that adds
     this line). The scute in the blood ramp, its crack sewn shut with
     pale stitches, blood beading at them; a dashed blood pulse either
     side of the ring reaching a gashed jack and a gashed damselfish.
     Icon: the red scute, its crack sewn shut, a drip of blood. Its fish
     measure 0.52. Weakest: the stitches are a plain ladder; the blood
     off the wounds is small.
   - Progress (2026-12-05): **nacre_bulwark done** (`card_hd_32` frame 10,
     `icons_items` frame 317, its `art =` removed; the commit that adds
     this line). The scute in pearl, its crack healed in a mint seam, a
     new layer of mint light growing round it, flakes of the old layer
     drifting to a triggerfish and a cardinalfish. Icon: the pearly
     scute, its mint seam, the new layer round its upper left. Its fish
     measure 0.45. Next: the Hearts on a new `card_hd_33`. Weakest:
     the new layer is a thin line; a quiet plate, nothing in it acts.
   - Progress (2026-12-05): **acid_rain done** (a new `card_hd_33` frame 1,
     `icons_items` frame 318, its `art =` removed; the commit that adds
     this line). The heart in mint, acid welling out of it and raining on
     a school of four anchovies, pitting them, pools on the seabed, a
     parrotfish out of the rain. Icon: the mint heart, drops falling on
     it. Its fish measure 0.52. Weakest: the spray's arc is a thin dotted
     line; the rain is sparse.
   - Progress (2026-12-05): **spore_storm done** (`card_hd_33` frame 2,
     `icons_items` frame 319, its `art =` removed; the commit that adds this
     line). The heart in lime grown with spore pods, a ring of eight spores
     bursting out round it, one striking a banded snapper. Icon: the lime
     heart, a ring of spores round it. Its fish measure 0.50. Weakest: the
     lime heart is the brightest thing on the plate; the snapper is slim; its
     bands were added to keep its measure under 0.6.
   - Progress (2026-12-05): **pounding_heart done** (`card_hd_33` frame 3,
     `icons_items` frame 320, its `art =` removed; the commit that adds this
     line). The coral heart mid-beat, a dashed echo of it swelling out, the
     dash's speed lines running into a sea bream with three bites torn out of
     its back. Icon: the coral heart, its dashed echo. Its fish measure 0.56.
     Weakest: the bites read as pink nubs at 1:1; the echo is faint; the
     bream's stripe and spots were added to keep its measure under 0.6.
   - Progress (2026-12-05): **coral_heart done** (`card_hd_33` frame 4,
     `icons_items` frame 321, its `art =` removed; the commit that adds this
     line). The heart in bone, pink coral grown over its right side, cracked,
     spines thrown out, one striking a chromis; a tilefish on the left. Icon:
     the pale heart, coral over its right side, a spine thrown. Its fish
     measure 0.51. **Job 4's cards all have their own pictures now** (`grep
     -nE '^\s+art = "' cards.lua` finds none); left: the owner's look in
     play, then tick the job. Weakest: the coral covers only a shoulder; the
     spines are small.
5. [ ] **Card pictures for the new cards** (the item expansion, 2026-11-30:
   two more cards for every family in every body part, 126 cards, landing
   part by part: cards.lua `MORE`). The same as job 4, for each new card
   as it lands; each borrows the pictures of the old card its `like =`
   names until then, so the code edit is removing its `like =`.
   - Progress (2026-12-01, plates in the approved plate style, one part at
     a time): **Maw done** (14 cards: `card_hd_13` frames 1-10,
     `card_hd_14` frames 1-4, `icons_items` frames 119-132; the commit that
     adds this line). Next: job 4's Maw (`card_hd_14` frames 5-10), then
     the Spine. The coordinator moved job 2 (the eel) ahead of the rest.
   - Progress (2026-12-01): **job 4's Maw done** (6 cards: caustic_spit,
     numbing_spit, mindrot, sepia_spit, nacre_throat, gastric_jaw;
     `card_hd_14` frames 5-10, `icons_items` frames 133-138; their `art =`
     lines removed). Next: the Spine (jobs 5 and 4), from `card_hd_15`.
   - Progress (2026-12-01): **job 4's Spine done** (3 cards: sporing_glow,
     tidal_glow, nettle_burst; `card_hd_15` frames 1-3, `icons_items`
     frames 139-141; their `art =` lines removed; the commit that adds this
     line). Next: job 5's Spine (14 cards, `like =`: venom_streamers,
     venom_darts, acid_lance, bursting_globs, static_wake, flash_bulbs,
     seeking_spit, budding_globs, siphon_spout, ink_lines, bloodhound,
     lamprey_globs, heavy_pearls, orbit_pearls), `card_hd_15` frames 4-10
     then `card_hd_16`.
   - Progress (2026-12-01): **job 5's Spine, first seven done**
     (venom_streamers, venom_darts, acid_lance, bursting_globs, static_wake,
     flash_bulbs, seeking_spit; `card_hd_15` frames 4-10, `icons_items`
     frames 142-148; their `like =` removed; the commit that adds this
     line). Every prey fish is drawn by hand on its own plate. Next: the
     other seven (budding_globs, siphon_spout, ink_lines, bloodhound,
     lamprey_globs, heavy_pearls, orbit_pearls) on a new `card_hd_16`.
   - Progress (2026-12-01): **job 5's Spine done** (the other seven:
     budding_globs, siphon_spout, ink_lines, bloodhound, lamprey_globs,
     heavy_pearls, orbit_pearls; `card_hd_16` frames 1-7, `icons_items`
     frames 149-155; their `like =` removed; the commit that adds this
     line). Next: the Fins (jobs 5 and 4) from `card_hd_16` frame 8.
   - Progress (2026-12-01): **job 4's Fins begun: barbed_fins** (`card_hd_16`
     frame 8, `icons_items` frame 156; its `art =` line removed; the commit
     that adds this line). Next: job 4's other Fins (acid_wake, glow_decoy,
     charged_fins, spore_puff, roe_drop, slip_skin) from `card_hd_16` frame
     9, then job 5's 14 Fins (nettle_wake ... coral_wake), then Gills,
     Eyes, Belly, Hide, Heart and the Crest (keystones in the action style).
   - Progress (2026-12-02): **job 4's Fins, acid_wake and glow_decoy**
     (`card_hd_16` frames 9-10, `icons_items` frames 157-158; their `art =`
     lines removed; the commit that adds this line). Their prey (a moon
     wrasse, a grouper) measure 0.31 and 0.25 against every other plate.
     Sheet 16 is full. Next: charged_fins, spore_puff, roe_drop, slip_skin
     on a new `card_hd_17`, then job 5's 14 Fins.
   - Progress (2026-12-02): **job 4's Fins done** (charged_fins, spore_puff,
     roe_drop, slip_skin; a new `card_hd_17` frames 1-4, registered in
     `art/src/index.lua`; `icons_items` frames 159-162; their `art =` lines
     removed; the commit that adds this line). Their prey (an angelfish, a
     cowfish, a goby, a sea catfish) measure 0.26-0.38 against every other
     plate. Spore Puff's puffball read as a turnip (plate and icon); its root
     threads are gone and it sits on a contact shadow, which helps, but a pale
     ball under a green spray is still borderline: the owner to judge, or
     recolour it as a mature tan puffball. Next: job 5's 14
     Fins (nettle_wake ... coral_wake) from `card_hd_17` frame 5.
   - Progress (2026-12-02): **Spore Puff redrawn as a puffball** (`card_hd_17`
     frame 2, `icons_items` frame 160; the commit that adds this line): a
     matte tan ball studded with warts, a dark pore on top, a chain of brown
     spore smoke rising from it and drifting toward the cowfish, green spores
     glowing in the smoke and three flying on dotted trails. No green top.
     Next: job 5's 14 Fins (nettle_wake ... coral_wake) from `card_hd_17`
     frame 5.
   - Progress (2026-12-02): **job 5's Fins, first four** (nettle_wake,
     venom_flare, jet_spray, melting_fins; `card_hd_17` frames 5-8,
     `icons_items` frames 163-166; their `like =` removed; the commit that
     adds this line). Their prey (a damselfish, a banded batfish, a filefish,
     a flounder) measure 0.31-0.37 against every other plate. Next:
     spark_trail and storm_dash on `card_hd_17` frames 9-10, then a new
     `card_hd_18` for seed_pod ... coral_wake.
   - Progress (2026-12-02): **job 5's Fins, spark_trail and storm_dash**
     (`card_hd_17` frames 9-10, `icons_items` frames 167-168; their `like =`
     removed; the commit that adds this line). Their prey (a halfbeak; a
     mackerel with a silverside and a sprat) measure 0.31-0.44. Sheet 17 is
     full. Next: the other eight Fins (seed_pod, spawning_run, ink_trail,
     phantom_fins, hunters_lunge, tearing_fins, pearl_bite, coral_wake) on a
     new `card_hd_18` (copy sheet 17's master with its scenes cleared and
     register it in `art/src/index.lua` as 15-17 were), icons from 169.
   - Progress (2026-12-02): **job 5's Fins, seed_pod, spawning_run,
     ink_trail, phantom_fins** (a new `card_hd_18` frames 1-4, copied from
     sheet 17's master with its scenes cleared and registered in
     `art/src/index.lua`; its gems are already redrawn for frames 1-8 (SPORE,
     SPORE, INK, INK, BLOOD, BLOOD, SHELL, SHELL) and 9-10 (VENOM, for the
     Gills' urchin and pufferfish); `icons_items` frames 169-172; their
     `like =` removed; the commit that adds this line). Their prey (a tarpon,
     a spawning salmon, a snook, a tripletail) measure 0.31-0.36. Next:
     hunters_lunge, tearing_fins, pearl_bite, coral_wake on `card_hd_18`
     frames 5-8, icons from 173; then the Gills from frame 9.
   - Progress (2026-12-02): **job 5's Fins, hunters_lunge and tearing_fins**
     (`card_hd_18` frames 5-6, `icons_items` frames 173-174; their `like =`
     removed; the commit that adds this line). Their prey (a rockfish, a
     hogfish) measure 0.41-0.43. Next: pearl_bite and coral_wake on
     `card_hd_18` frames 7-8 (their gems are already SHELL), icons from 175;
     then the Gills (urchin, pufferfish on frames 9-10, gems already VENOM),
     then a new `card_hd_19`.
   - Progress (2026-12-02): **job 5's Fins done: pearl_bite and coral_wake**
     (`card_hd_18` frames 7-8, `icons_items` frames 175-176; their `like =`
     removed; the commit that adds this line). Their prey (a black-striped
     sweetlips, a foxface rabbitfish) measure 0.15 and 0.26; every fish on
     sheet 18 measures 0.43 or under. Next: the Gills, job 5's urchin and
     pufferfish on `card_hd_18` frames 9-10 (gems already VENOM), icons from
     177; then a new `card_hd_19` for the rest of the Gills (job 5's 12 and
     job 4's acid_bubbles, ink_veil, shadow_twin).
   - Progress (2026-12-02): **job 5's Gills begun: urchin and pufferfish**
     (`card_hd_18` frames 9-10, `icons_items` frames 177-178; their `like =`
     removed; the commit that adds this line). Their prey (a yellowstripe
     goatfish, a jackknife fish) measure 0.29 and 0.21; sheet 18 runs
     0.15-0.43 and is full. Next: a new `card_hd_19` (copy sheet 18's master
     with its scenes cleared, register it in `art/src/index.lua`) for job 5's
     other 12 Gills (acid_mist, sea_cucumber, firefly_squid, light_ring,
     polyp_ring, egg_clutch, ink_halo, sea_hare, lampreys, cookiecutter,
     pearl_orbit, sea_turtle; their gems by family) and job 4's acid_bubbles,
     ink_veil, shadow_twin (`art =` lines), icons from 179.
   - Progress (2026-12-02): **job 5's Gills, acid_mist and sea_cucumber**
     (a new `card_hd_19` frames 1-2, copied from sheet 18's master with its
     scenes cleared and registered in `art/src/index.lua`; its gems are
     already redrawn for frames 1-10: ACID, ACID, LIGHT, LIGHT, SPORE, SPORE,
     INK, INK, BLOOD, BLOOD; `icons_items` frames 179-180; their `like =`
     removed; the commit that adds this line). Their prey (a bonefish; a
     school of two glassy sweepers) measure 0.36 and 0.39. Next:
     firefly_squid and light_ring on `card_hd_19` frames 3-4 (gems already
     LIGHT), icons from 181; then polyp_ring, egg_clutch (5-6), ink_halo,
     sea_hare (7-8), lampreys, cookiecutter (9-10).
   - Progress (2026-12-02): **job 5's Gills, firefly_squid and light_ring**
     (`card_hd_19` frames 3-4, `icons_items` frames 181-182; their `like =`
     removed; the commit that adds this line). Their prey (a hawkfish, a
     cobia) measure 0.33 and 0.40. Next: polyp_ring and egg_clutch on
     `card_hd_19` frames 5-6 (gems already SPORE), icons from 183; then
     ink_halo, sea_hare (7-8, INK), lampreys, cookiecutter (9-10, BLOOD);
     then pearl_orbit, sea_turtle and job 4's acid_bubbles, ink_veil,
     shadow_twin on a new `card_hd_20`.
   - Progress (2026-12-02): **job 5's Gills, polyp_ring and egg_clutch**
     (`card_hd_19` frames 5-6, `icons_items` frames 183-184; their `like =`
     removed; the commit that adds this line). Their prey (a sheepshead, a
     sculpin) measure 0.37 and 0.33. Next: ink_halo and sea_hare on
     `card_hd_19` frames 7-8 (gems already INK), icons from 185; then
     lampreys, cookiecutter (9-10, BLOOD); then pearl_orbit, sea_turtle and
     job 4's acid_bubbles, ink_veil, shadow_twin on a new `card_hd_20`.
   - Progress (2026-12-02): **job 5's Gills, ink_halo and sea_hare**
     (`card_hd_19` frames 7-8, `icons_items` frames 185-186; their `like =`
     removed; the commit that adds this line). Their prey (an inked
     unicornfish and its schoolmate; a red drum) measure 0.32, 0.42 and
     0.37. Next: lampreys and cookiecutter on `card_hd_19` frames 9-10 (gems
     already BLOOD), icons from 187; then pearl_orbit, sea_turtle and job
     4's acid_bubbles, ink_veil, shadow_twin on a new `card_hd_20`.
   - Progress (2026-12-02): **job 5's Gills, lampreys and cookiecutter**
     (`card_hd_19` frames 9-10, `icons_items` frames 187-188; their `like =`
     removed; the commit that adds this line; ink_halo's top arc re-billowed
     in uneven sizes in the same commit). Their prey (a sturgeon, an opah)
     measure 0.36 and 0.36; every fish on sheet 19 measures 0.33-0.42.
     Sheet 19 is full. Next: a new `card_hd_20` (copy sheet 19's master with
     its scenes cleared, register it in `art/src/index.lua`, redraw its gems
     by family) for pearl_orbit, sea_turtle (SHELL) and job 4's
     acid_bubbles, ink_veil, shadow_twin (`art =` lines), icons from 189.
   - Progress (2026-12-02): **the Gills done: pearl_orbit, sea_turtle and job
     4's acid_bubbles, ink_veil, shadow_twin** (a new `card_hd_20` frames
     1-5, copied from sheet 19's master with its scenes cleared and
     registered in `art/src/index.lua`; its gems redrawn for all ten frames:
     SHELL, SHELL, ACID, INK, INK, then VENOM, ACID, LIGHT, SPORE, INK for
     the shop's first five Crest cards; `icons_items` frames 189-193; their
     `like =` and `art =` lines removed; the commit that adds this line).
     Their prey (a lookdown, a viperfish, a spiny dogfish, a sea robin, a
     porkfish) measure 0.37-0.43. Next: the shop's Crest cards
     (`CREST_SHOP`, 14) on `card_hd_20` frames 6-10 (wasp_crest,
     bile_crest, lamp_crest, puffball_crest, sepia_crest; gems already
     VENOM, ACID, LIGHT, SPORE, INK), icons from 194; then a new
     `card_hd_21` for red_crest, pearl_crest and the seven banners.
   - Progress (2026-12-03): **the shop's crest flashes, first five**
     (wasp_crest, bile_crest, lamp_crest, puffball_crest, sepia_crest;
     `card_hd_20` frames 6-10, so sheet 20 is full; `icons_items` frames
     212-216, since the grafts took 194-211; their `like =` removed; the
     commit that adds this line). Each crest grows from the creature's own
     teal ridge in the dish and breaks its top rim, flashing in its
     family's colour; the struck fish sits in a flash ring where the
     family's mark lands (STYLE.md sheet 20). Their prey (a cardinalfish, a
     grunt, a pomfret, a bonito, a surgeonfish) measure 0.37-0.43. Weakest:
     sepia_crest (the frill reads as a striped curtain, its ink cloud is
     flat) and puffball_crest (faint spore trails). Next: red_crest (BLOOD)
     and pearl_crest (SHELL) on `card_hd_22` frames 9-10, which the grafts
     left blank (redraw their gems first), icons from 217; then a new
     `card_hd_23` (copy sheet 22's master with its scenes cleared, register
     it in `art/src/index.lua`) for the seven banners (rare, plate style),
     then the Crest keystones (action style) and the Eyes, Belly, Hide and
     Heart.
   - Progress (2026-12-03): **the shop's crest flashes done: red_crest and
     pearl_crest** (`card_hd_22` frames 9-10, their gems redrawn BLOOD and
     SHELL first, so sheet 22 is full; `icons_items` frames 217-218; their
     `like =` removed; the commit that adds this line). red_crest: raked bone
     fangs sheathed in a blood-red gum, the tallest's tip bloodied and
     flashing; a banded spadefish in a dashed coral ring, two gashes in its
     flank puffing blood. pearl_crest: a ribbed scallop fanned as the crest,
     pearls on its middle and side ribs, the middle one pink with a
     swallowed shot; a pale nacre ring round the porthole (the reach) where
     a lizardfish's shot breaks into motes streaming into the left pearl.
     Their prey measure 0.37 and 0.37 (the lizardfish first measured 0.50
     against sheet 21's tilefish; its flank blotches, pale belly and gill
     edge brought it down). Weakest: red_crest's gum is a heavy dark mass
     under the fangs. Next: a new `card_hd_23` (copy sheet 22's master with
     its scenes cleared, register it in `art/src/index.lua`, redraw its gems
     VENOM, ACID, LIGHT, SPORE, INK, BLOOD, SHELL) for the seven banners
     (rare, plate style), icons from 219; then the Crest keystones (action
     style) and the Eyes, Belly, Hide and Heart.
   - Progress (2026-12-03): **`card_hd_23`'s master prepared** for the
     banners (the commit that adds this line): `art/pxo/card_hd_23.pxo`, a
     copy of sheet 22's master with its atmosphere, emblem and light layers
     cleared on all ten frames (checked: every frame is the shared blank
     plate pixel for pixel outside the gems); gems frames 1-7 VENOM, ACID,
     LIGHT, SPORE, INK, BLOOD, SHELL for venom_banner ... shell_banner in
     cards.lua order; frames 8-10 keep sheet 22's SHELL, BLOOD, SHELL. Not
     in the build yet: with the first banner drawn, add `art/src/
     card_hd_23.lua` (header, names, flags, as sheet 22's) and register it
     in `art/src/index.lua` after `card_hd_22`. Next: the seven banners on
     frames 1-7, icons from 219.
   - Progress (2026-12-04): **the first banner, venom_banner** (`card_hd_23`
     frame 1; `art/src/card_hd_23.lua` added and registered in
     `art/src/index.lua` after `card_hd_22`; `icons_items` frame 219; its
     `like =` removed; the commit that adds this line). The banners' set
     (STYLE.md sheet 23): a swallow-tailed pennant in the family's ramp on a
     bone spine planted in the teal ridge, streaming left over the dish's
     upper-left rim, the family's gem cut on its near billow; the icon is the
     same pennant on its pole in the ridge. venom_banner: a violet pennant,
     the venom diamond, a stinger finial, venom dripping from its tail onto a
     haddock blotched violet. Its prey measures 0.40 (0.44 at first against
     sheet 22's scorpionfish; the haddock's dark back and pale flank brought
     it down). Next: acid_banner, light_banner, spore_banner, ink_banner,
     blood_banner, shell_banner on frames 2-7 (gems already ACID ... SHELL),
     icons from 220; then the Crest keystones (action style) and the Eyes,
     Belly, Hide and Heart.
   - Progress (2026-12-04): **acid_banner and light_banner** (`card_hd_23`
     frames 2-3, `icons_items` frames 220-221; their `like =` removed; the
     commit that adds this line). acid_banner: a mint pennant with a hollow
     bubble, its hem dripping, over a striped mullet pitted above an acid
     pool. light_banner: an amber pennant with the star, a lure on its pole
     and on each tail, a barred bigeye lured to the lower one and frozen.
     Their prey measure 0.43 and 0.43 (the mullet first 0.47 against sheet
     21's tilefish, the bigeye 0.53 against sheet 22's scorpionfish; the
     mullet's scales and glints and the bigeye's bars brought them down).
     Next: spore_banner, ink_banner, blood_banner, shell_banner on frames
     4-7 (gems already SPORE, INK, BLOOD, SHELL), icons from 222; then the
     Crest keystones (action style) and the Eyes, Belly, Hide and Heart.
   - Progress (2026-12-04): **spore_banner and ink_banner** (`card_hd_23`
     frames 4-5, `icons_items` frames 222-223; their `like =` removed; the
     commit that adds this line). spore_banner: a chartreuse pennant with
     three spore beads, mould-spotted, mycelium hanging from its hem, a
     fungal-cap finial; a goatfish turned green-eyed, fungal stalks on its
     back, bursting into five spores. ink_banner: a glow-blue pennant with
     the ink drop and a drop finial, its lower tail fraying into a trail of
     ink puffs that winds down into a cloud of ink over a triggerfish's
     back. Their prey measure 0.40 and 0.40 (the goatfish 0.43 at first
     against sheet 21's first plate; scale ticks and a lesion brought it
     down). The ink plate is measured on columns 0-55 only (scratchpad
     `fishmeasure_roi.py`): its pennant is in the glow ramp, so the whole-
     plate measure counts it as fish (0.15). Weakest: ink_banner's cloud
     reads as a dark lump on the fish more than as ink at 1:1, and both
     pennants are blockier than the first three. The icons for
     blood_banner and shell_banner are already drawn in the master
     (`icons_items.pxo` frames 224-225) but not yet in the source. Next:
     blood_banner, shell_banner on frames 6-7 (gems already BLOOD, SHELL);
     then the Crest keystones (action style) and the Eyes, Belly, Hide and
     Heart.
   - Progress (2026-12-04): **blood_banner** (`card_hd_23` frame 6,
     `icons_items` frame 224; its `like =` removed; the commit that adds
     this line): a coral pennant with a step-cut ruby, a bloodied bone-fang
     finial, its tails bitten ragged; a barracuda with a bite out of its
     back, its blood streaming back from the wound in a cloud. Its prey
     measures 0.40 (0.44 at first against the ink plate's triggerfish, both
     long flat glow_mid flanks; belly spots and glints brought it down).
     Next: shell_banner on frame 7 (gem already SHELL; its icon is drawn in
     the master, `icons_items.pxo` frame 225, not yet in the source); then
     the Crest keystones (action style) and the Eyes, Belly, Hide and
     Heart.
   - Progress (2026-12-04): **shell_banner; the seven banners are done**
     (`card_hd_23` frame 7, `icons_items` frame 225; its `like =` removed;
     the commit that adds this line): a nacre pennant with a pearl, a pearl
     finial and a scalloped hem; a scallop shell hung from its tail has
     cracked, and its dotted nacre ring sweeps over a parrotfish frozen in
     frost crackle. Its prey measures 0.38 (0.57 at first against the ink
     plate's triggerfish, another deep-bodied fish with a lyre tail drawn
     the same way; a flank of scale edges on a lit body and a broad fan
     tail with horizontal rays brought it down). Next: the Crest keystones,
     14 with `like =`: blight, toxic_bloom (VENOM), deep_corrosion,
     meltwater (ACID), thunderclap, galvanic (LIGHT), spore_queen,
     puppet_master (SPORE), blackwater, smoke_body (INK), apex_predator,
     frenzied_blood (BLOOD), pearl_cannon, turtle_shell (SHELL). They take
     the action style, a vignette with no plate (STYLE.md "Card art, plate
     style": its round-3 frame, `card_style_frames` frame 13, was for the
     owner's review), so they want a master with no frame layer and no
     gems, not sheet 23's. Sheet 23's frames 8-10 keep the plate (sheet
     22's SHELL, BLOOD, SHELL gems): they suit the Eyes' first plate cards
     (necrotic_eye, lurking_eye VENOM, weak_point ACID; gems redrawn VENOM,
     VENOM, ACID). Icons from 226. Then the Eyes, Belly, Hide and Heart.
   - Progress (2026-12-04): **the keystones' action style approved** by the
     owner ("Looks good, approved", on the round-3 Thrall frame,
     `card_style_frames.pxo` frame 13; STYLE.md "Card art, plate style").
     **The Eyes' first three plates** (`card_hd_23` frames 8-10, gems
     redrawn VENOM, VENOM, ACID first, so sheet 23 is full; the commit that
     adds this line): necrotic_eye (a veined bone eyeball with a violet slit
     iris, its lid weeping venom over the rim; a pollock blotched violet,
     its tail rotted to bare bone), lurking_eye (an almond eye hooded by
     warty violet lids, venom spines through the top rim; a sailfish with
     venom stacked on its flank), weak_point (an eye on a mint stalk over
     the rim; a big coelacanth, acid glowing in the hole of a lost scale).
     Their prey measure 0.43, 0.41 and 0.31. **Their icons are not drawn
     yet** (`icons_items` frames 226-228: opening `icons_items.pxo` again
     was refused in this session), so their `like =` stay in cards.lua and
     the cards still show the borrowed pictures; remove each `like =` when
     its icon lands. Next (the coordinator's order): the 14 Crest keystones
     in the action style on a new master with no plate (the full-bleed water
     scene, as on the Thrall frame): blight, toxic_bloom, deep_corrosion,
     meltwater, thunderclap, galvanic, spore_queen, puppet_master,
     blackwater, smoke_body, apex_predator, frenzied_blood, pearl_cannon,
     turtle_shell; then the rest of the Eyes (etchers_eye ... bastion_eye,
     then job 4's stonefish_gaze, fever_sight, brood_eye, nautilus_eye) on a
     new `card_hd_24`, the Belly, Hide and Heart.
   - Progress (2026-12-04): **the Eyes' first three done: necrotic_eye,
     lurking_eye, weak_point** (their icons, `icons_items` frames 226-228,
     typed from the saved hand designs and fixed against the plates: the
     necrotic eye's cross pupil cut to a slit, the lurking eye's corners
     pointed into an almond and its pupil widened into a horizontal bar, the
     weak point's iris spot made `mint_light`; their `like =` removed; the
     commit that adds this line). Next: the 14 Crest keystones in the action
     style on a new `card_hd_24` (frames 1-10) and `card_hd_25` (frames 1-4;
     its frames 5-9 suit job 4's five keystones: pestilence, skewer,
     stilling_light, endless_hunger, thornback), icons from 229;
     then the rest of the Eyes on a plate sheet `card_hd_26`.
   - Progress (2026-12-04): **the first two keystones, blight and
     toxic_bloom** (a new `card_hd_24`, the action-style master: a copy of
     sheet 23's with every layer but the water cleared, its frame layer left
     empty; `art/src/card_hd_24.lua` added and registered in
     `art/src/index.lua` after `card_hd_23`; frames 1-2; `icons_items`
     frames 229-230; their `like =` removed; the commit that adds this
     line). The game draws a keystone's picture as it does a plate's
     (`ui.cardArt`, 216x84 at 1:1), so the frames line up with no code
     change. blight: a grouper swollen with venom, two great violet boils, a
     net of veins and blisters, motes drifting to a herring. toxic_bloom: a
     fish burst in a six-petal venom bloom, head and tail flung apart, a
     mackerel and a spadefish spotted by the spray. Their fish measure 0.18
     and 0.22. Weakest: toxic_bloom's petals are regular, more a star than
     a splash; blight's fish is dark beside the Thrall frame's ally. Next:
     deep_corrosion, meltwater (ACID), thunderclap, galvanic (LIGHT),
     spore_queen, puppet_master (SPORE), blackwater, smoke_body (INK) on
     `card_hd_24` frames 3-10, icons from 231; then apex_predator,
     frenzied_blood, pearl_cannon, turtle_shell on a `card_hd_25` (a cleared
     copy of sheet 24's master).
   - Progress (2026-12-04): **blight and toxic_bloom redrawn** to the Thrall
     frame's bar (`card_hd_24` frames 1-2, every layer but the water
     cleared and redrawn; the commit that adds this line). blight: a big
     grouper gasping venom, its swollen belly lit violet from within by its
     two boils (the light falls off over the flesh, the back stays dark
     blue), branching veins swelling into the boils, blisters, a stream of
     motes off its back to a herring. toxic_bloom: a fish torn apart by an
     uneven venom splash (lobes, a jet, droplets, a white-hot core), its
     head and tail flung apart with raw flesh and the spine showing, spray
     thrown on the mackerel and the spadefish. Their fish measure 0.15 and
     0.17. toxic_bloom's icon (frame 230) still shows the old star; it is
     redrawn with the next icons. Next: deep_corrosion, meltwater,
     thunderclap, galvanic, spore_queen, puppet_master, blackwater,
     smoke_body on `card_hd_24` frames 3-10, icons from 231.
   - Progress (2026-12-04): **deep_corrosion done; toxic_bloom's icon
     redrawn** (the commit that adds this line). `card_hd_24` frame 3: a big
     jack eaten through by acid, a hole in its flank down to the broken
     spine and ribs with acid pooled glowing in it, two more pits, the mint
     light dithered over the flesh, bubbles rising, acid thrown at a scad
     (its fish measure 0.24). `icons_items` frame 230 (toxic_bloom) is now
     an uneven venom splat flinging droplets; frame 231 (deep_corrosion) the
     jack with a glowing acid crater, a bone bared in it. deep_corrosion's
     `like =` removed. A wound ring round a dark centre still reads as an
     eye at 16 px: the icon's crater is filled with glowing acid. Next:
     meltwater, thunderclap, galvanic, spore_queen, puppet_master,
     blackwater, smoke_body on `card_hd_24` frames 4-10, icons from 232;
     then apex_predator, frenzied_blood, pearl_cannon, turtle_shell on a
     `card_hd_25` (a cleared copy of sheet 24's master), then job 4's
     keystones (pestilence, skewer, stilling_light, endless_hunger,
     thornback).
   - Progress (2026-12-04): **meltwater and thunderclap done** (`card_hd_24`
     frames 4-5, `icons_items` frames 232-233, their `like =` removed; the
     commit that adds this line). meltwater: a big fish dead on the left
     bank, jaw slack and eye milky, its rear slumping down into a glowing
     acid puddle that spreads across the trough, the ribcage standing out of
     the slump; the puddle lights the water above it and the seabed under
     its lip; a sea bass rears up out of the fumes, belly pitted. Icon: the
     dead head and ribs over the glowing puddle. thunderclap: a cod jolted
     into a U by a white-hot hit on its flank, its flesh lit blue round the
     burst, a dotted shock ring, four jagged arcs to a sprat, a sweeper, a
     halfbeak and a scat, each crackling where it lands. Icon: the fish with
     the burst and four bolts. Their fish measure 0.22 and 0.23. Weakest:
     thunderclap's cod is smaller (60 px) than the set's subjects and its
     flash light is an even checker; the shock ring's dashes read as
     brackets. Next: galvanic, spore_queen, puppet_master, blackwater,
     smoke_body on `card_hd_24` frames 6-10, icons from 234; then
     apex_predator, frenzied_blood, pearl_cannon, turtle_shell on a
     `card_hd_25`, then job 4's keystones.
   - Progress (2026-12-04): **galvanic done** (`card_hd_24` frame 6,
     `icons_items` frame 234, its `like =` removed; the commit that adds
     this line): a snapper (118 px) locked rigid by a hit, the mint glob
     burst white-hot on its flank, the flesh lit blue round it, the current
     lighting its muscle bands amber from within (dashed and fading toward
     head and tail), every fin splayed stiff with sparks at the tips, frost
     crackle off its outline, an arc from its tail to a butterfish (the
     nearest fish, rank III) whose bands light too. Icon: the fish with two
     lit bands round the white-hot hit, sparks at its fin tips. Its fish
     measure 0.17. Weakest: the bands still read partly as a barred pattern
     at a glance; the butterfish is small (34 px). Next: spore_queen,
     puppet_master, blackwater, smoke_body on `card_hd_24` frames 7-10,
     icons from 235; then apex_predator, frenzied_blood, pearl_cannon,
     turtle_shell on a `card_hd_25`, then job 4's keystones.
   - Progress (2026-12-04): **spore_queen and puppet_master done**
     (`card_hd_24` frames 7-8, `icons_items` frames 235-236, their `like =`
     removed; the commit that adds this line). spore_queen: a killed bream
     drifting belly-up, milky-eyed, crowned by five glowing fungal clubs on
     bent stalks rising from its belly, roots and light in its flesh, a
     green halo in the water, spores puffing off and two flying on trails
     to a croaker. puppet_master: a turned emperor hung like a marionette
     on four glowing mycelium strings rising out of frame, its eye burning
     green, veins lit under its skin, its jaws driven onto a dartfish's
     tail. Icons: the corpse with three glowing clubs; a fish on three
     strings, green-eyed, jaws open. Their fish measure 0.22 and 0.21.
     Weakest: both big bodies are flat glow_deep away from their lights;
     spore_queen's crown is small (33 px) beside the corpse, and the icon's
     three clubs can still read as candles. Next: blackwater, smoke_body on
     `card_hd_24` frames 9-10, icons from 237; then apex_predator,
     frenzied_blood, pearl_cannon, turtle_shell on a `card_hd_25`, then
     job 4's keystones.
   - Progress (2026-12-04): **blackwater done** (`card_hd_24` frame 9,
     `icons_items` frame 237, its `like =` removed; the commit that adds
     this line): a free-floating ink cloud (about 100x49 px) of billows of
     different sizes, lit on the upper-left crests of the top ones, its
     heart glow_deep, tendrils curling off its trailing lobe, its lower
     left and its bottom; a big-eyed soldierfish fires into it and each
     shot slows the deeper it goes (a long streak outside, a shorter one at
     the rim with a bow arc, three stacked afterimages in a drag ring, a
     crawling shot in two drag rings) toward the creature's violet eyes in
     the dark. Icon: a lobed ink cloud, a magenta streak entering it, the
     shot slowed inside behind a bow arc, two violet eyes in its shadow.
     Its fish measures 0.38 (columns 10-66; the cloud is in the glow
     ramp). Weakest: the cloud is still a cumulus of round billows more
     than wispy ink, and the drag rings round the last shot read a little
     as a target. Next: smoke_body on `card_hd_24` frame 10, icon 238 (sheet
     24 is then full); then apex_predator, frenzied_blood, pearl_cannon,
     turtle_shell on a `card_hd_25`, then job 4's keystones.
   - Progress (2026-12-04): **smoke_body done; sheet 24 is full**
     (`card_hd_24` frame 10, `icons_items` frame 238, its `like =` removed;
     the commit that adds this line): the creature's double in ink smoke, a
     head billow with an empty eye socket and smoke fangs, then billows
     shrinking and parting toward its tail, streamers trailing up and back
     off them; a threadfin bream (upper right) fires at it where the
     creature was, the shot crossing a channel through its rear billows; an
     earlier shot went through its jaw and bursts on the shooter's own
     schoolmate (rank III), and the real creature (panel body mottled
     violet, a mint rim, a violet eye, three ivory fangs) grins at its double
     from the upper left. Icon: the smoke head with an empty socket and an
     open jaw, a shot inside it, puffs breaking off its tail. The two
     threadfins measure 0.56 and 0.60 against every plate, both against
     sepia_crest's ink cloud; with that cloud left out, 0.50 and 0.53.
     Weakest: the smoke body's middle billows are round balls, and the
     creature is small (40 px). Next: apex_predator, frenzied_blood,
     pearl_cannon, turtle_shell on a new `card_hd_25` (a cleared copy of
     sheet 24's master, registered in `art/src/index.lua`), icons from 239;
     then job 4's keystones on its frames 5-9.
   - Progress (2026-12-04): **`card_hd_25`'s master prepared** (the commit
     that adds this line): `art/pxo/card_hd_25.pxo`, a copy of sheet 24's
     master with its atmosphere, emblem and light layers cleared on all ten
     frames (checked: its layered import has the water layer row for row
     the same as sheet 24's and every other layer empty; the frame layer
     stays empty, no gems). Not in the build yet: with the first keystone
     drawn, add `art/src/card_hd_25.lua` (header, names, flags, as sheet
     24's) and register it in `art/src/index.lua` after `card_hd_24`. Next:
     apex_predator, frenzied_blood, pearl_cannon, turtle_shell on frames
     1-4, icons from 239; then job 4's keystones (pestilence, skewer,
     stilling_light, endless_hunger, thornback) on frames 5-9.
   - Progress (2026-12-05): **apex_predator done; `card_hd_25` in the
     build** (`card_hd_25` frame 1, `icons_items` frame 239, its `like =`
     removed; `art/src/card_hd_25.lua` added and registered after
     `card_hd_24`; the commit that adds this line): the creature as a moray
     (about 145 px) at the end of its dash, body stretched in a lunge with
     mint streaks trailing it, its jaws of needle fangs snapped through a
     wounded rockfish: the rear half clamped in the fangs (the lower tail
     lobe hidden behind the jaw), the front half flung up ahead, nose up,
     its dorsal fin already torn and scars on its flank, blood bursting
     white-hot between the halves, lighting the snout and lower jaw coral,
     and a ribbon of blood dragged back under the jaw. Icon: the moray's
     jaws full of fangs on the fish's rear, a coral burst, the fish's head
     flying off. Its fish measure 0.45 (small: 134 px). Weakest: the body's
     violet mottles are an even scatter of dashes; the rockfish's front
     half is small (28 px) beside the moray. Workflow note: the bridge has
     no tab switch and `open_file` opens a new tab, so save a master before
     opening another file. Next: frenzied_blood, pearl_cannon, turtle_shell
     on `card_hd_25` frames 2-4, icons from 240; then job 4's keystones on
     frames 5-9.
   - Progress (2026-12-05): **frenzied_blood and pearl_cannon done**
     (`card_hd_25` frames 2-3, `icons_items` frames 240-241, their `like =`
     removed; the commit that adds this line). frenzied_blood (Bloodlust):
     the Spitfin (about 80 px with its finfold) in a blood frenzy, a lumpy
     heart glowing coral through its violet flesh with uneven veins and red
     eyes, spitting globs packed tighter toward its ring maw (the tempo
     rising) at the chain of its kills: a goatfish taking a glob in the
     face, a wrasse rolled belly-up and bleeding, a skeleton, linked to it
     by a thread of blood motes. pearl_cannon: the Deepshell, its domed
     back plates each growing a pearl from seed-small at the tail to full
     at the head (loading on its own), a fired pearl on a nacre trail, its
     shock ring (blast rays inside) shattering a squirrelfish's magenta
     shots. Icons: the frenzied Spitfin with a red heart spitting a packed
     stream; the domed shell with three growing pearls, one fired into a
     ring. Their fish measure 0.40 and 0.44. Weakest: both subjects are
     smaller than sheet 24's (the Spitfin's body is about 72 px); the
     Deepshell's plates are flat dark panels; the blood-mote thread can
     read as a second stream; the ring around the pearl can read as a
     bubble. Next: turtle_shell on `card_hd_25` frame 4, icon 242; then
     job 4's keystones (pestilence, skewer, stilling_light, endless_hunger,
     thornback) on frames 5-9.
   - Progress (2026-12-05): **turtle_shell done; the Crest's 14 new
     keystones are all drawn** (`card_hd_25` frame 4, `icons_items` frame
     242, its `like =` removed; the commit that adds this line): the
     Anglerfish (its fanged head and lure out front, its tail fan behind)
     sunk heavy on the seabed under a great turtle carapace (about 80x27:
     vertebral and pleural scutes in `slate` with `steel` bevels and `rule`
     seams, notches where the seams meet the outline), its rim three
     stacked tiers for the extra chitin layers, silt kicked up at the rim;
     a magenta shot has cracked the outer tier (a void crack, ivory and
     haze chips), and the crack's shove waves (`glow_mid` inner, `glow_dark`
     outer, on both flanks) push a grunt and a cardinalfish tumbling away
     on streaks. Icon: the scuted dome with its tiers, the angler's fanged
     face under its front, a crack with sparks, shove arcs either side.
     Its fish measure 0.38. Weakest: the dome's smooth top still has a
     little of a cloche; the angler's head is small beside the shell; the
     shove arcs are two brackets with a gap over the top (the label band).
     Next: job 4's keystones (pestilence, skewer, stilling_light,
     endless_hunger, thornback) on `card_hd_25` frames 5-9, icons from 243;
     then the rest of job 5 by `grep -n 'like = "' cards.lua` (the Eyes,
     Belly, Hide and Heart plates on a new plate-style `card_hd_26`).
   - Progress (2026-12-05): **job 4's keystones begun: pestilence and
     skewer** (`card_hd_25` frames 5-6, `icons_items` frames 243-244, their
     `art =` removed; the commit that adds this line). pestilence: a dying
     mahi-mahi (about 130 px), milky-eyed and gaping, its rear two-thirds
     stained violet by venom that never wears off (blistered in clusters,
     mottled, its dorsal, anal and tail fins rotted ragged with glowing
     margins), the stain's ragged front creeping toward the head with
     blotches ahead of it; a sergeant major nips its rotted tail and the
     stain is already on its snout. skewer: one acid lance threaded through
     three fleeing fish (a surgeonfish, a trevally, a tarpon), glowing
     through each body and bursting white from each mouth, its head
     white-hot past the last; acid sprays in cones from the wounds onto an
     anchovy above and a triggerfish below. Icons: the half-stained fish
     with a milky eye and a ragged violet tail; two small fish on a mint
     lance, drops thrown up and down. Their fish measure 0.30 and 0.32.
     Weakest: pestilence's mottles are an even scatter of dashes and the
     scavenger's bite is small at 1:1; skewer's three fish are one size in
     a flat row, and the lance's glow through each body can read as a
     stripe. Next: stilling_light, endless_hunger, thornback on `card_hd_25`
     frames 7-9, icons from 245; then the rest of job 5 by
     `grep -n 'like = "' cards.lua` on a new plate-style `card_hd_26`.
   - Progress (2026-12-05): **stilling_light and endless_hunger done**
     (`card_hd_25` frames 7-8, `icons_items` frames 245-246, their `art =`
     removed; the commit that adds this line). stilling_light: a parrotfish
     stilled mid-gasp inside a pyramid-tipped prism of amber light (faces
     tinted on the atmosphere layer behind it, edges and face lines over
     it, a sheen streak, its bubbles stopped mid-rise, the light falling on
     the seabed under it); a mint glob strikes its upper tip, a white-hot
     burst and cracks running into it; the nearest fish, a rabbitfish, is
     half encased in a crystal forming round its head. endless_hunger: the
     creature as the Glass Medusa swimming bell-first, its bell a cup of
     dark violet glass (a specular streak, comb rows, a scalloped teal
     margin with violet eyes and ivory hooks) showing a gut packed with
     two skeletons, torn meat and the newest kill dissolving; its bloody
     oral arms haul a lizardfish into its mouth and its waving tentacles
     hold a filefish and snag a silverside. Icons: a fish in a block of
     amber, a glob cracking its corner; the bell with a skeleton in its gut
     over tentacles holding a fish. Their fish measure 0.35 and 0.42.
     Weakest: the crystal's bright outline still has something of a
     lozenge frame, and the parrotfish's dorsal is a comb; the medusa's
     tentacles are an even zigzag of one weight. Next: thornback on
     `card_hd_25` frame 9, icon 247; then the rest of job 5 by
     `grep -n 'like = "' cards.lua` on a new plate-style `card_hd_26`.
   - Progress (2026-12-05): **thornback done; job 4's keystones are all
     drawn** (`card_hd_25` frame 9, `icons_items` frame 247, its `art =`
     removed; the commit that adds this line). The creature as the Harpoon
     Eel, its head tucked low on the left bank, its body arched in a hump
     (drawn straight, then bent with Pixelorama's move a column band at a
     time) under shingled scutes like a sturgeon's, a darker second layer
     peeking out below them (the extra chitin), a hooked bone thorn on every
     scute raked toward the tail; a wahoo that rammed its shoulder is tipped
     nose-down into it, dead and milky-eyed, a thorn out through the top of
     its snout, its flank splitting white-hot as six bone darts fly out of
     it. Icon: one great hooked thorn out of a scuted back, a wahoo run
     through on it, two darts. The last draft's boxcar is gone: the hump
     and the sawtooth scutes carry it. Its fish measures 0.55 (best match
     sheet 24's threadfins: both long and straight-edged; uneven forked bars
     and a dotted lateral line brought it from 0.57). Weakest: the body is
     slim under the thorns and reads a little as a caterpillar at 1:1; the
     wahoo's head is mostly hidden, so the run-through reads mainly by its
     bloodied tip; at 16 px the icon is a grey shape under a blue blob.
     Sheet 25's frame 10 stays empty. Next: job 30 (the coordinator's
     priority), then the rest of job 5 by `grep -n 'like = "' cards.lua`
     (the Eyes from `etchers_eye`, then the Belly, Hide and Heart) on a new
     plate-style `card_hd_26`.
   - Progress (2026-12-05): **`card_hd_26`'s master prepared** in the plate
     style (the commit that adds this line): `art/pxo/card_hd_26.pxo`, a
     copy of sheet 23's master (the last plate-style sheet; sheets 24-25 are
     the keystones' action style with an empty frame layer) with its
     atmosphere, emblem and light layers cleared on all ten frames, its
     water and frame layers kept. Gems redrawn in the families' four steps
     for the Eyes in cards.lua order: etchers_eye ACID, flash_eye and
     storm_eye LIGHT, hive_eye and puppeteer_eye SPORE, far_sight and
     calm_eye INK, chain_focus and killers_eye BLOOD, pearl_eye SHELL
     (checked: its layered import has the water row for row the same as
     sheet 23's, the frame layer the same outside the gems, each gem the
     same as sheet 23's gem of its family, every other layer empty). Not in
     the build yet: with the first plate drawn, add `art/src/card_hd_26.lua`
     and register it after `card_hd_25`. Next: the ten Eyes on frames 1-10,
     icons from 248; bastion_eye then opens `card_hd_27`.
   - Progress (2026-12-05): **etchers_eye done; `card_hd_26` in the build**
     (`card_hd_26` frame 1, `icons_items` frame 248, its `like =` removed;
     `art/src/card_hd_26.lua` added and registered after `card_hd_25`; the
     commit that adds this line). An almond eye of the creature's filling
     the dish, its corners over the ring, hooded by violet lids; its slit
     mint iris is etched round with notches, two lit for the two corroded
     fish it watches: a porgy pitted with glowing acid craters and a
     pinfish pitted too; acid tears from its corner etch glowing grooves
     down the ring. Icon: the hooded almond eye, a slit mint iris with two
     lit notches, acid tears falling from its corner. Its fish measure 0.37.
     Weakest: the notches barely read at 1:1 (the eye reads as watching the
     corroded fish more than as counting them); the lids are an even violet
     band round the eye; the tears and grooves on the ring are faint.
     Next: flash_eye and storm_eye (LIGHT) on frames 2-3, icons from 249;
     then hive_eye, puppeteer_eye (SPORE), far_sight, calm_eye (INK),
     chain_focus, killers_eye (BLOOD), pearl_eye (SHELL) on frames 4-10.
   - Progress (2026-12-05): **flash_eye and storm_eye** (`card_hd_26`
     frames 2-3, `icons_items` frames 249-250, the sheet's first two new
     frames; their `like =` removed; the commit that adds this line).
     flash_eye: the eye snapped wide in a lens of violet lids pointed over
     the ring at both corners, its amber iris blazing to a white-hot core,
     the flash bursting in rays of uneven length over the lids and the ring;
     one beam lands on a pompano's face (falcate fins, a forked tail),
     locked in frost crackle, its face lit amber. storm_eye: the eye calm at
     the heart of a storm, a still amber iris with a round void pupil inside
     an eyewall of violet cloud flickering with lightning, two spiral arms
     sweeping out over the ring left and right; bolts jump from the arms to
     a hake, a blenny on the seabed and a sardine, each crackling where it
     lands. Icons: the lens eye with a blazing iris in eight rays; the calm
     eye in a violet swirl, a bolt off its arm. Their fish measure 0.42 and
     0.28. Weakest: flash_eye's diagonal rays are thin single pixels and the
     right side of its plate is empty water; storm_eye's cloud arms are
     smooth ribbons more than billows, and its blenny is a plain sausage.
     Next: hive_eye and puppeteer_eye (SPORE) on frames 4-5, icons from 251;
     then far_sight, calm_eye (INK), chain_focus, killers_eye (BLOOD),
     pearl_eye (SHELL) on frames 6-10; bastion_eye opens `card_hd_27`.
   - Progress (2026-12-05): **hive_eye and puppeteer_eye** (`card_hd_26`
     frames 4-5, `icons_items` frames 251-252; their `like =` removed; the
     commit that adds this line). hive_eye: a compound eye domed in the dish
     in a violet socket, its facets round lenses packed like a hive's cells
     (lit upper left, shaded lower right), a dark pseudopupil, cells torn
     open at its upper left; its brood, five mint hatchlings, squeeze out
     over the ring, cross the water and feed on an ocean sunfish (two
     latched on, coral wounds). puppeteer_eye: the eye half-lidded and sly,
     tilted down at its puppet, a green iris and mycelium veins in the
     white; a glowing cord from its corner branches to a turned wolffish's
     dorsal, its tail and, round its belly, its lower jaw; the wolffish,
     green-eyed and veined, has its fangs clamped through a capelin in a
     spray of blood. Icons: the faceted dome with a hatchling leaving it;
     the sly green eye on a cord to a fish below. Their fish measure 0.46
     and 0.47. Weakest: the hive's lenses read as a field of small plus
     shapes up close, its socket barely breaks the ring (the hatchlings do);
     the wolffish's head is a plain blunt wedge, its bite small at 1:1.
     Next: far_sight and calm_eye (INK) on frames 6-7, icons from 253; then
     chain_focus, killers_eye (BLOOD), pearl_eye (SHELL) on frames 8-10;
     bastion_eye opens `card_hd_27`.
   - Progress (2026-12-05): **far_sight and calm_eye** (`card_hd_26`
     frames 6-7, `icons_items` frames 253-254; their `like =` removed; the
     commit that adds this line). far_sight: the eye on a telescoping
     violet stalk of three sections (mint collars, a sheen on each) out of
     the dish and over the ring, its lens trained along a dotted violet cone
     on a milkfish far off, drawn small and dim, inked (its eye turned
     magenta) and struck by a glob. calm_eye: the eye at rest, heavy lids
     lowered evenly to a thin lens, lashes hanging, a still ink-blue iris;
     a ring of still water in violet dots round it, a seatrout's two shots
     stalled at its edge and breaking up into ink, the seatrout struck by
     the creature's glob. Icons: the eye on its stalk; the lowered eye, a
     shot breaking into ink above it. Their fish measure 0.45 (the iris
     counted with it) and 0.50. Weakest: the stalk is a flat violet box
     more than a cylinder, and far_sight's gaze cone is faint; calm_eye's
     lid mass is large beside its thin opening, and its glob's hit is small.
     Next: chain_focus and killers_eye (BLOOD) on frames 8-9, icons from
     255; then pearl_eye (SHELL) on frame 10; bastion_eye opens
     `card_hd_27`.
   - Progress (2026-12-05): **chain_focus and killers_eye** (`card_hd_26`
     frames 8-9, `icons_items` frames 255-256; their `like =` removed; the
     commit that adds this line). chain_focus: the eye narrowed in focus, a
     coral iris round a tight slit; a stringer of blood-red links (a ring
     link and an edge-on link in turn) sags from its corner and holds its
     chain of kills hung head up by the mouth: a fresh grunt, bitten and
     bleeding, a dead sweeper, milky-eyed and torn, and one picked to the
     bone. killers_eye: a great glossy black eye rimmed coral_deep in a lens
     of violet skin, three old scars raked across it and over the ring, the
     bleeding fish's red caught in the eye, its white membrane rolling up
     from below; a tuna torn down to its front third flees left, its spine
     and ribs bared, its blood dragged back toward the eye. Icons: the
     coral slit eye with a chain to a hung fish; the black eye in scarred
     skin. Their fish measure 0.41 and 0.53. Weakest: the hung fish are
     small (16x27) and the chain thin; the tuna's blood is a solid smear
     more than a cloud, and the icon's hung fish is a blue bar at 16 px.
     Next: pearl_eye (SHELL) on frame 10, icon 257 (sheet 26 is then
     full); bastion_eye opens `card_hd_27`.
   - Progress (2026-12-05): **pearl_eye; sheet 26 is full** (`card_hd_26`
     frame 10, `icons_items` frame 257; its `like =` removed; the commit
     that adds this line): the eye between two ribbed mussel-dark valves
     for lids (`violet_dark`, ribs fanning from each umbo in `violet` with
     `violet_deep` grooves, a `violet_light` lit edge), nacre-lined at the
     margins, its eyeball a great pearl (bone_warm, ivory, haze, steel,
     pink and blue orient) round a void pupil; three pearls loaded in
     slate cups on the upper valve over the ring; one fired from the
     corner on a dotted nacre trail cracks a mojarra's face (void cracks,
     nacre chips, a dotted ring). Icon: the ribbed valves round the pearl
     eye, three pearls above. Its fish measures 0.54 (best match sheet
     20's pomfret). Weakest: the pearl stops short of the right corner,
     so the valve's violet fills it (it reads as the eye glancing left);
     the loaded pearls are small. Next: bastion_eye opens `card_hd_27`:
     prepare its master as `card_hd_26`'s was (ecae950: a file copy of
     the plate-style master `card_hd_26.pxo`, atmosphere, emblem and light
     cleared on all ten frames, water and the bone-ring frame layer kept,
     gems redrawn by family in cards.lua order: SHELL for bastion_eye, then
     VENOM, VENOM, ACID, ACID, LIGHT, LIGHT, SPORE, SPORE, INK for the
     Belly's toxic_carcass, bile_sac, digestive_acid, acid_reflux,
     flash_gut, lure_gut, brood_feast, fruiting_body, snuffing_gut on
     frames 2-10); with bastion_eye drawn, add `art/src/card_hd_27.lua` and
     register it after `card_hd_26` in `art/src/index.lua`; then the rest
     of the Belly, the Hide and the Heart.
   - Progress (2026-12-05): **`card_hd_27`'s master prepared** in the plate
     style (the commit that adds this line): `art/pxo/card_hd_27.pxo`, a
     file copy of sheet 26's master with its atmosphere, emblem and light
     layers cleared on all ten frames, its water and bone-ring frame layer
     kept, the gems redrawn in the families' four steps in cards.lua order:
     bastion_eye SHELL (with the pearl's two orient pixels), toxic_carcass
     and bile_sac VENOM, digestive_acid and acid_reflux ACID, flash_gut and
     lure_gut LIGHT, brood_feast and fruiting_body SPORE, snuffing_gut INK
     (checked: its layered import has the water row for row the same as
     sheet 26's, the frame layer the same outside the gems, each gem the
     same as sheet 26's gem of its family or sheet 23's for VENOM, every
     other layer empty). Not in the build yet: with bastion_eye drawn, add
     `art/src/card_hd_27.lua` and register it after `card_hd_26`. Next:
     bastion_eye on frame 1, icon 258; then the Belly's nine on frames 2-10.
   - Progress (2026-12-05): **bastion_eye done; `card_hd_27` in the build**
     (`card_hd_27` frame 1, `icons_items` frame 258, its `like =` removed;
     `art/src/card_hd_27.lua` added and registered after `card_hd_26`; the
     commit that adds this line): the eye held still and wide under
     armoured lids, keeled bone scutes packed along them, the upper lid's
     outer row standing proud like battlements; a round mint iris; a nacre
     bulwark round the eye in two arcs; a knifejaw spits magenta shots into
     the left arc, the third caught in a bright pocket of the film, the
     swallowed ones coating into pearls on their way to the lower lid, the
     fourth seated in its corner (a shell loaded); a shot from off the
     plate sinks into the right arc. Icon: the eye under three bone scutes,
     a mint iris, scutes on the lower lid. Its fish measures 0.38. Weakest:
     the knifejaw is the shooter, not struck (the rule only swallows its
     shots); the shots and pearls are small at 1:1 and the chain can read
     as a string of beads; the arcs are thin lines; the icon's scutes read
     as a stony brow more than as plates at 16 px. Next: toxic_carcass and
     bile_sac (VENOM) on frames 2-3, icons from 259; then digestive_acid,
     acid_reflux, flash_gut, lure_gut, brood_feast, fruiting_body,
     snuffing_gut on frames 4-10.
   - Progress (2026-12-05): **toxic_carcass done** (`card_hd_27` frame 2,
     `icons_items` frame 259, its `like =` removed; the commit that adds
     this line): a poisoned fish's carcass across the dish, belly up, its
     head milky-eyed and gaping, its body torn off to a bare spine and
     ribs; a venom cloud billows from the tear and the mouth over the
     ring and drifts left over a unicornfish swimming into it, blotched
     with three stacks; a small puff off the tail on the right. Icon: a
     violet cloud over a fishbone with a blue head. Its fish measure 0.30.
     Weakest: the cloud is one dense violet mass (its inner billows help
     but it still reads heavy), it sits behind the unicornfish rather than
     round it; the unicornfish's horn is small; the carcass's hanging
     dorsal is a comb under its head. Next: bile_sac (VENOM) on frame 3,
     icon 260; then digestive_acid, acid_reflux, flash_gut, lure_gut,
     brood_feast, fruiting_body, snuffing_gut on frames 4-10.
   - Progress (2026-12-05): **bile_sac done** (`card_hd_27` frame 3,
     `icons_items` frame 260, its `like =` removed; the commit that adds
     this line): a pear-shaped violet bile sac filling the dish, meat
     chunks and a bone stewing in it, veined, its duct out over the ring
     to a coral sphincter spitting mint globs laced with violet bile, three
     drops trailing each; the first bursts on a lumpfish's face with three
     stack blotches; meat drifts in from the right toward the sac. Icon:
     the violet sac with a meat chunk in it, its duct ending in a coral
     sphincter, a drop below. Its fish measures 0.57 (best match sheet
     20's frame 8; a round fish is generic). Weakest: the lumpfish is a
     round blob with a stubby tail, close to the measure's limit; the
     meat chunks in the sac read as red spots; the globs are small. Next:
     digestive_acid and acid_reflux (ACID) on frames 4-5, icons from 261;
     then flash_gut, lure_gut, brood_feast, fruiting_body, snuffing_gut on
     frames 6-10.
   - Progress (2026-12-05): **digestive_acid done** (`card_hd_27` frame 4,
     `icons_items` frame 261, its `like =` removed; the commit that adds
     this line): the dish as a stomach lined with coral folds, a pool of
     glowing acid in it dissolving a kill down to its skull; acid bursts
     up in drops that fly out over the ring both ways, pitting a toadfish
     on the left and a fusilier on the right with a crater each. Icon: a
     coral-lined stomach of green acid, a skull in it, drops flying up.
     Its fish measure 0.43. Weakest: the stomach reads as a pink-lined
     bowl of green soup more than an organ; the toadfish is long and flat
     and reads a little as a submarine (its mouth is a straight black
     strip); the drops are single small dashes. Next: acid_reflux (ACID)
     on frame 5, icon 262; then flash_gut, lure_gut, brood_feast,
     fruiting_body, snuffing_gut on frames 6-10.
   - Progress (2026-12-05): **acid_reflux done** (`card_hd_27` frame 5,
     `icons_items` frame 262, its `like =` removed; the commit that adds
     this line): the creature's head reared up in the dish (violet skin, a
     lit cranium, a heavy brow over a mint eye, red gill slits on its neck),
     jaws agape, retching a gout of acid with half-digested meat in it; the
     gout leaves the mouth wide, lumps and necks as it arcs high over the
     right arm, and lands on the thickest school, six scad packed under the
     arm, in a splash crown, a crater on every fish, the spill pooling on
     the mound (tier III); two scad on the left are spared. Icon: the violet
     head agape, a thick mint gout flaring into a gob up and right, drops
     flung. Its fish measure 0.26. Weakest: the rising gout is still a
     smooth band and can read as a ribbon or hose; the head is a large flat
     violet mass; the six scad are one sprite repeated; the splash buries
     the struck fish's back. Next: flash_gut and lure_gut (LIGHT) on frames
     6-7, icons from 263; then brood_feast, fruiting_body (SPORE),
     snuffing_gut (INK) on frames 8-10.
   - Progress (2026-12-05): **flash_gut done** (`card_hd_27` frame 6,
     `icons_items` frame 263, its `like =` removed; the commit that adds
     this line): the stomach in the dish lit up like a lantern (a coral wall
     veined `coral_dark`, the glow stepping amber_dark to a white-hot core),
     its kill a dark silhouette inside, bones showing, its gullet out over
     the ring; the flash bursts in eight amber rays of uneven length over
     the ring and arms, three of them ending on fish caught stiff in frost
     crackle with their faces lit amber (a barred spadefish, a halfbeak, a
     goatfish with its barbels), and from the goatfish an arc jumps on to a
     boxfish (tier III). Icon: the glowing stomach on its gullet, a dark
     fish inside, eight short rays. Its fish measure 0.24. Weakest: the
     round stomach in its rays reads first as a sun; the halfbeak and the
     boxfish are small; the vertical ray is two pixels wide. Next: lure_gut
     (LIGHT) on frame 7, icon 264; then brood_feast, fruiting_body (SPORE),
     snuffing_gut (INK) on frames 8-10.
   - Progress (2026-12-05): **lure_gut done** (`card_hd_27` frame 7,
     `icons_items` frame 264, its `like =` removed; the commit that adds
     this line): the creature's gut a violet dome in the dish, mottled and
     folded, three coral stalks grown from it (three lures at most): two
     arch out over the arms to glowing amber lures with fanged mouths, one
     clamped on a john dory's back (blood at the fangs, crackle on its
     flank: tier III's paralysing bite), one gaping over a butterflyfish;
     the third still a bud on the ring. Icon: a coral stalk from a violet
     mound to a fanged amber lure. Its fish measure 0.36. Weakest: the dome
     and its three stalks can read as a bug with feelers; the lures are
     11 px and their teeth a grin more than a bite; the dory's back is
     hidden under the lure. Next: brood_feast and fruiting_body (SPORE) on
     frames 8-9, icons from 265; then snuffing_gut (INK) on frame 10; then
     the rest of the Belly on a new `card_hd_28`.
   - Progress (2026-12-05): **brood_feast done** (`card_hd_27` frame 8,
     `icons_items` frame 265, its `like =` removed; the commit that adds
     this line): a clutch of four glowing spore-green eggs in the dish, an
     embryo curled in each with a violet eye; meat drifts in from the left
     to feed them; a fifth egg on the ring has torn open and its mint
     hatchling bursts out, fangs bared, toward a marbled grouper, two
     spores flung up from the shell (tier III). Icon: a mint hatchling over
     two green eggs with curled embryos. Its fish measure 0.54 (best match
     sheet 26's pearl_eye mojarra; a plain grouper measured 0.67, so it was
     marbled). Weakest: the eggs can read as green eyeballs; the meat is
     small at 1:1; the hatchling is small beside the grouper and still
     some way from it. Next: fruiting_body (SPORE) on frame 9, icon 266;
     then snuffing_gut (INK) on frame 10; then the rest of the Belly on a
     new `card_hd_28`.
   - Progress (2026-12-05): **fruiting_body done** (`card_hd_27` frame 9,
     `icons_items` frame 266, its `like =` removed; the commit that adds
     this line): a violet toadstool grown from a kill in the dish (a red
     fish belly up, milky-eyed, the stalk's bulb rooted in its belly), a
     skirt on the pale fibrous stalk, its gills glowing spore green; the
     cap bursts, torn open at the top and split to the rim by two glowing
     cracks, five spores flung out on dust trails (three from the tear,
     one from each crack); one has struck a barracuda under the left arm
     and a mint hatchling breaks out of the wound (tier III). Icon: the
     violet toadstool with its green cracks and gills on a red fish, three
     spores over it. Its fish measures 0.35. Weakest: a puffball under a
     green plume read as a turnip (twice), so the fruiting body is a
     toadstool; its two cracks meet at the tear in a V that can read as a
     pattern more than a split; the dust trails are dark dots that nearly
     vanish at 1:1, so the spores read as loose green beads; the hatchling
     is small and its head close to the arm. Next: snuffing_gut (INK) on
     frame 10, icon 267; then the rest of the Belly on a new `card_hd_28`.
   - Progress (2026-12-05): **snuffing_gut done; `card_hd_27` full**
     (`card_hd_27` frame 10, `icons_items` frame 267, its `like =`
     removed; the commit that adds this line): the gut in the dish
     swirling with ink, two violet arms spiralling in on its kill's bones;
     two magenta enemy shots drawn in from the right, one snuffed dim on
     the outer arm, one gone dark on the inner; two mint globs leave the
     swirl on the left and a third bursts on a palette tang's face (a
     crater and spray at its mouth). Icon: the violet swirl, a magenta
     shot going in at the top right, a mint glob coming out at the bottom
     left. Its fish measures 0.46 (0.73 at first against sheet 26's
     hive_eye fish while its body was plain `glow_mid`: the palette loop
     was lit `glow` and the lower body `glow_dark`). Weakest: the swirl's
     arms are near-concentric and the disc can read as a portal; the
     shots are small at 1:1 and nothing shows the ink taking them except
     their place on the arms; the tang's marking is boxy. Next: a new
     `card_hd_28` for ink_reserve, blood_trail, glutton, calcified_gut,
     bone_feast, then the Hide's first five (weeping_hide, puffer_hide,
     acid_blood, seeping_hide, charged_hide).
   - Progress (2026-12-05): **`card_hd_28`'s master prepared** in the plate
     style (the commit that adds this line): `art/pxo/card_hd_28.pxo`, a
     file copy of sheet 27's master with its atmosphere, emblem and light
     layers cleared on all ten frames, its water and bone-ring frame layer
     kept, the gems redrawn in the families' four steps in cards.lua order:
     ink_reserve INK, blood_trail and glutton BLOOD, calcified_gut and
     bone_feast SHELL (with the pearl's two orient pixels), weeping_hide
     and puffer_hide VENOM, acid_blood and seeping_hide ACID, charged_hide
     LIGHT (checked: its layered import has the water row for row the same
     as sheet 27's, the frame layer the same outside the gems, each gem the
     same as sheet 27's gem of its family or sheet 26's for BLOOD, every
     other layer empty). Not in the build yet: with ink_reserve drawn, add
     `art/src/card_hd_28.lua` and register it after `card_hd_27`. Next:
     ink_reserve on frame 1, icon 268; then the other nine on frames 2-10.
   - Progress (2026-12-05): **ink_reserve done** (`card_hd_28` frame 1,
     `icons_items` frame 268, its `like =` removed; `art/src/card_hd_28.lua`
     added and registered after `card_hd_27`; the commit that adds this
     line): an ink sac in the dish, its upper third translucent violet with
     two meat chunks sinking and dissolving into the black ink below a lit,
     broken ink level; a coral gullet with folded walls reaches over the
     ring on the left to swallow the meat drifting in; a violet siphon on
     the right jets a glow-blue ink cloud; a clown triggerfish's magenta
     shot glances off the cloud's crest and skids away up and left (the
     slip), and an ink tendril curls over the triggerfish's brow, its eye
     turned magenta (tier III). Icon: a teardrop of ink, its top
     translucent with a meat chunk in it, a magenta shot bouncing off its
     side. Its fish measures 0.51. Weakest: the sac is a dark round shape
     in the porthole and close to reading as a pupil; the gullet is a
     straight pink tube; the deflected shot reads as a shot over the cloud
     more than one turned by it (its trail is two dots). Next: blood_trail
     (BLOOD) on frame 2, icon 269; then glutton, calcified_gut, bone_feast,
     weeping_hide, puffer_hide, acid_blood, seeping_hide, charged_hide.
   - Progress (2026-12-05): **blood_trail done** (`card_hd_28` frame 2,
     `icons_items` frame 269, its `like =` removed; the commit that adds
     this line): a herring split in two in the dish by the creature's shot,
     its mint wake running in from the left under the arm, blood bursting
     white-hot between the head (milky-eyed, a bone poking from the torn
     edge) and the rear half knocked tail-down; the damage left over
     streaks on as a broken blood trail, segments thickening toward their
     head, over the ring to a bluefin trevally's cheek, a wound with an
     ivory flash, and the wound bleeds back along its belly in wisps (tier
     III). Icon: a red streak rising into a burst on a blue fish's face.
     Its fish measures 0.40. Weakest: the rear half stood tail-down reads
     as a blue post more than half a fish; the wake is a thin green beam;
     the trail's segments read as flying dashes; the icon's fish is small
     with a weak tail. Next: glutton (BLOOD) on frame 3, icon 270; then
     calcified_gut, bone_feast, weeping_hide, puffer_hide, acid_blood,
     seeping_hide, charged_hide.
   - Progress (2026-12-05): **glutton done** (`card_hd_28` frame 3,
     `icons_items` frame 270, its `like =` removed; the commit that adds
     this line): the dish heaped with meat, chunks with fat streaks piled
     to its rim and spilling over the ring, a rib bone sticking up from
     the heap; on the right the chain's tenth kill, a fish stripped to its
     skeleton (an ivory skull with a dark socket and bared teeth, spine,
     neural spines, raked ribs, a fanned tail), its flesh bursting off in
     six chunks that fly into the dish trailing drops; on the left the
     chain's earlier kills, three smaller skeletons fading with distance,
     each dropping a single chunk. Icon: a heap of meat with a bone
     sticking up and two more chunks falling onto it. No enemy-blue fish
     to measure (the kills are bones). Weakest: the heap at 1:1 can read
     as a bowl of berries; the left skeletons are small and the chain
     between the kills is only implied by their line; the icon can read as
     a cake with a candle. Next: calcified_gut (SHELL) on frame 4, icon
     271; then bone_feast, weeping_hide, puffer_hide, acid_blood,
     seeping_hide, charged_hide.
   - Progress (2026-12-05): **calcified_gut done** (`card_hd_28` frame 4,
     `icons_items` frame 271, its `like =` removed; the commit that adds
     this line): the gut turned to a whelk shell in the dish, its spire up
     and right breaking the ring, chalky whorls lit ivory and bone with
     violet sutures and spiral grooves, knobs on the shoulder, a glossy
     coral aperture down its left side swallowing the meat that drifts in
     from the left; three loaded shells, pearls with pink and blue orient,
     have rolled out of its canal onto the seabed; on the right a bigeye
     killed, a wound on its back and two bone splinters bursting from it
     (tier III). Icon: a whelk with a coral aperture, a meat chunk going
     in, a pearl beside it. Its fish measures 0.47. Weakest: the splinters
     are thin and leave the bigeye's back in a V that can read as
     antennae; the spire's top is blunt where it meets the ring; the
     pearls are three copies of one sprite (they are made things). Next:
     bone_feast (SHELL) on frame 5, icon 272; then weeping_hide,
     puffer_hide, acid_blood, seeping_hide, charged_hide.
   - Progress (2026-12-05): **bone_feast done** (`card_hd_28` frame 5,
     `icons_items` frame 272, its `like =` removed; the commit that adds
     this line): the creature's chitin regrowing in the dish, arched mint
     bands shingled into a dome, each with a lit rim over a dark seam and
     cut into plates, the newest band at its foot still bone (ivory, bone,
     haze) with mint glowing in the joints where it fuses; on the right an
     elite killed (a magenta crest of spines, a magenta eye and anal fin,
     magenta speckles), its rear half stripped to the spine, ribs and tail
     rays, its bones streaming in shards along the seabed into the new
     band. Icon: the banded mint dome on a band of bone, a magenta-tipped
     shard flying in. Its fish measures 0.58 (0.61 against the bigeye on
     frame 4 before the speckles; it is close to the limit). Weakest: the
     banded dome reads as a stacked pagoda or a cloche more than armour
     (a brick-seamed block before it was trimmed); the shards are small
     dashes along the seabed; the icon is the same tiered dome. Next:
     weeping_hide (VENOM) on frame 6, icon 273; then puffer_hide,
     acid_blood, seeping_hide, charged_hide.
   - Progress (2026-12-05): **weeping_hide done** (`card_hd_28` frame 6,
     `icons_items` frame 273, its `like =` removed; the commit that adds
     this line): the creature rising up the dish on a diagonal, head
     upper right, a dark body (`panel` flesh, `violet_deep` mottles) in a
     teal rim, a mint eye with a slit pupil, interlocking ivory fangs, two
     gill slits; four mint scutes shingled down its back, their rear
     corners standing proud in a saw-tooth, to a forked mint tail over
     the ring's lower left; two scutes cracked, the cracks glowing violet
     and weeping, three tears running down the hide to beads on the belly
     and drops falling into a violet haze that pools in the dish and
     spills out along the seabed both ways; a barred spadefish and a
     striped goatfish swim in it, violet poison blotches on their flanks,
     small puffs of haze at their height. Icon: a cracked mint hide slab
     weeping a big violet tear and a drop into a haze. Its fish measure
     0.29. Weakest: at 1:1 the creature is small and its dark head sinks
     into the dish's dark top (only the rim, eye and fangs carry it); the
     haze sits along the seabed like a bank of cloud and the fish swim
     over it more than in it; the tears and beads are small; the icon's
     slab over a hanging tear can read as a lamp. Next: puffer_hide
     (VENOM) on frame 7, icon 274; then acid_blood, seeping_hide,
     charged_hide.
   - Progress (2026-12-05): **puffer_hide done** (`card_hd_28` frame 7,
     `icons_items` frame 274, its `like =` removed; the commit that adds
     this line): the creature puffed into a spiny ball 47 px wide,
     centred up and right of the dish so it bursts out of the porthole
     (the ring shows at its lower left), a dark back with a violet_deep
     lit crescent over a pale teal belly whose line curves round the
     ball, a big mint-ringed eye, a bone beak, a pectoral fin, a forked
     tail, short bone spikes over the hide; the scute on its crown split
     in two, venom welling from the crack and running down; eighteen
     bone spines tipped violet all round; a hogfish (dark snout, trailing
     dorsal rays, lyre tail) and a cardinalfish (big eye, eye stripe, a
     dark bar at the tail) rammed onto the spines, a white-hot hit in
     venom at each contact and three poison blotches on each. Icon: the
     spiny ball with its eye, beak and tail, violet tips on the spines.
     Its fish measure 0.26. Weakest: the eye is a mint ring that can read
     as a hole; the hogfish's snout meets the spines behind the ring, so
     the hit sits on the ring more than on the fish; the hogfish's
     trailing rays are thin lines; the icon at 1:1 is close to a sea
     urchin. Next: acid_blood (ACID) on frame 8, icon 275; then
     seeping_hide, charged_hide.
   - Progress (2026-12-05): **acid_blood done** (`card_hd_28` frame 8,
     `icons_items` frame 275, its `like =` removed; the commit that adds
     this line): the creature side-on across the dish, head right past the
     ring, violet flesh on a teal belly rim, a violet eye with a slit,
     ivory fangs on coral lips, bone scutes shingled down its back; the
     middle scute cracked, its acid blood gushing from the crack in a
     thick, lumpy arc up and back over the tail, breaking at the crest
     into globs that fall to a splash crown, a runnel down its flank
     dripping into the dish; the acid pooled in the seabed's basin under
     the dish, 124 px wide, its surface lit by the splash; a ladyfish on
     the left and a weever on the right skimming the pool, both pitted
     with acid craters, bubbles rising off the pool and the craters round
     them (tier III's burn). Icon: a mint drop falling to a wide pool, a
     splash at its edges. Its fish measure 0.30. Weakest: the body is a
     long violet slab, plain below the scutes; the scutes read as spikes
     more than plates; the runnel is a thin line at 1:1; the gush's crest
     breaks into two blobs that can read as a hook; the icon can read as a
     flame on a dish. Next: seeping_hide (ACID) on frame 9, icon 276; then
     charged_hide (LIGHT) on frame 10, icon 277.
   - Progress (2026-12-05): **seeping_hide done** (`card_hd_28` frame 9,
     `icons_items` frame 276, its `like =` removed; the commit that adds
     this line): the creature side-on across the dish, head left past the
     ring, armoured with arched bone plates down its back; the second
     plate torn away, the bare skin in the gap glowing with seeping acid
     that films down its flank into three drips; the torn plate sinking
     beside the dish, a coral torn edge; the creature's spit trails from
     its lips and splashes on a rudderfish's face, three acid craters
     spreading back along its flank (the extra stacks). Icon: a bone plate
     on a violet hump, its torn edge giving onto a glowing seep that
     drips. Its fish measures 0.48. Weakest: the plates sit on the back
     like caps more than overlapping armour; the seep in the gap can read
     as a small green ghost; the sinking plate is a sliver at 1:1; the
     rudderfish is boxy with thin tail lobes; nothing shows tier III's
     longer corrosion. Next: charged_hide (LIGHT) on frame 10, icon 277;
     then the studio logo (job 32), then `card_hd_29`.
   - Progress (2026-12-05): **charged_hide done; `card_hd_28` full**
     (`card_hd_28` frame 10, `icons_items` frame 277, its `like =`
     removed; the commit that adds this line): the creature side-on across
     the dish, head left past the ring (seeping_hide's body, retyped,
     without its plates), its flank cracked in a branching crack charged
     amber (an `amber_light` core, `amber`, `amber_dark` ends, `ivory` hot
     points), sparks leaping off its back, tail and belly; its spit hits a
     halfbeak's tail in an ivory star round the mint glob, and the hit arcs
     on in amber zigzags to a pomfret and from it to a scat (tier III's two
     in a row), ivory and `glow_light` crackle on each. Icon: a violet
     scale with an amber crack, an arc leaping from it to a small fish. Its
     fish measure 0.27. Weakest: the creature repeats seeping_hide's pose;
     the chain's three fish are small and crowded at the left, the arcs
     between them short; the right half of the plate is quiet; the icon's
     arc is thin and its scale can read as a plum. Next: the studio logo
     (job 32), then `card_hd_29` (lightning_rod onward).
   - Progress (2026-12-05): **`card_hd_29`'s master prepared** in the plate
     style (the commit that adds this line): `art/pxo/card_hd_29.pxo`, a
     file copy of sheet 28's master with its atmosphere, emblem and light
     layers cleared on all ten frames, its water and bone-ring frame layer
     kept, the gems redrawn in the families' four steps in cards.lua order:
     lightning_rod LIGHT, mould_hide and mindspore_hide SPORE, smoke_screen
     and escape_reflex INK, blood_rage and vengeful_hide BLOOD, shed_skin
     and gulping_hide SHELL (with the pearl's two orient pixels), sea_wasp
     VENOM (checked: its layered import has the water row for row the same
     as sheet 28's, the frame layer the same outside the gems, each gem
     the same as sheet 28's gem of its family or sheet 27's for SPORE,
     every other layer empty). Not in the build yet: with lightning_rod
     drawn, add `art/src/card_hd_29.lua` and register it after
     `card_hd_28`. Next: lightning_rod on frame 1, icon 278; then the
     other nine on frames 2-10.
   - Progress (2026-12-05): **lightning_rod done; `card_hd_29` in the
     build** (`card_hd_29` frame 1, `icons_items` frame 278, its `like =`
     removed; `art/src/card_hd_29.lua` added and registered after
     `card_hd_28` in `art/src/index.lua`; the commit that adds this line):
     the creature rearing upright in an S through the dish (a new pose),
     head right over the ring's top with its jaws agape, the tail tapering
     down-left past the ring in a fin fringe; its neck's hide cracked in a
     five-armed burst, white-hot, and from each arm a bolt (an ivory core
     over amber_light) zigzags out to one of the five fish nearest it: a
     lanternfish (a row of photophores), a foxface (a dark face mask) and a
     needlefish on the left, a hatchetfish (a keel of photophores) and a
     striped sweetlips on the right, a flash on each fish's face and
     crackle beside it (tier III's paralysis). Icon: the creature upright,
     jaws open, three bolts leaping from its cracked neck. Its fish measure
     0.20. Weakest: the bolts are even zigzags and tangle where three cross
     the ring's left side; the lanternfish over the wing and the foxface
     are small and plain at 1:1 (the photophores and the mask barely show);
     the jaws are straight and the teeth an even comb; the icon's jaws read
     as a red visor and its bolts are small at 1:1. Next: mould_hide
     (SPORE) on frame 2, icon 279; then mindspore_hide, smoke_screen,
     escape_reflex, blood_rage, vengeful_hide, shed_skin, gulping_hide,
     sea_wasp.
   - Progress (2026-12-05): **mould_hide done** (`card_hd_29` frame 2,
     `icons_items` frame 279, its `like =` removed; the commit that adds
     this line): the creature arched over the dish in a leap, a 12 px band
     (a new pose), its head resting on the seabed at the left with crossed
     fangs, its tail fin at the right; bone plates shingled down its back,
     their rear corners standing proud over dark seams; the plate at the
     top of the arch torn away (torn stubs either side) and mould growing
     on the bare flesh, an acid_dark mat creeping onto the plates either
     side, five pin-mould sporangia (beaded heads with a warm glint) on
     stalks; two spores leave on dotted trails (tier III's two), one
     bursting on a spotted drum's face on the left (a tall dorsal sail),
     one homing on a convict tang on the right. Icon: a bone plate on a
     violet lump of hide, a pin-mould tuft sprouting from the bare patch
     beside it, a spore flying off. Its fish measure 0.31. Weakest: the
     mould is small at 1:1 against the long arch; the body's flanks below
     the plates are plain; the tang reads as a striped ball; the trails
     are single dots; the icon can read as a plant in a pot. Next:
     mindspore_hide (SPORE) on frame 3, icon 280; then smoke_screen,
     escape_reflex, blood_rage, vengeful_hide, shed_skin, gulping_hide,
     sea_wasp.
   - Progress (2026-12-05): **mindspore_hide done** (`card_hd_29` frame
     3, `icons_items` frame 280, its `like =` removed; the commit that
     adds this line): the creature doubled back on itself in a hairpin
     across the dish (a new pose), head left on the upper strand, the fold
     at the right, the lower strand running back to a tail fin; the hide
     on its back split open (raw coral lips, spores inside) and a burst of
     spore beads fanning up out of the split; dotted trails carry the
     spores to the three fish nearest it (a lizardfish and a bream on the
     left, a squirrelfish on the right), each with a glowing green eye,
     spore patches and a fungal stalk on its head; the squirrelfish turns
     and bites its own school, a parrotfish bleeding at the beak. Icon: a
     fish with a green eye, spore patches and two fungal stalks on its
     head, a spore trail below. Its fish measure 0.25. Weakest: the
     hairpin's strands are long plain bands; the burst of beads is busy
     and small at 1:1; the bite is three coral pixels and the turn on the
     school reads only up close; the lower-left bream and its trail are
     far from the action; the infected eyes are two pixels. Next:
     smoke_screen (INK) on frame 4, icon 281; then escape_reflex,
     blood_rage, vengeful_hide, shed_skin, gulping_hide, sea_wasp.
   - Progress (2026-12-05): **smoke_screen done** (`card_hd_29` frame 4,
     `icons_items` frame 281, its `like =` removed; the commit that adds
     this line): an ink cloud in the INK cloud language filling the water
     below the dish; the creature bursting up-left out of it (a new pose,
     its lower body lost in the ink), head over the ring's top-left with
     its jaws agape, ink spewing from a crack in its back over its
     shoulder and down into the cloud; every fish inked, magenta-eyed and
     smeared: a flagtail in the cloud fires blind, and a striped grunt and
     a mojarra on the right fire on each other, their magenta shots
     crossing. Icon: an ink cloud with two pale fish in it, magenta-eyed,
     firing at each other. Its fish measure 0.57 (the mojarra was 0.69 plain;
     striped, 0.57: close to the limit). Weakest: the cloud is one flat
     blob with few billows; the creature is small against it and its arc
     reads as diving in as much as bursting out; the ink on the fish is a
     few dark pixels; the crossfire is small at 1:1; the ink jet from the
     crack is blue on blue. Next: escape_reflex (INK) on frame 5, icon
     282; then blood_rage, vengeful_hide, shed_skin, gulping_hide,
     sea_wasp.
   - Progress (2026-12-05): **escape_reflex done** (`card_hd_29` frame 5,
     `icons_items` frame 282, its `like =` removed; the commit that adds
     this line): the creature in a straight lunge up-right across the dish
     (a new pose), a viperfish head over the ring's right side, its long
     jaws clamped on the tail of a fleeing unicornfish (its horn past the
     snout), blood at the bite; a fresh crack on its back, raw coral in
     the notch, and three bone shards it shed trailing behind along the
     path; it bursts from an ink cloud of four billows at the lower left,
     a ribbon of ink narrowing from the cloud to its tail, two enemy shots
     swallowed in the ink and one more coming in (tier III), ink speed
     streaks above and below it. Icon: the creature's open jaws dashing
     out of an ink cloud, a shard flying off its back, a shot sunk in the
     cloud. Its fish measures 0.51. Weakest: the body is a straight plank,
     plain below its rim; the cloud is four round billows, close to a
     cartoon cloud and to smoke_screen's; the swallowed shots are 2x2
     dots, so the ink taking shots reads only up close; the shards are
     small; the icon's body is a dark slab against the cloud. Next:
     blood_rage (BLOOD) on frame 6, icon 283; then vengeful_hide,
     shed_skin, gulping_hide, sea_wasp.
   - Progress (2026-12-05): **blood_rage done** (`card_hd_29` frame 6,
     `icons_items` frame 283, its `like =` removed; the commit that adds
     this line): the creature sagging in a U through the dish (a new
     pose), head left over the ring with its jaws agape and a red eye,
     the tail rising right past the ring with a fringe; its back cracked
     at the bottom of the U, the crack glowing red in a ramp, coral veins
     running out of it along the body and up the neck to the eye, hackles
     raised either side, blood drops rising into the dish; its spit
     bursts big (13 px) on an ocean sunfish's face on the left, blood
     thrown off it. Icon: a snarling head with a red eye, its crown
     cracked and bleeding. Its fish measures 0.52. Weakest: the U's body
     is long and plain; the rage reads through the crack, veins and eye
     but nothing marks the damage boost on the hit beyond its size; the
     drops and hackles are small at 1:1; nothing shows tier III's chain;
     the icon's drops can read as antennae. Two tries at a blood plume
     failed (four discs read as berries, one wisp as a red sock). Next:
     vengeful_hide (BLOOD) on frame 7, icon 284; then shed_skin,
     gulping_hide, sea_wasp.
   - Progress (2026-12-05): **vengeful_hide done** (`card_hd_29` frame 7,
     `icons_items` frame 284, its `like =` removed; the commit that adds
     this line): the creature in a horizontal dash across the dish (a new
     pose), head right over the ring, its jaws just snapped shut (teeth
     interlocked, blood on them), a red eye, a filled crescent tail and
     speed streaks behind; its back cracked in a zigzag glowing
     coral_light, two branches breaking the rim and one down the flank;
     the bite has torn a whiting into three pieces flung apart (the head
     high, the middle level, the tail tumbling low), each cut face raw
     flesh round a bone spine that pokes out, every piece bleeding (tier
     III). Icon: the whiting in three pieces tumbling apart on a
     diagonal, red cut faces, blood between. Its fish measures 0.28.
     Weakest: the body is again a long plain tube; the zigzag crack can
     read as a lightning line; the pieces are small (12 px) and the
     middle one a plain chunk; the "three times as hard" is told only by
     the three pieces; the icon is sparse. Next: shed_skin (SHELL) on
     frame 8, icon 285; then gulping_hide, sea_wasp.
   - Progress (2026-12-05): **shed_skin done** (`card_hd_29` frame 8,
     `icons_items` frame 285, its `like =` removed; the commit that adds
     this line): the creature sliding out left from its old skin (a new
     pose), mouth agape, fresh skin with violet glints; the husk a
     crumpled slate tube in the warm bone ramp with leaning fold crests,
     an empty eye socket at its open end, the collar of its mouth round
     the creature's tail and a ghost fin of bare rays at its own tail; the
     split along its back swells with three pearls (the loaded shells,
     each with its two orient pixels); the creature has fired one, a big
     pearl punched into an Atlantic moonfish's flank on the left down a
     raw channel from its face, nacre sparks thrown off it. Icon: two
     pearls in the split of a crumpled husk. Its fish measures 0.53.
     Weakest: the husk is a solid grey tube, close in value to the
     frame's bone, and reads as old skin mostly by context (a dotted
     scale fill read as metal mesh and an outline with creases as a
     cage); the pearls are small at 1:1; tier III's longer untouchable
     time is not shown; the icon reads as two balls in a grey basket.
     Next: gulping_hide (SHELL) on frame 9, icon 286; then sea_wasp.
   - Progress (2026-12-05): **gulping_hide done** (`card_hd_29` frame 9,
     `icons_items` frame 286, its `like =` removed; the commit that adds
     this line): the creature in a lying S (a new pose), its head low on
     the left with its jaws shut in a grin, its back cresting inside the
     dish's hole, where the crack has torn open into a toothed maw (a
     raised coral upper lip, ivory teeth round both lips, a void throat),
     cracks running from its corners; a banded archerfish at the upper
     right spits, and its shot and two from off the plate above are pulled
     into the maw on dashed trails; a pearl (the loaded shell) is lodged at
     the corner of the maw's lower lip. Icon: a pearl rising from a crack in
     an arched band of hide, two shots flying in. Its fish measures 0.50.
     Weakest: the maw is small at 1:1 and can still read as a red eye in
     the ring; tier III's doubled reach is told only by the far
     archerfish's shot being pulled in (wipe rings round the maw tangled
     with the dish's ring); the body is again a long plain band and the S
     is shallow; the cracks at the maw's corners can read as whiskers; the
     icon reads as a pearl on a cushion more than hide gulping shots (a
     mouth under the shots read as a face with antennae, a flat band as a
     drum). Next: sea_wasp (VENOM, HEART) on frame 10, icon 287; then a
     new `card_hd_30` for the rest of the Heart.
   - Progress (2026-12-05): **sea_wasp done; `card_hd_29` full**
     (`card_hd_29` frame 10, `icons_items` frame 287, its `like =`
     removed; the commit that adds this line): the heart as a box jelly
     (the sea wasp) in the dish's hole, a violet glass box in a mint rim,
     clear so the dish's water shows through, its gonads as curtains down
     the walls, the manubrium hanging to the velarium, an eye low on each
     side, pedalia at the corners trailing beaded tentacles through the
     ring; its venom pulses out in two rings of violet lights round the
     dish (the fresh beat near, the older one far); a goatfish on the left
     carries three welts, and a bannerfish on the right, at eight, takes
     the hit, bursting violet (tier III). Icon: the box jelly, its beaded
     tentacles hanging, pulse marks at its shoulders. Its fish measure
     0.27. Weakest: the bell's thick top over the manubrium reads as a T
     in a box; the fish are small and their welts single pixels at 1:1;
     the outer ring is faint and partly behind the wings; tier II's longer
     reach is not told apart; the banner's loop is small; the plate's left
     and right thirds are empty. Next: a new `card_hd_30` for the rest of
     the Heart (plague_heart onward): a file copy of sheet 29's master
     with its scenes cleared, its gems redrawn in cards.lua order, and
     `art/src/card_hd_30.lua` registered in `art/src/index.lua` with its
     first card.
   - Progress (2026-12-05): **`card_hd_30` begun; plague_heart done**
     (`card_hd_30` frame 1, `icons_items` frame 288, its `like =` removed;
     `art/src/card_hd_30.lua` added and registered after `card_hd_29` in
     `art/src/index.lua`; the commit that adds this line):
     `art/pxo/card_hd_30.pxo` a file copy of sheet 29's master with its
     atmosphere, emblem and light layers cleared on all ten frames, its
     gems redrawn in cards.lua order: plague_heart VENOM, bile_heart and
     meltdown ACID, thunderheart and lighthouse LIGHT, bloom_heart and
     puppet_heart SPORE, ink_heart and tidal_heart INK, blood_pulse BLOOD
     (checked: the ten frames are the same outside the gems). The plate:
     the heart itself in the dish, anatomical, coral flesh with three
     vessel stubs, sick with the plague (its coronary vein gone violet and
     branching over it, pustules bursting, venom dripping off the apex); on
     each side a sick fusilier covered in welts, venom wisps rising off it,
     passes the plague down a dotted thread carrying two drops (tier III's
     two stacks) to its nearest neighbour, two fresh welts where it lands.
     Icon: the plague-veined heart with its vessel stubs. Its fish measure
     0.24. Weakest: the fusiliers are small (20x8) and the sick ones differ
     from the fresh ones only by violet dots and wisps at 1:1; the threads
     are faint dotted lines; the heart's flesh is flat in the middle; the
     four fish repeat one drawing. Next: bile_heart (ACID) on frame 2, icon
     289; then meltdown, thunderheart, lighthouse, bloom_heart,
     puppet_heart, ink_heart, tidal_heart, blood_pulse. After sheet 30: job
     5's last three (killing_beat, pearl_heart, clam_heart) and job 4's 21
     need sheets 31-33, past `ui.HD_SHEETS = 30` (for the code).
   - Progress (2026-12-05): **bile_heart done** (`card_hd_30` frame 2,
     `icons_items` frame 289, its `like =` removed; the commit that adds
     this line): the heart in the dish as a glass heart, its lobes clear
     and its ventricles brimming with glowing bile; the bile wells over the
     aorta's cut end and pours off both sides in two arcs of drops to the
     seabed, where it fills the bowl as an acid pool about 140 px wide round
     the dish (tier I's pool; the dish sits in it). A sea bream on the left
     and a boxfish on the right wade with their bellies under the surface,
     pitted and fizzing, a few burn sparks over them (tier III). Icon: the
     glass heart half-full of bile, overflowing from a stub. Its fish
     measure 0.38. Weakest: the pool reads partly as a green floor at 1:1;
     the fish are small and half hidden by the surface; the heart can read
     as a flask more than an organ; tiers I and II (3 s, 4 s) are not told
     apart. Next: meltdown (ACID) on frame 3, icon 290; then thunderheart,
     lighthouse, bloom_heart, puppet_heart, ink_heart, tidal_heart,
     blood_pulse; then `card_hd_31` (killing_beat, pearl_heart,
     clam_heart).
   - Progress (2026-12-05): **meltdown done** (`card_hd_30` frame 3,
     `icons_items` frame 290, its `like =` removed; the commit that adds
     this line): the anatomical heart in the dish melting down, a hot mint
     core blazing through cracks that run out from it, its lower half
     dissolving into mint drips that pool in the dish's bottom; its beat
     sends a ring of mint light out round the dish to three corroded fish,
     each bursting once per corrode stack: a damselfish on the far left
     once, a cardinalfish twice, a grouper on the right three times in one
     blast (the card's per-stack damage). Icon: the two-lobed coral heart
     with a glowing core and an X of cracks, melting into mint drips. Its
     fish measure 0.32. Weakest: the core and its cracks read as a
     crosshair or a compass rose as much as heat; the ring is faint at 1:1
     and mostly behind the wings; the damselfish's single burst is small;
     tier III's refreshed stacks are not shown. Next: thunderheart (LIGHT)
     on frame 4, icon 291; then lighthouse, bloom_heart, puppet_heart,
     ink_heart, tidal_heart, blood_pulse; then `card_hd_31`.
   - Progress (2026-12-05): **thunderheart done** (`card_hd_30` frame 4,
     `icons_items` frame 291, its `like =` removed; the commit that adds
     this line): the anatomical heart in the dish in amber, lightning
     crawling down its groove from a crackle at the aorta's tip; bolts leap
     from it to the three nearest fish (tier I's three), a mackerel and a
     butterflyfish on the left and a snapper on the right, each struck with
     a flash on its face and stopped in crackling sparks. Icon: the amber
     heart with a lightning bolt across it. Its fish measure 0.30.
     Weakest: the butterflyfish is small and its eye band muddles its face
     at 1:1; the bolt to the mackerel is long and runs low along the
     seabed; tiers II and III (five fish, arcs on) are not told. Next:
     lighthouse (LIGHT) on frame 5, icon 292; then bloom_heart,
     puppet_heart, ink_heart, tidal_heart, blood_pulse; then `card_hd_31`.
   - Progress (2026-12-05): **lighthouse done** (`card_hd_30` frame 5,
     `icons_items` frame 292, its `like =` removed; the commit that adds
     this line): the heart in the dish as a lighthouse lens, amber, ribbed
     in bands, a lamp blazing at its middle; its beam a cone of rays out to
     the left across a parrotfish, struck with a flash on its back; on the
     right a trevally the beam has already swept, still stopped in sparks.
     Icon: the ribbed lens heart, its lamp lit, a cone of light leaving it.
     Its fish measure 0.46 (against thunderheart's snapper). Weakest: the
     sweep itself is not drawn (only the swept fish tells it); the cone is
     a heavy brown wedge on the left third; the icon's cone can read as a
     horn on the heart; tiers II and III are not told apart. Next:
     bloom_heart (SPORE) on frame 6, icon 293; then puppet_heart,
     ink_heart, tidal_heart, blood_pulse; then `card_hd_31`.
   - Progress (2026-12-05): **bloom_heart done** (`card_hd_30` frame 6,
     `icons_items` frame 293, its `like =` removed; the commit that adds
     this line): the anatomical heart in the dish overgrown with mould,
     threads and nodes over the coral, three pin-mould stalks rising from
     its vessels; a trail of spores arcs over the right wing into a school
     of four chromis and bursts in a bloom at its middle, the fish
     scattering. Icon: the heart with mould threads across it and two
     sporangia over its lobes. Its fish measure 0.51 (against a
     card_hd_29 plate). Weakest: the bloom is small next to the fish (an
     8-px spark); the spore trail is faint over the wing; the school is
     packed tight; tiers II and III (more spores, kills hatching) are not
     shown. Next: puppet_heart (HEART) on frame 7, icon 294; then
     ink_heart, tidal_heart, blood_pulse; then `card_hd_31`.
   - Progress (2026-12-05): **puppet_heart done** (`card_hd_30` frame 7,
     `icons_items` frame 294, its `like =` removed; the commit that adds
     this line): the anatomical heart in the dish working a puppeteer's
     control, a tilted wooden bar propped up by a fungal tendril; strings run
     from the bar to two fish, one each side, each with a fungal stalk on
     its head, turned on its school and biting a chromis. Icon: the heart
     hung on two strings from a tilted bar. Its fish measure 0.26 (against
     a card_hd_29 plate). Weakest: the heart itself is plain (only the bar
     and strings make it a puppeteer); the strings are long thin stairs
     over the wings; the plate shows tier III's two fish, so tiers I-II
     are not told apart; the icon shows the heart as the puppet rather
     than the puppeteer. Next: ink_heart (HEART) on frame 8, icon 295;
     then tidal_heart, blood_pulse; then `card_hd_31`.
   - Progress (2026-12-05): **ink_heart done** (`card_hd_30` frame 8,
     `icons_items` frame 295, its `like =` removed; the commit that adds
     this line): the anatomical heart in the dish in the ink ramp, ink
     jetting from its vessels into a cloud of billows bursting out behind
     the dish to both sides; a fish caught in the cloud each side, inked,
     its eye smeared and turned magenta. Icon: the blue heart rising out
     of a dark billowed cloud, two drops flying. Its fish measure 0.32
     (against a card_hd_22 plate). Weakest: the plate is all one blue,
     the heart close in value to the dish's water; the billows near the
     seabed still read a little as bubbles; the inked fish are small; the
     icon's cloud can read as a bowl the heart sits in; tiers II and III
     (wider, lingering cloud) are not told apart. Next: tidal_heart
     (HEART) on frame 9, icon 296; then blood_pulse; then `card_hd_31`.
   - Progress (2026-12-05): **tidal_heart done** (`card_hd_30` frame 9,
     `icons_items` frame 296, its `like =` removed; the commit that adds
     this line): the anatomical heart in the dish holding a tide, its
     upper half empty, its lower half water under a foam-crested line; on
     the right swell lines carry three dash chevrons, the last regrown in
     a sparkle; on the left a trail of ink billows swallows two enemy
     shots (tier III). Icon: the heart with a foam line across it, a dash
     chevron beside it. Its fish measure 0.48 (against a card_hd_29
     plate). Weakest: the swell lines are thin and the chevrons sit on
     them, so the dash reads only at a second look; the plate is again
     mostly one blue; the icon's chevron is small. Next: blood_pulse
     (BLOOD) on frame 10, icon 297; then `card_hd_31`.
   - Progress (2026-12-05): **blood_pulse done** (`card_hd_30` frame 10,
     `icons_items` frame 297, its `like =` removed; the commit that adds
     this line), and with it all of `card_hd_30`: the anatomical heart in
     the dish beating, beat marks over it; three pulse arcs rolling out
     each side, the nearest palest; a triggerfish caught between the arcs
     each side, gashed and dripping. Icon: the heart between a pair of
     arcs each side, two drops under it. Its fish measure 0.42 (against a
     card_hd_27 plate; with the ink plate's chromis it was 0.94). Weakest:
     the plate is sparse (the arcs are thin and partly behind the wings);
     the beat marks read as scratches; tiers (radius, stacks) are not
     told apart. Next: `card_hd_31` (killing_beat, pearl_heart,
     clam_heart), started with new_sheet.py.
   - Progress (2026-12-05): **killing_beat done** (`card_hd_31` frame 1,
     `icons_items` frame 298, its `like =` removed; the commit that adds
     this line), and `card_hd_31` started: its master a file copy of
     sheet 30's with the scenes cleared and gems redrawn (BLOOD, SHELL,
     SHELL), `art/src/card_hd_31.lua` begun with new_sheet.py, the sheet
     registered in `art/src/index.lua` (no code change: `ui.HD_SHEETS` is
     99). The plate: the anatomical heart in the dish, its beat drawn as
     a trace across the plate, flat on the left under a wounded boxfish,
     on the right one tall spike whose downstroke cuts a needlefish in
     two. Icon: the heart with the trace running into it and one spike
     beside it. Its fish measure 0.42 (against thunderheart). Weakest:
     the needlefish is thin and small for an epic card's kill; the trace
     crosses the right wing; tier III's chain is not shown. Next:
     pearl_heart (SHELL) on `card_hd_31` frame 2, icon 299; then
     clam_heart on frame 3, icon 300.
   - Progress (2026-12-05): **pearl_heart done** (`card_hd_31` frame 2,
     `icons_items` frame 299, its `like =` removed; the commit that adds
     this line): the anatomical heart in the dish as a pearl, cream with
     an ivory lustre and a violet, pink and mint sheen; three loaded
     scallop shells, two on the left, the third on the right bursting in
     a flash that pops two enemy shots (tier III). Icon: the cream heart
     with the sheen at its edge. No fish on this plate (the rule touches
     shots, not fish), so the fish measure has nothing to measure.
     Weakest: the plate is quiet for its two thirds without the burst;
     the icon is pale and low in contrast inside itself; the scallops
     are small. Next: clam_heart (SHELL) on `card_hd_31` frame 3, icon
     300; then job 33.
   - Progress (2026-12-05): **clam_heart done** (`card_hd_31` frame 3,
     `icons_items` frame 300, its `like =` removed; the commit that adds
     this line), and with it **job 5**: no card in cards.lua borrows a
     picture (`like =`) any more. The plate: a giant clam closed round the
     dish, its ribbed valves meeting in a toothed lip, the heart showing
     between them; enemy shots strike the shell on each side in sparks,
     each turned into a small loaded scallop flying off. Icon: the heart
     between the two valves. No fish on this plate (the rule touches
     shots), so the fish measure has nothing to measure. Weakest: the
     clam hides the dish and most of the heart; the plate can read as a
     mouth or a bun at a glance; the icon is lopsided (its widest heart
     row runs a pixel right) and can read as a macaron. Next: job 33.
   - Touch-up (2026-12-05, the owner's order after job 33): the eight
     pictures W2 rated weakest, one commit each.
     **bloom_heart** (`card_hd_30` frame 6; the commit that adds this
     line): the bloom redrawn as an 11-px lobed puff, amber core and ivory
     point, over a 17-px acid diamond with rays behind the fish and a
     spore bead flying out each side; the trail beaded (acid heads on
     acid_mid tails, two amber glints, strays beside it). Icon unchanged.
     **puppet_heart** (`card_hd_30` frame 7, `icons_items` frame 294; the
     commit that adds this line): the heart given a shine on each lobe and
     the tendril's mycelium spreading down over it, so it works the bar;
     the icon recomposed with the heart on top gripping the tilted bar,
     two strings hanging from its ends to a fish at each corner.
     **ink_heart** (`card_hd_30` frame 8, `icons_items` frame 295; the
     commit that adds this line): the heart lifted a step (glow body,
     glow_light rim, ivory shine) so it stands off the dish's water and
     the cloud; a magenta daze spark over each inked fish; the icon's
     cloud redrawn as a plume of three billows jetting down-left from the
     heart, two drops off to the right, so it no longer cups the heart
     like a bowl. Still weak: the inked fish are small.
     **tidal_heart** (`card_hd_30` frame 9, `icons_items` frame 296; the
     commit that adds this line): the three chevrons redrawn bold, 3-px
     strokes in a glow_deep outline, brightening to an ivory-tipped
     third; the icon's heart narrowed to 11 px so its chevron can be 7
     rows tall with 3-px strokes.
     **blood_pulse** (`card_hd_30` frame 10; the commit that adds this
     line): the beat marks (two parallel dashes a shoulder, read as
     scratches) redrawn as three throb strokes fanning out from each
     shoulder, ivory-tipped; a shine on each lobe; a blood cloud under
     each gashed triggerfish. Icon unchanged. Still thin: the pulse arcs.
     **killing_beat** (`card_hd_31` frame 1; the commit that adds this
     line): the needlefish redrawn 40 px long (its jaws running back
     behind the upstroke) and 8 rows deep, with a lit back, a lateral
     stripe, an eye, its fins and a forked tail. Icon unchanged.
     **pearl_heart** (`card_hd_31` frame 2, `icons_items` frame 299; the
     commit that adds this line): the flash's eight rays lengthened back
     to the shell, the upper popped shot a 5x5 star, the heart's sheen a
     four-colour band 11 rows long, a glint on each loaded scallop; the
     icon recoloured with an ivory lustre, the sheen, a haze band and a
     steel edge. Still quiet: the left two thirds of the plate.
     **clam_heart** (`card_hd_31` frame 3, `icons_items` frame 300; the
     commit that adds this line), and with it the touch-up: the lips made
     smooth (no teeth), the gape filled with the giant clam's violet
     mantle spotted blue, the heart redrawn 28x17 in front, breaking both
     lips; the icon made symmetric, its ribs fanned, the heart's lobes and
     apex breaking over the lips.
   - **For the code:** `ui.HD_SHEETS = 20` looks through 80 more plates;
     jobs 4 and 5 need 171 (45 + 126), so sheets 13-30. Raise it to 30
     (done: main.lua `ui.HD_SHEETS = 30`).
6. [ ] **Projectile clarity art**, if `research/projectile-clarity.md` calls
   for new enemy shot sprites (outlines, cores, shapes by threat).
   - Progress (2026-12-05): the research's one ART item (R4) **drawn**
     (the commit that adds this line): `enemy_pellet` repainted magenta
     by hand over its master (`art/pxo/enemy_pellet.pxo`; same 5x5 frame,
     pivot, hitbox and timing): a magenta_mid rim, magenta fill, a
     magenta_light hot spot, the ivory glint and a magenta_dark belly,
     each step at the old coral step's value, so the code's
     brightness-keeping tint shows tinted shots exactly as before, while
     the untinted fallback and the sprite itself no longer share the
     meat's coral. The outline (R3) and draw order are code. Left: R4's
     optional bolt trail in ember (`sniper_bolt`), only if a playtest asks
     for it.
7. [x] **Stand-ins the cards still draw in code:** the acid bubbles, the ink
   veil's ring, the shadow twin, Husk Pod's husk, Pounding Heart's beat cue,
   Roe Drop's sac (drawn as an ink mine).
   - Progress (2026-12-05): **the bubbles, Roe Drop's sac and the veil's
     ring drawn** (the commit that adds this line): one sheet
     `cardfx_bits` (`art/pxo/cardfx_bits.pxo`, layers `body` and `glow`),
     11x11 frames, pivot (5,5) at the centre, each with its `_glow`:
     `bubble` 4 frames looping (167 ms; a 7 px acid sphere, a glint, a
     drifting mote, a quarter of its rim flaring in a jumping order),
     `bubble_pop` 3 once (60, 80, 120 ms: torn open, a ring of droplets,
     specks), `roe` 4 looping (167 ms; four mint eggs in a lobed sac, one
     lit at a time in a crossing order), and the veil's ring pieces
     `veil_n`, `veil_nne`, `veil_ne` 3 looping each (167 ms; ink: a
     violet_dark crest through the pivot over a violet_deep band thinning
     inward, a wisp curling off it, violet lights on the crest). For the
     code: draw `bubble` at each Acid Bubbles orbiter in place of the
     circles (and `bubble_pop` where one pops); `roe` for a mine with
     m.roe in place of the ink mine; the veil's ring with
     Effects.ringPieces at cf.veil as the Anglerfish's glow uses
     aura_rim's pieces (laid translucent; the crest sits on the radius).
     Weak spots: the sac's four lobes read a little like a button; the
     veil was not seen laid round a ring, only piece by piece.
     **Not drawn, each needs a decision the queue does not settle:** the
     Shadow Twin and Husk Pod's husk are your creature's own sprite
     tinted (ink, or pale and still); drawn art would be a per-creature
     sheet (or a shader), so which is the owner's call. Pounding Heart's
     beat already draws as the pixel blood ring (Effects.rings); a cue of
     its own needs a look decided (a lub-dub double pulse, a heart mark).
   - Progress (2026-12-06, ART4): **the Shadow Twin, Husk Pod's husk and
     Pounding Heart's beat drawn** as marks with no creature in them, so
     one sheet serves every creature and the owner's per-creature question
     never comes up: the code keeps drawing your creature tinted as it does
     now and lays these over it. One sheet `cardfx_marks`
     (`art/pxo/cardfx_marks.pxo`, layers `body` and `glow`), 32x32 frames,
     pivot (16,16) at the centre, each with its `_glow`: `twin_wisps` 3
     looping (167 ms; ink curling round the double, heavier below where it
     drags, violet lights on the crest), `twin_burst` 3 once (60, 90, 140
     ms; an ink blot cracked with light, a broken splash ring, droplets),
     `husk_crack` 3 progress frames (a hairline, a split with acid light, wide
     open with spores lifting off) and `beat` 4 once (100, 150, 100, 250 ms;
     the heart mark lit in a tight ring, the ring swelling, the heart lit
     again in a second ring, a last faint ring). Preview over stand-in
     copies: research/art4-marks/preview.png.
     For the code (not wired here; each wants a look in play):
     Shadow Twin, fx_arsenal.lua where cf.twin is drawn: draw `twin_wisps`
     at cf.twin before the ink-tinted copy (body about 0.8, glow added about
     0.6, frame by time). At III, where the twin bursts, add
     `Effects.addSprite("cardfx_marks", "twin_burst", x, y, false, 0, { glow = 0.9 })`
     as fx_events.lua does for "bubble_pop". Husk Pod, the same function's
     husk loop: after each pale copy draw `husk_crack`, frame 1, 2 or 3 by
     how much of H.husk.delay has passed (1 - h.t / delay in thirds; for
     III's second wait use H.husk.again), with its glow added. Pounding
     Heart, fx_events.lua "beat": `Effects.addSprite("cardfx_marks",
     "beat", x, y, false, 0, { glow = 0.9 })` in place of (or beside) the
     Effects.addRing, keeping the sound; scale with opts.k if 64 px reads
     small next to the old 88 px ring. Weak spots: the wisps read as a ring
     round the double more than as smoke; the cracks are drawn to sit on a
     body 14 px wide, so on the Medusa's bell they may need opts.k.
   - **Wired the Shadow Twin's, Husk Pod's and Pounding Heart's marks by W42** (2026-12-06, branch `t3/wire-cardfx-marks`): `twin_wisps` under the ink-tinted copy (body 0.8, glow 0.6), `twin_burst` on the twin's ink event, `husk_crack` over each pale husk (frame by thirds of its own wait, glow 0.8; unscaled: it reads on every creature, the Medusa's bell included, and a 19-21 px frame keeps clean pixels), `beat` at k = 2 in place of the ring (at 1 the tight rings lie inside the body, which the creature marker redraws over every effect). The wisps read as a ring round the double, as noted. Renders: research/w42-renders (local). Tests: tests/test_cardfx_marks.lua.
11. [ ] **The bosses' area effects in the pixel style** (the owner picked it,
   2026-12-01; STYLE.md "Effects and area attacks"): main.lua still drew
   the marks (fx.drawBossMarks), the painted lanes (fx.drawBossLanes, the
   squid's ink look too), the jellyfish's curtain, stab shadows and marker
   (fx.drawJellyHazards), the eel's rings, coil ring, inner-jaw line and
   slam shadows (fx.drawEelHazards) and the channel's bite counter
   (fx.drawBossChannel) as plain shapes. Hand-draw sheets the code can
   stretch, tile or scale onto each, each with its `_glow` and its wiring
   contract in its header. The code wires them (not the art job).
   - Progress (2026-12-01): **all four sheets drawn** (the commit that adds
     this line): `boss_mark` (fuse 4 progress frames, burst 3), `boss_lane`
     (warn 4 progress frames, live 3, ink 3, curtain 3, curtain_end 3),
     `boss_ring` (track, lock and channel pieces for three normals, bite,
     bite_done, stalk) and `boss_shadow` (grow 5 progress frames). The
     eel's slam ring and coil ring need no new art: `boss_eel_fx` `ring`
     and `boss_eel_body` `coil` (STYLE.md "Boss area effects"). Next: the
     code wires them; the job is ticked when the owner has seen them in
     play.
8. [x] **Body overlays' stage 3:** the seven cards whose `mut_<id>` stage 3
   drew an old evolution (`main.lua` fx.BODY_STAGE_CAP): pierce, spread,
   venom_glands, razor_fins, feeding_frenzy, rupture_cysts, lantern_bulb.
   Redraw each stage 3 as the card's own tier III; then drop its cap.
   Progress (2026-12-03): pierce's stage 3 redrawn (Barbed Spines III, a
   hooked acid head on the lance, the acid running back over the barbs in
   turn, 3 frames); its cap can go. spread's stage 3 redrawn (Spore Sacs
   III, a spore sac swelling in the vents, bursting in a puff of spores and
   regrowing, 4 frames); its cap can go. venom_glands' stage 3 redrawn
   (Venom Glands III, the two glands swollen full, the upper one brimming,
   then spilling in two drops flying apart, 4 frames); its cap can go.
   razor_fins' stage 3 redrawn (Razor Fins III, the teeth hooked into
   bloodied fangs, a pulse of blood running up the fin to its root, 4
   frames); its cap can go. feeding_frenzy's stage 3 redrawn (Feeding
   Frenzy III, the mandibles biting and gulping a coral morsel, the chomp
   quickening frame by frame, 4 frames); its cap can go. rupture_cysts'
   stage 3 redrawn (Rupture Cysts III, a spore pod studded with three
   spores that ruptures and throws them out curving, 4 frames); its cap
   can go. lantern_bulb's stage 3 redrawn (Lantern Bulb III, the two
   bulbs flickering over a spore pod that ripens, bursts into spores and
   buds again, 4 frames); its cap can go. All seven redrawn; next: the
   code drops the seven caps (main.lua fx.BODY_STAGE_CAP), then this job
   is ticked.
16. [x] **Overlay glow layers** (the owner's pick, 2026-12-03): the code
   adds an overlay sheet's `<stage>_glow` over it at the music's glow
   level (main.lua `fx.drawRigMutations`, sprites.lua `drawMutation`;
   82b4c27), and `art/tool` takes them frame for frame (41bf33d). Give
   each overlay one, hand-drawn as a second layer `glow` in its `.pxo`:
   only the parts that give light (lenses, photophores, veins, acid,
   sparks, the light in a bulb), in the light's own ramp, one step over
   the lit pixels and hottest at the source. In order:
   1. the 18 graft overlays `graft_<creature>_<path>`, all three stages:
      the six lanterns, then the bells, then the tentacles;
   2. the card overlays `mut_<id>`, the nine in main.lua `fx.BODY_CARDS`
      first (pierce, spread, twin_cannons, evasive, venom_glands,
      razor_fins, feeding_frenzy, rupture_cysts, lantern_bulb).
   Each is checked pulsing on its creature in the render harness.
   - Progress (2026-12-03): **graft_spitfin_lantern** (the commit that
     adds this line): the core white-hot at rest, the whole bulb on the
     flare, the rays; Gulping's lit jaw and shot, the pouch lit magenta
     once shut (`darkEdges`: the pouch's dim light lies on the glass);
     Rift's rift and spill, the coil's lit side. Next: the other five
     lanterns.
   - Progress (2026-12-03): **graft_harpoon_eel_lantern** (the commit that
     adds this line), the same lights; its jaw gapes right, so the shot
     and the pouch's light sit on the right. Next: the Moray's lantern.
   - Progress (2026-12-03): **graft_moray_lantern** (the commit that adds
     this line), the same lights; it hangs under the body, so its glow is
     drawn under it too and shows on the bulb clear of the neck. Next: the
     Glass Medusa's lantern.
   - Progress (2026-12-03): **graft_glass_medusa_lantern** (the commit that
     adds this line), the same lights, with the amber leaking down into
     the Medusa's glass lit too (blazing on the flare) and the coiled
     collar's lit side for Rift. Next: the Deepshell's lantern.
   - Progress (2026-12-03): **graft_deepshell_lantern** (the commit that
     adds this line), the same lights; its pearl glints stay unlit (they
     shine, they don't glow). Next: the Anglerfish's lantern.
   - Progress (2026-12-03): **graft_anglerfish_lantern** (the commit that
     adds this line), the same lights, beside its own esca. All six
     lanterns are lit. Next: the six bells (graft_<creature>_bell).
   - Progress (2026-12-03): **graft_spitfin_bell** (the commit that adds
     this line): the bell's pulse as light; relaxed, the rim from the
     upper left, the glint and three canals dim from the apex; squeezed,
     the light runs down the canals to the margin, which blazes (under
     the Plated scutes only the glass lights; Snapping's canals blaze down
     to the flesh between the fangs). Next: the Harpoon Eel's bell.
   - Progress (2026-12-03): **graft_harpoon_eel_bell** (the commit that
     adds this line): the same pulse in violet, the murk lit from within
     (its smoke clouds glow dim, then the lower ones as the light runs
     down). Next: the Moray's barnacles.
   - Progress (2026-12-03): **graft_moray_bell** (the commit that adds
     this line): violet light in the opercula's glass passing from
     barnacle to barnacle; Plated's light leaks from under the bone lids;
     Snapping's throats light as they gape. Next: the Glass Medusa's bell.
   - Progress (2026-12-03): **graft_glass_medusa_bell** (the commit that
     adds this line): the outer bell's rim light where it shows round
     the Medusa's own, the crown and glints, then running down to the
     margin's beads (all of them as Snapping shuts). Next: the
     Deepshell's bell.
   - Progress (2026-12-03): **graft_deepshell_bell** (the commit that
     adds this line): little light, as nacre: the pearls' pink and blue
     orient lit as they trade sides, and pink flashing from margin bead
     to margin bead. A quiet read beside the glass bells. Next: the
     Anglerfish's bell.
   - Progress (2026-12-03): **graft_anglerfish_bell** (the commit that
     adds this line): its lure's amber; the crown and the lappets' tips
     dim, then the crown flaring white-hot into the glass and the tips
     blazing. All six bells are lit. Next: the six tentacles
     (graft_<creature>_tentacle).
   - Progress (2026-12-03): **graft_spitfin_tentacle** (the commit that
     adds this line): a light hopping along the coral beads, the magenta
     tip and its crackle; the Oar's veins and lit edge as it swings; the
     Lure's amber core dim, then pulsing white-hot with its spark. Next:
     the Harpoon Eel's tentacle.
   - Progress (2026-12-03): **graft_harpoon_eel_tentacle** (the commit
     that adds this line), the same lights, the ember barb flaring with
     the tip's crackle. Next: the Moray's tentacle.
   - Progress (2026-12-03): **graft_moray_tentacle** (the commit that adds
     this line): a coral bead, then the sting's core glowing as its teeth
     part; the Oar and the Lure as the others'. Next: the Glass Medusa's
     tentacle.
   - Progress (2026-12-03): **graft_glass_medusa_tentacle** (the commit
     that adds this line), the Spitfin's lights down its beaded strand.
     Next: the Deepshell's tentacle.
   - Progress (2026-12-03): **graft_deepshell_tentacle** (the commit that
     adds this line): the swallowed shot glowing magenta through the
     swelling as it turns, the bead, the tip's crackle; the Lure's pearl
     trading its blue orient. Next: the Anglerfish's tentacle.
   - Progress (2026-12-03): **graft_anglerfish_tentacle** (the commit that
     adds this line): the acid spore pods twinkling in turn and the spore
     it sheds, the tip's crackle; the Oar and the Lure as the others'.
     **Step 1 is done:** all 18 graft overlays glow, every stage. The
     build tools are in the session scratchpad (`glow_build/mkglow.py`
     builds a sheet's `<stage>_glow` rows from its `--from-pxo` draft
     and checks them against the plans; `chk.py` measures a plan's edge,
     isolated pixels and off-base pixels; `gprev.py` previews a plan on
     its creature). Next: step 2, the card overlays, starting with
     `mut_pierce` (main.lua `fx.BODY_CARDS` order).
   - Progress (2026-12-03): **mut_pierce** (the commit that adds this
     line): the lance's point white-hot under its ivory tip (stages 1-2);
     the acid head lit, the fresh acid blazing as it runs back over each
     barb pair (stage 3). A one-frame stage's glow has no durations, as
     its stage. Next: mut_spread.
   - Progress (2026-12-03): **mut_spread** (the commit that adds this
     line): the vent mouths white-hot (stages 1-2); at stage 3 the spore
     sac's core lit, then the whole sac blazing, the flung spores, the
     new bud's core. Next: mut_twin_cannons.
   - Progress (2026-12-03): **mut_twin_cannons** (the commit that adds
     this line): the acid in the siphon and the maw's ring; at stage 3 the
     big maw's throat as it gapes, a white flash as it spits, then the
     small maw's. A quiet pulse: the maws' light is mint_light already.
     Next: mut_evasive.
   - Progress (2026-12-03): **mut_evasive** (the commit that adds this
     line): luminous ink, each sac's core lit (`darkEdges`: violet_deep
     on the glass round it); at stage 3 the light trading from the top
     sac to the lower one, the leaking curl lit. Next: mut_venom_glands.
   - Progress (2026-12-03): **mut_venom_glands** (the commit that adds
     this line): the venom, never the duct; each gland's core hot and the
     drips lit; at stage 3 the upper gland blazing at its pore as it
     brims and spills, the two drops, then dim as it refills. Next:
     mut_razor_fins.
   - Progress (2026-12-03): **mut_razor_fins** (the commit that adds this
     line): little light, the teeth unlit; the fin's lit edge at its root
     (mostly under the body, so tiers I-II barely pulse); at stage 3 the
     pulse of blood lit up the seam, then the root and the middle fang
     flashing. Next: mut_feeding_frenzy.
   - Progress (2026-12-03): **mut_feeding_frenzy** (the commit that adds
     this line): bone and blood give no light, so stages 1-2 have no glow;
     stage 3's torn morsel keeps a dying light (as the meat chunks' own),
     lit as it is held, a last spark as it is bitten. Next:
     mut_rupture_cysts.
   - Progress (2026-12-03): **mut_rupture_cysts** (the commit that adds
     this line): the flesh cyst unlit (stage 1 has no glow); the mint cyst
     glowing from its core as it swells; at stage 3 the pod and its spores
     blazing, then the thrown spores and trails dimming as they curve off,
     and the new bud. Next: mut_lantern_bulb.
   - Progress (2026-12-03): **mut_lantern_bulb** (the commit that adds
     this line): the bulb's core white-hot, the small bulb's light; at
     stage 3 the flare lighting both bulbs whole and their glass violet
     with the ripe pod, the burst's spores, the new bud. The nine
     `fx.BODY_CARDS` overlays all glow.
   - Done (2026-12-03): **step 2 is done, and the job with it** (the
     commit that ticks this): the 18 grafts (1684907 to fd06bee) and the
     nine card overlays (b36c58c, 0e6f834, e92348d, 6cd8d38, b365867,
     c0f55b1, 50805d5, 01a11b8, 7d184f8) carry their glow. The other
     `mut_*` sheets get none: main.lua draws only `fx.BODY_CARDS` on the
     creature. Where nothing gives light the stage has no `_glow`
     (feeding_frenzy stages 1-2, rupture_cysts stage 1).

## Done

(Ticked jobs move here, with their commits.)

17. [x] **Rank-6 glow patterns** (the owner's picks, 2026-12-03; the last
   piece of "the body shows the build", research/systems-review.md 4.10,
   PLAN.md Phase 5). When the creature's leading family reaches rank 6,
   its body glow changes to that family's own pattern. The code (main.lua
   `fx.glowPattern`, 7571092) looks for rows `<anim>_<family>` on the
   creature's own sheet (`idle_venom`, `bank_left_ink`, ...), draws them on
   the swimming body in place of `<anim>_glow`, mapped as the glow is
   (`fx.fillRigMesh`), and tints them toward the family's colour with the
   glow's own shader (`fx.familyGlow`); a missing row draws the plain glow.
   - **Rows:** for each of the seven families (venom, acid, light, spore,
     ink, blood, shell), `idle` (3), `bank_left` (2) and `dash_left` (2),
     frame for frame with the body (same counts, same durations): 49
     frames a creature. `flame` gets none.
   - **Characters,** each a different living light on the same body:
     venom, warning spots and rings (a blue-ringed octopus's); acid,
     running drips and trails down the body; light, photophore chains,
     beads in rows pulsing along; spore, fine speckles in clusters; ink,
     soft cloud bands drifting across (a cuttlefish's passing clouds);
     blood, a branching vein network pulsing from the heart; shell, nacre
     bands, layered arcs like a shell's growth lines.
   - **Drawing:** in the creature's own glow palette (the shader recolours
     it: only its value carries, so the pattern lives in its light steps),
     inside the silhouette as `_glow` is, at least as rich as the plain
     glow, animated where it helps (a pulse, drift or twinkle). Hand-drawn
     in Pixelorama, one layer per family in the creature's `.pxo`, over its
     `idle`, `bank_left` and `dash_left` frames; each family drawn for each
     creature, never stamped from another.
   - **Order,** all seven for one creature before the next: Spitfin
     (`interceptor`), Glass Medusa (`hornet`), Moray, Harpoon Eel
     (`lancer`), Deepshell (`bulwark`), Anglerfish. Each family checked on
     its creature in the render harness at rank 6, swimming and turning.
   - Progress (2026-12-03): **Spitfin, all seven** (the commit that adds
     this line): the patterns as STYLE.md "Rank-6 glow patterns" describes,
     the maw and six eyes kept. In the harness each reads apart swimming
     and turning; ink is the heaviest (broad bands), venom the lowest
     contrast (violet on the violet flanks, the rings still clear). For the
     code: `fx.glowPattern` reads the run's art (`interceptor_adult`,
     `_leviathan` from wave 5), which has no pattern rows, so a rank-6 run
     in the Twilight or the Abyss draws the plain glow; and no halo is
     baked for pattern rows. Next: the Glass Medusa (`hornet`).
   - Progress (2026-12-03): **Glass Medusa, all seven, a first pass** (the
     commit that adds this line): on the bell, round the gut and the four
     rim eyes kept: venom two rings and spots; acid drips down the bell's
     sides and its apex into the gut, drops falling down the tentacles;
     light beads across the apex and down the flanks, walking down the
     tentacles; spore checker clumps; ink bands drifting down the bell and
     lighting strand segments; blood four radial canals from the gut (the
     heart) to the rim and the manubrium strand; shell two nested arcs
     round the gut as a pearl, an umbo under it, banded strands. Weak reads
     to redo: the bell is small, so acid, light, spore and venom light
     fewer pixels (19-29) than the plain glow (43) and read faint in the
     harness; acid's side drips follow the bell outline and sit close to
     shell's arcs. Next: enrich those four on the Medusa, then the Moray.
   - **The owner's picks (2026-12-03, second set):** (1) patterns for every
     form: the hatchling, `_adult` and `_leviathan` sheets of all six
     creatures (`fx.glowPattern` reads the run's current art, so a form's
     own rows show on that form; no code change). Each form's pattern is
     drawn for that form's body, never moved over from the hatchling's.
     (2) Swim frames only from now on: `idle_<family>`, frame for frame with
     the sheet's own `idle` (3 frames, 21 a sheet); no `bank_left_*` or
     `dash_left_*` rows for new work (the rig never draws them); the
     Spitfin's and the Medusa's existing ones stay. (3) The method counts as
     hand-drawn: a hand-placed grid through the MCP's
     `draw_pixels_in_frames`, a different colour mapping per frame for the
     pulse or twinkle; copying or recolouring pixels by script does not.
     Order: the Medusa's weak reads, the other four hatchlings (Moray,
     Harpoon Eel, Deepshell, Anglerfish), then all six `_adult` sheets,
     then all six `_leviathan` sheets.
   - Progress (2026-12-03): **the Medusa's four weak reads redone** (`idle`
     only; the commit that adds this line), each now 44-47 lit pixels a
     frame against the plain glow's 43: venom two square rings over two
     diamond rings on the flanks, flashing in turn, spots down the
     tentacles; acid straight drips (down the apex into the gut, down both
     flanks, out of the gut over the rim), each a dim root, a trail and a
     white-hot drop a row a frame, drops running down the tentacles, so
     nothing follows the bell outline where shell's arcs are; light bead
     rows across the bell and beads every other row down every tentacle, the
     pulse walking apex, rim, tentacles; spore checker clumps (apex, upper
     and lower flanks, under the gut, tentacle crossings) twinkling in
     thirds, never below mint_mid. Next: the Moray (`idle` only).
   - Progress (2026-12-03): **Moray hatchling, all seven** (`idle` only;
     the commit that adds this line), the gullet and four eyes kept, 36-65
     lit pixels a frame against the plain glow's 31: venom a ring pair,
     diamond pair, then ring, diamond, ring down the tail, flashing in turn;
     acid drips down both jaws, from the gullet and down both flanks and the
     tail, a drop running a row a frame to the tail tip; light bead rows
     (between the eyes, across the body, pairs down the tail), the pulse
     walking down; spore checker clumps (cheeks, flanks, tail) twinkling in
     thirds; ink chevron bands drifting two rows a frame (a 6-row loop);
     blood a vein tree from the heart at the core up to the gullet, out to
     the gills and flanks, down the tail to a fork; shell four stacked
     growth arcs (mint_mid and mint_dark in turn) over an umbo at the tail
     root, a glint sliding left to right. Next: the Harpoon Eel (`lancer`).
   - Progress (2026-12-03): **Harpoon Eel hatchling, all seven** (`idle`
     only; the commit that adds this line), the harpoon's lights and the
     three eyes kept, 31-57 lit pixels a frame against the plain glow's 25,
     the same motifs as the Moray's laid on its own body: venom diamonds on
     the gill flares, a ring on the neck, a diamond pair on the body, a ring
     on the tail; acid drips from under the eyes down the neck and both
     body flanks, a drop running to the tail tip; light bead rows from the
     harpoon's base down to the tail; spore clumps under the harpoon, on the
     gills, neck, body and tail; ink chevron bands; blood a heart on the
     neck with veins up the harpoon, out to the gills and fins and down to a
     tail fork; shell growth arcs over an umbo at the tail root. In the
     harness acid and spore read the softest of the seven (their tints sit
     near the body's own mint). Next: the Deepshell (`bulwark`).
   - Progress (2026-12-03): **Deepshell hatchling, all seven** (`idle` only;
     the commit that adds this line), the four violet eyes kept, 40-63 lit
     pixels a frame against the plain glow's 34, laid on the tergites: venom
     a ring on the head shield and one mid-back, diamond pairs on the flanks
     and pleon, a diamond on the tail fan, spots on the leg roots and fan
     tips; acid drips from under the mouthparts, down both flanks, the
     midline and the pleon, a drop falling off the tail; light bead rows
     (the antenna tips, then five rows across the plates) with the pulse
     walking down; spore seven checker clumps (head, flanks, belly, pleon,
     tail fan); ink chevron bands drifting two rows a frame; blood a heart
     at the core, diagonal arteries out to the front and rear legs, the
     trunk up to the mouthparts and down to a tail fork; shell four nested
     growth arcs (mint_mid and mint_dark in turn) over an umbo at the tail
     root. In the harness spore and acid again read the softest. Next: the
     Anglerfish (`anglerfish`).
   - Progress (2026-12-03): **Anglerfish hatchling, all seven** (`idle`
     only; the commit that adds this line), the amber esca (its flicker as
     the plain glow has it) and the eyes with their glints kept, the gape
     left dark, 34-50 lit pixels a frame against the plain glow's 17: venom
     a ring on the belly and one at the tail root, diamond pairs on the
     flanks, spots on the head, jaws, pectorals and tail fan; acid drool
     from between the lower fangs, tears from under the eyes, drips down
     both jaw rims and the belly, a drop falling off the tail; light bead
     rows (the head ridge, the jaw rims, between the eyes, across the
     pectorals, the belly, pairs down the tail) with the pulse walking
     down; spore checker clumps (the head corners, zigzags down the jaw
     rims, the core, flanks, belly, tail); ink chevron bands drifting two
     rows a frame below the gape; blood a heart at the core, the trunk to
     the lower jaw and down to a tail fork, arteries out to the pectorals
     and up both jaw rims to the snout; shell the head ridge as the outer
     growth arc, three more nested over an umbo at the tail root. In the
     harness acid reads the softest. Next: the six `_adult` sheets.
   - Progress (2026-12-03): **Spitfin adult (`interceptor_adult`), all
     seven** (`idle` only; the commit that adds this line), drawn for the
     adult body (its shoulder spikes, the bone paddle tips, the waving
     finfold followed frame by frame), the maw and the six eyes (the
     magenta front pair) kept, 45-69 lit pixels a frame against the plain
     glow's 38. The master's body layer is renamed `interceptor_adult`
     (from `interceptor`) so the import names its blocks after the sheet.
     In the harness at wave 5 (the adult shows) acid reads the softest.
     Next: `hornet_adult`.
   - Progress (2026-12-03): **Glass Medusa adult (`hornet_adult`), all
     seven** (`idle` only; the commit that adds this line), the gut and the
     four rim eyes kept, the strands followed frame by frame, 35-49 lit
     pixels a frame against the plain glow's 43: venom a square ring at the
     apex, diamond rings on the shoulders, a diamond on the manubrium,
     spots on the flanks, the rim and the strand tips; acid drips down the
     apex into the gut, down both flanks and out of the gut over the rim,
     drops running down the strands; light bead rows across the bell, beads
     on every other strand row; spore checker patches on both flanks and
     the apex, clumps on the strand crossings and tips; ink bands across the
     bell lighting strand segments below; blood four radial canals from the
     gut (two up to the shoulder spikes, two down to the outer eyes), the
     manubrium to a fork; shell a nacre ring round the gut as a pearl, an
     outer growth arc, an umbo on the rim, banded strands. Weak reads in the
     harness at wave 5: light and spore are faint on the dark glass. Next:
     `moray_adult`.
   - Progress (2026-12-03): **Moray adult (`moray_adult`), all seven**
     (`idle` only; the commit that adds this line), drawn for the adult body
     (the long fangs and the four shoulder spikes), the gullet and the four
     eyes (the magenta front pair) kept, 44-77 lit pixels a frame against
     the plain glow's 31: venom spots on the fang tips, jaw corners and
     spikes, a diamond on the back, a ring pair, then diamond, spot, ring
     and tip spot down the tail, flashing in two sets; acid pushed to bold
     shapes: streaks running down both fangs (a lit column, the drop a row a
     frame), three plus-shaped drops with trails (from under each eye and
     from the gullet) running down the trunk out of step, a streak down the
     tail to a drop off the tip; light bead rows (fang tips, jaw and spikes,
     the lower spikes, then rows of 4, 5, 4, 3 and pairs down the tail), the
     pulse walking down; spore bright checker clumps (both cheeks, a puff on
     the back, both flanks, two on the tail), never below mint_mid; ink
     arched bands (a hump, a core with the bright centre, the leading
     sides) drifting two rows a frame, crossing the spikes and fangs; blood
     a heart at the core, the trunk up to the gullet and down the tail to a
     fork, four arteries out towards the eyes and the lower flanks; shell an
     outer arc ending in the upper spikes, side arcs to the lower spikes,
     four nested arcs over an umbo at the tail root, two below it, a glint
     sliding left to right. In the harness at wave 5 each reads apart; light
     is the softest (its resting beads at mint_mid). Next: `lancer_adult`.
   - Progress (2026-12-03): **Harpoon Eel adult (`lancer_adult`), all
     seven** (`idle` only; the commit that adds this line), drawn for the
     adult body (the wide gill flares with their four spikes, the finfold
     swinging with the tail), the harpoon's five lights and the three eyes
     kept, 36-58 lit pixels a frame against the plain glow's 25. The master's
     body layer stays `lancer` (mkpat reads the base name): venom spots on
     the four spikes and the gill bones, a ring on the neck, a ring on the
     body and a diamond below it, a tail-tip spot, flashing in two sets; acid
     plus-shaped drops running from under both front eyes down the neck out
     of step, drips down both flare edges from the upper spikes, two streaks
     down the body and tail (a lit column, the drop a row a frame) to a drop
     off the tip; light bead rows (the harpoon base, the upper spikes, the
     lower spikes and gill bones, then 3, 2, 4, 3, 2, 2, 2 and the tip)
     with the pulse walking down; spore bright checker clumps (both flares,
     an X on the neck, a puff on the body, an X on the tail), never below
     mint_mid; ink arched bands drifting two rows a frame (skipping the
     harpoon shaft); blood a heart on the neck, the trunk up through the
     third eye to the harpoon base and down the tail to a fork, arteries out
     to all four spikes; shell an arc over the head to the upper spikes,
     side arcs to the lower spikes, a neck arc, two body arcs over an
     umbo at the tail root and one below it, a glint sliding left to right.
     In the harness at wave 5 each reads apart; acid's streaks are bright
     but sit nearest the body's own mint. Next: `bulwark_adult`.
   - Progress (2026-12-03): **Deepshell adult (`bulwark_adult`), all
     seven** (`idle` only; the commit that adds this line), drawn for the
     adult body (the four bone spines on the head plate and the pleon), the
     four eyes (the magenta front pair) kept, 41-67 lit pixels a frame
     against the plain glow's 34. The master's body layer stays `bulwark`:
     venom a ring pair on the head plate, a diamond ring mid-back, a ring
     pair on the pleon, a part diamond on the tail fan, spots on all four
     spines and the fan tips, flashing in two sets; acid streaks down both
     flanks out of step (the drop a row a frame) and two plus-shaped drops
     with trails down the midline from the mouthparts, a drop falling off
     the tail fan; light bead rows (the antennae, the head spines, then 6,
     5, the pleon spines and the fan) with the pulse walking down, never
     below mint_mid; spore bright checker clumps (both head spines, the
     back, both lower flanks into the pleon spines, a run down the pleon to
     the fan, the fan prongs), never below mint_mid; ink arched bands (the
     hump at the midline, the sides bowed lower) drifting two rows a frame;
     blood a heart at the core, the trunk up to the mouthparts and down to a
     tail fork, arteries out to all four spines; shell an outer arc ending
     in the head spines, three nested arcs over an umbo at the tail root,
     banded fan prongs, a glint
     sliding left to right. In the harness at wave 5 each reads apart;
     spore's outer clumps are the softest (against the plates' own checkered
     edge). Next: `anglerfish_adult`.
   - Progress (2026-12-03): **Anglerfish adult (`anglerfish_adult`), all
     seven** (`idle` only; the commit that adds this line), drawn for the
     adult body (the jaw-corner and tail spines, the tail fin followed frame
     by frame), the esca bulb and stalk (their flicker as the plain glow has
     it) and the eyes with their glints kept, the gape left dark, 40-68 lit
     pixels a frame against the plain glow's 19. The master's body layer
     stays `anglerfish`: venom a ring on each flank, a diamond ring on the
     belly and one on the tail stem, spots on the head ridge, the jaw rims,
     the jaw spines and the fin tips, flashing in two sets; acid streaks
     down both jaw rims from the spines (the drop a row a frame, skipping
     the lower jaw's gap), a plus-shaped tear running from under each eye
     out of step, a streak from the lower jaw down the belly and the tail
     to a drop off the fin; light bead rows (the head ridge, the jaw
     spines, the rims and lower jaw, 9 across the body, 5 and the tail
     spines, pairs down the tail, the fin tips) with the pulse walking
     down, never below mint_mid; spore bright checker clumps (the head
     ridge, both jaw spines, both flanks, the belly, the tail stem, the fin
     lobes), never below mint_mid; ink arched bands drifting two rows a
     frame, lighting only the rims as they pass the gape; blood a heart at
     the core, the trunk to the lower jaw and down to a tail fork, arteries
     arching over the eyes up both rims to the jaw spines and out to the
     tail spines; shell an outer arc from tail spine to tail spine over the
     lower jaw, two nested arcs over an umbo at the tail root, a U and
     banded fin lobes below it, a glint sliding left to right. In the
     harness at wave 5 each reads apart; light and spore are the softest
     away from the belly. Next: the six `_leviathan` sheets (interceptor
     first).
   - Progress (2026-12-03): **Spitfin leviathan (`interceptor_leviathan`),
     all seven** (`idle` only; the commit that adds this line), drawn for
     the leviathan body (the crown of spines, the bone helmet, the heavier
     shoulder spikes, the tail followed frame by frame), the blazing maw and
     the six magenta eyes kept, 54-79 lit pixels a frame against the plain
     glow's 46. The master's body layer stays `interceptor`: venom a ring
     pair on the shoulders, diamond rings on the head and the core, a
     diamond and a ring down the tail, spots on the crown and all four spike
     tips, flashing in two sets; acid plus-shaped tears from under the
     lower eyes out of step, streaks down both shoulder edges from the
     spike tips, a drool from the maw, a streak down the tail to a drop off
     the tip; light bead rows (the crown, the head spikes, between the
     eyes, 9 across the shoulders, 6, 5, then pairs down the tail) with the
     pulse walking down, never below mint_mid; spore bright checker clumps
     (the crown sides, the forehead, both shoulders, the core, two on the
     tail), never below mint_mid; ink arched bands drifting two rows a
     frame, skirting the maw and the eyes; blood a heart at the core, the
     trunk up to the maw and down the tail to a fork, arteries out to the
     lower spike tips with branches down the flanks; shell an arc across
     the shoulders ending in the spike tips, two nested arcs over an umbo at
     the tail root, bands down the tail, a glint sliding left to right. In
     the harness at wave 9 (the Abyss) each reads apart; acid's streaks sit
     nearest the body's own mint. Next: `hornet_leviathan`.
   - Progress (2026-12-03): **Glass Medusa leviathan (`hornet_leviathan`),
     all seven** (`idle` only; the commit that adds this line), drawn for
     the leviathan body (the crown of three points, the wide dark bell, the
     steel rim, the strands followed frame by frame), the blazing gut and
     the four rim eyes kept, 44-70 lit pixels a frame against the plain
     glow's 45. The master's body layer stays `hornet`: venom a diamond ring
     on the crown, square rings on both shoulders, diamond rings on the
     lower flanks, spots on the crown points, the rim tips and the strands,
     flashing in two sets; acid a streak down the apex into the gut,
     plus-shaped drops running down both flanks out of step (clear of the
     mint outline), a drool from the gut over the rim, drops running down
     the strands and off the tip; light bead rows (the crown, 5 across the
     dome, the flanks beside the gut, 5 under the rim) and beads every other
     row down the strands, the pulse walking crown, bell, strands; spore a
     checker cascade from the crown into the gut, checker strips down both
     flanks, a clump under the gut, clumps on the strand crossings, never
     below mint_mid; ink arched bands drifting two rows a frame across the
     bell and the strands; blood a trident from the gut to the three crown
     points, canals out to the shoulders and all four rim eyes, the
     manubrium down the centre strand to a fork, veins down the outer
     strands; shell a nacre ring round the gut as a pearl, an outer growth
     arc under the crown, an umbo on the rim, banded strands, a glint
     sliding left to right. In the harness at wave 9 each reads apart; acid
     is the softest. Next: `moray_leviathan`.
   - Progress (2026-12-03): **Moray leviathan (`moray_leviathan`), all
     seven** (`idle` only; the commit that adds this line), drawn for the
     leviathan body (the four upper fangs, the side spikes in pairs, the
     long trunk, the tail fin followed frame by frame), the gullet and the
     four eyes kept, 51-89 lit pixels a frame against the plain glow's 34.
     The master's body layer stays `moray`: venom spots on the fang tips,
     the jaw corners and all six side spikes, a ring pair on the back, a
     diamond below it, then a diamond, a ring and a tip spot down the tail,
     flashing in two sets; acid streaks down all four fangs (the drops a
     row a frame), plus-shaped drops running from under both eyes down the
     trunk out of step, a drool from the gullet, a streak from the core
     down the tail to the tip; light bead rows (the fang tips, the jaw
     corners, the spikes, then 4, 5, 4, 3, 2 across the trunk, pairs down
     the tail, 4 across the fin) with the pulse walking down, never below
     mint_mid; spore bright checker clumps (both cheeks, a puff on the
     back, both flanks, the tail and the fin), never below mint_mid; ink
     arched bands drifting two rows a frame across the fangs, the jaws and
     the trunk; blood a heart at the core, the trunk up to the gullet,
     vessels up both jaws to all four fangs, arteries out to the eyes and
     four side spikes, down the tail to a fork in the fin; shell a head arc
     between the upper spikes, an arc to the lower spikes, three nested
     arcs over an umbo at the tail root, bands down the tail, a glint
     sliding left to right. In the harness at wave 9 each reads apart; acid
     is the softest. Next: `lancer_leviathan`.
   - Progress (2026-12-03): **Harpoon Eel leviathan (`lancer_leviathan`),
     all seven** (`idle` only; the commit that adds this line), drawn for
     the leviathan body (the long harpoon, the six head spikes, the wide
     gill flares, the banded neck, the tail followed frame by frame), the
     harpoon's nine lights and the three eyes kept, 44-71 lit pixels a frame
     against the plain glow's 30-32. The master's body layer stays
     `lancer`: venom spots on the spike and flare tips, diamond rings on
     both flares, a ring on the neck, a ring and a diamond down the body, a
     tail-tip spot, flashing in two sets; acid streaks down both flare edges
     from the upper spikes, tears under the front eyes, a plus-shaped drop
     running from the third eye down the neck, two streaks down the body
     (the drops a row a frame) to a drop off the tip; light bead rows (the
     harpoon base, the upper spikes, the lower spikes, 6 across the flares,
     3 and 3 on the neck, then 4, 3, 2, 2, 2 and the tip) with the pulse
     walking down, never below mint_mid; spore bright checker clumps (the
     spike edges, both flares, an X on the neck, a puff on the body, an X on
     the tail), never below mint_mid; ink arched bands drifting two rows a
     frame (skipping the harpoon's lights, lighting the flares as they
     pass); blood a heart on the neck, the trunk up through the third eye to
     the harpoon base and down the tail to a fork, arteries along the head
     and the flares to all the spikes; shell an arc over the head to the
     upper spikes, the flares as a growth band, a neck arc, two body arcs
     over an umbo at the tail root and one below it, a glint sliding left
     to right. In the harness at wave 9 each reads apart; acid is the
     softest. Next: `bulwark_leviathan`.
   - Progress (2026-12-03): **Deepshell leviathan (`bulwark_leviathan`),
     all seven** (`idle` only; the commit that adds this line), drawn for
     the leviathan body (the crown of spikes, the ivory fangs, the steel
     head shield and tail plate, the ivory spines and fan prongs), the four
     magenta eyes kept, 51-80 lit pixels a frame against the plain glow's
     34. The master's body layer stays `bulwark`: venom spots on the crown,
     all four spines, the side spikes and the fan tips, a ring pair on the
     shoulders, a diamond ring mid-back, a ring pair on the tail plate, a
     part diamond on the fan, flashing in two sets; acid pushed to the
     brightest steps (ivory heads, mint_light arms and trails): streaks
     from the outer crown spikes down the head corners, plus-shaped drops
     with trails running down both flanks and the midline (from the maw,
     out of step with the flanks so no row lights all three), two rows a
     frame, the flank drops rolling onto the fan prongs and dripping off;
     light bead rows (the crown, the fangs, 7 across the shoulders, 5, 6,
     the tail plate with its spines, 3, the fan) with the pulse walking
     down, never below mint_mid; spore bright checker clumps (the crown,
     the head corners, both shoulders, the back, both lower flanks, the tail
     plate and spines, the fan and prongs), never below mint_mid; ink
     arched bands drifting two rows a frame over the crown, the head shield
     (skirting the eyes) and the plates; blood a heart at the core, the
     trunk up to the mouthparts and down to a fork in the fan, arteries up
     to both head spines, forked out to four legs, down to both tail
     spines; shell the crown as the outer growth line, an arc on the fangs
     ending in the side spikes, four nested arcs (the third ending in the
     tail spines) over an umbo at the tail root, a U closing it below, banded
     prongs, a glint sliding left to right. In the harness at wave 9 each
     reads apart; acid is the boldest it has been (bright crosses on the
     dark plates), though its tint still sits nearest the mint body. Next:
     `anglerfish_leviathan`.
   - Progress (2026-12-03): **Anglerfish leviathan
     (`anglerfish_leviathan`), all seven** (`idle` only; the commit that
     adds this line), drawn for the leviathan body (the crown of spines, the
     steel-armoured jaws, the jaw-corner spikes and the second spikes behind
     them, the ivory tail spines, the tail and fin followed frame by frame),
     the four-pixel esca and its stalk (their flicker as the plain glow has
     it) and the eyes with their glints kept, the gape left dark, 46-86 lit
     pixels a frame against the plain glow's 20. The master's body layer
     stays `anglerfish`. Nothing touches the eyes but the shell's dim
     lower-jaw arc, so they still read as eyes in every family: venom spots
     on the crown spines, the jaw spikes, the lower jaw, the pectorals and
     the fin tips, a ring on each flank, a chain of two diamond rings down
     the belly, a diamond on the tail stem, flashing in two sets; acid at
     the brightest steps (ivory heads): streaks from the outer crown spines
     down the steel jaw plates and the pectoral edges, drips off the inner
     crown spines, plus-shaped tears from under both eyes out of step,
     plus-shaped drops from the lower jaw down the belly and the tail off
     the fin, two rows a frame; light bead rows (the crown spines and the
     ridge, the jaw spikes, the rims, 3 on the lower jaw, 8 across the body,
     5 and the tail spines, 4, a pair on the tail, the fin) with the pulse
     walking down, never below mint_mid; spore bright checker clumps (both
     crown spines, strips down both jaw rims, a run from the lower jaw down
     the throat and the belly, both lower flanks into the tail spines, the
     tail stem, the fin lobes), never below mint_mid; ink arched bands
     drifting two rows a frame, lighting only the rims as they pass the
     gape; blood a heart at the core, the trunk to the lower jaw and down the
     tail to a fork in the fin, arteries out under the eyes and up both jaw
     rims to the crown and jaw spikes, branches to both tail spines; shell
     the head ridge as the outer growth line, an arc over the lower jaw down
     to the tail spines, two nested arcs over an umbo at the tail root, a U
     under it following the tail, banded fin lobes, a glint sliding left to
     right. In the harness at wave 9 each reads apart; acid's crosses read
     clearly on the belly, though its tint still sits nearest the mint body.
   - **Closed (2026-12-03):** all 18 sheets (the six creatures' hatchling,
     `_adult` and `_leviathan` forms) carry `idle_<family>` for all seven
     families; the Spitfin's and the Glass Medusa's hatchlings also keep
     their `bank_left_*` and `dash_left_*` rows. Commits: the code 8094f76,
     7571092 (`fx.glowPattern`) and 1ac5328 (the patterns' halo); the
     owner's picks in PLAN 0149892; the hatchlings f990a4c (the Spitfin,
     which adds this job), 1537a14 and 8282ad0 (the Glass Medusa), 1ecd67b
     (Moray), 2a4cc74 (Harpoon Eel), 73e56b8 (Deepshell), edde8dd
     (Anglerfish); the adults 6e30723, 7181b7e, 4c2be88, cd2722b, a60f051,
     2cd29d4; the leviathans e89938d, 6d1843b, 54b7437, f8b3315, 0a07940,
     7aff392; and the commit that ticks this (STYLE.md's halo line brought
     up to date). Left as it is: acid's tint sits nearest the mint bodies,
     so it stays the softest hue in the harness on every sheet; the last
     two leviathans draw it boldest (ivory-headed plus drops and streaks),
     and the hue itself is the shader's, not the art's.

12. [x] **Prey fish copied between plates** (found 2026-12-01; the owner's
   rule: every prey fish on a plate is drawn fresh, never copied or
   mirrored): a measurement of each plate's glow-ramp fish pixels against
   every other plate's, at every offset, straight and mirrored, matched
   the round-2 fish at 86-98% on `card_hd_13` lionfish_barbs, cone_dart,
   acid_drool, dissolving_spit, seeding_spit and cordyceps_bite (mirrored),
   73-79% on static_spit and murk_spit, on `card_hd_14` serrated_teeth,
   pearl_spit, caustic_spit, numbing_spit, sepia_spit, nacre_throat and
   gastric_jaw (gutting_bite 49%), and on `card_hd_15` frames 1-3
   (sporing_glow, tidal_glow, nettle_burst). Redraw each copied fish by
   hand for its scene. Done so far: clam_lip and mindrot (the commit that
   adds this job).
   - Correction (2026-12-02): sheet 15 frames 4-10 and sheet 16 were
     measured only against the round-2 fish. Matched against each other
     (every fish on every plate, both sides' fish pixels only, straight,
     mirrored, flipped and turned) they share a second copied fish: 1.00 on
     venom_streamers, venom_darts, acid_lance, bursting_globs,
     seeking_spit, budding_globs, siphon_spout, ink_lines, lamprey_globs,
     heavy_pearls and orbit_pearls, 0.84 flash_bulbs, 0.68 static_wake.
     They join this job. Fish drawn fresh measure 0.37-0.58 against
     everything (clam_lip, mindrot, bloodhound, barbed_fins).
   - Progress (2026-12-02): **sheet 13 redrawn** (the commit that adds
     this line), a different fish on each plate: a deep-bodied bream
     (lionfish_barbs), a beaked needlefish (cone_dart), a goatfish lying
     in the acid (acid_drool), a hatchetfish (dissolving_spit), a frosted
     lanternfish (static_spit), a belly-up pomfret (photophore_spit), a
     rockfish (seeding_spit), a hunched big-jawed fish biting a fusilier
     (cordyceps_bite), a sweetlips (murk_spit), a cardinalfish
     (shroud_spit). Before 0.64-1.00, after 0.24-0.41. Next: sheet 14
     (serrated_teeth, gutting_bite, pearl_spit, caustic_spit,
     numbing_spit, sepia_spit, nacre_throat, gastric_jaw), sheet 15, then
     sheet 16 frames 1-3 and 5-7.
   - Progress (2026-12-02): **sheet 14 redrawn** (the commit that adds
     this line): a barracuda with three slashes (serrated_teeth), a
     triggerfish bitten in two (gutting_bite), a pompano crusted with
     nacre (pearl_spit), a surgeonfish pitted five times (caustic_spit),
     a squirrelfish locked in amber crackle (numbing_spit), a parrotfish
     under the ink blot (sepia_spit), an archerfish spitting its shot
     (nacre_throat), a tuna under the acid drops (gastric_jaw). Before
     1.00, after 0.35-0.59 (the highest are gutting_bite's two halves,
     small fragments of 67 and 90 pixels). Next: sheet 15, then sheet 16
     frames 1-3 and 5-7.
   - Progress (2026-12-02): **sheet 15 redrawn** (the commit that adds
     this line): a John Dory (sporing_glow), a butterflyfish
     (tidal_glow), a porcupinefish (nettle_burst), a mahi-mahi
     (venom_streamers), a flying fish (venom_darts), a cod (acid_lance),
     a snapper (bursting_globs), a sailfish (static_wake), a remora
     (flash_bulbs), a sardine (seeking_spit). Before 0.68-1.00, after
     0.28-0.53. Next: sheet 16 frames 1-3 and 5-7 (budding_globs,
     siphon_spout, ink_lines, lamprey_globs, heavy_pearls,
     orbit_pearls).
   - Done (2026-12-02): **sheet 16 frames 1-3 and 5-7 redrawn** (the commit
     that ticks this job): an anthias with a lyre tail (budding_globs), a
     Moorish idol (siphon_spout), a lizardfish (ink_lines), a striped
     mullet with lamprey bites (lamprey_globs), a trevally with scutes
     (heavy_pearls), a bigeye (orbit_pearls). Every fish on sheets 13-16
     now measures 0.26-0.59 against every other (copies were 0.64-1.00).
     Commits: 54cbbb1 (sheet 13), de35dfe (sheet 14), eff7d6e (sheet 15)
     and the one that ticks this (sheet 16).
1. [x] **Jellyfish boss parts** (2026-12-01): `boss_jelly_bell`,
   `boss_jelly_whip`, `boss_jelly_arm`, `boss_jelly_fx` (commit 7318543) and
   the mock `art/pxo/boss_jelly_mock.pxo` (the commit that ticks this).
   Contract: `STYLE.md` "Jellyfish boss (rigged parts)". Code: `jelly.lua`,
   `main.lua` fx.drawJelly. The chain sockets are in `meta.anchors` (the
   build reserves `meta.sockets` for the creatures), which `sprites.lua`
   does not copy yet; `Jelly.setSockets` takes them from the pivot.
2. [x] **Eel boss parts** (2026-12-01): `boss_eel_head` (d3976e9, then
   redrawn in a polish pass: a longer, meaner skull, a gape that reads, a
   slit-pupil eye), `boss_eel_jaw`, `boss_eel_body` (with an extra `thin`
   tail link), `boss_eel_lure`, `boss_eel_innerjaw` and `boss_eel_fx` (the
   commit that ticks this). Contract, frame counts and anchors: `STYLE.md`
   "Eel boss (rigged parts)". Code: `eel.lua`, `main.lua` fx.drawEel (still
   stand-ins until the code draws the sheets).
3. [x] **Squid boss parts** (2026-12-01): `boss_squid_body` (26ace54),
   `boss_squid_arm`, `boss_squid_tentacle`, `boss_squid_club` (94058b7),
   `boss_squid_bar`, `boss_squid_ink` and `boss_squid_fx` (the commit that
   ticks this). Contract, frame counts and anchors: `STYLE.md` "Squid boss
   (rigged parts)". Code: `squid.lua`, `main.lua` fx.drawSquid (still
   stand-ins until the code draws the sheets).
10. [x] **Enemy lighting to the jellies' standard** (the owner, 2026-12-01:
   "the newer enemies just are not vibrant in the same way ... Standardize
   the lighting and effects for all enemies"; a priority job, ahead of the
   cards). Measured: the jellies' `_glow` lights 34-46% of the body (drone
   0.46, diver 0.44, plated 0.34, mothership 0.46) over dark saturated
   bodies; the newer fish lit only 8-20% (sporepuff 0.09, fry 0.15,
   parasite 0.12, spineburr 0.14, lanternfish 0.20, hookfang 0.08,
   riftworm 0.08, sniper 0.09), over brighter, flatter bodies. For
   sporepuff, fry, parasite, spineburr, lanternfish, hookfang, riftworm
   and sniper: redraw every animation's `_glow` by hand in Pixelorama to
   light about 35-45% of the body (rims, photophore lines, spots, eyes),
   and darken the body where needed; silhouettes, frames, anchors and
   hitboxes unchanged. Commit per batch.
   - Progress (2026-12-01): **sporepuff, fry, parasite done** (the commit
     that adds this line). Idle frame 1 coverage: sporepuff 0.09 to 0.38
     (all frames 0.35-0.40), fry 0.15 to 0.40, parasite 0.12 to 0.42.
     Body luminance: sporepuff 0.114 to 0.103 (rims glow_mid to
     glow_dark), parasite 0.257 to 0.079 (pale plates to dark blood-red in
     a glow_dark rim). Their `.pxo` files are now the masters. Next:
     spineburr, lanternfish, hookfang, riftworm, sniper.
   - Progress (2026-12-01): **spineburr and lanternfish done** (the commit
     that adds this line). Idle frame 1 coverage: spineburr 0.14 to 0.39
     (idle 0.39-0.46; the fuse's swell frames blaze 0.39-0.60 as the
     tell), lanternfish 0.20 to 0.40 (0.47 on the flare). Lanternfish body
     luminance 0.119 to 0.076 (its eye and photophore sockets glow_dark at
     rest); spineburr's body stays 0.138 because its sixteen bone spines
     are haze and steel. Next: hookfang, riftworm, sniper.
   - Progress (2026-12-01): **hookfang done** (the commit that adds this
     line). Idle frame 1 coverage 0.08 to 0.41 (idle 0.41, `open`
     0.37-0.39 climbing to glow_light as the tell, `rush` 0.40). Lit from
     within, as the jellies are, inside a dark rim: a head ring, eyes and
     postorbitals, a backbone and two photophore rows converging on the
     tail. Body luminance 0.120 to 0.103 (eye, photophore and lure sockets
     glow_dark); the ivory fangs keep it above the jellies (about 0.060
     without them). Next: riftworm, sniper.
   - Progress (2026-12-01): **riftworm done** (the commit that adds this
     line). Idle frame 1 coverage 0.08 to 0.40 (`exposed` 0.40, `strike`
     0.38-0.44): an iridescent sheen down each segment cycling cyan,
     violet, green and gold, shifted a segment each frame so it ripples up
     the worm like the comb jelly's prism runs, a violet rim light, glinting
     parapodia, gold eyes, lit antennae and mandibles. Its look changed:
     the bright amber worm is now dark red in a glow_dark rim with
     glow_dark parapodia (the edge-contrast rule rules out darker rims).
     Body luminance 0.339 to 0.112 at idle (the steel mound, tips and
     mandibles hold it up; 0.082 at full reach). Next: sniper.
   - Done (2026-12-01): **sniper** (the commit that ticks this job). Idle
     frame 1 coverage 0.09 to 0.42 (idle 0.42-0.43, `charge` 0.44 rising
     to 0.54, the flash 0.54, the spent frame 0.41): a glowing skeleton in
     the black body, a spine from a glow_dark reflector ring round the
     ember organ to the tail with a rib out to each photophore pair (the
     chase kept), the jaw rami, violet eye glints and the tail tips;
     through `charge` the skeleton climbs to glow_mid and the photophores
     to glow_light around the unchanged ember build. Body unchanged
     (luminance 0.087, already near the jellies; black is the creature).
     Its `.pxo` is now the master. Commits: 9da6e9f (sporepuff, fry,
     parasite), f95f1a2 (spineburr, lanternfish), c183937 (hookfang),
     99e77f0 (riftworm) and the one that ticks this (sniper).
9. [x] **Enemy art standard:** the newer fish to the jellies' standard
   (`PLAN.md` "Enemy art standard"): sporepuff, fry, parasite, spineburr,
   lanternfish, hookfang, riftworm, and the stand-ins in `Game.ART_STANDIN`.
   - Progress (2026-12-01, the stand-ins): the newer fish were done as job
     10. **bombardier done** (the commit that adds this line): a bomber
     worm with a crown of four acid bomb sacs, hand-drawn in Pixelorama
     (`art/pxo/bombardier.pxo`, 16x16, hitbox 2,1 12x11 = its 36x33);
     `idle` 4 frames, glow 0.41-0.43 over a body at luminance 0.071;
     `throw` 3 frames for its 0.5 s recoil (the code still asks only
     `idle`; `throw` is ready to wire, falling back to `idle` until then);
     meat chunks (bomb_sac, lobe, gut); out of `Game.ART_STANDIN` and
     `fx.STANDIN_TINT`. Next: pulsejelly, torchfin, shadowfin, then
     bellshell, brooder, pilferer.
   - Progress (2026-12-01): **pulsejelly done** (the commit that adds this
     line): a firework jelly seen tilted from above, its eight radial
     canals the spokes it fires (`art/pxo/pulsejelly.pxo`, 15x15, hitbox
     2,2 11x11 = its 33x33); `idle` 4 frames (the pulse), glow 0.38 over
     a body at 0.063; `swell` 3 frames for its 0.7 s wind-up, the canals
     turning magenta (0.39-0.42), ready to wire (the code still asks only
     `idle`); meat chunks (bell_shard, canal, stomach); out of the
     stand-in tables. Next: torchfin, shadowfin, bellshell, brooder,
     pilferer.
   - Progress (2026-12-01): **torchfin done** (the commit that adds this
     line): a flashlight fish with a light organ on each cheek
     (`art/pxo/torchfin.pxo`, 15x18, hitbox 2,3 11x12 = its 33x36);
     `idle` 4 frames (the organs blink in turn), glow 0.34-0.37 over a
     body at 0.061; `charge` 4 frames for the 1.0 s charge (the organs
     open and heat from blue to ember to ember_light on the lock) and
     `beam` 2 looping frames for the 1.1 s sweep, ready to wire (the code
     still asks only `idle`); meat chunks (light_organ, fin, flank); out
     of the stand-in tables. Next: shadowfin, bellshell, brooder,
     pilferer.
   - Progress (2026-12-01): **shadowfin done** (the commit that adds this
     line): a dark violet stingray with glowing back spots and a
     code-drawn whip tail (`art/pxo/shadowfin.pxo`, 16x16, hitbox 2,1
     12x11 = its 36x33); `idle` 4 frames (the wing tips lift and dip, the
     spots ripple back), glow 0.38-0.39 over a body at 0.056; `strike` 3
     frames for its 0.3 s strike, the barb ember, ready to wire (the code
     still asks `idle`; it draws nothing while it lurks); meat chunks
     (wing, tail, head); out of the stand-in tables. The four attackers
     are done. Next: bellshell, brooder, pilferer.
   - Progress (2026-12-01): **bellshell done** (the commit that adds this
     line): a chambered nautilus whose ward pulses outward through its
     shell (`art/pxo/bellshell.pxo`, 16x14, hitbox 2,1 12x12 = its 36x36);
     `idle` 4 frames at the default 167 ms, glow 0.40 over a body at
     0.072; no attack animation (the ward is passive; the code draws its
     ring); meat chunks (shell_shard, hood, tentacle); out of the stand-in
     tables. Next: brooder, pilferer.
   - Progress (2026-12-01): **brooder done** (the commit that adds this
     line): a mouthbrooding fish whose translucent brood sac shows four
     fry with glowing eyes (`art/pxo/brooder.pxo`, 18x18, hitbox 2,2
     14x13 = its 42x39); `idle` 3 frames at the default 167 ms, glow 0.43
     over a body at 0.061; `swell` 3 frames for its 0.6 s swell, the sac
     a row taller and blazing, ready to wire (the code still asks
     `idle`); meat chunks (sac_shard, head, tail); out of the stand-in
     tables. Next: pilferer, the last stand-in.
   - Done (2026-12-01): **pilferer** (the commit that ticks this job): a
     firefly squid, arms first, its arm-tip lights blazing
     (`art/pxo/pilferer.pxo`, 11x13, hitbox 1,2 9x8 = its 27x24); `idle`
     3 frames at the default 167 ms (it swims in its idle), glow 0.38-0.40
     over a body at 0.061; meat chunks (arm, mantle, fin).
     `Game.ART_STANDIN` and `fx.STANDIN_TINT` are empty. For the code:
     the move animations wait to be wired in fx.enemyPose (each falls
     back to `idle` until then): bombardier `throw` (e.recoil), pulsejelly
     `swell` (e.pulseT), torchfin `charge` (e.beamT) and `beam`
     (e.sweep), shadowfin `strike` (ambushstrike), brooder `swell`
     (a.swellT). Commits: de9fd71 (bombardier), f1b5aa5 (pulsejelly),
     95a9ee2 (torchfin), ef0239e (shadowfin), aae438c (bellshell),
     6ea382d (brooder) and the one that ticks this (pilferer).
