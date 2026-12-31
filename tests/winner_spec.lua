-- Tests for winner-stat messages, dealer personal rolls, and the shared Roll button.

local function scriptDir()
  local source = debug.getinfo(1, "S").source
  if source:sub(1, 1) == "@" then
    source = source:sub(2)
  end
  return source:match("^(.*)[/\\]") or "."
end

local ROOT = scriptDir() .. "/.."
local Gambler = dofile(ROOT .. "/KurtStillOwesMe/Core/Gambler.lua")
local PlayerRecord = dofile(ROOT .. "/KurtStillOwesMe/Core/PlayerRecord.lua")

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
  local record = PlayerRecord.FromSummary({ wins = 3, losses = 1, goldWon = 900, goldLost = 200, games = 4, net = 700 }, {
    { outcome = "win", payout = 400 },
    { outcome = "win", payout = 500 },
  })
  eq("career net comes from the summary", record.net, 700)
  eq("win rate uses wins and losses", record.winRate, 0.75)
  eq("biggest win comes from history", record.biggestWin, 500)
  local encoded = PlayerRecord.Encode(record)
  local decoded = PlayerRecord.Decode(encoded)
  eq("serialized wins survive the round trip", decoded.wins, 3)
  eq("serialized losses survive the round trip", decoded.losses, 1)
  eq("serialized net survives the round trip", decoded.net, 700)
  eq("serialized biggest win survives the round trip", decoded.biggestWin, 500)
  ok("a stats request is recognized", PlayerRecord.IsRequest("STATSREQ"))
  ok("garbage stats are rejected", PlayerRecord.Decode("nope") == nil)
end

do
  local stats = PlayerRecord.Empty()
  stats = PlayerRecord.ApplyDealerRoll(stats, { winner = "Kurt", loser = "Bob", payout = 250, entrants = { "Kurt", "Bob" } }, "Kurt")
  eq("dealer personal win is counted", stats.wins, 1)
  eq("dealer personal gold won is counted", stats.goldWon, 250)
  stats = PlayerRecord.ApplyDealerRoll(stats, { winner = "Ann", loser = "Kurt", payout = 100, entrants = { "Kurt", "Ann" } }, "Kurt")
  eq("dealer personal loss is counted", stats.losses, 1)
  eq("dealer personal net subtracts the loss", stats.net, 150)
  local before = stats.games
  stats = PlayerRecord.ApplyDealerRoll(stats, { winner = "Ann", loser = "Bob", payout = 50, entrants = { "Ann", "Bob" } }, "Kurt")
  eq("a round the dealer did not roll does not change My rolls", stats.games, before)
  ok("dealer played when listed as an entrant", PlayerRecord.DealerPlayed({ entrants = { "Kurt-Realm" } }, "Kurt"))
end

do
  local session = Gambler.SessionFromDealer({
    state = "ROLLING",
    mode = "highlow",
    wager = 100,
    entrants = {
      { name = "Alice", status = "waiting" },
      { name = "Bob", roll = 40, status = "rolled" },
    },
  })
  eq("high-low roll range is the wager", Gambler.RollRange(session), 100)
  ok("an entrant who has not rolled can roll", Gambler.CanRoll(session, "Alice"))
  ok("an entrant who already rolled cannot roll", not Gambler.CanRoll(session, "Bob"))
  ok("a non-entrant cannot roll", not Gambler.CanRoll(session, "Cara"))
  local open = Gambler.SessionFromDealer({
    state = "ACCEPTING_ENTRIES",
    wager = 100,
    entrants = { { name = "Alice", status = "entered" } },
  })
  ok("roll stays off while entries are open", not Gambler.CanRoll(open, "Alice"))
  local death = Gambler.SessionFromDealer({
    state = "ROLLING",
    mode = "deathroll",
    deathroll = true,
    wager = 100,
    currentMax = 40,
    currentTurn = "Bob",
    entrants = {
      { name = "Alice", roll = 40, status = "rolled" },
      { name = "Bob", status = "waiting" },
    },
  })
  eq("deathroll uses the current deathroll value", Gambler.RollRange(death), 40)
  ok("deathroll roll is on for the current turn", Gambler.CanRoll(death, "Bob"))
  ok("deathroll roll is off for the other player", not Gambler.CanRoll(death, "Alice"))
  local fun = Gambler.SessionFromDealer({
    state = "ROLLING",
    forFun = true,
    wager = 50,
    entrants = { { name = "Alice", status = "waiting" } },
  })
  eq("for fun uses the configured range", Gambler.RollRange(fun), 50)
  local practice = Gambler.SessionFromDealer({
    state = "ROLLING",
    wager = 100,
    entrants = { { name = "Alice", status = "waiting" } },
  })
  eq("practice uses the configured range", Gambler.RollRange(practice), 100)
  ok("practice entrant can roll", Gambler.CanRoll(practice, "Alice"))
  local deathSession = Gambler.NewSession()
  deathSession.active = true
  deathSession.state = "rolling"
  deathSession.mode = "deathroll"
  deathSession.currentTurn = "Alice"
  deathSession.currentMax = 100
  deathSession.entrants = { "Alice", "Bob" }
  deathSession.deathTurns = { { name = "Alice", roll = 40, max = 100 } }
  ok("deathroll stays disabled after that player's roll is seen", not Gambler.CanRoll(deathSession, "Alice"))
end

io.stdout:write(string.format("\n%d passed, %d failed\n", passed, failed))
if failed > 0 then
  os.exit(1)
end
