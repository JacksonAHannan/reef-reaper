return {
  header = [[
Interceptor ("Spitfin"): the default player creature, an all-rounder. An
abyssal larva grown into a living acid cannon. Faces up.
  maw      a swollen acid gland with a glowing bead at the front (it spits
           shot_basic globs)
  head     two small violet eyes (the one sparing violet accent)
  body     translucent mint_deep flesh showing the glowing ivory core organ;
           the organ sits exactly inside the 5x8 hitbox, so what the player
           protects is what they see
  armour   carapace plates over the shoulders and fin roots
  fins     broad ribbed membrane fins with scalloped trailing edges
  tail     three-lobed fan; the "flame" layer is a bioluminescent siphon
           pulse from its centre
Frame 23x19 (hull 15x14 at x 4..18), pivot (11,7), hitbox (9,3,5,8): the art
contract of the original ship. Animation set and layering as before (idle =
hull + pulse; bank_left hull-only, draw `flame` under it; dash_left smear then
settle; mirror both for right). Bank and dash frames are derived by the shared
shipgen rule; sockets (meta.sockets) follow every derived frame.]],
  hull = {
    "......e7e......",
    ".....ce7ec.....",
    ".....dcecd.....",
    "....ehdddhc....",
    "....edbebdc....",
    "...edbaeabdc...",
    ".eeedae7eadccc.",
    "eeddda777adcccb",
    "eddcdae7eadcbcb",
    ".edcdbaeabdcbc.",
    "..ec.dbabd.cb..",
    ".....dbbbd.....",
    "......cdc......",
    ".....c.d.c.....",
  },
  flames = {
    { ".......e.......", "......cec......", ".......c......." },
    { ".......d.......", ".......c......." },
    { ".......e.......", ".......7.......", "......e7e......", ".......e.......", ".......c......." },
  },
  flameDur = { 80, 60, 110 },
  hitbox = { 5, 3, 5, 8 },
  smear = "stretch",
  sockets = {
    maw = { 7, 0 }, crest = { 7, 3 }, core = { 7, 7 },
    spine_l = { 4, 4 }, spine_r = { 10, 4 },
    gill_l = { 4, 8 }, gill_r = { 10, 8 },
    fin_l = { 2, 9 }, fin_r = { 12, 9 },
    tail = { 7, 13 },
  },
}
