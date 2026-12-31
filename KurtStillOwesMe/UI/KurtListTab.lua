local addonName, ns = ...
ns = ns or {}

local Database = ns.Database
local KurtList = ns.KurtList
local Layout = ns.Layout
local Compat = ns.Compat

local KurtListTab = {}
ns.KurtListTab = KurtListTab

local function initRow(row, data)
  row:SetHeight(Layout.ROW_HEIGHT)
  if not row.name then
    row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.name:SetPoint("LEFT", 4, 0)
    row.name:SetWidth(150)
    row.name:SetJustifyH("LEFT")
    row.reason = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.reason:SetPoint("LEFT", row.name, "RIGHT", 6, 0)
    row.reason:SetWidth(140)
    row.reason:SetJustifyH("LEFT")
    row.date = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.date:SetPoint("LEFT", row.reason, "RIGHT", 6, 0)
    row.date:SetWidth(80)
    row.date:SetJustifyH("LEFT")
  end
  row.name:SetText(data.name or "")
  row.reason:SetText(data.reason or "")
  row.date:SetText(data.date or "")
  row.entryName = data.name
  row:EnableMouse(true)
  row:SetScript("OnMouseUp", function(self, button)
    if button == "RightButton" and self.entryName then
      KurtListTab.ShowEntryMenu(self, self.entryName, self.reason and self.reason:GetText())
    end
  end)
end

function KurtListTab.ShowReasonPopup(entryName, currentReason)
  local popup = KurtListTab.reasonPopup
  if not popup then
    popup = CreateFrame("Frame", "KSOMKurtListReasonPopup", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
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
  popup:Show()
  popup.box:SetFocus()
  popup.box:HighlightText()
end

function KurtListTab.ShowEntryMenu(anchor, entryName, currentReason)
  local menu = KurtListTab.entryMenu
  if not menu then
    menu = CreateFrame("Frame", "KSOMKurtListEntryMenu", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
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
      menu:Hide()
    end)
    local removeButton = CreateFrame("Button", nil, menu, "UIPanelButtonTemplate")
    removeButton:SetSize(128, 22)
    removeButton:SetPoint("TOP", editButton, "BOTTOM", 0, -4)
    removeButton:SetText("Remove")
    removeButton:SetScript("OnClick", function()
      if menu.entryName and ns.Controller then
        ns.Controller.KurtListRemove(menu.entryName)
      end
      menu:Hide()
    end)
    local neverButton = CreateFrame("Button", nil, menu, "UIPanelButtonTemplate")
    neverButton:SetSize(128, 22)
    neverButton:SetPoint("TOP", removeButton, "BOTTOM", 0, -4)
    neverButton:SetText("Never auto-ban")
    neverButton:SetScript("OnClick", function()
      if menu.entryName and ns.Controller and ns.Controller.SetNeverAutoBan then
        ns.Controller.SetNeverAutoBan(menu.entryName, true)
      end
      menu:Hide()
    end)
    menu:SetHeight(82)
    menu:Hide()
    KurtListTab.entryMenu = menu
  end
  menu.entryName = entryName
  menu.currentReason = currentReason
  menu:ClearAllPoints()
  menu:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, 0)
  menu:Show()
end

function KurtListTab.Create(frame)
  if frame.kurtListPanel then
    return frame.kurtListPanel
  end

  local panel = CreateFrame("Frame", nil, frame)
  panel:SetPoint("TOPLEFT", frame, "TOPLEFT", 12, -(32 + Layout.TAB_HEIGHT))
  panel:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -12, 12)
  panel:Hide()
  frame.kurtListPanel = panel

  local title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  title:SetPoint("TOPLEFT", 0, 0)
  title:SetText("Kurt List")

  local hint = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  hint:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -4)
  hint:SetText("Character-name bans apply to everyone. Battle.net account bans only work for friends on your Battle.net friends list. Right-click a row to edit the private reason or remove it.")
  hint:SetPoint("RIGHT", panel, "RIGHT", 0, 0)
  hint:SetJustifyH("LEFT")

  local nameBox = CreateFrame("EditBox", nil, panel, "InputBoxTemplate")
  nameBox:SetSize(140, 20)
  nameBox:SetPoint("TOPLEFT", hint, "BOTTOMLEFT", 4, -10)
  nameBox:SetAutoFocus(false)
  panel.nameBox = nameBox

  local reasonBox = CreateFrame("EditBox", nil, panel, "InputBoxTemplate")
  reasonBox:SetSize(140, 20)
  reasonBox:SetPoint("LEFT", nameBox, "RIGHT", 8, 0)
  reasonBox:SetAutoFocus(false)
  reasonBox:SetText(KurtList.DEFAULT_REASON)
  panel.reasonBox = reasonBox

  local addButton = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
  addButton:SetSize(70, 22)
  addButton:SetPoint("LEFT", reasonBox, "RIGHT", 8, 0)
  addButton:SetText("Add")
  addButton:SetScript("OnClick", function()
    if ns.Controller and ns.Controller.KurtListAdd then
      local banBnet = panel.bnetCheck and panel.bnetCheck:GetChecked() and true or false
      ns.Controller.KurtListAdd(panel.nameBox:GetText(), panel.reasonBox:GetText(), banBnet)
      panel.nameBox:SetText("")
      panel.reasonBox:SetText(KurtList.DEFAULT_REASON)
      if panel.bnetCheck then
        panel.bnetCheck:SetChecked(false)
      end
    end
  end)
  panel.addButton = addButton

  local bnetCheck = CreateFrame("CheckButton", nil, panel, "UICheckButtonTemplate")
  bnetCheck:SetPoint("TOPLEFT", nameBox, "BOTTOMLEFT", -4, -4)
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

  local listBg = Compat.CreateBackdropFrame("Frame", nil, panel)
  listBg:SetPoint("TOPLEFT", bnetCheck, "BOTTOMLEFT", 4, -8)
  listBg:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", 0, 0)
  Compat.ApplyBackdrop(listBg)
  panel.listBg = listBg

  local ok, err = pcall(function()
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
  end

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
    picker = CreateFrame("Frame", "KSOMBnetFriendPicker", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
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
      picker:Hide()
    end)
    button:Show()
  end
  picker:Show()
end

function KurtListTab.Refresh(frame)
  if not frame or not frame.kurtListPanel or not KurtList then
    return
  end
  local panel = frame.kurtListPanel
  local rows = KurtList.Rows(Database.KurtList())
  if panel.scrollBox and panel.scrollBox.SetDataProvider and CreateDataProvider then
    panel.scrollBox:SetDataProvider(CreateDataProvider(rows), ScrollBoxConstants and ScrollBoxConstants.RetainScrollPosition)
  end
end

function KurtListTab.SetShown(frame, shown)
  if frame and frame.kurtListPanel then
    frame.kurtListPanel:SetShown(shown and true or false)
  end
end

return KurtListTab
