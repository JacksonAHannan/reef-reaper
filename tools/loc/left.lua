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
    ["controls.lua"] = 72,
    ["crash.lua"] = 25,
    ["crestfx.lua"] = 7,
    ["eel.lua"] = 1,
    ["elites.lua"] = 17,
    ["families.lua"] = 20,
    ["fuse.lua"] = 14,
    ["fx_bosses.lua"] = 3,
    ["fx_events.lua"] = 23,
    ["fx_player.lua"] = 3,
    ["fx_world.lua"] = 1,
    ["game.lua"] = 16,
    ["grafts.lua"] = 20,
    ["ink.lua"] = 4,
    ["inspect.lua"] = 187,
    ["pool.lua"] = 2,
    ["runsave.lua"] = 6,
    ["settings.lua"] = 5,
    ["statbuffs.lua"] = 1,
    ["text.lua"] = 9,
    ["threat.lua"] = 5,
    ["traits.lua"] = 38,
    ["ui_cards.lua"] = 41,
    ["ui_collection.lua"] = 91,
    ["ui_hud.lua"] = 76,
    ["ui_input.lua"] = 2,
    ["ui_kit.lua"] = 1,
    ["ui_menus.lua"] = 23,
    ["ui_settings.lua"] = 3,
    ["ui_shop.lua"] = 155,
    ["ui_summary.lua"] = 59,
    ["ui_title.lua"] = 31,
    ["ui_workshop.lua"] = 43,
}
