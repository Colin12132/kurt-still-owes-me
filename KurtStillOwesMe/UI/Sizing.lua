-- Live UI scale and text size for every addon frame.

local addonName, ns = ...
ns = ns or {}

local Database = ns.Database
local Settings = ns.Settings
local Fonts = ns.Fonts
local Layout = ns.Layout

local Sizing = {}
ns.Sizing = Sizing

local roots = {}

function Sizing.Register(frame)
  if not frame then
    return
  end
  for i = 1, #roots do
    if roots[i] == frame then
      return
    end
  end
  roots[#roots + 1] = frame
end

function Sizing.UIScale()
  local settings = Database.Settings()
  if Settings and Settings.ClampScale then
    return Settings.ClampScale(settings.uiScale, 1)
  end
  return Layout.ClampUIScale(settings.uiScale)
end

function Sizing.TextSize()
  local settings = Database.Settings()
  if Settings and Settings.ClampTextSize then
    return Settings.ClampTextSize(settings.textSize)
  end
  return Layout.ClampTextSize(settings.textSize)
end

function Sizing.PopupScale()
  local settings = Database.Settings()
  if Settings and Settings.PopupScale then
    return Settings.PopupScale(settings)
  end
  return Sizing.UIScale()
end

local function clampFrame(frame)
  if not frame then
    return
  end
  if frame.SetClampedToScreen then
    frame:SetClampedToScreen(true)
  end
  if frame.GetLeft and frame.GetLeft() and UIParent and frame.SetPoint then
    local left, bottom = frame:GetLeft(), frame:GetBottom()
    local right, top = frame:GetRight(), frame:GetTop()
    local parentWidth = UIParent:GetWidth() or 0
    local parentHeight = UIParent:GetHeight() or 0
    if left and right and (left < 0 or right > parentWidth or (bottom and bottom < 0) or (top and top > parentHeight)) then
      local point, _, relativePoint, x, y = frame:GetPoint(1)
      frame:ClearAllPoints()
      frame:SetPoint(point or "CENTER", UIParent, relativePoint or "CENTER", x or 0, y or 0)
    end
  end
end

function Sizing.ApplyTooltip(tooltip)
  tooltip = tooltip or GameTooltip
  if tooltip and tooltip.SetScale then
    tooltip:SetScale(Sizing.UIScale())
  end
end

function Sizing.RestoreTooltip(tooltip)
  tooltip = tooltip or GameTooltip
  if tooltip and tooltip.SetScale then
    tooltip:SetScale(1)
  end
end

local KNOWN_FRAMES = {
  "KurtStillOwesMeFrame",
  "KSOMWagerPopup",
  "KSOMWinnerPopup",
  "KSOMLootRollPopup",
  "KSOMSetupWizard",
  "KSOMFlavorEditor",
  "KSOMExportFrame",
  "KSOMRolePrompt",
  "KSOMIconPicker",
  "KSOMCasinoSettingsCanvas",
  "KSOMStatsFilterMenu",
  "KSOMDebtMenu",
  "KSOMEntrantMenu",
  "KSOMKurtListEntryMenu",
  "KSOMKurtListReasonPopup",
  "KSOMBnetFriendPicker",
}

local function collectKnown()
  for i = 1, #KNOWN_FRAMES do
    local frame = _G[KNOWN_FRAMES[i]]
    if frame then
      Sizing.Register(frame)
    end
  end
end

function Sizing.Apply()
  collectKnown()
  local textSize = Sizing.TextSize()
  if Fonts and Fonts.ApplySize then
    Fonts.ApplySize(textSize)
  end
  local uiScale = Sizing.UIScale()
  local popupScale = Sizing.PopupScale()
  local popup = ns.WagerPopup and ns.WagerPopup.GetFrame and ns.WagerPopup.GetFrame()
  for i = 1, #roots do
    local frame = roots[i]
    if frame and frame.SetScale then
      local winner = ns.WinnerPopup and _G.KSOMWinnerPopup
      local loot = ns.LootRollPopup and ns.LootRollPopup.GetFrame and ns.LootRollPopup.GetFrame()
      if frame == popup or frame == winner or frame == loot then
        frame:SetScale(popupScale)
      elseif frame == (ns.UI and ns.UI.GetFrame and ns.UI.GetFrame()) then
        local windowScale = tonumber(Database.Settings().windowScale) or 1
        frame:SetScale(uiScale * windowScale)
      else
        frame:SetScale(uiScale)
      end
      clampFrame(frame)
    end
    if Fonts and Fonts.Walk then
      Fonts.Walk(frame)
    end
  end
  if ns.UI and ns.UI.LayoutTabs then
    ns.UI.LayoutTabs()
  end
  if ns.UI and ns.UI.LayoutDealerControls then
    ns.UI.LayoutDealerControls()
  end
  if ns.WagerPopup and ns.WagerPopup.ApplyLayout then
    ns.WagerPopup.ApplyLayout()
  end
  if ns.MinimapButton and ns.MinimapButton.ApplyVisibility then
    ns.MinimapButton.ApplyVisibility()
  end
  local main = ns.UI and ns.UI.GetFrame and ns.UI.GetFrame()
  if main and main.statsPanel and main.statsPanel:IsShown() and ns.StatsTab and ns.StatsTab.Refresh then
    ns.StatsTab.Refresh(main)
  end
end

return Sizing
