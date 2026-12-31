local addonName, ns = ...
ns = ns or {}

local Compat = ns.Compat
local Database = ns.Database
local Engine = ns.Engine
local Layout = ns.Layout
local Stats = ns.Stats
local StatsTab = ns.StatsTab
local KurtListTab = ns.KurtListTab
local Tabs = ns.Tabs
local Menus = ns.Menus

local UI = {}
ns.UI = UI

local CHANNELS = {
  { id = "PARTY", label = "Party" },
  { id = "RAID", label = "Raid" },
  { id = "GUILD", label = "Guild" },
  { id = "SAY", label = "Say" },
}

local STATE_LABELS = {
  IDLE = "Idle",
  ACCEPTING_ENTRIES = "Accepting entries",
  ROLLING = "Rolling",
  TIEBREAKER = "Tie-breaker",
  COMPLETE = "Complete",
}

local frame

local function setButtonEnabled(button, enabled)
  if not button then
    return
  end
  if enabled then
    button:Enable()
  else
    button:Disable()
  end
end

local function actionEnabled(stateEnabled, key)
  if not stateEnabled then
    return false
  end
  if ns.throttle and not ns.throttle:Ready(key) then
    return false
  end
  return true
end

local function screenMaxSize()
  local width = UIParent and UIParent.GetWidth and UIParent:GetWidth()
  local height = UIParent and UIParent.GetHeight and UIParent:GetHeight()
  local scale = 1
  if frame and frame.GetScale then
    scale = frame:GetScale() or 1
  else
    scale = tonumber(Database.Settings().windowScale) or 1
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
  else
    if frame.SetMinResize then
      frame:SetMinResize(Layout.MIN_WIDTH, Layout.MIN_HEIGHT)
    end
    if frame.SetMaxResize then
      frame:SetMaxResize(maxWidth, maxHeight)
    end
  end
end

local function restoreSize()
  if not frame then
    return
  end
  local settings = Database.Settings()
  local maxWidth, maxHeight = screenMaxSize()
  local width, height = Layout.ClampSize(settings.width, settings.height, maxWidth, maxHeight)
  frame:SetSize(width, height)
end

local function refreshScrollBox()
  if frame and frame.scrollBox and frame.scrollBox.FullUpdate then
    frame.scrollBox:FullUpdate()
  end
end

function UI.GetFrame()
  return frame
end

local function currentDealerName()
  local Settings = ns.Settings
  if Settings and Settings.DealerName then
    return Settings.DealerName(Database.Settings().dealerName)
  end
  return "Kurt"
end

local function footerText(snapshot, entrants)
  local text = Layout.FooterText(snapshot, #entrants, currentDealerName())
  if snapshot.state == "COMPLETE" and snapshot.result and not snapshot.result.practice and not snapshot.result.forFun and not snapshot.result.push then
    return string.format(
      "%s owes %s %sg",
      snapshot.result.loser or "?",
      snapshot.result.winner or "?",
      Engine.FormatGold(snapshot.result.payout or 0)
    )
  end
  return text
end

local function refreshEntrants(entrants)
  if not frame or not CreateDataProvider then
    return
  end
  local rows = Layout.EntrantRows(entrants)
  local provider = CreateDataProvider(rows)
  local retain = ScrollBoxConstants and ScrollBoxConstants.RetainScrollPosition
  if frame.scrollBox and frame.scrollBox.SetDataProvider then
    frame.scrollBox:SetDataProvider(provider, retain)
  elseif frame.scrollView and frame.scrollView.SetDataProvider then
    frame.scrollView:SetDataProvider(provider)
  else
    return
  end
  frame.dataProvider = provider
end

function UI.RefreshPersona()
  if not frame then
    return
  end
  local dealerName = currentDealerName()
  local Settings = ns.Settings
  local banListName = "Kurt List"
  if Settings and Settings.BanListName then
    banListName = Settings.BanListName(Database.Settings().banListName)
  end
  if frame.tabs then
    for i = 1, #frame.tabs do
      if frame.tabs[i].tabId == "kurtlist" then
        frame.tabs[i]:SetText(banListName)
      end
    end
    UI.LayoutTabs()
  end
  if frame.kurtListPanel then
    if frame.kurtListPanel.title then
      frame.kurtListPanel.title:SetText(banListName)
    end
    if frame.kurtListPanel.addButton then
      frame.kurtListPanel.addButton:SetText("Add to " .. banListName)
      frame.kurtListPanel.addButton:SetWidth(math.max(130, 28 + string.len("Add to " .. banListName) * 7))
    end
  end
  if frame.flavorLabel then
    local flavorSettings = ns.Settings
    if flavorSettings and flavorSettings.FlavorCheckboxLabel then
      frame.flavorLabel:SetText(flavorSettings.FlavorCheckboxLabel(dealerName))
    else
      frame.flavorLabel:SetText(dealerName .. "'s flavor lines")
    end
  end
  UI.LayoutDealerControls()
end

local function hideExtraSubtitles(owner, keep, settings)
  if not owner then
    return
  end
  local Settings = ns.Settings
  local subtitle = Settings and Settings.DealerSubtitle and Settings.DealerSubtitle(settings) or ""
  local function consider(region)
    if not region or region == keep or not region.GetObjectType then
      return
    end
    if region:GetObjectType() ~= "FontString" or not region.GetText then
      return
    end
    local text = region:GetText() or ""
    local duplicate = text == subtitle
    if Settings and Settings.IsDuplicateSubtitle then
      duplicate = duplicate or Settings.IsDuplicateSubtitle(text, settings)
    end
    if duplicate then
      region:SetText("")
      region:Hide()
    end
  end
  local function scan(frame, depth)
    if not frame or depth > 4 then
      return
    end
    if frame.GetRegions then
      local regions = { frame:GetRegions() }
      for i = 1, #regions do
        consider(regions[i])
      end
    end
    if frame.GetChildren then
      local children = { frame:GetChildren() }
      for i = 1, #children do
        scan(children[i], depth + 1)
      end
    end
  end
  scan(owner, 0)
  if owner.TitleText then
    consider(owner.TitleText)
  end
  if owner.TitleContainer and owner.TitleContainer.TitleText then
    consider(owner.TitleContainer.TitleText)
  end
end

local function fitButtonLabel(button)
  if not button then
    return
  end
  local fontString = button.GetFontString and button:GetFontString()
  if not fontString then
    return
  end
  fontString:SetWordWrap(false)
  if fontString.SetMaxLines then
    fontString:SetMaxLines(1)
  end
  local width = button.GetWidth and button:GetWidth() or 0
  if width > 0 and fontString.SetWidth then
    fontString:SetWidth(Layout.ButtonTextWidth(width))
  end
end

function UI.LayoutDealerControls()
  if not frame then
    return
  end
  local width = frame.GetWidth and frame:GetWidth() or Layout.DEFAULT_WIDTH
  if frame.channelButtons then
    local buttonWidth = Layout.ChannelButtonWidth(width, #frame.channelButtons)
    for i = 1, #frame.channelButtons do
      local button = frame.channelButtons[i]
      button:SetWidth(buttonWidth)
      fitButtonLabel(button)
    end
  end
  if frame.flavorLabel then
    frame.flavorLabel:SetWordWrap(false)
    if frame.flavorLabel.SetMaxLines then
      frame.flavorLabel:SetMaxLines(1)
    end
    frame.flavorLabel:SetWidth(Layout.FlavorLabelMaxWidth(width))
  end
  if frame.highLowButton then
    frame.highLowButton:SetWidth(Layout.MODE_BUTTON_WIDTH)
    fitButtonLabel(frame.highLowButton)
  end
  if frame.deathrollButton then
    frame.deathrollButton:SetWidth(Layout.MODE_BUTTON_WIDTH)
    fitButtonLabel(frame.deathrollButton)
  end
  if frame.botLabel then
    local textSize = 1
    if ns.Sizing and ns.Sizing.TextSize then
      textSize = ns.Sizing.TextSize()
    end
    local labelWidth = Layout.SimLabelWidth(textSize)
    frame.botLabel:SetWidth(labelWidth)
    if frame.botLabel.text then
      frame.botLabel.text:SetWidth(labelWidth)
    end
    if frame.botCountText then
      frame.botCountText:SetWidth(Layout.SimCountWidth(textSize))
    end
  end
end

function UI.RefreshSubtitle()
  if not frame then
    return
  end
  local settings = Database.Settings()
  local Settings = ns.Settings
  if not frame.subtitle then
    return
  end
  if Settings and Settings.DealerSubtitle then
    frame.subtitle:SetText(Settings.DealerSubtitle(settings))
  end
  frame.subtitle:SetWordWrap(false)
  if frame.subtitle.SetMaxLines then
    frame.subtitle:SetMaxLines(1)
  end
  hideExtraSubtitles(frame, frame.subtitle, settings)
  UI.ApplyWindowTitle()
  local dealerTab = Layout.NormalizeTab(settings.lastTab) == "dealer"
  frame.subtitle:SetShown(dealerTab)
end

local function refreshDealerButtons()
  if not frame or not ns.engine then
    return
  end
  local simActive = ns.SimulateUI and ns.SimulateUI.IsActive and ns.SimulateUI.IsActive()
  local state = ns.engine:GetState()
  local controls = ns.Simulate and ns.Simulate.DealerControls and ns.Simulate.DealerControls(state, simActive)
  if not controls then
    return
  end
  if simActive then
    setButtonEnabled(frame.openButton, false)
    setButtonEnabled(frame.startButton, false)
    setButtonEnabled(frame.remindButton, false)
    setButtonEnabled(frame.finishButton, false)
    setButtonEnabled(frame.cancelButton, false)
  else
    setButtonEnabled(frame.openButton, actionEnabled(controls.open, "open"))
    setButtonEnabled(frame.startButton, actionEnabled(controls.start, "start"))
    setButtonEnabled(frame.remindButton, actionEnabled(controls.remind, "remind"))
    setButtonEnabled(frame.finishButton, actionEnabled(controls.finish, "finish"))
    setButtonEnabled(frame.cancelButton, actionEnabled(controls.cancel, "cancel"))
  end
  if frame.highLowButton then
    setButtonEnabled(frame.highLowButton, controls.mode and not simActive)
  end
  if frame.deathrollButton then
    setButtonEnabled(frame.deathrollButton, controls.mode and not simActive)
  end
  if frame.channelButtons then
    for i = 1, #frame.channelButtons do
      setButtonEnabled(frame.channelButtons[i], controls.channel and not simActive)
    end
  end
  if frame.simulateButton then
    frame.simulateButton:SetText(simActive and "Stop sim" or "Simulate")
    fitButtonLabel(frame.simulateButton)
    setButtonEnabled(frame.simulateButton, simActive or (controls and controls.simulate))
    setButtonEnabled(frame.simViewButton, not simActive)
    setButtonEnabled(frame.botMinus, not simActive)
    setButtonEnabled(frame.botPlus, not simActive)
    if frame.stopSimButton then
      frame.stopSimButton:SetShown(simActive and true or false)
      setButtonEnabled(frame.stopSimButton, simActive)
    end
  end
end

function UI.RefreshDealerControls()
  refreshDealerButtons()
end

function UI.Refresh()
  if not frame or not ns.engine then
    return
  end

  UI.RefreshSubtitle()
  UI.RefreshPersona()
  refreshDealerButtons()
  local selectedTab = Layout.NormalizeTab(Database.Settings().lastTab)
  if selectedTab == "stats" then
    if StatsTab and StatsTab.Refresh then
      StatsTab.Refresh(frame)
    end
    return
  end
  if selectedTab == "kurtlist" then
    if KurtListTab and KurtListTab.Refresh then
      KurtListTab.Refresh(frame)
    end
    return
  end
  if selectedTab == "gambler" then
    if ns.GamblerUI and ns.GamblerUI.Refresh then
      ns.GamblerUI.Refresh()
    end
    return
  end

  local snapshot = ns.engine:GetSnapshot()
  if ns.SimulateUI and ns.SimulateUI.IsActive and ns.SimulateUI.IsActive() and ns.SimulateUI.View() == "dealer" and ns.SimulateUI.Engine() then
    snapshot = ns.SimulateUI.Engine():GetSnapshot()
  end
  local settings = Database.Settings()
  local roundLocked = Layout.RoundOptionLocked(snapshot.state)
  local forFun = roundLocked and snapshot.forFun or (settings.forFun == true)
  local defaultAmount = forFun and (settings.funRollRange or settings.defaultWager or Engine.DEFAULT_WAGER) or (settings.defaultWager or Engine.DEFAULT_WAGER)

  local wagerLocked = Layout.WagerBoxLocked(snapshot.state)
  local nextWagerText = Layout.NextWagerBoxText({
    locked = wagerLocked,
    hasFocus = frame.wagerBox.HasFocus and frame.wagerBox:HasFocus(),
    currentText = frame.wagerBox:GetText(),
    roundWager = snapshot.wager,
    defaultWager = defaultAmount,
    syncedDefault = frame.wagerBox.syncedDefault,
  })
  if frame.wagerBox:GetText() ~= nextWagerText then
    frame.wagerBox:SetText(nextWagerText)
  end
  frame.wagerBox.syncedDefault = defaultAmount
  if frame.wagerLabel then
    frame.wagerLabel:SetText(Layout.AmountBoxLabel(forFun))
  end
  if frame.goldSuffix then
    frame.goldSuffix:SetText(Layout.AmountBoxSuffix(forFun))
  end
  if frame.forFunCheck then
    frame.forFunCheck:SetChecked(forFun)
    if roundLocked then
      frame.forFunCheck:Disable()
    else
      frame.forFunCheck:Enable()
    end
  end
  if frame.forFunLock then
    frame.forFunLock:SetShown(roundLocked)
  end
  local stateLabel = STATE_LABELS[snapshot.state] or snapshot.state
  if snapshot.state == "ACCEPTING_ENTRIES" then
    local left
    if ns.SimulateUI and ns.SimulateUI.IsActive and ns.SimulateUI.IsActive() and ns.SimulateUI.EntrySecondsLeft then
      left = ns.SimulateUI.EntrySecondsLeft()
    elseif ns.Controller and ns.Controller.EntrySecondsLeft then
      left = ns.Controller.EntrySecondsLeft()
    end
    local EntryTimer = ns.EntryTimer
    if left and EntryTimer and EntryTimer.StatusText then
      stateLabel = EntryTimer.StatusText(stateLabel, left)
    end
  end
  frame.stateText:SetText(stateLabel)

  local selected = snapshot.channel or settings.lastChannel or "RAID"
  for i = 1, #frame.channelButtons do
    local button = frame.channelButtons[i]
    if button.channelId == selected then
      button:LockHighlight()
    else
      button:UnlockHighlight()
    end
  end

  frame.flavorCheck:SetChecked(settings.flavor ~= false)
  local mode = settings.gameMode == "deathroll" and "deathroll" or "highlow"
  if frame.highLowButton then
    if mode == "highlow" then
      frame.highLowButton:LockHighlight()
    else
      frame.highLowButton:UnlockHighlight()
    end
    setButtonEnabled(frame.highLowButton, not roundLocked)
  end
  if frame.deathrollButton then
    if mode == "deathroll" then
      frame.deathrollButton:LockHighlight()
    else
      frame.deathrollButton:UnlockHighlight()
    end
    setButtonEnabled(frame.deathrollButton, not roundLocked)
  end

  local entrants = snapshot.entrants or {}
  refreshEntrants(entrants)
  frame.footer:SetText(footerText(snapshot, entrants))

  local simActive = ns.SimulateUI and ns.SimulateUI.IsActive and ns.SimulateUI.IsActive()
  local controls = ns.Simulate and ns.Simulate.DealerControls and ns.Simulate.DealerControls(ns.engine:GetState(), simActive)
  local idleOrDone = snapshot.state == "IDLE" or snapshot.state == "COMPLETE"
  if simActive then
    setButtonEnabled(frame.openButton, false)
    setButtonEnabled(frame.startButton, false)
    setButtonEnabled(frame.remindButton, false)
    setButtonEnabled(frame.finishButton, false)
    setButtonEnabled(frame.cancelButton, false)
  else
    setButtonEnabled(frame.openButton, actionEnabled(controls and controls.open or idleOrDone, "open"))
    setButtonEnabled(frame.startButton, actionEnabled(snapshot.state == "ACCEPTING_ENTRIES" and #entrants >= 1, "start"))
    setButtonEnabled(frame.remindButton, actionEnabled(snapshot.state == "ROLLING" or snapshot.state == "TIEBREAKER", "remind"))
    setButtonEnabled(frame.finishButton, actionEnabled(snapshot.state == "ROLLING" or snapshot.state == "TIEBREAKER", "finish"))
    setButtonEnabled(frame.cancelButton, actionEnabled(not idleOrDone, "cancel"))
  end
  if frame.simulateButton then
    frame.simulateButton:SetText(simActive and "Stop sim" or "Simulate")
    fitButtonLabel(frame.simulateButton)
    setButtonEnabled(frame.simulateButton, simActive or (controls and controls.simulate))
    setButtonEnabled(frame.simViewButton, not simActive)
    setButtonEnabled(frame.botMinus, not simActive)
    setButtonEnabled(frame.botPlus, not simActive)
    frame.stopSimButton:SetShown(simActive and true or false)
    setButtonEnabled(frame.stopSimButton, simActive)
  end
  if frame.tabButton then
    local settings = Database.Settings()
    local debts = Database.Debts and Database.Debts() or {}
    local open = ns.Debts and ns.Debts.OpenDebts and ns.Debts.OpenDebts(debts) or {}
    local showTab = settings.allowTabs == true and snapshot.state == "COMPLETE" and open[1] ~= nil
    frame.tabButton:SetShown(showTab)
  end
  if frame.wagerBox.SetEnabled then
    frame.wagerBox:SetEnabled(not wagerLocked)
  elseif not wagerLocked then
    frame.wagerBox:Enable()
  else
    frame.wagerBox:Disable()
  end
  if wagerLocked then
    frame.wagerBox:SetTextColor(0.6, 0.6, 0.6)
  else
    frame.wagerBox:SetTextColor(1, 1, 1)
  end
  if frame.wagerLock then
    frame.wagerLock:SetShown(wagerLocked)
  end
end

local function makeButton(parent, text, width)
  local button = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
  button:SetSize(width or 96, 22)
  button:SetText(text)
  fitButtonLabel(button)
  return button
end

local function initEntrantRow(row, data)
  row:SetHeight(Layout.ROW_HEIGHT)
  if not row.name then
    row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.name:SetJustifyH("LEFT")
    row.name:SetPoint("LEFT", 4, 0)
    row.status = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.status:SetJustifyH("RIGHT")
    row.status:SetPoint("RIGHT", -4, 0)
    row.status:SetWidth(88)
    row.name:SetPoint("RIGHT", row.status, "LEFT", -8, 0)
  end
  row.name:SetText(data.name or "")
  row.status:SetText(data.statusText or "")
  row.status:SetTextColor(data.r or 0.85, data.g or 0.85, data.b or 0.85)
  row.entrantName = data.entrantName or data.name
  row:EnableMouse(true)
  row:SetScript("OnMouseUp", function(self, button)
    if button == "RightButton" and self.entrantName then
      UI.ShowEntrantMenu(self, self.entrantName)
    end
  end)
end

local function createEntrantList(listBg)
  local scrollBox = CreateFrame("Frame", "KurtStillOwesMeScrollBox", listBg, "WowScrollBoxList")
  scrollBox:SetPoint("TOPLEFT", listBg, "TOPLEFT", Layout.LIST_PADDING, -Layout.LIST_PADDING)
  scrollBox:SetPoint("BOTTOMRIGHT", listBg, "BOTTOMRIGHT", -Layout.SCROLLBAR_GUTTER, Layout.LIST_PADDING)

  local scrollBar = CreateFrame("EventFrame", "KurtStillOwesMeScrollBar", listBg, "MinimalScrollBar")
  scrollBar:SetPoint("TOPLEFT", scrollBox, "TOPRIGHT", 4, 0)
  scrollBar:SetPoint("BOTTOMLEFT", scrollBox, "BOTTOMRIGHT", 4, 0)

  local scrollView = CreateScrollBoxListLinearView()
  scrollView:SetElementExtent(Layout.ROW_HEIGHT)
  scrollView:SetElementInitializer("Frame", initEntrantRow)
  ScrollUtil.InitScrollBoxListWithScrollBar(scrollBox, scrollBar, scrollView)

  frame.scrollBox = scrollBox
  frame.scrollBar = scrollBar
  frame.scrollView = scrollView
end

local function createResizeGrip()
  local grip = CreateFrame("Button", nil, frame)
  grip:SetSize(16, 16)
  grip:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -4, 4)
  grip:SetFrameLevel(frame:GetFrameLevel() + 8)
  grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
  grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
  grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
  grip:SetScript("OnMouseDown", function()
    applyResizeBounds()
    frame:StartSizing("BOTTOMRIGHT")
  end)
  grip:SetScript("OnMouseUp", function()
    frame:StopMovingOrSizing()
    Database.SavePosition(frame)
    Database.SaveSize(frame)
    refreshScrollBox()
    UI.LayoutTabs()
    UI.LayoutDealerControls()
  end)
  grip:SetScript("OnEnter", function(self)
    if GameTooltip then
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      GameTooltip:SetText("Drag to resize")
      GameTooltip:Show()
    end
  end)
  grip:SetScript("OnLeave", function()
    if GameTooltip then
      GameTooltip:Hide()
    end
  end)
  frame.resizeGrip = grip
end

function UI.Create()
  if frame then
    return frame
  end

  frame = CreateFrame("Frame", "KurtStillOwesMeFrame", UIParent, "BasicFrameTemplateWithInset")
  frame:SetSize(Layout.DEFAULT_WIDTH, Layout.DEFAULT_HEIGHT)
  frame:SetFrameStrata("DIALOG")
  frame:SetClampedToScreen(true)
  frame:SetMovable(true)
  frame:SetResizable(true)
  frame:EnableMouse(true)
  frame:RegisterForDrag("LeftButton")
  frame:SetScript("OnDragStart", function(self)
    if Database.Settings().lockWindow then
      return
    end
    self:StartMoving()
  end)
  frame:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    if not Database.Settings().lockWindow then
      Database.SavePosition(self)
    end
  end)
  frame:SetScript("OnSizeChanged", function()
    refreshScrollBox()
    if frame.statsPanel and frame.statsPanel.scrollBox and frame.statsPanel.scrollBox.FullUpdate then
      frame.statsPanel.scrollBox:FullUpdate()
    end
    if frame.statsPanel and frame.statsPanel:IsShown() and StatsTab and StatsTab.Refresh then
      StatsTab.Refresh(frame)
    end
    if frame.kurtListPanel and KurtListTab and KurtListTab.Refresh then
      KurtListTab.Refresh(frame)
    end
    UI.LayoutTabs()
    UI.LayoutDealerControls()
    if Menus and Menus.CloseAll then
      Menus.CloseAll()
    end
  end)
  frame:HookScript("OnHide", function()
    if Menus and Menus.CloseAll then
      Menus.CloseAll()
    end
    if ns.SimulateUI and ns.SimulateUI.EndSimulation then
      ns.SimulateUI.EndSimulation("quiet")
    end
  end)
  frame:Hide()

  UI.ApplyWindowTitle()

  applyResizeBounds()
  restoreSize()
  Database.RestorePosition(frame)
  tinsert(UISpecialFrames, frame:GetName())

  -- Tabs sit inside the window, under the title bar and above the content.
  Tabs.CreateBar(frame)
  frame.tabs = {}

  local function makeTab(id, text, index)
    local tab = Tabs.Create(frame.tabBar, "KurtStillOwesMeFrameTab" .. index, text, function()
      UI.SelectTab(id)
    end)
    tab:SetID(index)
    tab.tabId = id
    frame.tabs[index] = tab
    return tab
  end

  UI.BuildTabs()
  UI.LayoutTabs()

  local portrait = frame:CreateTexture(nil, "ARTWORK")
  portrait:SetSize(48, 48)
  Tabs.PlaceBelowBar(portrait, frame)
  Compat.SetPortrait(portrait, Database.Settings())
  frame.portrait = portrait

  local subtitle = frame.subtitle or _G.KurtStillOwesMeSubtitle
  if not subtitle then
    subtitle = frame:CreateFontString("KurtStillOwesMeSubtitle", "OVERLAY", "GameFontHighlightSmall")
    frame.subtitle = subtitle
  end
  frame.subtitle = subtitle
  subtitle:ClearAllPoints()
  subtitle:SetPoint("LEFT", portrait, "RIGHT", 8, 8)
  subtitle:SetPoint("RIGHT", frame, "RIGHT", -16, 0)
  subtitle:SetJustifyH("LEFT")
  subtitle:SetWordWrap(false)
  if subtitle.SetMaxLines then
    subtitle:SetMaxLines(1)
  end
  if ns.Settings and ns.Settings.DealerSubtitle then
    subtitle:SetText(ns.Settings.DealerSubtitle(Database.Settings()))
  end
  hideExtraSubtitles(frame, subtitle, Database.Settings())

  local stateText = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  stateText:SetPoint("LEFT", portrait, "RIGHT", 8, -10)
  frame.stateText = stateText

  local wagerLabel = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  wagerLabel:SetPoint("TOPLEFT", portrait, "BOTTOMLEFT", 0, -12)
  wagerLabel:SetText("Wager")

  if frame.Inset and frame.Inset.EnableMouse then
    frame.Inset:EnableMouse(false)
  end

  local wagerBox = CreateFrame("EditBox", nil, frame, "InputBoxTemplate")
  wagerBox:SetSize(90, 20)
  wagerBox:SetPoint("LEFT", wagerLabel, "RIGHT", 12, 0)
  wagerBox:SetFrameLevel(frame:GetFrameLevel() + 10)
  wagerBox:EnableMouse(true)
  wagerBox:SetAutoFocus(false)
  wagerBox:SetNumeric(true)
  wagerBox:SetMaxLetters(Layout.WAGER_MAX_LETTERS)
  wagerBox:SetScript("OnEnterPressed", function(self)
    self:ClearFocus()
  end)
  wagerBox:SetScript("OnEscapePressed", function(self)
    self:ClearFocus()
  end)
  wagerBox:SetScript("OnEditFocusLost", function(self)
    if self:GetText() == "" then
      UI.Refresh()
    end
  end)
  frame.wagerBox = wagerBox

  local wagerLock = CreateFrame("Frame", nil, frame)
  wagerLock:SetAllPoints(wagerBox)
  wagerLock:SetFrameLevel(wagerBox:GetFrameLevel() + 1)
  wagerLock:EnableMouse(true)
  wagerLock:SetScript("OnEnter", function(self)
    if GameTooltip then
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      GameTooltip:SetText("Locked while a round is open")
      GameTooltip:Show()
    end
  end)
  wagerLock:SetScript("OnLeave", function()
    if GameTooltip then
      GameTooltip:Hide()
    end
  end)
  wagerLock:Hide()
  frame.wagerLock = wagerLock

  local goldSuffix = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  goldSuffix:SetPoint("LEFT", wagerBox, "RIGHT", 4, 0)
  goldSuffix:SetText("gold")
  frame.goldSuffix = goldSuffix
  frame.wagerLabel = wagerLabel

  local forFunCheck = CreateFrame("CheckButton", nil, frame, "UICheckButtonTemplate")
  forFunCheck:SetPoint("LEFT", goldSuffix, "RIGHT", 10, 0)
  forFunCheck:SetScript("OnClick", function(self)
    if ns.engine and Layout.RoundOptionLocked(ns.engine:GetState()) then
      UI.Refresh()
      return
    end
    local settings = Database.Settings()
    settings.forFun = self:GetChecked() and true or false
    -- Keep the number already in the box. For Fun uses it as the /roll range.
    UI.Refresh()
  end)
  forFunCheck:SetScript("OnEnter", function(self)
    if GameTooltip then
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      if ns.engine and Layout.RoundOptionLocked(ns.engine:GetState()) then
        GameTooltip:SetText("Locked while a round is open")
      else
        GameTooltip:SetText("For Fun rounds use no gold. The box is the /roll range, from 2 to 1,000,000.")
      end
      GameTooltip:Show()
    end
  end)
  forFunCheck:SetScript("OnLeave", function()
    if GameTooltip then
      GameTooltip:Hide()
    end
  end)
  frame.forFunCheck = forFunCheck

  local forFunLabel = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  forFunLabel:SetPoint("LEFT", forFunCheck, "RIGHT", 2, 0)
  forFunLabel:SetText("For Fun (no gold)")
  frame.forFunLabel = forFunLabel

  local forFunLock = CreateFrame("Frame", nil, frame)
  forFunLock:SetPoint("TOPLEFT", forFunCheck, "TOPLEFT", 0, 0)
  forFunLock:SetPoint("BOTTOMRIGHT", forFunLabel, "BOTTOMRIGHT", 0, 0)
  forFunLock:SetFrameLevel(forFunCheck:GetFrameLevel() + 2)
  forFunLock:EnableMouse(true)
  forFunLock:SetScript("OnEnter", function(self)
    if GameTooltip then
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      GameTooltip:SetText("Locked while a round is open")
      GameTooltip:Show()
    end
  end)
  forFunLock:SetScript("OnLeave", function()
    if GameTooltip then
      GameTooltip:Hide()
    end
  end)
  forFunLock:Hide()
  frame.forFunLock = forFunLock

  frame.channelButtons = {}
  local previous
  for i = 1, #CHANNELS do
    local info = CHANNELS[i]
    local button = makeButton(frame, info.label, Layout.CHANNEL_BUTTON_MIN_WIDTH)
    button.channelId = info.id
    if i == 1 then
      button:SetPoint("TOPLEFT", wagerLabel, "BOTTOMLEFT", 0, -10)
    else
      button:SetPoint("LEFT", previous, "RIGHT", 6, 0)
    end
    button:SetScript("OnClick", function()
      if ns.engine and ns.engine:GetState() ~= "IDLE" and ns.engine:GetState() ~= "COMPLETE" then
        Compat.Print("Finish or cancel the current round before changing channels.")
        return
      end
      Database.Settings().lastChannel = info.id
      UI.Refresh()
    end)
    frame.channelButtons[i] = button
    previous = button
  end

  local flavorCheck = CreateFrame("CheckButton", nil, frame, "UICheckButtonTemplate")
  flavorCheck:SetPoint("TOPLEFT", frame.channelButtons[1], "BOTTOMLEFT", -4, -6)
  flavorCheck:SetScript("OnClick", function(self)
    Database.Settings().flavor = self:GetChecked() and true or false
  end)
  local flavorLabel = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  flavorLabel:SetPoint("LEFT", flavorCheck, "RIGHT", 2, 0)
  flavorLabel:SetJustifyH("LEFT")
  flavorLabel:SetWordWrap(false)
  if flavorLabel.SetMaxLines then
    flavorLabel:SetMaxLines(1)
  end
  flavorLabel:SetText(currentDealerName() .. "'s flavor lines")
  frame.flavorCheck = flavorCheck
  frame.flavorLabel = flavorLabel

  local highLowButton = makeButton(frame, "High-Low", Layout.MODE_BUTTON_WIDTH)
  highLowButton:SetPoint("LEFT", flavorLabel, "RIGHT", 10, 0)
  highLowButton:SetScript("OnClick", function()
    if ns.engine and Layout.RoundOptionLocked(ns.engine:GetState()) then
      Compat.Print("Finish or cancel the current round before changing modes.")
      return
    end
    Database.Settings().gameMode = "highlow"
    UI.Refresh()
  end)
  frame.highLowButton = highLowButton

  local deathrollButton = makeButton(frame, "Deathroll", Layout.MODE_BUTTON_WIDTH)
  deathrollButton:SetPoint("LEFT", highLowButton, "RIGHT", 6, 0)
  deathrollButton:SetScript("OnClick", function()
    if ns.engine and Layout.RoundOptionLocked(ns.engine:GetState()) then
      Compat.Print("Finish or cancel the current round before changing modes.")
      return
    end
    Database.Settings().gameMode = "deathroll"
    UI.Refresh()
  end)
  frame.deathrollButton = deathrollButton

  local listTitle = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  listTitle:SetPoint("TOPLEFT", flavorCheck, "BOTTOMLEFT", 4, -8)
  listTitle:SetText("Entrants")
  frame.listTitle = listTitle
  frame.dealerLabels = {
    frame.subtitle,
    frame.flavorLabel,
    frame.listTitle,
  }

  local openButton = makeButton(frame, "Open Entries", 120)
  openButton:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 16, 42)
  openButton:SetScript("OnClick", function()
    local settings = Database.Settings()
    ns.Controller.OpenEntries(frame.wagerBox:GetText(), settings.lastChannel, settings.forFun == true)
  end)
  frame.openButton = openButton

  local startButton = makeButton(frame, "Start Rolls", 100)
  startButton:SetPoint("LEFT", openButton, "RIGHT", 6, 0)
  startButton:SetScript("OnClick", function()
    ns.Controller.StartRolls()
  end)
  frame.startButton = startButton

  local remindButton = makeButton(frame, "Remind", 80)
  remindButton:SetPoint("LEFT", startButton, "RIGHT", 6, 0)
  remindButton:SetScript("OnClick", function()
    ns.Controller.Remind()
  end)
  frame.remindButton = remindButton

  local finishButton = makeButton(frame, "Finish", 100)
  finishButton:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 16, 14)
  finishButton:SetScript("OnClick", function()
    ns.Controller.Finish()
  end)
  frame.finishButton = finishButton

  local cancelButton = makeButton(frame, "Cancel", 100)
  cancelButton:SetPoint("LEFT", finishButton, "RIGHT", 6, 0)
  cancelButton:SetScript("OnClick", function()
    ns.Controller.Cancel()
  end)
  frame.cancelButton = cancelButton

  local simulateButton = makeButton(frame, "Simulate", Layout.SIM_BUTTON_WIDTH)
  simulateButton:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 16, 70)
  simulateButton:SetScript("OnClick", function()
    if ns.SimulateUI and ns.SimulateUI.IsActive and ns.SimulateUI.IsActive() and ns.SimulateUI.Stop then
      ns.SimulateUI.Stop()
      return
    end
    if ns.SimulateUI and ns.SimulateUI.Start then
      ns.SimulateUI.Start()
    end
  end)
  frame.simulateButton = simulateButton

  local simViewButton = makeButton(frame, "As Gambler", Layout.SIM_VIEW_WIDTH)
  simViewButton:SetPoint("LEFT", simulateButton, "RIGHT", 6, 0)
  simViewButton:SetScript("OnClick", function()
    if not ns.SimulateUI then
      return
    end
    local nextView = ns.SimulateUI.View() == "gambler" and "dealer" or "gambler"
    ns.SimulateUI.SetView(nextView)
    simViewButton:SetText(nextView == "dealer" and "As Dealer" or "As Gambler")
  end)
  frame.simViewButton = simViewButton

  local botTooltip = "Number of fake players in the simulation (0-10). 0 = just you."
  local function showBotTooltip(owner)
    if not GameTooltip then
      return
    end
    if ns.Sizing and ns.Sizing.ApplyTooltip then
      ns.Sizing.ApplyTooltip(GameTooltip)
    end
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    GameTooltip:SetText(botTooltip, 1, 1, 1, true)
    GameTooltip:Show()
  end
  local function hideBotTooltip()
    if GameTooltip then
      GameTooltip:Hide()
    end
    if ns.Sizing and ns.Sizing.RestoreTooltip then
      ns.Sizing.RestoreTooltip(GameTooltip)
    end
  end
  local function bindBotTooltip(widget)
    widget:EnableMouse(true)
    widget:SetScript("OnEnter", showBotTooltip)
    widget:SetScript("OnLeave", hideBotTooltip)
  end

  local botLabel = CreateFrame("Frame", nil, frame)
  botLabel:SetSize(Layout.SIM_LABEL_WIDTH, 22)
  botLabel:SetPoint("LEFT", simViewButton, "RIGHT", 6, 0)
  local botLabelText = botLabel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  botLabelText:SetPoint("LEFT", 0, 0)
  botLabelText:SetText("Bots:")
  botLabelText:SetWordWrap(false)
  botLabel.text = botLabelText
  bindBotTooltip(botLabel)
  frame.botLabel = botLabel

  local botMinus = makeButton(frame, "-", Layout.SIM_BOT_BUTTON)
  botMinus:SetPoint("LEFT", botLabel, "RIGHT", 4, 0)
  bindBotTooltip(botMinus)
  botMinus:SetScript("OnClick", function()
    if ns.SimulateUI then
      ns.SimulateUI.SetBotCount((ns.SimulateUI.BotCount() or 0) - 1)
      if frame.botCountText then
        frame.botCountText:SetText(tostring(ns.SimulateUI.BotCount()))
      end
    end
  end)
  frame.botMinus = botMinus

  local botCountText = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  botCountText:SetPoint("LEFT", botMinus, "RIGHT", 4, 0)
  botCountText:SetWidth(Layout.SIM_COUNT_WIDTH)
  botCountText:SetJustifyH("CENTER")
  botCountText:SetText("0")
  frame.botCountText = botCountText

  local botPlus = makeButton(frame, "+", Layout.SIM_BOT_BUTTON)
  botPlus:SetPoint("LEFT", botCountText, "RIGHT", 4, 0)
  bindBotTooltip(botPlus)
  botPlus:SetScript("OnClick", function()
    if ns.SimulateUI then
      ns.SimulateUI.SetBotCount((ns.SimulateUI.BotCount() or 0) + 1)
      frame.botCountText:SetText(tostring(ns.SimulateUI.BotCount()))
    end
  end)
  frame.botPlus = botPlus

  local stopSimButton = makeButton(frame, "Stop sim", 80)
  stopSimButton:SetPoint("LEFT", cancelButton, "RIGHT", 6, 0)
  stopSimButton:SetScript("OnClick", function()
    if ns.SimulateUI and ns.SimulateUI.Stop then
      ns.SimulateUI.Stop()
    end
  end)
  frame.stopSimButton = stopSimButton

  local tabButton = makeButton(frame, "Put on tab", 100)
  tabButton:SetPoint("LEFT", cancelButton, "RIGHT", 6, 0)
  tabButton:SetScript("OnClick", function()
    local debts = Database.Debts and Database.Debts() or {}
    local open = ns.Debts and ns.Debts.OpenDebts and ns.Debts.OpenDebts(debts) or {}
    local debt = open[1]
    if debt and ns.Controller and ns.Controller.PutDebtOnTab then
      ns.Controller.PutDebtOnTab(debt.id)
    end
  end)
  tabButton:Hide()
  frame.tabButton = tabButton

  local footer = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  footer:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 16, Layout.BUTTON_BLOCK)
  footer:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -20, Layout.BUTTON_BLOCK)
  footer:SetHeight(Layout.FOOTER_HEIGHT)
  footer:SetJustifyH("LEFT")
  footer:SetJustifyV("MIDDLE")
  footer:SetWordWrap(true)
  frame.footer = footer

  local listBg = Compat.CreateBackdropFrame("Frame", nil, frame)
  local listBottom = Layout.BUTTON_BLOCK + Layout.FOOTER_HEIGHT + Layout.LIST_GAP
  listBg:SetPoint("TOPLEFT", listTitle, "BOTTOMLEFT", 0, -6)
  listBg:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -16, listBottom)
  Compat.ApplyBackdrop(listBg)
  frame.listBg = listBg

  local ok, err = pcall(createEntrantList, listBg)
  if not ok then
    Compat.Print("Could not create the entrant list scrollbar: " .. tostring(err))
  end

  createResizeGrip()

  local gear = CreateFrame("Button", nil, frame)
  Tabs.PlaceTitleButton(frame, gear)
  gear:SetNormalTexture("Interface\\Buttons\\UI-OptionsButton")
  gear:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
  gear:SetScript("OnClick", function()
    if ns.SettingsPanel and ns.SettingsPanel.Open then
      ns.SettingsPanel.Open()
    end
  end)
  gear:SetScript("OnEnter", function(self)
    if GameTooltip then
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      GameTooltip:SetText("Kurt Owes Me Gold settings")
      GameTooltip:Show()
    end
  end)
  gear:SetScript("OnLeave", function()
    if GameTooltip then
      GameTooltip:Hide()
    end
  end)
  frame.gearButton = gear

  if StatsTab and StatsTab.Create then
    StatsTab.Create(frame)
  end
  if KurtListTab and KurtListTab.Create then
    KurtListTab.Create(frame)
  end
  if ns.GamblerUI and ns.GamblerUI.CreatePanel then
    ns.GamblerUI.CreatePanel(frame)
  end

  UI.ApplySettings()
  UI.LayoutDealerControls()
  UI.SelectTab(Database.Settings().lastTab)
  UI.Refresh()
  return frame
end

local function setDealerShown(shown)
  if not frame then
    return
  end
  local widgets = {
    frame.portrait,
    frame.stateText,
    frame.wagerLabel,
    frame.wagerBox,
    frame.wagerLock,
    frame.goldSuffix,
    frame.forFunCheck,
    frame.forFunLabel,
    frame.forFunLock,
    frame.flavorCheck,
    frame.highLowButton,
    frame.deathrollButton,
    frame.listBg,
    frame.scrollBox,
    frame.scrollBar,
    frame.footer,
    frame.openButton,
    frame.startButton,
    frame.remindButton,
    frame.finishButton,
    frame.cancelButton,
    frame.tabButton,
    frame.simulateButton,
    frame.simViewButton,
    frame.botLabel,
    frame.botMinus,
    frame.botPlus,
    frame.botCountText,
    frame.stopSimButton,
  }
  for i = 1, #frame.channelButtons do
    widgets[#widgets + 1] = frame.channelButtons[i]
  end
  for i = 1, #widgets do
    if widgets[i] and widgets[i].SetShown then
      widgets[i]:SetShown(shown)
    end
  end
  if shown and frame.portrait then
    frame.portrait:SetShown(Database.Settings().showPortrait ~= false)
  end
  if shown and frame.wagerLock and ns.engine then
    frame.wagerLock:SetShown(Layout.WagerBoxLocked(ns.engine:GetState()))
  end
  if shown and frame.forFunLock and ns.engine then
    frame.forFunLock:SetShown(Layout.RoundOptionLocked(ns.engine:GetState()))
  end
  -- Font strings created next to the portrait and flavor checkbox stay with
  -- the dealer tab. They have no names, so hide them through their parents'
  -- shown state where possible and by region lookup below.
  if frame.dealerLabels then
    for i = 1, #frame.dealerLabels do
      frame.dealerLabels[i]:SetShown(shown)
    end
  end
end

local TAB_LABELS = {
  dealer = "Dealer",
  stats = "Stats",
  kurtlist = "Kurt List",
  gambler = "Gambler",
}

function UI.BuildTabs()
  if not frame then
    return
  end
  Tabs.CreateBar(frame)
  frame.tabs = frame.tabs or {}
  local order = Layout.TabOrder(Database.Settings().role)
  local byId = {}
  for i = 1, #frame.tabs do
    byId[frame.tabs[i].tabId] = frame.tabs[i]
  end
  local rebuilt = {}
  for i = 1, #order do
    local id = order[i]
    local tab = byId[id]
    if not tab then
      tab = Tabs.Create(frame.tabBar, "KurtStillOwesMeFrameTab" .. id, TAB_LABELS[id] or id, function()
        UI.SelectTab(id)
      end)
      tab.tabId = id
    end
    tab:SetID(i)
    rebuilt[i] = tab
  end
  frame.tabs = rebuilt
  UI.LayoutTabs()
end

function UI.ApplyRole()
  if not frame then
    return
  end
  UI.BuildTabs()
  UI.SelectTab(Layout.MainTab(Database.Settings().role))
end

function UI.GetFrame()
  return frame
end

function UI.LayoutTabs()
  if Tabs and Tabs.Layout then
    Tabs.Layout(frame)
  end
end

function UI.SelectTab(tab)
  if not frame then
    return
  end
  if Menus and Menus.CloseAll then
    Menus.CloseAll()
  end
  tab = Layout.NormalizeTab(tab)
  if ns.SimulateUI and ns.SimulateUI.IsActive and ns.SimulateUI.IsActive() and not ns.SimulateUI.holdTabEnd and ns.SimulateUI.EndSimulation then
    ns.SimulateUI.EndSimulation("quiet")
  end
  Database.Settings().lastTab = tab
  local dealer = tab == "dealer"
  setDealerShown(dealer)
  if StatsTab and StatsTab.SetShown then
    StatsTab.SetShown(frame, tab == "stats")
  end
  if KurtListTab and KurtListTab.SetShown then
    KurtListTab.SetShown(frame, tab == "kurtlist")
  end
  if ns.GamblerUI and ns.GamblerUI.SetPanelShown then
    ns.GamblerUI.SetPanelShown(tab == "gambler")
  end
  if Tabs and Tabs.Select then
    Tabs.Select(frame, tab)
  end
  UI.Refresh()
end

function UI.ShowEntrantMenu(anchor, entrantName)
  local menu = frame and frame.entrantMenu
  if not menu then
    menu = CreateFrame("Frame", "KSOMEntrantMenu", frame, BackdropTemplateMixin and "BackdropTemplate" or nil)
    menu:SetSize(230, 56)
    menu:SetFrameStrata("FULLSCREEN_DIALOG")
    if menu.SetBackdrop then
      menu:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Buttons\\WHITE8X8",
        edgeSize = 1,
      })
      menu:SetBackdropColor(0.05, 0.07, 0.06, 0.96)
      menu:SetBackdropBorderColor(0.18, 0.55, 0.32, 1)
    end
    local button = CreateFrame("Button", nil, menu, "UIPanelButtonTemplate")
    button:SetSize(210, 22)
    button:SetPoint("TOP", 0, -4)
    local banListName = "Kurt List"
    if ns.Settings and ns.Settings.BanListName then
      banListName = ns.Settings.BanListName(Database.Settings().banListName)
    end
    button:SetText("Add to " .. banListName)
    button:SetScript("OnClick", function()
      if menu.entrantName and ns.Controller and ns.Controller.KurtListAdd then
        ns.Controller.KurtListAdd(menu.entrantName, "Didn't pay")
      end
      if Menus and Menus.Close then
        Menus.Close(menu)
      else
        menu:Hide()
      end
    end)
    local bnetButton = CreateFrame("Button", nil, menu, "UIPanelButtonTemplate")
    bnetButton:SetSize(210, 22)
    bnetButton:SetPoint("TOP", button, "BOTTOM", 0, -4)
    bnetButton:SetText("Ban their whole Battle.net account")
    bnetButton:SetScript("OnClick", function()
      if menu.entrantName and ns.Controller and ns.Controller.KurtListBanFriendCharacter then
        ns.Controller.KurtListAdd(menu.entrantName, "Didn't pay")
        ns.Controller.KurtListBanFriendCharacter(menu.entrantName, "Didn't pay")
      end
      if Menus and Menus.Close then
        Menus.Close(menu)
      else
        menu:Hide()
      end
    end)
    bnetButton:SetScript("OnEnter", function(self)
      if GameTooltip then
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText("Only works for people on your Battle.net friends list.")
        GameTooltip:Show()
      end
    end)
    bnetButton:SetScript("OnLeave", function()
      if GameTooltip then
        GameTooltip:Hide()
      end
    end)
    menu.bnetButton = bnetButton
    menu:Hide()
    frame.entrantMenu = menu
  end
  menu.entrantName = entrantName
  local friend = ns.KurtList and ns.Controller and ns.KurtList.FindFriendForCharacter(ns.Controller.BattleNetFriends(), entrantName, ns.Controller.DealerRealm())
  if menu.bnetButton then
    menu.bnetButton:SetShown(friend ~= nil)
    menu:SetHeight(friend and 56 or 30)
  end
  if Menus and Menus.OpenOrToggle then
    Menus.OpenOrToggle(menu, anchor, frame, anchor)
  else
    menu:ClearAllPoints()
    menu:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, 0)
    menu:Show()
  end
end

function UI.ApplyWindowTitle()
  if not frame then
    return
  end
  local Settings = ns.Settings
  local title = "Kurt Owes Me Gold"
  if Settings and Settings.WindowTitle then
    title = Settings.WindowTitle(Database.Settings().casinoName)
  end
  if frame.TitleText then
    frame.TitleText:SetText(title)
  elseif frame.title then
    frame.title:SetText(title)
  end
end

function UI.RefreshPortrait()
  if not frame or not frame.portrait then
    return
  end
  Compat.SetPortrait(frame.portrait, Database.Settings())
  if ns.MinimapButton and ns.MinimapButton.UpdateIcon then
    ns.MinimapButton.UpdateIcon()
  end
end

function UI.ApplyScreenBounds()
  if not frame then
    return
  end
  applyResizeBounds()
  local maxWidth, maxHeight = screenMaxSize()
  local width, height = Layout.ClampSize(frame:GetWidth(), frame:GetHeight(), maxWidth, maxHeight)
  if width ~= frame:GetWidth() or height ~= frame:GetHeight() then
    frame:SetSize(width, height)
    Database.SaveSize(frame)
  end
end

function UI.ApplySettings()
  if not frame then
    return
  end
  local settings = Database.Settings()
  -- Update the subtitle before scale/bounds work so a later layout error
  -- cannot leave the old "Kurt · Undermine casino dealer" text on screen.
  UI.RefreshSubtitle()
  local scale = tonumber(settings.windowScale) or 1
  frame:SetScale(scale)
  UI.ApplyScreenBounds()
  frame:SetMovable(not settings.lockWindow)
  UI.ApplyWindowTitle()
  UI.RefreshPortrait()
  local dealerTab = Layout.NormalizeTab(settings.lastTab) == "dealer"
  if frame.portrait then
    frame.portrait:SetShown(dealerTab and settings.showPortrait ~= false)
  end
  UI.RefreshSubtitle()
  UI.RefreshPersona()
  if frame.resizeGrip then
    frame.resizeGrip:SetShown(not settings.lockWindow)
  end
  UI.LayoutTabs()
  if ns.Sizing and ns.Sizing.Register then
    ns.Sizing.Register(frame)
  end
  if ns.Sizing and ns.Sizing.Apply then
    ns.Sizing.Apply()
  end
end

function UI.ResetWindow()
  local Settings = ns.Settings
  local settings = Database.Settings()
  if Settings and Settings.ApplyWindowReset then
    Settings.ApplyWindowReset(settings)
  else
    settings.point = "CENTER"
    settings.relativePoint = "CENTER"
    settings.x = 0
    settings.y = 0
    settings.width = Layout.DEFAULT_WIDTH
    settings.height = Layout.DEFAULT_HEIGHT
    settings.windowScale = 1
  end
  if ns.SettingsPanel and ns.SettingsPanel.SyncSetting then
    ns.SettingsPanel.SyncSetting("windowScale")
  end
  if not frame then
    return
  end
  frame:SetScale(settings.windowScale or 1)
  applyResizeBounds()
  local maxWidth, maxHeight = screenMaxSize()
  local width, height = Layout.ClampSize(settings.width, settings.height, maxWidth, maxHeight)
  frame:SetSize(width, height)
  Database.RestorePosition(frame)
  UI.ApplySettings()
  UI.LayoutTabs()
  UI.Refresh()
end

function UI.Toggle()
  UI.Create()
  if frame:IsShown() then
    frame:Hide()
  else
    frame:Show()
    UI.ApplySettings()
    UI.SelectTab(Layout.MainTab(Database.Settings().role))
  end
end

function UI.Show()
  UI.Create()
  frame:Show()
  UI.ApplySettings()
  UI.SelectTab(Layout.MainTab(Database.Settings().role))
end

return UI
