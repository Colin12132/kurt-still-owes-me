local addonName, ns = ...
ns = ns or {}

local Compat = ns.Compat
local Database = ns.Database
local Engine = ns.Engine

local Announcer = {}
ns.Announcer = Announcer

local FLAVOR = {
  open = "Benjamin: Step right up!",
  rolls = "Benjamin: Dice don't lie. Usually.",
  remind = "Benjamin: The table is waiting.",
  payout = "Benjamin: Pay up, and tip your dealer!",
  push = "Benjamin: Dead even. Nobody pays.",
  tie = "Benjamin: Tied dice! Roll again.",
  cancel = "Benjamin: Table's closed.",
}

local function flavorEnabled()
  local settings = Database and Database.Settings and Database.Settings()
  if not settings then
    return true
  end
  return settings.flavor ~= false
end

local function withFlavor(message, key)
  if flavorEnabled() and FLAVOR[key] then
    return message .. " " .. FLAVOR[key]
  end
  return message
end

local function channelOrSay(channel)
  return channel or "SAY"
end

function Announcer.Send(channel, message)
  Compat.SendChatMessage(message, channelOrSay(channel))
end

function Announcer.Local(message)
  Compat.Print(message)
end

function Announcer.Open(engine)
  local gold = Engine.FormatGold(engine.wager)
  local message = string.format(
    "[BGE] Benjamin's Gambling Extravaganza is open for %sg — type 1 to enter or -1 to opt out.",
    gold
  )
  Announcer.Send(engine.channel, withFlavor(message, "open"))
end

function Announcer.StartRolls(engine)
  local count = #engine:GetEntrantNames()
  local message = string.format(
    "[BGE] %d players are in. Everyone roll /roll %d now!",
    count,
    engine.wager
  )
  Announcer.Send(engine.channel, withFlavor(message, "rolls"))
end

function Announcer.Remind(engine)
  local pending = engine:GetPendingRollers()
  if #pending == 0 then
    Announcer.Local("Everyone expected has already rolled.")
    return
  end
  local message = "[BGE] Still waiting on: " .. table.concat(pending, ", ")
  Announcer.Send(engine.channel, withFlavor(message, "remind"))
end

function Announcer.Tiebreaker(engine)
  local names = {}
  local seen = {}
  local snapshot = engine:GetSnapshot()
  local function add(list)
    for i = 1, #list do
      if not seen[list[i]] then
        seen[list[i]] = true
        names[#names + 1] = list[i]
      end
    end
  end
  if snapshot.highGroup and #snapshot.highGroup > 1 then
    add(snapshot.highGroup)
  end
  if snapshot.lowGroup and #snapshot.lowGroup > 1 then
    add(snapshot.lowGroup)
  end
  local message = string.format(
    "[BGE] Tie-breaker! %s — /roll %d again.",
    table.concat(names, ", "),
    engine.wager
  )
  Announcer.Send(engine.channel, withFlavor(message, "tie"))
end

function Announcer.Result(engine)
  local result = engine.result
  if not result then
    return
  end

  if result.push then
    local message = string.format(
      "[BGE] Everyone rolled %s. Push — nobody owes gold.",
      Engine.FormatGold(result.high or 0)
    )
    Announcer.Send(engine.channel, withFlavor(message, "push"))
    return
  end

  local message = string.format(
    "[BGE] %s rolled %s, %s rolled %s. %s owes %s %sg!",
    result.winner,
    Engine.FormatGold(result.high or 0),
    result.loser,
    Engine.FormatGold(result.low or 0),
    result.loser,
    result.winner,
    Engine.FormatGold(result.payout or 0)
  )
  Announcer.Send(engine.channel, withFlavor(message, "payout"))
end

function Announcer.Cancel(channel)
  Announcer.Send(channel or "SAY", withFlavor("[BGE] Round cancelled.", "cancel"))
end

function Announcer.Stats(channel)
  local lines = Database.FormatStatsLines("alltime")
  Announcer.Send(channel or "SAY", "[BGE] " .. lines[1])
  for i = 2, #lines do
    Announcer.Send(channel or "SAY", "[BGE] " .. lines[i]:gsub("^%s+", ""))
  end
end

function Announcer.Help()
  local lines = {
    "Benjamin's Gambling Extravaganza commands:",
    "/bge — toggle the dealer window",
    "/bge start <amount> — open entries",
    "/bge roll — close entries and start rolls",
    "/bge remind — list players who still need to roll",
    "/bge finish — settle with the rolls recorded so far",
    "/bge cancel — cancel the current round",
    "/bge stats — post the all-time ledger",
    "/bge resetstats — wipe session and all-time gold",
    "/bge help — show this list",
  }
  for i = 1, #lines do
    Compat.Print(lines[i])
  end
end

return Announcer
