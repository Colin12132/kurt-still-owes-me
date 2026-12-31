-- In-frame tab buttons for the dealer and Gambler windows.
-- Custom buttons keep a flat selected state without Blizzard tab glow art.

local addonName, ns = ...
ns = ns or {}

local Layout = ns.Layout
local Compat = ns.Compat

local Tabs = {}
ns.Tabs = Tabs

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

local function hideTemplateArt(tab)
  if not tab then
    return
  end
  local keys = {
    "Left", "Middle", "Right",
    "LeftActive", "MiddleActive", "RightActive",
    "LeftHighlight", "MiddleHighlight", "RightHighlight",
    "LeftDisabled", "MiddleDisabled", "RightDisabled",
    "SquareBackground", "SquareBackgroundActive", "SquareBackgroundActiveGlow",
  }
  for i = 1, #keys do
    local texture = tab[keys[i]]
    if texture and texture.Hide then
      texture:Hide()
      if texture.SetAlpha then
        texture:SetAlpha(0)
      end
    end
  end
  if tab.Text and tab.GetFontString and tab:GetFontString() and tab.Text ~= tab:GetFontString() then
    tab.Text:Hide()
  end
  -- Button highlight textures often collapse into a thin bar. Hover uses the backdrop instead.
  if tab.GetHighlightTexture then
    local highlight = tab:GetHighlightTexture()
    if highlight then
      highlight:Hide()
      if highlight.SetAlpha then
        highlight:SetAlpha(0)
      end
      if highlight.SetTexture then
        highlight:SetTexture(nil)
      end
    end
  end
  if tab.HighlightTexture and tab.HighlightTexture.Hide then
    tab.HighlightTexture:Hide()
  end
end

local function styleCustom(tab, selected, hover)
  if not tab then
    return
  end
  hideTemplateArt(tab)
  if Compat and Compat.ApplyBackdrop then
    if selected then
      Compat.ApplyBackdrop(tab, {
        bgColor = { 0.20, 0.16, 0.12, 0.96 },
        borderColor = { 0.28, 0.22, 0.16, 1 },
      })
    elseif hover then
      Compat.ApplyBackdrop(tab, {
        bgColor = { 0.16, 0.14, 0.13, 0.94 },
        borderColor = { 0.28, 0.24, 0.20, 1 },
      })
    else
      Compat.ApplyBackdrop(tab, {
        bgColor = { 0.08, 0.07, 0.07, 0.82 },
        borderColor = { 0.18, 0.16, 0.15, 1 },
      })
    end
  end
  if tab.selectedLine then
    tab.selectedLine:SetShown(selected and true or false)
  end
  local fontString = tab.GetFontString and tab:GetFontString()
  if fontString and fontString.SetTextColor then
    if selected then
      fontString:SetTextColor(1, 0.84, 0.38)
    elseif hover then
      fontString:SetTextColor(0.95, 0.93, 0.88)
    else
      fontString:SetTextColor(0.78, 0.76, 0.72)
    end
  end
end

function Tabs.EnsureTitleBar(frame)
  if not frame then
    return nil
  end
  local titleBar = frame.ksomTitleBar
  if not titleBar then
    titleBar = CreateFrame("Frame", nil, frame)
    titleBar:EnableMouse(false)
    frame.ksomTitleBar = titleBar
  end
  -- Fixed title-bar height. Never read the window height for this anchor.
  titleBar:ClearAllPoints()
  titleBar:SetHeight(Layout.TITLE_BAR_HEIGHT or 21)
  titleBar:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
  titleBar:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, 0)
  return titleBar
end

function Tabs.AnchorBar(frame)
  local bar = frame and frame.tabBar
  if not bar then
    return
  end
  local titleBar = Tabs.EnsureTitleBar(frame)
  local anchor = Layout.TabBarAnchor and Layout.TabBarAnchor() or {
    point = "TOPLEFT",
    relativePoint = "BOTTOMLEFT",
    x = Layout.TAB_INSET,
    y = -(Layout.TAB_TITLE_GAP or 5),
  }
  bar:ClearAllPoints()
  local textSize = ns.Sizing and ns.Sizing.TextSize and ns.Sizing.TextSize() or 1
  bar:SetHeight(Layout.Scaled and Layout.Scaled(Layout.TAB_ROW_HEIGHT, textSize) or Layout.TAB_ROW_HEIGHT)
  -- Always the same relative anchor. Resize must not recompute this from height.
  bar:SetPoint(anchor.point, titleBar, anchor.relativePoint, anchor.x, anchor.y)
  bar:SetPoint("RIGHT", frame, "RIGHT", -Layout.TAB_INSET, 0)
end

function Tabs.CreateBar(frame)
  if not frame then
    return nil
  end
  if frame.tabBar then
    Tabs.AnchorBar(frame)
    return frame.tabBar
  end
  local bar = CreateFrame("Frame", nil, frame)
  frame.tabBar = bar
  if bar.SetFrameLevel and frame.GetFrameLevel then
    bar:SetFrameLevel((frame:GetFrameLevel() or 1) + 6)
  end
  Tabs.AnchorBar(frame)
  return bar
end

function Tabs.PlaceTitleButton(frame, button)
  if not frame or not button then
    return
  end
  local size = Layout.TITLE_BUTTON_SIZE or 17
  button:SetSize(size, size)
  button:ClearAllPoints()
  local close = frame.CloseButton
  if close then
    button:SetPoint("RIGHT", close, "LEFT", -(Layout.TITLE_BUTTON_GAP or 3), 0)
    if button.SetHitRectInsets then
      button:SetHitRectInsets(0, 0, 0, 0)
    end
    if button.SetFrameLevel and close.GetFrameLevel then
      button:SetFrameLevel((close:GetFrameLevel() or 1) + 1)
    end
  else
    button:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -26, -2)
  end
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
  local tab = Compat.CreateBackdropFrame("Button", name, parent)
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
  hideTemplateArt(tab)
  local line = tab:CreateTexture(nil, "OVERLAY")
  line:SetHeight(2)
  line:SetPoint("BOTTOMLEFT", tab, "BOTTOMLEFT", 2, 1)
  line:SetPoint("BOTTOMRIGHT", tab, "BOTTOMRIGHT", -2, 1)
  line:SetColorTexture(1, 0.82, 0.28, 1)
  line:Hide()
  tab.selectedLine = line
  tab:SetText(text or "")
  local textSize = ns.Sizing and ns.Sizing.TextSize and ns.Sizing.TextSize() or 1
  tab:SetHeight(Layout.Scaled and Layout.Scaled(Layout.TAB_HEIGHT, textSize) or Layout.TAB_HEIGHT)
  tab:SetScript("OnClick", onClick)
  tab:SetScript("OnEnter", function(self)
    styleCustom(self, self.ksomSelected, not self.ksomSelected)
  end)
  tab:SetScript("OnLeave", function(self)
    styleCustom(self, self.ksomSelected, false)
  end)
  Tabs.SetSelected(tab, false)
  return tab
end

function Tabs.SetSelected(tab, selected)
  if not tab then
    return
  end
  selected = selected and true or false
  tab.ksomSelected = selected
  local textSize = ns.Sizing and ns.Sizing.TextSize and ns.Sizing.TextSize() or 1
  tab:SetHeight(Layout.Scaled and Layout.Scaled(Layout.TAB_HEIGHT, textSize) or Layout.TAB_HEIGHT)
  if tab.Enable then
    tab:Enable()
  end
  styleCustom(tab, selected)
end

function Tabs.Layout(frame)
  if not frame or not frame.tabs then
    return
  end
  local bar = frame.tabBar or Tabs.CreateBar(frame)
  Tabs.AnchorBar(frame)
  if frame.gearButton then
    Tabs.PlaceTitleButton(frame, frame.gearButton)
  end
  if frame.CloseButton and frame.CloseButton.SetPoint then
    frame.CloseButton:ClearAllPoints()
    frame.CloseButton:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 1, 0)
  end
  if bar and bar.SetHeight then
    local textSize = ns.Sizing and ns.Sizing.TextSize and ns.Sizing.TextSize() or 1
    bar:SetHeight(Layout.Scaled and Layout.Scaled(Layout.TAB_ROW_HEIGHT, textSize) or Layout.TAB_ROW_HEIGHT)
  end
  for i = 1, #frame.tabs do
    local tab = frame.tabs[i]
    local textSize = ns.Sizing and ns.Sizing.TextSize and ns.Sizing.TextSize() or 1
    tab:SetHeight(Layout.Scaled and Layout.Scaled(Layout.TAB_HEIGHT, textSize) or Layout.TAB_HEIGHT)
    tab:SetWidth(Layout.TabButtonWidth(textWidth(tab)))
    tab:ClearAllPoints()
    if i == 1 then
      tab:SetPoint("TOPLEFT", bar, "TOPLEFT", 0, 0)
    else
      tab:SetPoint("LEFT", frame.tabs[i - 1], "RIGHT", Layout.TAB_GAP, 0)
    end
    styleCustom(tab, tab.ksomSelected, false)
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
