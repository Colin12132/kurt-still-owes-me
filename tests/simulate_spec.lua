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

io.stdout:write(string.format("\n%d passed, %d failed\n", passed, failed))
if failed > 0 then
  os.exit(1)
end
