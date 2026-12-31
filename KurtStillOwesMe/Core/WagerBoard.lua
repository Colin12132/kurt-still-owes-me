-- Live wager board rows for the dealer snapshot and the gambler session.
-- No WoW UI APIs: this file can be unit-tested outside the game.

local addonName, ns = ...
ns = ns or {}

local WagerBoard = {}
ns.WagerBoard = WagerBoard

local function shortName(name)
  name = tostring(name or "")
  return name:match("^[^-]+") or name
end

local function sameName(a, b)
  return string.lower(shortName(a)) == string.lower(shortName(b))
end

function WagerBoard.Header(info)
  info = info or {}
  local kind = "High-Low"
  if info.mode == "deathroll" or info.deathroll then
    kind = info.forFun and "Deathroll For Fun" or "Deathroll"
  elseif info.forFun then
    kind = "For Fun"
  end
  if info.forFun then
    local range = info.range or info.wager or info.startRoll
    if range then
      return kind .. " · roll to " .. tostring(range)
    end
    return kind
  end
  local wager = tonumber(info.wager)
  if wager then
    return string.format("%s · %dg", kind, wager)
  end
  return kind
end

local function rollText(roll, waiting)
  if roll ~= nil then
    return tostring(roll)
  end
  if waiting then
    return "waiting"
  end
  return ""
end

function WagerBoard.FromDealer(snapshot)
  snapshot = snapshot or {}
  local rows = {}
  local result = snapshot.result or {}
  local winner = result.winner or snapshot.winner
  local loser = result.loser or snapshot.loser
  local complete = snapshot.state == "COMPLETE"
  for i = 1, #(snapshot.entrants or {}) do
    local entry = snapshot.entrants[i]
    local roll = entry.tieRoll or entry.roll
    local highlight
    if complete and winner and sameName(entry.name, winner) then
      highlight = "winner"
    elseif complete and loser and sameName(entry.name, loser) then
      highlight = "loser"
    end
    rows[#rows + 1] = {
      name = (ns.Controller and ns.Controller.DisplayPlayerName and ns.Controller.DisplayPlayerName(entry.name)) or shortName(entry.name),
      roll = roll,
      text = rollText(roll, entry.status == "waiting" or entry.status == "tie_waiting"),
      highlight = highlight,
    }
  end
  return rows
end

function WagerBoard.FromGambler(session)
  session = session or {}
  local rows = {}
  local result = session.result or {}
  local complete = session.state == "complete"
  local names = session.entrants or {}
  for i = 1, #names do
    local name = names[i]
    local roll = session.rolls and session.rolls[name]
    local highlight
    if complete and result.winner and sameName(name, result.winner) then
      highlight = "winner"
    elseif complete and result.loser and sameName(name, result.loser) then
      highlight = "loser"
    end
    local waiting = (session.state == "rolling" or session.state == "tie") and roll == nil
    rows[#rows + 1] = {
      name = shortName(name),
      roll = roll,
      text = rollText(roll, waiting),
      highlight = highlight,
    }
  end
  return rows
end

return WagerBoard
