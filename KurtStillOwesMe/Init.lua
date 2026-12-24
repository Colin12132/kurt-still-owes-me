local addonName, ns = ...
ns = ns or {}

local Compat = ns.Compat
local Database = ns.Database
local Engine = ns.Engine
local Announcer = ns.Announcer
local UI = ns.UI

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

function Controller.OpenEntries(wagerText, channel)
  local settings = Database.Settings()
  local wager = wagerText
  if wager == nil or tostring(wager) == "" then
    wager = settings.defaultWager
  end
  channel = channel or settings.lastChannel or "RAID"

  local ok, err = ns.engine:OpenEntries(wager, channel)
  if not ok then
    Compat.Print(err)
    refresh()
    return false
  end

  settings.defaultWager = ns.engine.wager
  settings.lastChannel = ns.engine.channel
  ns.payoutApplied = false
  Announcer.Open(ns.engine)
  refresh()
  return true
end

function Controller.StartRolls()
  local ok, err = ns.engine:StartRolls()
  if not ok then
    Compat.Print(err)
    refresh()
    return false
  end
  Announcer.StartRolls(ns.engine)
  refresh()
  return true
end

function Controller.Remind()
  local state = ns.engine:GetState()
  if state ~= Engine.STATE.ROLLING and state ~= Engine.STATE.TIEBREAKER then
    Compat.Print("Remind is available while rolls are in progress.")
    return false
  end
  Announcer.Remind(ns.engine)
  return true
end

function Controller.Finish()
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
  return true
end

function Controller.Cancel()
  local channel = ns.engine.channel
  local ok, err = ns.engine:Cancel()
  if not ok then
    Compat.Print(err)
    return false
  end
  ns.payoutApplied = false
  Announcer.Cancel(channel)
  refresh()
  return true
end

function Controller.Stats()
  local channel = ns.engine.channel or Database.Settings().lastChannel or "SAY"
  Announcer.Stats(channel)
end

function Controller.ResetStats()
  Database.ResetStats()
  Compat.Print("Session and all-time ledgers have been reset.")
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
  ns.engine:HandleChat(name, message)
  refresh()
end

function Controller.HandleSystemMessage(message)
  if not Compat.CanUse(message) then
    return
  end
  local state = ns.engine:GetState()
  if state ~= Engine.STATE.ROLLING and state ~= Engine.STATE.TIEBREAKER then
    return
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
    Controller.OpenEntries(rest, Database.Settings().lastChannel)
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
    UI.Create()
    for chatEvent in pairs(CHAT_EVENTS) do
      eventFrame:RegisterEvent(chatEvent)
    end
    eventFrame:RegisterEvent("CHAT_MSG_SYSTEM")
    Compat.Print("Loaded. Type /ksom to open Kurt's table.")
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
