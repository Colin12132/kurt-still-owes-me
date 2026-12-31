local addonName, ns = ...
ns = ns or {}

local Compat = ns.Compat
local Database = ns.Database
local Engine = ns.Engine or _G.KSOM_Engine

local Announcer = {}
ns.Announcer = Announcer

Announcer.CHAT_LIMIT = 255
Announcer.PLUG_URL = "curseforge.com/wow/addons/kurt-owes-me-gold"
Announcer.PLUG_MESSAGE = "[KSOM] Like the table? Kurt Owes Me Gold: curseforge.com/wow/addons/kurt-owes-me-gold"

local FLAVOR = {
  open = "Kurt: Step right up, the house is open!",
  rolls = "Kurt: Dice don't lie. The vig does.",
  remind = "Kurt: Somebody still owes the table a roll.",
  payout = "Kurt: Pay up. Funny how that works.",
  push = "Kurt: Dead even. Nobody pays. This time.",
  tie = "Kurt: Tied dice! Roll again, hotshot.",
  cancel = "Kurt: Table's closed. Come back flush.",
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

function Announcer.BuildOpenMessage(wager, flavorOn)
  local gold = Engine.FormatGold(wager)
  local message = string.format(
    "[KSOM] Kurt Still Owes Me is open for %sg — type 1 to enter or -1 to opt out.",
    gold
  )
  if flavorOn ~= false then
    message = message .. " " .. FLAVOR.open
  end
  return message
end

function Announcer.BuildOpenMessages(wager, flavorOn, plugOn)
  local messages = { Announcer.BuildOpenMessage(wager, flavorOn) }
  if plugOn ~= false then
    messages[#messages + 1] = Announcer.PLUG_MESSAGE
  end
  return messages
end

local function plugEnabled()
  local settings = Database and Database.Settings and Database.Settings()
  if not settings then
    return true
  end
  return settings.announcePlug ~= false
end

function Announcer.Open(engine)
  local messages = Announcer.BuildOpenMessages(engine.wager, flavorEnabled(), plugEnabled())
  for i = 1, #messages do
    Announcer.Send(engine.channel, messages[i])
  end
end

function Announcer.StartRolls(engine)
  local count = #engine:GetEntrantNames()
  local message = string.format(
    "[KSOM] %d players are in. Everyone roll /roll %d now!",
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
  local message = "[KSOM] Still waiting on: " .. table.concat(pending, ", ")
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
    "[KSOM] Tie-breaker! %s — /roll %d again.",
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

  if result.practice then
    local message = string.format(
      "[KSOM] Solo practice round. %s rolled %s. No debt recorded.",
      result.player or "The lone entrant",
      Engine.FormatGold(result.high or 0)
    )
    Announcer.Send(engine.channel, message)
    return
  end

  if result.push then
    local message = string.format(
      "[KSOM] Everyone rolled %s. Push — nobody owes gold.",
      Engine.FormatGold(result.high or 0)
    )
    Announcer.Send(engine.channel, withFlavor(message, "push"))
    return
  end

  local message = string.format(
    "[KSOM] %s rolled %s, %s rolled %s. %s owes %s %sg!",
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
  Announcer.Send(channel or "SAY", withFlavor("[KSOM] Round cancelled.", "cancel"))
end

function Announcer.Stats(channel)
  local lines = Database.FormatStatsLines("alltime")
  Announcer.Send(channel or "SAY", "[KSOM] " .. lines[1])
  for i = 2, #lines do
    Announcer.Send(channel or "SAY", "[KSOM] " .. lines[i]:gsub("^%s+", ""))
  end
end

function Announcer.Help()
  local lines = {
    "Kurt Still Owes Me commands:",
    "/ksom or /kurt — toggle the dealer window",
    "/ksom start <amount> — open entries",
    "/ksom roll — close entries and start rolls",
    "/ksom remind — list players who still need to roll",
    "/ksom finish — settle with the rolls recorded so far",
    "/ksom cancel — cancel the current round",
    "/ksom stats — post the all-time ledger",
    "/ksom resetstats — wipe session and all-time gold",
    "/ksom config — open the settings panel",
    "/ksom help — show this list",
  }
  for i = 1, #lines do
    Compat.Print(lines[i])
  end
end

return Announcer
