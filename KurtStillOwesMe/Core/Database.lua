local addonName, ns = ...
ns = ns or {}

local Engine = ns.Engine or _G.KSOM_Engine
local Settings = ns.Settings or _G.KSOM_Settings
local Stats = ns.Stats or _G.KSOM_Stats
local KurtList = ns.KurtList or _G.KSOM_KurtList
local Debts = ns.Debts or _G.KSOM_Debts
local MinimapMath = ns.Minimap or _G.KSOM_Minimap
local Gambler = ns.Gambler or _G.KSOM_Gambler
local FlavorLines = ns.FlavorLines or _G.KSOM_FlavorLines
local TabLedger = ns.TabLedger or _G.KSOM_TabLedger
local CharStore = ns.CharStore or _G.KSOM_CharStore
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

local function stampNow()
  local now
  if time then
    now = time()
  elseif os and os.time then
    now = os.time()
  end
  local dateText
  if date and now then
    dateText = date("%Y-%m-%d %H:%M", now)
  elseif Stats and Stats.FormatStamp then
    dateText = Stats.FormatStamp(now)
  end
  return { time = now, date = dateText }
end

function Database.Init()
  local freshInstall = type(KurtStillOwesMeDB) ~= "table" or next(KurtStillOwesMeDB) == nil
  KurtStillOwesMeDB = ensureTable(KurtStillOwesMeDB)
  local db = KurtStillOwesMeDB

  db.settings = ensureTable(db.settings)
  local previousVersion = tonumber(db.settings.settingsVersion) or 0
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
  if Stats and Stats.Migrate then
    Stats.Migrate(db)
  else
    db.players = ensureTable(db.players)
    db.history = ensureTable(db.history)
  end
  if KurtList and KurtList.Migrate then
    db.kurtList = KurtList.Migrate(db.kurtList)
  else
    db.kurtList = ensureTable(db.kurtList)
  end
  if Debts and Debts.Migrate then
    db.debts = Debts.Migrate(db.debts)
  else
    db.debts = ensureTable(db.debts)
  end
  db.mailTaken = ensureTable(db.mailTaken)
  db.paymentKeys = ensureTable(db.paymentKeys)
  db.neverAutoBan = ensureTable(db.neverAutoBan)
  db.nextDebtId = tonumber(db.nextDebtId) or 1
  if db.settings.forFun == nil then
    db.settings.forFun = false
  else
    db.settings.forFun = db.settings.forFun and true or false
  end
  local funRange = Engine and Engine.ParseFunRange and Engine.ParseFunRange(db.settings.funRollRange)
  db.settings.funRollRange = funRange or (Engine and Engine.DEFAULT_FUN_RANGE) or 100
  if Stats and Stats.NormalizeTab then
    db.settings.lastTab = Stats.NormalizeTab(db.settings.lastTab)
  elseif db.settings.lastTab ~= "stats" then
    db.settings.lastTab = "dealer"
  end
  if Stats and Stats.NormalizeFilter then
    db.settings.statsFilter = Stats.NormalizeFilter(db.settings.statsFilter)
  else
    db.settings.statsFilter = db.settings.statsFilter or "all"
  end
  if MinimapMath and MinimapMath.EnsureDb then
    MinimapMath.EnsureDb(db.settings)
  elseif db.settings.minimapAngle == nil then
    db.settings.minimapAngle = 220
  end
  if Gambler and Gambler.MigrateStats then
    db.gamblerStats = Gambler.MigrateStats(db.gamblerStats)
  else
    db.gamblerStats = db.gamblerStats or {}
  end
  if type(db.dealerRollStats) ~= "table" then
    db.dealerRollStats = { wins = 0, losses = 0, goldWon = 0, goldLost = 0, games = 0, biggestWin = 0, net = 0, winRate = 0 }
  end
  if Gambler and Gambler.MigrateHistory then
    db.gamblerHistory = Gambler.MigrateHistory(db.gamblerHistory)
  else
    db.gamblerHistory = db.gamblerHistory or {}
  end
  if db.settings.gamblerLastTab ~= "stats" and db.settings.gamblerLastTab ~= "table" then
    db.settings.gamblerLastTab = "table"
  end
  db.settings.plugRoundCount = tonumber(db.settings.plugRoundCount) or 0
  if FlavorLines and FlavorLines.Migrate then
    db.flavorLines = FlavorLines.Migrate(db.flavorLines)
  else
    db.flavorLines = ensureTable(db.flavorLines)
  end
  if TabLedger and TabLedger.Ensure then
    db.tabLedger = TabLedger.Ensure(db.tabLedger)
  else
    db.tabLedger = ensureTable(db.tabLedger)
  end
  db.nicknames = ensureTable(db.nicknames)
  if CharStore then
    KurtStillOwesMeCharDB = CharStore.Ensure(KurtStillOwesMeCharDB)
    CharStore.Prefill(KurtStillOwesMeCharDB, db.settings)
    if previousVersion < 4 or not db.settings.charSettingsRecovered then
      CharStore.Recover(KurtStillOwesMeCharDB, db.settings, Settings and Settings.DEFAULTS)
    else
      CharStore.AdoptSetup(KurtStillOwesMeCharDB, db.settings)
    end
    if Settings and Settings.SanitizeValue then
      for key in pairs(CharStore.KEYS) do
        if KurtStillOwesMeCharDB[key] ~= nil and Settings.GetOption and Settings.GetOption(key) then
          KurtStillOwesMeCharDB[key] = Settings.SanitizeValue(key, KurtStillOwesMeCharDB[key])
        end
      end
    end
    db.char = KurtStillOwesMeCharDB
  end
  if MinimapMath and MinimapMath.MigrateShow then
    MinimapMath.MigrateShow(db.settings, db.char)
  end
  db.settings.settingsVersion = (Settings and Settings.VERSION) or db.settings.settingsVersion or 4
  db.settings.charSettingsRecovered = true
  -- Session gold is kept in memory for this login / reload cycle.
  ns.session = ns.session or {}
  ns.funSession = ns.funSession or {}
  ns.sessionPlayers = ns.sessionPlayers or {}
  ns.sessionHistory = ns.sessionHistory or {}

  ns.db = db
  return db
end

function Database.Get()
  return ns.db or Database.Init()
end

function Database.Char()
  local db = Database.Get()
  if CharStore then
    KurtStillOwesMeCharDB = CharStore.Ensure(KurtStillOwesMeCharDB or db.char)
    db.char = KurtStillOwesMeCharDB
  end
  return db.char or {}
end

function Database.Settings()
  local settings = Database.Get().settings
  local charDb = Database.Char()
  if not CharStore then
    return settings
  end
  if ns.settingsView and ns.settingsViewAccount == settings and ns.settingsViewChar == charDb then
    return ns.settingsView
  end
  local view = setmetatable({}, {
    __index = function(_, key)
      if CharStore.KEYS[key] and charDb[key] ~= nil then
        return charDb[key]
      end
      return settings[key]
    end,
    __newindex = function(_, key, value)
      if CharStore.KEYS[key] then
        charDb[key] = value
      else
        settings[key] = value
      end
    end,
  })
  ns.settingsView = view
  ns.settingsViewAccount = settings
  ns.settingsViewChar = charDb
  return view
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
  if not result then
    return
  end
  local db = Database.Get()
  local stamp = stampNow()
  if Stats then
    db.history = Stats.AppendHistory(db.history, Stats.HistoryEntry(result, stamp))
    ns.sessionHistory = Stats.AppendHistory(ns.sessionHistory or {}, Stats.HistoryEntry(result, stamp))
    ns.sessionPlayers = ns.sessionPlayers or {}
    Stats.ApplyResult(db.players, result)
    Stats.ApplyResult(ns.sessionPlayers, result)
  end

  if result.practice or result.push or not result.winner or not result.loser then
    return
  end
  if Debts and not result.forFun then
    db.nextDebtId = tonumber(db.nextDebtId) or 1
    local debt = Debts.CreateFromResult(result, {
      time = stamp.time,
      date = stamp.date,
      roundId = "round-" .. tostring(db.nextDebtId),
    }, "debt-" .. tostring(db.nextDebtId))
    if debt then
      db.debts = db.debts or {}
      db.debts[#db.debts + 1] = debt
      db.nextDebtId = db.nextDebtId + 1
    end
  end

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
  if Stats and db.players then
    local winner = db.players[result.winner]
    local loser = db.players[result.loser]
    if winner then
      winner.net = tonumber(db.allTime[result.winner]) or winner.net
    end
    if loser then
      loser.net = tonumber(db.allTime[result.loser]) or loser.net
    end
  end
end

function Database.Debts()
  local db = Database.Get()
  db.debts = db.debts or {}
  return db.debts
end

function Database.KurtList()
  local db = Database.Get()
  db.kurtList = db.kurtList or {}
  return db.kurtList
end

function Database.NeverAutoBan()
  local db = Database.Get()
  db.neverAutoBan = db.neverAutoBan or {}
  return db.neverAutoBan
end

function Database.ResetStats()
  local db = Database.Get()
  ns.session = {}
  ns.funSession = {}
  ns.sessionPlayers = {}
  ns.sessionHistory = {}
  db.allTime = {}
  db.funAllTime = {}
  db.players = {}
  db.history = {}
end

function Database.GetStatsView(scope, filter)
  local db = Database.Get()
  local players, allTime, funAllTime, history
  if scope == "session" then
    players = ns.sessionPlayers or {}
    allTime = ns.session or {}
    funAllTime = ns.funSession or {}
    history = ns.sessionHistory or {}
  else
    players = db.players or {}
    allTime = db.allTime or {}
    funAllTime = db.funAllTime or {}
    history = db.history or {}
  end
  filter = Stats and Stats.NormalizeFilter(filter or db.settings.statsFilter) or "all"
  if Stats and filter ~= "all" then
    history = Stats.FilterHistory(history, filter)
    players = Stats.AggregateHistory(history, "all")
    allTime = {}
    funAllTime = {}
    for name, row in pairs(players) do
      allTime[name] = row.net
    end
  elseif Stats then
    for i = 1, #history do
      Stats.MigrateHistoryEntry(history[i])
    end
  end
  local rows = Stats and Stats.PlayerRows(players, allTime, funAllTime) or {}
  local summary = Stats and Stats.Summary(players, allTime, funAllTime, history, filter) or {}
  return {
    rows = rows,
    history = history,
    summary = summary,
    filter = filter,
  }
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
        "  %d. %s  %d %s, %d %s",
        i,
        funRows[i].name,
        funRows[i].wins,
        (tonumber(funRows[i].wins) or 0) == 1 and "win" or "wins",
        funRows[i].losses,
        (tonumber(funRows[i].losses) or 0) == 1 and "loss" or "losses"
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
