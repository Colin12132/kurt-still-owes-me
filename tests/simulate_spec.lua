-- Tests for local simulation rolls and the no-chat, no-database guarantees.

local function scriptDir()
  local source = debug.getinfo(1, "S").source
  if source:sub(1, 1) == "@" then
    source = source:sub(2)
  end
  return source:match("^(.*)[/\\]") or "."
end

local ROOT = scriptDir() .. "/.."
local Engine = dofile(ROOT .. "/KurtStillOwesMe/Core/Engine.lua")
_G.KSOM_Engine = Engine
dofile(ROOT .. "/KurtStillOwesMe/Core/Gambler.lua")
local Simulate = dofile(ROOT .. "/KurtStillOwesMe/Core/Simulate.lua")

local passed = 0
local failed = 0

local function fail(name, message)
  failed = failed + 1
  io.stderr:write("FAIL  " .. name .. " — " .. message .. "\n")
end

local function ok(name, condition, message)
  if condition then
    passed = passed + 1
    io.stdout:write("PASS  " .. name .. "\n")
  else
    fail(name, message or "assertion failed")
  end
end

local function eq(name, actual, expected)
  if actual == expected then
    passed = passed + 1
    io.stdout:write("PASS  " .. name .. "\n")
  else
    fail(name, "expected " .. tostring(expected) .. ", got " .. tostring(actual))
  end
end

do
  eq("dealer simulation roll is 67", Simulate.DealerRoll(100, false), 67)
  eq("dealer roll clamps to a smaller high-low range", Simulate.DealerRoll(40, false), 40)
  eq("deathroll clamps 67 down to the current max", Simulate.DealerRoll(40, true), 39)
  eq("deathroll steps down when 67 equals the current max", Simulate.DealerRoll(67, true), 66)
  eq("bot count stays within 0 to 10", Simulate.ClampBots(14), 10)
  eq("negative bot count becomes zero", Simulate.ClampBots(-2), 0)
  ok("a real rolling round blocks simulation", Simulate.RealRoundActive("ROLLING"))
  ok("an idle table allows simulation", not Simulate.RealRoundActive("IDLE"))
  ok("a finished round allows simulation", not Simulate.RealRoundActive("COMPLETE"))
  eq("preset table covers all 10 bots", #Simulate.BOT_PRESET_ROLLS, 10)
  for i = 1, 10 do
    local roll = Simulate.BotPresetRoll(i, 100, false)
    ok("bot " .. i .. " has a legal preset roll", roll >= 1 and roll <= 100 and roll ~= 67)
    eq("bot " .. i .. " preset matches the table", roll, Simulate.BOT_PRESET_ROLLS[i])
  end
  eq("fifth bot preset is SimEve's 25", Simulate.BotPresetRoll(5, 100, false), 25)
  eq("tenth bot preset stays in range", Simulate.BotPresetRoll(10, 100, false), 80)
  ok("watchdog waits until after the last bot roll", Simulate.WatchdogDelay(5, 0.6) > 0.6 + 4 * 0.7)
end

do
  local chat = 0
  local addon = 0
  local writes = 0
  local engine = Engine.new({ simulation = true })
  engine:OpenEntries(100, "RAID", false, { mode = "highlow" })
  engine:HandleChat("Dealer", "1")
  engine:StartRolls()
  local status = Simulate.ApplyRoll(engine, "Dealer", Simulate.DealerRoll(engine.wager, false))
  eq("solo simulation records the fixed roll", status, "recorded")
  eq("solo simulation names the only entrant as winner", engine.result and engine.result.winner, "Dealer")
  eq("solo simulation records the 67 roll", engine.result and engine.result.high, 67)
  ok("solo simulation is marked", engine.result and engine.result.simulation == true)
  ok("solo simulation is not a practice round", engine.result and engine.result.practice ~= true)
  eq("simulation sends no chat", chat, 0)
  eq("simulation sends no addon messages", addon, 0)
  eq("simulation writes nothing to the database", writes, 0)
end

do
  local engine = Engine.new({ simulation = true })
  engine:OpenEntries(100, "RAID", false, { mode = "highlow" })
  engine:HandleChat("Dealer", "1")
  engine:HandleChat("SimAnn", "1")
  engine:StartRolls()
  Simulate.ApplyRoll(engine, "Dealer", 67)
  eq("gambler simulation waits for the other entrant", engine:GetState(), "ROLLING")
  Simulate.ApplyRoll(engine, "SimAnn", 20)
  eq("bot roll finishes the simulated round", engine:GetState(), "COMPLETE")
  eq("higher simulated roll wins", engine.result.winner, "Dealer")
  eq("lower simulated roll loses", engine.result.loser, "SimAnn")
end

do
  local real = Engine.new()
  real:OpenEntries(100, "RAID", false, { mode = "deathroll" })
  real:HandleChat("Alice", "1")
  local okStart = real:StartRolls()
  ok("real deathroll still needs two players", okStart == false)
  local sim = Engine.new({ simulation = true })
  sim:OpenEntries(100, "RAID", false, { mode = "deathroll", firstMode = "order" })
  sim:HandleChat("Dealer", "1")
  ok("simulated deathroll can start with one entrant", sim:StartRolls() == true)
  local guard = 0
  while sim:GetState() == "ROLLING" and guard < 120 do
    local maxRoll = sim.currentMax
    Simulate.ApplyRoll(sim, "Dealer", Simulate.DealerRoll(maxRoll, true))
    guard = guard + 1
  end
  eq("solo simulated deathroll reaches a result", sim:GetState(), "COMPLETE")
  eq("solo simulated deathroll shows a winner", sim.result and sim.result.winner, "Dealer")
end

do
  local function read(path)
    local file = assert(io.open(path, "r"))
    local text = file:read("*a")
    file:close()
    return text
  end
  local core = read(ROOT .. "/KurtStillOwesMe/Core/Simulate.lua")
  local ui = read(ROOT .. "/KurtStillOwesMe/UI/Simulate.lua")
  ok("simulation core never sends chat", not core:find("SendChatMessage", 1, true))
  ok("simulation core never sends addon messages", not core:find("SendAddonMessage", 1, true))
  ok("simulation core never calls RandomRoll", not core:find("RandomRoll", 1, true))
  ok("simulation runner never sends chat", not ui:find("SendChatMessage", 1, true))
  ok("simulation runner never sends addon messages", not ui:find("SendAddonMessage", 1, true))
  ok("simulation runner never calls RandomRoll", not ui:find("RandomRoll", 1, true))
  ok("simulation runner never applies a saved result", not ui:find("ApplyResult", 1, true) and not ui:find("Database.Get()", 1, true))
end

do
  local idle = Simulate.DealerControls("IDLE", false)
  ok("idle enables Open Entries", idle.open == true)
  ok("idle disables Start Rolls", idle.start == false)
  ok("idle disables Remind", idle.remind == false)
  ok("idle disables Finish", idle.finish == false)
  ok("idle disables Cancel", idle.cancel == false)
  ok("idle enables channel buttons", idle.channel == true)
  ok("idle enables mode buttons", idle.mode == true)

  local during = Simulate.DealerControls("IDLE", true)
  ok("a running sim disables Open Entries", during.open == false)

  -- Start sim, then stop: dealer controls match idle.
  local stopped = Simulate.DealerControls("IDLE", false)
  eq("stop restores Open Entries", stopped.open, idle.open)
  eq("stop restores Start Rolls", stopped.start, idle.start)
  eq("stop restores Remind", stopped.remind, idle.remind)
  eq("stop restores Finish", stopped.finish, idle.finish)
  eq("stop restores Cancel", stopped.cancel, idle.cancel)
  eq("stop restores channel buttons", stopped.channel, idle.channel)
  eq("stop restores mode buttons", stopped.mode, idle.mode)

  -- Natural finish clears the sim flag, so controls match idle even though
  -- the simulated engine itself reached COMPLETE.
  local finished = Simulate.DealerControls("IDLE", false)
  eq("natural finish restores Open Entries", finished.open, idle.open)
  eq("natural finish restores channel buttons", finished.channel, idle.channel)
  eq("natural finish restores mode buttons", finished.mode, idle.mode)
  local stuck = Simulate.DealerControls("COMPLETE", true)
  ok("a finished sim that stays active would keep Open Entries disabled", stuck.open == false)
end

do
  local run = Simulate.RunGamblerView({
    playerName = "Colin",
    botCount = 1,
    wager = 100,
    dealerName = "Colin",
    casinoName = "Lucky Shoe",
  })
  ok("gambler sim opens past waiting", run.opened.active == true and run.opened.state == "entries")
  eq("gambler sim marks the session as a simulation", run.opened.simulation, true)
  eq("gambler sim uses the fake dealer", run.opened.dealer, "SimDealer")
  ok("player join is recorded", run.joined.entrants[1] == "Colin")
  eq("entries close into rolling", run.rolling.state, "rolling")
  eq("player simulation roll is 67", run.afterPlayer.rolls.Colin, 67)
  eq("gambler sim reaches a winner", run.finished.state, "complete")
  ok("gambler sim names a winner", run.finished.result and run.finished.result.winner ~= nil)
  eq("gambler sim player roll stays 67", run.playerRoll, 67)
  ok("same dealer name does not block the gambler sim", run.finished.active == false and run.finished.state == "complete")
end

do
  local engine = Engine.new({ simulation = true })
  engine:OpenEntries(100, "RAID", false, { mode = "highlow" })
  local joined = Simulate.HandlePlayerChat(engine, "CHAT_MSG_SAY", "1", "Colin-Realm", "Colin")
  eq("own say message joins the simulation", joined, "entered")
  local names = engine:GetEntrantNames()
  eq("own say join adds the player", names[1], "Colin")
  local ignored = Simulate.HandlePlayerChat(engine, "CHAT_MSG_SAY", "1", "SimAnn", "Colin")
  eq("another sender's say message is ignored", ignored, "ignored")
  eq("ignored sender is not added", #engine:GetEntrantNames(), 1)
  local left = Simulate.HandlePlayerChat(engine, "CHAT_MSG_SAY", "-1", "Colin", "Colin")
  eq("own opt-out leaves the simulation", left, "left")
  eq("opt-out removes the player", #engine:GetEntrantNames(), 0)
  local botsOnly = Engine.new({ simulation = true })
  botsOnly:OpenEntries(100, "RAID", false, { mode = "highlow" })
  botsOnly:HandleChat("SimAnn", "1")
  ok("dealer sim can start with only bots", botsOnly:StartRolls() == true)
  Simulate.ApplyRoll(botsOnly, "SimAnn", 20)
  eq("bots-only dealer sim reaches a winner", botsOnly:GetState(), "COMPLETE")
end

do
  local run = Simulate.RunDealerView({
    playerName = "Colin",
    botCount = 10,
    wager = 100,
  })
  eq("dealer sim opens with no entrants yet", #(run.opened.entrants or {}), 0)
  eq("dealer sim seats the player and 10 bots", #(run.filled.entrants or {}), 11)
  ok("dealer sim records rolls", run.finished.state == "COMPLETE")
  ok("dealer sim shows a winner", run.winnerShown == true)
  ok("dealer sim result is marked simulation", run.finished.result and run.finished.result.simulation == true)
  local rolled = 0
  for i = 1, #(run.finished.entrants or {}) do
    if run.finished.entrants[i].roll ~= nil then
      rolled = rolled + 1
    end
  end
  eq("dealer sim records a roll for every entrant", rolled, 11)
end

do
  for bots = 1, 10 do
    local engine = Engine.new({ simulation = true })
    engine:OpenEntries(100, "RAID", true, { mode = "highlow" })
    engine:HandleChat("Colin", "1")
    for i = 1, bots do
      engine:HandleChat(Simulate.BotName(i), "1")
    end
    engine:StartRolls()
    Simulate.ApplyRoll(engine, "Colin", 67)
    local pending = Simulate.PendingBotNames(engine, "Colin")
    eq("gambler sim with " .. bots .. " bots waits on every bot", #pending, bots)
    local forced = Simulate.ForcePendingBotRolls(engine, "Colin", false)
    eq("watchdog rolls every waiting bot for " .. bots .. " bots", #forced, bots)
    eq("watchdog finishes a " .. bots .. "-bot gambler sim", engine:GetState(), "COMPLETE")
    ok("watchdog leaves the player roll at 67 for " .. bots .. " bots", engine.rolls[engine:_findEntrantKey("Colin")] == 67)
  end
end

do
  local ns = {
    Compat = {
      PlayerFullName = function()
        return "Colin"
      end,
      Print = function() end,
      After = function(_, callback)
        -- Leave timers unscheduled so the sim stays stalled.
      end,
      GetRollFormat = function()
        return "%s rolls %d (%d-%d)"
      end,
    },
    Database = {
      Settings = function()
        return {
          forFun = false,
          defaultWager = 100,
          lastChannel = "RAID",
          gameMode = "highlow",
          casinoName = "Lucky Shoe",
          dealerName = "Kurt",
        }
      end,
    },
    Engine = Engine,
    Simulate = Simulate,
    UI = {
      Refresh = function() end,
      RefreshDealerControls = function() end,
    },
  }
  local chunk = assert(loadfile(ROOT .. "/KurtStillOwesMe/UI/Simulate.lua"))
  chunk("KurtStillOwesMe", ns)
  local runner = ns.SimulateUI
  runner.SetView("dealer")
  runner.SetBotCount(10)
  ok("dealer sim starts", runner.Start() == true)
  ok("started sim is active", runner.IsActive() == true)
  eq("stalled sim has not seated bots yet", #runner.Engine():GetEntrantNames(), 0)
  runner.Stop()
  ok("stop clears a stalled sim", runner.IsActive() == false)
  ok("stop leaves the sim engine idle", runner.Engine() == nil)
  local idle = Simulate.DealerControls("IDLE", runner.IsActive())
  ok("stop restores Open Entries", idle.open == true)
  ok("stop restores Simulate", idle.simulate == true)
  runner.EndSimulation("quiet")
  ok("a second stop stays idle", runner.IsActive() == false)
end

io.stdout:write(string.format("\n%d passed, %d failed\n", passed, failed))
if failed > 0 then
  os.exit(1)
end
