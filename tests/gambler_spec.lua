-- Automated tests for gambler chat parsing, round tracking, and personal stats.
-- Run from the repository root: lua tests/gambler_spec.lua

local function scriptDir()
  local source = debug.getinfo(1, "S").source
  if source:sub(1, 1) == "@" then
    source = source:sub(2)
  end
  return source:match("^(.*)[/\\]") or "."
end

local ROOT = scriptDir() .. "/.."
local Engine = dofile(ROOT .. "/KurtStillOwesMe/Core/Engine.lua")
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
  local open = Gambler.ParseAnnouncement("[KSOM] Kurt Owes Me Gold is open for 1,000,000g — type 1 to enter or -1 to opt out. Kurt: Step right up, the house is open!")
  eq("high-low open is recognized", open.kind, "open")
  eq("high-low open keeps the casino name", open.casinoName, "Kurt Owes Me Gold")
  eq("high-low open parses the wager", open.wager, 1000000)

  local fun = Gambler.ParseAnnouncement("[KSOM] For Fun round! Type 1 to enter. No gold, just bragging rights.")
  eq("for fun open is recognized", fun.kind, "open")
  ok("for fun open is marked for fun", fun.forFun == true)

  local death = Gambler.ParseAnnouncement("[KSOM] Deathroll is open for 10,000g. First two to type 1 are in.")
  eq("deathroll open is recognized", death.mode, "deathroll")
  eq("deathroll open parses the wager", death.wager, 10000)

  local timed = Gambler.ParseAnnouncement("[KSOM] Kurt Owes Me Gold is open for 1,000,000g — type 1 to enter or -1 to opt out. (30s)")
  eq("timed open is still recognized", timed.kind, "open")
  eq("timed open keeps the entry seconds", timed.entrySeconds, 30)
  local shortCancel = Gambler.ParseAnnouncement("[KSOM] Not enough players joined. Round cancelled.")
  eq("short auto-close cancel is recognized", shortCancel.kind, "cancel")

  local start = Gambler.ParseAnnouncement("[KSOM] 3 players are in. Everyone roll /roll 10000 now!")
  local singularStart = Gambler.ParseAnnouncement("[KSOM] 1 player is in. Everyone roll /roll 10000 now!")
  eq("singular start line still parses", singularStart and singularStart.count, 1)
  eq("start line keeps the player count", start.count, 3)
  eq("start line keeps the roll range", start.range, 10000)

  local deathStart = Gambler.ParseAnnouncement("[KSOM] Deathroll! Coin flip: Alice goes first. Alice, /roll 10000.")
  eq("deathroll start names the first player", deathStart.first, "Alice")
  eq("deathroll start keeps the first range", deathStart.range, 10000)

  local step = Gambler.ParseAnnouncement("[KSOM] Alice rolled 4321. Bob, /roll 4321.")
  eq("deathroll step names the roller", step.roller, "Alice")
  eq("deathroll step keeps the next range", step.range, 4321)

  local result = Gambler.ParseAnnouncement("[KSOM] Alice rolled 9,000, Bob rolled 100. Bob owes Alice 8,900g!")
  eq("high-low result names the winner", result.winner, "Alice")
  eq("high-low result names the loser", result.loser, "Bob")
  eq("high-low result parses the payout", result.payout, 8900)

  local deathResult = Gambler.ParseAnnouncement("[KSOM] Bob rolled 1. Bob owes Alice 10,000g.")
  eq("deathroll result names the loser", deathResult.loser, "Bob")
  eq("deathroll result parses the payout", deathResult.payout, 10000)

  local kurt = Gambler.ParseAnnouncement("Kurt: You're on the Kurt List, pal. Pay up first.")
  eq("kurt list announcement is recognized", kurt.kind, "kurtlist")
  local rubyList = Gambler.ParseAnnouncement("Ruby: You're on the Kurt List, pal. Pay up first.")
  eq("kurt list announcement works with another dealer name", rubyList.kind, "kurtlist")
  local rubyOpen = Gambler.ParseAnnouncement("[KSOM] Lucky Shoe is open for 10,000g — type 1 to enter or -1 to opt out. Ruby: THIS GUYS TROLLING")
  eq("open line still parses with a custom dealer prefix", rubyOpen.kind, "open")
  local remind = Gambler.ParseAnnouncement("[KSOM] Still waiting on: Alice, Bob Ruby: THIS GUYS TROLLING")
  eq("remind still finds the first waiting player", remind.names[1], "Alice")
  eq("remind still finds the second waiting player", remind.names[2], "Bob")

  local name, roll, minRoll, maxRoll = Engine.ParseRollMessage("Alice rolls 9000 (1-10000)")
  eq("english roll line keeps the name", name, "Alice")
  eq("english roll line keeps the roll", roll, 9000)
  eq("english roll line keeps the max", maxRoll, 10000)
  local locName, locRoll, _, locMax = Engine.ParseRollMessage("Bob würfelt. Ergebnis: 42 (1-100)", "%s würfelt. Ergebnis: %d (%d-%d)")
  eq("localized roll line keeps the name", locName, "Bob")
  eq("localized roll line keeps the roll", locRoll, 42)
  eq("localized roll line keeps the max", locMax, 100)
end

do
  local session = Gambler.NewSession()
  session = Gambler.ApplyAnnouncement(session, Gambler.ParseAnnouncement("[KSOM] Lucky Shoe is open for 10,000g — type 1 to enter or -1 to opt out."), {
    sender = "Dealer",
    channel = "RAID",
  })
  eq("open starts an accepting session", session.state, "entries")
  eq("open stores the dealer channel", session.channel, "RAID")
  Gambler.ApplyJoin(session, "Alice", "1")
  Gambler.ApplyJoin(session, "Bob", "1")
  eq("join adds the first entrant", session.entrants[1], "Alice")
  Gambler.ApplyJoin(session, "Bob", "-1")
  eq("opt out removes the entrant", #session.entrants, 1)
  Gambler.ApplyJoin(session, "Bob", "1")
  session = Gambler.ApplyAnnouncement(session, Gambler.ParseAnnouncement("[KSOM] 2 players are in. Everyone roll /roll 10000 now!"))
  eq("start moves the session to rolling", session.state, "rolling")
  Gambler.ApplyRoll(session, "Alice", 9000, 1, 10000)
  eq("a recorded roll is stored", session.rolls.Alice, 9000)
  eq("the other player is still pending", Gambler.Pending(session)[1], "Bob")
  local buttons = Gambler.Buttons(session, "Bob")
  ok("roll is available while Bob still needs to roll", buttons.roll == true)
  ok("join is hidden after entries close", buttons.join == false)
  session = Gambler.ApplyAnnouncement(session, Gambler.ParseAnnouncement("[KSOM] Alice rolled 9,000, Bob rolled 100. Bob owes Alice 8,900g!"))
  eq("result completes the session", session.state, "complete")
  eq("result keeps the payout", session.result.payout, 8900)

  local stats = Gambler.EmptyStats()
  stats = Gambler.ApplyPersonalResult(stats, session, "Alice")
  eq("winner gains a win", stats.highlow.wins, 1)
  eq("winner records gold won", stats.highlow.goldWon, 8900)
  eq("winner net is the payout", Gambler.Summary(stats, "highlow").net, 8900)
  local history = Gambler.AppendHistory({}, Gambler.HistoryEntry(session, "Alice", { time = 1, date = "2026-12-31" }))
  eq("gambler history stores one finished round", #history, 1)
  eq("gambler history records a win for the winner", history[1].outcome, "win")
  local again = Gambler.ApplyPersonalResult(stats, session, "Alice")
  eq("the same result is not counted twice", again.highlow.wins, 1)

  local loserStats = Gambler.EmptyStats()
  session.statsRecorded = false
  loserStats = Gambler.ApplyPersonalResult(loserStats, session, "Bob")
  eq("loser gains a loss", loserStats.highlow.losses, 1)
  eq("loser records gold lost", loserStats.highlow.goldLost, 8900)
  eq("loser net is negative", Gambler.Summary(loserStats, "all").net, -8900)
end

do
  local session = Gambler.NewSession()
  session = Gambler.ApplyAnnouncement(session, Gambler.ParseAnnouncement("[KSOM] Deathroll is open for 100g. First two to type 1 are in."), {
    sender = "Dealer",
    channel = "PARTY",
  })
  Gambler.ApplyJoin(session, "Alice", "1")
  Gambler.ApplyJoin(session, "Bob", "1")
  session = Gambler.ApplyAnnouncement(session, Gambler.ParseAnnouncement("[KSOM] Deathroll! Entry order: Alice goes first. Alice, /roll 100."))
  eq("deathroll turn starts with Alice", session.currentTurn, "Alice")
  Gambler.ApplyRoll(session, "Alice", 40, 1, 100)
  session = Gambler.ApplyAnnouncement(session, Gambler.ParseAnnouncement("[KSOM] Alice rolled 40. Bob, /roll 40."))
  eq("deathroll step does not duplicate the turn", #session.deathTurns, 1)
  eq("deathroll current max follows the last roll", session.currentMax, 40)
  local buttons = Gambler.Buttons(session, "Bob")
  ok("deathroll roll is available on Bob's turn", buttons.roll == true)
  local aliceButtons = Gambler.Buttons(session, "Alice")
  ok("deathroll roll stays hidden off turn", aliceButtons.roll == false)
end

io.stdout:write(string.format("\n%d passed, %d failed\n", passed, failed))
if failed > 0 then
  os.exit(1)
end
