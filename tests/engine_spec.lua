-- Automated tests for Kurt Still Owes Me engine.
-- Run from the repository root: lua tests/engine_spec.lua

local function scriptDir()
  local source = debug.getinfo(1, "S").source
  if source:sub(1, 1) == "@" then
    source = source:sub(2)
  end
  return source:match("^(.*)[/\\]") or "."
end

local ROOT = scriptDir() .. "/.."
local Engine = dofile(ROOT .. "/KurtStillOwesMe/Core/Engine.lua")

local passed = 0
local failed = 0
local failures = {}

local function fail(name, message)
  failed = failed + 1
  failures[#failures + 1] = name .. ": " .. message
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

local function newEngine(format)
  return Engine.new({ rollFormat = format or Engine.DEFAULT_ROLL_FORMAT })
end

local function rollMsg(name, roll, minRoll, maxRoll, format)
  format = format or Engine.DEFAULT_ROLL_FORMAT
  -- Only used for the default sequential English format in helpers.
  if format == Engine.DEFAULT_ROLL_FORMAT then
    return string.format("%s rolls %d (%d-%d)", name, roll, minRoll, maxRoll)
  end
  error("rollMsg helper expects the default English format")
end

local function enter(engine, names)
  for i = 1, #names do
    engine:HandleChat(names[i], "1")
  end
end

local function startRound(engine, wager, names)
  wager = wager or 10000
  names = names or { "Alice", "Bob" }
  assert(engine:OpenEntries(wager, "RAID"))
  enter(engine, names)
  assert(engine:StartRolls())
end

-- Happy path -----------------------------------------------------------------

do
  local engine = newEngine()
  startRound(engine, 10000, { "Alice", "Bob" })
  eq("happy path records Alice", engine:HandleRollMessage(rollMsg("Alice", 9000, 1, 10000)), "recorded")
  eq("happy path state still rolling", engine:GetState(), "ROLLING")
  eq("happy path records Bob", engine:HandleRollMessage(rollMsg("Bob", 4000, 1, 10000)), "recorded")
  eq("happy path completes", engine:GetState(), "COMPLETE")
  eq("happy path winner", engine.winner, "Alice")
  eq("happy path loser", engine.loser, "Bob")
  eq("happy path payout", engine.payout, 5000)
  eq("happy path high", engine.highValue, 9000)
  eq("happy path low", engine.lowValue, 4000)
  ok("happy path is not a push", engine.push == false)
end

-- Entries --------------------------------------------------------------------

do
  local engine = newEngine()
  engine:OpenEntries(10000, "PARTY")
  eq("trimmed 1 enters", engine:HandleChat("Alice", "  1  "), "entered")
  eq("duplicate 1 ignored", engine:HandleChat("Alice", "1"), "duplicate")
  eq("one entrant after duplicate", #engine:GetEntrantNames(), 1)
  eq("opt-in Bob", engine:HandleChat("Bob", "1"), "entered")
  eq("-1 removes entrant", engine:HandleChat("Alice", " -1 "), "left")
  eq("Alice removed", #engine:GetEntrantNames(), 1)
  eq("-1 by non-entrant ignored", engine:HandleChat("Carol", "-1"), "ignored")
  eq("still one entrant", engine:GetEntrantNames()[1], "Bob")
  eq("unrelated chat ignored", engine:HandleChat("Bob", "hello"), "ignored")
end

-- Cross-realm names ----------------------------------------------------------

do
  local engine = newEngine()
  engine:OpenEntries(10000, "RAID")
  eq("cross-realm name enters", engine:HandleChat("Mira-Proudmoore", "1"), "entered")
  eq("same short name different realm enters", engine:HandleChat("Mira-Stormrage", "1"), "entered")
  eq("display keeps realm", engine:GetEntrantNames()[1], "Mira-Proudmoore")
  engine:HandleChat("LocalHero", "1")
  engine:StartRolls()
  eq(
    "ambiguous short roll name is ignored",
    engine:HandleRollMessage(rollMsg("Mira", 100, 1, 10000)),
    "non_entrant"
  )
  eq(
    "qualified cross-realm roll matches",
    engine:RecordRoll("Mira-Proudmoore", 8000, 1, 10000),
    "recorded"
  )
  eq(
    "unique short name matches stored full name",
    engine:RecordRoll("LocalHero", 2000, 1, 10000),
    "recorded"
  )
end

do
  local engine = newEngine()
  startRound(engine, 10000, { "Kael-Area52", "Jaina" })
  eq(
    "roll without realm matches unique cross-realm entrant",
    engine:HandleRollMessage(rollMsg("Kael", 7000, 1, 10000)),
    "recorded"
  )
  eq(
    "same-realm short name matches",
    engine:HandleRollMessage(rollMsg("Jaina", 3000, 1, 10000)),
    "recorded"
  )
  eq("cross-realm unique match completes", engine:GetState(), "COMPLETE")
  eq("cross-realm winner", engine.winner, "Kael-Area52")
  eq("cross-realm payout", engine.payout, 4000)
end

-- Roll parsing ---------------------------------------------------------------

do
  local name, roll, minRoll, maxRoll = Engine.ParseRollMessage("Alice rolls 9000 (1-10000)")
  eq("enUS parse name", name, "Alice")
  eq("enUS parse roll", roll, 9000)
  eq("enUS parse min", minRoll, 1)
  eq("enUS parse max", maxRoll, 10000)
end

do
  local de = "%1$s würfelt. Ergebnis: %2$d (%3$d-%4$d)"
  local name, roll, minRoll, maxRoll = Engine.ParseRollMessage("Bob würfelt. Ergebnis: 42 (1-100)", de)
  eq("deDE parse name", name, "Bob")
  eq("deDE parse roll", roll, 42)
  eq("deDE parse min", minRoll, 1)
  eq("deDE parse max", maxRoll, 100)
end

do
  local zh = "%s掷出%d（%d-%d）"
  local name, roll, minRoll, maxRoll = Engine.ParseRollMessage("陈掷出77（1-10000）", zh)
  eq("zhCN parse name", name, "陈")
  eq("zhCN parse roll", roll, 77)
  eq("zhCN parse max", maxRoll, 10000)
end

do
  local engine = newEngine()
  startRound(engine, 10000, { "Alice", "Bob" })
  eq("first roll recorded", engine:HandleRollMessage(rollMsg("Alice", 1234, 1, 10000)), "recorded")
  eq("duplicate roll ignored", engine:HandleRollMessage(rollMsg("Alice", 9999, 1, 10000)), "duplicate")
  eq("original roll kept", engine.rolls[Engine.NameKey("Alice")], 1234)
  eq("wrong range ignored", engine:HandleRollMessage(rollMsg("Bob", 50, 1, 100)), "wrong_range")
  eq("non-entrant roll ignored", engine:HandleRollMessage(rollMsg("Carol", 10, 1, 10000)), "non_entrant")
  eq("still rolling after ignored rolls", engine:GetState(), "ROLLING")
  eq("Bob still pending", engine:GetPendingRollers()[1], "Bob")
end

-- Tie-breakers ---------------------------------------------------------------

do
  local engine = newEngine()
  startRound(engine, 10000, { "Alice", "Bob", "Cara" })
  engine:HandleRollMessage(rollMsg("Alice", 9000, 1, 10000))
  engine:HandleRollMessage(rollMsg("Bob", 9000, 1, 10000))
  engine:HandleRollMessage(rollMsg("Cara", 4000, 1, 10000))
  eq("high tie enters tiebreaker", engine:GetState(), "TIEBREAKER")
  eq("unique low already decided", engine.loser, "Cara")
  local pending = engine:GetPendingRollers()
  eq("high tie pending count", #pending, 2)
  eq("unique low does not re-roll", engine:RecordRoll("Cara", 1, 1, 10000), "not_in_tiebreak")
  engine:HandleRollMessage(rollMsg("Alice", 100, 1, 10000))
  engine:HandleRollMessage(rollMsg("Bob", 8000, 1, 10000))
  eq("high tie resolved", engine:GetState(), "COMPLETE")
  eq("high tie winner", engine.winner, "Bob")
  eq("high tie loser", engine.loser, "Cara")
  eq("high tie uses original spread", engine.payout, 5000)
end

do
  local engine = newEngine()
  startRound(engine, 10000, { "Alice", "Bob", "Cara" })
  engine:HandleRollMessage(rollMsg("Alice", 9000, 1, 10000))
  engine:HandleRollMessage(rollMsg("Bob", 2000, 1, 10000))
  engine:HandleRollMessage(rollMsg("Cara", 2000, 1, 10000))
  eq("low tie enters tiebreaker", engine:GetState(), "TIEBREAKER")
  eq("unique high already decided", engine.winner, "Alice")
  engine:HandleRollMessage(rollMsg("Bob", 500, 1, 10000))
  engine:HandleRollMessage(rollMsg("Cara", 50, 1, 10000))
  eq("low tie resolved", engine:GetState(), "COMPLETE")
  eq("low tie winner", engine.winner, "Alice")
  eq("low tie loser is the lower re-roll", engine.loser, "Cara")
  eq("low tie payout", engine.payout, 7000)
end

do
  local engine = newEngine()
  startRound(engine, 10000, { "Alice", "Bob", "Cara", "Drew" })
  engine:HandleRollMessage(rollMsg("Alice", 8000, 1, 10000))
  engine:HandleRollMessage(rollMsg("Bob", 8000, 1, 10000))
  engine:HandleRollMessage(rollMsg("Cara", 2000, 1, 10000))
  engine:HandleRollMessage(rollMsg("Drew", 2000, 1, 10000))
  eq("simultaneous ties enter tiebreaker", engine:GetState(), "TIEBREAKER")
  eq("simultaneous pending", #engine:GetPendingRollers(), 4)
  engine:HandleRollMessage(rollMsg("Alice", 10, 1, 10000))
  engine:HandleRollMessage(rollMsg("Bob", 90, 1, 10000))
  engine:HandleRollMessage(rollMsg("Cara", 40, 1, 10000))
  engine:HandleRollMessage(rollMsg("Drew", 5, 1, 10000))
  eq("simultaneous ties resolved", engine:GetState(), "COMPLETE")
  eq("simultaneous winner", engine.winner, "Bob")
  eq("simultaneous loser", engine.loser, "Drew")
  eq("simultaneous payout uses original high-low", engine.payout, 6000)
end

do
  local engine = newEngine()
  startRound(engine, 10000, { "Alice", "Bob", "Cara" })
  engine:HandleRollMessage(rollMsg("Alice", 9000, 1, 10000))
  engine:HandleRollMessage(rollMsg("Bob", 9000, 1, 10000))
  engine:HandleRollMessage(rollMsg("Cara", 9000, 1, 10000))
  eq("identical rolls push", engine:GetState(), "COMPLETE")
  ok("identical rolls marked push", engine.push == true)
  eq("identical rolls payout 0", engine.payout, 0)
  eq("identical rolls no winner", engine.winner, nil)
end

do
  local engine = newEngine()
  startRound(engine, 10000, { "Alice", "Bob", "Cara" })
  engine:HandleRollMessage(rollMsg("Alice", 7000, 1, 10000))
  engine:HandleRollMessage(rollMsg("Bob", 7000, 1, 10000))
  engine:HandleRollMessage(rollMsg("Cara", 1000, 1, 10000))
  engine:HandleRollMessage(rollMsg("Alice", 3000, 1, 10000))
  engine:HandleRollMessage(rollMsg("Bob", 3000, 1, 10000))
  eq("repeated high tie stays in tiebreaker", engine:GetState(), "TIEBREAKER")
  engine:HandleRollMessage(rollMsg("Alice", 1, 1, 10000))
  engine:HandleRollMessage(rollMsg("Bob", 2, 1, 10000))
  eq("second high tie-break resolves", engine.winner, "Bob")
end

-- Finish, cancel, start guards ----------------------------------------------

do
  local engine = newEngine()
  engine:OpenEntries(10000, "SAY")
  engine:HandleChat("Alice", "1")
  local okStart, err = engine:StartRolls()
  ok("one entrant can start a practice round", okStart == true)
  eq("practice round is rolling", engine:GetState(), "ROLLING")
  local finishedEarly, finishErr = engine:Finish()
  ok("practice finish waits for the solo roll", finishedEarly == false)
  ok("practice finish error mentions the roll", type(finishErr) == "string" and finishErr:find("practice", 1, true) ~= nil)
end

do
  local engine = newEngine()
  engine:OpenEntries(10000, "SAY")
  local okStart, err = engine:StartRolls()
  ok("start requires at least one entrant", okStart == false)
  ok("start error mentions entrants", type(err) == "string" and err:find("1", 1, true) ~= nil)
end

do
  local engine = newEngine()
  engine:OpenEntries(10000, "SAY")
  engine:HandleChat("Alice", "1")
  assert(engine:StartRolls())
  eq("solo roll is recorded", engine:HandleRollMessage(rollMsg("Alice", 4242, 1, 10000)), "recorded")
  eq("solo roll completes the round", engine:GetState(), "COMPLETE")
  ok("solo round is marked practice", engine.result and engine.result.practice == true)
  ok("solo round is not a push", engine.push == false)
  eq("solo round has no winner", engine.winner, nil)
  eq("solo round has no loser", engine.loser, nil)
  eq("solo round payout is zero", engine.payout, 0)
  eq("solo round records the practice roll", engine.result.high, 4242)
  eq("solo round names the practice player", engine.result.player, "Alice")
  eq("solo round does not enter a tie-break", engine:GetState(), "COMPLETE")

  local session = {}
  Engine.ApplyPayout(session, engine.winner, engine.loser, engine.payout)
  eq("practice payout does not change a ledger", session.Alice, nil)
end

do
  local engine = newEngine()
  startRound(engine, 10000, { "Alice", "Bob", "Cara" })
  engine:HandleRollMessage(rollMsg("Alice", 9000, 1, 10000))
  engine:HandleRollMessage(rollMsg("Bob", 4000, 1, 10000))
  local finished = engine:Finish()
  ok("finish with two of three rolls", finished == true)
  eq("finish completes from partial rolls", engine:GetState(), "COMPLETE")
  eq("finish winner", engine.winner, "Alice")
  eq("finish loser", engine.loser, "Bob")
  eq("finish payout", engine.payout, 5000)
end

do
  local engine = newEngine()
  engine:OpenEntries(5000, "GUILD")
  engine:HandleChat("Alice", "1")
  ok("cancel from entries", engine:Cancel() == true)
  eq("cancel returns to idle", engine:GetState(), "IDLE")
  eq("cancel clears entrants", #engine:GetEntrantNames(), 0)

  startRound(engine, 5000, { "Alice", "Bob" })
  engine:HandleRollMessage(rollMsg("Alice", 10, 1, 5000))
  ok("cancel from rolling", engine:Cancel() == true)
  eq("cancel rolling idle", engine:GetState(), "IDLE")

  local opened = engine:OpenEntries(2500, "PARTY")
  ok("can open after cancel", opened == true)
  eq("new wager after cancel", engine.wager, 2500)
end

do
  local engine = newEngine()
  local okOpen, err = engine:OpenEntries(1, "RAID")
  ok("rejects wager below minimum", okOpen == false)
  ok("wager error is a string", type(err) == "string")
  okOpen = engine:OpenEntries(10000, "YELL")
  ok("rejects unknown channel", okOpen == false)
end

-- Leaderboard ----------------------------------------------------------------

do
  local session = {}
  local allTime = {}
  Engine.ApplyPayout(session, "Alice", "Bob", 5000)
  Engine.ApplyPayout(allTime, "Alice", "Bob", 5000)
  Engine.ApplyPayout(allTime, "Cara", "Alice", 2000)
  eq("session winner net", session.Alice, 5000)
  eq("session loser net", session.Bob, -5000)
  eq("all-time winner after second round", allTime.Alice, 3000)
  eq("all-time second winner", allTime.Cara, 2000)
  eq("all-time original loser", allTime.Bob, -5000)

  local winners, losers = Engine.RankLedger(allTime, 5)
  eq("top winner", winners[1].name, "Alice")
  eq("second winner", winners[2].name, "Cara")
  eq("top loser", losers[1].name, "Bob")

  Engine.ApplyPayout(allTime, "Alice", "Bob", 0)
  eq("zero payout does not change ledger", allTime.Alice, 3000)
end

do
  eq("gold format thousands", Engine.FormatGold(10000), "10,000")
  eq("gold format negative", Engine.FormatGold(-5000), "-5,000")
  local wager = Engine.ParseWager("10,000g")
  eq("parse wager with comma and g", wager, 10000)
  eq("roll maximum wager is accepted", Engine.ParseWager("1000000"), 1000000)
  local tooHigh, tooHighErr = Engine.ParseWager("1000001")
  ok("wager above the roll maximum is rejected", tooHigh == nil)
  ok("roll maximum error mentions the cap", type(tooHighErr) == "string" and tooHighErr:find("1,000,000", 1, true) ~= nil)
  local goldCap = Engine.ParseWager("9999999")
  ok("gold cap above the roll maximum is rejected", goldCap == nil)
  eq("default wager matches the roll maximum", Engine.DEFAULT_WAGER, Engine.MAX_WAGER)
end

-- Remind list ----------------------------------------------------------------

do
  local engine = newEngine()
  startRound(engine, 10000, { "Alice", "Bob", "Cara" })
  engine:HandleRollMessage(rollMsg("Bob", 50, 1, 10000))
  local pending = engine:GetPendingRollers()
  eq("remind pending count", #pending, 2)
  eq("remind first pending", pending[1], "Alice")
  eq("remind second pending", pending[2], "Cara")
end

io.stdout:write(string.format("\n%d passed, %d failed\n", passed, failed))
if failed > 0 then
  os.exit(1)
end
