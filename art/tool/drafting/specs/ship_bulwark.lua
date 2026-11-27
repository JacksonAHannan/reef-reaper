return {
  header = [[
Bulwark: tough and slow. A heavy armoured hull (17x15): mint body between
two steel armour pods, a short heavy cannon and twin big engines, so its
silhouette is the widest and squarest of the four ships. Same animation set
and layering as the Interceptor; bank and dash frames derived by the shared
rule. Its flame is slower and heavier.]],
  hull = {
    ".......e7c.......",
    ".......d7c.......",
    "......eddcc......",
    "..667.edadc.555..",
    ".67766edadc55555.",
    ".6766eddddcc5555.",
    ".6666edddddc5555.",
    ".666eddddddcc555.",
    "..66eddddddcc55..",
    "..5eddcdcddccb5..",
    "..5ddddddddccb5..",
    "..5bdd5ddd5dcb5..",
    "...bc555c555cb...",
    "....55.5.5.55....",
  },
  flames = {
    { "....e7.....e7....", "....dd.....dd....", ".....d......d...." },
    { "....e7.....e7....", ".....d......d...." },
    { "....e7.....e7....", "....77.....77....", "....ed.....ed....", ".....d......d....", ".....c......c...." },
  },
  flameDur = { 110, 80, 150 },
  hitbox = { 5, 3, 7, 9 },
}
