local addonName, ns = ...
ns = ns or {}

local Database = ns.Database
local Settings = ns.Settings
local MinimapMath = ns.Minimap
local SettingsPanel = ns.SettingsPanel
local UI = ns.UI
local Compat = ns.Compat
local Gambler = ns.Gambler
local GamblerUI = ns.GamblerUI

local MinimapButton = {}
ns.MinimapButton = MinimapButton

local BUTTON_NAME = "KurtOwesMeGold"
local dataObject
local fallbackButton

local function addonTitle()
  return Settings and Settings.DEFAULT_CASINO_NAME or "Kurt Owes Me Gold"
end

local function fillTooltip(tooltip)
  if not tooltip then
    return
  end
  tooltip:AddLine(addonTitle())
  tooltip:AddLine("Left-click to open the dealer or Gambler window.", 1, 1, 1)
  tooltip:AddLine("Right-click to open settings.", 1, 1, 1)
end

local function handleClick(mouseButton)
  if mouseButton == "RightButton" then
    if SettingsPanel and SettingsPanel.Open then
      SettingsPanel.Open()
    end
    return
  end
  local dealing = Gambler and Gambler.IsDealing and Gambler.IsDealing(ns.engine)
  local gamblerOn = Database.Settings().gamblerMode ~= false
  if not dealing and gamblerOn and GamblerUI and GamblerUI.Toggle then
    GamblerUI.Toggle()
    return
  end
  if UI and UI.Toggle then
    UI.Toggle()
  end
end

local function libraries()
  if type(LibStub) ~= "table" then
    return nil, nil
  end
  return LibStub("LibDataBroker-1.1", true), LibStub("LibDBIcon-1.0", true)
end

local function minimapDb()
  return MinimapMath.EnsureDb(Database.Settings())
end

local function textureExists(path)
  if Compat and Compat.TextureExists then
    return Compat.TextureExists(path)
  end
  return true
end

local function resolveIcon()
  return MinimapMath.ResolveIcon(Database.Settings(), textureExists)
end

local function cropIcon(texture, resolved)
  if not texture then
    return
  end
  if resolved and resolved.kind == "coin" then
    local crop = MinimapMath.FULL_CROP or { 0, 1, 0, 1 }
    if texture.SetTexCoord then
      texture:SetTexCoord(crop[1], crop[2], crop[3], crop[4])
    end
    if texture.SetMask then
      pcall(texture.SetMask, texture, "")
    end
    return
  end
  if resolved and resolved.kind == "icon" then
    if texture.SetTexCoord then
      texture:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    end
    if texture.SetMask and MinimapMath.ICON_MASK then
      texture:SetMask(MinimapMath.ICON_MASK)
    end
    return
  end
  local crop = MinimapMath.ICON_CROP
  if texture.SetTexCoord and crop then
    texture:SetTexCoord(crop[1], crop[2], crop[3], crop[4])
  end
  if texture.SetMask and MinimapMath.ICON_MASK then
    texture:SetMask(MinimapMath.ICON_MASK)
  end
end

local function applyTexture(texture, resolved)
  if not texture or not resolved then
    return
  end
  if resolved.kind == "player" and SetPortraitTexture then
    SetPortraitTexture(texture, "player")
  else
    texture:SetTexture(resolved.texture)
  end
  cropIcon(texture, resolved)
end

local function updateCompartmentIcon(resolved)
  if not AddonCompartmentFrame or type(AddonCompartmentFrame.registeredAddons) ~= "table" then
    return
  end
  local title = addonTitle()
  local icon = resolved and resolved.texture
  local updated = false
  for i = 1, #AddonCompartmentFrame.registeredAddons do
    local entry = AddonCompartmentFrame.registeredAddons[i]
    if entry and (entry.text == title or entry.text == BUTTON_NAME) then
      entry.icon = icon
      updated = true
    end
  end
  if updated and AddonCompartmentFrame.UpdateDisplay then
    AddonCompartmentFrame:UpdateDisplay()
  end
end

local function minimapRadius()
  if Minimap and Minimap.GetWidth then
    return (Minimap:GetWidth() / 2) + 5
  end
  return MinimapMath.DEFAULT_RADIUS
end

local function updateFallbackPosition()
  if not fallbackButton or not Minimap then
    return
  end
  local db = minimapDb()
  local x, y = MinimapMath.ButtonOffset(db.minimapPos, minimapRadius())
  fallbackButton:ClearAllPoints()
  fallbackButton:SetPoint("CENTER", Minimap, "CENTER", x, y)
end

local function saveFallbackDrag()
  if not fallbackButton or not Minimap or not GetCursorPosition then
    return
  end
  local mx, my = Minimap:GetCenter()
  local cx, cy = GetCursorPosition()
  local scale = Minimap:GetEffectiveScale() or 1
  cx, cy = cx / scale, cy / scale
  local db = minimapDb()
  db.minimapPos = MinimapMath.AngleFromDelta(cx - mx, cy - my)
  Database.Settings().minimapAngle = db.minimapPos
  updateFallbackPosition()
end

local function createFallback()
  if fallbackButton or not Minimap then
    return fallbackButton
  end

  fallbackButton = CreateFrame("Button", "KurtOwesMeGoldMinimapButton", Minimap)
  fallbackButton:SetSize(32, 32)
  fallbackButton:SetFrameStrata("MEDIUM")
  fallbackButton:SetFrameLevel(8)
  fallbackButton:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  fallbackButton:RegisterForDrag("LeftButton")
  fallbackButton:SetMovable(true)

  local icon = fallbackButton:CreateTexture(nil, "BACKGROUND")
  icon:SetSize(20, 20)
  icon:SetPoint("CENTER", 0, 1)
  cropIcon(icon, resolveIcon())
  fallbackButton.icon = icon

  local border = fallbackButton:CreateTexture(nil, "OVERLAY")
  border:SetSize(53, 53)
  border:SetPoint("TOPLEFT")
  border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")

  fallbackButton:SetScript("OnClick", function(_, mouseButton)
    handleClick(mouseButton)
  end)
  fallbackButton:SetScript("OnDragStart", function(self)
    self:SetScript("OnUpdate", saveFallbackDrag)
  end)
  fallbackButton:SetScript("OnDragStop", function(self)
    self:SetScript("OnUpdate", nil)
    saveFallbackDrag()
  end)
  fallbackButton:SetScript("OnEnter", function(self)
    if not GameTooltip then
      return
    end
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:ClearLines()
    fillTooltip(GameTooltip)
    GameTooltip:Show()
  end)
  fallbackButton:SetScript("OnLeave", function()
    if GameTooltip then
      GameTooltip:Hide()
    end
  end)
  return fallbackButton
end

function MinimapButton.UpdateIcon()
  local resolved = resolveIcon()
  if dataObject then
    dataObject.icon = resolved.texture
    dataObject.iconCoords = resolved.kind == "coin" and (MinimapMath.FULL_CROP or { 0, 1, 0, 1 }) or MinimapMath.ICON_CROP
  end
  local _, iconLib = libraries()
  local ldbButton = iconLib and iconLib.GetMinimapButton and iconLib:GetMinimapButton(BUTTON_NAME)
  if ldbButton and ldbButton.icon then
    applyTexture(ldbButton.icon, resolved)
  end
  if fallbackButton and fallbackButton.icon then
    applyTexture(fallbackButton.icon, resolved)
  end
  updateCompartmentIcon(resolved)
end

function MinimapButton.ApplyVisibility()
  local db = minimapDb()
  local _, iconLib = libraries()
  if iconLib and iconLib:IsRegistered(BUTTON_NAME) then
    if db.hide then
      iconLib:Hide(BUTTON_NAME)
    else
      iconLib:Show(BUTTON_NAME)
    end
    iconLib:Refresh(BUTTON_NAME, db)
  elseif fallbackButton then
    fallbackButton:SetShown(not db.hide)
    if not db.hide then
      updateFallbackPosition()
    end
  end
  MinimapButton.UpdateIcon()
end

function MinimapButton.Create()
  local ldb, iconLib = libraries()
  local db = minimapDb()
  if ldb and iconLib then
    if not dataObject then
      dataObject = ldb:NewDataObject(BUTTON_NAME, {
        type = "launcher",
        text = addonTitle(),
        icon = resolveIcon().texture,
        iconCoords = resolveIcon().kind == "coin" and (MinimapMath.FULL_CROP or { 0, 1, 0, 1 }) or MinimapMath.ICON_CROP,
        OnClick = function(_, mouseButton)
          handleClick(mouseButton)
        end,
        OnTooltipShow = fillTooltip,
      })
    end
    if not iconLib:IsRegistered(BUTTON_NAME) then
      iconLib:Register(BUTTON_NAME, dataObject, db)
    end
    MinimapButton.ApplyVisibility()
    return dataObject
  end

  createFallback()
  MinimapButton.ApplyVisibility()
  return fallbackButton
end

function MinimapButton.Toggle()
  local settings = Database.Settings()
  settings.showMinimapButton = not (settings.showMinimapButton ~= false)
  MinimapButton.Create()
  MinimapButton.ApplyVisibility()
  if ns.SettingsPanel and ns.SettingsPanel.SyncSetting then
    ns.SettingsPanel.SyncSetting("showMinimapButton")
  end
  return settings.showMinimapButton
end

function KurtOwesMeGold_OnAddonCompartmentClick(_, mouseButton)
  handleClick(mouseButton)
end

function KurtOwesMeGold_OnAddonCompartmentEnter(_, menuButtonFrame)
  if not GameTooltip then
    return
  end
  GameTooltip:SetOwner(menuButtonFrame, "ANCHOR_LEFT")
  GameTooltip:ClearLines()
  fillTooltip(GameTooltip)
  GameTooltip:Show()
end

function KurtOwesMeGold_OnAddonCompartmentLeave()
  if GameTooltip then
    GameTooltip:Hide()
  end
end

return MinimapButton
