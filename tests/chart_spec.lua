-- Tests for ticker-chart range math and axis formatting.

local function scriptDir()
  local source = debug.getinfo(1, "S").source
  if source:sub(1, 1) == "@" then
    source = source:sub(2)
  end
  return source:match("^(.*)[/\\]") or "."
end

local ROOT = scriptDir() .. "/.."
local Stats = dofile(ROOT .. "/KurtStillOwesMe/Core/Stats.lua")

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
  eq("axis leaves small gold unlabeled by thousands", Stats.FormatAxisGold(500), "500")
  eq("axis formats thousands like a ticker", Stats.FormatAxisGold(12500), "12.5k")
  eq("axis drops a trailing .0 on thousands", Stats.FormatAxisGold(12000), "12k")
  eq("axis keeps a negative thousands label", Stats.FormatAxisGold(-12500), "-12.5k")
  eq("axis formats millions", Stats.FormatAxisGold(1500000), "1.5M")
  eq("zero axis label stays zero", Stats.FormatAxisGold(0), "0")
end

do
  local history = {
    { winner = "Kurt", loser = "Bob", amount = 1000, payout = 1000, date = "2026-12-01 10:00" },
    { winner = "Bob", loser = "Kurt", amount = 400, payout = 400, date = "2026-12-02 10:00" },
    { winner = "Kurt", loser = "Ann", amount = 2500, payout = 2500, date = "2026-12-03 10:00" },
    { winner = "Kurt", loser = "Bob", amount = 100, payout = 100, date = "2026-12-04 10:00" },
  }
  local all = Stats.ChartSeries(history, "Kurt", "all", 0)
  eq("all-time chart starts from zero", all.startNet, 0)
  eq("all-time chart ends on the running net", all.points[#all.points].net, 3200)
  local range = Stats.ChartRange(all)
  eq("all-time change is the ending net", range.change, 3200)
  ok("all-time percent is blank when the range starts at zero", range.pct == nil)
  eq("positive range is green", range.tone, "up")

  local last = Stats.ChartSeries(history, "Kurt", "all", 2)
  eq("last 2 keeps two points", #last.points, 2)
  eq("last 2 starts from the net before the window", last.startNet, 600)
  eq("last 2 ends on the later running net", last.points[2].net, 3200)
  local lastRange = Stats.ChartRange(last)
  eq("last 2 change is the window gain", lastRange.change, 2600)
  ok("last 2 percent uses the starting net", math.abs(lastRange.pct - (2600 / 600 * 100)) < 0.01)
  eq("hovered point uses that running total", Stats.ChartRange(last, 1).current, 3100)
  eq("chart points remember the round result", last.points[1].delta, 2500)
  eq("chart points remember the round number", last.points[1].round, 3)

  local lossHistory = {
    { winner = "Bob", loser = "Kurt", amount = 800, payout = 800 },
  }
  local loss = Stats.ChartRange(Stats.ChartSeries(lossHistory, "Kurt", "all", 0))
  eq("negative range is red", loss.tone, "down")
  eq("single-point range still has a current net", loss.current, -800)
end

do
  local ticks, axisMin, axisMax = Stats.ChartTicks(-400, 1200, 4)
  ok("ticks include the zero baseline", (function()
    for i = 1, #ticks do
      if ticks[i] == 0 then
        return true
      end
    end
    return false
  end)())
  ok("tick axis covers the series", axisMin <= -400 and axisMax >= 1200)
  eq("nearest point on a single-point range is that point", Stats.NearestChartIndex({ { net = 10 } }, 40, 100), 1)
  eq("nearest point picks the closer end", Stats.NearestChartIndex({ { net = 1 }, { net = 2 }, { net = 3 } }, 90, 100), 3)
  local labels = Stats.ChartXLabels({
    { round = 1, date = "2026-12-01" },
    { round = 2, date = "2026-12-02" },
    { round = 3, date = "2026-12-03" },
  }, 3)
  ok("x labels stay sparse", #labels <= 3)
  eq("first x label can use the date", labels[1].text, "2026-12-01")
  eq("range label for 20 is Last 20", Stats.ChartRangeLabel(20), "Last 20")
  eq("range label for all is All", Stats.ChartRangeLabel(0), "All")
  local empty = Stats.ChartSeries({}, "Kurt", "all", 20)
  ok("empty history stays an empty chart", empty.empty == true)
end

io.stdout:write(string.format("\n%d passed, %d failed\n", passed, failed))
if failed > 0 then
  os.exit(1)
end
