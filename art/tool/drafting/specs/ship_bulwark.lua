return {
  header = [[
Bulwark: tough and slow. A heavy armoured hull (17x15): mint body between
two steel armour pods, a short heavy cannon and twin big engines, so its
silhouette is the widest and squarest of the four ships. Same animation set
and layering as the Interceptor; bank and dash frames derived by the shared
rule. Its flame is slower and heavier.]],
  hull = {
    ".......e7e.......",
    "......de7ed......",
    ".....edhdhdc.....",
    "..667.edadc.556..",
    ".6776eda7adc5556.",
    ".6766ea777ac5556.",
    ".6666eda7adc5555.",
    ".666eddadddcc555.",
    "..66eddddddcc55..",
    "..5eddcdcddccb5..",
    "..5ddddddddccb5..",
    "..5bddcdddcdcb5..",
    "...bcdcbcdcbcb...",
    "....dc.c.c.cd....",
  },
  flames = {
    { "....e7.....e7....", "....dd.....dd....", ".....d......d...." },
    { "....e7.....e7....", ".....d......d...." },
    { "....e7.....e7....", "....77.....77....", "....ed.....ed....", ".....d......d....", ".....c......c...." },
  },
  flameDur = { 110, 80, 150 },
  hitbox = { 5, 3, 7, 9 },
  smear = "stretch",
  sockets = {
    maw = { 8, 0 }, crest = { 8, 2 }, core = { 8, 5 },
    spine_l = { 3, 4 }, spine_r = { 13, 4 }, gill_l = { 2, 9 }, gill_r = { 14, 9 },
    fin_l = { 4, 13 }, fin_r = { 12, 13 }, tail = { 8, 13 },
  },
}
