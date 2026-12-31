-- Personal gambling records and winner-stat messages.
-- No WoW UI APIs: this file can be loaded and unit-tested outside the game.

local PlayerRecord = {}

PlayerRecord.ADDON_PREFIX = "KSOMSTATS"
PlayerRecord.REQUEST_GAP = 3
PlayerRecord.REPLY_TIMEOUT = 2

local function num(value)
  return tonumber(value) or 0
end

function PlayerRecord.Empty()
  return {
    wins = 0,
    losses = 0,
    goldWon = 0,
    goldLost = 0,
    games = 0,
    biggestWin = 0,
    net = 0,
    winRate = 0,
  }
end

function PlayerRecord.FromSummary(summary, history)
  summary = summary or {}
  local record = PlayerRecord.Empty()
  record.wins = num(summary.wins)
  record.losses = num(summary.losses)
  record.goldWon = num(summary.goldWon)
  record.goldLost = num(summary.goldLost)
  record.games = num(summary.games)
  record.net = num(summary.net)
  if record.net == 0 then
    record.net = record.goldWon - record.goldLost
  end
  local decided = record.wins + record.losses
  record.winRate = decided > 0 and (record.wins / decided) or 0
  for i = 1, #(history or {}) do
    local entry = history[i]
    if entry and entry.outcome == "win" then
      local payout = num(entry.payout)
      if payout > record.biggestWin then
        record.biggestWin = payout
      end
    end
  end
  return record
end

function PlayerRecord.Combine(a, b)
  a = a or PlayerRecord.Empty()
  b = b or PlayerRecord.Empty()
  local record = PlayerRecord.Empty()
  record.wins = num(a.wins) + num(b.wins)
  record.losses = num(a.losses) + num(b.losses)
  record.goldWon = num(a.goldWon) + num(b.goldWon)
  record.goldLost = num(a.goldLost) + num(b.goldLost)
  record.games = num(a.games) + num(b.games)
  record.net = record.goldWon - record.goldLost
  local decided = record.wins + record.losses
  record.winRate = decided > 0 and (record.wins / decided) or 0
  record.biggestWin = math.max(num(a.biggestWin), num(b.biggestWin))
  return record
end

function PlayerRecord.Encode(record)
  record = record or PlayerRecord.Empty()
  return table.concat({
    "STATS",
    tostring(math.floor(num(record.wins))),
    tostring(math.floor(num(record.losses))),
    tostring(math.floor(num(record.net))),
    string.format("%.3f", num(record.winRate)),
    tostring(math.floor(num(record.biggestWin))),
  }, "\t")
end

function PlayerRecord.Decode(message)
  if type(message) ~= "string" then
    return nil
  end
  local wins, losses, net, winRate, biggest = message:match("^STATS\t(%-?%d+)\t(%-?%d+)\t(%-?%d+)\t([%d%.]+)\t(%-?%d+)$")
  if not wins then
    return nil
  end
  return {
    wins = tonumber(wins) or 0,
    losses = tonumber(losses) or 0,
    net = tonumber(net) or 0,
    winRate = tonumber(winRate) or 0,
    biggestWin = tonumber(biggest) or 0,
  }
end

function PlayerRecord.IsRequest(message)
  return message == "STATSREQ"
end

function PlayerRecord.ApplyDealerRoll(stats, result, playerName)
  stats = stats or PlayerRecord.Empty()
  result = result or {}
  if not playerName or result.practice or result.push or result.forFun then
    if result.practice or result.push then
      stats.games = num(stats.games) + 1
    end
    return stats
  end
  local function same(a, b)
    if not a or not b then
      return false
    end
    local left = string.lower((tostring(a):match("^([^%-]+)") or a))
    local right = string.lower((tostring(b):match("^([^%-]+)") or b))
    return left == right
  end
  local payout = num(result.payout)
  if same(result.winner, playerName) then
    stats.wins = num(stats.wins) + 1
    stats.goldWon = num(stats.goldWon) + payout
    stats.games = num(stats.games) + 1
    if payout > num(stats.biggestWin) then
      stats.biggestWin = payout
    end
  elseif same(result.loser, playerName) then
    stats.losses = num(stats.losses) + 1
    stats.goldLost = num(stats.goldLost) + payout
    stats.games = num(stats.games) + 1
  else
    return stats
  end
  stats.net = num(stats.goldWon) - num(stats.goldLost)
  local decided = num(stats.wins) + num(stats.losses)
  stats.winRate = decided > 0 and (stats.wins / decided) or 0
  return stats
end

function PlayerRecord.DealerPlayed(result, playerName)
  result = result or {}
  local function same(a, b)
    if not a or not b then
      return false
    end
    local left = string.lower((tostring(a):match("^([^%-]+)") or a))
    local right = string.lower((tostring(b):match("^([^%-]+)") or b))
    return left ~= "" and left == right
  end
  if same(result.winner, playerName) or same(result.loser, playerName) or same(result.player, playerName) then
    return true
  end
  for i = 1, #(result.entrants or {}) do
    if same(result.entrants[i], playerName) then
      return true
    end
  end
  return false
end

local addonName, ns = ...
if type(ns) == "table" then
  ns.PlayerRecord = PlayerRecord
else
  _G.KSOM_PlayerRecord = PlayerRecord
end

return PlayerRecord
