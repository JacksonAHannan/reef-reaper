return {
  header = [[
Lancer: piercing shots, slow fire. A long, narrow spear hull (11x17) with
small canards and a rear delta; one big nozzle. Same animation set and
layering as the Interceptor (idle = hull + flame; bank_left hull-only, draw
`flame` under it; dash_left smear then multiples; mirror both for right).
Bank and dash frames are derived from the hand-drawn hull by one rule for
every ship: the dipping wing darkens a ramp step and narrows, the rising
wing brightens; the smear trails light-to-dark behind the hull.]],
  hull = {
    ".....7.....",
    ".....7.....",
    ".....e.....",
    "....ede....",
    "....edc....",
    "....d7c....",
    "...edadc...",
    "..e.dac.c..",
    "....ddc....",
    "....ddc....",
    "...eddcb...",
    "..edddccb..",
    ".eddddcccb.",
    "edddd5ccbbb",
    "ed.cd5dc.bb",
    "d...c5c...b",
    ".....5.....",
  },
  flames = {
    { ".....7.....", ".....e.....", ".....d....." },
    { ".....7.....", ".....d....." },
    { "....e7e....", ".....7.....", ".....e.....", ".....d.....", ".....c....." },
  },
  flameDur = { 90, 70, 120 },
  hitbox = { 4, 4, 3, 9 },
}
