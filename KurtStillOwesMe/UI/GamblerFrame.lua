local addonName, ns = ...
ns = ns or {}

local Compat = ns.Compat
local Database = ns.Database
local Engine = ns.Engine
local Layout = ns.Layout
local Gambler = ns.Gambler
local SettingsPanel = ns.SettingsPanel

local GamblerUI = {}
ns.GamblerUI = GamblerUI

local frame
local CHAT_EVENTS = {
  CHAT_MSG_RAID = "RAID",
  CHAT_MSG_RAID_LEADER = "RAID",
  CHAT_MSG_PARTY = "PARTY",
  CHAT_MSG_PARTY_LEADER = "PARTY",
  CHAT_MSG_GUILD = "GUILD",
  CHAT_MSG_SAY = "SAY",
}

local function settings()
  return Database.Settings()
end

local function session()
  ns.gamblerSession = ns.gamblerSession or Gambler.NewSession()
  return ns.gamblerSession
end

local function playerName()
  if Compat.PlayerFullName then
    return Compat.PlayerFullName()
  end
  return nil
end

local function formatGold(amount)
  if Engine and Engine.FormatGold then
    return Engine.FormatGold(amount or 0)
  end
  return tostring(amount or 0)
end

local function savePosition()
  if not frame then
    return
  end
  local point, _, relativePoint, x, y = frame:GetPoint(1)
  local saved = settings()
  saved.gamblerPoint = point or "CENTER"
  saved.gamblerRelativePoint = relativePoint or "CENTER"
  saved.gamblerX = x or 0
  saved.gamblerY = y or 0
  saved.gamblerWidth = frame:GetWidth()
  saved.gamblerHeight = frame:GetHeight()
end

local function screenMaxSize()
  local width = UIParent and UIParent.GetWidth and UIParent:GetWidth()
  local height = UIParent and UIParent.GetHeight and UIParent:GetHeight()
  local scale = 1
  if frame and frame.GetScale then
    scale = frame:GetScale() or 1
  else
    scale = tonumber(settings().windowScale) or 1
  end
  return Layout.MaxSizeForScreen(width, height, scale)
end

local function applyResizeBounds()
  if not frame then
    return
  end
  local maxWidth, maxHeight = screenMaxSize()
  if frame.SetResizeBounds then
    frame:SetResizeBounds(Layout.MIN_WIDTH, Layout.MIN_HEIGHT, maxWidth, maxHeight)
  elseif frame.SetMinResize then
    frame:SetMinResize(Layout.MIN_WIDTH, Layout.MIN_HEIGHT)
    if frame.SetMaxResize then
      frame:SetMaxResize(maxWidth, maxHeight)
    end
  end
end

function GamblerUI.ApplyScreenBounds()
  if not frame then
    return
  end
  applyResizeBounds()
  local maxWidth, maxHeight = screenMaxSize()
  local width, height = Layout.ClampSize(frame:GetWidth(), frame:GetHeight(), maxWidth, maxHeight)
  if width ~= frame:GetWidth() or height ~= frame:GetHeight() then
    frame:SetSize(width, height)
    savePosition()
  end
end

local function restorePosition()
  local saved = settings()
  frame:ClearAllPoints()
  frame:SetPoint(
    saved.gamblerPoint or "CENTER",
    UIParent,
    saved.gamblerRelativePoint or "CENTER",
    saved.gamblerX or 40,
    saved.gamblerY or -40
  )
end

local function layoutTabs()
  if not frame or not frame.tabs then
    return
  end
  for i = 1, #frame.tabs do
    local tab = frame.tabs[i]
    local textWidth = 0
    local fontString = tab.GetFontString and tab:GetFontString()
    if fontString and fontString.GetStringWidth then
      textWidth = fontString:GetStringWidth() or 0
    end
    if textWidth <= 0 then
      textWidth = string.len(tab.GetText and tab:GetText() or "") * 7
    end
    local width = Layout.TabButtonWidth(textWidth, Layout.TAB_PADDING, Layout.TAB_MIN_WIDTH)
    tab:SetSize(width, Layout.TAB_HEIGHT)
    tab:ClearAllPoints()
    if i == 1 then
      tab:SetPoint("TOPLEFT", frame.tabBar, "TOPLEFT", 0, 0)
    else
      tab:SetPoint("TOPLEFT", frame.tabs[i - 1], "TOPRIGHT", Layout.TAB_GAP, 0)
    end
  end
end

local function setButtonReady(button, enabled, key)
  if not button then
    return
  end
  local throttle = ns.throttle
  local cooling = throttle and key and not throttle:Ready(key)
  if enabled and not cooling then
    button:Enable()
  else
    button:Disable()
  end
  button:SetShown(enabled or cooling)
end

local function tableLines()
  local current = session()
  local lines = {}
  if not current.active and current.state ~= "complete" and current.state ~= "cancelled" then
    lines[#lines + 1] = "Waiting for a dealer to open a table."
    return lines
  end
  lines[#lines + 1] = "Game: " .. Gambler.ModeLabel(current)
  if current.forFun then
    lines[#lines + 1] = "Wager: no gold"
  elseif current.wager then
    lines[#lines + 1] = "Wager: " .. formatGold(current.wager) .. "g"
  end
  local range = Gambler.RollRange(current)
  if range then
    lines[#lines + 1] = "Roll: /roll " .. tostring(range)
  end
  if current.dealer then
    lines[#lines + 1] = "Dealer: " .. current.dealer
  end
  if current.onKurtList then
    lines[#lines + 1] = "Kurt says you're on the Kurt List. Pay up first, pal."
  end
  lines[#lines + 1] = " "
  if current.mode == "deathroll" and #current.deathTurns > 0 then
    lines[#lines + 1] = "Deathroll turns:"
    for i = 1, #current.deathTurns do
      local turn = current.deathTurns[i]
      lines[#lines + 1] = string.format("  %s rolled %d", turn.name, turn.roll)
    end
    if current.currentTurn and current.state == "rolling" then
      lines[#lines + 1] = "Turn: " .. current.currentTurn
    end
  else
    lines[#lines + 1] = "Entrants:"
    if #current.entrants == 0 then
      lines[#lines + 1] = "  Nobody has typed 1 yet."
    end
    for i = 1, #current.entrants do
      local name = current.entrants[i]
      local roll = current.rolls[name]
      if roll then
        lines[#lines + 1] = string.format("  %s  %s", name, formatGold(roll))
      else
        lines[#lines + 1] = "  " .. name .. "  waiting"
      end
    end
  end
  local pending = Gambler.Pending(current)
  if current.state == "rolling" or current.state == "tie" then
    if #pending == 0 then
      lines[#lines + 1] = "Everyone expected has rolled."
    else
      lines[#lines + 1] = "Still waiting on: " .. table.concat(pending, ", ")
    end
  end
  if current.result then
    local result = current.result
    lines[#lines + 1] = " "
    if result.practice then
      lines[#lines + 1] = "Practice roll: " .. formatGold(result.high or 0)
    elseif result.push then
      lines[#lines + 1] = "Push. Nobody owes gold."
    else
      lines[#lines + 1] = "Winner: " .. tostring(result.winner or "?")
      lines[#lines + 1] = "Loser: " .. tostring(result.loser or "?")
      if current.forFun or result.forFun then
        lines[#lines + 1] = "No gold. Bragging rights only."
      else
        lines[#lines + 1] = string.format(
          "%s owes %s %sg",
          result.loser or "The loser",
          result.winner or "the winner",
          formatGold(result.payout or 0)
        )
      end
    end
  elseif current.state == "cancelled" then
    lines[#lines + 1] = "Round cancelled."
  end
  return lines
end

local function statsLines()
  local stats = Database.Get().gamblerStats
  local lines = { "Your gambler record. This does not change the dealer's ledger.", " " }
  local filters = {
    { key = "all", label = "All" },
    { key = "highlow", label = "High-Low" },
    { key = "fun", label = "For Fun" },
    { key = "deathroll", label = "Deathroll" },
    { key = "practice", label = "Practice" },
  }
  for i = 1, #filters do
    local summary = Gambler.Summary(stats, filters[i].key)
    lines[#lines + 1] = string.format(
      "%s  ·  %d games  ·  %d wins  ·  %d losses",
      filters[i].label,
      summary.games,
      summary.wins,
      summary.losses
    )
    lines[#lines + 1] = string.format(
      "  Won %sg   Lost %sg   Net %sg",
      formatGold(summary.goldWon),
      formatGold(summary.goldLost),
      formatGold(summary.net)
    )
  end
  return lines
end

function GamblerUI.Refresh()
  if not frame then
    return
  end
  local current = session()
  local title = current.casinoName or settings().casinoName or "Kurt Owes Me Gold"
  if frame.TitleText then
    frame.TitleText:SetText(title)
  end
  if frame.portrait then
    Compat.SetPortrait(frame.portrait, settings())
  end
  if frame.subtitle then
    local dealerName = current.dealerName or "Kurt"
    local dealerTitle = current.dealerTitle or "Undermine casino dealer"
    frame.subtitle:SetText(dealerName .. "  ·  " .. dealerTitle)
  end
  if frame.stateText then
    if current.state == "entries" then
      frame.stateText:SetText("Entries are open")
    elseif current.state == "rolling" or current.state == "tie" then
      frame.stateText:SetText("Rolls are open")
    elseif current.state == "complete" then
      frame.stateText:SetText("Round complete")
    elseif current.state == "cancelled" then
      frame.stateText:SetText("Round cancelled")
    else
      frame.stateText:SetText("No game in progress")
    end
  end
  local tab = frame.selectedTab or "table"
  local lines = tab == "stats" and statsLines() or tableLines()
  if frame.body then
    frame.body:SetText(table.concat(lines, "\n"))
    if frame.bodyChild and frame.bodyScroll then
      local width = frame.bodyScroll:GetWidth() or 1
      local height = math.max(frame.body:GetStringHeight() or 1, frame.bodyScroll:GetHeight() or 1)
      frame.bodyChild:SetSize(width, height)
    end
  end
  local buttons = Gambler.Buttons(current, playerName())
  setButtonReady(frame.joinButton, buttons.join, "gamblerJoin")
  setButtonReady(frame.optOutButton, buttons.optOut, "gamblerOptOut")
  setButtonReady(frame.rollButton, buttons.roll, "gamblerRoll")
  if frame.tabs then
    for i = 1, #frame.tabs do
      local button = frame.tabs[i]
      if button.tabId == tab then
        if PanelTemplates_SelectTab then
          PanelTemplates_SelectTab(button)
        end
      elseif PanelTemplates_DeselectTab then
        PanelTemplates_DeselectTab(button)
      end
    end
  end
  layoutTabs()
end

function GamblerUI.SelectTab(tab)
  if not frame then
    return
  end
  frame.selectedTab = tab == "stats" and "stats" or "table"
  settings().gamblerLastTab = frame.selectedTab
  GamblerUI.Refresh()
end

local function sendChannelMessage(text, key)
  local current = session()
  local channel = current.channel or "SAY"
  local throttle = ns.throttle
  if throttle and not throttle:Ready(key) then
    Compat.Print("Wait a moment before sending that again.")
    return
  end
  if Compat.SendChatMessage(text, channel) then
    if throttle then
      throttle:Trigger(key)
      Compat.After(throttle.cooldown or 3, GamblerUI.Refresh)
    end
    GamblerUI.Refresh()
  end
end

local function doRoll()
  local current = session()
  local range = Gambler.RollRange(current)
  local throttle = ns.throttle
  if throttle and not throttle:Ready("gamblerRoll") then
    Compat.Print("Wait a moment before sending that again.")
    return
  end
  if not range then
    return
  end
  if RandomRoll then
    RandomRoll(1, range)
  elseif C_Timer then
    Compat.Print("Use /roll " .. tostring(range))
  end
  if throttle then
    throttle:Trigger("gamblerRoll")
    Compat.After(throttle.cooldown or 3, GamblerUI.Refresh)
  end
  GamblerUI.Refresh()
end

function GamblerUI.Create()
  if frame then
    return frame
  end

  frame = CreateFrame("Frame", "KurtOwesMeGoldGamblerFrame", UIParent, "BasicFrameTemplateWithInset")
  local startScale = tonumber(settings().windowScale) or 1
  local maxWidth, maxHeight = Layout.MaxSizeForScreen(
    UIParent and UIParent.GetWidth and UIParent:GetWidth(),
    UIParent and UIParent.GetHeight and UIParent:GetHeight(),
    startScale
  )
  local startWidth, startHeight = Layout.ClampSize(settings().gamblerWidth, settings().gamblerHeight, maxWidth, maxHeight)
  frame:SetSize(startWidth, startHeight)
  frame:SetFrameStrata("DIALOG")
  frame:SetClampedToScreen(true)
  frame:SetMovable(true)
  frame:SetResizable(true)
  frame:EnableMouse(true)
  frame:RegisterForDrag("LeftButton")
  frame:SetScript("OnDragStart", function(self)
    if settings().lockWindow then
      return
    end
    self:StartMoving()
  end)
  frame:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    if not settings().lockWindow then
      savePosition()
    end
  end)
  frame:SetScript("OnSizeChanged", function()
    layoutTabs()
  end)
  frame:SetScript("OnHide", savePosition)
  frame:Hide()
  restorePosition()
  tinsert(UISpecialFrames, frame:GetName())

  applyResizeBounds()

  local grip = CreateFrame("Button", nil, frame)
  grip:SetSize(16, 16)
  grip:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -4, 4)
  grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
  grip:SetScript("OnMouseDown", function()
    if not settings().lockWindow then
      applyResizeBounds()
      frame:StartSizing("BOTTOMRIGHT")
    end
  end)
  grip:SetScript("OnMouseUp", function()
    frame:StopMovingOrSizing()
    savePosition()
  end)
  frame.resizeGrip = grip

  local tabBar = CreateFrame("Frame", nil, frame)
  tabBar:SetPoint("TOPLEFT", frame, "BOTTOMLEFT", Layout.TAB_BOTTOM_INSET, -Layout.TAB_BOTTOM_OVERLAP)
  tabBar:SetPoint("TOPRIGHT", frame, "BOTTOMRIGHT", -Layout.TAB_BOTTOM_INSET, -Layout.TAB_BOTTOM_OVERLAP)
  tabBar:SetHeight(Layout.TAB_HEIGHT)
  tabBar:SetFrameLevel(frame:GetFrameLevel() + 5)
  frame.tabBar = tabBar
  frame.tabs = {}

  local function makeTab(id, text, index)
    local tab = CreateFrame("Button", "KurtOwesMeGoldGamblerFrameTab" .. index, tabBar, "PanelTabButtonTemplate")
    tab:SetID(index)
    tab:SetText(text)
    tab.tabId = id
    tab:SetScript("OnClick", function()
      GamblerUI.SelectTab(id)
    end)
    frame.tabs[index] = tab
  end
  makeTab("table", "Table", 1)
  makeTab("stats", "My Stats", 2)
  frame.numTabs = 2
  frame.selectedTab = settings().gamblerLastTab == "stats" and "stats" or "table"

  local portrait = frame:CreateTexture(nil, "ARTWORK")
  portrait:SetSize(48, 48)
  portrait:SetPoint("TOPLEFT", frame, "TOPLEFT", 12, -Layout.CONTENT_TOP)
  frame.portrait = portrait

  local subtitle = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  subtitle:SetPoint("LEFT", portrait, "RIGHT", 8, 8)
  subtitle:SetText("Kurt  ·  Undermine casino dealer")
  frame.subtitle = subtitle

  local stateText = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  stateText:SetPoint("LEFT", portrait, "RIGHT", 8, -10)
  frame.stateText = stateText

  local bodyScroll = CreateFrame("ScrollFrame", nil, frame)
  bodyScroll:SetPoint("TOPLEFT", portrait, "BOTTOMLEFT", 0, -12)
  bodyScroll:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -16, 48)
  frame.bodyScroll = bodyScroll

  local bodyChild = CreateFrame("Frame", nil, bodyScroll)
  bodyChild:SetSize(1, 1)
  bodyScroll:SetScrollChild(bodyChild)
  frame.bodyChild = bodyChild

  local body = bodyChild:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  body:SetPoint("TOPLEFT", bodyChild, "TOPLEFT", 0, 0)
  body:SetPoint("TOPRIGHT", bodyChild, "TOPRIGHT", 0, 0)
  body:SetJustifyH("LEFT")
  body:SetJustifyV("TOP")
  frame.body = body

  local joinButton = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
  joinButton:SetSize(90, 22)
  joinButton:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 16, 16)
  joinButton:SetText("Join")
  joinButton:SetScript("OnClick", function()
    sendChannelMessage("1", "gamblerJoin")
  end)
  frame.joinButton = joinButton

  local optOutButton = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
  optOutButton:SetSize(90, 22)
  optOutButton:SetPoint("LEFT", joinButton, "RIGHT", 8, 0)
  optOutButton:SetText("Opt out")
  optOutButton:SetScript("OnClick", function()
    sendChannelMessage("-1", "gamblerOptOut")
  end)
  frame.optOutButton = optOutButton

  local rollButton = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
  rollButton:SetSize(90, 22)
  rollButton:SetPoint("LEFT", optOutButton, "RIGHT", 8, 0)
  rollButton:SetText("Roll")
  rollButton:SetScript("OnClick", doRoll)
  frame.rollButton = rollButton

  local resetButton = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
  resetButton:SetSize(110, 22)
  resetButton:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -24, 16)
  resetButton:SetText("Reset window")
  resetButton:SetScript("OnClick", function()
    GamblerUI.ResetWindow()
  end)
  frame.resetButton = resetButton

  local gear = CreateFrame("Button", nil, frame)
  gear:SetSize(20, 20)
  gear:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -28, -4)
  gear:SetNormalTexture("Interface\\Buttons\\UI-OptionsButton")
  gear:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
  gear:SetScript("OnClick", function()
    if SettingsPanel and SettingsPanel.Open then
      SettingsPanel.Open()
    end
  end)
  frame.gearButton = gear

  frame:SetScale(settings().windowScale or 1)
  layoutTabs()
  GamblerUI.Refresh()
  return frame
end

function GamblerUI.Show()
  if settings().gamblerMode == false then
    Compat.Print("Gambler mode is off. Turn it on in settings or type /ksom gambler.")
    return
  end
  GamblerUI.Create()
  frame:Show()
  frame:SetScale(settings().windowScale or 1)
  GamblerUI.ApplyScreenBounds()
  GamblerUI.Refresh()
end

function GamblerUI.Toggle()
  GamblerUI.Create()
  if frame:IsShown() then
    frame:Hide()
  else
    GamblerUI.Show()
  end
end

function GamblerUI.ResetWindow()
  local saved = settings()
  saved.gamblerPoint = "CENTER"
  saved.gamblerRelativePoint = "CENTER"
  saved.gamblerX = 40
  saved.gamblerY = -40
  saved.gamblerWidth = Layout.DEFAULT_WIDTH
  saved.gamblerHeight = Layout.DEFAULT_HEIGHT
  if not frame then
    return
  end
  frame:SetScale(saved.windowScale or 1)
  applyResizeBounds()
  local maxWidth, maxHeight = screenMaxSize()
  local width, height = Layout.ClampSize(saved.gamblerWidth, saved.gamblerHeight, maxWidth, maxHeight)
  saved.gamblerWidth = width
  saved.gamblerHeight = height
  frame:SetSize(width, height)
  restorePosition()
  GamblerUI.Refresh()
end

local function maybeRecordStats()
  local current = session()
  if current.state ~= "complete" or current.statsRecorded then
    return
  end
  local db = Database.Get()
  db.gamblerStats = Gambler.ApplyPersonalResult(db.gamblerStats, current, playerName())
end

local function maybeAutoOpen(event)
  if not event or event.kind ~= "open" then
    return
  end
  if settings().gamblerMode == false or settings().autoOpenGambler == false then
    return
  end
  if Gambler.IsDealing(ns.engine) then
    return
  end
  GamblerUI.Show()
end

function GamblerUI.HandleChat(event, message, sender)
  if settings().gamblerMode == false then
    return
  end
  if not Compat.CanUse(message) or not Compat.CanUse(sender) then
    return
  end
  local channel = CHAT_EVENTS[event]
  if not channel then
    return
  end
  local name = Compat.NormalizePlayerName(sender)
  local parsed = Gambler.ParseAnnouncement(message)
  if parsed and parsed.kind == "open" then
    local me = playerName()
    if me and name and Engine.ShortNameKey(me) == Engine.ShortNameKey(name) then
      return
    end
    ns.gamblerSession = Gambler.ApplyAnnouncement(session(), parsed, { sender = name, channel = channel })
    maybeAutoOpen(parsed)
    GamblerUI.Refresh()
    return
  end
  local current = session()
  if current.channel and current.channel ~= channel then
    return
  end
  if parsed then
    ns.gamblerSession = Gambler.ApplyAnnouncement(current, parsed, { sender = name, channel = channel })
    maybeRecordStats()
    GamblerUI.Refresh()
    return
  end
  local _, changed = Gambler.ApplyJoin(current, name, message)
  if changed then
    GamblerUI.Refresh()
  end
end

function GamblerUI.HandleSystem(message)
  if settings().gamblerMode == false then
    return
  end
  if not Compat.CanUse(message) then
    return
  end
  local format = (ns.engine and ns.engine.rollFormat) or (Compat.GetRollFormat and Compat.GetRollFormat())
  local name, roll, minRoll, maxRoll = Engine.ParseRollMessage(message, format)
  if not name then
    return
  end
  local _, changed = Gambler.ApplyRoll(session(), name, roll, minRoll, maxRoll)
  if changed then
    GamblerUI.Refresh()
  end
end

function GamblerUI.HandleAddon(prefix, message, _, sender)
  if prefix ~= Gambler.ADDON_PREFIX or type(message) ~= "string" then
    return
  end
  local casinoName, dealerName, dealerTitle = message:match("^OPEN\t([^\t]+)\t([^\t]+)\t(.+)$")
  if not casinoName then
    casinoName = message:match("^OPEN\t(.+)$")
  end
  if casinoName and session().active then
    local Settings = ns.Settings
    session().casinoName = Settings and Settings.SanitizeCasinoName and Settings.SanitizeCasinoName(casinoName) or casinoName
    if dealerName then
      session().dealerName = Settings and Settings.DealerName and Settings.DealerName(dealerName) or dealerName
    end
    if dealerTitle then
      session().dealerTitle = Settings and Settings.DealerTitle and Settings.DealerTitle(dealerTitle) or dealerTitle
    end
    GamblerUI.Refresh()
  end
end

function GamblerUI.AnnounceCasino()
  if not C_ChatInfo or not C_ChatInfo.SendAddonMessage then
    return
  end
  local channel = (ns.engine and ns.engine.channel) or "RAID"
  if channel == "SAY" then
    return
  end
  local Settings = ns.Settings
  local casinoName = settings().casinoName or "Kurt Owes Me Gold"
  local dealerName = Settings and Settings.DealerName and Settings.DealerName(settings().dealerName) or "Kurt"
  local dealerTitle = Settings and Settings.DealerTitle and Settings.DealerTitle(settings().dealerTitle) or "Undermine casino dealer"
  C_ChatInfo.SendAddonMessage(
    Gambler.ADDON_PREFIX,
    "OPEN\t" .. casinoName .. "\t" .. dealerName .. "\t" .. dealerTitle,
    channel
  )
end

return GamblerUI
