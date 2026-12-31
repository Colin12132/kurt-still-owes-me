local addonName, ns = ...
ns = ns or {}

local Database = ns.Database
local Engine = ns.Engine
local Layout = ns.Layout
local Stats = ns.Stats
local Debts = ns.Debts
local Compat = ns.Compat
local Menus = ns.Menus

local StatsTab = {}
ns.StatsTab = StatsTab

local PLAYER_COLUMNS = {
  { key = "name", label = "Player", width = 92, minWidth = 72, align = "LEFT" },
  { key = "wins", label = "W", width = 28, minWidth = 22, align = "RIGHT" },
  { key = "losses", label = "L", width = 28, minWidth = 22, align = "RIGHT" },
  { key = "games", label = "G", width = 28, minWidth = 22, align = "RIGHT" },
  { key = "net", label = "Net", width = 56, minWidth = 44, align = "RIGHT" },
  { key = "owed", label = "Owed", width = 52, minWidth = 40, align = "RIGHT" },
  { key = "paid", label = "Paid", width = 52, minWidth = 40, align = "RIGHT" },
  { key = "biggestWin", label = "Best", width = 52, minWidth = 40, align = "RIGHT" },
  { key = "funWins", label = "Fun", width = 44, minWidth = 36, align = "RIGHT" },
  { key = "deathWins", label = "DR", width = 40, minWidth = 32, align = "RIGHT" },
}

local DEBT_COLUMNS = {
  { key = "id", label = "Id", width = 64, minWidth = 52, align = "LEFT" },
  { key = "loser", label = "Loser", width = 96, minWidth = 72, align = "LEFT" },
  { key = "winner", label = "Winner", width = 96, minWidth = 72, align = "LEFT" },
  { key = "owed", label = "Owed", width = 56, minWidth = 44, align = "RIGHT" },
  { key = "paid", label = "Paid", width = 52, minWidth = 40, align = "RIGHT" },
  { key = "status", label = "Status", width = 84, minWidth = 64, align = "LEFT" },
}

local HISTORY_COLUMNS = {
  { key = "date", label = "Date", width = 118, minWidth = 78, align = "LEFT" },
  { key = "kind", label = "Type", width = 118, minWidth = 72, align = "LEFT" },
  { key = "wager", label = "Roll", width = 64, minWidth = 36, align = "RIGHT" },
  { key = "winner", label = "Winner", width = 90, minWidth = 64, align = "LEFT" },
  { key = "loser", label = "Loser", width = 90, minWidth = 64, align = "LEFT" },
  { key = "amount", label = "Gold", width = 64, minWidth = 44, align = "RIGHT" },
}

local sortState = {
  view = "players",
  playerKey = "net",
  playerDesc = true,
  historyKey = "time",
  historyDesc = true,
}

local function goldText(amount)
  amount = tonumber(amount) or 0
  if amount > 0 then
    return "+" .. Engine.FormatGold(amount)
  end
  return Engine.FormatGold(amount)
end

local function playerCell(row, key)
  if key == "name" then
    return row.name or ""
  end
  if key == "net" then
    return goldText(row.net)
  end
  if key == "biggestWin" then
    if (row.biggestWin or 0) > 0 then
      return Engine.FormatGold(row.biggestWin)
    end
    if row.legacy then
      return "—"
    end
    return "0"
  end
  if key == "funWins" then
    return tostring(row.funWins or 0) .. "/" .. tostring(row.funLosses or 0)
  end
  if key == "deathWins" then
    return tostring(row.deathWins or 0) .. "/" .. tostring(row.deathLosses or 0)
  end
  if key == "owed" or key == "paid" then
    return Engine.FormatGold(row[key] or 0)
  end
  if row.legacy and (key == "wins" or key == "losses" or key == "games") then
    return "—"
  end
  return tostring(row[key] or 0)
end

local function historyCell(entry, key, columnWidth)
  if key == "date" then
    return Layout.DisplayDate(entry.date or "", columnWidth)
  end
  if key == "kind" then
    return Stats.HistoryLabel(entry)
  end
  if key == "wager" then
    return Layout.DisplayRoll(entry.wager or 0, columnWidth)
  end
  if key == "winner" then
    return entry.winner or entry.player or "—"
  end
  if key == "loser" then
    if entry.practice or entry.push then
      return "—"
    end
    return entry.loser or "—"
  end
  if key == "amount" then
    if entry.practice or entry.forFun or entry.push then
      return "—"
    end
    return Engine.FormatGold(entry.amount or 0)
  end
  return ""
end

local function columnsForView()
  if sortState.view == "history" then
    return HISTORY_COLUMNS
  end
  if sortState.view == "debts" then
    return DEBT_COLUMNS
  end
  return PLAYER_COLUMNS
end

local function debtCell(debt, key)
  if key == "id" then
    return debt.id or ""
  end
  if key == "loser" then
    return debt.loser or ""
  end
  if key == "winner" then
    return debt.winner or ""
  end
  if key == "owed" then
    return Engine.FormatGold(Debts and Debts.Remaining(debt) or 0)
  end
  if key == "paid" then
    return Engine.FormatGold(debt.paid or 0)
  end
  if key == "status" then
    local status = debt.status or ""
    if debt.dealerOverride then
      status = status .. " *"
    end
    if debt.pendingMail then
      status = status .. " mail"
    end
    return status
  end
  return ""
end

local function initStatsRow(row, data)
  row:SetHeight(Layout.ROW_HEIGHT)
  if not row.cells then
    row.cells = {}
    local previous
    for i = 1, 10 do
      local cell = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
      cell:SetJustifyH("LEFT")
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
  local columns = data.columns or PLAYER_COLUMNS
  for i = 1, #row.cells do
    local cell = row.cells[i]
    local column = columns[i]
    if column then
      cell:SetWidth(column.width)
      cell:SetJustifyH(column.align or (i == 1 and "LEFT" or "RIGHT"))
      cell:SetWordWrap(false)
      if cell.SetMaxLines then
        cell:SetMaxLines(1)
      end
      cell:SetText(data.cells and data.cells[i] or "")
      cell:Show()
    else
      cell:SetText("")
      cell:Hide()
    end
  end
  row.playerName = data.playerName
  row.net = data.net
  row.debtId = data.debtId
  row.debtLoser = data.debtLoser
  row:EnableMouse(true)
  row.tooltip = data.tooltip
  row:SetScript("OnEnter", function(self)
    if not self.tooltip or not GameTooltip then
      return
    end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(self.tooltip, 1, 1, 1, true)
    GameTooltip:Show()
  end)
  row:SetScript("OnLeave", function()
    if GameTooltip then
      GameTooltip:Hide()
    end
  end)
  row:SetScript("OnMouseUp", function(self, button)
    if button ~= "RightButton" or not ns.Controller then
      return
    end
    if self.debtId then
      StatsTab.ShowDebtMenu(self, self.debtId, self.debtLoser)
      return
    end
    if self.playerName and (tonumber(self.net) or 0) < 0 then
      ns.Controller.KurtListAdd(self.playerName, "Didn't pay")
    end
  end)
  if data.practice then
    for i = 1, #row.cells do
      row.cells[i]:SetTextColor(0.7, 0.7, 0.7)
    end
  elseif data.forFun then
    for i = 1, #row.cells do
      row.cells[i]:SetTextColor(0.75, 0.85, 1)
    end
  else
    for i = 1, #row.cells do
      row.cells[i]:SetTextColor(0.9, 0.9, 0.9)
    end
  end
end

local function createScrollList(parent)
  local scrollBox = CreateFrame("Frame", nil, parent, "WowScrollBoxList")
  scrollBox:SetPoint("TOPLEFT", parent, "TOPLEFT", Layout.LIST_PADDING, -Layout.LIST_PADDING)
  scrollBox:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -Layout.SCROLLBAR_GUTTER, Layout.LIST_PADDING)

  local scrollBar = CreateFrame("EventFrame", nil, parent, "MinimalScrollBar")
  scrollBar:SetPoint("TOPLEFT", scrollBox, "TOPRIGHT", 4, 0)
  scrollBar:SetPoint("BOTTOMLEFT", scrollBox, "BOTTOMRIGHT", 4, 0)

  local scrollView = CreateScrollBoxListLinearView()
  scrollView:SetElementExtent(Layout.ROW_HEIGHT)
  scrollView:SetElementInitializer("Frame", initStatsRow)
  ScrollUtil.InitScrollBoxListWithScrollBar(scrollBox, scrollBar, scrollView)
  return scrollBox, scrollBar, scrollView
end

local function makeHeaderButton(parent, column, onClick)
  local button = CreateFrame("Button", nil, parent)
  button:SetSize(column.width, 18)
  button:SetScript("OnClick", onClick)
  local label = button:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  label:SetAllPoints()
  label:SetWordWrap(false)
  if label.SetMaxLines then
    label:SetMaxLines(1)
  end
  local leftAligned = column.align == "LEFT" or column.key == "name" or column.key == "date" or column.key == "kind" or column.key == "winner" or column.key == "loser" or column.key == "id" or column.key == "status"
  label:SetJustifyH(column.align or (leftAligned and "LEFT" or "RIGHT"))
  button.label = label
  button.columnKey = column.key
  return button
end

function StatsTab.ShowDebtMenu(anchor, debtId, loser)
  local menu = StatsTab.debtMenu
  if not menu then
    local owner = ns.UI and ns.UI.GetFrame and ns.UI.GetFrame() or UIParent
    menu = CreateFrame("Frame", "KSOMDebtMenu", owner, BackdropTemplateMixin and "BackdropTemplate" or nil)
    menu:SetSize(160, 168)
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
    local labels = {
      { text = "Mark paid", action = "paid" },
      { text = "Mark unpaid", action = "unpaid" },
      { text = "Forgive", action = "forgiven" },
      { text = "They paid me", action = "confirm" },
      { text = "Never auto-ban", action = "never" },
      { text = "Add to ban list", action = "ban" },
    }
    menu.buttons = {}
    for i = 1, #labels do
      local button = CreateFrame("Button", nil, menu, "UIPanelButtonTemplate")
      button:SetSize(148, 22)
      button:SetPoint("TOP", 0, -6 - (i - 1) * 26)
      button:SetText(labels[i].text)
      button.action = labels[i].action
      button:SetScript("OnClick", function(self)
        local controller = ns.Controller
        if not controller then
          if Menus and Menus.Close then
            Menus.Close(menu)
          else
            menu:Hide()
          end
          return
        end
        if self.action == "paid" then
          controller.SetDebtStatus(menu.debtId, Debts.STATUS.PAID)
        elseif self.action == "unpaid" then
          controller.SetDebtStatus(menu.debtId, Debts.STATUS.UNPAID)
        elseif self.action == "forgiven" then
          controller.SetDebtStatus(menu.debtId, Debts.STATUS.FORGIVEN)
        elseif self.action == "confirm" then
          controller.ConfirmPaid(menu.debtId)
        elseif self.action == "never" then
          controller.SetNeverAutoBan(menu.loser, true)
        elseif self.action == "ban" then
          controller.KurtListAdd(menu.loser, "Didn't pay")
        end
        if Menus and Menus.Close then
          Menus.Close(menu)
        else
          menu:Hide()
        end
      end)
      menu.buttons[i] = button
    end
    menu:Hide()
    StatsTab.debtMenu = menu
  end
  menu.debtId = debtId
  menu.loser = loser
  if menu.buttons then
    for i = 1, #menu.buttons do
      if menu.buttons[i].action == "ban" then
        local listName = "Kurt List"
        if ns.Settings and ns.Settings.BanListName then
          listName = ns.Settings.BanListName(Database.Settings().banListName)
        end
        menu.buttons[i]:SetText("Add to " .. listName)
        menu.buttons[i]:SetWidth(math.max(148, 24 + string.len("Add to " .. listName) * 7))
      end
    end
  end
  local owner = ns.UI and ns.UI.GetFrame and ns.UI.GetFrame()
  if Menus and Menus.OpenOrToggle then
    Menus.OpenOrToggle(menu, anchor, owner, anchor)
  else
    menu:ClearAllPoints()
    menu:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, 0)
    menu:Show()
  end
end

function StatsTab.ShowFilterMenu(anchor, frame)
  local menu = StatsTab.filterMenu
  if not menu then
    menu = CreateFrame("Frame", "KSOMStatsFilterMenu", frame or UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    menu:SetSize(140, 140)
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
    menu.buttons = {}
    for i = 1, #Stats.FILTERS do
      local option = Stats.FILTERS[i]
      local button = CreateFrame("Button", nil, menu, "UIPanelButtonTemplate")
      button:SetSize(128, 22)
      button:SetPoint("TOP", 0, -6 - (i - 1) * 26)
      button:SetText(option.label)
      button.filterValue = option.value
      button:SetScript("OnClick", function(self)
        Database.Settings().statsFilter = Stats.NormalizeFilter(self.filterValue)
        if Menus and Menus.Close then
          Menus.Close(menu)
        else
          menu:Hide()
        end
        StatsTab.Refresh(frame)
      end)
      menu.buttons[i] = button
    end
    menu:Hide()
    StatsTab.filterMenu = menu
  end
  if Menus and Menus.OpenOrToggle then
    Menus.OpenOrToggle(menu, anchor, frame, anchor)
  else
    menu:ClearAllPoints()
    menu:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, 0)
    menu:Show()
  end
end

function StatsTab.Create(frame)
  if frame.statsPanel then
    return frame.statsPanel
  end

  local panel = CreateFrame("Frame", nil, frame)
  if ns.Tabs and ns.Tabs.PlaceBelowBar then
    ns.Tabs.PlaceBelowBar(panel, frame)
  else
    panel:SetPoint("TOPLEFT", frame, "TOPLEFT", 12, -Layout.CONTENT_TOP)
  end
  panel:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -12, 12)
  panel:Hide()
  frame.statsPanel = panel

  panel.hostFrame = frame
  panel.summaryLines = {}
  for i = 1, 4 do
    local line = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    line:SetPoint("TOPLEFT", panel, "TOPLEFT", 4, -((i - 1) * 14))
    line:SetPoint("RIGHT", panel, "RIGHT", -4, 0)
    line:SetJustifyH("LEFT")
    panel.summaryLines[i] = line
  end
  if ns.StatsGraphs and ns.StatsGraphs.Create then
    ns.StatsGraphs.Create(panel)
  end

  local playersButton = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
  playersButton:SetSize(80, 20)
  playersButton:SetPoint("TOPLEFT", panel, "TOPLEFT", 0, -216)
  playersButton:SetText("Players")
  playersButton:SetScript("OnClick", function()
    sortState.view = "players"
    StatsTab.Refresh(frame)
  end)
  panel.playersButton = playersButton

  local historyButton = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
  historyButton:SetSize(80, 20)
  historyButton:SetPoint("LEFT", playersButton, "RIGHT", 6, 0)
  historyButton:SetText("History")
  historyButton:SetScript("OnClick", function()
    sortState.view = "history"
    StatsTab.Refresh(frame)
  end)
  panel.historyButton = historyButton

  local debtsButton = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
  debtsButton:SetSize(80, 20)
  debtsButton:SetPoint("LEFT", historyButton, "RIGHT", 6, 0)
  debtsButton:SetText("Debts")
  debtsButton:SetScript("OnClick", function()
    sortState.view = "debts"
    StatsTab.Refresh(frame)
  end)
  panel.debtsButton = debtsButton

  local filterButton = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
  filterButton:SetSize(110, 20)
  filterButton:SetPoint("LEFT", debtsButton, "RIGHT", 8, 0)
  filterButton:SetText("All")
  filterButton:SetScript("OnClick", function(self)
    StatsTab.ShowFilterMenu(self, frame)
  end)
  panel.filterButton = filterButton

  local exportButton = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
  exportButton:SetSize(70, 20)
  exportButton:SetPoint("LEFT", filterButton, "RIGHT", 8, 0)
  exportButton:SetText("Export")
  exportButton:SetScript("OnClick", function()
    if ns.ExportFrame and ns.ExportFrame.Open then
      ns.ExportFrame.Open("dealer")
    end
  end)
  panel.exportButton = exportButton

  local promptButton = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
  promptButton:SetSize(180, 20)
  promptButton:SetPoint("LEFT", exportButton, "RIGHT", 8, 0)
  promptButton:SetText("Remove from ban list")
  promptButton:Hide()
  promptButton:SetScript("OnClick", function()
    if ns.pendingKurtListRemoval and ns.Controller then
      ns.Controller.KurtListRemove(ns.pendingKurtListRemoval)
    elseif ns.pendingKurtListAdds and ns.pendingKurtListAdds[1] and ns.Controller then
      local debt = ns.pendingKurtListAdds[1]
      ns.Controller.AcceptKurtListSuggestion(debt.loser, Debts and Debts.AutoAddReason(debt) or "Didn't pay")
    end
    StatsTab.Refresh(frame)
  end)
  panel.promptButton = promptButton

  local header = CreateFrame("Frame", nil, panel)
  header:SetPoint("TOPLEFT", playersButton, "BOTTOMLEFT", 0, -6)
  header:SetPoint("RIGHT", panel, "RIGHT", -Layout.SCROLLBAR_GUTTER, 0)
  header:SetHeight(18)
  panel.header = header
  panel.headerButtons = {}

  local listBg = Compat.CreateBackdropFrame("Frame", nil, panel)
  listBg:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 0, -4)
  listBg:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", 0, 32)
  Compat.ApplyBackdrop(listBg)
  panel.listBg = listBg

  local ok, err = pcall(function()
    local scrollBox, scrollBar, scrollView = createScrollList(listBg)
    panel.scrollBox = scrollBox
    panel.scrollBar = scrollBar
    panel.scrollView = scrollView
  end)
  if not ok then
    Compat.Print("Could not create the stats scrollbar: " .. tostring(err))
  end

  local chatStats = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
  chatStats:SetSize(190, 24)
  chatStats:SetPoint("BOTTOMLEFT", panel, "BOTTOMLEFT", 0, 0)
  chatStats:SetText("Stats - Post in Chat")
  if chatStats.GetFontString and chatStats:GetFontString() then
    chatStats:GetFontString():SetWordWrap(false)
  end
  chatStats:SetScript("OnClick", function()
    if ns.Controller and ns.Controller.Stats then
      ns.Controller.Stats()
    end
  end)
  panel.chatStatsButton = chatStats

  local resetButton = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
  resetButton:SetSize(110, 24)
  resetButton:SetPoint("LEFT", chatStats, "RIGHT", 8, 0)
  resetButton:SetText("Reset stats")
  resetButton:SetScript("OnClick", function()
    if StaticPopup_Show then
      StaticPopup_Show("KSOM_RESET_STATS")
    elseif ns.Controller and ns.Controller.ResetStats then
      ns.Controller.ResetStats()
      StatsTab.Refresh(frame)
    end
  end)
  panel.resetButton = resetButton

  if StaticPopupDialogs and not StaticPopupDialogs.KSOM_RESET_STATS then
    StaticPopupDialogs.KSOM_RESET_STATS = {
      text = "Reset all Kurt Owes Me Gold stats? Gold ledgers, For Fun records, and round history will be cleared.",
      button1 = YES or "Yes",
      button2 = NO or "No",
      OnAccept = function()
        if ns.Controller and ns.Controller.ResetStats then
          ns.Controller.ResetStats()
        else
          Database.ResetStats()
        end
        if ns.UI and ns.UI.Refresh then
          ns.UI.Refresh()
        end
      end,
      timeout = 0,
      whileDead = true,
      hideOnEscape = true,
      preferredIndex = 3,
    }
  end

  return panel
end

local function scaledColumns(panel)
  local columns = columnsForView()
  local width = 0
  if panel and panel.header and panel.header.GetWidth then
    local gaps = math.max(0, #columns - 1) * 4
    width = (panel.header:GetWidth() or 0) - 8 - gaps
  end
  if Layout.ScaleColumns then
    return Layout.ScaleColumns(columns, width)
  end
  return columns
end

local function rebuildHeaders(panel, frame)
  local columns = scaledColumns(panel)
  for i = 1, #panel.headerButtons do
    panel.headerButtons[i]:Hide()
  end
  local previous
  for i = 1, #columns do
    local column = columns[i]
    local button = panel.headerButtons[i]
    if not button then
      button = makeHeaderButton(panel.header, column, function(self)
        if sortState.view == "history" then
          if sortState.historyKey == self.columnKey then
            sortState.historyDesc = not sortState.historyDesc
          else
            sortState.historyKey = self.columnKey
            sortState.historyDesc = self.columnKey ~= "date" and self.columnKey ~= "kind"
          end
        elseif sortState.view == "players" then
          if sortState.playerKey == self.columnKey then
            sortState.playerDesc = not sortState.playerDesc
          else
            sortState.playerKey = self.columnKey
            sortState.playerDesc = self.columnKey ~= "name"
          end
        end
        StatsTab.Refresh(frame)
      end)
      panel.headerButtons[i] = button
    end
    button:SetSize(column.width, 18)
    button:ClearAllPoints()
    if i == 1 then
      button:SetPoint("LEFT", panel.header, "LEFT", 4, 0)
    else
      button:SetPoint("LEFT", previous, "RIGHT", 4, 0)
    end
    local marker = ""
    if sortState.view == "history" and sortState.historyKey == column.key then
      marker = sortState.historyDesc and " v" or " ^"
    elseif sortState.view == "players" and sortState.playerKey == column.key then
      marker = sortState.playerDesc and " v" or " ^"
    end
    button.label:SetText(column.label .. marker)
    button.columnKey = column.key
    button:Show()
    previous = button
  end
end

function StatsTab.Refresh(frame)
  if not frame or not frame.statsPanel or not Stats then
    return
  end
  local panel = frame.statsPanel
  local filter = Stats.NormalizeFilter(Database.Settings().statsFilter)
  local view = Database.GetStatsView("alltime", filter)
  if panel.filterButton then
    panel.filterButton:SetText(Stats.FilterLabel(filter))
  end
  local dealerName = "Kurt"
  if ns.Settings and ns.Settings.DealerName then
    dealerName = ns.Settings.DealerName(Database.Settings().dealerName)
  end
  local lines = Stats.SummaryLines(view.summary, Engine.FormatGold, dealerName)
  for i = 1, #panel.summaryLines do
    panel.summaryLines[i]:SetText(lines[i] or "")
  end
  if ns.StatsGraphs and ns.StatsGraphs.Refresh then
    ns.StatsGraphs.Refresh(panel, view.history, dealerName, filter)
  end
  if not panel.myRolls then
    panel.myRolls = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    panel.myRolls:SetPoint("TOPLEFT", panel, "TOPLEFT", 4, -56)
    panel.myRolls:SetPoint("RIGHT", panel, "RIGHT", -4, 0)
    panel.myRolls:SetJustifyH("LEFT")
  end
  local rolls = Database.Get().dealerRollStats or {}
  panel.myRolls:SetText(string.format(
    "My rolls: %d wins, %d losses, net %dg",
    rolls.wins or 0,
    rolls.losses or 0,
    rolls.net or ((rolls.goldWon or 0) - (rolls.goldLost or 0))
  ))

  rebuildHeaders(panel, frame)
  local columns = scaledColumns(panel)

  if panel.promptButton then
    if ns.pendingKurtListRemoval then
      panel.promptButton:SetText("Remove " .. ns.pendingKurtListRemoval)
      panel.promptButton:Show()
    elseif ns.pendingKurtListAdds and ns.pendingKurtListAdds[1] then
      panel.promptButton:SetText("Add " .. ns.pendingKurtListAdds[1].loser)
      panel.promptButton:Show()
    else
      panel.promptButton:Hide()
    end
  end

  local rows = {}
  local debtTotals = Debts and Debts.PlayerTotals(Database.Debts(), ns.Controller and ns.Controller.DealerRealm and ns.Controller.DealerRealm()) or {}
  if sortState.view == "debts" then
    local debts = Database.Debts()
    for i = 1, #debts do
      local debt = debts[i]
      local cells = {}
      for c = 1, #columns do
        cells[c] = debtCell(debt, columns[c].key)
      end
      rows[i] = {
        cells = cells,
        columns = columns,
        debtId = debt.id,
        debtLoser = debt.loser,
      }
    end
  elseif sortState.view == "history" then
    local history = Stats.SortHistory(view.history, sortState.historyKey, sortState.historyDesc)
    for i = 1, #history do
      local entry = history[i]
      local cells = {}
      for c = 1, #columns do
        cells[c] = historyCell(entry, columns[c].key, columns[c].width)
      end
      rows[i] = {
        cells = cells,
        columns = columns,
        practice = entry.practice,
        forFun = entry.forFun,
        tooltip = table.concat({
          entry.date or "",
          Stats.HistoryLabel(entry),
          "Roll: " .. tostring(entry.wager or 0),
          "Winner: " .. tostring(entry.winner or entry.player or "—") .. (entry.high and (" (" .. tostring(entry.high) .. ")") or ""),
          "Loser: " .. tostring(entry.loser or "—") .. (entry.low and (" (" .. tostring(entry.low) .. ")") or ""),
          "Gold: " .. tostring(entry.amount or 0),
        }, "\n"),
      }
    end
  else
    local players = Stats.SortRows(view.rows, sortState.playerKey, sortState.playerDesc)
    for i = 1, #players do
      local player = players[i]
      local key = Debts and Debts.NameKey(player.name, ns.Controller and ns.Controller.DealerRealm and ns.Controller.DealerRealm()) or player.name
      local totals = debtTotals[key] or {}
      player.owed = totals.owed or 0
      player.paid = totals.paid or 0
      local cells = {}
      for c = 1, #columns do
        cells[c] = playerCell(player, columns[c].key)
      end
      rows[i] = {
        cells = cells,
        columns = columns,
        playerName = player.name,
        net = player.net,
      }
    end
  end

  if panel.scrollBox and panel.scrollBox.SetDataProvider and CreateDataProvider then
    local provider = CreateDataProvider(rows)
    local retain = ScrollBoxConstants and ScrollBoxConstants.RetainScrollPosition
    panel.scrollBox:SetDataProvider(provider, retain)
  end

  if panel.chatStatsButton and ns.throttle then
    if ns.throttle:Ready("stats") then
      panel.chatStatsButton:Enable()
    else
      panel.chatStatsButton:Disable()
    end
  end
end

function StatsTab.SetShown(frame, shown)
  if not shown and Menus and Menus.CloseAll then
    Menus.CloseAll()
  end
  if frame and frame.statsPanel then
    frame.statsPanel:SetShown(shown and true or false)
  end
end

return StatsTab
