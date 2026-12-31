local addonName, ns = ...
ns = ns or {}

local Engine = ns.Engine or _G.KSOM_Engine
local Settings = ns.Settings or _G.KSOM_Settings
local Database = {}
ns.Database = Database

local DEFAULTS = (Settings and Settings.DEFAULTS) or {
  defaultWager = 1000000,
  lastChannel = "RAID",
  flavor = true,
  point = "CENTER",
  relativePoint = "CENTER",
  x = 0,
  y = 0,
  width = 480,
  height = 560,
}

local function ensureTable(value)
  if type(value) ~= "table" then
    return {}
  end
  return value
end

function Database.Init()
  KurtStillOwesMeDB = ensureTable(KurtStillOwesMeDB)
  local db = KurtStillOwesMeDB

  db.settings = ensureTable(db.settings)
  if Settings and Settings.Migrate then
    Settings.Migrate(db.settings)
  else
    for key, value in pairs(DEFAULTS) do
      if db.settings[key] == nil then
        db.settings[key] = value
      end
    end
  end

  db.allTime = ensureTable(db.allTime)
  db.funAllTime = ensureTable(db.funAllTime)
  if db.settings.forFun == nil then
    db.settings.forFun = false
  else
    db.settings.forFun = db.settings.forFun and true or false
  end
  local funRange = Engine and Engine.ParseFunRange and Engine.ParseFunRange(db.settings.funRollRange)
  db.settings.funRollRange = funRange or (Engine and Engine.DEFAULT_FUN_RANGE) or 100
  -- Session gold is kept in memory for this login / reload cycle.
  ns.session = ns.session or {}
  ns.funSession = ns.funSession or {}

  ns.db = db
  return db
end

function Database.Get()
  return ns.db or Database.Init()
end

function Database.Settings()
  return Database.Get().settings
end

function Database.SavePosition(frame)
  if not frame then
    return
  end
  local point, _, relativePoint, x, y = frame:GetPoint(1)
  local settings = Database.Settings()
  settings.point = point or "CENTER"
  settings.relativePoint = relativePoint or "CENTER"
  settings.x = x or 0
  settings.y = y or 0
end

function Database.RestorePosition(frame)
  if not frame then
    return
  end
  local settings = Database.Settings()
  frame:ClearAllPoints()
  frame:SetPoint(
    settings.point or "CENTER",
    UIParent,
    settings.relativePoint or "CENTER",
    settings.x or 0,
    settings.y or 0
  )
end

function Database.SaveSize(frame)
  if not frame then
    return
  end
  local settings = Database.Settings()
  settings.width = frame:GetWidth()
  settings.height = frame:GetHeight()
end

function Database.ApplyResult(result)
  if not result or result.practice or result.push or not result.winner or not result.loser then
    return
  end
  local db = Database.Get()
  if result.forFun then
    ns.funSession = ns.funSession or {}
    db.funAllTime = ensureTable(db.funAllTime)
    Engine.ApplyFunResult(ns.funSession, result.winner, result.loser)
    Engine.ApplyFunResult(db.funAllTime, result.winner, result.loser)
    return
  end
  ns.session = ns.session or {}
  Engine.ApplyPayout(ns.session, result.winner, result.loser, result.payout)
  Engine.ApplyPayout(db.allTime, result.winner, result.loser, result.payout)
end

function Database.ResetStats()
  local db = Database.Get()
  ns.session = {}
  ns.funSession = {}
  db.allTime = {}
  db.funAllTime = {}
end

function Database.FormatStatsLines(scope)
  local db = Database.Get()
  local ledger = (scope == "session") and (ns.session or {}) or db.allTime
  local funLedger = (scope == "session") and (ns.funSession or {}) or (db.funAllTime or {})
  local winners, losers = Engine.RankLedger(ledger, 5)
  local funRows = Engine.RankFunLedger(funLedger, 5)
  local lines = {}
  local title = (scope == "session") and "Session ledger" or "All-time ledger"
  lines[#lines + 1] = title .. ":"

  if #winners == 0 and #losers == 0 then
    lines[#lines + 1] = "No gold has changed hands yet."
  end

  if #winners > 0 then
    lines[#lines + 1] = "Top winners:"
    for i = 1, #winners do
      lines[#lines + 1] = string.format(
        "  %d. %s  +%sg",
        i,
        winners[i].name,
        Engine.FormatGold(winners[i].amount)
      )
    end
  end

  if #losers > 0 then
    lines[#lines + 1] = "Top losers:"
    for i = 1, #losers do
      lines[#lines + 1] = string.format(
        "  %d. %s  %sg",
        i,
        losers[i].name,
        Engine.FormatGold(losers[i].amount)
      )
    end
  end

  if #funRows > 0 then
    lines[#lines + 1] = "For Fun bragging rights:"
    for i = 1, #funRows do
      lines[#lines + 1] = string.format(
        "  %d. %s  %d wins, %d losses",
        i,
        funRows[i].name,
        funRows[i].wins,
        funRows[i].losses
      )
    end
  end

  return lines
end

if type(ns) == "table" then
  ns.Database = Database
else
  _G.KSOM_Database = Database
end

return Database
