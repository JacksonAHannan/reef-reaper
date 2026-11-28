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
    "7.......e.......7",
    "e......ede......e",
    "d.....edadc.....c",
    "de...eddadcc...cb",
    ".de.edddddccc.cb.",
    "..eedddcdddccbb..",
    "...ddd.ccc.ccb...",
    "...cc.c5.5c.bb...",
    "...b...5.5...b...",
  },
  flames = {
    { ".......e.e.......", ".......d.d......." },
    { ".......d.d......." },
    { ".......e.e.......", ".......7.7.......", ".......d.d.......", ".......c.c......." },
  },
  flameDur = { 70, 60, 100 },
  hitbox = { 6, 2, 5, 6 },
  smear = "stretch",
  flameParticles = "twin 1 px jets shown without the hull",
}
