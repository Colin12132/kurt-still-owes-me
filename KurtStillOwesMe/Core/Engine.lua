-- Pure round logic for Kurt Still Owes Me.
-- No WoW UI or event APIs: this file can be loaded and unit-tested outside the game.

local Engine = {}
Engine.__index = Engine

Engine.STATE = {
  IDLE = "IDLE",
  ACCEPTING_ENTRIES = "ACCEPTING_ENTRIES",
  ROLLING = "ROLLING",
  TIEBREAKER = "TIEBREAKER",
  COMPLETE = "COMPLETE",
}

Engine.MODE = {
  HIGHLOW = "highlow",
  DEATHROLL = "deathroll",
}

Engine.CHANNELS = {
  RAID = true,
  PARTY = true,
  GUILD = true,
  SAY = true,
}

Engine.MIN_WAGER = 2
-- /roll accepts an upper bound of 1,000,000. Retail gold can go higher
-- (9,999,999), but the roll range equals the wager, so the wager cannot
-- exceed the /roll maximum. The original 1,000,000 cap had no comment;
-- it matches that /roll limit.
Engine.MAX_WAGER = 1000000
Engine.DEFAULT_WAGER = 1000000
-- For Fun rounds have no gold wager. The dealer box is the /roll range,
-- from 2 to 1,000,000. Empty input falls back to 100.
Engine.MIN_FUN_RANGE = 2
Engine.MAX_FUN_RANGE = 1000000
Engine.DEFAULT_FUN_RANGE = 100
Engine.MIN_ENTRANTS = 1
Engine.DEATHROLL_SEATS = 2
Engine.DEFAULT_ROLL_FORMAT = "%s rolls %d (%d-%d)"

local function trim(value)
  if type(value) ~= "string" then
    return ""
  end
  return (value:gsub("^%s+", ""):gsub("%s+$", ""))
end

local function copyList(list)
  local out = {}
  for i = 1, #list do
    out[i] = list[i]
  end
  return out
end

local function sortedKeys(map)
  local keys = {}
  for key in pairs(map) do
    keys[#keys + 1] = key
  end
  table.sort(keys, function(a, b)
    return string.lower(a) < string.lower(b)
  end)
  return keys
end

function Engine.FormatGold(amount)
  local n = math.floor(tonumber(amount) or 0)
  local sign = ""
  if n < 0 then
    sign = "-"
    n = -n
  end
  local digits = tostring(n)
  local formatted = digits:reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")
  return sign .. formatted
end

function Engine.ParseWager(text)
  local raw = trim(tostring(text or ""))
  raw = raw:gsub(",", ""):gsub("[gG]$", "")
  raw = trim(raw)
  local wager = tonumber(raw)
  if not wager then
    return nil, "Enter a gold wager, for example 10000."
  end
  if wager ~= math.floor(wager) then
    return nil, "Wager must be a whole number of gold."
  end
  if wager < Engine.MIN_WAGER or wager > Engine.MAX_WAGER then
    return nil, "Wager must be between " .. Engine.MIN_WAGER .. " and " .. Engine.FormatGold(Engine.MAX_WAGER) .. " gold."
  end
  return wager
end

function Engine.ParseFunRange(text)
  local raw = trim(tostring(text or ""))
  if raw == "" then
    return Engine.DEFAULT_FUN_RANGE
  end
  raw = raw:gsub(",", "")
  raw = trim(raw)
  local range = tonumber(raw)
  if not range then
    return nil, "Enter a For Fun roll range, for example 100."
  end
  if range ~= math.floor(range) then
    return nil, "For Fun roll range must be a whole number."
  end
  if range < Engine.MIN_FUN_RANGE or range > Engine.MAX_FUN_RANGE then
    return nil, "For Fun roll range must be between " .. Engine.MIN_FUN_RANGE .. " and " .. Engine.FormatGold(Engine.MAX_FUN_RANGE) .. "."
  end
  return range
end

function Engine.NormalizeMode(mode)
  local value = string.lower(trim(tostring(mode or "")))
  if value == "deathroll" or value == "dr" then
    return Engine.MODE.DEATHROLL
  end
  return Engine.MODE.HIGHLOW
end

function Engine.ParseDeathrollStart(text, wager)
  local raw = trim(tostring(text or ""))
  if raw == "" or raw == "0" then
    return Engine.ParseWager(wager)
  end
  return Engine.ParseWager(raw)
end

function Engine.NormalizeChannel(channel)
  local value = string.upper(trim(tostring(channel or "")))
  if value == "P" or value == "PARTY" then
    return "PARTY"
  end
  if value == "R" or value == "RAID" or value == "RA" then
    return "RAID"
  end
  if value == "G" or value == "GUILD" then
    return "GUILD"
  end
  if value == "S" or value == "SAY" then
    return "SAY"
  end
  return nil
end

-- Split "Name-Realm" into character and realm. Same-realm names have no hyphen.
function Engine.SplitName(fullName)
  local cleaned = trim(fullName or "")
  local name, realm = cleaned:match("^([^%-]+)%-(.+)$")
  if name then
    return name, realm
  end
  return cleaned, nil
end

function Engine.NameKey(fullName)
  return string.lower(trim(fullName or ""):gsub("%s+", ""))
end

function Engine.ShortNameKey(fullName)
  local name = Engine.SplitName(fullName)
  return string.lower(name)
end

local MAGIC = {
  ["^"] = true, ["$"] = true, ["("] = true, [")"] = true, ["%"] = true,
  ["."] = true, ["["] = true, ["]"] = true, ["*"] = true, ["+"] = true,
  ["-"] = true, ["?"] = true,
}

local function escapePatternChar(ch)
  if MAGIC[ch] then
    return "%" .. ch
  end
  return ch
end

-- Convert a printf-style global string (including %1$s positional forms) into a Lua pattern.
-- Returns pattern, captureMap where captureMap[i] is the original format argument index.
function Engine.FormatToPattern(fmt)
  if type(fmt) ~= "string" or fmt == "" then
    fmt = Engine.DEFAULT_ROLL_FORMAT
  end

  local parts = {}
  local captureMap = {}
  local i = 1
  local sequential = 0
  local length = #fmt

  while i <= length do
    local ch = fmt:sub(i, i)
    if ch == "%" then
      local positional, spec = fmt:sub(i):match("^%%(%d+)%$([sd])")
      if positional then
        captureMap[#captureMap + 1] = tonumber(positional)
        parts[#parts + 1] = (spec == "s") and "(.+)" or "(%d+)"
        i = i + #("%" .. positional .. "$" .. spec)
      else
        local simple = fmt:sub(i):match("^%%([sd])")
        if simple then
          sequential = sequential + 1
          captureMap[#captureMap + 1] = sequential
          parts[#parts + 1] = (simple == "s") and "(.+)" or "(%d+)"
          i = i + 2
        elseif fmt:sub(i, i + 1) == "%%" then
          parts[#parts + 1] = "%%"
          i = i + 2
        else
          parts[#parts + 1] = "%%"
          i = i + 1
        end
      end
    else
      parts[#parts + 1] = escapePatternChar(ch)
      i = i + 1
    end
  end

  return "^" .. table.concat(parts) .. "$", captureMap
end

function Engine.ParseRollMessage(message, format)
  if type(message) ~= "string" then
    return nil
  end
  local pattern, captureMap = Engine.FormatToPattern(format or Engine.DEFAULT_ROLL_FORMAT)
  local captures = { message:match(pattern) }
  if not captures[1] then
    return nil
  end

  local args = {}
  for index = 1, #captureMap do
    args[captureMap[index]] = captures[index]
  end

  local name = trim(args[1] or "")
  local roll = tonumber(args[2])
  local minRoll = tonumber(args[3])
  local maxRoll = tonumber(args[4])
  if name == "" or not roll or not minRoll or not maxRoll then
    return nil
  end
  return name, roll, minRoll, maxRoll
end

function Engine.new(options)
  options = options or {}
  local self = setmetatable({}, Engine)
  self.rollFormat = options.rollFormat or Engine.DEFAULT_ROLL_FORMAT
  self.random = options.random or math.random
  self.simulation = options.simulation and true or false
  self:Reset()
  return self
end

function Engine:SetRollFormat(format)
  if type(format) == "string" and format ~= "" then
    self.rollFormat = format
  end
end

function Engine:Reset()
  local simulation = self.simulation and true or false
  self.state = Engine.STATE.IDLE
  self.wager = nil
  self.channel = nil
  self.entrants = {}
  self.entrantOrder = {}
  self.rolls = {}
  self.tieRolls = {}
  self.highValue = nil
  self.lowValue = nil
  self.highGroup = {}
  self.lowGroup = {}
  self.winner = nil
  self.loser = nil
  self.payout = 0
  self.push = false
  self.practice = false
  self.forFun = false
  self.mode = Engine.MODE.HIGHLOW
  self.startRoll = nil
  self.currentMax = nil
  self.currentTurn = nil
  self.lastRoll = nil
  self.firstKey = nil
  self.firstMode = "coin"
  self.result = nil
  self.simulation = simulation
end

function Engine:GetState()
  return self.state
end

function Engine:_findEntrantKey(playerName)
  local key = Engine.NameKey(playerName)
  if key ~= "" and self.entrants[key] then
    return key
  end

  local shortKey = Engine.ShortNameKey(playerName)
  if shortKey == "" then
    return nil
  end

  local matches = {}
  for entrantKey, entrant in pairs(self.entrants) do
    if Engine.ShortNameKey(entrant.name) == shortKey then
      matches[#matches + 1] = entrantKey
    end
  end

  if #matches == 1 then
    -- A bare name matches the unique entrant with that character name.
    -- A fully qualified Name-Realm only matches if the stored name shares that realm
    -- or was stored without a realm.
    local _, incomingRealm = Engine.SplitName(playerName)
    if incomingRealm then
      local stored = self.entrants[matches[1]]
      local _, storedRealm = Engine.SplitName(stored.name)
      if storedRealm and Engine.NameKey(storedRealm) ~= Engine.NameKey(incomingRealm) then
        return nil
      end
    end
    return matches[1]
  end

  return nil
end

function Engine:_entrantCount()
  return #self.entrantOrder
end

function Engine:_addEntrant(playerName)
  local display = trim(playerName)
  local key = Engine.NameKey(display)
  if key == "" then
    return false, "invalid"
  end

  local existing = self:_findEntrantKey(display)
  if existing then
    return false, "duplicate"
  end

  self.entrants[key] = { name = display, key = key }
  self.entrantOrder[#self.entrantOrder + 1] = key
  return true, "entered"
end

function Engine:_removeEntrant(playerName)
  local key = self:_findEntrantKey(playerName)
  if not key then
    return false, "missing"
  end

  self.entrants[key] = nil
  for index = 1, #self.entrantOrder do
    if self.entrantOrder[index] == key then
      table.remove(self.entrantOrder, index)
      break
    end
  end
  self.rolls[key] = nil
  return true, "left"
end

function Engine:OpenEntries(wager, channel, forFun, options)
  if self.state ~= Engine.STATE.IDLE and self.state ~= Engine.STATE.COMPLETE then
    return false, "Finish or cancel the current round before opening entries."
  end

  options = options or {}
  forFun = forFun and true or false
  local mode = Engine.NormalizeMode(options.mode)
  local parsed, err
  if forFun then
    parsed, err = Engine.ParseFunRange(wager)
  else
    parsed, err = Engine.ParseWager(wager)
  end
  if not parsed then
    return false, err
  end

  local startRoll = parsed
  if mode == Engine.MODE.DEATHROLL then
    startRoll, err = Engine.ParseDeathrollStart(options.startRoll, parsed)
    if not startRoll then
      return false, err
    end
  end

  local normalized = Engine.NormalizeChannel(channel)
  if not normalized then
    return false, "Choose Party, Raid, Guild, or Say."
  end

  self:Reset()
  self.state = Engine.STATE.ACCEPTING_ENTRIES
  self.wager = parsed
  self.channel = normalized
  self.forFun = forFun
  self.mode = mode
  self.startRoll = startRoll
  self.currentMax = startRoll
  self.firstMode = options.firstMode == "order" and "order" or "coin"
  return true
end

function Engine:RemoveEntrant(playerName)
  if self.mode == Engine.MODE.DEATHROLL and self.state == Engine.STATE.ROLLING then
    return self:Forfeit(playerName)
  end
  if self.state ~= Engine.STATE.ACCEPTING_ENTRIES and self.state ~= Engine.STATE.ROLLING and self.state ~= Engine.STATE.TIEBREAKER then
    return false, "No open round to remove that player from."
  end
  return self:_removeEntrant(playerName)
end

function Engine:HandleChat(playerName, message)
  local text = trim(message)
  if self.mode == Engine.MODE.DEATHROLL and self.state == Engine.STATE.ROLLING and text == "-1" then
    local ok = self:Forfeit(playerName)
    if ok then
      return "forfeit"
    end
    return "ignored"
  end
  if self.state ~= Engine.STATE.ACCEPTING_ENTRIES then
    return "ignored"
  end

  local text = trim(message)
  if text == "1" then
    if self.mode == Engine.MODE.DEATHROLL and self:_entrantCount() >= Engine.DEATHROLL_SEATS then
      if self:_findEntrantKey(playerName) then
        return "duplicate"
      end
      return "full"
    end
    local ok, reason = self:_addEntrant(playerName)
    if ok then
      return "entered"
    end
    return reason
  end

  if text == "-1" then
    local ok = self:_removeEntrant(playerName)
    if ok then
      return "left"
    end
    return "ignored"
  end

  return "ignored"
end

function Engine:_otherKey(key)
  for i = 1, #self.entrantOrder do
    if self.entrantOrder[i] ~= key then
      return self.entrantOrder[i]
    end
  end
  -- A simulated solo deathroll has no opponent, so the same player keeps the turn.
  if self.simulation and self.entrantOrder[1] then
    return self.entrantOrder[1]
  end
  return nil
end

function Engine:_chooseFirstKey()
  if self.firstMode == "order" or #self.entrantOrder < 2 then
    return self.entrantOrder[1]
  end
  local flip = self.random(2)
  if flip == 2 then
    return self.entrantOrder[2]
  end
  return self.entrantOrder[1]
end

function Engine:StartRolls()
  if self.state ~= Engine.STATE.ACCEPTING_ENTRIES then
    return false, "Open entries before starting rolls."
  end
  if self.mode == Engine.MODE.DEATHROLL then
    local seats = self:_entrantCount()
    if self.simulation then
      if seats < 1 or seats > Engine.DEATHROLL_SEATS then
        return false, "A simulated deathroll uses 1 or 2 players."
      end
    elseif seats ~= Engine.DEATHROLL_SEATS then
      return false, "Deathroll needs exactly 2 players."
    end
  elseif self:_entrantCount() < Engine.MIN_ENTRANTS then
    return false, "Need at least 1 entrant to start rolls."
  end

  self.state = Engine.STATE.ROLLING
  if self.mode == Engine.MODE.DEATHROLL then
    self.rolls = {}
    self.firstKey = self:_chooseFirstKey()
    self.currentTurn = self.firstKey
    self.currentMax = self.startRoll or self.wager
    self.lastRoll = nil
    self.result = nil
    return true
  end
  self.rolls = {}
  self.tieRolls = {}
  self.highGroup = {}
  self.lowGroup = {}
  self.winner = nil
  self.loser = nil
  self.payout = 0
  self.push = false
  self.practice = false
  self.result = nil
  return true
end

function Engine:_expectedRollKeys()
  if self.state == Engine.STATE.ROLLING then
    return copyList(self.entrantOrder)
  end
  if self.state == Engine.STATE.TIEBREAKER then
    local seen = {}
    local keys = {}
    local function addGroup(group)
      -- A group of one is already decided; only unresolved ties re-roll.
      if #group < 2 then
        return
      end
      for i = 1, #group do
        local key = group[i]
        if not seen[key] then
          seen[key] = true
          keys[#keys + 1] = key
        end
      end
    end
    addGroup(self.highGroup)
    addGroup(self.lowGroup)
    return keys
  end
  return {}
end

function Engine:_currentRollMap()
  if self.state == Engine.STATE.TIEBREAKER then
    return self.tieRolls
  end
  return self.rolls
end

function Engine:GetPendingRollers()
  if self.mode == Engine.MODE.DEATHROLL and self.state == Engine.STATE.ROLLING then
    local entrant = self.currentTurn and self.entrants[self.currentTurn]
    if entrant then
      return { entrant.name }
    end
    return {}
  end
  local pending = {}
  local expected = self:_expectedRollKeys()
  local rolls = self:_currentRollMap()
  for i = 1, #expected do
    local key = expected[i]
    if rolls[key] == nil then
      local entrant = self.entrants[key]
      pending[#pending + 1] = entrant and entrant.name or key
    end
  end
  table.sort(pending, function(a, b)
    return string.lower(a) < string.lower(b)
  end)
  return pending
end

function Engine:_recordRollForKey(key, roll)
  local rolls = self:_currentRollMap()
  if rolls[key] ~= nil then
    return "duplicate"
  end
  rolls[key] = roll
  return "recorded"
end

function Engine:Forfeit(playerName)
  if self.mode ~= Engine.MODE.DEATHROLL or self.state ~= Engine.STATE.ROLLING then
    return false, "No deathroll is in progress."
  end
  local key = self:_findEntrantKey(playerName)
  if not key then
    return false, "That player is not in this deathroll."
  end
  local winnerKey = self:_otherKey(key)
  self.lastRoll = self.lastRoll
  self:_completeRound(winnerKey, key, self.wager, false, false)
  if self.result then
    self.result.forfeit = true
    self.result.deathroll = true
    self.result.mode = Engine.MODE.DEATHROLL
  end
  return true, self.result
end

function Engine:_recordDeathroll(playerName, roll, minRoll, maxRoll)
  roll = tonumber(roll)
  minRoll = tonumber(minRoll)
  maxRoll = tonumber(maxRoll)
  if not roll or not minRoll or not maxRoll then
    return "ignored"
  end
  local key = self:_findEntrantKey(playerName)
  if not key then
    return "non_entrant"
  end
  if key ~= self.currentTurn then
    return "wrong_turn"
  end
  if minRoll ~= 1 or maxRoll ~= self.currentMax then
    return "wrong_range"
  end
  if roll < minRoll or roll > maxRoll then
    return "ignored"
  end

  self.rolls[key] = roll
  self.lastRoll = roll
  if roll == 1 then
    local winnerKey = self:_otherKey(key)
    if self.simulation and winnerKey == key then
      -- Solo simulated deathroll ends at 1. The solo player is shown as the winner.
      self:_completeRound(key, nil, 0, false, false)
    else
      self:_completeRound(winnerKey, key, self.wager, false, false)
    end
    if self.result then
      self.result.deathroll = true
      self.result.mode = Engine.MODE.DEATHROLL
      self.result.high = self.startRoll
      self.result.low = 1
    end
    return "recorded"
  end

  self.currentMax = roll
  self.currentTurn = self:_otherKey(key)
  return "recorded"
end

function Engine:RecordRoll(playerName, roll, minRoll, maxRoll)
  if self.mode == Engine.MODE.DEATHROLL then
    if self.state ~= Engine.STATE.ROLLING then
      return "ignored"
    end
    return self:_recordDeathroll(playerName, roll, minRoll, maxRoll)
  end
  if self.state ~= Engine.STATE.ROLLING and self.state ~= Engine.STATE.TIEBREAKER then
    return "ignored"
  end

  roll = tonumber(roll)
  minRoll = tonumber(minRoll)
  maxRoll = tonumber(maxRoll)
  if not roll or not minRoll or not maxRoll then
    return "ignored"
  end
  if minRoll ~= 1 or maxRoll ~= self.wager then
    return "wrong_range"
  end
  if roll < minRoll or roll > maxRoll then
    return "ignored"
  end

  local key = self:_findEntrantKey(playerName)
  if not key then
    return "non_entrant"
  end

  local expected = self:_expectedRollKeys()
  local allowed = false
  for i = 1, #expected do
    if expected[i] == key then
      allowed = true
      break
    end
  end
  if not allowed then
    return "not_in_tiebreak"
  end

  local status = self:_recordRollForKey(key, roll)
  if status == "recorded" and #self:GetPendingRollers() == 0 then
    self:_resolveCurrentPhase()
  end
  return status
end

function Engine:HandleRollMessage(message)
  local name, roll, minRoll, maxRoll = Engine.ParseRollMessage(message, self.rollFormat)
  if not name then
    return "ignored"
  end
  return self:RecordRoll(name, roll, minRoll, maxRoll)
end

function Engine:_valuesFrom(keys, rollMap)
  local values = {}
  for i = 1, #keys do
    local key = keys[i]
    if rollMap[key] ~= nil then
      values[#values + 1] = { key = key, roll = rollMap[key] }
    end
  end
  return values
end

function Engine:_extremeGroups(entries, pickHigh)
  if #entries == 0 then
    return {}, nil
  end
  local best = entries[1].roll
  for i = 2, #entries do
    if pickHigh then
      if entries[i].roll > best then
        best = entries[i].roll
      end
    elseif entries[i].roll < best then
      best = entries[i].roll
    end
  end
  local group = {}
  for i = 1, #entries do
    if entries[i].roll == best then
      group[#group + 1] = entries[i].key
    end
  end
  table.sort(group)
  return group, best
end

function Engine:_completeRound(winnerKey, loserKey, payout, push, practice)
  self.state = Engine.STATE.COMPLETE
  self.push = push and true or false
  self.practice = practice and true or false
  if self.forFun or self.practice or self.push then
    payout = 0
  end
  self.payout = payout or 0
  self.winner = winnerKey and self.entrants[winnerKey] and self.entrants[winnerKey].name or nil
  self.loser = loserKey and self.entrants[loserKey] and self.entrants[loserKey].name or nil
  self.highGroup = {}
  self.lowGroup = {}
  self.result = {
    winner = self.winner,
    loser = self.loser,
    payout = self.payout,
    push = self.push,
    practice = self.practice,
    forFun = self.forFun and true or false,
    player = self.practice and (self.entrants[self.entrantOrder[1]] and self.entrants[self.entrantOrder[1]].name) or nil,
    high = self.highValue or self.lastRoll,
    low = self.lowValue,
    lastRoll = self.lastRoll,
    wager = self.wager,
    deathroll = self.mode == Engine.MODE.DEATHROLL,
    mode = self.mode,
    startRoll = self.startRoll,
    entrants = self:GetEntrantNames(),
    simulation = self.simulation and true or false,
  }
  return self.result
end

function Engine:_beginTiebreaker(highGroup, lowGroup)
  self.state = Engine.STATE.TIEBREAKER
  self.highGroup = highGroup
  self.lowGroup = lowGroup
  self.tieRolls = {}
  self.winner = (#highGroup == 1) and self.entrants[highGroup[1]].name or nil
  self.loser = (#lowGroup == 1) and self.entrants[lowGroup[1]].name or nil
end

function Engine:_resolveMainRound(requireAll)
  local rolled = self:_valuesFrom(self.entrantOrder, self.rolls)
  if self:_entrantCount() == 1 then
    if #rolled < 1 then
      return false, "Need the practice roll before finishing."
    end
    self.highValue = rolled[1].roll
    self.lowValue = rolled[1].roll
    if self.simulation then
      -- Simulation still names a winner so the winner pop-up can open.
      self:_completeRound(rolled[1].key, nil, 0, false, false)
      return true, self.result
    end
    self:_completeRound(nil, nil, 0, false, true)
    return true, self.result
  end
  if #rolled < 2 then
    return false, "Need at least 2 recorded rolls to finish."
  end
  if requireAll and #rolled < self:_entrantCount() then
    return false, "Waiting on remaining rolls."
  end

  local highGroup, highValue = self:_extremeGroups(rolled, true)
  local lowGroup, lowValue = self:_extremeGroups(rolled, false)
  self.highValue = highValue
  self.lowValue = lowValue

  if highValue == lowValue then
    self:_completeRound(nil, nil, 0, true)
    return true, self.result
  end

  if #highGroup == 1 and #lowGroup == 1 then
    self:_completeRound(highGroup[1], lowGroup[1], highValue - lowValue, false)
    return true, self.result
  end

  self:_beginTiebreaker(highGroup, lowGroup)
  return true, "tiebreaker"
end

function Engine:_resolveTiebreaker(requireAll)
  local highEntries = self:_valuesFrom(self.highGroup, self.tieRolls)
  local lowEntries = self:_valuesFrom(self.lowGroup, self.tieRolls)

  local highNeedsRolls = #self.highGroup > 1
  local lowNeedsRolls = #self.lowGroup > 1

  if requireAll then
    if (highNeedsRolls and #highEntries < #self.highGroup) or (lowNeedsRolls and #lowEntries < #self.lowGroup) then
      return false, "Waiting on remaining tie-breaker rolls."
    end
  end

  local nextHigh = copyList(self.highGroup)
  local nextLow = copyList(self.lowGroup)

  if highNeedsRolls then
    if #highEntries < 1 then
      return false, "Need at least one high tie-breaker roll to finish."
    end
    local group = self:_extremeGroups(highEntries, true)
    nextHigh = group
  end

  if lowNeedsRolls then
    if #lowEntries < 1 then
      return false, "Need at least one low tie-breaker roll to finish."
    end
    local group = self:_extremeGroups(lowEntries, false)
    nextLow = group
  end

  if #nextHigh == 1 and #nextLow == 1 then
    if nextHigh[1] == nextLow[1] then
      -- Pathological overlap: treat as unresolved and keep rolling the tied players.
      self:_beginTiebreaker(nextHigh, nextLow)
      return true, "tiebreaker"
    end
    self:_completeRound(nextHigh[1], nextLow[1], (self.highValue or 0) - (self.lowValue or 0), false)
    return true, self.result
  end

  self:_beginTiebreaker(nextHigh, nextLow)
  return true, "tiebreaker"
end

function Engine:_resolveCurrentPhase()
  if self.state == Engine.STATE.ROLLING then
    return self:_resolveMainRound(true)
  end
  if self.state == Engine.STATE.TIEBREAKER then
    return self:_resolveTiebreaker(true)
  end
  return false, "Nothing to resolve."
end

function Engine:Finish()
  if self.mode == Engine.MODE.DEATHROLL then
    return false, "Deathroll ends when someone rolls 1, leaves, or the dealer cancels."
  end
  if self.state == Engine.STATE.ROLLING then
    return self:_resolveMainRound(false)
  end
  if self.state == Engine.STATE.TIEBREAKER then
    return self:_resolveTiebreaker(false)
  end
  return false, "Rolls are not in progress."
end

function Engine:Cancel()
  if self.state == Engine.STATE.IDLE then
    return false, "No round is active."
  end
  self:Reset()
  return true
end

function Engine:GetEntrantNames()
  local names = {}
  for i = 1, #self.entrantOrder do
    local entrant = self.entrants[self.entrantOrder[i]]
    if entrant then
      names[#names + 1] = entrant.name
    end
  end
  return names
end

function Engine:GetSnapshot()
  local rows = {}
  local rollMap = self.rolls
  local tieMap = self.tieRolls
  for i = 1, #self.entrantOrder do
    local key = self.entrantOrder[i]
    local entrant = self.entrants[key]
    local status = "entered"
    local roll = rollMap[key]
    local tieRoll = tieMap[key]
    if self.state == Engine.STATE.ROLLING then
      status = roll and "rolled" or "waiting"
    elseif self.state == Engine.STATE.TIEBREAKER then
      local inTie = false
      for _, group in ipairs({ self.highGroup, self.lowGroup }) do
        for g = 1, #group do
          if group[g] == key then
            inTie = true
          end
        end
      end
      if inTie then
        status = tieRoll and "tie_rolled" or "tie_waiting"
      elseif roll then
        status = "rolled"
      end
    elseif self.state == Engine.STATE.COMPLETE then
      status = roll and "rolled" or "entered"
    end
    if self.mode == Engine.MODE.DEATHROLL and self.state == Engine.STATE.ROLLING then
      if key == self.currentTurn then
        status = "waiting"
      elseif roll then
        status = "rolled"
      end
    end
    rows[#rows + 1] = {
      name = entrant.name,
      roll = roll,
      tieRoll = tieRoll,
      status = status,
    }
  end

  local currentName = self.currentTurn and self.entrants[self.currentTurn] and self.entrants[self.currentTurn].name or nil
  local firstName = self.firstKey and self.entrants[self.firstKey] and self.entrants[self.firstKey].name or nil

  return {
    state = self.state,
    wager = self.wager,
    forFun = self.forFun and true or false,
    mode = self.mode,
    deathroll = self.mode == Engine.MODE.DEATHROLL,
    startRoll = self.startRoll,
    currentMax = self.currentMax,
    currentTurn = currentName,
    firstPlayer = firstName,
    lastRoll = self.lastRoll,
    channel = self.channel,
    entrants = rows,
    pending = self:GetPendingRollers(),
    high = self.highValue,
    low = self.lowValue,
    winner = self.winner,
    loser = self.loser,
    payout = self.payout,
    push = self.push,
    result = self.result,
    highGroup = self:_namesForKeys(self.highGroup),
    lowGroup = self:_namesForKeys(self.lowGroup),
  }
end

function Engine:_namesForKeys(keys)
  local names = {}
  for i = 1, #keys do
    local entrant = self.entrants[keys[i]]
    names[#names + 1] = entrant and entrant.name or keys[i]
  end
  return names
end

function Engine.RankLedger(ledger, limit)
  ledger = ledger or {}
  limit = limit or 5
  local winners = {}
  local losers = {}
  for name, amount in pairs(ledger) do
    amount = tonumber(amount) or 0
    if amount > 0 then
      winners[#winners + 1] = { name = name, amount = amount }
    elseif amount < 0 then
      losers[#losers + 1] = { name = name, amount = amount }
    end
  end
  table.sort(winners, function(a, b)
    if a.amount == b.amount then
      return string.lower(a.name) < string.lower(b.name)
    end
    return a.amount > b.amount
  end)
  table.sort(losers, function(a, b)
    if a.amount == b.amount then
      return string.lower(a.name) < string.lower(b.name)
    end
    return a.amount < b.amount
  end)

  local topWinners = {}
  local topLosers = {}
  for i = 1, math.min(limit, #winners) do
    topWinners[i] = winners[i]
  end
  for i = 1, math.min(limit, #losers) do
    topLosers[i] = losers[i]
  end
  return topWinners, topLosers
end

function Engine.ApplyPayout(ledger, winner, loser, payout)
  ledger = ledger or {}
  payout = tonumber(payout) or 0
  if payout <= 0 or not winner or not loser then
    return ledger
  end
  ledger[winner] = (tonumber(ledger[winner]) or 0) + payout
  ledger[loser] = (tonumber(ledger[loser]) or 0) - payout
  return ledger
end

local function funRecord(ledger, name)
  local row = ledger[name]
  if type(row) ~= "table" then
    row = { wins = 0, losses = 0 }
    ledger[name] = row
  end
  row.wins = tonumber(row.wins) or 0
  row.losses = tonumber(row.losses) or 0
  return row
end

function Engine.ApplyFunResult(ledger, winner, loser)
  ledger = ledger or {}
  if not winner or not loser or winner == loser then
    return ledger
  end
  local winRow = funRecord(ledger, winner)
  local loseRow = funRecord(ledger, loser)
  winRow.wins = winRow.wins + 1
  loseRow.losses = loseRow.losses + 1
  return ledger
end

function Engine.RankFunLedger(ledger, limit)
  ledger = ledger or {}
  limit = limit or 5
  local rows = {}
  for name, record in pairs(ledger) do
    if type(record) == "table" then
      local wins = tonumber(record.wins) or 0
      local losses = tonumber(record.losses) or 0
      if wins > 0 or losses > 0 then
        rows[#rows + 1] = { name = name, wins = wins, losses = losses }
      end
    end
  end
  table.sort(rows, function(a, b)
    if a.wins == b.wins then
      if a.losses == b.losses then
        return string.lower(a.name) < string.lower(b.name)
      end
      return a.losses < b.losses
    end
    return a.wins > b.wins
  end)

  local top = {}
  for i = 1, math.min(limit, #rows) do
    top[i] = rows[i]
  end
  return top
end

-- Exported for tests that want a stable entrant listing.
function Engine:_debugEntrantKeys()
  return sortedKeys(self.entrants)
end

local addonName, ns = ...
if type(ns) == "table" then
  ns.Engine = Engine
else
  _G.KSOM_Engine = Engine
end

return Engine
