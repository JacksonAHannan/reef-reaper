-- Mock gameplay frame for art review (art/previews/scene.png): 320x240 art
-- pixels drawn at 3x over the game's real starfield. Items are
-- { entity, anim, frame, x, y } with x, y at the sprite pivot, in art
-- pixels. rot = clockwise quarter turns, flip = mirror. A { rect = ...,
-- color = ... } item paints a palette-coloured box (HUD strip).
local items = {
    -- HUD strip (the game's PANEL bar with a RULE line)
    { rect = { 0, 0, 320, 14 }, color = "panel" },
    { rect = { 0, 14, 320, 1 }, color = "rule" },
    { "hud_icons", "icons", 1, 8, 7 }, { "hud_icons", "icons", 1, 18, 7 }, { "hud_icons", "icons", 1, 28, 7 },
    { "hud_icons", "icons", 2, 60, 7 }, { "hud_icons", "icons", 3, 92, 7 },
    { "hud_icons", "icons", 4, 230, 7 }, { "hud_icons", "icons", 5, 262, 7 },
    { "hud_icons", "icons", 6, 280, 7 }, { "hud_icons", "icons", 7, 304, 7 },

    -- Mothership crossing the top
    { "mothership", "fly", 1, 236, 26 },

    -- Formation (breathing grid): snipers and plated anchor the back rows
    { "sniper", "idle", 1, 88, 44 }, { "sniper", "charge", 3, 160, 44 }, { "sniper", "idle", 2, 232, 44 },
    { "plated", "idle_intact", 1, 64, 62 }, { "plated", "idle_cracked", 1, 112, 62 },
    { "plated", "idle_intact", 2, 208, 62 }, { "plated", "idle_broken", 1, 256, 62 },
    { "warp_in", "warp", 3, 160, 62 },
    { "diver", "idle", 1, 76, 80 }, { "diver", "idle", 2, 100, 80 }, { "diver", "windup", 2, 124, 79 },
    { "diver", "idle", 1, 196, 80 }, { "diver", "idle", 2, 220, 80 }, { "diver", "idle", 1, 244, 80 },
    { "drone", "idle", 1, 64, 97 }, { "drone", "idle", 2, 84, 97 }, { "drone", "idle", 1, 104, 97 },
    { "drone", "idle", 2, 124, 97 }, { "drone", "idle", 1, 196, 97 }, { "drone", "idle", 2, 216, 97 },
    { "drone", "idle", 1, 236, 97 }, { "drone", "idle", 2, 256, 97 },

    -- Flyers peeling off: a diver mid-dive heading SW, a drone swooping in
    { "diver", "flight", 3, 196, 140 },
    { "drone", "flight", 2, 40, 128, rot = 1 },
    { "drone", "flight", 4, 286, 120, rot = 3 },

    -- Hits and kills
    { "explosion_small", "burst", 3, 148, 97 },
    { "hit_spark", "spark", 1, 112, 58 },
    { "scrap", "spin", 1, 146, 118 }, { "scrap", "spin", 3, 154, 128 }, { "scrap", "spin", 5, 140, 136 },
    { "core", "pulse", 3, 266, 150 },
    { "scrap_sparkle", "sparkle", 2, 176, 196 },

    -- Enemy fire
    { "enemy_pellet", "fly", 1, 104, 132 }, { "enemy_pellet", "fly", 2, 122, 160 },
    { "enemy_pellet", "fly", 1, 230, 176 },
    { "sniper_bolt", "fly", 2, 186, 112 },
    { "sniper_telegraph", "pulse", 1, 160, 52, topleft = true },
    { "sniper_telegraph", "pulse", 1, 160, 56, topleft = true },
    { "sniper_telegraph", "pulse", 1, 160, 60, topleft = true },
    { "boss_orb", "fly", 2, 36, 170 },

    -- Player side: shots, muzzle, escort, deflector
    { "shot_basic", "fly", 1, 160, 170 }, { "shot_basic", "fly", 1, 160, 150 },
    { "shot_heavy", "fly", 1, 166, 126 },
    { "shot_spread", "fly", 1, 150, 160 }, { "shot_spread", "fly", 1, 170, 160 },
    { "shot_pierce", "fly", 1, 154, 112 },
    { "shot_escort", "fly", 1, 183, 180 },
    { "muzzle_flash", "flash", 1, 160, 194 },
    { "deflector", "pulse", 1, 160, 207 },
    { "interceptor", "idle", 1, 160, 207 },
    { "escort_drone", "idle", 1, 183, 196 },
    { "hurt_burst", "burst", 3, 60, 214 },
    { "interceptor", "bank_left", 2, 60, 214 },
    { "interceptor", "flame", 1, 60, 214 },
}

return { items = items }
