-- Tests for custom flavor lines, tab ledger math, graph aggregation, and per-character setup.

local function scriptDir()
  local source = debug.getinfo(1, "S").source
  if source:sub(1, 1) == "@" then
    source = source:sub(2)
  end
  return source:match("^(.*)[/\\]") or "."
end

local ROOT = scriptDir() .. "/.."
local FlavorLines = dofile(ROOT .. "/KurtStillOwesMe/Core/FlavorLines.lua")
local TabLedger = dofile(ROOT .. "/KurtStillOwesMe/Core/TabLedger.lua")
local CharStore = dofile(ROOT .. "/KurtStillOwesMe/Core/CharStore.lua")
local Stats = dofile(ROOT .. "/KurtStillOwesMe/Core/Stats.lua")
local Export = dofile(ROOT .. "/KurtStillOwesMe/Core/Export.lua")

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
  local lines = FlavorLines.CopyDefaults()
  eq("default flavor list has the four Kurt lines", #lines, 4)
  eq("first default line", lines[1], "I swear that guy is trolling")
  lines = FlavorLines.Add(lines, "  New line  ")
  eq("add appends a sanitized line", lines[5], "New line")
  lines = FlavorLines.Edit(lines, 5, "Edited |cffff0000line|r")
  eq("edit strips chat escapes", lines[5], "Edited line")
  lines = FlavorLines.Delete(lines, 5)
  eq("delete removes the line", #lines, 4)
  local long = string.rep("a", 300)
  eq("flavor lines cap at the chat limit", #FlavorLines.Sanitize(long), 255)
  ok("pipes are stripped", FlavorLines.Sanitize("hi|there"):find("|", 1, true) == nil)
  lines = FlavorLines.Reset()
  eq("reset restores the defaults", lines[4], "THIS GUYS TROLLING")
  local empty = FlavorLines.Migrate({})
  eq("an empty list stays empty", #empty, 0)
  ok("an empty list posts nothing", FlavorLines.Pick(empty) == nil)
  eq("a one-line list always picks that line", FlavorLines.Pick({ "Only" }, function() return 1 end), "Only")
end

do
  local ledger = TabLedger.Ensure({})
  local okAdd, err = TabLedger.CanAdd(ledger, "Bob", 500, 1000, false)
  ok("tabs stay closed when the setting is off", okAdd == false and err ~= nil)
  local entry = TabLedger.Add(ledger, "Bob", 500, { date = "2026-12-31" }, "Debt 1", 1000, true)
  ok("a tab under the limit is recorded", entry ~= nil and entry.amount == 500)
  eq("owed amount follows the open tab", TabLedger.Owed(ledger, "Bob"), 500)
  local blocked = TabLedger.Add(ledger, "Bob", 600, { date = "2026-12-31" }, "Debt 2", 1000, true)
  ok("a tab over the limit is refused", blocked == nil)
  TabLedger.Pay(ledger, "Bob", 200)
  eq("partial payment lowers the tab", TabLedger.Owed(ledger, "Bob"), 300)
  TabLedger.Pay(ledger, "Bob", 300)
  eq("full payment clears the tab", TabLedger.Owed(ledger, "Bob"), 0)
  TabLedger.Add(ledger, "Bob", 400, { date = "2026-12-31" }, "Debt 3", 1000, true)
  TabLedger.Forgive(ledger, "Bob")
  eq("forgive clears the remaining tab", TabLedger.Owed(ledger, "Bob"), 0)
  ok("a player at the limit is not over it", not TabLedger.OverLimit(ledger, "Cara", 1000))
  TabLedger.Add(ledger, "Cara", 1000, { date = "2026-12-31" }, "Debt 4", 1000, true)
  ok("reaching the limit is not over the limit", not TabLedger.OverLimit(ledger, "Cara", 1000))
  local rows = TabLedger.Rows(ledger)
  eq("paid and forgiven tabs leave the open list", #rows, 1)
  eq("the remaining open tab is Cara", rows[1].name, "Cara")
  local csv = Export.DealerTabsCsv({ { name = "Bob", owed = 300, date = "2026-12-31", round = "Debt 1" } })
  ok("tab csv includes the header", csv:find("player,owed,date,round", 1, true) ~= nil)
  ok("tab csv includes the player", csv:find("Bob,300", 1, true) ~= nil)
end

do
  local history = {
    { winner = "Kurt", loser = "Bob", amount = 100, payout = 100 },
    { winner = "Bob", loser = "Kurt", amount = 40, payout = 40 },
    { winner = "Kurt", loser = "Ann", amount = 25, payout = 25, deathroll = true },
    { practice = true, player = "Kurt", winner = "Kurt" },
  }
  local series = Stats.ChartSeries(history, "Kurt", "all", 0)
  eq("chart has one point per round", #series.points, 4)
  eq("first round raises dealer net", series.points[1].net, 100)
  eq("second round lowers dealer net", series.points[2].net, 60)
  eq("third round raises dealer net again", series.points[3].net, 85)
  local last = Stats.ChartSeries(history, "Kurt", "all", 2)
  eq("last N keeps the newest rounds", #last.points, 2)
  local bars = Stats.ModeBars(history, "Kurt", "all")
  eq("high-low wins are counted", bars.modes[1].wins, 1)
  eq("high-low losses are counted", bars.modes[1].losses, 1)
  eq("deathroll wins are counted", bars.modes[3].wins, 1)
  local extra = Stats.ExtraSummary(history, "Kurt", "all")
  eq("biggest win is the largest dealer win", extra.biggestWin, 100)
  eq("biggest loss is the largest dealer loss", extra.biggestLoss, 40)
  eq("longest win streak counts consecutive wins", extra.longestWinStreak, 2)
  ok("favorite mode is filled", extra.favoriteMode ~= nil)
  local empty = Stats.ChartSeries({}, "Kurt", "all", 20)
  ok("empty history is an empty chart", empty.empty == true)
end

do
  local charDb = CharStore.Prefill({}, { role = "dealer", casinoName = "Lucky Shoe", dealerName = "Ruby" })
  eq("existing account values prefill the character", charDb.casinoName, "Lucky Shoe")
  ok("a character with no setup still needs the wizard", CharStore.NeedsSetup(charDb))
  CharStore.Apply(charDb, { role = "gambler", gamblerNickname = "Ace|H" })
  eq("setup stores the character role", charDb.role, "gambler")
  eq("nickname strips pipes", charDb.gamblerNickname, "AceH")
  ok("finished setup does not need the wizard", not CharStore.NeedsSetup(charDb))
  local other = CharStore.Prefill({}, { role = "dealer" })
  eq("another character can stay a dealer", other.role, "dealer")
  eq("nickname display falls back to the character", CharStore.DisplayName("Bob-Realm", ""), "Bob")
  eq("nickname display includes the character", CharStore.DisplayName("Bob-Realm", "Ace"), "Ace (Bob)")
  eq("addon nickname round trip", CharStore.DecodeNick(CharStore.EncodeNick("Ace")), "Ace")
  local skipped = CharStore.Skip({}, { role = "gambler" })
  eq("skip keeps the prefilled role", skipped.role, "gambler")
  ok("skip marks setup done", skipped.setupDone == true)
end

io.stdout:write(string.format("\n%d passed, %d failed\n", passed, failed))
if failed > 0 then
  os.exit(1)
end
