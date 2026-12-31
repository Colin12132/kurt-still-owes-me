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

Announcer.FLAVOR = {
  open = {
    "Kurt: Step right up, the house is open!",
    "Kurt: Gold on the table. Excuses stay outside.",
    "Kurt: Ante up. The house always grins.",
  },
  rolls = {
    "Kurt: Dice don't lie. The vig does.",
    "Kurt: Roll it. The table is watching.",
    "Kurt: Highest eats. Lowest pays.",
  },
  remind = {
    "Kurt: Somebody still owes the table a roll.",
    "Kurt: Bro that wasn't my starsplinter",
    "Kurt: Dude I never get hit by those",
    "Kurt: Roll already. Kurt is not waiting forever.",
  },
  payout = {
    "Kurt: Pay up. Funny how that works.",
    "Kurt: Bro that wasn't my starsplinter",
    "Kurt: Dude I never get hit by those",
    "Kurt: Loser pays. Kurt collects. Eventually.",
  },
  push = {
    "Kurt: Dead even. Nobody pays. This time.",
    "Kurt: A push. Kurt keeps the grin anyway.",
    "Kurt: Nobody wins. Kurt still smiles.",
  },
  tie = {
    "Kurt: Tied dice! Roll again, hotshot.",
    "Kurt: Same roll? Again. Kurt loves a rematch.",
    "Kurt: Tie means nobody leaves flush yet.",
  },
  cancel = {
    "Kurt: Table's closed. Come back flush.",
    "Kurt: No gold moved. Kurt is shocked.",
    "Kurt: Round's dead. The debt can wait.",
  },
  practice = {
    "Kurt: Practice counts. Paying still doesn't.",
    "Kurt: Solo roll. Kurt calls that a warm-up.",
    "Kurt: Nice roll. Kurt still isn't paying.",
  },
}

local lastFlavor = {}

function Announcer.ResetFlavorMemory()
  lastFlavor = {}
end

function Announcer.PickFlavor(key, randomFn)
  local pool = Announcer.FLAVOR[key]
  if type(pool) ~= "table" or #pool == 0 then
    return nil
  end
  if #pool == 1 then
    lastFlavor[key] = pool[1]
    return pool[1]
  end

  local choices = {}
  for i = 1, #pool do
    if pool[i] ~= lastFlavor[key] then
      choices[#choices + 1] = pool[i]
    end
  end
  if #choices == 0 then
    choices = pool
  end

  randomFn = randomFn or math.random
  local index = randomFn(#choices)
  if type(index) ~= "number" or index < 1 or index > #choices then
    index = 1
  end
  local pick = choices[index]
  lastFlavor[key] = pick
  return pick
end

local function flavorEnabled()
  local settings = Database and Database.Settings and Database.Settings()
  if not settings then
    return true
  end
  return settings.flavor ~= false
end

local function withFlavor(message, key, flavorOn)
  if flavorOn == nil then
    flavorOn = flavorEnabled()
  end
  if not flavorOn then
    return message
  end
  local line = Announcer.PickFlavor(key)
  if not line then
    return message
  end
  local combined = message .. " " .. line
  if #combined > Announcer.CHAT_LIMIT then
    return message
  end
  return combined
end

function Announcer.ApplyFlavor(message, key, flavorOn)
  return withFlavor(message, key, flavorOn)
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
  return withFlavor(message, "open", flavorOn ~= false)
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
    Announcer.Send(engine.channel, withFlavor(message, "practice"))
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
