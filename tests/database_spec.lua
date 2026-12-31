-- Automated tests for Kurt Still Owes Me saved ledgers.
-- Run from the repository root: lua tests/database_spec.lua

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
local Settings = dofile(ROOT .. "/KurtStillOwesMe/Core/Settings.lua")
_G.KSOM_Settings = Settings
local Stats = dofile(ROOT .. "/KurtStillOwesMe/Core/Stats.lua")
_G.KSOM_Stats = Stats
local KurtList = dofile(ROOT .. "/KurtStillOwesMe/Core/KurtList.lua")
_G.KSOM_KurtList = KurtList
local Debts = dofile(ROOT .. "/KurtStillOwesMe/Core/Debts.lua")
_G.KSOM_Debts = Debts
KurtStillOwesMeDB = {}
KurtStillOwesMeCharDB = {}
dofile(ROOT .. "/KurtStillOwesMe/Core/FlavorLines.lua")
dofile(ROOT .. "/KurtStillOwesMe/Core/TabLedger.lua")
dofile(ROOT .. "/KurtStillOwesMe/Core/CharStore.lua")
local Database = dofile(ROOT .. "/KurtStillOwesMe/Core/Database.lua")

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

local function freshDb()
  KurtStillOwesMeDB = {}
  Database.Init()
  Database.ResetStats()
end

do
  freshDb()
  eq("for fun defaults off", Database.Settings().forFun, false)
  eq("fun roll range defaults to 100", Database.Settings().funRollRange, 100)
end

do
  freshDb()
  Database.ApplyResult({
    winner = "Alice",
    loser = "Bob",
    payout = 5000,
  })
  eq("gold win is stored", KurtStillOwesMeDB.allTime.Alice, 5000)
  eq("gold loss is stored", KurtStillOwesMeDB.allTime.Bob, -5000)
  ok("gold round does not create a fun record", KurtStillOwesMeDB.funAllTime.Alice == nil)
  eq("gold round creates a debt", #KurtStillOwesMeDB.debts, 1)
  eq("debt loser is the round loser", KurtStillOwesMeDB.debts[1].loser, "Bob")
  eq("debt winner is the round winner", KurtStillOwesMeDB.debts[1].winner, "Alice")
  eq("debt amount is the payout", KurtStillOwesMeDB.debts[1].amount, 5000)
end

do
  freshDb()
  Database.ApplyResult({
    forFun = true,
    winner = "Alice",
    loser = "Bob",
    payout = 0,
    high = 87,
    low = 12,
  })
  ok("fun result does not change gold totals", KurtStillOwesMeDB.allTime.Alice == nil)
  ok("fun result does not change gold losses", KurtStillOwesMeDB.allTime.Bob == nil)
  eq("fun win is stored separately", KurtStillOwesMeDB.funAllTime.Alice.wins, 1)
  eq("fun loss is stored separately", KurtStillOwesMeDB.funAllTime.Bob.losses, 1)
  eq("fun round does not create a debt", #KurtStillOwesMeDB.debts, 0)

  Database.ApplyResult({
    winner = "Cara",
    loser = "Alice",
    payout = 2000,
  })
  eq("later gold round still records gold", KurtStillOwesMeDB.allTime.Cara, 2000)
  eq("later gold round does not add a fun win", KurtStillOwesMeDB.funAllTime.Cara, nil)
  eq("fun wins stay after a gold round", KurtStillOwesMeDB.funAllTime.Alice.wins, 1)
end

do
  freshDb()
  Database.ApplyResult({
    practice = true,
    forFun = true,
    player = "Alice",
    high = 42,
    payout = 0,
  })
  ok("solo fun practice records no gold", KurtStillOwesMeDB.allTime.Alice == nil)
  ok("solo fun practice records no fun win", KurtStillOwesMeDB.funAllTime.Alice == nil)
  eq("practice round does not create a debt", #KurtStillOwesMeDB.debts, 0)
end

do
  freshDb()
  Database.ApplyResult({
    forFun = true,
    winner = "Alice",
    loser = "Bob",
    payout = 0,
  })
  local lines = Database.FormatStatsLines("alltime")
  local joined = table.concat(lines, "\n")
  ok("stats mention that no gold changed hands", joined:find("No gold has changed hands yet.", 1, true) ~= nil)
  ok("stats list for fun bragging rights", joined:find("For Fun bragging rights:", 1, true) ~= nil)
  ok("stats list the fun winner", joined:find("Alice", 1, true) ~= nil)
  ok("stats do not put fun results in gold totals", joined:find("+0g", 1, true) == nil)

  Database.ResetStats()
  local resetLines = table.concat(Database.FormatStatsLines("alltime"), "\n")
  ok("reset clears fun stats", resetLines:find("For Fun bragging rights:", 1, true) == nil)
end

do
  freshDb()
  eq("last tab defaults to dealer", Database.Settings().lastTab, "dealer")
  Database.ApplyResult({
    winner = "Alice",
    loser = "Bob",
    payout = 5000,
    wager = 10000,
  })
  eq("gold result writes a history row", #KurtStillOwesMeDB.history, 1)
  eq("history stores the winner", KurtStillOwesMeDB.history[1].winner, "Alice")
  eq("player wins are stored", KurtStillOwesMeDB.players.Alice.wins, 1)
  eq("player biggest win is stored", KurtStillOwesMeDB.players.Alice.biggestWin, 5000)

  Database.ApplyResult({
    practice = true,
    player = "Cara",
    wager = 10000,
    high = 12,
    payout = 0,
  })
  eq("practice is kept in history", KurtStillOwesMeDB.history[2].practice, true)
  ok("practice does not create a gold player row", KurtStillOwesMeDB.players.Cara == nil)

  local view = Database.GetStatsView("alltime")
  eq("stats view lists gold players", #view.rows, 2)
  eq("stats view summary gold moved", view.summary.goldMoved, 5000)
end

do
  KurtStillOwesMeDB = {
    allTime = { Alice = 1500, Bob = -1500 },
    settings = {},
  }
  Database.Init()
  eq("migrated legacy net stays on the gold ledger", KurtStillOwesMeDB.allTime.Alice, 1500)
  eq("migrated player net is filled from the old ledger", KurtStillOwesMeDB.players.Alice.net, 1500)
  ok("migrated player is marked legacy", KurtStillOwesMeDB.players.Alice.legacy == true)
  eq("migrated last tab defaults to dealer", Database.Settings().lastTab, "dealer")
end

io.stdout:write(string.format("\n%d passed, %d failed\n", passed, failed))
if failed > 0 then
  os.exit(1)
end
