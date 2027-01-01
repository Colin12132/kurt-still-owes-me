-- Loot-style roll pop-up rules and reel timing.
-- No WoW UI APIs: this file can be unit-tested outside the game.

local LootRoll = {}

LootRoll.SPIN_SECONDS = 1.2
LootRoll.LAND_SECONDS = 0.4
LootRoll.HOLD_SECONDS = 2
LootRoll.TIMEOUT_SECONDS = 3
LootRoll.DICE_UP = "Interface\\Buttons\\UI-GroupLoot-Dice-Up"
LootRoll.DICE_DOWN = "Interface\\Buttons\\UI-GroupLoot-Dice-Down"
LootRoll.DICE_HIGHLIGHT = "Interface\\Buttons\\UI-GroupLoot-Dice-Highlight"

local function shortKey(name)
  name = tostring(name or "")
  local short = name:match("^([^%-]+)") or name
  return string.lower(short)
end

local function namesMatch(a, b)
  if not a or not b or a == "" or b == "" then
    return false
  end
  return shortKey(a) == shortKey(b)
end

local function formatGold(amount)
  local n = math.floor(tonumber(amount) or 0)
  local digits = tostring(n)
  return digits:reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")
end

function LootRoll.IsEntrant(session, playerName)
  session = session or {}
  for i = 1, #(session.entrants or {}) do
    if namesMatch(session.entrants[i], playerName) then
      return true
    end
  end
  return false
end

function LootRoll.PlayerRoll(session, playerName)
  session = session or {}
  local rolls = session.rolls or {}
  for name, roll in pairs(rolls) do
    if namesMatch(name, playerName) then
      return roll
    end
  end
  return nil
end

function LootRoll.NeedsRoll(session, playerName)
  session = session or {}
  if not session.active then
    return false
  end
  if session.state ~= "rolling" and session.state ~= "tie" then
    return false
  end
  if not LootRoll.IsEntrant(session, playerName) then
    return false
  end
  if session.mode == "deathroll" then
    return namesMatch(session.currentTurn, playerName)
  end
  if session.state == "tie" then
    local tied = false
    for i = 1, #(session.tieNames or {}) do
      if namesMatch(session.tieNames[i], playerName) then
        tied = true
        break
      end
    end
    if not tied then
      return false
    end
  end
  return LootRoll.PlayerRoll(session, playerName) == nil
end

-- Show only for a locked-in entrant who still needs to roll.
function LootRoll.ShouldShow(session, playerName, enabled)
  if enabled == false then
    return false
  end
  return LootRoll.NeedsRoll(session, playerName)
end

function LootRoll.Caption(session)
  session = session or {}
  local range = session.range or session.wager or 100
  if session.mode == "deathroll" then
    range = session.currentMax or session.startRoll or range
    return "Deathroll · /roll " .. tostring(range)
  end
  if session.forFun then
    return "For Fun · /roll " .. tostring(range)
  end
  return "High-Low · " .. formatGold(session.wager or 0) .. "g"
end

function LootRoll.Icon(session)
  session = session or {}
  if session.forFun then
    return "Interface\\Buttons\\UI-GroupLoot-Dice-Up"
  end
  return 134400
end

function LootRoll.NewReel(maxRoll, random)
  maxRoll = math.floor(tonumber(maxRoll) or 100)
  if maxRoll < 1 then
    maxRoll = 1
  end
  return {
    maxRoll = maxRoll,
    phase = "idle",
    elapsed = 0,
    landElapsed = 0,
    display = "",
    result = nil,
    timedOut = false,
    random = random or math.random,
    tickGap = 0.04,
    sinceTick = 0,
  }
end

function LootRoll.Start(reel)
  if not reel then
    return
  end
  reel.phase = "spinning"
  reel.elapsed = 0
  reel.landElapsed = 0
  reel.result = nil
  reel.timedOut = false
  reel.display = reel.random(reel.maxRoll)
  reel.sinceTick = 0
end

function LootRoll.SetResult(reel, result)
  if not reel then
    return
  end
  if result == "?" then
    reel.result = "?"
    reel.timedOut = true
  else
    reel.result = math.floor(tonumber(result) or 0)
  end
  if reel.phase == "spinning" and reel.elapsed >= LootRoll.SPIN_SECONDS then
    reel.phase = "landing"
    reel.landElapsed = 0
  end
end

local function cycle(reel)
  local value = reel.random(reel.maxRoll)
  value = math.floor(tonumber(value) or 1)
  if value < 1 then
    value = 1
  end
  if value > reel.maxRoll then
    value = reel.maxRoll
  end
  reel.display = value
end

function LootRoll.Tick(reel, dt)
  if not reel or reel.phase == "idle" or reel.phase == "landed" or reel.phase == "timeout" then
    return reel
  end
  dt = tonumber(dt) or 0
  reel.elapsed = reel.elapsed + dt
  reel.sinceTick = (reel.sinceTick or 0) + dt

  if reel.phase == "spinning" then
    if reel.result == nil and reel.elapsed >= LootRoll.TIMEOUT_SECONDS then
      reel.result = "?"
      reel.timedOut = true
      reel.phase = "landing"
      reel.landElapsed = 0
    elseif reel.result ~= nil and reel.elapsed >= LootRoll.SPIN_SECONDS then
      reel.phase = "landing"
      reel.landElapsed = 0
    elseif reel.sinceTick >= reel.tickGap then
      reel.sinceTick = 0
      cycle(reel)
    end
  end

  if reel.phase == "landing" then
    reel.landElapsed = reel.landElapsed + dt
    local progress = reel.landElapsed / LootRoll.LAND_SECONDS
    if progress >= 1 then
      reel.display = reel.result
      reel.phase = reel.timedOut and "timeout" or "landed"
    else
      -- Slow the reel as it approaches the result.
      local gap = 0.05 + progress * 0.18
      if reel.sinceTick >= gap then
        reel.sinceTick = 0
        if progress > 0.72 then
          reel.display = reel.result
        else
          cycle(reel)
        end
      end
    end
  end

  return reel
end

function LootRoll.LandedNumber(reel)
  if not reel then
    return nil
  end
  if reel.phase == "landed" or reel.phase == "timeout" then
    return reel.display
  end
  return nil
end

function LootRoll.ResultText(reel)
  local landed = LootRoll.LandedNumber(reel)
  if landed == nil then
    return nil
  end
  if landed == "?" then
    return "You rolled ?"
  end
  return "You rolled " .. tostring(landed)
end

function LootRoll.PlayerWon(result, playerName)
  if not result or not playerName then
    return nil
  end
  if result.winner and namesMatch(result.winner, playerName) then
    return true
  end
  if result.loser and namesMatch(result.loser, playerName) then
    return false
  end
  return nil
end

local loadedName, loadedNs = ...
if type(loadedNs) == "table" then
  loadedNs.LootRoll = LootRoll
else
  _G.KSOM_LootRoll = LootRoll
end

return LootRoll
