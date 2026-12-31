-- Local dealer simulation. No WoW UI APIs: this file can be unit-tested outside the game.
-- The simulation never sends chat or addon messages and never writes the saved database.

local Simulate = {}

Simulate.DEALER_ROLL = 67
Simulate.MAX_BOTS = 10
Simulate.ENTRY_SECONDS = 3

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

local addonName, ns = ...
if type(ns) == "table" then
  ns.Simulate = Simulate
else
  _G.KSOM_Simulate = Simulate
end

return Simulate
