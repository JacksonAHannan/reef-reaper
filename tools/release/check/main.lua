-- Reef Reaper -- the package check's harness (check.ps1 copies it beside the
-- game from the built .love, whose main.lua and conf.lua it renames
-- gamemain.lua and gameconf.lua). It asks the packaged conf.lua which save
-- folder it would use. It then loads the game as it runs and presses the
-- developer cheat keys through the game's own key handler, on the title, in a
-- wave and in a boss fight. In a store release they must change nothing; in a
-- playtest build they must work, which shows that this check sees them. It
-- also loads the CJK fonts from the package. Exit code 1 on any failure.

local release = os.getenv("REEF_CHECK_KIND") ~= "playtest"

-- The game's main.lua, run; its shared state is app.lua's.
local src = assert(love.filesystem.read("gamemain.lua"), "check.ps1 puts the game's main.lua here as gamemain.lua")
assert(loadstring(src, "=gamemain.lua"))()
local app = require("app")
local H = { game = function() return app.game end, ui = app.ui }
local gameLoad, gameUpdate, gameDraw = love.load, love.update, love.draw

function love.errorhandler(msg)
    print("ERROR: " .. tostring(msg))
    print(debug.traceback())
    return function() return 1 end
end

local failed = 0
local function check(ok, what)
    print((ok and "ok    " or "FAIL  ") .. what)
    if not ok then failed = failed + 1 end
end

local function frames(n)
    for _ = 1, n do
        gameUpdate(1 / 60)
        love.graphics.origin()
        love.graphics.clear(0, 0, 0, 1)
        gameDraw()
        love.graphics.present()
    end
end

local function press(key) love.keypressed(key, key, false) end

-- Everything a cheat could change, as one line.
local function state()
    local g, ui, Boss = H.game(), H.ui, require("boss")
    local boss = "none"
    if g.boss then
        local hp = {}
        for _, p in ipairs(g.boss.list) do hp[#hp + 1] = string.format("%.3f", p.hp) end
        boss = table.concat(hp, "/")
    end
    return table.concat({ "mode " .. tostring(g.mode), "wave " .. tostring(g.wave),
        "dev " .. tostring(ui.dev and true or false), "god " .. tostring(g.devGod and true or false),
        "speed " .. tostring(ui.devSpeed or 1), "all creatures " .. tostring(ui.devAllCreatures and true or false),
        "pearls " .. tostring(ui.profile.cores), "levels " .. tostring(g.levelsBanked or 0),
        "health " .. tostring(g.hp) .. ", chitin " .. tostring(g.chitin), "fish " .. tostring(g.aliens and #g.aliens),
        "to come " .. tostring(g.budgetLeft), "boss " .. boss,
        "reworks " .. tostring(Boss.GULPER) .. "/" .. tostring(Boss.DREAD) }, ", ")
end

-- (F11 is not here: it is the fullscreen key, and has no cheat.)
local CHEATS = { "f2", "f3", "f4", "f5", "f6", "f7", "f8", "f9", "f10", "f12" }

-- F1, then every other cheat key: in a release nothing may move.
local function releaseKeys(where)
    local before = state()
    press("f1")
    check(state() == before, where .. ": F1 does nothing")
    for _, key in ipairs(CHEATS) do
        press(key)
        local now = state()
        check(now == before, where .. ": " .. key:upper() .. " changes nothing"
            .. ((now == before) and "" or ("\n      was " .. before .. "\n      now " .. now)))
        before = now
    end
end

-- The Steam build's two libraries, loaded from beside its exe (check.ps1 says
-- where). A steam_api64.dll from the wrong SDK would not load with luasteam,
-- and platform.lua would then run without Steam and say nothing. Nothing of
-- Steam's is called, so Steam is not touched.
local function steamLibraries(dir)
    local ffi = require("ffi")
    local ok, api = pcall(ffi.load, dir .. "\\steam_api64.dll")
    check(ok, "steam_api64.dll loads" .. (ok and "" or (": " .. tostring(api))))
    if ok then
        pcall(ffi.cdef, "bool SteamAPI_RestartAppIfNecessary(uint32_t unOwnAppID);")
        check(pcall(function() return api.SteamAPI_RestartAppIfNecessary end),
            "steam_api64.dll has SteamAPI_RestartAppIfNecessary")
    end
    local open, why = package.loadlib(dir .. "\\luasteam.dll", "luaopen_luasteam")
    check(open ~= nil, "luasteam.dll loads with it" .. (open and "" or (": " .. tostring(why))))
    if not open then return end
    local Steam = open()
    -- What platform.lua reaches for. (luasteam fills the three tables with
    -- their calls only when Init succeeds, so those cannot be asked here.)
    for _, name in ipairs({ "Init", "Shutdown", "RunCallbacks" }) do
        check(type(Steam[name]) == "function", "luasteam has " .. name)
    end
    for _, name in ipairs({ "Apps", "Friends", "UserStats" }) do
        check(type(Steam[name]) == "table", "luasteam has " .. name)
    end
end

-- The save folder the packaged conf.lua asks for, with the packaged
-- build.lua. Only asked: this run keeps the check's own folder (conf.lua), and
-- the player's is neither read nor written.
local function packagedIdentity()
    local chunk = assert(love.filesystem.load("gameconf.lua"))
    local env = setmetatable({ love = setmetatable({}, { __index = love }) }, { __index = _G })
    setfenv(chunk, env)()
    local t = { window = {}, modules = {} }
    env.love.conf(t)
    return t.identity
end

-- Every sheet the manifest names is in the package, each animation inside it.
-- One that is missing leaves the whole game drawn in plain shapes (sprites.lua
-- Sprites.load), which nothing else here would notice.
local function packagedArt()
    check(app.sprites ~= nil, "the packaged game draws its art, not plain shapes")
    local manifest = assert(love.filesystem.load("assets/sprites/manifest.lua"))()
    local total, bad = 0, {}
    for name, m in pairs(manifest) do
        total = total + 1
        local ok, img = pcall(love.image.newImageData, "assets/sprites/" .. m.image)
        if not ok then
            bad[#bad + 1] = name .. ": " .. m.image .. " does not load"
        else
            for anim, a in pairs(m.anims or {}) do
                if a.frames * m.frameW > img:getWidth() or (a.row + 1) * m.frameH > img:getHeight() then
                    bad[#bad + 1] = name .. "." .. anim .. " runs off " .. m.image
                end
            end
        end
    end
    table.sort(bad)
    check(total > 0 and #bad == 0, "the package's " .. total .. " sprite sheets load, every animation inside its sheet"
        .. ((#bad > 0) and ("\n      " .. table.concat(bad, "\n      ")) or ""))
end

local function run()
    packagedArt()
    if os.getenv("REEF_CHECK_KIND") == "steam" then steamLibraries(assert(os.getenv("REEF_CHECK_STEAM"))) end
    local want = (os.getenv("REEF_CHECK_KIND") == "steam") and "reef-reaper-steam" or "reef-reaper"
    local got = packagedIdentity()
    check(got == want, "the packaged conf.lua's save folder is " .. want .. " (" .. tostring(got) .. ")")
    local build, version = require("build"), require("version")
    check(build.release == release, "require(\"build\").release is " .. tostring(release))
    if release then
        check(version:match("^%d+%.%d+%.%d+[%-%w%.]*$") ~= nil, "the version is the semantic version alone: " .. version)
    else
        check(version:match("^%d+%.%d+%.%d+[%-%w%.]*%+%x+$") ~= nil, "the version names the commit: " .. version)
    end
    -- The footer shows the version only where it clears the key prompts, so
    -- it is asked what it printed at the footer's left, not only what it built.
    local printed = false
    local print0 = love.graphics.print
    love.graphics.print = function(text, ...)
        if text == "BUILD " .. version:upper() then printed = true end
        return print0(text, ...)
    end
    frames(2)
    love.graphics.print = print0
    check(printed, "the title's footer shows it: " .. tostring(H.ui.buildText))

    local Say = require("say")
    for code, sample in pairs({ zh = "简体中文", ja = "日本語", ko = "한국어" }) do
        local ok, font = pcall(Say.newFont, Say.CJK_FONTS[code], 24)
        check(ok and font:hasGlyphs(sample), "the packaged game loads " .. code .. "'s font")
    end

    if release then releaseKeys("title") end

    press("return"); frames(2)                       -- PLAY
    press("return"); frames(30)                      -- the hunt begins
    local g = H.game()
    check(g.mode == "playing", "a run started (" .. tostring(g.mode) .. ")")

    if release then
        g.hp = math.floor(g.stats.hpMax / 2)         -- (a refill would show; the chitin, whole, stays whole)
        releaseKeys("wave 1")
    else
        local pearls = H.ui.profile.cores
        press("f1")
        check(H.ui.dev == true, "playtest: F1 turns the cheats on")
        press("f2")
        check(g.devGod == true, "playtest: F2 is god mode")
        press("f5")
        check((g.levelsBanked or 0) == 1, "playtest: F5 banks a level")
        press("f9")
        check(H.ui.profile.cores == pearls + 500, "playtest: F9 pays 500 Pearls")
    end

    -- A run saved with god mode on (a playtest's, in the save folder it shares
    -- with a plain release) and continued: saved here, between the wave's
    -- start and any boss, where the game itself saves.
    g.devGod = true
    require("game").onCheckpoint(g, "wave")
    H.ui.continueRun()
    frames(10)
    local back = H.game()
    check(back ~= g and back.mode == "playing", "the saved run is continued (" .. tostring(back.mode) .. ")")
    if release then
        check(not back.devGod, "release: a saved run's god mode is dropped")
        back.aliens, back.bullets = {}, {}
        require("game").startBoss(back, "jelly")
        frames(10)
        check(H.game().boss ~= nil, "a boss is in the water")
        releaseKeys("boss fight")
    else
        check(back.devGod == true, "playtest: a saved run keeps its god mode")
    end
end

function love.load()
    -- The window stays small and off the screen, whatever the keys ask.
    love.window.maximize = function() end
    love.window.setFullscreen = function() return true end
    gameLoad()
    love.window.minimize()
    H.ui.splash = nil
    H.ui.flashNotice = nil                          -- (nor the first-run flashing-lights notice)
    local ok, err = xpcall(run, debug.traceback)
    check(ok, ok and "the check ran to its end" or tostring(err))
    love.event.quit((failed > 0) and 1 or 0)
end
