-- Build order, tier and lineup grouping for every entity in art/src.
-- The manifest and the lineup previews follow this order.
return {
    -- Tier 1 ---------------------------------------------------------------
    { name = "interceptor", tier = 1, group = "ships" },
    { name = "escort_drone", tier = 1, group = "ships" },
    -- Familiars (phase 2 items): allies that swim with the creature; hand-drawn.
    { name = "remora", tier = 1, group = "ships" },
    { name = "pilot_fish", tier = 1, group = "ships" },
    { name = "bait_fish", tier = 1, group = "ships" },
    { name = "cleaner_shrimp", tier = 1, group = "ships" },
    -- Phase 5 allies (hand-drawn): hatchlings, lice, the planted anemone, the halo jelly.
    { name = "hatchling", tier = 1, group = "ships" },
    { name = "louse", tier = 1, group = "ships" },
    { name = "anemone_sprout", tier = 1, group = "ships" },
    { name = "halo_jelly", tier = 1, group = "ships" },

    { name = "drone", tier = 1, group = "enemies" },
    { name = "diver", tier = 1, group = "enemies" },
    { name = "plated", tier = 1, group = "enemies" },
    { name = "sniper", tier = 1, group = "enemies" },
    { name = "mothership", tier = 1, group = "enemies" },
    -- the adult (form 2) and elder (form 3) jellies: same hitboxes as the base
    { name = "drone_adult", tier = 1, group = "enemies" },
    { name = "drone_elder", tier = 1, group = "enemies" },
    { name = "diver_adult", tier = 1, group = "enemies" },
    { name = "diver_elder", tier = 1, group = "enemies" },
    { name = "plated_adult", tier = 1, group = "enemies" },
    { name = "plated_elder", tier = 1, group = "enemies" },
    { name = "sniper_adult", tier = 1, group = "enemies" },
    { name = "sniper_elder", tier = 1, group = "enemies" },
    { name = "mothership_adult", tier = 1, group = "enemies" },
    { name = "mothership_elder", tier = 1, group = "enemies" },
    -- Phase 6: the splitter, its fry, and the Parasite elite's parasites
    { name = "sporepuff", tier = 1, group = "enemies" },
    { name = "fry", tier = 1, group = "enemies" },
    { name = "parasite", tier = 1, group = "enemies" },

    { name = "shot_basic", tier = 1, group = "projectiles" },
    { name = "shot_heavy", tier = 1, group = "projectiles" },
    { name = "shot_pierce", tier = 1, group = "projectiles" },
    { name = "shot_spread", tier = 1, group = "projectiles" },
    { name = "shot_escort", tier = 1, group = "projectiles" },
    { name = "inner_jaw", tier = 1, group = "projectiles" },
    { name = "jaw_tether", tier = 1, group = "projectiles" },
    { name = "enemy_pellet", tier = 1, group = "projectiles" },
    { name = "sniper_bolt", tier = 1, group = "projectiles" },
    { name = "sniper_telegraph", tier = 1, group = "projectiles" },
    { name = "boss_orb", tier = 1, group = "projectiles" },

    { name = "muzzle_flash", tier = 1, group = "effects" },
    { name = "hit_spark", tier = 1, group = "effects" },
    { name = "explosion_small", tier = 1, group = "effects" },
    { name = "explosion_medium", tier = 1, group = "effects" },
    { name = "warp_in", tier = 1, group = "effects" },
    { name = "scrap_sparkle", tier = 1, group = "effects" },
    { name = "hurt_burst", tier = 1, group = "effects" },
    { name = "deflector", tier = 1, group = "effects" },

    { name = "scrap", tier = 1, group = "pickups" },
    { name = "core", tier = 1, group = "pickups" },
    { name = "meat", tier = 1, group = "pickups" },
    { name = "meat_chunks", tier = 1, group = "pickups" },
    { name = "chitin_shard", tier = 1, group = "pickups" },

    { name = "icons_upgrades", tier = 1, group = "ui" },
    { name = "icons_keystones", tier = 1, group = "ui" },
    { name = "icons_evolutions", tier = 1, group = "ui" },
    { name = "icons_items", tier = 1, group = "ui" },
    { name = "hud_icons", tier = 1, group = "ui" },
    { name = "card_frames", tier = 1, group = "ui" },
    { name = "ui_panel", tier = 1, group = "ui" },
    { name = "ui_button", tier = 1, group = "ui" },
    { name = "ui_focus", tier = 1, group = "ui" },
    { name = "ui_bar", tier = 1, group = "ui" },
    { name = "ui_pips", tier = 1, group = "ui" },



    -- Mutations (creature upgrades), drawn at ship sockets ------------------
    { name = "mut_pierce", tier = 1, group = "mutations", lineup = false },
    { name = "mut_heavy_rounds", tier = 1, group = "mutations", lineup = false },
    { name = "mut_rapid_fire", tier = 1, group = "mutations", lineup = false },
    { name = "mut_twin_cannons", tier = 1, group = "mutations", lineup = false },
    { name = "mut_spread", tier = 1, group = "mutations", lineup = false },
    { name = "mut_velocity", tier = 1, group = "mutations", lineup = false },
    { name = "mut_ricochet", tier = 1, group = "mutations", lineup = false },
    { name = "mut_hull_plating", tier = 1, group = "mutations", lineup = false },
    { name = "mut_deflector", tier = 1, group = "mutations", lineup = false },
    { name = "mut_evasive", tier = 1, group = "mutations", lineup = false },
    { name = "mut_thrusters", tier = 1, group = "mutations", lineup = false },
    { name = "mut_magnet", tier = 1, group = "mutations", lineup = false },
    { name = "mut_salvager", tier = 1, group = "mutations", lineup = false },
    { name = "mut_escort_drone", tier = 1, group = "mutations", lineup = false },
    { name = "mut_overcharge", tier = 1, group = "mutations", lineup = false },
    { name = "mut_glass_cannon", tier = 1, group = "mutations", lineup = false },
    { name = "mut_chain_reaction", tier = 1, group = "mutations", lineup = false },
    { name = "mut_venom_glands", tier = 1, group = "mutations", lineup = false },
    { name = "mut_razor_fins", tier = 1, group = "mutations", lineup = false },
    { name = "mut_feeding_frenzy", tier = 1, group = "mutations", lineup = false },
    { name = "mut_adrenal_core", tier = 1, group = "mutations", lineup = false },
    { name = "mut_rupture_cysts", tier = 1, group = "mutations", lineup = false },
    { name = "mut_plated_hide", tier = 1, group = "mutations", lineup = false },
    { name = "mut_exposed_nerve", tier = 1, group = "mutations", lineup = false },
    { name = "mut_lantern_bulb", tier = 1, group = "mutations", lineup = false },

    -- Tier 2 ---------------------------------------------------------------
    { name = "boss_bloom", tier = 2, group = "bosses" },
    { name = "boss_shellwarden", tier = 2, group = "bosses" },
    { name = "boss_tidemother", tier = 2, group = "bosses" },

    { name = "lancer", tier = 2, group = "ships" },
    { name = "moray", tier = 2, group = "ships" },
    { name = "anglerfish", tier = 2, group = "ships" },
    { name = "hornet", tier = 2, group = "ships" },
    { name = "bulwark", tier = 2, group = "ships" },
    -- Creature forms (hand-drawn): <art>_adult in the Twilight (waves 5-8),
    -- <art>_leviathan in the Abyss (waves 9-12); main.lua's playerArt picks
    -- them once they exist.
    { name = "interceptor_adult", tier = 2, group = "ships" },
    { name = "interceptor_leviathan", tier = 2, group = "ships" },
    { name = "lancer_adult", tier = 2, group = "ships" },
    { name = "lancer_leviathan", tier = 2, group = "ships" },
    { name = "moray_adult", tier = 2, group = "ships" },
    { name = "moray_leviathan", tier = 2, group = "ships" },

    { name = "splitter", tier = 2, group = "enemies" },
    { name = "splitter_mini", tier = 2, group = "enemies" },

    { name = "explosion_large", tier = 2, group = "effects" },

    { name = "icons_workshop", tier = 2, group = "ui" },
    { name = "icons_hangar", tier = 2, group = "ui" },

    -- Tier 3 ---------------------------------------------------------------
    { name = "font_pixel", tier = 3, group = "font", lineup = false },
    { name = "font_pixel_small", tier = 3, group = "font", lineup = false },
    { name = "font_pixel_large", tier = 3, group = "font", lineup = false },
    { name = "logo", tier = 3, group = "ui", lineup = false },
    { name = "bg_title", tier = 3, group = "ui", lineup = false },
    { name = "bg_menu", tier = 3, group = "ui", lineup = false },
}
