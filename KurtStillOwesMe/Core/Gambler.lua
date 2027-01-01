-- Gambler-side round tracking for Kurt Owes Me Gold.
-- No WoW UI APIs: this file can be loaded and unit-tested outside the game.
-- Chat announcements and system /roll lines are the source of truth so a
-- gambler can follow a dealer who is still on an older addon version.

local Gambler = {}

Gambler.ADDON_PREFIX = "KSOMGAME"
Gambler.KURT_LIST_LINE = "Kurt: You're on the Kurt List, pal. Pay up first."
Gambler.MODES = {
  highlow = "High-Low",
  fun = "For Fun",
  deathroll = "Deathroll",
  practice = "Practice",
}

local function trim(value)
  if type(value) ~= "string" then
    return ""
  end
  return (value:gsub("^%s+", ""):gsub("%s+$", ""))
end

local function parseGold(text)
  if type(text) ~= "string" then
    return nil
  end
  return tonumber((text:gsub(",", "")))
end

local function shortKey(name)
  name = trim(name or "")
  local short = name:match("^([^%-]+)") or name
  return string.lower(short)
end

local function namesMatch(a, b)
  if not a or not b then
    return false
  end
  return shortKey(a) == shortKey(b)
end

local function copyList(list)
  local out = {}
  for i = 1, #(list or {}) do
    out[i] = list[i]
  end
  return out
end

function Gambler.ModeLabel(session)
  session = session or {}
  if session.practice then
    return Gambler.MODES.practice
  end
  if session.mode == "deathroll" and session.forFun then
    return "For Fun Deathroll"
  end
  if session.mode == "deathroll" then
    return Gambler.MODES.deathroll
  end
  if session.forFun then
    return Gambler.MODES.fun
  end
  return Gambler.MODES.highlow
end

function Gambler.StatsKey(session)
  session = session or {}
  if session.practice or (session.result and session.result.practice) then
    return "practice"
  end
  if session.mode == "deathroll" then
    return "deathroll"
  end
  if session.forFun then
    return "fun"
  end
  return "highlow"
end

function Gambler.ParseAnnouncement(message)
  local text = trim(message)
  if text == "" then
    return nil
  end
  if text == Gambler.KURT_LIST_LINE or text:find("You're on the Kurt List", 1, true) or text:find("You're on the .+, pal%. Pay up first%.") then
    return { kind = "kurtlist" }
  end
  if not text:match("^%[KSOM%]") then
    return nil
  end
  if text:find("Download the addon as a gambler", 1, true) then
    return { kind = "plug" }
  end
  if text:match("^%[KSOM%] Round cancelled%.") or text:match("^%[KSOM%] Not enough players joined%. Round cancelled%.") then
    return { kind = "cancel" }
  end

  local entrySeconds = text:match("%((%d+)s%)")
  entrySeconds = entrySeconds and tonumber(entrySeconds) or nil

  local deathWager = text:match("^%[KSOM%] Deathroll is open for ([%d,]+)g")
  if deathWager then
    return { kind = "open", mode = "deathroll", forFun = false, wager = parseGold(deathWager), entrySeconds = entrySeconds }
  end
  if text:match("^%[KSOM%] For Fun deathroll!") then
    return { kind = "open", mode = "deathroll", forFun = true, entrySeconds = entrySeconds }
  end
  if text:match("^%[KSOM%] For Fun round!") then
    return { kind = "open", mode = "highlow", forFun = true, entrySeconds = entrySeconds }
  end
  local casino, wager = text:match("^%[KSOM%] (.+) is open for ([%d,]+)g")
  if casino and wager then
    return {
      kind = "open",
      mode = "highlow",
      forFun = false,
      casinoName = casino,
      wager = parseGold(wager),
      entrySeconds = entrySeconds,
    }
  end

  local count, range = text:match("^%[KSOM%] (%d+) players? are in%. Everyone roll /roll (%d+) now!")
  if not count then
    count, range = text:match("^%[KSOM%] (%d+) player is in%. Everyone roll /roll (%d+) now!")
  end
  if count and range then
    return { kind = "start", count = tonumber(count), range = tonumber(range) }
  end

  local first, deathRange = text:match("^%[KSOM%] Deathroll! .-: (.+) goes first%. .-, /roll (%d+)%.")
  if first and deathRange then
    return { kind = "death_start", first = first, range = tonumber(deathRange) }
  end

  local roller, roll, nextPlayer, nextRange = text:match("^%[KSOM%] (.+) rolled (%d+)%. (.+), /roll (%d+)%.")
  if roller and roll and nextPlayer and nextRange then
    return {
      kind = "death_step",
      roller = roller,
      roll = tonumber(roll),
      nextPlayer = nextPlayer,
      range = tonumber(nextRange),
    }
  end

  local waiting = text:match("^%[KSOM%] Still waiting on: (.+)$")
  if waiting then
    local names = {}
    for name in waiting:gmatch("[^,]+") do
      names[#names + 1] = trim(name)
    end
    local last = names[#names]
    if last then
      local cleaned = last:match("^(.-)%s+[%w][%w%s]*:%s.+$")
      if cleaned and cleaned ~= "" then
        names[#names] = trim(cleaned)
      end
    end
    return { kind = "remind", names = names }
  end

  local deathWait, deathWaitRange = text:match("^%[KSOM%] Deathroll: waiting on (.+) to /roll (%d+)%.")
  if deathWait and deathWaitRange then
    return { kind = "death_remind", name = deathWait, range = tonumber(deathWaitRange) }
  end

  local tieNames, tieRange = text:match("^%[KSOM%] Tie%-breaker! (.+) — /roll (%d+) again%.")
  if not tieNames then
    tieNames, tieRange = text:match("^%[KSOM%] Tie%-breaker! (.+) %- /roll (%d+) again%.")
  end
  if tieNames and tieRange then
    local names = {}
    for name in tieNames:gmatch("[^,]+") do
      names[#names + 1] = trim(name)
    end
    return { kind = "tie", names = names, range = tonumber(tieRange) }
  end

  local pushRoll = text:match("^%[KSOM%] Everyone rolled ([%d,]+)%. Push")
  if pushRoll then
    return { kind = "result", push = true, high = parseGold(pushRoll), forFun = text:find("bragging rights", 1, true) ~= nil }
  end

  local practicePlayer, practiceRoll = text:match("^%[KSOM%] Solo practice round%. (.+) rolled ([%d,]+)%.")
  if practicePlayer then
    return {
      kind = "result",
      practice = true,
      player = practicePlayer,
      high = parseGold(practiceRoll),
    }
  end
  local funPracticePlayer, funPracticeRoll = text:match("^%[KSOM%] Solo For Fun practice%. (.+) rolled ([%d,]+)%.")
  if funPracticePlayer then
    return {
      kind = "result",
      practice = true,
      forFun = true,
      player = funPracticePlayer,
      high = parseGold(funPracticeRoll),
    }
  end

  local deathLoser, deathOwes, deathWinner, deathPay = text:match("^%[KSOM%] (.+) rolled 1%. (.+) owes (.+) ([%d,]+)g%.")
  if deathLoser then
    return {
      kind = "result",
      deathroll = true,
      loser = deathLoser,
      winner = deathWinner,
      payout = parseGold(deathPay),
    }
  end
  local forfeitLoser, forfeitOwes, forfeitWinner, forfeitPay = text:match("^%[KSOM%] (.+) left the deathroll%. (.+) owes (.+) ([%d,]+)g%.")
  if forfeitLoser then
    return {
      kind = "result",
      deathroll = true,
      forfeit = true,
      loser = forfeitLoser,
      winner = forfeitWinner,
      payout = parseGold(forfeitPay),
    }
  end
  local funDeathLoser, funDeathWinner = text:match("^%[KSOM%] (.+) rolled 1%. (.+) takes the deathroll bragging rights%.")
  if funDeathLoser then
    return {
      kind = "result",
      deathroll = true,
      forFun = true,
      loser = funDeathLoser,
      winner = funDeathWinner,
      payout = 0,
    }
  end

  local winner, high, loser, low, oweLoser, oweWinner, payout = text:match(
    "^%[KSOM%] (.+) rolled ([%d,]+), (.+) rolled ([%d,]+)%. (.+) owes (.+) ([%d,]+)g!"
  )
  if winner then
    return {
      kind = "result",
      winner = winner,
      loser = loser,
      high = parseGold(high),
      low = parseGold(low),
      payout = parseGold(payout),
    }
  end
  local funWinner, funHigh, funLoser, funLow, funChamp = text:match(
    "^%[KSOM%] (.+) rolled ([%d,]+), (.+) rolled ([%d,]+)%. (.+) wins bragging rights!"
  )
  if funWinner then
    return {
      kind = "result",
      forFun = true,
      winner = funWinner,
      loser = funLoser,
      high = parseGold(funHigh),
      low = parseGold(funLow),
      payout = 0,
    }
  end

  return { kind = "other", text = text }
end

function Gambler.NewSession()
  return {
    active = false,
    state = "idle",
    mode = "highlow",
    forFun = false,
    practice = false,
    casinoName = nil,
    dealerName = "Kurt",
    dealerTitle = "Undermine casino dealer",
    dealer = nil,
    channel = nil,
    wager = nil,
    range = nil,
    currentMax = nil,
    currentTurn = nil,
    entrants = {},
    rolls = {},
    deathTurns = {},
    tieNames = {},
    result = nil,
    onKurtList = false,
    statsRecorded = false,
  }
end

local function findEntrant(session, name)
  for i = 1, #session.entrants do
    if namesMatch(session.entrants[i], name) then
      return i, session.entrants[i]
    end
  end
  return nil
end

local function addEntrant(session, name)
  name = trim(name)
  if name == "" or findEntrant(session, name) then
    return
  end
  session.entrants[#session.entrants + 1] = name
end

local function removeEntrant(session, name)
  local index = findEntrant(session, name)
  if not index then
    return
  end
  table.remove(session.entrants, index)
  session.rolls[name] = nil
end

function Gambler.ApplyAnnouncement(session, event, meta)
  session = session or Gambler.NewSession()
  meta = meta or {}
  if not event then
    return session, false
  end
  if event.kind == "plug" or event.kind == "other" then
    return session, false
  end
  if event.kind == "kurtlist" then
    session.onKurtList = true
    return session, true
  end
  if event.kind == "open" then
    session = Gambler.NewSession()
    session.active = true
    session.state = "entries"
    session.mode = event.mode or "highlow"
    session.forFun = event.forFun and true or false
    session.casinoName = event.casinoName
    session.dealerName = event.dealerName or session.dealerName
    session.dealerTitle = event.dealerTitle or session.dealerTitle
    session.wager = event.wager
    session.dealer = meta.sender
    session.channel = meta.channel
    session.entrySeconds = event.entrySeconds
    session.entryLeft = event.entrySeconds
    return session, true
  end
  if not session.active then
    return session, false
  end
  if event.kind == "start" then
    session.state = "rolling"
    session.entryLeft = nil
    session.range = event.range
    session.practice = (event.count or 0) <= 1
    session.rolls = {}
    session.tieNames = {}
    return session, true
  end
  if event.kind == "death_start" then
    session.state = "rolling"
    session.entryLeft = nil
    session.mode = "deathroll"
    session.range = event.range
    session.currentMax = event.range
    session.currentTurn = event.first
    session.deathTurns = {}
    addEntrant(session, event.first)
    return session, true
  end
  if event.kind == "death_step" then
    session.state = "rolling"
    session.currentTurn = event.nextPlayer
    session.currentMax = event.range
    local last = session.deathTurns[#session.deathTurns]
    if not last or not namesMatch(last.name, event.roller) or last.roll ~= event.roll then
      session.deathTurns[#session.deathTurns + 1] = {
        name = event.roller,
        roll = event.roll,
        max = event.range,
      }
    end
    session.rolls[event.roller] = event.roll
    addEntrant(session, event.roller)
    addEntrant(session, event.nextPlayer)
    return session, true
  end
  if event.kind == "remind" then
    return session, true
  end
  if event.kind == "death_remind" then
    session.currentTurn = event.name
    session.currentMax = event.range
    return session, true
  end
  if event.kind == "tie" then
    session.state = "tie"
    session.range = event.range or session.range
    session.tieNames = copyList(event.names)
    for i = 1, #session.tieNames do
      session.rolls[session.tieNames[i]] = nil
    end
    return session, true
  end
  if event.kind == "cancel" then
    session.state = "cancelled"
    session.active = false
    session.result = nil
    session.entryLeft = nil
    return session, true
  end
  if event.kind == "result" then
    session.state = "complete"
    session.active = false
    session.practice = event.practice and true or session.practice
    session.forFun = event.forFun and true or session.forFun
    session.result = event
    if event.winner then
      addEntrant(session, event.winner)
    end
    if event.loser then
      addEntrant(session, event.loser)
    end
    if event.player then
      addEntrant(session, event.player)
    end
    return session, true
  end
  return session, false
end

function Gambler.ApplyJoin(session, playerName, message)
  if not session or not session.active then
    return session, false
  end
  local text = trim(message)
  if session.state == "entries" then
    if text == "1" then
      addEntrant(session, playerName)
      return session, true
    end
    if text == "-1" then
      removeEntrant(session, playerName)
      return session, true
    end
  end
  if session.mode == "deathroll" and session.state == "rolling" and text == "-1" then
    removeEntrant(session, playerName)
    return session, true
  end
  return session, false
end

function Gambler.ApplyRoll(session, name, roll, minRoll, maxRoll)
  if not session or (session.state ~= "rolling" and session.state ~= "tie") then
    return session, false
  end
  name = trim(name)
  roll = tonumber(roll)
  maxRoll = tonumber(maxRoll)
  if name == "" or not roll then
    return session, false
  end
  local expected = session.currentMax or session.range
  if expected and maxRoll and maxRoll ~= expected then
    return session, false
  end
  if session.mode == "deathroll" then
    local last = session.deathTurns[#session.deathTurns]
    if last and namesMatch(last.name, name) and last.roll == roll then
      return session, true
    end
    if session.currentTurn and not namesMatch(session.currentTurn, name) then
      return session, false
    end
    session.rolls[name] = roll
    session.deathTurns[#session.deathTurns + 1] = { name = name, roll = roll, max = expected }
    if roll > 1 then
      session.currentMax = roll
    end
    addEntrant(session, name)
    return session, true
  end
  if session.state == "tie" and #session.tieNames > 0 then
    local tied = false
    for i = 1, #session.tieNames do
      if namesMatch(session.tieNames[i], name) then
        tied = true
        break
      end
    end
    if not tied then
      return session, false
    end
  elseif not findEntrant(session, name) then
    addEntrant(session, name)
  end
  session.rolls[name] = roll
  return session, true
end

function Gambler.Pending(session)
  session = session or {}
  local pending = {}
  if session.mode == "deathroll" and session.state == "rolling" then
    if session.currentTurn then
      pending[1] = session.currentTurn
    end
    return pending
  end
  local names = session.state == "tie" and session.tieNames or session.entrants
  for i = 1, #(names or {}) do
    local name = names[i]
    if session.rolls[name] == nil then
      pending[#pending + 1] = name
    end
  end
  return pending
end

function Gambler.RollRange(session)
  session = session or {}
  if session.mode == "deathroll" then
    return session.currentMax or session.range or session.startRoll or session.wager
  end
  return session.range or session.wager
end

local DEALER_STATE = {
  ACCEPTING_ENTRIES = "entries",
  ROLLING = "rolling",
  TIEBREAKER = "tie",
  COMPLETE = "complete",
  IDLE = "idle",
}

function Gambler.SessionFromDealer(snapshot)
  snapshot = snapshot or {}
  local session = {
    active = snapshot.state ~= nil and snapshot.state ~= "IDLE",
    state = DEALER_STATE[snapshot.state] or "idle",
    mode = snapshot.mode or (snapshot.deathroll and "deathroll" or "highlow"),
    wager = snapshot.wager,
    range = snapshot.wager,
    startRoll = snapshot.startRoll,
    currentMax = snapshot.currentMax,
    currentTurn = snapshot.currentTurn,
    forFun = snapshot.forFun and true or false,
    practice = snapshot.practice and true or false,
    entrants = {},
    rolls = {},
    tieNames = {},
    deathTurns = {},
  }
  for i = 1, #(snapshot.entrants or {}) do
    local entry = snapshot.entrants[i]
    local name = entry.name
    session.entrants[#session.entrants + 1] = name
    if session.state == "tie" then
      if entry.tieRoll ~= nil then
        session.rolls[name] = entry.tieRoll
      end
      if entry.status == "tie_waiting" or entry.status == "tie_rolled" then
        session.tieNames[#session.tieNames + 1] = name
      end
    elseif entry.roll ~= nil then
      session.rolls[name] = entry.roll
    end
  end
  return session
end

function Gambler.CanRoll(session, playerName)
  local buttons = Gambler.Buttons(session, playerName)
  local range = Gambler.RollRange(session)
  return buttons.roll == true and tonumber(range) ~= nil, tonumber(range)
end

function Gambler.Buttons(session, playerName)
  session = session or {}
  local buttons = { join = false, optOut = false, roll = false }
  if not session.active then
    return buttons
  end
  local joined = findEntrant(session, playerName) ~= nil
  if session.state == "entries" then
    buttons.join = not joined and not session.onKurtList
    buttons.optOut = joined
    return buttons
  end
  if session.state == "rolling" or session.state == "tie" then
    if session.mode == "deathroll" then
      buttons.optOut = joined
      local last = session.deathTurns and session.deathTurns[#session.deathTurns]
      local rolledThisTurn = last and namesMatch(last.name, playerName) and namesMatch(session.currentTurn, playerName)
      buttons.roll = joined and namesMatch(session.currentTurn, playerName) and not rolledThisTurn
      return buttons
    end
    local needsRoll = false
    local pending = Gambler.Pending(session)
    for i = 1, #pending do
      if namesMatch(pending[i], playerName) then
        needsRoll = true
        break
      end
    end
    buttons.roll = joined and needsRoll
  end
  return buttons
end

function Gambler.EmptyBucket()
  return { wins = 0, losses = 0, goldWon = 0, goldLost = 0, games = 0 }
end

Gambler.HISTORY_LIMIT = 100

function Gambler.EmptyStats()
  return {
    highlow = Gambler.EmptyBucket(),
    fun = Gambler.EmptyBucket(),
    deathroll = Gambler.EmptyBucket(),
    practice = Gambler.EmptyBucket(),
  }
end

function Gambler.HistoryEntry(session, playerName, stamp)
  session = session or {}
  stamp = stamp or {}
  local result = session.result or {}
  local payout = tonumber(result.payout) or 0
  if result.practice or result.push or session.forFun or result.forFun then
    payout = 0
  end
  local outcome = "played"
  if result.practice then
    outcome = "practice"
  elseif result.push then
    outcome = "push"
  elseif playerName and result.winner and shortKey(result.winner) == shortKey(playerName) then
    outcome = "win"
  elseif playerName and result.loser and shortKey(result.loser) == shortKey(playerName) then
    outcome = "loss"
  end
  return {
    time = stamp.time,
    date = stamp.date,
    kind = Gambler.StatsKey(session),
    typeLabel = Gambler.ModeLabel(session),
    wager = tonumber(session.wager or session.range or session.startRoll) or 0,
    entrants = copyList(session.entrants),
    winner = result.winner,
    high = result.high,
    loser = result.loser,
    low = result.low,
    payout = payout,
    player = playerName,
    outcome = outcome,
    forFun = session.forFun and true or false,
    practice = (session.practice or result.practice) and true or false,
    deathroll = session.mode == "deathroll",
  }
end

function Gambler.AppendHistory(history, entry)
  history = type(history) == "table" and history or {}
  history[#history + 1] = entry
  while #history > Gambler.HISTORY_LIMIT do
    table.remove(history, 1)
  end
  return history
end

function Gambler.MigrateHistory(history)
  local migrated = {}
  if type(history) ~= "table" then
    return migrated
  end
  local start = 1
  if #history > Gambler.HISTORY_LIMIT then
    start = #history - Gambler.HISTORY_LIMIT + 1
  end
  for i = start, #history do
    if type(history[i]) == "table" then
      migrated[#migrated + 1] = history[i]
    end
  end
  return migrated
end

function Gambler.MigrateStats(stats)
  local migrated = Gambler.EmptyStats()
  if type(stats) ~= "table" then
    return migrated
  end
  for key, bucket in pairs(migrated) do
    local saved = stats[key]
    if type(saved) == "table" then
      bucket.wins = tonumber(saved.wins) or 0
      bucket.losses = tonumber(saved.losses) or 0
      bucket.goldWon = tonumber(saved.goldWon) or 0
      bucket.goldLost = tonumber(saved.goldLost) or 0
      bucket.games = tonumber(saved.games) or 0
    end
  end
  return migrated
end

function Gambler.ApplyPersonalResult(stats, session, playerName)
  stats = Gambler.MigrateStats(stats)
  session = session or {}
  local result = session.result
  if session.simulation or not result or session.statsRecorded then
    return stats, false
  end
  local key = Gambler.StatsKey(session)
  local bucket = stats[key]
  bucket.games = bucket.games + 1
  if result.practice or result.push then
    session.statsRecorded = true
    return stats, true
  end
  local payout = tonumber(result.payout) or 0
  if namesMatch(result.winner, playerName) then
    bucket.wins = bucket.wins + 1
    bucket.goldWon = bucket.goldWon + payout
  elseif namesMatch(result.loser, playerName) then
    bucket.losses = bucket.losses + 1
    bucket.goldLost = bucket.goldLost + payout
  end
  session.statsRecorded = true
  return stats, true
end

function Gambler.Net(bucket)
  bucket = bucket or {}
  return (tonumber(bucket.goldWon) or 0) - (tonumber(bucket.goldLost) or 0)
end

function Gambler.Summary(stats, filter)
  stats = Gambler.MigrateStats(stats)
  if filter and filter ~= "all" and stats[filter] then
    local bucket = stats[filter]
    return {
      wins = bucket.wins,
      losses = bucket.losses,
      goldWon = bucket.goldWon,
      goldLost = bucket.goldLost,
      games = bucket.games,
      net = Gambler.Net(bucket),
    }
  end
  local total = Gambler.EmptyBucket()
  for _, bucket in pairs(stats) do
    total.wins = total.wins + bucket.wins
    total.losses = total.losses + bucket.losses
    total.goldWon = total.goldWon + bucket.goldWon
    total.goldLost = total.goldLost + bucket.goldLost
    total.games = total.games + bucket.games
  end
  total.net = Gambler.Net(total)
  return total
end

function Gambler.IsDealing(engine)
  if not engine or not engine.GetState then
    return false
  end
  local state = engine:GetState()
  return state ~= nil and state ~= "IDLE"
end

local addonName, ns = ...
if type(ns) == "table" then
  ns.Gambler = Gambler
else
  _G.KSOM_Gambler = Gambler
end

return Gambler
