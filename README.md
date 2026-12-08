# Reef Reaper

A small predator in a sea of them. Eat everything.

Reef Reaper is a roguelite arena shooter set in a deep, bioluminescent sea. You
play a small, hungry creature that swims, spits, dashes and bites through
swelling schools of glowing jellies. It has 50 health, and over it a bar of
chitin that soaks a hit first and stays broken, wave after wave, until you pay
meat to mend it in the shop; the shop between waves also heals a little of the
health you lost, and the Tiger's bites heal it. Hide cards and the Workshop
add health. The meat you eat grows you and is also
what you spend: each level you grow is a stat upgrade you choose (one of
three, and they stack; a wave's are all picked as it ends), and after every wave a shop sells parts for your body
for meat. In the shop your creature swims beside its parts, big: pick a card up
and put it onto its part, into the tray or on SELL, and watch your creature
change. The shop keeps quiet what isn't in play yet: a family with nothing
grown shows as its gem, a locked part as a lock, SELL and the tray wake when
there is something there or a card is carried, and the stats show what
matters to your creature and what you have changed (focus them for the rest).
 Every item has three tiers (upgrade one in the shop), and each
belongs to one of seven families: grow two,
four or six of a family and it gains a new rule (and each common Venom card
grown adds to your poison). Two cards in one part whose
families make one of seven duos fuse the moment both reach tier III: they
become one combined card, framed in both families' colours, that takes one
place, sells whole and turns the duo's rule on (the shop marks the cards that
would pair, and the Collection's Families tab charts the duos). A part fuses
once: with several pairs in it, whichever reaches III + III first. Most items grow in a part of
your body (maw, spine, fins, gills, eyes, belly, hide, heart, crest): each
part holds two, and buying a third sends one of them to a tray of two
spares, to grow back later or sell. The Maw decides what your hits do to a fish
(poison, corrode, paralyse, ink, turn it on its school), and each card past its
first adds to your attack: a second glob side by side, then a fan (the Moray a
Jaw more, the Tiger a bite more, the Anglerfish a wider glow); the Spine shapes your
attack, and its rarest cards replace your spit outright: an acid beam, a shock
ring, a cone of spines (the Anglerfish's glow takes each shape its own way).
The Fins decide what your dash does or leaves behind: acid along its path, a
glowing decoy the divers chase, a flash when you dash after a rest, a dash
back for slipping through a shot. The Gills decide what circles or surrounds
you: acid bubbles, a veil of ink that slows shots, an ink double that draws
fire. The Eyes, open after the first boss, hold your payoffs: cards that
multiply your damage against the fish your build marks (poisoned, paralysed,
inked, wounded), or stances that pay for keeping still or slipping through
shots. The Belly decides what kills and eating do: blooms of poison, storms,
lice, ink to vanish in, more meat from wounded prey. The Hide decides what
happens when your chitin cracks, and the Heart beats out one big pulse every
few seconds. Others give any creature new ways to kill: bone shards
that circle you, hatchlings that hunt, a leviathan that rises from below. Mines drift down, viperfish rush their lanes, worms strike
from the seabed, Shieldbacks turn a shell to you that spit glances off (bite
through it), Cleaner Wrasses mend the wounded, Coilers ring you and close
(dash out as the ring tightens), pairs of Chain Jellies drift down with a
current pulsing between them, Latchers cling to you and slow you until a dash
shakes them off, Electric Rays send a line of current down the whole water
(dash through it), and every fish comes back deeper as an adult and then an
elder, each with a new trick. In the deepest water a shadow passes. Three bosses wait
at the bottom of each depth: a giant jellyfish trailing a net of long
tentacles (only their crackling tips sting, until it overcharges), a
gulper eel whose hinged jaw unfolds, lengthens and balloons to swallow you
(bite the lashing jaw to parry it; swallowed, three dash bites burst you out
of its throat), and the Dread Squid, the last, in three acts in the dark: its
gaze marks where its arms will strike, two arms grip the walls and close the
water in, and at the end eight arms spiral in around its eye. Every boss
chases you between strings of quick attacks, wears
armor your dash bites shred, which stays broken until its next big move or
phase, lies open after each string, and
has one big channelled move that three dash bites break. Beat the last and you can dive deeper, into endless waves, and
each boss leaves a **trophy**: take one of three of its own, a strong passive
that stays all run and needs no place on your body (the Lantern Queen's barbs and
glowing fringe, the Rift Gulper's stomach and jaw, the Dread Squid's eye and
arms; the last boss's when you dive deeper). Then it drops a rare pick, which can
hold a **keystone**: a rare item that changes one rule of the game, such as
enemy shots turning back as your own.
Made with [LÖVE](https://love2d.org/) 11.5.

**This is an early playtest build.** Expect rough edges, and please report
anything that feels off.

## Download and play

Get the latest build from the **[Releases page](https://github.com/JacksonAHannan/reef-reaper/releases/latest)**.

### Windows

1. Download `ReefReaper-windows.zip`.
2. Right-click it and choose **Extract All**. Running it from inside the zip won't work.
3. Open the extracted `ReefReaper` folder and double-click `ReefReaper.exe`.

The build isn't signed, so Windows may say "Windows protected your PC". Click
**More info**, then **Run anyway**.

### macOS and Linux

1. Install [LÖVE 11.5](https://love2d.org/). It must be version 11.5.
2. Download `reef-reaper.love`.
3. Open it with LÖVE:
   - **macOS:** drag it onto `love.app`, or run `open -a love reef-reaper.love`.
   - **Linux:** run `love reef-reaper.love`.

## Controls

| Action | Keyboard | Gamepad |
|---|---|---|
| Swim | Arrows, or WASD (the keys in WASD's place on any layout: ZQSD on AZERTY; rebindable) | Left stick or D-pad |
| Dash (and bite) | Shift | A, RB or RT |
| Jaw (the Moray: strikes toward the nearest enemy and also saves you from a killing hit; the Tiger: primes a gorging dash) | Space | B, LB or LT |
| Main menu: Continue (a saved run), Play (over a saved run it asks first: START OVER?), Options, Quit, Collection | Arrows, then Enter (or click) | D-pad, A |
| Choose a creature (after Play), then hunt | Left / Right, then Enter, or click a creature and click it again (Esc: back to the menu) | D-pad, then A or Start (B: back) |
| Pick a stat upgrade (each level) | Arrows or 1-3, then Enter, or click (R spends one of the run's pick rerolls; Skip heals 40% of your max health) | D-pad, A (X spends a pick reroll) |
| A boss's trophy: take one of the three it offers (no skip, no reroll), each inspectable | Arrows or 1-3, then Enter, or click | D-pad, A |
| A boss's spoils (in the shop's layout): take one of its cards free (a keystone after the first two bosses, or rare and epic cards when none can be offered), or upgrade a grown card free instead | As in the shop; Take Nothing or Go On leaves | As in the shop |
| The shop (after every wave): move cards onto your body, into the tray or onto SELL; upgrade; reroll; mend broken chitin; leave by choosing the next wave's tide | Drag a card with the mouse, or Enter to pick up the one in focus, the arrows to carry it, Enter to put it down (Esc puts it back); U upgrades a grown card; X or a right-click sells; R rerolls the shop for meat; B banishes; a click (or Enter) on a tide leaves | D-pad; A picks up and puts down, B puts it back, X upgrades |
| Inspect: what a card, stat upgrade or family rank does | Hover with the mouse, or I on a pick or in the shop for the one in focus | Y on a pick or in the shop |
| Pause menu: Resume, Your Body, Options, Main Menu, Quit, in play, a pick or the shop. A run is saved at the start of every wave and boss fight, so Main Menu, Quit, closing the window or a crash keep it: Continue on the title starts that wave again (only wave 1, before any save, asks first). A saved run this version can't read is never deleted: it is renamed `run-unreadable-<date>-<time>.sav` in the save folder, and the title says so | P or Esc | Start |
| Remapping: every play key (KEYBOARD: move, dash, Jaw, pause, Your Body, mute; a key another action has swaps the two) and what each pad button does in play (CONTROLLER: A, B, X, Y, LB, RB, LT, RT) | Settings, KEYBOARD | Settings, CONTROLLER |
| Your body mid-run: every part and its card, your stat upgrades, family ranks and trophies, each inspectable (the run pauses) | I | Y, or Your Body in the pause menu |
| Run summary: Hunt Again / Main Menu | Enter or R / Esc (or click a button) | A or Start / B or Back |
| Settings, in tabs: GAME (the language: those the build has, each in its own name, changed at once and kept; dash aim assist, first-time tips, credits, erase progress, asked twice, from the title only), VIDEO (fullscreen, HUD size, motion amount, damage numbers, fish health bars, smooth frame pacing (off by default), smooth motion: each frame drawn between the game's fixed steps (on by default)), AUDIO (the song on every screen, music and effects volume), KEYBOARD (every play key), CONTROLLER (each button's action in play, rumble), ACCESSIBILITY (reduced motion, flashes (a note about flashing lights shows once, on the first launch), how hard enemy shots stand out, family colours: standard or colour-blind, game speed; three readability aids, on by default: a creature marker, your effects faded near you, health and chitin bars at your creature) | O, or Options in a menu; Q/E or Tab change the tab (then the arrows, or click) | View; LB/RB change the tab |
| Collection (every creature, item and evolution; the fish book: every fish met and how to beat it; the elites: each kind met, how to spot it and what it does; records: your lifetime totals, each creature's record and your recent runs, and a page of every achievement; Left / Right changes the page) | Collection on the main menu; Tab switches group; the wheel scrolls; V views a card variant; Esc or a right-click closes | RB / LB switch group; Y views a card variant |
| Workshop (spend Pearls; MODIFY CREATURE on the creature select, or the run summary; Left / Right picks the creature) | Tab, or click MODIFY CREATURE (then the arrows and Enter, or click) | Y (D-pad picks the creature) |
| Fullscreen | F11 or Alt+Enter | |
| Mute | M | |

The on-screen prompts name the buttons of the pad in use: Xbox's (A, LB, RB, START),
PlayStation's (CROSS, L1, R1, OPTIONS) or the Steam Deck's (A, L1, R1, MENU, VIEW). The
Deck's controller is told by its name (Steam Deck, with Steam Input off) or, under Steam
Input, where the machine is a Deck (Steam's SteamDeck=1, or a 1280x800 desktop); anything
else is Xbox's.

You spit automatically, at the nearest enemy. Each creature plays differently: some don't spit at
all and kill by dashing, biting or with an orbiting lure.

Leaving the shop, you choose the next wave's **tide**: Calm Waters, or a
riskier tide that pays more meat (twice as much, or nearly). Blood Tide brings extra elites, Riptide brings a current
that sweeps you and the enemy shots sideways, and Deep Dark leaves only living
light to see by.

Sinking from one depth to the next, after a boss, you pass three things and
stop at one: a whale fall to feast on, a nursery, a wreck's hoard (and two
more elites), a bone shrine's trade or a pearl bed.

Each depth's third wave ends with its **champion**, one of the swarm grown
huge and armoured against all but your dash bites: the Bellwether tolls rings
of pellets and peals two at once, the Lantern Tyrant flares bolts and lunges
across the water (at times twice), and the Great Coiler rings you wide and
spits as it closes. Each calls in a few of its depth's fish as it fights.

Two waves in each depth are **themed**, and before each the two waters are two
routes, each with its own theme, so you choose what comes as well as how risky
the water is: The Ring circles
you and closes in, Jelly Bloom spins a ball of jellies in the middle of the
water, Predator Pack comes from both walls at once, Minefield drifts mines down
through the schools, Spawning Run's brooders lay fry as fast as you eat, and
the Lantern Gauntlet screens its snipers behind shoals of lanternfish, From
Below's schools rise from the seabed behind you, and the Conga's chains wind
through the water, splitting wherever you cut them, the Shield Wall
screens its shooters behind a line of Shieldbacks, in the Convoy laden
carriers cross with their escorts (eat one before it gets away for its hold),
and in the Vent Field the seabed erupts in columns of scalding water that
take the fish too, and in the Whale Fall fish leave their places to feed on a
whale carcass, worth twice the meat there, and a dash low over it tears meat
from it, and in the Sardine Run a bait ball of fry wheels mid-water, a
mouthful for a dash through it, in a Cold Seep a dash into a column of
bubbles rides it straight up, and a Ghost Net sinks through the water,
trapping the fish it catches and slowing you until a dash tears through it
(and frees the fish there). Every themed wave is as big as a plain one:
the plain wave's rows join a theme that would be smaller.

Each depth is its own **biome**, named as you enter it, with its own themed
waves: the Kelp Shallows (the Ring, Jelly Bloom, Minefield, From Below, the
Conga, the Sardine Run), the Lantern Twilight (Lantern Gauntlet, Predator Pack, Shield Wall, the
Convoy, the Conga, the Ghost Net) and the Vent Abyss (Vent Field, Spawning Run, Predator
Pack, Shield Wall, From Below, the Whale Fall, Cold Seep). Endless mixes every theme's
deep form.
Your creature molts as you reach each new depth and is drawn grown, about a
tenth bigger on screen each time; its hitbox grows half as much as the drawing.

Every run earns **Pearls**. Spend them in the **Workshop** (MODIFY CREATURE on
the creature select, Tab, or the run summary; left/right picks the creature) on
permanent upgrades. Each
creature has its own, led by a few that are only its own, such as the Moray's
Jaw regrowth or the Tiger's bite. Max out a creature's Workshop to
prestige it for permanent power. Winning a run lets you dive deeper: ten
**depth levels**, two in each zone, from Sunlight I (the base game) through
Sunlight II, Twilight I and II, Midnight I and II and Abyssal I and II to Hadal
I and II, chosen with up/down on the creature screen's depth bar. Every
creature starts at Sunlight I and opens its own: a win with it at a level opens
the next one for that creature alone, and moves its depth bar there. Each level
adds its rules to every level above it and pays more Pearls; from Midnight I
the Torchfins, whose beams sweep the water, join the waves. A win earns the
level's **badge**, a hand-drawn emblem with its letters, on the creature and on
every item taken that run (the creature screen and the Collection show the
deepest). A card can also come **glowing, nacre, iridescent
or abyssal**: while it's grown, a glowing card gives +20% damage and a nacre
one +10 chitin; an iridescent one counts twice toward its family, and an
abyssal one grows an extra slot in its body part. The Collection shows every item's
card and, one variant at a time, which you've found in it. Rarer cards can come already levelled up. Four of the six creatures unlock from milestones; the title shows how to
unlock each. **Milestones** (in the Collection) are goals across runs: each
pays Pearls, four open the keystones, and one makes the fish the Tiger's bite
kills explode.

A new player meets all this in steps. The first runs have the waves, the dash,
levels, the shop and its parts, the families, and Calm Waters beside one
riskier tide. Beating a first boss opens the tray, banishing and fusions
(before it, the first two shops deal simpler cards, and Riptide pays a pick
reroll in place of its banish). Reaching wave 9 opens the
choice of route before a themed wave, and the stops between depths. A first win
opens card variants. Anyone who had already played keeps everything.

## Playtest cheats

Playtest builds, and the game run from source, have developer cheats; a store
release has none. Press **F1** to turn them on, and a line at the bottom lists
them:

| Key | Cheat |
|---|---|
| F2 | God mode |
| F3 | Clear the wave (or kill the boss) |
| F4 | Jump to the next boss |
| F5 | +1 level |
| F6 | Refill health, chitin, Jaw and dashes |
| F7 | Hurt the boss |
| F8 | Game speed |
| F9 | +500 Pearls (saved) |
| F10 | Unlock every creature, depth level, keystone, milestone perk and system (this session) |
| F12 | The old eel and squid bosses in place of the gulper and the Dread Squid, from their next fights (again: back) |

Try a run without them first. Use them to reach later depths and bosses
quickly.

## Playtest feedback

The most useful notes are:
- how the swimming and dashing feel;
- whether any death felt unfair, and what killed you;
- how long the boss fights take, and whether any attack was hard to read;
- which mutations felt strong, weak or confusing;
- crashes. If the game hits an error it saves a report (`crash-<date>-<time>.txt`)
  in its save folder and shows the full path. Press C on the error screen to
  copy the report, or O to open its folder, and send it with a note of what
  you were doing.

## Achievements

The game keeps 44 achievements, worked out from your profile, so one you had
already earned counts the first time you start a build that has them. They show
nowhere in the game yet: they are there for a store release, which sends them to
the store (`achievements.lua`, `platform.lua`). The builds here need no store and
send nothing. The Steam build keeps its own save folder, so progress made in the
builds here doesn't carry over to it.

## Running from source

- **Windows:** `Play.cmd` runs the game and `Test.cmd` runs the headless tests.
  Both expect LÖVE 11.5 in `runtime\love-11.5-win64\`, which isn't in the repo.
  Download it from [love2d.org](https://love2d.org/).
- **Any OS:** with LÖVE 11.5 installed, run `love .` in the repo folder, and
  `love tests` for the tests.
- **Builds:** `Package.cmd` builds the store release downloads into `dist\`
  from the last commit: no F1 cheats (`build.lua`'s `release` is set in the
  package; the repo keeps it false) and the version alone (`version.lua`).
  `Package.cmd playtest` builds the same two files with the cheats, and the
  commit in the version. Both give `ReefReaper.exe` its icon and file
  properties with [rcedit](https://github.com/electron/rcedit) (MIT, a build
  tool that doesn't ship), downloaded once from its GitHub release into
  `runtime\tools\` and checked against a pinned SHA-256, so the first build
  needs a network connection. They then check what they built
  (`tools\release\check.ps1`), running the packaged game off screen with its
  own save folder. Playtest and release builds use the same save folder,
  `reef-reaper` (`%APPDATA%\reef-reaper` for `ReefReaper.exe`); the Steam
  build has its own, `reef-reaper-steam` (`conf.lua`), and reads nothing of
  the other.
  The playtest build also carries `PLAYTEST-README.txt` (beside the exe, and
  in `dist\` to hand out with the `.love`): where a tester's logs are and what
  to send. It is written from `tools\release\PLAYTEST-README.txt`.
  `Package.cmd steam` builds the release with `luasteam.dll` and
  `steam_api64.dll` beside the exe; `dist\ReefReaper\` is what goes to Steam.
  The two come from `vendor\steam\`, which git ignores:
  `win64_luasteam.dll` from
  [luasteam 6.1.0](https://github.com/uspgamedev/luasteam/releases/tag/v6.1.0)
  saved as `luasteam.dll`, and
  `sdk\redistributable_bin\win64\steam_api64.dll` from the Steamworks SDK 1.65
  (a Steamworks partner login). Without them the build is refused, naming what
  is missing. Its check also loads the two together. Steam runs only once
  `Platform.APP_ID` in `platform.lua` holds the game's app ID; until then the
  layer does nothing. `steam_appid.txt` is for development only and never
  ships (the check looks for it in every kind of build).
  Text shaping (`text.lua`) is off today, and then the build needs nothing
  more. A build whose code switches it on (`Text.setLanguage`, or
  `Say.setLanguage` with a shaped language's code written out; the LANGUAGE
  row's call passes a value, so only what ships counts), or that offers a
  shaped language (`lang\<code>.lua` for a code in `Text.LANGS`), is refused unless
  `runtime\shaping` holds `harfbuzz.dll`, `SheenBidi.dll`, the four Noto fonts
  and the licence files the notices name (`tools\release\shaping.ps1` lists
  what is missing; `tools\shaping\build.ps1` builds them). When the DLLs are
  in a package, `check.ps1` checks the notices' section 1.3 and every licence
  file they name.
- **Localisation tools:** `lovec tools/loc` counts the player text still to
  move into the string tables (`lang/`), exports and imports translators' TSV
  files, and checks translations' keys, placeholders, characters and lengths
  ([tools/loc/README.md](tools/loc/README.md)).
- **Screen walk:** `Walk.cmd` plays whole runs of every creature through the
  game's real screens, pressing their keys and clicking at random, and fails
  on any error. It checks the last commit; run it before a release. It walks
  with everything open; `set WALK_FRESH=1` first to walk new players' runs.
- **Playtest pace log:** every run the game ends (a death, a win, or one left
  part way) adds its waves to `playtest/waves-v1.csv` and itself to
  `runs-v1.csv` in the save folder, and `lastrun.txt` gets a wave-by-wave
  table: each wave's time, the tail after its last fish set out, the waiting
  on spawns, kills a second, the longest stretch without a kill, hits taken
  and to what (the column is still named `layers`), dashes, the Wrasses' mending, the shells' blocks
  (`pacelog.lua`). `PaceReport.cmd` sums every logged run (and any folder
  named, a friend's) into `research/playtest-report.md`, leaving out runs
  played with cheats on. With the F1 cheats
  on, a PACE line shows the wave's numbers as it plays.
  `playtest/choices-v1.csv` beside them records the choices: every offer in a
  shop, boss spoils, keystone pick, stat pick, trophy, tide and descent stop,
  with whether it was taken, banished or passed over, and the upgrades,
  sales, rerolls and fusions (its columns: the head of `pacelog.lua`; join it
  to `runs-v1.csv` by date, build, seed, creature and threat). `PaceReport.cmd`
  reads it too and adds a Choices section: per card, keystone, trophy, tide and
  descent stop, the times offered, taken, banished and passed over and its take
  rate, with the sample size and fewer than 10 offers marked; runs whose row in
  `runs-v1.csv` says `cheats` (the F1 cheats were on in it), or has none, are
  left out of every figure and counted apart (`tools/playtest/choices.lua`).
  A run's row ends with `cheats` and `release` (a store build).
- **Frame benchmark:** `Bench.cmd` times the last commit's frames in a few
  representative scenes (wave 12, a boss, the shop) and six late ones played
  by the balance bot (`late_*`: waves 14-19 at Midnight and Abyssal with grown
  builds, five creatures and a boss; `Bench.cmd <label> late_` runs only
  them); `tools/bench/main.lua` lists what it measures and its switches
  (frame pacing, a steady refresh rate and how evenly the picture moves,
  draws by line, a pixel check, a same-build A/B).

The design plan and progress are in [PLAN.md](PLAN.md).

## Credits and licences

- **Engine:** [LÖVE](https://love2d.org/), under the zlib licence. The Windows build includes its licence.
- **Sound effects:** processed from [Kenney](https://www.kenney.nl/)'s CC0 packs; see [audio/AUDIO.md](audio/AUDIO.md).
- **Music:** written for the game in [Strudel](https://strudel.cc), its drums synthesised like every other voice (no samples), and, for the boss layers, [LMMS](https://lmms.io/) (with some of LMMS's bundled samples); see [audio/AUDIO.md](audio/AUDIO.md).
- **Reference photos:** the deep-sea reference images in `art/reference/` are public domain or Creative Commons. Their authors and licences are in [art/reference/deep-sea/SOURCES.md](art/reference/deep-sea/SOURCES.md).
- **Third-party notices:** everything of others' that ships, with its terms, is in [THIRD-PARTY-NOTICES.txt](THIRD-PARTY-NOTICES.txt), which both downloads carry.
