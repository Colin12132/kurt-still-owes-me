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
Announcer.PLUG_EVERY = 5

Announcer.FLAVOR = {
  open = {
    "Step right up, the house is open!",
    "Gold on the table. Excuses stay outside.",
    "Ante up. The house always grins.",
  },
  rolls = {
    "Dice don't lie. The vig does.",
    "Roll it. The table is watching.",
    "Highest eats. Lowest pays.",
  },
  remind = {
    "Somebody still owes the table a roll.",
    "Bro that wasn't my starsplinter",
    "Dude I never get hit by those",
    "I swear that guy is trolling",
    "I cant make it to raid new WOOF patch just dropped",
    "Im telling you man that guy T-Boned me. I'm in the hospital rn",
    "THIS GUYS TROLLING",
    "Roll already. Kurt is not waiting forever.",
  },
  payout = {
    "Pay up. Funny how that works.",
    "Bro that wasn't my starsplinter",
    "Dude I never get hit by those",
    "I swear that guy is trolling",
    "I cant make it to raid new WOOF patch just dropped",
    "Im telling you man that guy T-Boned me. I'm in the hospital rn",
    "THIS GUYS TROLLING",
    "Loser pays. Kurt collects. Eventually.",
  },
  push = {
    "Dead even. Nobody pays. This time.",
    "A push. Kurt keeps the grin anyway.",
    "Nobody wins. Kurt still smiles.",
  },
  tie = {
    "Tied dice! Roll again, hotshot.",
    "Same roll? Again. Kurt loves a rematch.",
    "Tie means nobody leaves flush yet.",
  },
  cancel = {
    "Table's closed. Come back flush.",
    "No gold moved. Kurt is shocked.",
    "Round's dead. The debt can wait.",
  },
  practice = {
    "Practice counts. Paying still doesn't.",
    "Solo roll. Kurt calls that a warm-up.",
    "Nice roll. Kurt still isn't paying.",
  },
  fun_open = {
    "No gold. Just glory. And Kurt's grin.",
    "Bragging rights only. The vault stays shut.",
    "Play for pride. Kurt still watches the dice.",
  },
  fun_rolls = {
    "Dice don't lie. Pride does.",
    "Roll it. Bragging rights are on the table.",
    "Highest grins. Lowest hears about it.",
  },
  fun_remind = {
    "Somebody still owes the table a roll.",
    "Bro that wasn't my starsplinter",
    "Dude I never get hit by those",
    "I swear that guy is trolling",
    "I cant make it to raid new WOOF patch just dropped",
    "Im telling you man that guy T-Boned me. I'm in the hospital rn",
    "THIS GUYS TROLLING",
    "Roll already. Kurt is not waiting forever.",
  },
  fun_payout = {
    "Winner takes the brag. Nobody pays.",
    "Bro that wasn't my starsplinter",
    "Dude I never get hit by those",
    "I swear that guy is trolling",
    "I cant make it to raid new WOOF patch just dropped",
    "Im telling you man that guy T-Boned me. I'm in the hospital rn",
    "THIS GUYS TROLLING",
    "Glory is free. Kurt likes free.",
  },
  fun_push = {
    "Dead even. Bragging rights stay put.",
    "A push. Kurt keeps the grin anyway.",
    "Nobody wins. Kurt still smiles.",
  },
  fun_tie = {
    "Tied dice! Roll again, hotshot.",
    "Same roll? Again. Kurt loves a rematch.",
    "Tie means nobody leaves with the brag yet.",
  },
  fun_cancel = {
    "Table's closed. Come back proud.",
    "No bragging rights moved. Kurt is shocked.",
    "Round's dead. The glory can wait.",
  },
  fun_practice = {
    "Practice counts. Bragging still can.",
    "Solo roll. Kurt calls that a warm-up.",
    "Nice roll. Kurt still isn't paying.",
  },
  death_open = {
    "Two seats. One loser. Pay attention.",
    "Deathroll. Somebody is walking home lighter.",
    "Sit down. The dice already picked a victim.",
  },
  death_rolls = {
    "First roll sets the trap.",
    "Lower and lower. Somebody hits 1.",
    "Don't roll a 1. Kurt is watching.",
  },
  death_step = {
    "Keep going. The floor is lava.",
    "Nice. Now the other one sweats.",
  },
  death_remind = {
    "Your turn. The table is waiting.",
    "Roll already. Kurt is not waiting forever.",
  },
  death_payout = {
    "Rolled a 1. Pay up.",
    "That's the deathroll. Loser pays.",
  },
  fun_death_payout = {
    "Rolled a 1. Bragging rights change hands.",
    "Deathroll for glory. Nobody pays.",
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
    return Announcer.PersonaText(pool[1])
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
  return Announcer.PersonaText(pick)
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

function Announcer.DealerName()
  local settings = Database and Database.Settings and Database.Settings()
  local Settings = ns.Settings or _G.KSOM_Settings
  if Settings and Settings.DealerName then
    return Settings.DealerName(settings and settings.dealerName)
  end
  return "Kurt"
end

function Announcer.PersonaText(line)
  local Settings = ns.Settings or _G.KSOM_Settings
  if Settings and Settings.ApplyPersona then
    return Settings.ApplyPersona(line, Announcer.DealerName())
  end
  return line
end

function Announcer.PrefixedFlavor(line)
  if type(line) ~= "string" or line == "" then
    return line
  end
  return Announcer.DealerName() .. ": " .. Announcer.PersonaText(line)
end

function Announcer.CustomFlavorLines()
  local FlavorLines = ns.FlavorLines or _G.KSOM_FlavorLines
  local db = Database and Database.Get and Database.Get()
  if db and FlavorLines then
    db.flavorLines = FlavorLines.Migrate(db.flavorLines)
    return db.flavorLines
  end
  if FlavorLines then
    return FlavorLines.CopyDefaults()
  end
  return {}
end

function Announcer.PickCustomFlavor(randomFn)
  local FlavorLines = ns.FlavorLines or _G.KSOM_FlavorLines
  if not FlavorLines then
    return nil
  end
  local line = FlavorLines.Pick(Announcer.CustomFlavorLines(), randomFn)
  if not line then
    return nil
  end
  return Announcer.PersonaText(line)
end

local function withFlavor(message, key, flavorOn)
  if flavorOn == nil then
    flavorOn = flavorEnabled()
  end
  if not flavorOn then
    return Announcer.Clip(message)
  end
  -- Custom Kurt lines post only on the open announcement.
  local line
  if key == "open" or key == "fun_open" or key == "death_open" then
    line = Announcer.PrefixedFlavor(Announcer.PickCustomFlavor())
  else
    line = Announcer.PrefixedFlavor(Announcer.PickFlavor(key))
  end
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

local function entrySuffix(entrySeconds)
  entrySeconds = tonumber(entrySeconds)
  if not entrySeconds then
    return ""
  end
  local EntryTimer = ns.EntryTimer
  if EntryTimer and EntryTimer.OpenSuffix then
    return EntryTimer.OpenSuffix(true, entrySeconds)
  end
  return " (" .. tostring(math.floor(entrySeconds + 0.5)) .. "s)"
end

function Announcer.BuildOpenMessage(wager, flavorOn, forFun, name, mode, entrySeconds)
  local message
  local suffix = entrySuffix(entrySeconds)
  if mode == "deathroll" then
    if forFun then
      message = "[KSOM] For Fun deathroll! First two to type 1 are in. No gold."
    else
      message = string.format("[KSOM] Deathroll is open for %sg. First two to type 1 are in.", Engine.FormatGold(wager))
    end
    return withFlavor(message .. suffix, "death_open", flavorOn ~= false)
  end
  if forFun then
    message = "[KSOM] For Fun round! Type 1 to enter. No gold, just bragging rights."
    return withFlavor(message .. suffix, "fun_open", flavorOn ~= false)
  end
  local gold = Engine.FormatGold(wager)
  message = string.format(
    "[KSOM] %s is open for %sg — type 1 to enter or -1 to opt out.",
    casinoName(name),
    gold
  )
  return withFlavor(message .. suffix, "open", flavorOn ~= false)
end

function Announcer.BuildOpenMessages(wager, flavorOn, plugOn, forFun, name, mode, entrySeconds)
  local messages = { Announcer.BuildOpenMessage(wager, flavorOn, forFun, name, mode, entrySeconds) }
  if plugOn ~= false then
    messages[#messages + 1] = Announcer.PLUG_MESSAGE
  end
  return messages
end

function Announcer.NoteRoundOpened(settings)
  settings = settings or {}
  settings.plugRoundCount = (tonumber(settings.plugRoundCount) or 0) + 1
  return settings.plugRoundCount
end

function Announcer.ShouldPostPlug(settings)
  settings = settings or {}
  if settings.announcePlug == false then
    return false
  end
  local count = tonumber(settings.plugRoundCount) or 0
  -- Post on the 1st opened round, then the 6th, 11th, and so on.
  return count > 0 and ((count - 1) % Announcer.PLUG_EVERY) == 0
end

local function plugEnabled()
  local settings = Database and Database.Settings and Database.Settings()
  if not settings then
    return true
  end
  return Announcer.ShouldPostPlug(settings)
end

local function openEntrySeconds(settings)
  if not settings or settings.autoCloseEntries == false then
    return nil
  end
  local EntryTimer = ns.EntryTimer
  if EntryTimer and EntryTimer.Clamp then
    return EntryTimer.Clamp(settings.entryTime)
  end
  return tonumber(settings.entryTime) or 30
end

function Announcer.Open(engine)
  local settings = Database and Database.Settings and Database.Settings()
  local messages = Announcer.BuildOpenMessages(engine.wager, flavorEnabled(), plugEnabled(), engine.forFun, settings and settings.casinoName, engine.mode, openEntrySeconds(settings))
  for i = 1, #messages do
    Announcer.Send(engine.channel, messages[i])
  end
end

function Announcer.Plural(count, singular, plural)
  count = tonumber(count) or 0
  if count == 1 then
    return singular
  end
  return plural or (singular .. "s")
end

function Announcer.BuildStartMessage(count, range, flavorOn, forFun)
  count = tonumber(count) or 0
  local noun = Announcer.Plural(count, "player")
  local verb = count == 1 and "is" or "are"
  local message = string.format(
    "[KSOM] %d %s %s in. Everyone roll /roll %d now!",
    count,
    noun,
    verb,
    range
  )
  return Announcer.Clip(message)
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
  return Announcer.Clip(message)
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
  return Announcer.Clip(message)
end

function Announcer.StartRolls(engine)
  if engine.mode == "deathroll" then
    Announcer.Send(engine.channel, Announcer.BuildDeathrollStartMessage(engine, flavorEnabled()))
    return
  end
  local count = #engine:GetEntrantNames()
  Announcer.Send(engine.channel, Announcer.BuildStartMessage(count, engine.wager, flavorEnabled(), engine.forFun))
end

function Announcer.BuildRemindMessage(pending, mode, currentMax)
  pending = pending or {}
  if mode == "deathroll" then
    return string.format(
      "[KSOM] Deathroll: waiting on %s to /roll %d.",
      pending[1] or "someone",
      currentMax or 0
    )
  end
  return "[KSOM] Still waiting on: " .. table.concat(pending, ", ")
end

function Announcer.FlavorBagRemaining(key)
  local bag = flavorBags[key]
  if not bag then
    return 0
  end
  return #bag
end

function Announcer.Remind(engine)
  local pending = engine:GetPendingRollers()
  if #pending == 0 then
    Announcer.Local("Everyone expected has already rolled.")
    return
  end
  -- Remind stays a plain [KSOM] line and does not draw from the flavor bag.
  Announcer.Send(engine.channel, Announcer.Clip(Announcer.BuildRemindMessage(pending, engine.mode, engine.currentMax or engine.wager)))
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
  Announcer.Send(engine.channel, Announcer.Clip(message))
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
      return Announcer.Clip(message)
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
    return Announcer.Clip(message)
  end

  if result.practice then
    if result.forFun then
      local message = string.format(
        "[KSOM] Solo For Fun practice. %s rolled %s. No gold, just a warm-up.",
        result.player or "The lone entrant",
        Engine.FormatGold(result.high or 0)
      )
      return Announcer.Clip(message)
    end
    local message = string.format(
      "[KSOM] Solo practice round. %s rolled %s. No debt recorded.",
      result.player or "The lone entrant",
      Engine.FormatGold(result.high or 0)
    )
    return Announcer.Clip(message)
  end

  if result.push then
    if result.forFun then
      local message = string.format(
        "[KSOM] Everyone rolled %s. Push — bragging rights stay put.",
        Engine.FormatGold(result.high or 0)
      )
      return Announcer.Clip(message)
    end
    local message = string.format(
      "[KSOM] Everyone rolled %s. Push — nobody owes gold.",
      Engine.FormatGold(result.high or 0)
    )
    return Announcer.Clip(message)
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
    return Announcer.Clip(message)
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
  return Announcer.Clip(message)
end

function Announcer.Result(engine)
  local message = Announcer.BuildResultMessage(engine.result, flavorEnabled())
  if message then
    Announcer.Send(engine.channel, message)
  end
end

local function banListName()
  local settings = Database and Database.Settings and Database.Settings()
  local Settings = ns.Settings or _G.KSOM_Settings
  if Settings and Settings.BanListName then
    return Settings.BanListName(settings and settings.banListName)
  end
  return "Kurt List"
end

local function kurtListLine()
  local KurtList = ns.KurtList or _G.KSOM_KurtList
  local body = "You're on the " .. banListName() .. ", pal. Pay up first."
  if KurtList and KurtList.PublicBody then
    body = KurtList.PublicBody(banListName())
  end
  return Announcer.PrefixedFlavor(body)
end

function Announcer.KurtList(channel)
  Announcer.Send(channel or "SAY", kurtListLine())
end

function Announcer.BuildCancelMessage(forFun, flavorOn)
  return Announcer.Clip("[KSOM] Round cancelled.")
end

function Announcer.Cancel(channel, forFun)
  -- Cancel never posts the CurseForge ad.
  Announcer.Send(channel or "SAY", Announcer.BuildCancelMessage(forFun, flavorEnabled()))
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
    "/ksom export — copy stats as CSV for a spreadsheet",
    "/ksom resetstats — wipe session and all-time gold",
    "/ksom kurtlist add <name> [reason] — add a character to the ban list",
    "/ksom kurtlist remove <name> — remove a character from the ban list",
    "/ksom kurtlist list — show the ban list",
    "/ksom banlist — same as /ksom kurtlist",
    "/ksom kurtlist reason <name> <text> — edit a private ban reason",
    "/ksom kurtlist never <name> — never auto-ban this player",
    "/ksom kurtlist autoban <name> — allow auto-ban again",
    "/ksom debts — list recorded debts",
    "/ksom debt paid|partial|unpaid|forgiven <id> — update a debt",
    "/ksom minimap — show or hide the minimap button",
    "/ksom minimap reset — show the minimap button at the default angle",
    "/ksom minimapdebug — print minimap button state",
    "/ksom stopsim — stop a running simulation",
    "/ksom simdebug — print simulation state",
    "/ksom testroll — preview the loot-style roll pop-up",
    "/ksom setup — run this character's setup wizard",
    "/ksom config — open the settings panel",
    "/ksom help — show this list",
  }
  for i = 1, #lines do
    Compat.Print(lines[i])
  end
end

return Announcer
