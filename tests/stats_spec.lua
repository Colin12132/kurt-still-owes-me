-- Automated tests for Kurt Still Owes Me stats aggregation.
-- Run from the repository root: lua tests/stats_spec.lua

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
  eq("unknown tab falls back to dealer", Stats.NormalizeTab("loot"), "dealer")
  eq("stats tab is kept", Stats.NormalizeTab("stats"), "stats")
  eq("gambler tab is kept", Stats.NormalizeTab("gambler"), "gambler")
  eq("missing tab falls back to dealer", Stats.NormalizeTab(nil), "dealer")
end

do
  local db = Stats.Migrate({
    allTime = { Alice = 5000, Bob = -5000 },
    funAllTime = { Cara = { wins = 2, losses = 1 } },
  })
  eq("legacy gold net is kept for Alice", db.players.Alice.net, 5000)
  eq("legacy gold net is kept for Bob", db.players.Bob.net, -5000)
  ok("legacy gold rows are marked", db.players.Alice.legacy == true)
  eq("legacy gold wins stay unknown", db.players.Alice.wins, 0)
  eq("legacy fun wins are copied", db.players.Cara.funWins, 2)
  eq("legacy fun losses are copied", db.players.Cara.funLosses, 1)
  eq("legacy fun games are filled from wins and losses", db.players.Cara.funGames, 3)
  ok("history starts empty for old saves", type(db.history) == "table" and #db.history == 0)
end

do
  local players = {}
  Stats.ApplyResult(players, {
    winner = "Alice",
    loser = "Bob",
    payout = 5000,
  })
  Stats.ApplyResult(players, {
    winner = "Alice",
    loser = "Cara",
    payout = 2000,
  })
  eq("gold winner wins", players.Alice.wins, 2)
  eq("gold winner games", players.Alice.games, 2)
  eq("gold winner net", players.Alice.net, 7000)
  eq("gold winner biggest win", players.Alice.biggestWin, 5000)
  eq("gold loser losses", players.Bob.losses, 1)
  eq("gold loser biggest loss", players.Bob.biggestLoss, 5000)
  eq("second loser net", players.Cara.net, -2000)

  Stats.ApplyResult(players, {
    forFun = true,
    winner = "Bob",
    loser = "Alice",
    payout = 0,
  })
  eq("fun win does not change gold net", players.Alice.net, 7000)
  eq("fun win is counted separately", players.Bob.funWins, 1)
  eq("fun loss is counted separately", players.Alice.funLosses, 1)
  eq("fun games stay off gold games", players.Alice.games, 2)

  Stats.ApplyResult(players, {
    practice = true,
    player = "Alice",
    payout = 0,
    high = 42,
  })
  eq("practice does not add a gold game", players.Alice.games, 2)
end

do
  local history = {}
  Stats.AppendHistory(history, Stats.HistoryEntry({
    winner = "Alice",
    loser = "Bob",
    payout = 5000,
    wager = 10000,
  }, { time = 100, date = "2026-12-31 18:00" }))
  Stats.AppendHistory(history, Stats.HistoryEntry({
    practice = true,
    player = "Alice",
    wager = 10000,
    high = 42,
  }, { time = 200, date = "2026-12-31 18:05" }))
  Stats.AppendHistory(history, Stats.HistoryEntry({
    forFun = true,
    winner = "Cara",
    loser = "Bob",
    wager = 100,
  }, { time = 300, date = "2026-12-31 18:10" }))

  eq("history keeps the gold amount", history[1].amount, 5000)
  eq("practice history is marked", history[2].kind, "practice")
  eq("fun history amount stays zero", history[3].amount, 0)
  eq("gold history type is high-low", history[1].gameType, "highlow")
  eq("practice label", Stats.HistoryLabel(history[2]), "Practice")
  eq("fun label", Stats.HistoryLabel(history[3]), "For Fun")
  eq("gold label", Stats.HistoryLabel(history[1]), "High-Low")

  local summary = Stats.Summary({}, { Alice = 5000, Bob = -5000 }, {}, history)
  eq("summary counts settled rounds and skips practice", summary.totalRounds, 2)
  eq("summary counts practice separately", summary.practiceRounds, 1)
  eq("summary counts fun rounds", summary.funRounds, 1)
  eq("summary gold moved uses positive nets", summary.goldMoved, 5000)
  eq("summary top earner", summary.topEarner, "Alice")
  eq("summary who owes the most", summary.owesMost, "Bob")

  local lines = Stats.SummaryLines(summary, tostring)
  ok("summary mentions rounds", lines[1]:find("Rounds: 2", 1, true) ~= nil)
  ok("summary mentions gold moved", lines[2]:find("Gold moved: 5000g", 1, true) ~= nil)
  ok("summary names the top earner", lines[3]:find("Alice", 1, true) ~= nil)
  ok("summary is Kurt-style about who owes", lines[4]:find("Bob still owes 5000g", 1, true) ~= nil)
  local named = Stats.SummaryLines({ owesMost = nil }, tostring, "Ruby")
  eq("empty debt summary uses the custom dealer name", named[4], "Ruby is still waiting: nobody owes gold")
  local namedOwes = Stats.SummaryLines(summary, tostring, "Ruby")
  ok("owing summary uses the custom dealer name", namedOwes[4]:find("Ruby says Bob still owes", 1, true) ~= nil)
end

do
  local rows = Stats.PlayerRows({
    Alice = { name = "Alice", wins = 2, losses = 0, games = 2, net = 7000, biggestWin = 5000, funWins = 0, funLosses = 1 },
    Bob = { name = "Bob", wins = 0, losses = 1, games = 1, net = -5000, biggestLoss = 5000, funWins = 1, funLosses = 0 },
  }, { Alice = 7000, Bob = -5000 }, { Bob = { wins = 1, losses = 0 } })
  Stats.SortRows(rows, "net", true)
  eq("net sort puts the earner first", rows[1].name, "Alice")
  Stats.SortRows(rows, "name", false)
  eq("name sort is alphabetical", rows[1].name, "Alice")
  Stats.SortRows(rows, "funWins", true)
  eq("fun sort puts the fun winner first", rows[1].name, "Bob")
end

do
  local history = {}
  for i = 1, Stats.HISTORY_LIMIT + 5 do
    Stats.AppendHistory(history, { time = i, kind = "gold" })
  end
  eq("history keeps the latest rounds only", #history, Stats.HISTORY_LIMIT)
  eq("oldest kept history entry", history[1].time, 6)
end

do
  local db = Stats.Migrate({
    history = {
      { kind = "gold", winner = "Alice", loser = "Bob", amount = 1000, time = 1 },
      { kind = "fun", winner = "Cara", loser = "Bob", forFun = true, time = 2 },
      { kind = "practice", player = "Alice", practice = true, time = 3 },
      { winner = "Alice", loser = "Cara", amount = 500, time = 4 },
    },
  })
  eq("old gold history migrates to high-low", db.history[1].gameType, "highlow")
  eq("old fun history migrates to for fun", db.history[2].gameType, "fun")
  eq("old practice history migrates to practice", db.history[3].gameType, "practice")
  eq("history with no type or flags migrates to high-low", db.history[4].gameType, "highlow")
  eq("migrated gold label is High-Low", Stats.HistoryLabel(db.history[1]), "High-Low")
  eq("deathroll for fun label is combined", Stats.HistoryLabel({ deathroll = true, forFun = true }), "Deathroll (For Fun)")
  eq("unknown filter falls back to all", Stats.NormalizeFilter("loot"), "all")
  eq("deathroll filter is kept", Stats.NormalizeFilter("deathroll"), "deathroll")
end

do
  local history = {
    Stats.HistoryEntry({ winner = "Alice", loser = "Bob", payout = 5000, wager = 10000 }, { time = 1 }),
    Stats.HistoryEntry({ forFun = true, winner = "Cara", loser = "Alice", wager = 100 }, { time = 2 }),
    Stats.HistoryEntry({ deathroll = true, winner = "Bob", loser = "Cara", payout = 2000, wager = 2000 }, { time = 3 }),
    Stats.HistoryEntry({ deathroll = true, forFun = true, winner = "Alice", loser = "Bob", payout = 0, wager = 100 }, { time = 4 }),
    Stats.HistoryEntry({ practice = true, player = "Alice", wager = 10000, high = 12 }, { time = 5 }),
  }

  local highlow = Stats.FilterHistory(history, "highlow")
  eq("high-low filter keeps only gold high-low rounds", #highlow, 1)
  local fun = Stats.FilterHistory(history, "fun")
  eq("for fun filter skips deathroll for fun", #fun, 1)
  local death = Stats.FilterHistory(history, "deathroll")
  eq("deathroll filter keeps gold and for fun deathrolls", #death, 2)
  local practice = Stats.FilterHistory(history, "practice")
  eq("practice filter keeps solo rounds", #practice, 1)

  local highlowPlayers = Stats.AggregateHistory(history, "highlow")
  eq("high-low totals count Alice gold win", highlowPlayers.Alice.wins, 1)
  eq("high-low totals keep Alice net", highlowPlayers.Alice.net, 5000)
  ok("high-low totals ignore for fun", highlowPlayers.Cara == nil)

  local funPlayers = Stats.AggregateHistory(history, "fun")
  eq("for fun totals count Cara fun win", funPlayers.Cara.funWins, 1)
  eq("for fun totals do not add gold net", funPlayers.Cara.net, 0)

  local deathPlayers = Stats.AggregateHistory(history, "deathroll")
  eq("deathroll totals count Bob gold deathroll win", deathPlayers.Bob.deathWins, 1)
  eq("deathroll totals count Alice for fun deathroll win", deathPlayers.Alice.deathWins, 1)
  eq("gold deathroll still moves gold in deathroll totals", deathPlayers.Bob.net, 2000)

  local practicePlayers = Stats.AggregateHistory(history, "practice")
  eq("practice totals count the solo player", practicePlayers.Alice.games, 1)

  local summary = Stats.Summary({}, {}, {}, history, "deathroll")
  eq("filtered summary counts deathroll rounds", summary.totalRounds, 2)
  eq("filtered summary gold moved is deathroll gold only", summary.goldMoved, 2000)
  local lines = Stats.SummaryLines(summary, tostring)
  ok("filtered summary names the deathroll category", lines[1]:find("Deathroll", 1, true) ~= nil)

  local sorted = Stats.SortHistory(history, "kind", false)
  eq("type sort is alphabetical by label", Stats.HistoryLabel(sorted[1]), "Deathroll")
end

do
  local legacy = Stats.Summary({}, { Alice = 2500, Bob = -2500 }, {}, {})
  ok("legacy saves without history still report gold moved", legacy.goldMoved == 2500)
  ok("legacy saves without history do not invent a round count", legacy.totalRounds == nil)
  local lines = Stats.SummaryLines(legacy, tostring)
  ok("legacy summary says rounds come from older gold totals", lines[1]:find("older gold totals", 1, true) ~= nil)
end

io.stdout:write(string.format("\n%d passed, %d failed\n", passed, failed))
if failed > 0 then
  os.exit(1)
end
