-- Automated tests for the deathroll state machine.
-- Run from the repository root: lua tests/deathroll_spec.lua

local function scriptDir()
  local source = debug.getinfo(1, "S").source
  if source:sub(1, 1) == "@" then
    source = source:sub(2)
  end
  return source:match("^(.*)[/\\]") or "."
end

local ROOT = scriptDir() .. "/.."
local Engine = dofile(ROOT .. "/KurtStillOwesMe/Core/Engine.lua")
local Stats = dofile(ROOT .. "/KurtStillOwesMe/Core/Stats.lua")
local Debts = dofile(ROOT .. "/KurtStillOwesMe/Core/Debts.lua")
_G.KSOM_Engine = Engine
local Announcer = dofile(ROOT .. "/KurtStillOwesMe/Core/Announcer.lua")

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

local function rollMsg(name, roll, minRoll, maxRoll)
  return string.format("%s rolls %d (%d-%d)", name, roll, minRoll, maxRoll)
end

local function newEngine(flip)
  return Engine.new({
    random = function()
      return flip or 1
    end,
  })
end

local function openDeathroll(engine, wager, forFun, startRoll, firstMode)
  return engine:OpenEntries(wager or 10000, "RAID", forFun, {
    mode = "deathroll",
    startRoll = startRoll,
    firstMode = firstMode or "order",
  })
end

do
  eq("deathroll mode normalizes", Engine.NormalizeMode("Deathroll"), "deathroll")
  eq("unknown mode falls back to high-low", Engine.NormalizeMode("poker"), "highlow")
  eq("empty starting roll uses the wager", Engine.ParseDeathrollStart("", 5000), 5000)
  eq("zero starting roll uses the wager", Engine.ParseDeathrollStart(0, 5000), 5000)
  eq("separate starting roll is kept", Engine.ParseDeathrollStart(2500, 5000), 2500)
  local tooHigh = Engine.ParseDeathrollStart(1000001, 5000)
  ok("starting roll above the cap is rejected", tooHigh == nil)
end

do
  local engine = newEngine()
  ok("deathroll can open", openDeathroll(engine, 10000))
  eq("opened mode is deathroll", engine.mode, "deathroll")
  eq("first two typed 1s sit", engine:HandleChat("Alice", "1"), "entered")
  eq("second player sits", engine:HandleChat("Bob", "1"), "entered")
  eq("third player is turned away", engine:HandleChat("Cara", "1"), "full")
  eq("duplicate sit is still a duplicate", engine:HandleChat("Alice", "1"), "duplicate")
  local started, startErr = engine:StartRolls()
  ok("deathroll starts with two players", started == true, startErr)
  eq("entry order makes Alice first", engine:GetSnapshot().firstPlayer, "Alice")
  eq("first required range is the wager", engine.currentMax, 10000)
  eq("remind pending is the current player", engine:GetPendingRollers()[1], "Alice")
end

do
  local engine = newEngine(2)
  openDeathroll(engine, 10000, false, nil, "coin")
  engine:HandleChat("Alice", "1")
  engine:HandleChat("Bob", "1")
  engine:StartRolls()
  eq("coin flip can pick the second entrant", engine:GetSnapshot().firstPlayer, "Bob")
end

do
  local engine = newEngine()
  openDeathroll(engine, 10000, false, 2500, "order")
  engine:HandleChat("Alice", "1")
  engine:HandleChat("Bob", "1")
  engine:StartRolls()
  eq("separate starting roll is used", engine.currentMax, 2500)
  eq("wrong first range is rejected", engine:HandleRollMessage(rollMsg("Alice", 100, 1, 10000)), "wrong_range")
  eq("wrong turn is rejected", engine:HandleRollMessage(rollMsg("Bob", 100, 1, 2500)), "wrong_turn")
  eq("outsider roll is ignored as a non-entrant", engine:HandleRollMessage(rollMsg("Cara", 100, 1, 2500)), "non_entrant")
  eq("valid first roll is recorded", engine:HandleRollMessage(rollMsg("Alice", 800, 1, 2500)), "recorded")
  eq("next range is the previous result", engine.currentMax, 800)
  eq("turn passes to Bob", engine:GetSnapshot().currentTurn, "Bob")
  eq("Bob must roll the new range", engine:HandleRollMessage(rollMsg("Bob", 12, 1, 800)), "recorded")
  eq("Alice is up again", engine:GetSnapshot().currentTurn, "Alice")
  eq("rolling 1 ends the game", engine:HandleRollMessage(rollMsg("Alice", 1, 1, 12)), "recorded")
  eq("deathroll is complete", engine:GetState(), Engine.STATE.COMPLETE)
  eq("player who rolled 1 loses", engine.result.loser, "Alice")
  eq("the other player wins", engine.result.winner, "Bob")
  eq("loser owes the wager", engine.result.payout, 10000)
  ok("result is marked deathroll", engine.result.deathroll == true)
end

do
  local engine = newEngine()
  openDeathroll(engine, 10000, true, nil, "order")
  engine:HandleChat("Alice", "1")
  engine:HandleChat("Bob", "1")
  engine:StartRolls()
  engine:HandleRollMessage(rollMsg("Alice", 1, 1, 10000))
  eq("for fun deathroll pays no gold", engine.result.payout, 0)
  ok("for fun deathroll stays for fun", engine.result.forFun == true)
  ok("for fun deathroll creates no debt", Debts.CreateFromResult(engine.result, { time = 1 }, "debt-1") == nil)
end

do
  local engine = newEngine()
  openDeathroll(engine, 10000, false, nil, "order")
  engine:HandleChat("Alice", "1")
  local started, err = engine:StartRolls()
  ok("deathroll cannot start with one player", started == false)
  ok("start error mentions two players", type(err) == "string" and err:find("2", 1, true) ~= nil)
end

do
  local engine = newEngine()
  openDeathroll(engine, 10000, false, nil, "order")
  engine:HandleChat("Alice", "1")
  engine:HandleChat("Bob", "1")
  engine:StartRolls()
  engine:HandleRollMessage(rollMsg("Alice", 50, 1, 10000))
  eq("leaving mid-game forfeits", engine:HandleChat("Bob", "-1"), "forfeit")
  eq("forfeit completes the game", engine:GetState(), Engine.STATE.COMPLETE)
  eq("player who left loses", engine.result.loser, "Bob")
  eq("remaining player wins", engine.result.winner, "Alice")
  ok("forfeit is marked", engine.result.forfeit == true)
  local debt = Debts.CreateFromResult(engine.result, { time = 10, date = "2026-12-31" }, "debt-1")
  ok("gold deathroll forfeit creates a debt", debt ~= nil)
  eq("debt amount is the wager", debt.amount, 10000)
end

do
  local engine = newEngine()
  openDeathroll(engine, 10000, false, nil, "order")
  engine:HandleChat("Alice", "1")
  engine:HandleChat("Bob", "1")
  engine:StartRolls()
  ok("cancel works mid deathroll", engine:Cancel())
  eq("cancel returns to idle", engine:GetState(), Engine.STATE.IDLE)
  ok("finish is refused during deathroll", select(1, newEngine():Finish()) == false)
end

do
  local engine = newEngine()
  openDeathroll(engine, 10000, false, nil, "order")
  engine:HandleChat("Alice", "1")
  engine:HandleChat("Bob", "1")
  local finishOk, finishErr = engine:Finish()
  ok("finish before rolls is refused", finishOk == false)
  engine:StartRolls()
  finishOk, finishErr = engine:Finish()
  ok("finish during deathroll is refused", finishOk == false)
  ok("finish error is a string", type(finishErr) == "string")
end

do
  local players = {}
  Stats.ApplyResult(players, {
    deathroll = true,
    winner = "Alice",
    loser = "Bob",
    payout = 10000,
  })
  eq("deathroll win is counted", players.Alice.deathWins, 1)
  eq("deathroll loss is counted", players.Bob.deathLosses, 1)
  eq("gold deathroll still counts a gold win", players.Alice.wins, 1)
  local history = Stats.HistoryEntry({
    deathroll = true,
    winner = "Alice",
    loser = "Bob",
    payout = 10000,
    wager = 10000,
  }, { time = 1, date = "2026-12-31" })
  eq("history labels deathroll", Stats.HistoryLabel(history), "Deathroll")
end

do
  Announcer.ResetFlavorMemory()
  local engine = newEngine()
  openDeathroll(engine, 10000, false, nil, "order")
  engine:HandleChat("Alice", "1")
  engine:HandleChat("Bob", "1")
  local openLine = Announcer.BuildOpenMessage(10000, false, false, nil, "deathroll")
  ok("open line stays under the chat limit", #openLine <= 255)
  ok("open line says deathroll", openLine:find("Deathroll", 1, true) ~= nil)
  engine:StartRolls()
  local startLine = Announcer.BuildDeathrollStartMessage(engine, false)
  ok("start line stays under the chat limit", #startLine <= 255)
  ok("start line names the first player", startLine:find("Alice", 1, true) ~= nil)
  engine:HandleRollMessage(rollMsg("Alice", 4321, 1, 10000))
  local stepLine = Announcer.BuildDeathrollStepMessage(engine, "Alice", 4321, false)
  ok("step line stays under the chat limit", #stepLine <= 255)
  ok("step line asks for the next range", stepLine:find("/roll 4321", 1, true) ~= nil)
  engine:HandleRollMessage(rollMsg("Bob", 1, 1, 4321))
  local resultLine = Announcer.BuildResultMessage(engine.result, false)
  ok("result line stays under the chat limit", #resultLine <= 255)
  ok("result line says the loser owes gold", resultLine:find("owes", 1, true) ~= nil)
end

io.stdout:write(string.format("\n%d passed, %d failed\n", passed, failed))
if failed > 0 then
  os.exit(1)
end
