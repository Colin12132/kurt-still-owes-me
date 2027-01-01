-- Local dealer simulation. No WoW UI APIs: this file can be unit-tested outside the game.
-- The simulation never sends chat or addon messages and never writes the saved database.

local Simulate = {}

Simulate.DEALER_ROLL = 67
Simulate.MAX_BOTS = 10
Simulate.ENTRY_SECONDS = 5
Simulate.FAKE_DEALER = "SimDealer"

local BOT_NAMES = {
  "SimAnn",
  "SimBob",
  "SimCara",
  "SimDex",
  "SimEve",
  "SimFay",
  "SimGus",
  "SimHal",
  "SimIvy",
  "SimJem",
}

function Simulate.ClampBots(count)
  count = math.floor(tonumber(count) or 0)
  if count < 0 then
    return 0
  end
  if count > Simulate.MAX_BOTS then
    return Simulate.MAX_BOTS
  end
  return count
end

function Simulate.BotName(index)
  return BOT_NAMES[index] or ("SimBot" .. tostring(index))
end

function Simulate.RealRoundActive(state)
  return state == "ACCEPTING_ENTRIES" or state == "ROLLING" or state == "TIEBREAKER"
end

-- Dealer button enablement for a real engine state. A live simulation forces
-- Open Entries off; after the sim ends, simActive is false and idle rules apply.
function Simulate.DealerControls(state, simActive)
  state = state or "IDLE"
  local idleOrDone = state == "IDLE" or state == "COMPLETE"
  local locked = state ~= "IDLE" and state ~= "COMPLETE"
  return {
    open = idleOrDone and not simActive,
    start = state == "ACCEPTING_ENTRIES",
    remind = state == "ROLLING" or state == "TIEBREAKER",
    finish = state == "ROLLING" or state == "TIEBREAKER",
    cancel = not idleOrDone,
    channel = not locked,
    mode = not locked,
    simulate = not simActive and not Simulate.RealRoundActive(state),
  }
end

-- The dealer's simulated roll is always 67.
-- If 67 is above the current range max, clamp to that max so the roll stays legal.
-- Deathroll example: once the current max is below 67, the dealer roll becomes that max.
function Simulate.DealerRoll(maxRoll, deathroll)
  maxRoll = math.floor(tonumber(maxRoll) or Simulate.DEALER_ROLL)
  if maxRoll < 1 then
    maxRoll = 1
  end
  local roll = Simulate.DEALER_ROLL
  if roll > maxRoll then
    roll = maxRoll
  end
  -- A clamped 67 that equals the current deathroll max would repeat forever.
  -- Step down by 1 so a deathroll can still reach 1. The unclamped dealer roll stays 67.
  if deathroll and roll >= maxRoll and maxRoll > 1 then
    roll = maxRoll - 1
  end
  if roll < 1 then
    roll = 1
  end
  return roll
end

-- Scripted rolls for all 10 bots. Odd bots stay under 67, even bots roll over.
-- The first bot rolls 90 when the player should lose.
Simulate.BOT_PRESET_ROLLS = { 21, 72, 23, 74, 25, 76, 27, 78, 29, 80 }
Simulate.FIRST_BOT_DELAY = 0.6
Simulate.BOT_ROLL_GAP = 0.7
Simulate.WATCHDOG_EXTRA = 2

function Simulate.BotPresetRoll(botIndex, maxRoll, playerLoses)
  maxRoll = math.floor(tonumber(maxRoll) or 100)
  if maxRoll < 1 then
    maxRoll = 1
  end
  botIndex = math.floor(tonumber(botIndex) or 1)
  if botIndex < 1 then
    botIndex = 1
  end
  local slot = ((botIndex - 1) % Simulate.MAX_BOTS) + 1
  local roll
  if playerLoses and slot == 1 then
    roll = 90
  else
    roll = Simulate.BOT_PRESET_ROLLS[slot] or (20 + slot)
  end
  if roll > maxRoll then
    roll = maxRoll
  end
  if roll == Simulate.DEALER_ROLL and roll > 1 then
    roll = roll - 1
  end
  if roll < 1 then
    roll = 1
  end
  return roll
end

function Simulate.WatchdogDelay(botCount, firstDelay)
  botCount = Simulate.ClampBots(botCount)
  firstDelay = tonumber(firstDelay) or Simulate.FIRST_BOT_DELAY
  local last = firstDelay
  if botCount > 1 then
    last = firstDelay + (botCount - 1) * Simulate.BOT_ROLL_GAP
  elseif botCount == 0 then
    last = 0
  end
  return last + Simulate.WATCHDOG_EXTRA
end

function Simulate.PendingBotNames(engine, playerName)
  local names = {}
  if not engine or not engine.GetPendingRollers then
    return names
  end
  local pending = engine:GetPendingRollers()
  for i = 1, #pending do
    local name = pending[i]
    if name and name ~= playerName and not Simulate.IsOwnMessage(name, playerName) then
      names[#names + 1] = name
    end
  end
  return names
end

-- Used by the sim watchdog. Rolls every bot that is still waiting. The local
-- player is never auto-rolled.
function Simulate.ForcePendingBotRolls(engine, playerName, playerLoses)
  local rolled = {}
  if not engine or not engine.GetState then
    return rolled
  end
  local guard = 0
  while guard < 40 do
    local state = engine:GetState()
    if state ~= "ROLLING" and state ~= "TIEBREAKER" then
      break
    end
    local bots = Simulate.PendingBotNames(engine, playerName)
    if #bots == 0 then
      break
    end
    local name = bots[1]
    if engine.mode == "deathroll" then
      local turn = engine.currentTurn and engine.entrants[engine.currentTurn]
      if not turn or turn.name ~= name then
        break
      end
    end
    local maxRoll = engine.wager
    if engine.mode == "deathroll" then
      maxRoll = engine.currentMax or engine.startRoll or engine.wager
    end
    local preset = Simulate.BotPresetRoll(Simulate.BotIndex(name), maxRoll, playerLoses)
    Simulate.ApplyRoll(engine, name, preset)
    rolled[#rolled + 1] = name
    guard = guard + 1
  end
  return rolled
end

function Simulate.BotIndex(name)
  for i = 1, #BOT_NAMES do
    if BOT_NAMES[i] == name then
      return i
    end
  end
  return 1
end

function Simulate.BotRoll(maxRoll, random)
  maxRoll = math.floor(tonumber(maxRoll) or 1)
  if maxRoll < 1 then
    maxRoll = 1
  end
  random = random or math.random
  local roll = random(maxRoll)
  roll = math.floor(tonumber(roll) or 1)
  if roll < 1 then
    roll = 1
  end
  if roll > maxRoll then
    roll = maxRoll
  end
  return roll
end

function Simulate.RollMessage(format, name, roll, minRoll, maxRoll)
  format = format or "%s rolls %d (%d-%d)"
  local ok, message = pcall(string.format, format, name, roll, minRoll or 1, maxRoll)
  if ok and type(message) == "string" then
    return message
  end
  return string.format("%s rolls %d (%d-%d)", name, roll, minRoll or 1, maxRoll)
end

function Simulate.ApplyRoll(engine, name, roll)
  if not engine or not engine.HandleRollMessage then
    return "ignored"
  end
  local maxRoll = engine.wager
  if engine.mode == "deathroll" then
    maxRoll = engine.currentMax or engine.startRoll or engine.wager
  end
  local message = Simulate.RollMessage(engine.rollFormat, name, roll, 1, maxRoll)
  return engine:HandleRollMessage(message)
end

local loadedName, loadedNs = ...

local function gamblerApi()
  if type(loadedNs) == "table" and loadedNs.Gambler then
    return loadedNs.Gambler
  end
  return _G.KSOM_Gambler
end

local JOIN_EVENTS = {
  CHAT_MSG_SAY = true,
  CHAT_MSG_PARTY = true,
  CHAT_MSG_PARTY_LEADER = true,
  CHAT_MSG_RAID = true,
  CHAT_MSG_RAID_LEADER = true,
  CHAT_MSG_GUILD = true,
}

local function shortKey(name)
  name = tostring(name or "")
  local short = name:match("^([^%-]+)") or name
  return string.lower(short)
end

function Simulate.IsOwnMessage(sender, playerName)
  if not sender or not playerName or sender == "" or playerName == "" then
    return false
  end
  return shortKey(sender) == shortKey(playerName)
end

-- During a simulation, only the local player's own "1" or "-1" joins or leaves.
-- Other people's chat is ignored. Nothing is sent back to chat.
function Simulate.HandlePlayerChat(engine, event, message, sender, playerName)
  if not engine or not JOIN_EVENTS[event] then
    return "ignored"
  end
  if not Simulate.IsOwnMessage(sender, playerName) then
    return "ignored"
  end
  local text = tostring(message or ""):gsub("^%s+", ""):gsub("%s+$", "")
  if text ~= "1" and text ~= "-1" then
    return "ignored"
  end
  return engine:HandleChat(playerName, text)
end

function Simulate.GamblerMeta()
  return {
    sender = Simulate.FAKE_DEALER,
    channel = "SIM",
    simulation = true,
  }
end

local function markSimulation(session)
  session = session or {}
  session.simulation = true
  session.source = "simulation"
  session.dealer = Simulate.FAKE_DEALER
  return session
end

-- Rebuild the gambler session from the local sim engine by injecting the same
-- events a real dealer would announce. Nothing is sent to chat or addon channels.
function Simulate.GamblerSessionFromEngine(engine, options)
  options = options or {}
  local Gambler = gamblerApi()
  if not Gambler or not engine or not engine.GetSnapshot then
    return markSimulation(Gambler and Gambler.NewSession and Gambler.NewSession() or { active = false, state = "idle" })
  end
  local snapshot = engine:GetSnapshot()
  local session = Gambler.NewSession()
  if not snapshot.state or snapshot.state == "IDLE" then
    return markSimulation(session)
  end

  session = Gambler.ApplyAnnouncement(session, {
    kind = "open",
    mode = snapshot.mode or "highlow",
    forFun = snapshot.forFun and true or false,
    casinoName = options.casinoName,
    dealerName = options.dealerName,
    dealerTitle = options.dealerTitle,
    wager = snapshot.wager,
    entrySeconds = options.entrySeconds or Simulate.ENTRY_SECONDS,
  }, Simulate.GamblerMeta())
  markSimulation(session)
  if options.entryLeft ~= nil then
    session.entryLeft = options.entryLeft
  end

  for i = 1, #(snapshot.entrants or {}) do
    Gambler.ApplyJoin(session, snapshot.entrants[i].name, "1")
  end

  if snapshot.state == "ACCEPTING_ENTRIES" then
    return session
  end

  if snapshot.deathroll then
    local first = snapshot.firstPlayer or (snapshot.entrants[1] and snapshot.entrants[1].name)
    Gambler.ApplyAnnouncement(session, {
      kind = "death_start",
      first = first,
      range = snapshot.startRoll or snapshot.wager,
    }, Simulate.GamblerMeta())
    session.currentTurn = snapshot.currentTurn or session.currentTurn
    session.currentMax = snapshot.currentMax or session.currentMax
  else
    Gambler.ApplyAnnouncement(session, {
      kind = "start",
      count = #(snapshot.entrants or {}),
      range = snapshot.wager,
    }, Simulate.GamblerMeta())
  end

  if snapshot.state == "TIEBREAKER" then
    local names = {}
    for i = 1, #(snapshot.entrants or {}) do
      local entry = snapshot.entrants[i]
      if entry.status == "tie_waiting" or entry.status == "tie_rolled" then
        names[#names + 1] = entry.name
      end
    end
    Gambler.ApplyAnnouncement(session, {
      kind = "tie",
      names = names,
      range = snapshot.wager,
    }, Simulate.GamblerMeta())
  end

  for i = 1, #(snapshot.entrants or {}) do
    local entry = snapshot.entrants[i]
    local roll = entry.tieRoll or entry.roll
    if roll ~= nil then
      local maxRoll = snapshot.wager
      if snapshot.deathroll then
        maxRoll = snapshot.currentMax or snapshot.startRoll or snapshot.wager
      end
      -- Deathroll turn checks would reject out-of-order replay. Record the roll directly.
      if snapshot.deathroll then
        session.rolls[entry.name] = roll
      else
        Gambler.ApplyRoll(session, entry.name, roll, 1, maxRoll)
      end
    end
  end

  if snapshot.state == "COMPLETE" and snapshot.result then
    local result = snapshot.result
    session = Gambler.ApplyAnnouncement(session, {
      kind = "result",
      winner = result.winner,
      loser = result.loser,
      high = result.high,
      low = result.low,
      payout = result.payout,
      push = result.push,
      practice = result.practice,
      forFun = result.forFun,
      player = result.player,
      deathroll = result.deathroll,
    }, Simulate.GamblerMeta())
    session.result = result
    markSimulation(session)
  end

  session.entryLeft = snapshot.state == "ACCEPTING_ENTRIES" and (options.entryLeft or session.entryLeft) or nil
  return markSimulation(session)
end

-- Synchronous dealer-view simulation for tests. Ten bots join, rolls happen,
-- and the engine result is the winner the pop-up would show.
function Simulate.RunDealerView(options)
  options = options or {}
  local Engine = options.engineModule or _G.KSOM_Engine
  local player = options.playerName or "Colin"
  local bots = Simulate.ClampBots(options.botCount or 10)
  local wager = tonumber(options.wager) or 100
  local engine = Engine.new({ simulation = true, rollFormat = "%s rolls %d (%d-%d)" })
  engine:OpenEntries(wager, "RAID", false, { mode = "highlow" })
  engine.simulation = true
  local opened = engine:GetSnapshot()
  if options.joinPlayer ~= false then
    engine:HandleChat(player, "1")
  end
  for i = 1, bots do
    engine:HandleChat(Simulate.BotName(i), "1")
  end
  local filled = engine:GetSnapshot()
  engine:StartRolls()
  if options.joinPlayer ~= false then
    Simulate.ApplyRoll(engine, player, Simulate.DealerRoll(wager, false))
  end
  local guard = 0
  while engine:GetState() ~= "COMPLETE" and guard < 40 do
    local pending = engine:GetPendingRollers()
    if #pending == 0 then
      break
    end
    Simulate.ApplyRoll(engine, pending[1], Simulate.BotRoll(wager, options.random or function()
      return 15 + (guard % 40)
    end))
    guard = guard + 1
  end
  return {
    engine = engine,
    opened = opened,
    filled = filled,
    finished = engine:GetSnapshot(),
    winnerShown = engine.result ~= nil and engine.result.winner ~= nil,
  }
end

-- Synchronous gambler-view simulation for tests. The UI runner uses the same
-- session builder and steps the engine on timers.
function Simulate.RunGamblerView(options)
  options = options or {}
  local Engine = options.engineModule or _G.KSOM_Engine
  local player = options.playerName or "Colin"
  local bots = Simulate.ClampBots(options.botCount or 1)
  local wager = tonumber(options.wager) or 100
  local engine = Engine.new({ simulation = true, rollFormat = "%s rolls %d (%d-%d)" })
  engine:OpenEntries(wager, "RAID", options.forFun and true or false, { mode = options.mode or "highlow" })
  engine.simulation = true

  local function sessionNow(entryLeft)
    return Simulate.GamblerSessionFromEngine(engine, {
      casinoName = options.casinoName or "Lucky Shoe",
      dealerName = options.dealerName or "Kurt",
      entryLeft = entryLeft,
    })
  end

  local opened = sessionNow(Simulate.ENTRY_SECONDS)
  engine:HandleChat(player, "1")
  local joined = sessionNow(Simulate.ENTRY_SECONDS)
  for i = 1, bots do
    engine:HandleChat(Simulate.BotName(i), "1")
  end
  local filled = sessionNow(0)
  engine:StartRolls()
  local rolling = sessionNow(nil)
  local playerRoll = Simulate.DealerRoll(wager, false)
  Simulate.ApplyRoll(engine, player, playerRoll)
  local afterPlayer = sessionNow(nil)
  local guard = 0
  while engine:GetState() ~= "COMPLETE" and guard < 40 do
    local pending = engine:GetPendingRollers()
    local nextName
    for i = 1, #pending do
      if pending[i] ~= player then
        nextName = pending[i]
        break
      end
    end
    if not nextName then
      break
    end
    Simulate.ApplyRoll(engine, nextName, Simulate.BotRoll(wager, options.random or function()
      return 20
    end))
    guard = guard + 1
  end
  local finished = sessionNow(nil)
  return {
    engine = engine,
    opened = opened,
    joined = joined,
    filled = filled,
    rolling = rolling,
    afterPlayer = afterPlayer,
    finished = finished,
    playerRoll = playerRoll,
  }
end

if type(loadedNs) == "table" then
  loadedNs.Simulate = Simulate
else
  _G.KSOM_Simulate = Simulate
end

return Simulate
