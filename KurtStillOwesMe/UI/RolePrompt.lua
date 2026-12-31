-- One-time Gambler or Dealer choice for a brand-new install.

local addonName, ns = ...
ns = ns or {}

local Database = ns.Database
local Compat = ns.Compat

local RolePrompt = {}
ns.RolePrompt = RolePrompt

local frame

local function choose(role)
  local settings = Database.Settings()
  settings.role = role == "gambler" and "gambler" or "dealer"
  settings.roleChosen = true
  settings.needsRolePrompt = false
  local Layout = ns.Layout
  if Layout and Layout.MainTab then
    settings.lastTab = Layout.MainTab(settings.role)
  end
  if frame then
    frame:Hide()
  end
  if ns.UI and ns.UI.ApplyRole then
    ns.UI.ApplyRole()
  end
  if ns.UI and ns.UI.Show then
    ns.UI.Show()
  end
end

function RolePrompt.Show()
  if frame then
    frame:Show()
    return frame
  end
  frame = CreateFrame("Frame", "KSOMRolePrompt", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
  frame:SetSize(280, 120)
  frame:SetPoint("CENTER")
  frame:SetFrameStrata("DIALOG")
  frame:EnableMouse(true)
  if frame.SetBackdrop then
    frame:SetBackdrop({
      bgFile = "Interface\\Buttons\\WHITE8X8",
      edgeFile = "Interface\\Buttons\\WHITE8X8",
      edgeSize = 1,
    })
    frame:SetBackdropColor(0.05, 0.07, 0.06, 0.96)
    frame:SetBackdropBorderColor(0.18, 0.55, 0.32, 1)
  end
  local title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  title:SetPoint("TOP", 0, -14)
  title:SetText("Choose your default role")
  local hint = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  hint:SetPoint("TOP", title, "BOTTOM", 0, -6)
  hint:SetText("You can change this later in settings.")

  local dealer = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
  dealer:SetSize(100, 22)
  dealer:SetPoint("BOTTOMLEFT", 24, 16)
  dealer:SetText("Dealer")
  dealer:SetScript("OnClick", function()
    choose("dealer")
  end)

  local gambler = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
  gambler:SetSize(100, 22)
  gambler:SetPoint("BOTTOMRIGHT", -24, 16)
  gambler:SetText("Gambler")
  gambler:SetScript("OnClick", function()
    choose("gambler")
  end)
  frame:Show()
  return frame
end

function RolePrompt.ShowIfNeeded()
  if ns.SetupWizard and ns.SetupWizard.ShowIfNeeded then
    return ns.SetupWizard.ShowIfNeeded()
  end
  local settings = Database.Settings()
  if settings and settings.needsRolePrompt then
    RolePrompt.Show()
    return true
  end
  return false
end

return RolePrompt
