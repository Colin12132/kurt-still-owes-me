local addonName, ns = ...
ns = ns or {}

local Engine = ns.Engine
local Settings = ns.Settings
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
  -- Session gold is kept in memory for this login / reload cycle.
  ns.session = ns.session or {}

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
  ns.session = ns.session or {}
  Engine.ApplyPayout(ns.session, result.winner, result.loser, result.payout)
  Engine.ApplyPayout(db.allTime, result.winner, result.loser, result.payout)
end

function Database.ResetStats()
  local db = Database.Get()
  ns.session = {}
  db.allTime = {}
end

function Database.FormatStatsLines(scope)
  local db = Database.Get()
  local ledger = (scope == "session") and (ns.session or {}) or db.allTime
  local winners, losers = Engine.RankLedger(ledger, 5)
  local lines = {}
  local title = (scope == "session") and "Session ledger" or "All-time ledger"
  lines[#lines + 1] = title .. ":"

  if #winners == 0 and #losers == 0 then
    lines[#lines + 1] = "No gold has changed hands yet."
    return lines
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

  return lines
end

return Database
