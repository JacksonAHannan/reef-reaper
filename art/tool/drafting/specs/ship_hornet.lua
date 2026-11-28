return {
  header = [[
Hornet: spread shot, fragile. A wide, light gull-wing frame (17x11): a small
pod with thin booms out to two wingtip guns, so three gun points read as a
spread and the open gaps read as fragile. Same animation set and layering
as the Interceptor; bank frames derived by the shared rule. The dash smear
stretches the whole silhouette into one continuous streak behind the hull,
fading light to dark (one smear frame, then a shorter settle).]],
  hull = {
    "........7........",
    ".....eee7ddd.....",
    "...eeddaaaddcc...",
    "7eeddaae7eaaddcc7",
    "e.eddaa777aaddc.c",
    "...eddae7eaddc...",
    "..edededcdcdcdc..",
    "...d..d.d.c..c...",
    "....c..c.c..c....",
    "....c..c.c..c....",
  },
  flames = {
    { ".......e.e.......", ".......d.d......." },
    { ".......d.d......." },
    { ".......e.e.......", ".......7.7.......", ".......d.d.......", ".......c.c......." },
  },
  flameDur = { 70, 60, 100 },
  hitbox = { 6, 2, 5, 6 },
  smear = "stretch",
  sockets = {
    maw = { 8, 0 }, crest = { 8, 2 }, core = { 8, 4 },
    spine_l = { 4, 2 }, spine_r = { 12, 2 }, gill_l = { 1, 4 }, gill_r = { 15, 4 },
    fin_l = { 4, 7 }, fin_r = { 12, 7 }, tail = { 8, 9 },
  },
  flameParticles = "twin 1 px jets shown without the hull",
}
