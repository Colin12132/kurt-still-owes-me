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
KurtStillOwesMeDB = {}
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

io.stdout:write(string.format("\n%d passed, %d failed\n", passed, failed))
if failed > 0 then
  os.exit(1)
end
