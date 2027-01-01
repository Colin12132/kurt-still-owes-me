local addonName, ns = ...
ns = ns or {}

local Compat = ns.Compat
local Database = ns.Database
local Engine = ns.Engine
local Announcer = ns.Announcer
local Throttle = ns.Throttle
local EntryTimer = ns.EntryTimer
local Debts = ns.Debts
local UI = ns.UI
local SettingsPanel = ns.SettingsPanel
local MinimapButton = ns.MinimapButton
local GamblerUI = ns.GamblerUI
local Gambler = ns.Gambler
local ExportFrame = ns.ExportFrame

local Controller = {}
ns.Controller = Controller

local function banListName()
  if ns.Settings and ns.Settings.BanListName then
    return ns.Settings.BanListName(Database.Settings().banListName)
  end
  return "Kurt List"
end

local CHAT_EVENTS = {
  CHAT_MSG_RAID = "RAID",
  CHAT_MSG_RAID_LEADER = "RAID",
  CHAT_MSG_PARTY = "PARTY",
  CHAT_MSG_PARTY_LEADER = "PARTY",
  CHAT_MSG_GUILD = "GUILD",
  CHAT_MSG_SAY = "SAY",
}

local function refresh()
  if UI and UI.Refresh then
    UI.Refresh()
  end
  if ns.GamblerUI and ns.GamblerUI.Refresh then
    ns.GamblerUI.Refresh()
  end
  if ns.WagerPopup and ns.WagerPopup.Refresh then
    ns.WagerPopup.Refresh()
  end
  if ns.LootRollPopup and ns.LootRollPopup.Refresh then
    ns.LootRollPopup.Refresh()
  end
end

local function ensureThrottle()
  if not ns.throttle and Throttle then
    local cooldown = Throttle.DEFAULT_COOLDOWN
    if Database and Database.Settings then
      cooldown = Database.Settings().chatCooldown or cooldown
    end
    ns.throttle = Throttle.new({ cooldown = cooldown })
  end
  return ns.throttle
end

local function actionReady(key)
  local throttle = ensureThrottle()
  return not throttle or throttle:Ready(key)
end

local function beginActionCooldown(key)
  local throttle = ensureThrottle()
  if not throttle then
    return
  end
  throttle:Trigger(key)
  refresh()
  Compat.After(throttle.cooldown or Throttle.DEFAULT_COOLDOWN, refresh)
end

local entryTicker
local entryGeneration = 0

local function ensureEntryTimer()
  if not ns.entryTimer and EntryTimer then
    ns.entryTimer = EntryTimer.new()
  end
  return ns.entryTimer
end

function Controller.StopEntryTimer()
  entryGeneration = entryGeneration + 1
  if entryTicker and entryTicker.Cancel then
    entryTicker:Cancel()
  end
  entryTicker = nil
  local timer = ensureEntryTimer()
  if timer then
    timer:Stop()
  end
end

function Controller.EntrySecondsLeft()
  local timer = ensureEntryTimer()
  if not timer then
    return nil
  end
  return timer:Remaining()
end

local function entrantCount()
  if not ns.engine or not ns.engine.GetEntrantNames then
    return 0
  end
  return #ns.engine:GetEntrantNames()
end

local function postEntryLine(message)
  local throttle = ensureThrottle()
  if throttle and not throttle:Ready("entryWarn") then
    return false
  end
  Announcer.Send(ns.engine.channel, message)
  if throttle then
    throttle:Trigger("entryWarn")
  end
  return true
end

local function finishEntryCountdown()
  local timer = ensureEntryTimer()
  if not timer or not ns.engine then
    return
  end
  if ns.engine:GetState() ~= Engine.STATE.ACCEPTING_ENTRIES then
    Controller.StopEntryTimer()
    refresh()
    return
  end
  local action = timer:Tick(entrantCount())
  if action == "warn" then
    postEntryLine(EntryTimer.WarnMessage())
    refresh()
    return
  end
  if action == "cancel" then
    Controller.StopEntryTimer()
    local channel = ns.engine.channel
    ns.engine:Cancel()
    ns.payoutApplied = false
    Announcer.Send(channel, EntryTimer.ShortCancelMessage())
    refresh()
    return
  end
  if action == "start" then
    Controller.StopEntryTimer()
    local ok = ns.engine:StartRolls()
    if ok then
      Announcer.StartRolls(ns.engine)
    end
    refresh()
    return
  end
  refresh()
end

function Controller.StartEntryTimer()
  Controller.StopEntryTimer()
  local settings = Database.Settings()
  if not settings or settings.autoCloseEntries == false then
    return
  end
  local timer = ensureEntryTimer()
  if not timer or not ns.engine then
    return
  end
  local generation = timer:Start(settings.entryTime, ns.engine.mode)
  entryGeneration = generation
  if C_Timer and C_Timer.NewTicker then
    entryTicker = C_Timer.NewTicker(1, function()
      if not ns.entryTimer or ns.entryTimer.generation ~= entryGeneration or not ns.entryTimer:IsRunning() then
        return
      end
      finishEntryCountdown()
    end)
  end
  refresh()
end

function Controller.NoteEntryChange()
  local timer = ensureEntryTimer()
  if not timer or not timer:IsRunning() then
    return
  end
  if timer:NoteEntrants(entrantCount()) == "stop" then
    Controller.StopEntryTimer()
  end
  refresh()
end

local function announcePhase()
  local engine = ns.engine
  if engine.state == Engine.STATE.TIEBREAKER then
    Announcer.Tiebreaker(engine)
  elseif engine.state == Engine.STATE.COMPLETE then
    if not ns.payoutApplied then
      Database.ApplyResult(engine.result)
      ns.payoutApplied = true
      Controller.CheckDebtDeadlines()
      local PlayerRecord = ns.PlayerRecord
      local me = Compat.PlayerFullName and Compat.PlayerFullName() or (UnitName and UnitName("player"))
      if PlayerRecord and PlayerRecord.DealerPlayed(engine.result, me) then
        Database.Get().dealerRollStats = PlayerRecord.ApplyDealerRoll(Database.Get().dealerRollStats, engine.result, me)
      end
    end
    Announcer.Result(engine)
    if ns.WinnerPopup and ns.WinnerPopup.MaybeShow then
      ns.WinnerPopup.MaybeShow(engine.result, ns.wagerPopupWasOpen)
    end
    ns.wagerPopupWasOpen = false
  end
  refresh()
end

function Controller.OpenEntries(wagerText, channel, forFun)
  if ns.SimulateUI and ns.SimulateUI.IsActive and ns.SimulateUI.IsActive() then
    Compat.Print("Stop the simulation before opening a real round.")
    return false
  end
  if not actionReady("open") then
    return false
  end

  local settings = Database.Settings()
  if forFun == nil then
    forFun = settings.forFun == true
  else
    forFun = forFun and true or false
  end
  local wager = wagerText
  if wager == nil or tostring(wager) == "" then
    if forFun then
      wager = settings.funRollRange or Engine.DEFAULT_FUN_RANGE
    else
      wager = settings.defaultWager
    end
  end
  channel = channel or settings.lastChannel or "RAID"

  local ok, err = ns.engine:OpenEntries(wager, channel, forFun, {
    mode = settings.gameMode,
    startRoll = settings.deathrollStart,
    firstMode = settings.deathrollFirst,
  })
  if not ok then
    Compat.Print(err)
    refresh()
    return false
  end

  settings.forFun = forFun
  if forFun then
    settings.funRollRange = ns.engine.wager
  else
    settings.defaultWager = ns.engine.wager
  end
  settings.lastChannel = ns.engine.channel
  ns.payoutApplied = false
  ns.kurtListAnnounced = {}
  if Announcer.NoteRoundOpened then
    Announcer.NoteRoundOpened(settings)
  end
  Announcer.Open(ns.engine)
  if GamblerUI and GamblerUI.AnnounceCasino then
    GamblerUI.AnnounceCasino()
  end
  Controller.StartEntryTimer()
  if ns.WagerPopup and ns.WagerPopup.RoundOpened then
    ns.WagerPopup.RoundOpened()
  end
  beginActionCooldown("open")
  return true
end

function Controller.StartRolls()
  if not actionReady("start") then
    return false
  end

  Controller.StopEntryTimer()
  local ok, err = ns.engine:StartRolls()
  if not ok then
    Compat.Print(err)
    refresh()
    return false
  end
  Announcer.StartRolls(ns.engine)
  beginActionCooldown("start")
  return true
end

function Controller.Remind()
  if not actionReady("remind") then
    return false
  end

  local state = ns.engine:GetState()
  if state ~= Engine.STATE.ROLLING and state ~= Engine.STATE.TIEBREAKER then
    Compat.Print("Remind is available while rolls are in progress.")
    return false
  end
  Announcer.Remind(ns.engine)
  beginActionCooldown("remind")
  return true
end

function Controller.Finish()
  if not actionReady("finish") then
    return false
  end

  local before = ns.engine:GetState()
  local ok, result = ns.engine:Finish()
  if not ok then
    Compat.Print(result)
    refresh()
    return false
  end
  if ns.engine:GetState() ~= before or ns.engine:GetState() == Engine.STATE.COMPLETE or ns.engine:GetState() == Engine.STATE.TIEBREAKER then
    announcePhase()
  else
    refresh()
  end
  beginActionCooldown("finish")
  return true
end

function Controller.Cancel()
  if not actionReady("cancel") then
    return false
  end

  Controller.StopEntryTimer()
  local channel = ns.engine.channel
  local forFun = ns.engine.forFun
  local ok, err = ns.engine:Cancel()
  if not ok then
    Compat.Print(err)
    return false
  end
  ns.payoutApplied = false
  Announcer.Cancel(channel, forFun)
  if ns.WagerPopup and ns.WagerPopup.Refresh then
    ns.WagerPopup.Refresh()
  end
  beginActionCooldown("cancel")
  return true
end

function Controller.Stats()
  if not actionReady("stats") then
    return false
  end

  local channel = ns.engine.channel or Database.Settings().lastChannel or "SAY"
  Announcer.Stats(channel)
  beginActionCooldown("stats")
  return true
end

function Controller.ResetStats()
  Database.ResetStats()
  Compat.Print("Session and all-time ledgers have been reset.")
end

local function kurtListStamp()
  local now = time and time() or (os and os.time and os.time())
  local dateText
  if date and now then
    dateText = date("%Y-%m-%d", now)
  elseif os and os.date and now then
    dateText = os.date("%Y-%m-%d", now)
  end
  return { time = now, date = dateText }
end

function Controller.BattleNetFriends()
  if Compat.GetBattleNetFriends then
    return Compat.GetBattleNetFriends()
  end
  return {}
end

function Controller.KurtListAdd(name, reason, banBnet)
  local KurtList = ns.KurtList
  local ok, entryOrErr = KurtList.Add(Database.KurtList(), name, reason, Controller.DealerRealm(), kurtListStamp())
  if not ok then
    Compat.Print(entryOrErr)
    return false
  end
  Compat.Print(entryOrErr.name .. " added to the " .. banListName() .. ".")
  if banBnet then
    Controller.KurtListBanFriendCharacter(name, reason)
  end
  if ns.engine and ns.engine.RemoveEntrant then
    ns.engine:RemoveEntrant(entryOrErr.name)
    ns.engine:RemoveEntrant(name)
  end
  refresh()
  if UI and UI.Refresh then
    UI.Refresh()
  end
  return true
end

function Controller.KurtListBanFriendCharacter(name, reason)
  local KurtList = ns.KurtList
  local friend = KurtList.FindFriendForCharacter(Controller.BattleNetFriends(), name, Controller.DealerRealm())
  if not friend then
    Compat.Print("Battle.net account bans only work for people on your Battle.net friends list.")
    return false
  end
  return Controller.KurtListAddBnet(friend, reason)
end

function Controller.KurtListAddBnet(friend, reason)
  local ok, entryOrErr = ns.KurtList.AddBnet(Database.KurtList(), friend, reason, kurtListStamp())
  if not ok then
    Compat.Print(entryOrErr)
    return false
  end
  Compat.Print((entryOrErr.name or "Battle.net friend") .. " account added to the " .. banListName() .. ".")
  refresh()
  if UI and UI.Refresh then
    UI.Refresh()
  end
  return true
end

function Controller.KurtListSetReason(name, reason)
  local ok, entryOrErr = ns.KurtList.SetReason(Database.KurtList(), name, reason, Controller.DealerRealm(), banListName())
  if not ok then
    Compat.Print(entryOrErr)
    return false
  end
  Compat.Print(entryOrErr.name .. " reason set to: " .. entryOrErr.reason)
  refresh()
  if UI and UI.Refresh then
    UI.Refresh()
  end
  return true
end

function Controller.KurtListRemove(name)
  local ok, entryOrErr = ns.KurtList.Remove(Database.KurtList(), name, Controller.DealerRealm(), banListName())
  if not ok then
    Compat.Print(entryOrErr)
    return false
  end
  if Debts then
    Debts.RecordDealerUnban(Database.Debts(), entryOrErr.name or name, Controller.DealerRealm())
  end
  if ns.pendingKurtListRemoval and Debts and Debts.NamesMatch(ns.pendingKurtListRemoval, entryOrErr.name or name, Controller.DealerRealm()) then
    ns.pendingKurtListRemoval = nil
  end
  Compat.Print(entryOrErr.name .. " removed from the " .. banListName() .. ".")
  refresh()
  return true
end

function Controller.SetNeverAutoBan(name, enabled)
  if not Debts then
    return false
  end
  local ok, err = Debts.SetNeverAutoBan(Database.NeverAutoBan(), name, enabled, Controller.DealerRealm())
  if not ok then
    Compat.Print(err)
    return false
  end
  if enabled then
    Compat.Print((name or "That player") .. " will not be auto-added to the " .. banListName() .. ".")
  else
    Compat.Print((name or "That player") .. " can be auto-added to the " .. banListName() .. " again.")
  end
  refresh()
  return true
end

local function debtStampNow()
  if time then
    return time()
  end
  if os and os.time then
    return os.time()
  end
  return 0
end

local function dealerName()
  return Compat.PlayerFullName and Compat.PlayerFullName() or nil
end

function Controller.PaymentOpts()
  local settings = Database.Settings()
  return {
    dealerName = dealerName(),
    dealerRealm = Controller.DealerRealm(),
    dealerCollects = settings.dealerCollects and true or false,
  }
end

function Controller.NotePayment(payer, gold)
  gold = tonumber(gold) or 0
  if gold <= 0 then
    return
  end
  local dealerName = "Kurt"
  if Announcer and Announcer.DealerName then
    dealerName = Announcer.DealerName()
  end
  Compat.Print(string.format("%s: %s paid up %sg. Miracles happen.", dealerName, payer or "Someone", Engine.FormatGold(gold)))
  local settings = Database.Settings()
  if settings.announcePayments and settings.flavor ~= false and ns.engine and ns.engine.channel then
    Announcer.Send(ns.engine.channel, string.format("[KSOM] %s paid %sg.", payer or "Someone", Engine.FormatGold(gold)))
  end
end

function Controller.ApplyDebtPayment(payer, gold, sourceKey)
  local db = Database.Get()
  if sourceKey then
    db.paymentKeys = db.paymentKeys or {}
    if db.paymentKeys[sourceKey] then
      return 0
    end
  end
  local applied = Debts.ApplyPayment(Database.Debts(), payer, gold, Controller.PaymentOpts())
  if sourceKey and applied > 0 then
    db.paymentKeys[sourceKey] = true
  end
  if applied > 0 then
    Controller.NotePayment(payer, applied)
    Controller.OfferKurtListRemoval(payer)
    Controller.CheckDebtDeadlines()
    refresh()
  end
  return applied
end

function Controller.OfferKurtListRemoval(payer)
  local list = Database.KurtList()
  local banned = ns.KurtList and ns.KurtList.IsBanned(list, payer, Controller.DealerRealm())
  if not banned then
    return
  end
  local stillOwes = false
  local debts = Database.Debts()
  for i = 1, #debts do
    if Debts.NamesMatch(debts[i].loser, payer, Controller.DealerRealm()) and Debts.Remaining(debts[i]) > 0 then
      stillOwes = true
    end
  end
  if not stillOwes then
    ns.pendingKurtListRemoval = payer
    Compat.Print(payer .. " has paid. Remove them from the " .. banListName() .. " only if you choose to.")
  end
end

function Controller.CheckDebtDeadlines()
  if not Debts then
    return
  end
  local settings = Database.Settings()
  local days = Debts.ClampDeadlineDays(settings.debtOverdueDays)
  local now = debtStampNow()
  local debts = Database.Debts()
  local opts = {
    neverAutoBan = Database.NeverAutoBan(),
    dealerRealm = Controller.DealerRealm(),
  }
  if settings.autoAddNonPayers ~= false then
    local pending = Debts.PendingAutoAdds(debts, now, days, true, opts)
    ns.pendingKurtListAdds = {}
    for i = 1, #pending do
      local debt = pending[i]
      local reason = Debts.AutoAddReason(debt)
      Controller.KurtListAdd(debt.loser, reason)
      debt.autoListed = true
      Compat.Print(debt.loser .. " was added to the " .. banListName() .. ": " .. reason)
    end
  else
    ns.pendingKurtListAdds = Debts.PendingSuggestions(debts, now, days, false, opts)
    local suggestionKey = ""
    for i = 1, #ns.pendingKurtListAdds do
      suggestionKey = suggestionKey .. tostring(ns.pendingKurtListAdds[i].id) .. ","
    end
    if suggestionKey ~= "" and ns.suggestedOverdueKey ~= suggestionKey then
      ns.suggestedOverdueKey = suggestionKey
      Compat.Print("Overdue debts can be added to the " .. banListName() .. " from the Stats tab.")
    elseif suggestionKey == "" then
      ns.suggestedOverdueKey = nil
    end
  end
  refresh()
end

function Controller.AcceptKurtListSuggestion(name, reason)
  if not name then
    return false
  end
  local ok = Controller.KurtListAdd(name, reason or "Didn't pay")
  if not ok then
    return false
  end
  local debts = Database.Debts()
  for i = 1, #debts do
    if Debts.NamesMatch(debts[i].loser, name, Controller.DealerRealm()) and Debts.Remaining(debts[i]) > 0 then
      debts[i].autoListed = true
    end
  end
  Controller.CheckDebtDeadlines()
  return true
end

function Controller.SetDebtStatus(id, status, paid)
  local ok, debtOrErr = Debts.SetStatus(Database.Debts(), id, status, paid)
  if not ok then
    Compat.Print(debtOrErr)
    return false
  end
  Compat.Print(debtOrErr.loser .. " debt " .. debtOrErr.id .. " is now " .. debtOrErr.status .. ".")
  if debtOrErr.status == Debts.STATUS.PAID then
    Controller.OfferKurtListRemoval(debtOrErr.loser)
  end
  Controller.CheckDebtDeadlines()
  refresh()
  return true
end

function Controller.HandleTradeEvent(event, ...)
  ns.trade = ns.trade or Debts.NewTrade()
  if event == "TRADE_SHOW" then
    local partner = UnitName and UnitName("NPC") or nil
    local money = GetMoney and GetMoney() or 0
    Debts.TradeShow(ns.trade, partner, money)
    return
  end
  if event == "TRADE_MONEY_CHANGED" then
    local copper = GetTargetTradeMoney and GetTargetTradeMoney() or 0
    Debts.TradeMoney(ns.trade, math.floor((tonumber(copper) or 0) / 10000))
    return
  end
  if event == "TRADE_ACCEPT_UPDATE" then
    local playerAccept, targetAccept = ...
    Debts.TradeAccept(ns.trade, playerAccept == 1, targetAccept == 1)
    return
  end
  if event == "UI_INFO_MESSAGE" then
    local _, message = ...
    Debts.TradeInfoMessage(ns.trade, message)
    return
  end
  if event == "PLAYER_MONEY" then
    ns.lastMoney = GetMoney and GetMoney() or ns.lastMoney
    return
  end
  if event == "TRADE_CLOSED" then
    local moneyNow = GetMoney and GetMoney() or nil
    local _, received = Debts.TradeClosed(ns.trade, moneyNow)
    if received > 0 and ns.trade.partner then
      Controller.ApplyDebtPayment(ns.trade.partner, received, "trade:" .. tostring(ns.trade.partner) .. ":" .. tostring(received) .. ":" .. tostring(debtStampNow()))
    end
  end
end

function Controller.ScanMailbox()
  if not GetInboxNumItems or not GetInboxHeaderInfo then
    return
  end
  local db = Database.Get()
  db.mailTaken = db.mailTaken or {}
  local count = GetInboxNumItems() or 0
  local headers = {}
  for index = 1, count do
    local _, _, sender, _, money = GetInboxHeaderInfo(index)
    headers[#headers + 1] = { index = index, sender = sender, money = money }
  end
  local pending = Debts.ScanMail(headers, db.mailTaken)
  for i = 1, #pending do
    local mail = pending[i]
    if mail.taken then
      -- Already counted when the gold was taken.
    elseif mail.money > 0 then
      local debts = Database.Debts()
      for d = 1, #debts do
        if Debts.NamesMatch(debts[d].loser, mail.sender, Controller.DealerRealm()) and Debts.Remaining(debts[d]) > 0 then
          debts[d].pendingMail = true
        end
      end
    end
  end
  -- If a previously seen mail key is gone and money rose, the gold was taken.
  ns.mailSeen = ns.mailSeen or {}
  local current = {}
  for i = 1, #pending do
    current[pending[i].key] = pending[i]
    ns.mailSeen[pending[i].key] = pending[i]
  end
  for key, mail in pairs(ns.mailSeen) do
    if not current[key] and not db.mailTaken[key] then
      db.mailTaken[key] = true
      Controller.ApplyDebtPayment(mail.sender, math.floor((tonumber(mail.money) or 0) / 10000), "mail:" .. key)
    end
  end
  refresh()
end

function Controller.DisplayPlayerName(name)
  local CharStore = ns.CharStore
  local db = Database.Get()
  local nickname = db.nicknames and db.nicknames[string.lower((tostring(name or ""):match("^([^%-]+)") or ""))]
  if CharStore and CharStore.DisplayName then
    return CharStore.DisplayName(name, nickname)
  end
  return name
end

function Controller.BroadcastNickname()
  local CharStore = ns.CharStore
  if not CharStore or not C_ChatInfo or not C_ChatInfo.SendAddonMessage then
    return
  end
  local nickname = CharStore.SanitizeNickname(Database.Settings().gamblerNickname)
  if nickname == "" then
    return
  end
  local now = time and time() or 0
  if ns.lastNickBroadcast and now - ns.lastNickBroadcast < 30 then
    return
  end
  ns.lastNickBroadcast = now
  local channel = (ns.engine and ns.engine.channel) or Database.Settings().lastChannel or "RAID"
  if channel == "SAY" then
    channel = "PARTY"
  end
  C_ChatInfo.SendAddonMessage(CharStore.ADDON_PREFIX, CharStore.EncodeNick(nickname), channel)
end

function Controller.HandleNickname(prefix, message, sender)
  local CharStore = ns.CharStore
  if not CharStore or prefix ~= CharStore.ADDON_PREFIX then
    return false
  end
  local nickname = CharStore.DecodeNick(message)
  if not nickname or nickname == "" or not sender then
    return true
  end
  local key = string.lower((tostring(sender):match("^([^%-]+)") or sender))
  Database.Get().nicknames[key] = nickname
  refresh()
  return true
end

function Controller.PutDebtOnTab(debtId)
  local TabLedger = ns.TabLedger
  local settings = Database.Settings()
  if not TabLedger then
    return false
  end
  local debt = Debts and Debts.FindById and Debts.FindById(Database.Debts(), debtId)
  if not debt then
    Compat.Print("That debt is gone.")
    return false
  end
  local amount = Debts.Remaining(debt)
  local stamp = { time = time and time() or nil, date = debt.date }
  local entry, err = TabLedger.Add(
    Database.Get().tabLedger,
    debt.loser,
    amount,
    stamp,
    "Debt " .. tostring(debt.id),
    settings.maxTabPerPlayer,
    settings.allowTabs == true,
    Controller.DealerRealm()
  )
  if not entry then
    Compat.Print(err or "Could not put that on tab.")
    return false
  end
  debt.onTab = true
  Compat.Print((debt.loser or "That player") .. " now has " .. tostring(amount) .. "g on tab.")
  refresh()
  return true
end

function Controller.TabWarning(name)
  local TabLedger = ns.TabLedger
  local settings = Database.Settings()
  if not TabLedger or settings.allowTabs ~= true then
    return false
  end
  if not TabLedger.OverLimit(Database.Get().tabLedger, name, settings.maxTabPerPlayer, Controller.DealerRealm()) then
    return false
  end
  local dealer = "Kurt"
  if ns.Settings and ns.Settings.DealerName then
    dealer = ns.Settings.DealerName(settings.dealerName)
  end
  Announcer.Send(ns.engine and ns.engine.channel or "SAY", "[KSOM] " .. dealer .. " says " .. tostring(name) .. " is over the tab limit.")
  return settings.blockOverTabLimit == true
end

function Controller.HandleAddonMessage(prefix, message, _, sender)
  if ns.WinnerPopup and ns.WinnerPopup.HandleAddon and ns.WinnerPopup.HandleAddon(prefix, message, sender) then
    return
  end
  if Controller.HandleNickname(prefix, message, sender) then
    return
  end
  if not Debts or prefix ~= Debts.ADDON_PREFIX then
    return
  end
  -- Remote addon messages can mark a debt paid. They cannot add or remove Kurt List entries.
  local result = Debts.ApplyRemoteMessage(Database.Debts(), message, sender, Controller.DealerRealm())
  if not result.ok then
    return
  end
  Compat.Print((sender or "The winner") .. " confirmed payment for " .. result.debt.loser .. ".")
  Controller.OfferKurtListRemoval(result.debt.loser)
  Controller.CheckDebtDeadlines()
  refresh()
end

function Controller.ConfirmPaid(id)
  local debt = Debts.FindById(Database.Debts(), id)
  if not debt then
    Compat.Print("No debt with that id.")
    return
  end
  local me = dealerName()
  if Debts.NamesMatch(debt.winner, me, Controller.DealerRealm()) then
    Controller.HandleAddonMessage(Debts.ADDON_PREFIX, Debts.WinnerMessage(id), "WHISPER", me)
    return
  end
  if C_ChatInfo and C_ChatInfo.SendAddonMessage then
    local channel = (ns.engine and ns.engine.channel) or Database.Settings().lastChannel or "RAID"
    if channel == "SAY" then
      channel = "PARTY"
    end
    C_ChatInfo.SendAddonMessage(Debts.ADDON_PREFIX, Debts.WinnerMessage(id), channel)
  end
end

function Controller.KurtListShow()
  local rows = ns.KurtList.Rows(Database.KurtList())
  if #rows == 0 then
    Compat.Print("The " .. banListName() .. " is empty.")
    return
  end
  Compat.Print(banListName() .. ":")
  for i = 1, #rows do
    local entry = rows[i]
    Compat.Print(string.format("  %s — %s (%s)", entry.name, entry.reason or "Didn't pay", entry.date or "unknown date"))
  end
end

function Controller.HandleChatEvent(event, message, sender)
  if not Compat.CanUse(message) or not Compat.CanUse(sender) then
    return
  end
  local channel = CHAT_EVENTS[event]
  if not channel or ns.engine.channel ~= channel then
    return
  end
  local state = ns.engine:GetState()
  local deathrollLeave = ns.engine.mode == Engine.MODE.DEATHROLL and state == Engine.STATE.ROLLING
  if state ~= Engine.STATE.ACCEPTING_ENTRIES and not deathrollLeave then
    return
  end

  local ChatJoin = ns.ChatJoin
  local name = ChatJoin and ChatJoin.SenderName and ChatJoin.SenderName(sender) or Compat.NormalizePlayerName(sender)
  if not name then
    return
  end
  -- Ambiguate can shorten a name, but the raw sender keeps Name and Name-Realm joins working.
  if type(sender) == "string" and sender ~= "" then
    name = sender
  end
  if state == Engine.STATE.ACCEPTING_ENTRIES and Controller.BlockKurtListEntry(name, message) then
    refresh()
    return
  end
  if state == Engine.STATE.ACCEPTING_ENTRIES and Controller.TabWarning(name) then
    refresh()
    return
  end
  local status = ns.engine:HandleChat(name, message)
  if status == "entered" or status == "left" then
    Controller.NoteEntryChange()
  end
  if status == "full" then
    Compat.Print((name or "Someone") .. " tried to sit. The deathroll table is full.")
    Announcer.DeathrollCallout(ns.engine, "full", name)
  elseif status == "forfeit" then
    announcePhase()
    return
  end
  refresh()
end

function Controller.DealerRealm()
  return Compat.PlayerRealm and Compat.PlayerRealm() or nil
end

function Controller.BlockKurtListEntry(name, message)
  local KurtList = ns.KurtList
  if not KurtList then
    return false
  end
  local list = Database.KurtList()
  local realm = Controller.DealerRealm()
  local friends = Controller.BattleNetFriends()
  if not KurtList.ShouldBlockEntry(list, name, message, realm, friends) then
    return false
  end
  local _, entry = KurtList.IsBanned(list, name, realm, friends)
  local shown = entry and entry.name or name
  local reason = entry and entry.reason or KurtList.DEFAULT_REASON
  Compat.Print(shown .. " is on the " .. banListName() .. " (" .. reason .. ") and was not entered.")
  local key = KurtList.AnnounceKey(name, realm) or shown
  ns.kurtListAnnounced = ns.kurtListAnnounced or {}
  local settings = Database.Settings()
  if settings.kurtListAnnounce ~= false and not ns.kurtListAnnounced[key] then
    ns.kurtListAnnounced[key] = true
    if Announcer.KurtList then
      Announcer.KurtList(ns.engine.channel)
    end
  end
  return true
end

function Controller.HandleSystemMessage(message)
  if ns.SimulateUI and ns.SimulateUI.IsActive and ns.SimulateUI.IsActive() then
    return
  end
  if not Compat.CanUse(message) then
    return
  end
  local state = ns.engine:GetState()
  if state ~= Engine.STATE.ROLLING and state ~= Engine.STATE.TIEBREAKER then
    return
  end

  local KurtList = ns.KurtList
  if KurtList then
    local rollName = Engine.ParseRollMessage(message, ns.engine.rollFormat)
    if rollName and KurtList.ShouldIgnoreRoll(Database.KurtList(), rollName, Controller.DealerRealm(), Controller.BattleNetFriends()) then
      return
    end
  end

  local before = state
  local rollName, roll = Engine.ParseRollMessage(message, ns.engine.rollFormat)
  local status = ns.engine:HandleRollMessage(message)
  if ns.engine.mode == Engine.MODE.DEATHROLL and (status == "wrong_turn" or status == "wrong_range") then
    Announcer.DeathrollCallout(ns.engine, status, rollName)
    refresh()
    return
  end
  if status == "recorded" then
    if ns.engine:GetState() ~= before then
      announcePhase()
    else
      if ns.engine.mode == Engine.MODE.DEATHROLL then
        Announcer.Send(ns.engine.channel, Announcer.BuildDeathrollStepMessage(ns.engine, rollName, roll, Database.Settings().flavor ~= false))
      end
      refresh()
    end
  end
  if ns.WagerPopup and ns.WagerPopup.Refresh then
    ns.WagerPopup.Refresh()
  end
end

local function handleSlash(msg)
  msg = tostring(msg or "")
  local command, rest = msg:match("^(%S+)%s*(.-)$")
  command = command and string.lower(command) or ""
  rest = rest or ""

  if command == "" then
    UI.Toggle()
    return
  end
  if command == "help" then
    Announcer.Help()
    return
  end
  if command == "start" then
    UI.Show()
    local forFun = nil
    local amount = rest
    if rest == "fun" or rest:match("^fun%s") then
      forFun = true
      amount = rest:match("^fun%s*(.-)$") or ""
    elseif rest ~= "" then
      forFun = false
    end
    Controller.OpenEntries(amount, Database.Settings().lastChannel, forFun)
    return
  end
  if command == "roll" or command == "rolls" then
    Controller.StartRolls()
    return
  end
  if command == "remind" then
    Controller.Remind()
    return
  end
  if command == "finish" then
    Controller.Finish()
    return
  end
  if command == "cancel" then
    Controller.Cancel()
    return
  end
  if command == "stats" then
    Controller.Stats()
    return
  end
  if command == "export" then
    local gamblerOpen = GamblerUI and GamblerUI.IsShown and GamblerUI.IsShown()
    local dealing = Gambler and Gambler.IsDealing and Gambler.IsDealing(ns.engine)
    if ExportFrame and ExportFrame.Open then
      if gamblerOpen and not dealing then
        ExportFrame.Open("gambler")
      else
        ExportFrame.Open("dealer")
      end
    end
    return
  end
  if command == "resetstats" then
    Controller.ResetStats()
    return
  end
  if command == "debt" or command == "debts" then
    local action, restDebt = rest:match("^(%S+)%s*(.-)$")
    action = action and string.lower(action) or "list"
    if command == "debts" or action == "list" or action == "" then
      local debts = Database.Debts()
      if #debts == 0 then
        Compat.Print("No debts recorded.")
        return
      end
      for i = 1, #debts do
        local debt = debts[i]
        Compat.Print(string.format("%s: %s owes %s %sg (%s)", debt.id, debt.loser, debt.winner, Engine.FormatGold(Debts.Remaining(debt)), debt.status))
      end
      return
    end
    local id, amount = (restDebt or ""):match("^(%S+)%s*(.-)$")
    if action == "paid" or action == "unpaid" or action == "forgiven" then
      Controller.SetDebtStatus(id, action == "paid" and Debts.STATUS.PAID or action == "unpaid" and Debts.STATUS.UNPAID or Debts.STATUS.FORGIVEN)
      return
    end
    if action == "partial" then
      Controller.SetDebtStatus(id, Debts.STATUS.PARTIAL, tonumber(amount))
      return
    end
    Compat.Print("Use /ksom debt paid, partial, unpaid, or forgiven.")
    return
  end
  if command == "kurtlist" or command == "banlist" then
    local action, remainder = rest:match("^(%S+)%s*(.-)$")
    action = action and string.lower(action) or ""
    remainder = remainder or ""
    if action == "add" then
      local name, reason = remainder:match("^(%S+)%s*(.-)$")
      Controller.KurtListAdd(name, reason)
      return
    end
    if action == "remove" then
      Controller.KurtListRemove(remainder)
      return
    end
    if action == "reason" then
      local name, reason = remainder:match("^(%S+)%s*(.-)$")
      Controller.KurtListSetReason(name, reason)
      return
    end
    if action == "never" then
      Controller.SetNeverAutoBan(remainder, true)
      return
    end
    if action == "autoban" then
      Controller.SetNeverAutoBan(remainder, false)
      return
    end
    if action == "" or action == "list" then
      Controller.KurtListShow()
      return
    end
    Compat.Print("Use /ksom kurtlist add, remove, reason, never, autoban, or list. /ksom banlist does the same.")
    return
  end
  if command == "gambler" then
    if Database.Settings().gamblerMode == false then
      Database.Settings().gamblerMode = true
      if SettingsPanel and SettingsPanel.SyncSetting then
        SettingsPanel.SyncSetting("gamblerMode")
      end
    end
    if GamblerUI and GamblerUI.Show then
      GamblerUI.Show()
    end
    return
  end
  if command == "minimap" or command == "minimapdebug" then
    local action = command == "minimapdebug" and "debug" or string.lower(rest or "")
    if action == "debug" then
      if MinimapButton and MinimapButton.PrintDebug then
        MinimapButton.PrintDebug()
      end
      return
    end
    if action == "reset" then
      if MinimapButton and MinimapButton.Reset then
        MinimapButton.Reset()
        Compat.Print("Minimap button shown and moved back to the default position.")
      end
      return
    end
    if MinimapButton and MinimapButton.Toggle then
      local shown = MinimapButton.Toggle()
      Compat.Print(shown and "Minimap button shown." or "Minimap button hidden.")
    end
    return
  end
  if command == "setup" then
    if ns.SetupWizard and ns.SetupWizard.Show then
      ns.SetupWizard.Show()
    end
    return
  end
  if command == "simdebug" then
    local status = ns.SimulateUI and ns.SimulateUI.DebugStatus and ns.SimulateUI.DebugStatus() or {}
    local entrants = status.entrants or {}
    Compat.Print("Sim debug: active=" .. tostring(status.active)
      .. " view=" .. tostring(status.view)
      .. " phase=" .. tostring(status.phase)
      .. " bots=" .. tostring(status.bots)
      .. " entryLeft=" .. tostring(status.entryLeft)
      .. " timers=" .. tostring(status.timers)
      .. " entrants=" .. (#entrants > 0 and table.concat(entrants, ", ") or "none")
      .. " error=" .. tostring(status.lastError or "none"))
    return
  end
  if command == "stopsim" then
    if ns.SimulateUI and ns.SimulateUI.Stop then
      ns.SimulateUI.Stop()
    end
    return
  end
  if command == "testroll" then
    if ns.LootRollPopup and ns.LootRollPopup.Preview then
      ns.LootRollPopup.Preview()
      Compat.Print("Playing the loot-style roll preview. Nothing was sent to chat.")
    end
    return
  end
  if command == "config" or command == "settings" or command == "options" then
    if SettingsPanel and SettingsPanel.Open then
      SettingsPanel.Open()
    end
    return
  end

  Compat.Print("Unknown command. Try /ksom help.")
end

local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("ADDON_LOADED")
eventFrame:RegisterEvent("PLAYER_LOGIN")
eventFrame:SetScript("OnEvent", function(_, event, ...)
  if event == "ADDON_LOADED" then
    local loaded = ...
    if loaded ~= addonName then
      return
    end
    Database.Init()
    ns.engine = Engine.new({ rollFormat = Compat.GetRollFormat() })
    ensureThrottle()
    Controller.StopEntryTimer()
    if ns.SimulateUI and ns.SimulateUI.EndSimulation then
      ns.SimulateUI.EndSimulation("quiet")
    end
    SLASH_KURTSTILLOWESME1 = "/ksom"
    SLASH_KURTSTILLOWESME2 = "/kurt"
    SlashCmdList.KURTSTILLOWESME = handleSlash
    eventFrame:UnregisterEvent("ADDON_LOADED")
    return
  end

  if event == "PLAYER_LOGIN" then
    if not ns.engine then
      Database.Init()
      ns.engine = Engine.new({ rollFormat = Compat.GetRollFormat() })
    else
      ns.engine:SetRollFormat(Compat.GetRollFormat())
    end
    ensureThrottle()
    Controller.StopEntryTimer()
    if ns.SimulateUI and ns.SimulateUI.EndSimulation then
      ns.SimulateUI.EndSimulation("quiet")
    end
    if SettingsPanel and SettingsPanel.Register then
      SettingsPanel.Register()
    end
    UI.Create()
    if ns.Sizing and ns.Sizing.Apply then
      ns.Sizing.Apply()
    end
    if ns.RolePrompt and ns.RolePrompt.ShowIfNeeded then
      ns.RolePrompt.ShowIfNeeded()
    end
    if MinimapButton and MinimapButton.Create then
      MinimapButton.Create()
    end
    if SettingsPanel and SettingsPanel.FinishLogin then
      SettingsPanel.FinishLogin()
    end
    if MinimapButton and MinimapButton.LoginHint then
      MinimapButton.LoginHint()
    end
    for chatEvent in pairs(CHAT_EVENTS) do
      eventFrame:RegisterEvent(chatEvent)
    end
    eventFrame:RegisterEvent("CHAT_MSG_SYSTEM")
    eventFrame:RegisterEvent("UNIT_PORTRAIT_UPDATE")
    eventFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
    eventFrame:RegisterEvent("DISPLAY_SIZE_CHANGED")
    eventFrame:RegisterEvent("UI_SCALE_CHANGED")
    eventFrame:RegisterEvent("TRADE_SHOW")
    eventFrame:RegisterEvent("TRADE_MONEY_CHANGED")
    eventFrame:RegisterEvent("TRADE_ACCEPT_UPDATE")
    eventFrame:RegisterEvent("TRADE_CLOSED")
    eventFrame:RegisterEvent("UI_INFO_MESSAGE")
    eventFrame:RegisterEvent("PLAYER_MONEY")
    eventFrame:RegisterEvent("MAIL_SHOW")
    eventFrame:RegisterEvent("MAIL_INBOX_UPDATE")
    eventFrame:RegisterEvent("CHAT_MSG_ADDON")
    if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix and Debts then
      C_ChatInfo.RegisterAddonMessagePrefix(Debts.ADDON_PREFIX)
    end
    if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix and Gambler then
      C_ChatInfo.RegisterAddonMessagePrefix(Gambler.ADDON_PREFIX)
    end
    if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix and ns.CharStore then
      C_ChatInfo.RegisterAddonMessagePrefix(ns.CharStore.ADDON_PREFIX)
    end
    if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix and ns.PlayerRecord then
      C_ChatInfo.RegisterAddonMessagePrefix(ns.PlayerRecord.ADDON_PREFIX)
    end
    Controller.BroadcastNickname()
    Controller.CheckDebtDeadlines()
    if C_Timer and C_Timer.NewTicker then
      C_Timer.NewTicker(60, function()
        Controller.CheckDebtDeadlines()
      end)
    end
    local dealerName = "Kurt"
    if ns.Settings and ns.Settings.DealerName then
      dealerName = ns.Settings.DealerName(Database.Settings().dealerName)
    end
    Compat.Print("Loaded. Type /ksom to open " .. dealerName .. "'s table.")
    return
  end

  if event == "DISPLAY_SIZE_CHANGED" or event == "UI_SCALE_CHANGED" then
    if UI and UI.ApplyScreenBounds then
      UI.ApplyScreenBounds()
    end
    if GamblerUI and GamblerUI.ApplyScreenBounds then
      GamblerUI.ApplyScreenBounds()
    end
    return
  end

  if event == "UNIT_PORTRAIT_UPDATE" or event == "PLAYER_ENTERING_WORLD" then
    local unit = ...
    if event == "UNIT_PORTRAIT_UPDATE" and unit and unit ~= "player" then
      return
    end
    if UI and UI.RefreshPortrait then
      UI.RefreshPortrait()
    end
    return
  end

  if event == "CHAT_MSG_SYSTEM" then
    if ns.LootRollPopup and ns.LootRollPopup.HandleSystem then
      ns.LootRollPopup.HandleSystem(...)
    end
    if GamblerUI and GamblerUI.HandleSystem then
      GamblerUI.HandleSystem(...)
    end
    Controller.HandleSystemMessage(...)
    return
  end

  if event == "TRADE_SHOW" or event == "TRADE_MONEY_CHANGED" or event == "TRADE_ACCEPT_UPDATE" or event == "TRADE_CLOSED" or event == "UI_INFO_MESSAGE" or event == "PLAYER_MONEY" then
    Controller.HandleTradeEvent(event, ...)
    return
  end
  if event == "MAIL_SHOW" or event == "MAIL_INBOX_UPDATE" then
    Controller.ScanMailbox()
    return
  end
  if event == "CHAT_MSG_ADDON" then
    if GamblerUI and GamblerUI.HandleAddon then
      GamblerUI.HandleAddon(...)
    end
    Controller.HandleAddonMessage(...)
    return
  end

  if CHAT_EVENTS[event] then
    local simActive = ns.SimulateUI and ns.SimulateUI.IsActive and ns.SimulateUI.IsActive()
    local realState = ns.engine and ns.engine.GetState and ns.engine:GetState()
    local ChatJoin = ns.ChatJoin
    local useSim = ChatJoin and ChatJoin.ShouldUseSim and ChatJoin.ShouldUseSim(simActive, realState)
    if simActive and not useSim and ns.SimulateUI.EndSimulation then
      -- A real round is open. A leftover sim flag must not swallow the dealer's "1".
      ns.SimulateUI.EndSimulation("quiet")
    end
    if useSim and ns.SimulateUI.HandlePlayerChat then
      ns.SimulateUI.HandlePlayerChat(event, ...)
      return
    end
    if GamblerUI and GamblerUI.HandleChat then
      local ok, err = pcall(GamblerUI.HandleChat, event, ...)
      if not ok and Compat.Print then
        Compat.Print("Gambler chat handler failed: " .. tostring(err))
      end
    end
    Controller.HandleChatEvent(event, ...)
  end
end)
