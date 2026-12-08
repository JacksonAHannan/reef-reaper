-- What the main.lua split has left to move into lang/en.lua: for each root
-- file, how many literals tools/loc extract still takes for player text (a
-- heuristic: it also takes ids shown as words, "VENOM", "MAW"). A ratchet:
-- tests/test_loc.lua fails when a file has more than its number here, so
-- new player text goes through lang/en.lua (lang/README.md, "Adopting it").
-- When a slice moves some, lower its number; a file not listed may have none.
-- (Counted 2026-12-05 by `lovec tools/loc extract --list`.)
return {
    ["achievements.lua"] = 1,
    ["app.lua"] = 3,
    ["body.lua"] = 14,
    ["boss.lua"] = 2,
    ["cardfx.lua"] = 7,
    ["cards.lua"] = 496,
    ["controls.lua"] = 1,
    ["crash.lua"] = 25,
    ["crestfx.lua"] = 7,
    ["eel.lua"] = 1,
    ["families.lua"] = 20,
    ["fuse.lua"] = 14,
    ["fx_damage.lua"] = 2,         -- (family ids, "VENOM" and "BLOOD": a tick's colour, W86)
    ["fx_player.lua"] = 3,
    ["fx_world.lua"] = 1,
    ["game.lua"] = 9,
    ["ink.lua"] = 4,
    ["inspect.lua"] = 122,
    ["pool.lua"] = 2,
    ["runsave.lua"] = 6,
    ["settings.lua"] = 5,
    ["statbuffs.lua"] = 11,        -- (ten are family ids, family = "VENOM" and the rest: W77, W81, poison crit)
    ["text.lua"] = 9,
    ["threat.lua"] = 5,
    ["traits.lua"] = 38,
    ["ui_hud.lua"] = 1,
    ["ui_input.lua"] = 2,
    ["ui_menus.lua"] = 1,
    ["ui_settings.lua"] = 2,
    ["ui_shop.lua"] = 18,
    ["ui_summary.lua"] = 9,
    ["ui_title.lua"] = 2,
}
