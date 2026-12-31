local addonName, ns = ...
ns = ns or {}

local Database = ns.Database
local KurtList = ns.KurtList
local Layout = ns.Layout
local Compat = ns.Compat
local ListBox = ns.ListBox
local Menus = ns.Menus

local KurtListTab = {}
ns.KurtListTab = KurtListTab

local KURT_COLUMNS = {
  { key = "name", label = "Name-Realm", width = 130, minWidth = 90, align = "LEFT" },
  { key = "reason", label = "Reason", width = 140, minWidth = 80, align = "LEFT" },
  { key = "date", label = "Added", width = 90, minWidth = 72, align = "LEFT" },
  { key = "kind", label = "Type", width = 80, minWidth = 64, align = "LEFT" },
}

local function scaledKurtColumns(panel)
  local width = 0
  if panel and panel.header and panel.header.GetWidth then
    width = (panel.header:GetWidth() or 0) - 8
  end
  if Layout.ScaleColumns then
    return Layout.ScaleColumns(KURT_COLUMNS, width)
  end
  return KURT_COLUMNS
end

local function initRow(row, data)
  row:SetHeight(Layout.ROW_HEIGHT)
  if ListBox and ListBox.PaintRow then
    ListBox.PaintRow(row, data.index)
  end
  if not row.cells then
    row.cells = {}
    local previous
    for i = 1, #KURT_COLUMNS do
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
  local columns = data.columns or KURT_COLUMNS
  for i = 1, #row.cells do
    local cell = row.cells[i]
    local column = columns[i]
    if column then
      cell:SetWidth(column.width)
      cell:SetWordWrap(false)
      if cell.SetMaxLines then
        cell:SetMaxLines(1)
      end
      cell:SetText(data[column.key] or "")
      cell:Show()
    else
      cell:SetText("")
      cell:Hide()
    end
  end
  row.entryName = data.name
  row.entryReason = data.reason
  row:EnableMouse(true)
  row:SetScript("OnMouseUp", function(self, button)
    if button == "RightButton" and self.entryName then
      KurtListTab.ShowEntryMenu(self, self.entryName, self.entryReason)
    end
  end)
end

function KurtListTab.ShowReasonPopup(entryName, currentReason)
  local popup = KurtListTab.reasonPopup
  if not popup then
    local owner = ns.UI and ns.UI.GetFrame and ns.UI.GetFrame() or UIParent
    popup = CreateFrame("Frame", "KSOMKurtListReasonPopup", owner, BackdropTemplateMixin and "BackdropTemplate" or nil)
    popup:SetSize(280, 110)
    popup:SetPoint("CENTER")
    popup:SetFrameStrata("FULLSCREEN_DIALOG")
    popup:EnableMouse(true)
    if popup.SetBackdrop then
      popup:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Buttons\\WHITE8X8",
        edgeSize = 1,
      })
      popup:SetBackdropColor(0.05, 0.07, 0.06, 0.96)
      popup:SetBackdropBorderColor(0.18, 0.55, 0.32, 1)
    end
    local title = popup:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    title:SetPoint("TOP", 0, -10)
    title:SetText("Edit reason")
    local box = CreateFrame("EditBox", nil, popup, "InputBoxTemplate")
    box:SetSize(240, 20)
    box:SetPoint("TOP", 0, -36)
    box:SetAutoFocus(true)
    box:SetMaxLetters(KurtList.REASON_MAX)
    popup.box = box
    local okButton = CreateFrame("Button", nil, popup, "UIPanelButtonTemplate")
    okButton:SetSize(80, 22)
    okButton:SetPoint("BOTTOMLEFT", 40, 12)
    okButton:SetText("OK")
    local cancelButton = CreateFrame("Button", nil, popup, "UIPanelButtonTemplate")
    cancelButton:SetSize(80, 22)
    cancelButton:SetPoint("BOTTOMRIGHT", -40, 12)
    cancelButton:SetText("Cancel")
    local function save()
      if popup.entryName and ns.Controller and ns.Controller.KurtListSetReason then
        ns.Controller.KurtListSetReason(popup.entryName, popup.box:GetText())
      end
      popup:Hide()
    end
    okButton:SetScript("OnClick", save)
    cancelButton:SetScript("OnClick", function()
      popup:Hide()
    end)
    box:SetScript("OnEnterPressed", save)
    box:SetScript("OnEscapePressed", function()
      popup:Hide()
    end)
    popup:Hide()
    KurtListTab.reasonPopup = popup
  end
  popup.entryName = entryName
  popup.box:SetText(currentReason ~= "" and currentReason or KurtList.DEFAULT_REASON)
  local owner = ns.UI and ns.UI.GetFrame and ns.UI.GetFrame()
  if Menus and Menus.Attach then
    Menus.Attach(popup, owner)
  end
  popup:ClearAllPoints()
  popup:SetPoint("CENTER", owner or UIParent, "CENTER", 0, 0)
  popup:Show()
  popup.box:SetFocus()
  popup.box:HighlightText()
end

function KurtListTab.ShowEntryMenu(anchor, entryName, currentReason)
  local menu = KurtListTab.entryMenu
  if not menu then
    local owner = ns.UI and ns.UI.GetFrame and ns.UI.GetFrame() or UIParent
    menu = CreateFrame("Frame", "KSOMKurtListEntryMenu", owner, BackdropTemplateMixin and "BackdropTemplate" or nil)
    menu:SetSize(140, 82)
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
    local editButton = CreateFrame("Button", nil, menu, "UIPanelButtonTemplate")
    editButton:SetSize(128, 22)
    editButton:SetPoint("TOP", 0, -4)
    editButton:SetText("Edit reason")
    editButton:SetScript("OnClick", function()
      KurtListTab.ShowReasonPopup(menu.entryName, menu.currentReason)
      if Menus and Menus.Close then
        Menus.Close(menu)
      else
        menu:Hide()
      end
    end)
    local removeButton = CreateFrame("Button", nil, menu, "UIPanelButtonTemplate")
    removeButton:SetSize(128, 22)
    removeButton:SetPoint("TOP", editButton, "BOTTOM", 0, -4)
    removeButton:SetText("Remove")
    removeButton:SetScript("OnClick", function()
      if menu.entryName and ns.Controller then
        ns.Controller.KurtListRemove(menu.entryName)
      end
      if Menus and Menus.Close then
        Menus.Close(menu)
      else
        menu:Hide()
      end
    end)
    local neverButton = CreateFrame("Button", nil, menu, "UIPanelButtonTemplate")
    neverButton:SetSize(128, 22)
    neverButton:SetPoint("TOP", removeButton, "BOTTOM", 0, -4)
    neverButton:SetText("Never auto-ban")
    neverButton:SetScript("OnClick", function()
      if menu.entryName and ns.Controller and ns.Controller.SetNeverAutoBan then
        ns.Controller.SetNeverAutoBan(menu.entryName, true)
      end
      if Menus and Menus.Close then
        Menus.Close(menu)
      else
        menu:Hide()
      end
    end)
    menu:SetHeight(82)
    menu:Hide()
    KurtListTab.entryMenu = menu
  end
  menu.entryName = entryName
  menu.currentReason = currentReason
  local owner = ns.UI and ns.UI.GetFrame and ns.UI.GetFrame()
  if Menus and Menus.OpenOrToggle then
    Menus.OpenOrToggle(menu, anchor, owner, anchor)
  else
    menu:ClearAllPoints()
    menu:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, 0)
    menu:Show()
  end
end

function KurtListTab.Create(frame)
  if frame.kurtListPanel then
    return frame.kurtListPanel
  end

  local panel = CreateFrame("Frame", nil, frame)
  if ns.Tabs and ns.Tabs.PlaceBelowBar then
    ns.Tabs.PlaceBelowBar(panel, frame)
  else
    panel:SetPoint("TOPLEFT", frame, "TOPLEFT", 12, -Layout.CONTENT_TOP)
  end
  panel:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -12, 12)
  panel:Hide()
  frame.kurtListPanel = panel

  local title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  title:SetPoint("TOPLEFT", 0, 0)
  title:SetText("Kurt List")
  panel.title = title
  panel.view = "ban"
  local banView = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
  banView:SetSize(80, 20)
  banView:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -90, 0)
  banView:SetText("Ban list")
  banView:SetScript("OnClick", function()
    panel.view = "ban"
    KurtListTab.Refresh(frame)
  end)
  local tabView = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
  tabView:SetSize(70, 20)
  tabView:SetPoint("LEFT", banView, "RIGHT", 6, 0)
  tabView:SetText("Tabs")
  tabView:SetScript("OnClick", function()
    panel.view = "tabs"
    KurtListTab.Refresh(frame)
  end)
  panel.banViewButton = banView
  panel.tabViewButton = tabView
  panel.tabActionRows = {}

  local hint = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  hint:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -4)
  hint:SetText("Character-name bans apply to everyone. Battle.net account bans only work for friends on your Battle.net friends list. Right-click a row to edit the private reason or remove it.")
  hint:SetPoint("RIGHT", panel, "RIGHT", 0, 0)
  hint:SetJustifyH("LEFT")
  hint:SetWordWrap(true)
  hint:SetHeight(28)
  panel.hint = hint

  local function makeLabel(text, anchor)
    local label = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    label:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -8)
    label:SetText(text)
    return label
  end

  local nameLabel = makeLabel("Name", hint)
  panel.nameLabel = nameLabel
  local realmLabel = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  realmLabel:SetText("Realm")
  panel.realmLabel = realmLabel
  local reasonLabel = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  reasonLabel:SetText("Reason")
  panel.reasonLabel = reasonLabel

  local nameBox = CreateFrame("EditBox", nil, panel, "InputBoxTemplate")
  nameBox:SetHeight(20)
  nameBox:SetPoint("TOPLEFT", nameLabel, "BOTTOMLEFT", 4, -4)
  nameBox:SetAutoFocus(false)
  nameBox:SetMaxLetters(24)
  panel.nameBox = nameBox

  local realmBox = CreateFrame("EditBox", nil, panel, "InputBoxTemplate")
  realmBox:SetHeight(20)
  realmBox:SetAutoFocus(false)
  realmBox:SetMaxLetters(32)
  panel.realmBox = realmBox

  local reasonBox = CreateFrame("EditBox", nil, panel, "InputBoxTemplate")
  reasonBox:SetHeight(20)
  reasonBox:SetAutoFocus(false)
  reasonBox:SetMaxLetters(KurtList.REASON_MAX)
  reasonBox:SetText(KurtList.DEFAULT_REASON)
  panel.reasonBox = reasonBox

  local errorText = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  errorText:SetPoint("TOPLEFT", nameBox, "BOTTOMLEFT", -4, -6)
  errorText:SetPoint("RIGHT", panel, "RIGHT", 0, 0)
  errorText:SetJustifyH("LEFT")
  errorText:SetTextColor(1, 0.35, 0.35)
  errorText:SetText("")
  panel.errorText = errorText

  local updateReasonButton = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
  updateReasonButton:SetSize(120, 20)
  updateReasonButton:SetPoint("TOPLEFT", errorText, "BOTTOMLEFT", 0, -4)
  updateReasonButton:SetText("Update reason")
  updateReasonButton:Hide()
  panel.updateReasonButton = updateReasonButton

  local addButton = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
  addButton:SetSize(130, 22)
  addButton:SetText("Add to Kurt List")
  panel.addButton = addButton

  local function dealerRealm()
    if ns.Controller and ns.Controller.DealerRealm then
      return ns.Controller.DealerRealm()
    end
    return Compat.PlayerRealm and Compat.PlayerRealm() or nil
  end

  local function showError(message)
    errorText:SetText(message or "")
    updateReasonButton:SetShown(false)
  end

  local function afterAdd()
    nameBox:SetText("")
    reasonBox:SetText(KurtList.DEFAULT_REASON)
    if panel.bnetCheck then
      panel.bnetCheck:SetChecked(false)
    end
    showError("")
    nameBox:SetFocus()
  end

  function KurtListTab.SubmitAdd(panelRef)
    panelRef = panelRef or panel
    local realm = dealerRealm()
    local display, errOrKey, status, existKey = KurtList.PrepareAdd(
      Database.KurtList(),
      panelRef.nameBox:GetText(),
      panelRef.realmBox:GetText(),
      realm,
      ns.Settings and ns.Settings.BanListName and ns.Settings.BanListName(Database.Settings().banListName) or "Kurt List"
    )
    if status == "empty" or status == "invalid" then
      showError(errOrKey)
      panelRef.nameBox:SetFocus()
      return false
    end
    if status == "exists" then
      showError(errOrKey)
      panelRef.pendingUpdateName = display
      updateReasonButton:Show()
      if KurtListTab.LayoutAddForm then
        KurtListTab.LayoutAddForm(panelRef)
      end
      return false
    end
    if ns.Controller and ns.Controller.KurtListAdd then
      local banBnet = panelRef.bnetCheck and panelRef.bnetCheck:GetChecked() and true or false
      local added = ns.Controller.KurtListAdd(display, panelRef.reasonBox:GetText(), banBnet)
      if added then
        afterAdd()
        return true
      end
    end
    return false
  end

  addButton:SetScript("OnClick", function()
    KurtListTab.SubmitAdd(panel)
  end)
  updateReasonButton:SetScript("OnClick", function()
    if panel.pendingUpdateName and ns.Controller and ns.Controller.KurtListSetReason then
      ns.Controller.KurtListSetReason(panel.pendingUpdateName, reasonBox:GetText())
      afterAdd()
    end
  end)

  local boxes = { nameBox, realmBox, reasonBox }
  for i = 1, #boxes do
    local box = boxes[i]
    box:SetScript("OnEnterPressed", function()
      KurtListTab.SubmitAdd(panel)
    end)
    box:SetScript("OnTabPressed", function(self)
      local nextIndex = i + 1
      if IsShiftKeyDown and IsShiftKeyDown() then
        nextIndex = i - 1
      end
      if nextIndex > #boxes then
        nextIndex = 1
      elseif nextIndex < 1 then
        nextIndex = #boxes
      end
      boxes[nextIndex]:SetFocus()
    end)
    box:SetScript("OnEscapePressed", function(self)
      self:ClearFocus()
    end)
    box:SetScript("OnTextChanged", function()
      if errorText:GetText() ~= "" then
        showError("")
      end
    end)
  end

  local bnetCheck = CreateFrame("CheckButton", nil, panel, "UICheckButtonTemplate")
  bnetCheck:SetPoint("TOPLEFT", addButton, "BOTTOMLEFT", -4, -4)
  bnetCheck:SetScript("OnEnter", function(self)
    if GameTooltip then
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      GameTooltip:SetText("Ban their whole Battle.net account")
      GameTooltip:AddLine("Only works if that character is on your Battle.net friends list. Character-name bans still apply to everyone.", 1, 1, 1, true)
      GameTooltip:Show()
    end
  end)
  bnetCheck:SetScript("OnLeave", function()
    if GameTooltip then
      GameTooltip:Hide()
    end
  end)
  panel.bnetCheck = bnetCheck
  local bnetLabel = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  bnetLabel:SetPoint("LEFT", bnetCheck, "RIGHT", 2, 0)
  bnetLabel:SetText("Ban their whole Battle.net account")
  panel.bnetLabel = bnetLabel

  local friendButton = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
  friendButton:SetSize(170, 22)
  friendButton:SetPoint("LEFT", bnetLabel, "RIGHT", 8, 0)
  friendButton:SetText("Ban a Battle.net friend")
  friendButton:SetScript("OnClick", function()
    KurtListTab.ShowFriendPicker(panel)
  end)
  friendButton:SetScript("OnEnter", function(self)
    if GameTooltip then
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      GameTooltip:SetText("Ban a Battle.net friend")
      GameTooltip:AddLine("Only people on your Battle.net friends list can be banned by account. Everyone else needs a character-name ban.", 1, 1, 1, true)
      GameTooltip:Show()
    end
  end)
  friendButton:SetScript("OnLeave", function()
    if GameTooltip then
      GameTooltip:Hide()
    end
  end)
  panel.friendButton = friendButton

  local header = CreateFrame("Frame", nil, panel)
  header:SetPoint("TOPLEFT", bnetCheck, "BOTTOMLEFT", 4, -10)
  header:SetPoint("RIGHT", panel, "RIGHT", -Layout.SCROLLBAR_GUTTER, 0)
  header:SetHeight(18)
  panel.header = header
  panel.headerButtons = {}

  local listBg = ListBox and ListBox.CreateContainer and ListBox.CreateContainer(panel) or Compat.CreateBackdropFrame("Frame", nil, panel)
  listBg:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 0, -4)
  listBg:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", 0, 0)
  if not ListBox or not ListBox.CreateContainer then
    Compat.ApplyBackdrop(listBg)
  end
  panel.listBg = listBg

  local emptyText = listBg:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  emptyText:SetPoint("TOPLEFT", listBg, "TOPLEFT", 10, -10)
  emptyText:SetPoint("RIGHT", listBg, "RIGHT", -10, 0)
  emptyText:SetJustifyH("LEFT")
  emptyText:SetText(KurtList.EMPTY_TEXT)
  emptyText:Hide()
  panel.emptyText = emptyText

  function KurtListTab.LayoutAddForm(panelRef)
    panelRef = panelRef or panel
    local width = panelRef:GetWidth() or 400
    if width < 200 then
      width = 400
    end
    local gap = 10
    local nameWidth = math.max(90, math.floor(width * 0.28))
    local realmWidth = math.max(90, math.floor(width * 0.26))
    local reasonWidth = math.max(110, width - nameWidth - realmWidth - gap * 2 - 8)
    panelRef.nameBox:SetWidth(nameWidth)
    panelRef.realmBox:ClearAllPoints()
    panelRef.realmBox:SetPoint("LEFT", panelRef.nameBox, "RIGHT", gap, 0)
    panelRef.realmBox:SetWidth(realmWidth)
    panelRef.reasonBox:ClearAllPoints()
    panelRef.reasonBox:SetPoint("LEFT", panelRef.realmBox, "RIGHT", gap, 0)
    panelRef.reasonBox:SetWidth(reasonWidth)
    panelRef.realmLabel:ClearAllPoints()
    panelRef.realmLabel:SetPoint("BOTTOMLEFT", panelRef.realmBox, "TOPLEFT", -4, 4)
    panelRef.reasonLabel:ClearAllPoints()
    panelRef.reasonLabel:SetPoint("BOTTOMLEFT", panelRef.reasonBox, "TOPLEFT", -4, 4)
    panelRef.addButton:ClearAllPoints()
    if panelRef.updateReasonButton:IsShown() then
      panelRef.addButton:SetPoint("TOPLEFT", panelRef.updateReasonButton, "BOTTOMLEFT", 0, -6)
    else
      panelRef.addButton:SetPoint("TOPLEFT", panelRef.errorText, "BOTTOMLEFT", 0, -6)
    end
    if panelRef.header then
      panelRef.header:ClearAllPoints()
      panelRef.header:SetPoint("TOPLEFT", panelRef.bnetCheck, "BOTTOMLEFT", 4, -10)
      panelRef.header:SetPoint("RIGHT", panelRef, "RIGHT", -Layout.SCROLLBAR_GUTTER, 0)
    end
    if panelRef.listBg then
      panelRef.listBg:ClearAllPoints()
      panelRef.listBg:SetPoint("TOPLEFT", panelRef.header or panelRef.bnetCheck, "BOTTOMLEFT", 0, -4)
      panelRef.listBg:SetPoint("BOTTOMRIGHT", panelRef, "BOTTOMRIGHT", 0, 0)
    end
    local realm = dealerRealm()
    if (panelRef.realmBox:GetText() or "") == "" and realm then
      panelRef.realmBox:SetText(realm)
    end
  end

  local ok, err = pcall(function()
    if ListBox and ListBox.CreateScroll then
      local scrollBox, scrollBar, scrollView = ListBox.CreateScroll(listBg, initRow)
      panel.scrollBox = scrollBox
      panel.scrollBar = scrollBar
      panel.scrollView = scrollView
      return
    end
    local scrollBox = CreateFrame("Frame", nil, listBg, "WowScrollBoxList")
    scrollBox:SetPoint("TOPLEFT", listBg, "TOPLEFT", Layout.LIST_PADDING, -Layout.LIST_PADDING)
    scrollBox:SetPoint("BOTTOMRIGHT", listBg, "BOTTOMRIGHT", -Layout.SCROLLBAR_GUTTER, Layout.LIST_PADDING)
    local scrollBar = CreateFrame("EventFrame", nil, listBg, "MinimalScrollBar")
    scrollBar:SetPoint("TOPLEFT", scrollBox, "TOPRIGHT", 4, 0)
    scrollBar:SetPoint("BOTTOMLEFT", scrollBox, "BOTTOMRIGHT", 4, 0)
    local scrollView = CreateScrollBoxListLinearView()
    scrollView:SetElementExtent(Layout.ROW_HEIGHT)
    scrollView:SetElementInitializer("Frame", initRow)
    ScrollUtil.InitScrollBoxListWithScrollBar(scrollBox, scrollBar, scrollView)
    panel.scrollBox = scrollBox
  end)
  if not ok then
    Compat.Print("Could not create the Kurt List scrollbar: " .. tostring(err))
    panel.fallbackRows = {}
  end

  KurtListTab.LayoutAddForm(panel)
  return panel
end

function KurtListTab.ShowFriendPicker(panel)
  if not Compat.BattleNetAvailable or not Compat.BattleNetAvailable() then
    Compat.Print("Battle.net friends are not available on this client. Character-name bans still work.")
    return
  end
  local friends = ns.Controller and ns.Controller.BattleNetFriends and ns.Controller.BattleNetFriends() or {}
  if #friends == 0 then
    Compat.Print("No Battle.net friends are available to ban.")
    return
  end
  local picker = panel.friendPicker
  if not picker then
    local owner = ns.UI and ns.UI.GetFrame and ns.UI.GetFrame() or UIParent
    picker = CreateFrame("Frame", "KSOMBnetFriendPicker", owner, BackdropTemplateMixin and "BackdropTemplate" or nil)
    picker:SetSize(280, 220)
    picker:SetPoint("CENTER")
    picker:SetFrameStrata("DIALOG")
    if picker.SetBackdrop then
      picker:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Buttons\\WHITE8X8",
        edgeSize = 1,
      })
      picker:SetBackdropColor(0.05, 0.07, 0.06, 0.96)
      picker:SetBackdropBorderColor(0.18, 0.55, 0.32, 1)
    end
    picker.buttons = {}
    panel.friendPicker = picker
  end
  for i = 1, #picker.buttons do
    picker.buttons[i]:Hide()
  end
  for i = 1, math.min(#friends, 8) do
    local friend = friends[i]
    local button = picker.buttons[i]
    if not button then
      button = CreateFrame("Button", nil, picker, "UIPanelButtonTemplate")
      button:SetSize(250, 22)
      picker.buttons[i] = button
    end
    local character = friend.gameAccountInfo and friend.gameAccountInfo.characterName
    local label = friend.battleTag or "Battle.net friend"
    if character then
      label = label .. " (" .. character .. ")"
    end
    button:SetText(label)
    button:ClearAllPoints()
    button:SetPoint("TOP", 0, -8 - (i - 1) * 24)
    button:SetScript("OnClick", function()
      if ns.Controller and ns.Controller.KurtListAddBnet then
        ns.Controller.KurtListAddBnet(friend, panel.reasonBox:GetText())
      end
      if Menus and Menus.Close then
        Menus.Close(picker)
      else
        picker:Hide()
      end
    end)
    button:Show()
  end
  local owner = ns.UI and ns.UI.GetFrame and ns.UI.GetFrame()
  if Menus and Menus.Attach then
    Menus.Attach(picker, owner)
  end
  picker:ClearAllPoints()
  picker:SetPoint("CENTER", owner or UIParent, "CENTER", 0, 0)
  picker:Show()
end

local function rebuildHeaders(panel)
  local columns = scaledKurtColumns(panel)
  for i = 1, #panel.headerButtons do
    panel.headerButtons[i]:Hide()
  end
  local previous
  for i = 1, #columns do
    local column = columns[i]
    local button = panel.headerButtons[i]
    if not button then
      if ListBox and ListBox.MakeHeaderButton then
        button = ListBox.MakeHeaderButton(panel.header, column)
      else
        button = CreateFrame("Button", nil, panel.header)
        button:SetSize(column.width, 18)
        local label = button:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        label:SetAllPoints()
        label:SetJustifyH("LEFT")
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
    button.label:SetText(column.label)
    button.columnKey = column.key
    button:Show()
    previous = button
  end
  return columns
end

local function showFallbackRows(panel, rows, columns)
  panel.fallbackRows = panel.fallbackRows or {}
  for i = 1, #panel.fallbackRows do
    panel.fallbackRows[i]:Hide()
  end
  for i = 1, #rows do
    local row = panel.fallbackRows[i]
    if not row then
      row = CreateFrame("Frame", nil, panel.listBg)
      row:SetHeight(Layout.ROW_HEIGHT)
      panel.fallbackRows[i] = row
    end
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", panel.listBg, "TOPLEFT", Layout.LIST_PADDING, -Layout.LIST_PADDING - (i - 1) * Layout.ROW_HEIGHT)
    row:SetPoint("RIGHT", panel.listBg, "RIGHT", -Layout.SCROLLBAR_GUTTER, 0)
    rows[i].columns = columns
    rows[i].index = i
    initRow(row, rows[i])
    row:Show()
  end
end

function KurtListTab.RefreshTabs(frame)
  local panel = frame.kurtListPanel
  local TabLedger = ns.TabLedger
  local rows = TabLedger and TabLedger.Rows(Database.Get().tabLedger) or {}
  if panel.title then
    panel.title:SetText("Tabs")
  end
  if panel.emptyText then
    panel.emptyText:SetShown(#rows == 0)
    panel.emptyText:SetText("No open tabs.")
  end
  panel.tabActionRows = panel.tabActionRows or {}
  for i = 1, math.max(#panel.tabActionRows, #rows) do
    local row = panel.tabActionRows[i]
    local data = rows[i]
    if data then
      if not row then
        row = CreateFrame("Frame", nil, panel.listBg)
        row:SetHeight(22)
        row.label = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.label:SetPoint("LEFT", 6, 0)
        row.paid = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
        row.paid:SetSize(70, 18)
        row.paid:SetPoint("RIGHT", -78, 0)
        row.paid:SetText("Mark paid")
        row.forgive = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
        row.forgive:SetSize(70, 18)
        row.forgive:SetPoint("RIGHT", -4, 0)
        row.forgive:SetText("Forgive")
        panel.tabActionRows[i] = row
      end
      row:ClearAllPoints()
      row:SetPoint("TOPLEFT", panel.listBg, "TOPLEFT", 4, -6 - (i - 1) * 24)
      row:SetPoint("RIGHT", panel.listBg, "RIGHT", -4, 0)
      row.label:SetText(string.format("%s  %sg  %s  %s", data.name or "?", tostring(data.owed or 0), data.date or "", data.round or ""))
      row.paid:SetScript("OnClick", function()
        TabLedger.Pay(Database.Get().tabLedger, data.name, data.owed, ns.Controller and ns.Controller.DealerRealm and ns.Controller.DealerRealm())
        KurtListTab.Refresh(frame)
      end)
      row.forgive:SetScript("OnClick", function()
        TabLedger.Forgive(Database.Get().tabLedger, data.name, ns.Controller and ns.Controller.DealerRealm and ns.Controller.DealerRealm())
        KurtListTab.Refresh(frame)
      end)
      row:Show()
    elseif row then
      row:Hide()
    end
  end
end

function KurtListTab.Refresh(frame)
  if not frame or not frame.kurtListPanel or not KurtList then
    return
  end
  local panel = frame.kurtListPanel
  if panel.view == "tabs" then
    KurtListTab.RefreshTabs(frame)
    return
  end
  if KurtListTab.LayoutAddForm then
    KurtListTab.LayoutAddForm(panel)
  end
  local listName = "Kurt List"
  if ns.Settings and ns.Settings.BanListName then
    listName = ns.Settings.BanListName(Database.Settings().banListName)
  end
  if panel.title then
    panel.title:SetText(listName)
  end
  if panel.addButton then
    panel.addButton:SetText("Add to " .. listName)
  end
  local state = KurtList.ListState(Database.KurtList(), listName)
  local columns = rebuildHeaders(panel)
  local rows = {}
  for i = 1, #state.rows do
    local entry = state.rows[i]
    rows[i] = {
      name = entry.name,
      reason = entry.reason,
      date = entry.date,
      kind = entry.kind,
      columns = columns,
      index = i,
    }
  end
  if panel.emptyText then
    panel.emptyText:SetShown(state.empty)
    panel.emptyText:SetText(state.emptyText)
  end
  if panel.scrollBox then
    if ListBox and ListBox.SetData then
      ListBox.SetData(panel.scrollBox, rows)
    elseif panel.scrollBox.SetDataProvider and CreateDataProvider then
      panel.scrollBox:SetDataProvider(CreateDataProvider(rows), ScrollBoxConstants and ScrollBoxConstants.RetainScrollPosition)
      if panel.scrollBox.FullUpdate then
        panel.scrollBox:FullUpdate()
      end
    end
  else
    showFallbackRows(panel, rows, columns)
  end
end

function KurtListTab.SetShown(frame, shown)
  if not shown and Menus and Menus.CloseAll then
    Menus.CloseAll()
  end
  if frame and frame.kurtListPanel then
    frame.kurtListPanel:SetShown(shown and true or false)
    if shown then
      KurtListTab.Refresh(frame)
    end
  end
end

return KurtListTab
