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
    if button == "RightButton" and self.entryName and ns.Controller then
      ns.Controller.KurtListRemove(self.entryName)
    end
  end)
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
  hint:SetText("Banned characters cannot enter. Right-click a row to remove it.")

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
      ns.Controller.KurtListAdd(panel.nameBox:GetText(), panel.reasonBox:GetText())
      panel.nameBox:SetText("")
      panel.reasonBox:SetText(KurtList.DEFAULT_REASON)
    end
  end)
  panel.addButton = addButton

  local listBg = Compat.CreateBackdropFrame("Frame", nil, panel)
  listBg:SetPoint("TOPLEFT", nameBox, "BOTTOMLEFT", -4, -10)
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
