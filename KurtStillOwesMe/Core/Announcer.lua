local addonName, ns = ...
ns = ns or {}

local Compat = ns.Compat
local Database = ns.Database
local Engine = ns.Engine or _G.KSOM_Engine

local Announcer = {}
ns.Announcer = Announcer

Announcer.CHAT_LIMIT = 255
Announcer.PLUG_URL = "curseforge.com/wow/addons/kurt-owes-me-gold"
Announcer.PLUG_MESSAGE = "[KSOM] Download the addon as a gambler for a better experience! Stats tracking, In game rolling interface and more! curseforge.com/wow/addons/kurt-owes-me-gold"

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
    "Kurt: I swear that guy is trolling",
    "Kurt: I cant make it to raid new WOOF patch just dropped",
    "Kurt: Im telling you man that guy T-Boned me. I'm in the hospital rn",
    "Kurt: THIS GUYS TROLLING",
    "Kurt: Roll already. Kurt is not waiting forever.",
  },
  payout = {
    "Kurt: Pay up. Funny how that works.",
    "Kurt: Bro that wasn't my starsplinter",
    "Kurt: Dude I never get hit by those",
    "Kurt: I swear that guy is trolling",
    "Kurt: I cant make it to raid new WOOF patch just dropped",
    "Kurt: Im telling you man that guy T-Boned me. I'm in the hospital rn",
    "Kurt: THIS GUYS TROLLING",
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
  fun_open = {
    "Kurt: No gold. Just glory. And Kurt's grin.",
    "Kurt: Bragging rights only. The vault stays shut.",
    "Kurt: Play for pride. Kurt still watches the dice.",
  },
  fun_rolls = {
    "Kurt: Dice don't lie. Pride does.",
    "Kurt: Roll it. Bragging rights are on the table.",
    "Kurt: Highest grins. Lowest hears about it.",
  },
  fun_remind = {
    "Kurt: Somebody still owes the table a roll.",
    "Kurt: Bro that wasn't my starsplinter",
    "Kurt: Dude I never get hit by those",
    "Kurt: I swear that guy is trolling",
    "Kurt: I cant make it to raid new WOOF patch just dropped",
    "Kurt: Im telling you man that guy T-Boned me. I'm in the hospital rn",
    "Kurt: THIS GUYS TROLLING",
    "Kurt: Roll already. Kurt is not waiting forever.",
  },
  fun_payout = {
    "Kurt: Winner takes the brag. Nobody pays.",
    "Kurt: Bro that wasn't my starsplinter",
    "Kurt: Dude I never get hit by those",
    "Kurt: I swear that guy is trolling",
    "Kurt: I cant make it to raid new WOOF patch just dropped",
    "Kurt: Im telling you man that guy T-Boned me. I'm in the hospital rn",
    "Kurt: THIS GUYS TROLLING",
    "Kurt: Glory is free. Kurt likes free.",
  },
  fun_push = {
    "Kurt: Dead even. Bragging rights stay put.",
    "Kurt: A push. Kurt keeps the grin anyway.",
    "Kurt: Nobody wins. Kurt still smiles.",
  },
  fun_tie = {
    "Kurt: Tied dice! Roll again, hotshot.",
    "Kurt: Same roll? Again. Kurt loves a rematch.",
    "Kurt: Tie means nobody leaves with the brag yet.",
  },
  fun_cancel = {
    "Kurt: Table's closed. Come back proud.",
    "Kurt: No bragging rights moved. Kurt is shocked.",
    "Kurt: Round's dead. The glory can wait.",
  },
  fun_practice = {
    "Kurt: Practice counts. Bragging still can.",
    "Kurt: Solo roll. Kurt calls that a warm-up.",
    "Kurt: Nice roll. Kurt still isn't paying.",
  },
  death_open = {
    "Kurt: Two seats. One loser. Pay attention.",
    "Kurt: Deathroll. Somebody is walking home lighter.",
    "Kurt: Sit down. The dice already picked a victim.",
  },
  death_rolls = {
    "Kurt: First roll sets the trap.",
    "Kurt: Lower and lower. Somebody hits 1.",
    "Kurt: Don't roll a 1. Kurt is watching.",
  },
  death_step = {
    "Kurt: Keep going. The floor is lava.",
    "Kurt: Nice. Now the other one sweats.",
  },
  death_remind = {
    "Kurt: Your turn. The table is waiting.",
    "Kurt: Roll already. Kurt is not waiting forever.",
  },
  death_payout = {
    "Kurt: Rolled a 1. Pay up.",
    "Kurt: That's the deathroll. Loser pays.",
  },
  fun_death_payout = {
    "Kurt: Rolled a 1. Bragging rights change hands.",
    "Kurt: Deathroll for glory. Nobody pays.",
  },
}

local lastFlavor = {}
local flavorBags = {}

function Announcer.ResetFlavorMemory()
  lastFlavor = {}
  flavorBags = {}
end

local function randomIndex(randomFn, limit)
  local index = randomFn(limit)
  if type(index) ~= "number" or index < 1 or index > limit then
    return 1
  end
  return math.floor(index)
end

local function refillFlavorBag(key, pool, randomFn)
  local bag = {}
  for i = 1, #pool do
    bag[i] = pool[i]
  end
  for i = #bag, 2, -1 do
    local j = randomIndex(randomFn, i)
    bag[i], bag[j] = bag[j], bag[i]
  end
  if #bag > 1 and bag[#bag] == lastFlavor[key] then
    bag[#bag], bag[1] = bag[1], bag[#bag]
  end
  flavorBags[key] = bag
end

function Announcer.PickFlavor(key, randomFn)
  local pool = Announcer.FLAVOR[key]
  if type(pool) ~= "table" or #pool == 0 then
    return nil
  end
  -- WoW seeds math.random for the session. Do not reseed it here.
  randomFn = randomFn or math.random
  if #pool == 1 then
    lastFlavor[key] = pool[1]
    return pool[1]
  end

  local bag = flavorBags[key]
  if not bag or #bag == 0 then
    refillFlavorBag(key, pool, randomFn)
    bag = flavorBags[key]
  end
  local pick = table.remove(bag)
  if pick == lastFlavor[key] and #bag > 0 then
    bag[#bag + 1] = pick
    pick = table.remove(bag, 1)
  end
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

function Announcer.Clip(message)
  if type(message) ~= "string" then
    return message
  end
  if #message <= Announcer.CHAT_LIMIT then
    return message
  end
  return message:sub(1, Announcer.CHAT_LIMIT)
end

local function withFlavor(message, key, flavorOn)
  if flavorOn == nil then
    flavorOn = flavorEnabled()
  end
  if not flavorOn then
    return Announcer.Clip(message)
  end
  local line = Announcer.PickFlavor(key)
  if not line then
    return Announcer.Clip(message)
  end
  local combined = message .. " " .. line
  if #combined > Announcer.CHAT_LIMIT then
    return Announcer.Clip(message)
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
  Compat.SendChatMessage(Announcer.Clip(message), channelOrSay(channel))
end

function Announcer.Local(message)
  Compat.Print(message)
end

local function casinoName(explicit)
  if type(explicit) == "string" and explicit ~= "" then
    local Settings = ns.Settings or _G.KSOM_Settings
    if Settings and Settings.SanitizeCasinoName then
      return Settings.SanitizeCasinoName(explicit)
    end
    return explicit
  end
  local settings = Database and Database.Settings and Database.Settings()
  local Settings = ns.Settings or _G.KSOM_Settings
  if Settings and Settings.SanitizeCasinoName then
    return Settings.SanitizeCasinoName(settings and settings.casinoName)
  end
  return "Kurt Owes Me Gold"
end

function Announcer.BuildOpenMessage(wager, flavorOn, forFun, name, mode)
  local message
  if mode == "deathroll" then
    if forFun then
      message = "[KSOM] For Fun deathroll! First two to type 1 are in. No gold."
    else
      message = string.format("[KSOM] Deathroll is open for %sg. First two to type 1 are in.", Engine.FormatGold(wager))
    end
    return withFlavor(message, "death_open", flavorOn ~= false)
  end
  if forFun then
    message = "[KSOM] For Fun round! Type 1 to enter. No gold, just bragging rights."
    return withFlavor(message, "fun_open", flavorOn ~= false)
  end
  local gold = Engine.FormatGold(wager)
  message = string.format(
    "[KSOM] %s is open for %sg — type 1 to enter or -1 to opt out.",
    casinoName(name),
    gold
  )
  return withFlavor(message, "open", flavorOn ~= false)
end

function Announcer.BuildOpenMessages(wager, flavorOn, plugOn, forFun, name, mode)
  local messages = { Announcer.BuildOpenMessage(wager, flavorOn, forFun, name, mode) }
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
  local settings = Database and Database.Settings and Database.Settings()
  local messages = Announcer.BuildOpenMessages(engine.wager, flavorEnabled(), plugEnabled(), engine.forFun, settings and settings.casinoName, engine.mode)
  for i = 1, #messages do
    Announcer.Send(engine.channel, messages[i])
  end
end

function Announcer.BuildStartMessage(count, range, flavorOn, forFun)
  local message = string.format(
    "[KSOM] %d players are in. Everyone roll /roll %d now!",
    count,
    range
  )
  if forFun then
    return withFlavor(message, "fun_rolls", flavorOn ~= false)
  end
  return withFlavor(message, "rolls", flavorOn ~= false)
end

function Announcer.BuildDeathrollStartMessage(engine, flavorOn)
  local snapshot = engine:GetSnapshot()
  local first = snapshot.firstPlayer or "The first player"
  local how = engine.firstMode == "order" and "Entry order" or "Coin flip"
  local message = string.format(
    "[KSOM] Deathroll! %s: %s goes first. %s, /roll %d.",
    how,
    first,
    first,
    engine.currentMax or engine.startRoll or engine.wager
  )
  return withFlavor(message, "death_rolls", flavorOn ~= false)
end

function Announcer.BuildDeathrollStepMessage(engine, roller, roll, flavorOn)
  local snapshot = engine:GetSnapshot()
  if engine.state == "COMPLETE" then
    return nil
  end
  local nextPlayer = snapshot.currentTurn or "Next player"
  local message = string.format(
    "[KSOM] %s rolled %d. %s, /roll %d.",
    roller or "Someone",
    roll or 0,
    nextPlayer,
    engine.currentMax or roll or 0
  )
  return withFlavor(message, "death_step", flavorOn ~= false)
end

function Announcer.StartRolls(engine)
  if engine.mode == "deathroll" then
    Announcer.Send(engine.channel, Announcer.BuildDeathrollStartMessage(engine, flavorEnabled()))
    return
  end
  local count = #engine:GetEntrantNames()
  Announcer.Send(engine.channel, Announcer.BuildStartMessage(count, engine.wager, flavorEnabled(), engine.forFun))
end

function Announcer.Remind(engine)
  local pending = engine:GetPendingRollers()
  if #pending == 0 then
    Announcer.Local("Everyone expected has already rolled.")
    return
  end
  if engine.mode == "deathroll" then
    local message = string.format(
      "[KSOM] Deathroll: waiting on %s to /roll %d.",
      pending[1],
      engine.currentMax or engine.wager or 0
    )
    Announcer.Send(engine.channel, withFlavor(message, "death_remind"))
    return
  end
  local message = "[KSOM] Still waiting on: " .. table.concat(pending, ", ")
  local flavorKey = engine.forFun and "fun_remind" or "remind"
  Announcer.Send(engine.channel, withFlavor(message, flavorKey))
end

function Announcer.DeathrollCallout(engine, status, playerName)
  if status == "wrong_turn" then
    local waiting = engine:GetPendingRollers()[1] or "the other player"
    Announcer.Send(engine.channel, string.format("[KSOM] Not your turn, %s. Waiting on %s.", playerName or "pal", waiting))
    return
  end
  if status == "wrong_range" then
    Announcer.Send(engine.channel, string.format(
      "[KSOM] %s used the wrong range. Need /roll %d.",
      playerName or "Someone",
      engine.currentMax or engine.wager or 0
    ))
    return
  end
  if status == "full" then
    Announcer.Send(engine.channel, "[KSOM] Table's full, pal. Deathroll is 1v1.")
  end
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
  local flavorKey = engine.forFun and "fun_tie" or "tie"
  Announcer.Send(engine.channel, withFlavor(message, flavorKey))
end

function Announcer.BuildResultMessage(result, flavorOn)
  if not result then
    return nil
  end

  if result.deathroll then
    if result.forFun then
      local message = string.format(
        "[KSOM] %s rolled 1. %s takes the deathroll bragging rights.",
        result.loser or "The loser",
        result.winner or "The winner"
      )
      if result.forfeit then
        message = string.format(
          "[KSOM] %s left the deathroll. %s takes the bragging rights.",
          result.loser or "A player",
          result.winner or "The winner"
        )
      end
      return withFlavor(message, "fun_death_payout", flavorOn ~= false)
    end
    local message = string.format(
      "[KSOM] %s rolled 1. %s owes %s %sg.",
      result.loser or "The loser",
      result.loser or "The loser",
      result.winner or "the winner",
      Engine.FormatGold(result.payout or result.wager or 0)
    )
    if result.forfeit then
      message = string.format(
        "[KSOM] %s left the deathroll. %s owes %s %sg.",
        result.loser or "A player",
        result.loser or "The loser",
        result.winner or "the winner",
        Engine.FormatGold(result.payout or result.wager or 0)
      )
    end
    return withFlavor(message, "death_payout", flavorOn ~= false)
  end

  if result.practice then
    if result.forFun then
      local message = string.format(
        "[KSOM] Solo For Fun practice. %s rolled %s. No gold, just a warm-up.",
        result.player or "The lone entrant",
        Engine.FormatGold(result.high or 0)
      )
      return withFlavor(message, "fun_practice", flavorOn ~= false)
    end
    local message = string.format(
      "[KSOM] Solo practice round. %s rolled %s. No debt recorded.",
      result.player or "The lone entrant",
      Engine.FormatGold(result.high or 0)
    )
    return withFlavor(message, "practice", flavorOn ~= false)
  end

  if result.push then
    if result.forFun then
      local message = string.format(
        "[KSOM] Everyone rolled %s. Push — bragging rights stay put.",
        Engine.FormatGold(result.high or 0)
      )
      return withFlavor(message, "fun_push", flavorOn ~= false)
    end
    local message = string.format(
      "[KSOM] Everyone rolled %s. Push — nobody owes gold.",
      Engine.FormatGold(result.high or 0)
    )
    return withFlavor(message, "push", flavorOn ~= false)
  end

  if result.forFun then
    local message = string.format(
      "[KSOM] %s rolled %s, %s rolled %s. %s wins bragging rights!",
      result.winner,
      Engine.FormatGold(result.high or 0),
      result.loser,
      Engine.FormatGold(result.low or 0),
      result.winner
    )
    return withFlavor(message, "fun_payout", flavorOn ~= false)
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
  return withFlavor(message, "payout", flavorOn ~= false)
end

function Announcer.Result(engine)
  local message = Announcer.BuildResultMessage(engine.result, flavorEnabled())
  if message then
    Announcer.Send(engine.channel, message)
  end
end

local function kurtListLine()
  local KurtList = ns.KurtList or _G.KSOM_KurtList
  if KurtList and KurtList.PUBLIC_LINE then
    return KurtList.PUBLIC_LINE
  end
  return "Kurt: You're on the Kurt List, pal. Pay up first."
end

function Announcer.KurtList(channel)
  Announcer.Send(channel or "SAY", kurtListLine())
end

function Announcer.Cancel(channel, forFun)
  local flavorKey = forFun and "fun_cancel" or "cancel"
  Announcer.Send(channel or "SAY", withFlavor("[KSOM] Round cancelled.", flavorKey))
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
    "Kurt Owes Me Gold commands:",
    "/ksom or /kurt — toggle the dealer window",
    "/ksom gambler — open the Gambler window",
    "/ksom start <amount> — open entries",
    "/ksom start fun [range] — open a For Fun round",
    "/ksom roll — close entries and start rolls",
    "/ksom remind — list players who still need to roll",
    "/ksom finish — settle with the rolls recorded so far",
    "/ksom cancel — cancel the current round",
    "/ksom stats — post the all-time ledger",
    "/ksom resetstats — wipe session and all-time gold",
    "/ksom kurtlist add <name> [reason] — add a character to the Kurt List",
    "/ksom kurtlist remove <name> — remove a character from the Kurt List",
    "/ksom kurtlist list — show the Kurt List",
    "/ksom kurtlist reason <name> <text> — edit a private ban reason",
    "/ksom kurtlist never <name> — never auto-ban this player",
    "/ksom kurtlist autoban <name> — allow auto-ban again",
    "/ksom debts — list recorded debts",
    "/ksom debt paid|partial|unpaid|forgiven <id> — update a debt",
    "/ksom minimap — show or hide the minimap button",
    "/ksom config — open the settings panel",
    "/ksom help — show this list",
  }
  for i = 1, #lines do
    Compat.Print(lines[i])
  end
end

return Announcer
