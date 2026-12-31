-- Automated tests for CSV export escaping and stats builders.
-- Run from the repository root: lua tests/export_spec.lua

local function scriptDir()
  local source = debug.getinfo(1, "S").source
  if source:sub(1, 1) == "@" then
    source = source:sub(2)
  end
  return source:match("^(.*)[/\\]") or "."
end

local ROOT = scriptDir() .. "/.."
local Export = dofile(ROOT .. "/KurtStillOwesMe/Core/Export.lua")
local Stats = dofile(ROOT .. "/KurtStillOwesMe/Core/Stats.lua")
local Gambler = dofile(ROOT .. "/KurtStillOwesMe/Core/Gambler.lua")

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
  eq("plain fields stay unquoted", Export.Escape("Alice"), "Alice")
  eq("commas are quoted", Export.Escape("Area 52, Outland"), "\"Area 52, Outland\"")
  eq("embedded quotes are doubled", Export.Escape("Kurt \"The\" Dealer"), "\"Kurt \"\"The\"\" Dealer\"")
  eq("plain gold has no suffix", Export.PlainNumber(1000000), "1000000")
  eq("history mode is the default", Export.NormalizeMode(nil), "history")
  eq("totals mode is kept", Export.NormalizeMode("totals"), "totals")
end

do
  local history = {
    Stats.HistoryEntry({
      winner = "Alice",
      loser = "Bob",
      payout = 5000,
      wager = 10000,
      high = 9000,
      low = 4000,
      entrants = { "Alice", "Bob", "Cara, Jr" },
    }, { time = 1767139200, date = "2025-12-31 00:00" }),
  }
  history[1].date = "2025-12-31 00:00:00"
  local debts = {
    { loser = "Bob", winner = "Alice", amount = 5000, time = 1767139200, status = "Unpaid" },
  }
  local csv = Export.DealerHistoryCsv(history, debts, Stats)
  ok("dealer history starts with a header", csv:find("^date,type,wager,entrants,winner,winning_roll,loser,losing_roll,payout,paid_status") ~= nil)
  ok("dealer history quotes entrants that contain commas", csv:find("\"Alice; Bob; Cara, Jr\"", 1, true) ~= nil)
  ok("dealer history writes plain gold", csv:find(",10000,", 1, true) ~= nil)
  ok("dealer history includes paid status", csv:find("Unpaid", 1, true) ~= nil)
  ok("dealer history has no gold suffix", csv:find("5000g", 1, true) == nil)

  local totals = Export.DealerTotalsCsv({
    { name = "Alice", games = 1, wins = 1, losses = 0, net = 5000 },
    { name = "Bob", games = 1, wins = 0, losses = 1, net = -5000 },
  }, history)
  ok("dealer totals start with a header", totals:find("^player,rounds,wins,losses,gold_won,gold_lost,net") ~= nil)
  ok("dealer totals include Alice gold won", totals:find("Alice,1,1,0,5000,0,5000", 1, true) ~= nil)
  ok("dealer totals include Bob gold lost", totals:find("Bob,1,0,1,0,5000,-5000", 1, true) ~= nil)
end

do
  local stats = Gambler.EmptyStats()
  stats.highlow.games = 2
  stats.highlow.wins = 1
  stats.highlow.losses = 1
  stats.highlow.goldWon = 3000
  stats.highlow.goldLost = 1000
  local totals = Export.GamblerTotalsCsv(stats, Gambler)
  ok("gambler totals include a type column", totals:find("^type,rounds,wins,losses,gold_won,gold_lost,net") ~= nil)
  ok("gambler totals include high-low gold", totals:find("High%-Low,2,1,1,3000,1000,2000") ~= nil)

  local history = {
    Gambler.HistoryEntry({
      mode = "highlow",
      wager = 10000,
      entrants = { "Alice", "Bob" },
      result = { winner = "Alice", loser = "Bob", high = 80, low = 20, payout = 6000 },
    }, "Alice", { time = 1767139200, date = "2025-12-31 00:00:00" }),
  }
  local csv = Export.GamblerHistoryCsv(history)
  ok("gambler history includes outcome", csv:find("win", 1, true) ~= nil)
  ok("gambler history writes plain payout", csv:find(",6000,", 1, true) ~= nil)
end

io.stdout:write(string.format("\n%d passed, %d failed\n", passed, failed))
if failed > 0 then
  os.exit(1)
end
