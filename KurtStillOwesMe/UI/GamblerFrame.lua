local addonName, ns = ...
ns = ns or {}

local Compat = ns.Compat
local Database = ns.Database
local Engine = ns.Engine
local Layout = ns.Layout
local Gambler = ns.Gambler
local SettingsPanel = ns.SettingsPanel
local ListBox = ns.ListBox
local Tabs = ns.Tabs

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
  if ns.SimulateUI and ns.SimulateUI.IsActive and ns.SimulateUI.IsActive() and ns.SimulateUI.View and ns.SimulateUI.View() == "gambler" and ns.SimulateUI.GamblerSession then
    local simSession = ns.SimulateUI.GamblerSession()
    if simSession then
      return simSession
    end
  end
  ns.gamblerSession = ns.gamblerSession or Gambler.NewSession()
  return ns.gamblerSession
end

local gamblerTicker

local function stopGamblerCountdown()
  if gamblerTicker and gamblerTicker.Cancel then
    gamblerTicker:Cancel()
  end
  gamblerTicker = nil
end

local function syncGamblerCountdown()
  local current = session()
  if current.state ~= "entries" or not current.entryLeft then
    stopGamblerCountdown()
    return
  end
  if current.mode == "deathroll" and current.entrants and #current.entrants >= 2 then
    current.entryLeft = nil
    stopGamblerCountdown()
    return
  end
  if gamblerTicker or not (C_Timer and C_Timer.NewTicker) then
    return
  end
  gamblerTicker = C_Timer.NewTicker(1, function()
    local live = session()
    if live.state ~= "entries" or not live.entryLeft then
      stopGamblerCountdown()
      GamblerUI.Refresh()
      return
    end
    if live.mode == "deathroll" and live.entrants and #live.entrants >= 2 then
      live.entryLeft = nil
      stopGamblerCountdown()
      GamblerUI.Refresh()
      return
    end
    live.entryLeft = live.entryLeft - 1
    if live.entryLeft <= 0 then
      live.entryLeft = nil
      stopGamblerCountdown()
    end
    GamblerUI.Refresh()
  end)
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
  if Tabs and Tabs.Layout then
    Tabs.Layout(frame)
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

local function setRollReady(button, enabled)
  if not button then
    return
  end
  local current = GamblerUI.CurrentRollSession and GamblerUI.CurrentRollSession() or session()
  local rolling = current.state == "rolling" or current.state == "tie"
  if current.simulation and current.active then
    rolling = true
  end
  local throttle = ns.throttle
  local cooling = throttle and not throttle:Ready("gamblerRoll")
  local ready = enabled and not cooling
  local range = Gambler.RollRange(current)
  if ns.DiceButton and ns.DiceButton.SetReady then
    ns.DiceButton.SetReady(button, rolling, ready, range)
    return
  end
  button:SetShown(rolling)
  if ready then
    button:Enable()
  else
    button:Disable()
  end
end

local function tableLines()
  local current = session()
  local lines = {}
  if not current.active and current.state ~= "complete" and current.state ~= "cancelled" then
    lines[#lines + 1] = "Waiting for a dealer to open a table."
    return lines
  end
  if current.simulation then
    lines[#lines + 1] = "SIMULATION"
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
    local dealerName = current.dealerName
    local Settings = ns.Settings
    if (not dealerName or dealerName == "") and Settings and Settings.DealerName then
      dealerName = Settings.DealerName(settings().dealerName)
    end
    dealerName = dealerName or "Kurt"
    local listName = "Kurt List"
    if Settings and Settings.BanListName then
      listName = Settings.BanListName(settings().banListName)
    end
    lines[#lines + 1] = dealerName .. " says you're on the " .. listName .. ". Pay up first, pal."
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

local GAMBLER_STAT_COLUMNS = {
  { key = "type", label = "Type", width = 90, minWidth = 70, align = "LEFT" },
  { key = "games", label = "Games", width = 52, minWidth = 40, align = "RIGHT" },
  { key = "wins", label = "Wins", width = 48, minWidth = 36, align = "RIGHT" },
  { key = "losses", label = "Losses", width = 52, minWidth = 40, align = "RIGHT" },
  { key = "won", label = "Won", width = 64, minWidth = 44, align = "RIGHT" },
  { key = "lost", label = "Lost", width = 64, minWidth = 44, align = "RIGHT" },
  { key = "net", label = "Net", width = 64, minWidth = 44, align = "RIGHT" },
}

local function statsLines()
  return { "Your gambler record. This does not change the dealer's ledger." }
end

local function gamblerStatRows()
  local stats = Database.Get().gamblerStats
  local filters = {
    { key = "all", label = "All" },
    { key = "highlow", label = "High-Low" },
    { key = "fun", label = "For Fun" },
    { key = "deathroll", label = "Deathroll" },
    { key = "practice", label = "Practice" },
  }
  local rows = {}
  for i = 1, #filters do
    local summary = Gambler.Summary(stats, filters[i].key)
    rows[i] = {
      type = filters[i].label,
      games = tostring(summary.games or 0),
      wins = tostring(summary.wins or 0),
      losses = tostring(summary.losses or 0),
      won = formatGold(summary.goldWon),
      lost = formatGold(summary.goldLost),
      net = formatGold(summary.net),
      tooltip = string.format(
        "%s\n%d games, %d wins, %d losses\nWon %s  Lost %s  Net %s",
        filters[i].label,
        summary.games or 0,
        summary.wins or 0,
        summary.losses or 0,
        formatGold(summary.goldWon),
        formatGold(summary.goldLost),
        formatGold(summary.net)
      ),
    }
  end
  return rows
end

local function initGamblerStatRow(row, data)
  row:SetHeight(Layout.ROW_HEIGHT)
  if ListBox and ListBox.PaintRow then
    ListBox.PaintRow(row, data.index)
  end
  if not row.cells then
    row.cells = {}
    local previous
    for i = 1, #GAMBLER_STAT_COLUMNS do
      local cell = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
      cell:SetWordWrap(false)
      if cell.SetMaxLines then
        cell:SetMaxLines(1)
      end
      if i == 1 then
        cell:SetPoint("LEFT", 4, 0)
      else
        cell:SetPoint("LEFT", previous, "RIGHT", 4, 0)
      end
      row.cells[i] = cell
      previous = cell
    end
  end
  local columns = data.columns or GAMBLER_STAT_COLUMNS
  for i = 1, #row.cells do
    local cell = row.cells[i]
    local column = columns[i]
    if column then
      cell:SetWidth(column.width)
      cell:SetJustifyH(column.align or "LEFT")
      cell:SetWordWrap(false)
      if cell.SetMaxLines then
        cell:SetMaxLines(1)
      end
      cell:SetText(data[column.key] or "")
      cell:Show()
    else
      cell:Hide()
    end
  end
  row.tooltip = data.tooltip
  row:EnableMouse(true)
  row:SetScript("OnEnter", function(self)
    if self.tooltip and GameTooltip then
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      GameTooltip:SetText(self.tooltip, 1, 1, 1, true)
      GameTooltip:Show()
    end
  end)
  row:SetScript("OnLeave", function()
    if GameTooltip then
      GameTooltip:Hide()
    end
  end)
end

function GamblerUI.RefreshStatsList()
  if not frame or not frame.statsPanel then
    return
  end
  local panel = frame.statsPanel
  local columns = GAMBLER_STAT_COLUMNS
  local width = 0
  if panel.header and panel.header.GetWidth then
    width = (panel.header:GetWidth() or 0) - 8 - (#columns - 1) * 4
  end
  if Layout.ScaleColumns then
    columns = Layout.ScaleColumns(GAMBLER_STAT_COLUMNS, width)
  end
  for i = 1, #panel.headerButtons do
    panel.headerButtons[i]:Hide()
  end
  local previous
  for i = 1, #columns do
    local column = columns[i]
    local button = panel.headerButtons[i]
    if not button then
      button = ListBox and ListBox.MakeHeaderButton and ListBox.MakeHeaderButton(panel.header, column) or CreateFrame("Button", nil, panel.header)
      if not button.label then
        button:SetSize(column.width, 18)
        local label = button:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        label:SetAllPoints()
        button.label = label
      end
      panel.headerButtons[i] = button
    end
    button:SetSize(column.width, 18)
    button:ClearAllPoints()
    if i == 1 then
      button:SetPoint("LEFT", panel.header, "LEFT", 4, 0)
    else
      button:SetPoint("LEFT", previous, "RIGHT", 4, 0)
    end
    button.label:SetWordWrap(false)
    if button.label.SetMaxLines then
      button.label:SetMaxLines(1)
    end
    button.label:SetJustifyH(column.align or "LEFT")
    button.label:SetText(column.label)
    button:Show()
    previous = button
  end
  local nickname = settings().gamblerNickname
  if panel.statsHint then
    local hint = "Your gambler record. This does not change the dealer's ledger."
    if nickname and nickname ~= "" then
      hint = nickname .. " · " .. hint
    end
    panel.statsHint:SetText(hint)
  end
  local rows = gamblerStatRows()
  for i = 1, #rows do
    rows[i].columns = columns
    rows[i].index = i
  end
  if panel.scrollBox and ListBox and ListBox.SetData then
    ListBox.SetData(panel.scrollBox, rows)
  end
end

local refreshPanel

function GamblerUI.Refresh()
  if not frame then
    if refreshPanel then
      refreshPanel()
    end
    if ns.WagerPopup and ns.WagerPopup.Refresh then
      ns.WagerPopup.Refresh()
    end
    if ns.LootRollPopup and ns.LootRollPopup.Refresh then
      ns.LootRollPopup.Refresh()
    end
    return
  end
  syncGamblerCountdown()
  local current = session()
  local title = current.casinoName or settings().casinoName or "Kurt Owes Me Gold"
  if frame.TitleText then
    frame.TitleText:SetText(title)
  end
  if frame.portrait then
    Compat.SetPortrait(frame.portrait, settings())
  end
  if frame.subtitle then
    local Settings = ns.Settings
    local dealerName = current.dealerName or (Settings and Settings.DealerName and Settings.DealerName(settings().dealerName)) or "Kurt"
    local dealerTitle = current.dealerTitle or (Settings and Settings.DealerTitle and Settings.DealerTitle(settings().dealerTitle)) or "Undermine casino dealer"
    local subtitleText = dealerName .. "  ·  " .. dealerTitle
    if Settings and Settings.DealerSubtitle then
      subtitleText = Settings.DealerSubtitle({ dealerName = dealerName, dealerTitle = dealerTitle })
    end
    frame.subtitle:SetText(subtitleText)
    frame.subtitle:SetWordWrap(false)
    if frame.subtitle.SetMaxLines then
      frame.subtitle:SetMaxLines(1)
    end
    local function consider(region)
      if not region or region == frame.subtitle or not region.GetObjectType then
        return
      end
      if region:GetObjectType() ~= "FontString" or not region.GetText then
        return
      end
      local text = region:GetText() or ""
      if text == subtitleText or (Settings and Settings.IsDuplicateSubtitle and Settings.IsDuplicateSubtitle(text, { dealerName = dealerName, dealerTitle = dealerTitle })) then
        region:SetText("")
        region:Hide()
      end
    end
    local function scan(owner, depth)
      if not owner or depth > 4 then
        return
      end
      if owner.GetRegions then
        local regions = { owner:GetRegions() }
        for i = 1, #regions do
          consider(regions[i])
        end
      end
      if owner.GetChildren then
        local children = { owner:GetChildren() }
        for i = 1, #children do
          scan(children[i], depth + 1)
        end
      end
    end
    scan(frame, 0)
    if frame.TitleText then
      consider(frame.TitleText)
    end
  end
  if frame.stateText then
    if current.state == "entries" then
      local label = "Entries are open"
      local EntryTimer = ns.EntryTimer
      if current.entryLeft and EntryTimer and EntryTimer.StatusText then
        label = EntryTimer.StatusText(label, current.entryLeft)
      end
      frame.stateText:SetText(label)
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
  if frame.bodyScroll then
    frame.bodyScroll:SetShown(tab ~= "stats")
  end
  if frame.statsPanel then
    frame.statsPanel:SetShown(tab == "stats")
  end
  if tab == "stats" then
    GamblerUI.RefreshStatsList()
  else
    local lines = tableLines()
    if frame.body then
      frame.body:SetText(table.concat(lines, "\n"))
      if frame.bodyChild and frame.bodyScroll then
        local width = frame.bodyScroll:GetWidth() or 1
        local height = math.max(frame.body:GetStringHeight() or 1, frame.bodyScroll:GetHeight() or 1)
        frame.bodyChild:SetSize(width, height)
      end
    end
  end
  local buttons = Gambler.Buttons(current, playerName())
  local rollButtons = Gambler.Buttons(GamblerUI.CurrentRollSession(), playerName())
  setButtonReady(frame.joinButton, buttons.join, "gamblerJoin")
  setButtonReady(frame.optOutButton, buttons.optOut, "gamblerOptOut")
  setRollReady(frame.rollButton, rollButtons.roll)
  if frame.exportButton then
    frame.exportButton:SetShown(tab == "stats")
  end
  if frame.resetButton then
    frame.resetButton:SetShown(tab ~= "stats")
  end
  if Tabs and Tabs.Select then
    Tabs.Select(frame, tab)
  end
  refreshPanel()
  if ns.WagerPopup and ns.WagerPopup.Refresh then
    ns.WagerPopup.Refresh()
  end
end

function GamblerUI.SelectTab(tab)
  if not frame then
    return
  end
  if ns.Menus and ns.Menus.CloseAll then
    ns.Menus.CloseAll()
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

function GamblerUI.CurrentRollSession()
  if ns.SimulateUI and ns.SimulateUI.IsActive and ns.SimulateUI.IsActive() and ns.SimulateUI.View and ns.SimulateUI.View() == "gambler" and ns.SimulateUI.GamblerSession then
    return ns.SimulateUI.GamblerSession()
  end
  if ns.SimulateUI and ns.SimulateUI.IsActive and ns.SimulateUI.IsActive() and ns.SimulateUI.Engine then
    return Gambler.SessionFromDealer(ns.SimulateUI.Engine():GetSnapshot())
  end
  if Gambler.IsDealing and Gambler.IsDealing(ns.engine) and ns.engine.GetSnapshot then
    return Gambler.SessionFromDealer(ns.engine:GetSnapshot())
  end
  return session()
end

function GamblerUI.CanRollNow()
  local current = GamblerUI.CurrentRollSession()
  local me = playerName()
  return Gambler.CanRoll(current, me)
end

local function doRoll()
  local canRoll, range = GamblerUI.CanRollNow()
  local throttle = ns.throttle
  if throttle and not throttle:Ready("gamblerRoll") then
    Compat.Print("Wait a moment before sending that again.")
    return
  end
  if not canRoll or not range then
    return
  end
  if ns.SimulateUI and ns.SimulateUI.IsActive and ns.SimulateUI.IsActive() then
    ns.SimulateUI.PlayerRoll()
    if ns.LootRollPopup and ns.LootRollPopup.OnLocalRoll then
      ns.LootRollPopup.OnLocalRoll(67)
    end
    GamblerUI.Refresh()
    return
  end
  if ns.LootRollPopup and ns.LootRollPopup.OnRealRollStarted then
    ns.LootRollPopup.OnRealRollStarted(range)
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
  if ns.WagerPopup and ns.WagerPopup.Refresh then
    ns.WagerPopup.Refresh()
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
    if frame.selectedTab == "stats" then
      GamblerUI.RefreshStatsList()
    end
    if ns.Menus and ns.Menus.CloseAll then
      ns.Menus.CloseAll()
    end
  end)
  frame:SetScript("OnHide", function()
    savePosition()
    if ns.Menus and ns.Menus.CloseAll then
      ns.Menus.CloseAll()
    end
  end)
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
    layoutTabs()
  end)
  frame.resizeGrip = grip

  Tabs.CreateBar(frame)
  frame.tabs = {}

  local function makeTab(id, text, index)
    local tab = Tabs.Create(frame.tabBar, "KurtOwesMeGoldGamblerFrameTab" .. index, text, function()
      GamblerUI.SelectTab(id)
    end)
    tab:SetID(index)
    tab.tabId = id
    frame.tabs[index] = tab
  end
  makeTab("table", "Table", 1)
  makeTab("stats", "My Stats", 2)
  frame.selectedTab = settings().gamblerLastTab == "stats" and "stats" or "table"
  layoutTabs()

  local portrait = frame:CreateTexture(nil, "ARTWORK")
  portrait:SetSize(48, 48)
  Tabs.PlaceBelowBar(portrait, frame)
  frame.portrait = portrait

  local subtitle = frame.subtitle or _G.KurtOwesMeGoldGamblerSubtitle
  if not subtitle then
    subtitle = frame:CreateFontString("KurtOwesMeGoldGamblerSubtitle", "OVERLAY", "GameFontHighlightSmall")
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
  local Settings = ns.Settings
  if Settings and Settings.DealerSubtitle then
    subtitle:SetText(Settings.DealerSubtitle(settings()))
  end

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

  local statsPanel = CreateFrame("Frame", nil, frame)
  statsPanel:SetPoint("TOPLEFT", portrait, "BOTTOMLEFT", 0, -12)
  statsPanel:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -16, 48)
  statsPanel:Hide()
  frame.statsPanel = statsPanel
  local statsHint = statsPanel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  statsHint:SetPoint("TOPLEFT", 0, 0)
  statsHint:SetText("Your gambler record. This does not change the dealer's ledger.")
  statsPanel.statsHint = statsHint
  local statsHeader = CreateFrame("Frame", nil, statsPanel)
  statsHeader:SetPoint("TOPLEFT", statsHint, "BOTTOMLEFT", 0, -8)
  statsHeader:SetPoint("RIGHT", statsPanel, "RIGHT", -Layout.SCROLLBAR_GUTTER, 0)
  statsHeader:SetHeight(18)
  statsPanel.header = statsHeader
  statsPanel.headerButtons = {}
  local statsBg = ListBox and ListBox.CreateContainer and ListBox.CreateContainer(statsPanel) or Compat.CreateBackdropFrame("Frame", nil, statsPanel)
  statsBg:SetPoint("TOPLEFT", statsHeader, "BOTTOMLEFT", 0, -4)
  statsBg:SetPoint("BOTTOMRIGHT", statsPanel, "BOTTOMRIGHT", 0, 0)
  if not ListBox or not ListBox.CreateContainer then
    Compat.ApplyBackdrop(statsBg)
  end
  statsPanel.listBg = statsBg
  local statsOk = pcall(function()
    if ListBox and ListBox.CreateScroll then
      statsPanel.scrollBox = ListBox.CreateScroll(statsBg, initGamblerStatRow)
    end
  end)
  if not statsOk then
    statsPanel.scrollBox = nil
  end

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

  local rollButton = ns.DiceButton.Create(frame, doRoll)
  rollButton:SetPoint("LEFT", optOutButton, "RIGHT", 10, 8)
  frame.rollButton = rollButton

  local resetButton = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
  resetButton:SetSize(110, 22)
  resetButton:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -24, 16)
  resetButton:SetText("Reset window")
  resetButton:SetScript("OnClick", function()
    GamblerUI.ResetWindow()
  end)
  frame.resetButton = resetButton

  local exportButton = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
  exportButton:SetSize(80, 22)
  exportButton:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 16, 16)
  exportButton:SetText("Export")
  exportButton:SetScript("OnClick", function()
    if ns.ExportFrame and ns.ExportFrame.Open then
      ns.ExportFrame.Open("gambler")
    end
  end)
  exportButton:Hide()
  frame.exportButton = exportButton

  local gear = CreateFrame("Button", nil, frame)
  Tabs.PlaceTitleButton(frame, gear)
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

function GamblerUI.IsShown()
  return frame and frame.IsShown and frame:IsShown() and true or false
end

function GamblerUI.Show()
  if settings().gamblerMode == false then
    Compat.Print("Gambler mode is off. Turn it on in settings or type /ksom gambler.")
    return
  end
  -- The Gambler tab lives in the main window. /ksom gambler opens that tab.
  if ns.UI and ns.UI.Show then
    ns.UI.Show()
    if ns.UI.SelectTab then
      ns.UI.SelectTab("gambler")
    end
  end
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
  if current.simulation or current.state ~= "complete" or current.statsRecorded then
    return
  end
  local db = Database.Get()
  local recorded
  db.gamblerStats, recorded = Gambler.ApplyPersonalResult(db.gamblerStats, current, playerName())
  if ns.WinnerPopup and ns.WinnerPopup.MaybeShow and current.result then
    local watching = ns.wagerPopupWasOpen
    local inRound = recorded or (ns.PlayerRecord and ns.PlayerRecord.DealerPlayed(current.result, playerName()))
    if inRound or watching then
      ns.WinnerPopup.MaybeShow(current.result, watching)
    end
    ns.wagerPopupWasOpen = false
  end
  if recorded and Gambler.HistoryEntry then
    local stamp = {
      time = time and time() or (os and os.time and os.time()),
    }
    if date and stamp.time then
      stamp.date = date("%Y-%m-%d %H:%M:%S", stamp.time)
    end
    db.gamblerHistory = Gambler.AppendHistory(db.gamblerHistory or {}, Gambler.HistoryEntry(current, playerName(), stamp))
  end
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
  if ns.SimulateUI and ns.SimulateUI.IsActive and ns.SimulateUI.IsActive() then
    return
  end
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
    -- A real dealer who is also this player is ignored. A simulation uses a
    -- fake dealer name, and a sim source flag skips this check if it is set.
    if not (parsed.simulation) and me and name and Engine.ShortNameKey(me) == Engine.ShortNameKey(name) then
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

function GamblerUI.Join()
  if ns.SimulateUI and ns.SimulateUI.IsActive and ns.SimulateUI.IsActive() then
    if ns.SimulateUI.PlayerJoin then
      ns.SimulateUI.PlayerJoin()
    end
    return
  end
  sendChannelMessage("1", "gamblerJoin")
end

function GamblerUI.OptOut()
  if ns.SimulateUI and ns.SimulateUI.IsActive and ns.SimulateUI.IsActive() then
    if ns.SimulateUI.PlayerLeave then
      ns.SimulateUI.PlayerLeave()
    end
    return
  end
  sendChannelMessage("-1", "gamblerOptOut")
end

function GamblerUI.Roll()
  doRoll()
end

local panel

function GamblerUI.CreatePanel(host)
  if panel or not host then
    return panel
  end
  panel = CreateFrame("Frame", nil, host)
  if ns.Tabs and ns.Tabs.PlaceBelowBar then
    ns.Tabs.PlaceBelowBar(panel, host)
  else
    panel:SetPoint("TOPLEFT", host, "TOPLEFT", 12, -Layout.CONTENT_TOP)
  end
  panel:SetPoint("BOTTOMRIGHT", host, "BOTTOMRIGHT", -12, 12)
  panel:Hide()

  local stateText = panel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  stateText:SetPoint("TOPLEFT", 0, 0)
  panel.stateText = stateText

  local body = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  body:SetPoint("TOPLEFT", stateText, "BOTTOMLEFT", 0, -8)
  body:SetPoint("RIGHT", panel, "RIGHT", 0, 0)
  body:SetJustifyH("LEFT")
  body:SetJustifyV("TOP")
  panel.body = body

  local statsButton = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
  statsButton:SetSize(80, 22)
  statsButton:SetPoint("TOPRIGHT", panel, "TOPRIGHT", 0, 0)
  statsButton:SetText("My Stats")
  statsButton:SetScript("OnClick", function()
    panel.showStats = not panel.showStats
    GamblerUI.Refresh()
  end)
  panel.statsButton = statsButton

  local joinButton = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
  joinButton:SetSize(90, 22)
  joinButton:SetPoint("BOTTOMLEFT", panel, "BOTTOMLEFT", 0, 0)
  joinButton:SetText("Join")
  joinButton:SetScript("OnClick", function()
    GamblerUI.Join()
  end)
  panel.joinButton = joinButton

  local optOutButton = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
  optOutButton:SetSize(90, 22)
  optOutButton:SetPoint("LEFT", joinButton, "RIGHT", 8, 0)
  optOutButton:SetText("Opt out")
  optOutButton:SetScript("OnClick", function()
    GamblerUI.OptOut()
  end)
  panel.optOutButton = optOutButton

  local rollButton = ns.DiceButton.Create(panel, function()
    GamblerUI.Roll()
  end)
  rollButton:SetPoint("LEFT", optOutButton, "RIGHT", 10, 8)
  panel.rollButton = rollButton

  host.gamblerPanel = panel
  return panel
end

function GamblerUI.SetPanelShown(shown)
  if panel then
    panel:SetShown(shown and true or false)
  end
end

function refreshPanel()
  if not panel then
    return
  end
  local current = session()
  local label = "No game in progress"
  if current.state == "entries" then
    label = "Entries are open"
  elseif current.state == "rolling" or current.state == "tie" then
    label = "Rolls are open"
  elseif current.state == "complete" then
    label = "Round complete"
  elseif current.state == "cancelled" then
    label = "Round cancelled"
  end
  panel.stateText:SetText(label)
  local nickname = Database.Settings().gamblerNickname
  local TabLedger = ns.TabLedger
  local owed = 0
  if TabLedger and UnitName then
    owed = TabLedger.Owed(Database.Get().tabLedger, UnitName("player"), ns.Controller and ns.Controller.DealerRealm and ns.Controller.DealerRealm())
  end
  local header = "Your gambler record."
  if nickname and nickname ~= "" then
    header = nickname .. " · " .. header
  end
  if owed > 0 then
    header = header .. " Tab owed: " .. tostring(owed) .. "g"
  end
  if panel.showStats then
    local rows = gamblerStatRows()
    local lines = { header }
    for i = 1, math.min(#rows, 12) do
      local row = rows[i]
      lines[#lines + 1] = tostring(row.typeLabel or row.kind or "Round") .. "  " .. tostring(row.outcome or "")
    end
    panel.body:SetText(table.concat(lines, "\n"))
  else
    panel.body:SetText(table.concat(tableLines(), "\n"))
  end
  local buttons = Gambler.Buttons(current, playerName())
  local rollButtons = Gambler.Buttons(GamblerUI.CurrentRollSession(), playerName())
  setButtonReady(panel.joinButton, buttons.join, "gamblerJoin")
  setButtonReady(panel.optOutButton, buttons.optOut, "gamblerOptOut")
  setRollReady(panel.rollButton, rollButtons.roll)
  if ns.LootRollPopup and ns.LootRollPopup.Refresh then
    ns.LootRollPopup.Refresh()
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
