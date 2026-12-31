local addonName, ns = ...
ns = ns or {}

local Compat = ns.Compat
local Database = ns.Database
local Engine = ns.Engine
local Announcer = ns.Announcer
local Throttle = ns.Throttle
local UI = ns.UI
local SettingsPanel = ns.SettingsPanel

local Controller = {}
ns.Controller = Controller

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

local function announcePhase()
  local engine = ns.engine
  if engine.state == Engine.STATE.TIEBREAKER then
    Announcer.Tiebreaker(engine)
  elseif engine.state == Engine.STATE.COMPLETE then
    if not ns.payoutApplied then
      Database.ApplyResult(engine.result)
      ns.payoutApplied = true
    end
    Announcer.Result(engine)
  end
  refresh()
end

function Controller.OpenEntries(wagerText, channel, forFun)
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

  local ok, err = ns.engine:OpenEntries(wager, channel, forFun)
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
  Announcer.Open(ns.engine)
  beginActionCooldown("open")
  return true
end

function Controller.StartRolls()
  if not actionReady("start") then
    return false
  end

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

  local channel = ns.engine.channel
  local forFun = ns.engine.forFun
  local ok, err = ns.engine:Cancel()
  if not ok then
    Compat.Print(err)
    return false
  end
  ns.payoutApplied = false
  Announcer.Cancel(channel, forFun)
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
  Compat.Print(entryOrErr.name .. " added to the Kurt List.")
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
  Compat.Print((entryOrErr.name or "Battle.net friend") .. " account added to the Kurt List.")
  refresh()
  if UI and UI.Refresh then
    UI.Refresh()
  end
  return true
end

function Controller.KurtListSetReason(name, reason)
  local ok, entryOrErr = ns.KurtList.SetReason(Database.KurtList(), name, reason, Controller.DealerRealm())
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
  local ok, entryOrErr = ns.KurtList.Remove(Database.KurtList(), name, Controller.DealerRealm())
  if not ok then
    Compat.Print(entryOrErr)
    return false
  end
  Compat.Print(entryOrErr.name .. " removed from the Kurt List.")
  refresh()
  return true
end

function Controller.KurtListShow()
  local rows = ns.KurtList.Rows(Database.KurtList())
  if #rows == 0 then
    Compat.Print("The Kurt List is empty.")
    return
  end
  Compat.Print("Kurt List:")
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
  if ns.engine:GetState() ~= Engine.STATE.ACCEPTING_ENTRIES then
    return
  end

  local name = Compat.NormalizePlayerName(sender)
  if not name then
    return
  end
  if Controller.BlockKurtListEntry(name, message) then
    refresh()
    return
  end
  ns.engine:HandleChat(name, message)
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
  Compat.Print(shown .. " is on the Kurt List (" .. reason .. ") and was not entered.")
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
  local status = ns.engine:HandleRollMessage(message)
  if status == "recorded" then
    if ns.engine:GetState() ~= before then
      announcePhase()
    else
      refresh()
    end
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
  if command == "resetstats" then
    Controller.ResetStats()
    return
  end
  if command == "kurtlist" then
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
    if action == "" or action == "list" then
      Controller.KurtListShow()
      return
    end
    Compat.Print("Use /ksom kurtlist add, remove, reason, or list.")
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
    if SettingsPanel and SettingsPanel.Register then
      SettingsPanel.Register()
    end
    UI.Create()
    for chatEvent in pairs(CHAT_EVENTS) do
      eventFrame:RegisterEvent(chatEvent)
    end
    eventFrame:RegisterEvent("CHAT_MSG_SYSTEM")
    eventFrame:RegisterEvent("UNIT_PORTRAIT_UPDATE")
    eventFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
    Compat.Print("Loaded. Type /ksom to open Kurt's table.")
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
    Controller.HandleSystemMessage(...)
    return
  end

  if CHAT_EVENTS[event] then
    Controller.HandleChatEvent(event, ...)
  end
end)
