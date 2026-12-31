-- In-frame tab buttons for the dealer and Gambler windows.
-- Prefers Retail's TabSystemTopButtonTemplate, then falls back to custom buttons.

local addonName, ns = ...
ns = ns or {}

local Layout = ns.Layout
local Compat = ns.Compat

local Tabs = {}
ns.Tabs = Tabs

local SYSTEM_TEMPLATE = "TabSystemTopButtonTemplate"

local function textWidth(tab)
  local fontString = tab.GetFontString and tab:GetFontString()
  local width = 0
  if fontString and fontString.GetStringWidth then
    width = fontString:GetStringWidth() or 0
  end
  if width <= 0 then
    width = string.len(tab.GetText and tab:GetText() or "") * 7
  end
  return width
end

local function styleCustom(tab, selected)
  if not tab or not Compat or not Compat.ApplyBackdrop then
    return
  end
  if selected then
    Compat.ApplyBackdrop(tab, {
      bgColor = { 0.32, 0.08, 0.08, 0.96 },
      borderColor = { 1, 0.82, 0.22, 1 },
    })
  else
    Compat.ApplyBackdrop(tab, {
      bgColor = { 0.08, 0.06, 0.06, 0.72 },
      borderColor = { 0.32, 0.16, 0.16, 1 },
    })
  end
  local fontString = tab.GetFontString and tab:GetFontString()
  if fontString and fontString.SetTextColor then
    if selected then
      fontString:SetTextColor(1, 0.86, 0.35)
    else
      fontString:SetTextColor(0.72, 0.64, 0.56)
    end
  end
end

function Tabs.CreateBar(frame)
  if not frame then
    return nil
  end
  if frame.tabBar then
    return frame.tabBar
  end
  local bar = CreateFrame("Frame", nil, frame)
  bar:SetHeight(Layout.TAB_ROW_HEIGHT)
  bar:SetPoint("TOPLEFT", frame, "TOPLEFT", Layout.TAB_INSET, -Layout.TAB_TOP)
  bar:SetPoint("RIGHT", frame, "RIGHT", -Layout.TAB_INSET, 0)
  if bar.SetFrameLevel and frame.GetFrameLevel then
    bar:SetFrameLevel((frame:GetFrameLevel() or 1) + 6)
  end
  frame.tabBar = bar
  return bar
end

function Tabs.PlaceBelowBar(region, frame, xOffset)
  if not region or not frame then
    return
  end
  xOffset = tonumber(xOffset) or 0
  if frame.tabBar then
    region:SetPoint("TOPLEFT", frame.tabBar, "BOTTOMLEFT", xOffset, -Layout.TAB_CONTENT_GAP)
  else
    region:SetPoint("TOPLEFT", frame, "TOPLEFT", Layout.TAB_INSET + xOffset, -Layout.CONTENT_TOP)
  end
end

function Tabs.Create(parent, name, text, onClick)
  local tab
  local ok, created = pcall(CreateFrame, "Button", name, parent, SYSTEM_TEMPLATE)
  if ok and created then
    tab = created
    tab.ksomTabStyle = "system"
  else
    tab = Compat.CreateBackdropFrame("Button", name, parent)
    tab.ksomTabStyle = "custom"
    if tab.SetNormalFontObject then
      tab:SetNormalFontObject("GameFontNormal")
    end
    if tab.SetHighlightFontObject then
      tab:SetHighlightFontObject("GameFontHighlight")
    end
    local fontString = tab.GetFontString and tab:GetFontString()
    if fontString then
      fontString:SetPoint("CENTER")
    end
    if tab.SetHighlightTexture then
      tab:SetHighlightTexture("Interface\\Buttons\\WHITE8X8", "ADD")
      local highlight = tab.GetHighlightTexture and tab:GetHighlightTexture()
      if highlight and highlight.SetVertexColor then
        highlight:SetVertexColor(1, 0.82, 0.22, 0.16)
      end
    end
  end
  tab:SetText(text or "")
  if tab.ksomTabStyle == "custom" then
    tab:SetHeight(Layout.TAB_HEIGHT)
  elseif (tab.GetHeight and (tab:GetHeight() or 0) or 0) < Layout.TAB_HEIGHT then
    tab:SetHeight(Layout.TAB_HEIGHT)
  end
  tab:SetScript("OnClick", onClick)
  Tabs.SetSelected(tab, false)
  return tab
end

function Tabs.SetSelected(tab, selected)
  if not tab then
    return
  end
  selected = selected and true or false
  tab.ksomSelected = selected
  if tab.ksomTabStyle == "system" then
    if tab.SetTabSelected then
      tab:SetTabSelected(selected)
      return
    end
    if tab.SetSelected then
      tab:SetSelected(selected)
      return
    end
  end
  if tab.ksomTabStyle == "custom" then
    tab:SetHeight(selected and (Layout.TAB_HEIGHT + Layout.TAB_SELECTED_EXTRA) or Layout.TAB_HEIGHT)
  end
  styleCustom(tab, selected)
end

function Tabs.Layout(frame)
  if not frame or not frame.tabs then
    return
  end
  local bar = frame.tabBar or Tabs.CreateBar(frame)
  local rowHeight = Layout.TAB_ROW_HEIGHT
  for i = 1, #frame.tabs do
    local tab = frame.tabs[i]
    local height = tab.GetHeight and tab:GetHeight() or Layout.TAB_HEIGHT
    if tab.ksomTabStyle == "custom" then
      height = tab.ksomSelected and (Layout.TAB_HEIGHT + Layout.TAB_SELECTED_EXTRA) or Layout.TAB_HEIGHT
      tab:SetHeight(height)
    elseif height < Layout.TAB_HEIGHT then
      height = Layout.TAB_HEIGHT
      tab:SetHeight(height)
    end
    if height > rowHeight then
      rowHeight = height
    end
    tab:SetWidth(Layout.TabButtonWidth(textWidth(tab)))
    tab:ClearAllPoints()
    if i == 1 then
      tab:SetPoint("TOPLEFT", bar, "TOPLEFT", 0, 0)
    else
      tab:SetPoint("LEFT", frame.tabs[i - 1], "RIGHT", Layout.TAB_GAP, 0)
    end
  end
  if bar and bar.SetHeight then
    bar:SetHeight(rowHeight)
  end
end

function Tabs.Select(frame, tabId)
  if not frame or not frame.tabs then
    return
  end
  for i = 1, #frame.tabs do
    local tab = frame.tabs[i]
    Tabs.SetSelected(tab, tab.tabId == tabId)
  end
  Tabs.Layout(frame)
end
