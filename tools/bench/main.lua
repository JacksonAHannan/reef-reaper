-- Reef Reaper -- the frame benchmark (Bench.cmd copies the last commit's
-- game beside it, its main.lua as gamemain.lua; the performance passes,
-- 2026-11-28 and 2026-12-04, PLAN.md). The real game in representative
-- scenes at 1920x1080, vsync off: wave 12 with the Spitfin bare, with its and
-- the Anglerfish's lab builds at III, the squid, and the shop. For each it
-- times the whole update, the sim inside it (Game.update), draw CPU and
-- present; counts draw calls, draws batched, canvas and shader switches; and
-- the garbage a frame with the collector paused (collected every 30 frames,
-- untimed). Its own save folder (conf.lua).
--   Bench.cmd [label] [scene,scene...]
--   BENCH_FRAMES=n     frames a scene (1200; 120 more to warm up)
--   BENCH_GC=1         the collector runs as in play, its time in the frames
--   BENCH_OFF=a,b      draw layers off, to measure what each costs (OFF below)
--   BENCH_ALLOC=1      the garbage each function makes itself, by function
--   BENCH_SLOWT=ms     each function's own time a frame, frames slower than
--                      ms pooled apart from the rest (what the slow ones add)
--   BENCH_PROFILE=1    LuaJIT's sampling profiler, by function and line (one
--                      scene at a time)
--   BENCH_NUMBERS=m    the DAMAGE NUMBERS setting for every scene: off, big
--                      or all (W78; the game's default otherwise)
--   BENCH_MATCH=a,b    with BENCH_SLOWT or BENCH_ALLOC: every function whose
--                      name matches one of the Lua patterns, not just the top
--   BENCH_REBUILD=1    the late scenes' runs played again (below)
--   BENCH_SET=m.K=v    set a module's number before the scenes (traits.
--                      POOL_BUCKET_MIN=1e9), to time a change against its
--                      old way in the same build; comma-separated
--   BENCH_PIXELS=1     no timing: the clock steps 1/60 a frame and the random
--                      streams are seeded, and the world's canvas is hashed
--                      every 60 frames, to show a drawing change leaves every
--                      pixel as it was (compare the "pixels" lines of two
--                      builds; run one build twice to see the lines repeat)
--   BENCH_PACE=1       pacing as played: vsync on and each frame's real time
--                      passed to the game (the dt main.lua's fixed step
--                      sees); prints the frame intervals and how many sim
--                      ticks each shown frame advanced (2 a frame at 60 Hz
--                      is smooth; 1 and 3 are judder, 0 a repeated picture)
--                      and how evenly the picture moved (below)
--   BENCH_HZ=n         each frame's time 1/n s (a steady n Hz display; 60
--                      otherwise), with the drawn motion's evenness (below)
--   BENCH_MOTION=off   SMOOTH MOTION off for every scene (W85, interp.lua:
--                      each frame drawn between the last two ticks; on by
--                      default). With BENCH_PACE or BENCH_HZ, "drawn" is how
--                      far the picture moved each frame, in ticks, against
--                      the frame's own time: drawn whole ticks it is off by
--                      up to a tick (a frame of 0 or 2 at 144 Hz, where
--                      0.83 is right); drawn between ticks, by ~0
--   BENCH_DRAWS=1      love.graphics' draws a frame by the line that asked
--                      (the first caller outside sprites.lua; slow: counts only)
-- The late scenes (late_*, W79): the balance bot (bot/main.lua, copied here
-- as botmain.lua) plays a seeded run with the build bot's picks, invulnerable,
-- into endless and down to a deep wave at Midnight or Abyssal Threat; the
-- wave's checkpoint is kept in this save folder (late/<scene>.sav, so later
-- runs and other builds start from the same run: BENCH_REBUILD=1 plays it
-- again) and the wave is timed while the bot plays on. After each scene:
-- the lists' peak and mean lengths (fish, shots, particles, pools, marks),
-- the untimed collections' time, and a check line (the wave, kills, score,
-- meat and fish at the end) that must match between builds whose sim is
-- meant to be the same.
-- Single runs vary with what else the PC runs (0.4 ms with the lab's four
-- processes): compare builds alternately, more than once.
io.stdout:setvbuf("no")
local FRAMES, WARMUP = tonumber(os.getenv("BENCH_FRAMES") or 1200), 120
local args = arg or {}

local function run()
  local label = args[2] or "run"
  local only = args[3]
  love.joystick = love.joystick or {}
  love.joystick.getJoysticks = function() return {} end
  local t0 = love.timer.getTime()
  local src = assert(love.filesystem.read("gamemain.lua"), "Bench.cmd puts the game's main.lua here as gamemain.lua")
  assert(loadstring(src, "=gamemain.lua"))()
  local app = require("app")
  local Hd = { game = function() return app.game end, ui = app.ui, SH = app.SH, fx = app.fx }
  local gLoad, gUpdate, gDraw = love.load, love.update, love.draw
  -- The game maximizes its window at load; the benchmark keeps conf.lua's
  -- size (a 1080p monitor's), drawn off every screen so it is never over what
  -- you are doing (BENCH_VISIBLE=1 shows it; minimized, a driver may skip
  -- the drawing it measures).
  love.window.maximize = function() end
  love.audio.setVolume(0)                     -- (silent from the start: it runs behind your own play)
  require("milestones").ALL_OPEN = true       -- (the scenes reach every system: this save folder has no runs)
  gLoad()
  if os.getenv("BENCH_NUMBERS") then app.settings.damageNumbers = os.getenv("BENCH_NUMBERS") end
  if os.getenv("BENCH_MOTION") == "off" then app.settings.smoothMotion = false end
  Hd.ui.splash = nil                          -- (no studio splash: the scenes start at once)
  Hd.ui.flashNotice = nil                     -- (nor the first-run flashing-lights notice)
  if not os.getenv("BENCH_VISIBLE") then love.window.setPosition(-6000, 40) end
  local loadMs = (love.timer.getTime() - t0) * 1000
  love.keyboard.isDown = function() return false end
  -- BENCH_OFF=a,b: switch draw layers off to measure what each costs.
  local fx, noop = Hd.fx, function() end
  local OFF = {
    glow = function() fx.drawEnemyGlow = noop end,
    aura = function() fx.drawAura = noop end,
    tent = function() fx.updateTentacles = function() return nil end end,
    shine = function() fx.statusShine = function() return nil end end,
    depth = function() fx.drawDepthLight = noop; fx.drawDark = noop end,
    effects = function() local E = require("effects"); E.draw = noop; E.drawSprites = noop end,
    shots = function() fx.drawShots = noop; fx.drawEnemyShots = noop end,
    arsenal = function() fx.drawArsenal = noop; fx.drawExpansion = noop; fx.drawFamiliars = noop; fx.drawThralls = noop; fx.drawLures = noop end,
    clouds = function() fx.drawClouds = noop end,
    arcs = function() fx.drawArcs = noop; fx.drawChunks = noop end,
  }
  for k in (os.getenv("BENCH_OFF") or ""):gmatch("[^,]+") do assert(OFF[k], "no layer " .. k)(); print("  off: " .. k) end
  love.audio.setVolume(0)
  for m, k, v in (os.getenv("BENCH_SET") or ""):gmatch("([%w_]+)%.([%w_]+)=([^,]+)") do
    require(m)[k] = tonumber(v); print(string.format("  set: %s.%s = %s", m, k, v))
  end
  local Game = require("game")
  local origUpdate, simT, simKB = Game.update, 0, 0
  local PACE, ticks = os.getenv("BENCH_PACE"), 0
  local PIXELS, fakeClock = os.getenv("BENCH_PIXELS"), 0
  local HZ = tonumber(os.getenv("BENCH_HZ") or "")
  -- (the alpha each frame was drawn at: interp.lua's apply from love.draw;
  -- 1, drawn where the last tick left it, when nothing blends or no module)
  local drawnA = 1
  local Interp = package.loaded["interp"]
  if Interp then
    local apply = Interp.apply
    Interp.apply = function(s, st, a) drawnA = a; return apply(s, st, a) end
  end
  local dumpFrame, dumpOut, curFrame = tonumber(os.getenv("BENCH_DUMP") or ""), nil, 0
  if dumpFrame then
    dumpOut = {}
    for _, fn in ipairs({ "draw", "rectangle", "circle", "line", "setColor", "setBlendMode", "setShader", "setCanvas", "polygon" }) do
      local orig = love.graphics[fn]
      love.graphics[fn] = function(...)
        if curFrame == dumpFrame then
          local parts = { fn }
          for i = 1, select("#", ...) do
            local v = select(i, ...)
            parts[#parts + 1] = type(v) == "number" and string.format("%.4f", v) or type(v)
          end
          local info = debug.getinfo(2, "Sl")
          parts[#parts + 1] = info and (info.short_src .. ":" .. info.currentline) or "?"
          dumpOut[#dumpOut + 1] = table.concat(parts, " ")
        end
        return orig(...)
      end
    end
  end
  if PIXELS then
    love.timer.getTime = function() return fakeClock end
    love.timer.getDelta = function() return 1 / 60 end
    local Sound = require("sound")                -- (the music's beat: the audio thread's clock)
    Sound.pulse = function() return 0.5, 0.5, 0.5 end
  end
  if PACE then love.window.setVSync(1) end
  -- A late scene's run is played by the bot (botmain.lua): its input every
  -- few ticks, invulnerable, as bot/main.lua's playRun plays it.
  local lateBot, lateTick, lateInput = nil, 0, {}
  Game.update = function(self, dt, input)
    if lateBot and self == Hd.game() then
      self.player.invulnerable = 999
      if lateTick % lateBot.DECIDE_EVERY == 0 or self.mode == "rescue" then lateInput = lateBot.decide(self, self.creatureId, true) end
      lateTick = lateTick + 1
      input = lateInput
    end
    ticks = ticks + 1
    local k0 = collectgarbage("count")
    local s0 = love.timer.getTime(); origUpdate(self, dt, input); simT = simT + love.timer.getTime() - s0
    simKB = simKB + collectgarbage("count") - k0
    if lateBot then lateInput.dash, lateInput.bomb = false, false end
  end
  print(string.format("[%s] load %.0f ms; texture memory %.1f MB", label, loadMs, love.graphics.getStats().texturememory / 1048576))

  local LADDER = {
    spitfin = { "pearl_gullet", "skewer", "spread", "pounding_heart", "lure_gut", "venom_flare", "shock_coil", "carrion_lice", "giants_bane", "calm_eye" },
    anglerfish = { "lure_gut", "carrion_lice", "pounding_heart", "puffer_hide", "thrall", "predators_eye", "vengeful_hide", "anemone", "sporing_glow", "lantern_bulb" },
    -- (W78's heavy scene: poison, corrode and chain lightning on every hit,
    -- companions in the water: polyps, a firefly, lampreys, an orbit)
    heavy = { "lionfish_barbs", "acid_lance", "spark_trail", "polyp_ring", "storm_eye", "lure_gut", "acid_blood",
      "thunderheart", "galvanic" },
  }
  local function newRun(creature, build, ranks)
    local g = Hd.game()
    g.mode = "title"; g:setCreature(creature); g:keypressed("return")
    g = Hd.game()
    g.devGod = true
    if build then
      g.items, g.variants, g.run.picks = {}, {}, {}
      for _, id in ipairs(build) do g.items[id] = 3; g.run.picks[#g.run.picks + 1] = id end
      g.statBuffs = { sharper = 3, quicker = 2, tail = 2 }
    end
    if ranks then g.ranks = ranks end
    Game.applyUpgrades(g)
    return g
  end
  local function toWave(g, n)
    g.mode, g.wave, g.bullets = "draft", n - 1, {}
    g.levelsBanked, g.bossPickDue = 0, false
    g.draft = { kind = "trophy", offers = {} }
    g:draftSkip()
    if g.mode == "shop" then g:shopLeave() end
    for _ = 1, 20 do
      if not (g.mode == "draft" and g.draft and g.draft.fromShop) then break end
      g:draftPick(1)
      if g.mode == "shop" then g.shopLeaveNext = nil; g:shopLeave() end
    end
    if g.mode == "tide" then g:chooseTide(1) end
  end

  local SCENES = {
    { "swarm_base", "wave 12, the Spitfin bare", function() local g = newRun("spitfin"); toWave(g, 12); return g end, "playing" },
    { "swarm_built", "wave 12, the Spitfin's lab build at III", function() local g = newRun("spitfin", LADDER.spitfin, { VENOM = 6, LIGHT = 6 }); toWave(g, 12); return g end, "playing" },
    { "swarm_angler", "wave 12, the Anglerfish's lab build at III", function() local g = newRun("anglerfish", LADDER.anglerfish, { SPORE = 6 }); toWave(g, 12); return g end, "playing" },
    { "boss_squid", "the squid, the Spitfin's build", function()
        local g = newRun("spitfin", LADDER.spitfin, { VENOM = 6, LIGHT = 6 }); toWave(g, 9)
        g.aliens, g.bullets = {}, {}
        Game.startBoss(g, "squid"); return g end, "boss" },
    -- The heaviest hits a frame (W78, the damage numbers): wave 12's school
    -- at its thickest, every fish poisoned and corroded again each half
    -- second, chain lightning, companions (S[5]: each frame, before it).
    { "swarm_heavy", "wave 12, every fish poisoned and corroded, chain lightning, companions", function()
        local g = newRun("spitfin", LADDER.heavy, { VENOM = 6, ACID = 6, LIGHT = 6 })
        g.statBuffs = { sharper = 3, quicker = 3, tail = 2, venomous = 3, acidic = 3 }
        Game.applyUpgrades(g)
        toWave(g, 12); return g end, "playing", function(g, f)
        if f % 30 ~= 0 then return end
        local Marks = require("marks")
        for _, a in ipairs(g.aliens) do
          if not a.dead then Game.poison(g, a); Marks.corrode(g, a, 2) end
        end
      end },
    { "shop", "the shop, the Spitfin's build, two families at 6", function()
        local g = newRun("spitfin", LADDER.spitfin, { VENOM = 6, LIGHT = 6 }); toWave(g, 6)
        require("shop").open(g); g.mode = "shop"; g.purse = 300; return g end, "shop" },
  }

  -- The late scenes (W79): Threat 4 is Midnight I, 6 Abyssal I (threat.lua);
  -- past wave 12 the run is in endless (a boss every fourth wave, a
  -- champion in the third of each four).
  local RunSave = require("runsave")
  local botlib
  local function botLib()
    if botlib then return botlib end
    local keep = love.load
    local src = assert(love.filesystem.read("botmain.lua"), "Bench.cmd puts bot/main.lua here as botmain.lua")
    botlib = assert(loadstring(src, "=botmain.lua"))()
    love.load = keep                                -- (the bot's own entry point, unused)
    botlib.init()
    return botlib
  end
  local function lateScene(L)
    return function()
      local file = "late/" .. L[1] .. ".sav"
      local text = not os.getenv("BENCH_REBUILD") and love.filesystem.read(file)
      if text and not RunSave.load(text, Game) then text = nil end   -- (a save this build can't read: played again)
      if not text then
        local bot, got = botLib(), nil
        local hook = Game.onCheckpoint
        Game.onCheckpoint = function(state, kind)
          if not got and state.wave >= L.wave and (not L.kind or kind == L.kind) then got = assert(RunSave.snapshot(state, kind, "bench")) end
        end
        -- (a run the bot can't finish, stuck on a fish or a boss: the next seed)
        local t1, r, seed = love.timer.getTime(), nil, L.seed
        for try = 0, 4 do
          seed = L.seed + try
          local ok
          ok, r = pcall(bot.playRun, L.creature, seed, L.threat, false,
            { build = true, dive = true, stop = function() return got ~= nil end })
          assert(ok, r)
          if got then break end
          print(string.format("  (%s: seed %d's run ended before wave %d: %s at wave %d)", L[1], seed, L.wave, tostring(r.result), r.wave or -1))
        end
        Game.onCheckpoint = hook
        assert(got, L[1] .. ": no seed reached the wave")
        love.filesystem.createDirectory("late")
        assert(love.filesystem.write(file, got))
        print(string.format("  (%s: the bot played seed %d to wave %d in %.0f s of game time, %.0f s here; %d picks)",
          L[1], seed, L.wave, r.time, love.timer.getTime() - t1, r.picks))
        text = got
      end
      local st, kind = RunSave.load(text, Game)
      assert(st, kind)
      app.game = st
      st:setAimAssist(true)
      Game.resumeCheckpoint(st, kind)
      lateBot, lateTick, lateInput = botLib(), 0, {}
      return st
    end
  end
  local LATE = {
    { "late_spitfin", "wave 15 (a champion's), the Spitfin, Abyssal I", creature = "spitfin", threat = 6, wave = 15, seed = 4 },
    { "late_tiger", "wave 14, the Tiger, Midnight I", creature = "harpoon_eel", threat = 4, wave = 14, seed = 5 },
    { "late_medusa", "wave 18, the Medusa, Abyssal I", creature = "glass_medusa", threat = 6, wave = 18, seed = 7 },
    { "late_angler", "wave 19 (a champion's), the Anglerfish, Midnight I", creature = "anglerfish", threat = 4, wave = 19, seed = 11 },
    { "late_deepshell", "wave 17, the Deepshell, Abyssal I", creature = "deepshell", threat = 6, wave = 17, seed = 13 },
    { "late_boss", "wave 16's boss, the Spitfin, Abyssal I", creature = "spitfin", threat = 6, wave = 16, seed = 4, kind = "boss" },
  }
  for _, L in ipairs(LATE) do
    SCENES[#SCENES + 1] = { L[1], L[2], lateScene(L), "late" }
  end
  -- A late scene's screens between waves, settled as the bot does (its
  -- first offer, the shop left, the first tide, on into endless).
  local function settle(g)
    for _ = 1, 50 do
      local m = g.mode
      if m == "draft" then
        if not (#(g.draft.offers or {}) > 0 and g:draftPick(1)) then g:draftSkip() end
      elseif m == "shop" then g.shopLeaveNext = nil; g:shopLeave()
      elseif m == "tide" then g:chooseTide(1)
      elseif m == "descent" then g:chooseDescent(1)
      elseif m == "victory" then if not g:diveDeeper() then return end
      elseif m == "paused" then g:keypressed("p")
      else return end
      g = Hd.game()
    end
  end
  -- The lists' lengths a frame (untimed): the run's arrays (and its cards'
  -- clocks' one level down), the effects' and the presentation's.
  local function countLists(into, prefix, t, depth)
    for k, v in pairs(t) do
      if type(k) == "string" and type(v) == "table" then
        local n = #v
        if n > 0 then
          local key = prefix .. k
          local c = into[key]
          if not c then c = { peak = 0, sum = 0 }; into[key] = c end
          if n > c.peak then c.peak = n end
          c.sum = c.sum + n
        end
        if depth > 0 and getmetatable(v) == nil then countLists(into, prefix .. k .. ".", v, depth - 1) end
      end
    end
  end

  -- BENCH_DRAWS=1: every love.graphics draw counted by the game's line that
  -- asked for it (sprites.lua's helpers looked through).
  local drawsBy, drawFrames = nil, 0
  if os.getenv("BENCH_DRAWS") then
    -- (and the draw calls each line's call flushed: a state change or a
    -- draw that can't join the batch before it ends that batch, "flush" rows)
    drawsBy = {}
    local getinfo, getStats, st = debug.getinfo, love.graphics.getStats, {}
    local function where()
      local lvl, info = 3, getinfo(3, "Sl")
      while info and (info.short_src:find("sprites.lua", 1, true) or info.short_src:find("ui_kit.lua", 1, true)) do
        lvl = lvl + 1; info = getinfo(lvl, "Sl")
      end
      return info and (info.short_src .. ":" .. info.currentline) or "?"
    end
    local DRAWS = { draw = true, rectangle = true, circle = true, line = true, polygon = true, ellipse = true, arc = true,
      points = true, print = true, printf = true }
    for _, fn in ipairs({ "draw", "rectangle", "circle", "line", "polygon", "ellipse", "arc", "points", "print", "printf",
        "setBlendMode", "setShader", "setCanvas", "setScissor", "intersectScissor", "setLineWidth", "pop", "setStencilTest", "stencil" }) do
      local orig = love.graphics[fn]
      love.graphics[fn] = function(...)
        local at = where()
        if DRAWS[fn] then drawsBy[fn .. " " .. at] = (drawsBy[fn .. " " .. at] or 0) + 1 end
        local dc0 = getStats(st).drawcalls
        local a, b, c, d = orig(...)
        local n = getStats(st).drawcalls - dc0
        if n > 0 then drawsBy["flush " .. fn .. " " .. at] = (drawsBy["flush " .. fn .. " " .. at] or 0) + n end
        return a, b, c, d
      end
    end
  end

  local prof, byFn, byLine, total
  if os.getenv("BENCH_PROFILE") then
    prof = require("jit.profile"); byFn, byLine, total = {}, {}, 0
  end
  local Effects = require("effects")
  -- BENCH_ALLOC=1: every function of the game's modules (and main.lua's fx,
  -- ui and SH) wrapped to count the garbage it makes itself (its callees'
  -- apart); main.lua's local functions fall to love.draw/love.update's own.
  local allocSelf, allocCalls, allocName = {}, {}, {}
  -- BENCH_SLOWT=ms: the same wrappers time each function's own time a frame;
  -- frames slower than ms are pooled apart from the rest (frameT per id).
  local slowT = tonumber(os.getenv("BENCH_SLOWT") or "")
  local frameT, slowSum, fastSum, slowFrames, fastFrames = {}, {}, {}, 0, 0
  if slowT then
    local depth, child = 0, {}
    local clock = love.timer.getTime
    local function finish(id, t0, ...)
      local d = clock() - t0
      frameT[id] = frameT[id] + d - child[depth]
      allocCalls[id] = allocCalls[id] + 1
      depth = depth - 1
      if depth > 0 then child[depth] = child[depth] + d end
      return ...
    end
    local function wrap(t, label, key)
      local fn = t[key]
      local id = #allocName + 1
      allocName[id], frameT[id], slowSum[id], fastSum[id], allocCalls[id] = label .. "." .. key, 0, 0, 0, 0
      t[key] = function(...)
        depth = depth + 1; child[depth] = 0
        return finish(id, clock(), fn(...))
      end
    end
    local seen = {}
    local function wrapAll(t, label)
      if seen[t] then return end
      seen[t] = true
      local keys = {}
      for k, v in pairs(t) do if type(v) == "function" and type(k) == "string" then keys[#keys + 1] = k end end
      for _, k in ipairs(keys) do wrap(t, label, k) end
    end
    for _, f in ipairs(love.filesystem.getDirectoryItems("")) do
      local m = f:match("^(.+)%.lua$")
      if m and m ~= "main" and m ~= "conf" and m ~= "gamemain" and type(package.loaded[m]) == "table" then
        wrapAll(package.loaded[m], m)
      end
    end
    wrapAll(Hd.fx, "fx"); wrapAll(Hd.ui, "ui"); wrapAll(Hd.SH, "SH")
    local top = { draw = gDraw, update = gUpdate }
    wrap(top, "love", "draw"); wrap(top, "love", "update")
    gDraw, gUpdate = top.draw, top.update
  end
  if os.getenv("BENCH_ALLOC") then
    local depth, child = 0, {}
    local gc = collectgarbage
    local function finish(id, k0, ...)
      local d = gc("count") - k0
      allocSelf[id] = allocSelf[id] + d - child[depth]
      allocCalls[id] = allocCalls[id] + 1
      depth = depth - 1
      if depth > 0 then child[depth] = child[depth] + d end
      return ...
    end
    local function wrap(t, label, key)
      local fn = t[key]
      local id = #allocName + 1
      allocName[id], allocSelf[id], allocCalls[id] = label .. "." .. key, 0, 0
      t[key] = function(...)
        depth = depth + 1; child[depth] = 0
        return finish(id, gc("count"), fn(...))
      end
    end
    local seen = {}
    local function wrapAll(t, label)
      if seen[t] then return end
      seen[t] = true
      local keys = {}
      for k, v in pairs(t) do if type(v) == "function" and type(k) == "string" then keys[#keys + 1] = k end end
      for _, k in ipairs(keys) do wrap(t, label, k) end
    end
    for _, f in ipairs(love.filesystem.getDirectoryItems("")) do
      local m = f:match("^(.+)%.lua$")
      if m and m ~= "main" and m ~= "conf" and m ~= "gamemain" and type(package.loaded[m]) == "table" then
        wrapAll(package.loaded[m], m)
      end
    end
    wrapAll(Hd.fx, "fx"); wrapAll(Hd.ui, "ui"); wrapAll(Hd.SH, "SH")
    local top = { draw = gDraw, update = gUpdate }
    wrap(top, "love", "draw"); wrap(top, "love", "update")
    gDraw, gUpdate = top.draw, top.update
  end
  for _, S in ipairs(SCENES) do
    if not only or only:find(S[1], 1, true) or S[1]:find(only, 1, true) == 1 then   -- (a list of scenes, or a prefix: late_)
      lateBot = nil
      if PIXELS then fakeClock = 1000; love.math.setRandomSeed(1); math.randomseed(1) end
      local g = S[3]()
      local rows, restarts, peakA, peakB = {}, 0, 0, 0
      local lists, gcMs, gcN, gcMax = {}, 0, 0, 0
      local paceT, paceTicks, paceGaps = nil, {}, {}
      local tickSum, drawnPrev, drawnErr, drawnN, drawnBy = 0, nil, 0, 0, { 0, 0, 0, 0 }
      local hashes = {}
      local GC = os.getenv("BENCH_GC")             -- (on: the collector runs as in play, its time in the frames)
      collectgarbage("collect"); if not GC then collectgarbage("stop") end
      -- (sampled inside each frame's update and draw only: left running
      -- through present and the collections it hung the late scenes)
      local function profOn()
        prof.start(os.getenv("BENCH_PROFILE_MODE") or "li1", function(th, samples)
          local f = prof.dumpstack(th, "pF", 1); local l = prof.dumpstack(th, "pl", 1)
          byFn[f] = (byFn[f] or 0) + samples; byLine[l] = (byLine[l] or 0) + samples; total = total + samples
        end)
      end
      for f = 1, FRAMES + WARMUP do
        g = Hd.game()
        g.hp = math.max(g.hp or 0, g.stats and g.stats.hpMax or 100)
        if S[4] == "playing" and g.mode ~= "playing" then g = S[3](); restarts = restarts + 1 end
        if S[4] == "boss" and not g.boss then g = S[3](); restarts = restarts + 1 end
        if S[5] then S[5](g, f) end
        if S[4] == "late" then settle(g); g = Hd.game() end
        love.event.pump()
        local kb0 = collectgarbage("count")
        simT, simKB = 0, 0
        if prof and f > WARMUP then profOn() end
        curFrame = f
        if dumpOut and f == dumpFrame + 1 then
          love.filesystem.write("dump.txt", table.concat(dumpOut, string.char(10)))
          print("    dumped " .. #dumpOut .. " calls to " .. love.filesystem.getSaveDirectory() .. "/dump.txt")
        end
        local a = love.timer.getTime()
        local dt = HZ and 1 / HZ or 1 / 60
        if PACE then dt = paceT and (a - paceT) or 1 / 60; paceT = a end   -- (main.lua clamps it)
        ticks = 0
        gUpdate(dt)
        tickSum = tickSum + ticks
        if PACE and f > WARMUP then
          paceTicks[ticks] = (paceTicks[ticks] or 0) + 1
          local ms = math.floor(dt * 1000 + 0.5)
          paceGaps[ms] = (paceGaps[ms] or 0) + 1
        end
        local b = love.timer.getTime()
        love.graphics.origin(); love.graphics.clear(0, 0, 0, 1)
        drawnA = 1
        gDraw()
        if (PACE or HZ) and S[4] ~= "shop" then
          -- (where the picture is, in ticks; its move this frame against the
          -- frame's time, 120 ticks a second)
          local at = tickSum + drawnA
          if drawnPrev and f > WARMUP then
            local e = math.abs((at - drawnPrev) - math.min(dt, 0.1) * 120)
            drawnErr, drawnN = drawnErr + e, drawnN + 1
            local k = (e < 0.05 and 1) or (e < 0.25 and 2) or (e < 0.5 and 3) or 4
            drawnBy[k] = drawnBy[k] + 1
          end
          drawnPrev = at
        end
        if prof and f > WARMUP then prof.stop() end
        if PIXELS then
          fakeClock = fakeClock + 1 / 60
          if (f <= 6 or (f > WARMUP and f % 60 == 0)) and Hd.fx.worldCanvas then
            local id = Hd.fx.worldCanvas:newImageData()
            hashes[#hashes + 1] = love.data.encode("string", "hex", love.data.hash("md5", id:getString())):sub(1, 8)
            id:release()
          end
        end
        local st = love.graphics.getStats()
        local c = love.timer.getTime()
        love.graphics.present()
        local d = love.timer.getTime()
        if slowT and f > WARMUP then
          local slow = (d - a) * 1000 > slowT
          local into = slow and slowSum or fastSum
          if slow then slowFrames = slowFrames + 1 else fastFrames = fastFrames + 1 end
          for id = 1, #allocName do
            local v = frameT[id]
            if v > 0 then into[id] = into[id] + v; frameT[id] = 0 end
          end
        elseif slowT then
          for id = 1, #allocName do frameT[id] = 0 end
        end
        if d - a > 0.030 then
          print(string.format("    SPIKE frame %d: %.1f ms (update %.1f, draw %.1f); draws %d, calls %d; fish %d, bullets %d, particles %d, dying %d",
            f, (d - a) * 1000, (b - a) * 1000, (c - b) * 1000, st.drawcallsbatched or 0, st.drawcalls, #g.aliens, #g.bullets,
            #(Effects.particles or {}), #(Hd.fx.dying or {})))
        end
        if f > WARMUP then
          rows[#rows + 1] = { upd = b - a, sim = simT, draw = c - b, pres = d - c, total = d - a, dc = st.drawcalls,
            batched = st.drawcallsbatched or 0, tex = st.textureswitches or 0, cv = st.canvasswitches, sh = st.shaderswitches,
            kb = collectgarbage("count") - kb0, simkb = simKB }
        end
        if #g.aliens > peakA then peakA = #g.aliens end
        if #g.bullets > peakB then peakB = #g.bullets end
        if drawsBy and f == WARMUP then for k in pairs(drawsBy) do drawsBy[k] = 0 end end
        if f > WARMUP then
          drawFrames = drawFrames + 1
          countLists(lists, "state.", g, 1)
          countLists(lists, "Effects.", Effects, 0)
          countLists(lists, "fx.", Hd.fx, 0)
        end
        if f % 30 == 0 and not GC then
          local c0 = love.timer.getTime()
          collectgarbage("collect"); collectgarbage("stop")
          local ms = (love.timer.getTime() - c0) * 1000
          if f > WARMUP then gcMs, gcN, gcMax = gcMs + ms, gcN + 1, math.max(gcMax, ms) end
        end
      end
      collectgarbage("restart")
      local function stat(key, scale)
        local v = {}
        for i, r in ipairs(rows) do v[i] = r[key] * scale end
        table.sort(v)
        local s = 0; for _, x in ipairs(v) do s = s + x end
        return s / #v, v[math.floor(#v * 0.5)], v[math.floor(#v * 0.99)], v[#v]
      end
      print(string.format("[%s] %s (%s)  frames %d  peaks: fish %d, bullets %d  restarts %d", label, S[1], S[2], #rows, peakA, peakB, restarts))
      for _, k in ipairs({ "upd", "sim", "draw", "pres", "total" }) do
        local m, p50, p99, mx = stat(k, 1000)
        print(string.format("    %-6s ms  mean %6.3f  p50 %6.3f  p99 %6.3f  max %7.3f", k, m, p50, p99, mx))
      end
      for _, k in ipairs({ "dc", "batched", "tex", "cv", "sh" }) do
        local m, _, p99, mx = stat(k, 1)
        print(string.format("    %-8s mean %7.1f  p99 %6d  max %6d", k, m, p99, mx))
      end
      local m, _, p99, mx = stat("kb", 1)
      print(string.format("    garbage KB/frame  mean %6.1f  p99 %6.1f  max %6.1f", m, p99, mx))
      m, _, p99, mx = stat("simkb", 1)
      print(string.format("      of which sim    mean %6.1f  p99 %6.1f  max %6.1f", m, p99, mx))
      if PIXELS then print("    pixels: " .. table.concat(hashes, " ")) end
      if PACE then
        local parts = {}
        for k = 0, 30 do if paceTicks[k] then parts[#parts + 1] = string.format("%d ticks %d", k, paceTicks[k]) end end
        print("    pace: frames by sim ticks advanced: " .. table.concat(parts, ", "))
        parts = {}
        for k = 0, 200 do if paceGaps[k] then parts[#parts + 1] = string.format("%dms:%d", k, paceGaps[k]) end end
        print("    pace: frame intervals: " .. table.concat(parts, " "))
      end
      if drawnN > 0 then
        print(string.format("    drawn: off from the frame's time by %.3f ticks a frame (mean); frames off by < 0.05 %d, < 0.25 %d, < 0.5 %d, more %d",
          drawnErr / drawnN, drawnBy[1], drawnBy[2], drawnBy[3], drawnBy[4]))
      end
      if gcN > 0 then
        print(string.format("    full collect (30 frames' garbage, untimed)  mean %.2f ms  max %.2f ms", gcMs / gcN, gcMax))
      end
      local names = {}
      for k in pairs(lists) do names[#names + 1] = k end
      table.sort(names, function(x, y) return lists[x].peak > lists[y].peak end)
      local parts = {}
      for i = 1, math.min(16, #names) do
        local c = lists[names[i]]
        parts[#parts + 1] = string.format("%s %d/%.0f", names[i], c.peak, c.sum / #rows)
      end
      print("    lists (peak/mean): " .. table.concat(parts, ", "))
      g = Hd.game()
      print(string.format("    check: wave %d %s, kills %d, score %d, meat %d, level %d, fish %d, shots %d",
        g.wave or 0, tostring(g.mode), (g.run and g.run.kills) or 0, math.floor(g.score or 0), math.floor(g.meat or 0),
        g.level or 0, #(g.aliens or {}), #(g.bullets or {})))
    end
  end
  local match = os.getenv("BENCH_MATCH")
  local function shown(id)
    if not match then return true end
    for pat in match:gmatch("[^,]+") do if allocName[id]:find(pat) then return true end end
    return false
  end
  if slowT then
    local ids = {}
    for id = 1, #allocName do if shown(id) then ids[#ids + 1] = id end end
    local function per(sum, id, n) return sum[id] / math.max(1, n) * 1000 end
    -- (no slow frames, BENCH_SLOWT=1000: each function's own time a frame, most first)
    local function key(id)
      if slowFrames == 0 then return per(fastSum, id, fastFrames) end
      return per(slowSum, id, slowFrames) - per(fastSum, id, fastFrames)
    end
    table.sort(ids, function(x, y) return key(x) > key(y) end)
    print(string.format("own time a frame, ms: %d slow frames (> %g ms) against %d others; by how much more in the slow", slowFrames, slowT, fastFrames))
    for i = 1, match and #ids or math.min(60, #ids) do
      local id = ids[i]
      print(string.format("  slow %7.3f  others %7.3f  (+%6.3f)  %s", per(slowSum, id, slowFrames), per(fastSum, id, fastFrames),
        per(slowSum, id, slowFrames) - per(fastSum, id, fastFrames), allocName[id]))
    end
  end
  if os.getenv("BENCH_ALLOC") then
    local frames = FRAMES + WARMUP
    local ids = {}
    for id = 1, #allocName do if allocSelf[id] > 0 and shown(id) then ids[#ids + 1] = id end end
    table.sort(ids, function(x, y) return allocSelf[x] > allocSelf[y] end)
    local tot = 0
    for _, id in ipairs(ids) do tot = tot + allocSelf[id] end
    print(string.format("garbage by function, its own (KB a frame; %.1f KB a frame in all)", tot / frames))
    for i = 1, match and #ids or math.min(40, #ids) do
      local id = ids[i]
      print(string.format("  %7.2f KB  %8.1f calls  %s", allocSelf[id] / frames, allocCalls[id] / frames, allocName[id]))
    end
  end
  if drawsBy then
    local arr, tot = {}, 0
    for k, v in pairs(drawsBy) do arr[#arr + 1] = { k, v }; tot = tot + v end
    table.sort(arr, function(x, y) return x[2] > y[2] end)
    print(string.format("draws a frame by the line that asked, and the draw calls each flushed (%.0f a frame in all)", tot / math.max(1, drawFrames)))
    for i = 1, math.min(60, #arr) do print(string.format("  %8.1f  %s", arr[i][2] / math.max(1, drawFrames), arr[i][1])) end
  end
  if prof then
    local function top(t, n, title)
      local arr = {}
      for k, v in pairs(t) do arr[#arr + 1] = { k, v } end
      table.sort(arr, function(x, y) return x[2] > y[2] end)
      print(title .. " (" .. total .. " samples)")
      for i = 1, math.min(n, #arr) do print(string.format("  %5.1f%%  %s", arr[i][2] / total * 100, arr[i][1])) end
    end
    top(byFn, 40, "by function")
    top(byLine, 40, "by line")
  end
end

function love.load()
  local ok, err = xpcall(run, debug.traceback)
  if not ok then print("BENCH ERROR: " .. tostring(err)) end
  love.event.quit(ok and 0 or 2)
end
function love.errorhandler(msg) print("ERROR: " .. tostring(msg)); print(debug.traceback()); return nil end
