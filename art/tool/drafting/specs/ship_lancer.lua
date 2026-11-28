return {
  header = [[
Lancer: piercing shots, slow fire. A long, narrow spear hull (11x17) with
small canards and a rear delta; one big nozzle. Same animation set and
layering as the Interceptor (idle = hull + flame; bank_left hull-only, draw
`flame` under it; dash_left is a smear then a settle; mirror both for right).
Bank and dash frames are derived from the hand-drawn hull by one rule for
every ship: the dipping wing darkens a ramp step and narrows, the rising
wing brightens. The dash smear stretches the whole silhouette into one
continuous streak behind the hull, fading light to dark (one smear frame,
then a shorter settle).]],
  hull = {
    ".....7.....",
    ".....e.....",
    "....e7e....",
    "....ded....",
    "....ede....",
    "...ehdhc...",
    "...edadc...",
    "..edb7bdc..",
    ".eeda7adcc.",
    "eedda7adccb",
    ".edda7adcb.",
    "..ddbebdc..",
    "...ddadc...",
    "...dcdcb...",
    "....dcd....",
    "...cdddc...",
    "..cc.d.cc..",
  },
  flames = {
    { ".....7.....", ".....e.....", ".....d....." },
    { ".....7.....", ".....d....." },
    { "....e7e....", ".....7.....", ".....e.....", ".....d.....", ".....c....." },
  },
  flameDur = { 90, 70, 120 },
  hitbox = { 4, 4, 3, 9 },
  smear = "stretch",
  sockets = {
    maw = { 5, 0 }, crest = { 5, 4 }, core = { 5, 8 },
    spine_l = { 3, 6 }, spine_r = { 7, 6 }, gill_l = { 1, 9 }, gill_r = { 9, 9 },
    fin_l = { 3, 15 }, fin_r = { 7, 15 }, tail = { 5, 16 },
  },
}
