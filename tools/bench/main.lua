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
  local Game = require("game")
  local origUpdate, simT, simKB = Game.update, 0, 0
  Game.update = function(self, dt, input)
    local k0 = collectgarbage("count")
    local s0 = love.timer.getTime(); origUpdate(self, dt, input); simT = simT + love.timer.getTime() - s0
    simKB = simKB + collectgarbage("count") - k0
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
    if not only or only:find(S[1], 1, true) then
      local g = S[3]()
      local rows, restarts, peakA, peakB = {}, 0, 0, 0
      local GC = os.getenv("BENCH_GC")             -- (on: the collector runs as in play, its time in the frames)
      collectgarbage("collect"); if not GC then collectgarbage("stop") end
      if prof then
        prof.start("li1", function(th, samples)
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
        love.event.pump()
        local kb0 = collectgarbage("count")
        simT, simKB = 0, 0
        local a = love.timer.getTime()
        gUpdate(1 / 60)
        local b = love.timer.getTime()
        love.graphics.origin(); love.graphics.clear(0, 0, 0, 1)
        gDraw()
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
        if f % 30 == 0 and not GC then collectgarbage("collect"); collectgarbage("stop") end
      end
      if prof then prof.stop() end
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
    table.sort(ids, function(x, y)
      return per(slowSum, x, slowFrames) - per(fastSum, x, fastFrames) > per(slowSum, y, slowFrames) - per(fastSum, y, fastFrames)
    end)
    print(string.format("own time a frame, ms: %d slow frames (> %g ms) against %d others; by how much more in the slow", slowFrames, slowT, fastFrames))
    for i = 1, match and #ids or math.min(30, #ids) do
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
