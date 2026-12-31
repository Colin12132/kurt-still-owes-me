-- Shared dropdown and popup menus for the dealer window.
-- Menus stay parented to the window that opened them, and they close on
-- option click, toggle, outside click, Escape, hide, tab switch, and resize.

local addonName, ns = ...
ns = ns or {}

local Menus = {}
ns.Menus = Menus

local openMenus = {}
local catcher
local hookedOwners = {}

local function menuShown(menu)
  return menu and menu.IsShown and menu:IsShown()
end

local function mouseOver(frame)
  if not frame or not frame.IsShown or not frame:IsShown() then
    return false
  end
  if frame.IsMouseOver then
    return frame:IsMouseOver() and true or false
  end
  return false
end

local function ensureCatcher()
  if catcher or not CreateFrame then
    return catcher
  end
  catcher = CreateFrame("Button", "KSOMMenuCatcher", UIParent)
  catcher:SetAllPoints(UIParent)
  catcher:SetFrameStrata("FULLSCREEN_DIALOG")
  catcher:SetFrameLevel(1)
  catcher:EnableMouse(true)
  catcher:RegisterForClicks("AnyUp")
  catcher:SetScript("OnClick", function()
    Menus.CloseAll()
  end)
  catcher:Hide()
  if catcher.RegisterEvent then
    catcher:RegisterEvent("GLOBAL_MOUSE_DOWN")
    catcher:SetScript("OnEvent", function(self, event)
      if event ~= "GLOBAL_MOUSE_DOWN" then
        return
      end
      if self.IsShown and not self:IsShown() then
        return
      end
      for i = 1, #openMenus do
        local menu = openMenus[i]
        if menuShown(menu) then
          if mouseOver(menu) or mouseOver(menu.ksomToggle) then
            return
          end
        end
      end
      Menus.CloseAll()
    end)
  end
  return catcher
end

local function refreshCatcher()
  local anyOpen = false
  for i = 1, #openMenus do
    if menuShown(openMenus[i]) then
      anyOpen = true
      break
    end
  end
  local shield = ensureCatcher()
  if shield then
    shield:SetShown(anyOpen)
  end
end

local function remember(menu)
  for i = 1, #openMenus do
    if openMenus[i] == menu then
      return
    end
  end
  openMenus[#openMenus + 1] = menu
end

local function forget(menu)
  for i = #openMenus, 1, -1 do
    if openMenus[i] == menu then
      table.remove(openMenus, i)
    end
  end
end

local function registerEscape(menu)
  if not menu or not UISpecialFrames or not menu.GetName then
    return
  end
  local name = menu:GetName()
  if not name or name == "" then
    return
  end
  for i = 1, #UISpecialFrames do
    if UISpecialFrames[i] == name then
      return
    end
  end
  table.insert(UISpecialFrames, name)
end

function Menus.Close(menu)
  if not menu then
    return
  end
  if menu.Hide then
    menu:Hide()
  end
  forget(menu)
  refreshCatcher()
end

function Menus.CloseAll()
  for i = #openMenus, 1, -1 do
    local menu = openMenus[i]
    if menu and menu.Hide then
      menu:Hide()
    end
    openMenus[i] = nil
  end
  refreshCatcher()
end

function Menus.CloseOwner(owner)
  if not owner then
    Menus.CloseAll()
    return
  end
  for i = #openMenus, 1, -1 do
    local menu = openMenus[i]
    if menu and menu.ksomOwner == owner then
      if menu.Hide then
        menu:Hide()
      end
      table.remove(openMenus, i)
    end
  end
  refreshCatcher()
end

function Menus.Attach(menu, owner)
  if not menu then
    return menu
  end
  owner = owner or menu.ksomOwner or UIParent
  menu.ksomOwner = owner
  if menu.SetParent and owner then
    menu:SetParent(owner)
  end
  if menu.SetFrameStrata then
    menu:SetFrameStrata("FULLSCREEN_DIALOG")
  end
  if menu.SetFrameLevel and owner and owner.GetFrameLevel then
    menu:SetFrameLevel((owner:GetFrameLevel() or 1) + 40)
  end
  if menu.EnableMouse then
    menu:EnableMouse(true)
  end
  registerEscape(menu)
  if not menu.ksomMenuHooked and menu.HookScript then
    menu:HookScript("OnHide", function(self)
      forget(self)
      refreshCatcher()
    end)
    menu:HookScript("OnShow", function(self)
      remember(self)
      refreshCatcher()
    end)
    menu.ksomMenuHooked = true
  end
  if owner and owner.HookScript and not hookedOwners[owner] then
    owner:HookScript("OnHide", function()
      Menus.CloseOwner(owner)
    end)
    owner:HookScript("OnSizeChanged", function()
      Menus.CloseOwner(owner)
    end)
    hookedOwners[owner] = true
  end
  return menu
end

function Menus.Toggle(menu, toggle)
  if not menu then
    return false
  end
  menu.ksomToggle = toggle
  if menuShown(menu) then
    Menus.Close(menu)
    return false
  end
  return true
end

function Menus.Open(menu, anchor, owner, toggle)
  if not menu then
    return
  end
  Menus.CloseAll()
  Menus.Attach(menu, owner)
  menu.ksomToggle = toggle or anchor
  if menu.ClearAllPoints then
    menu:ClearAllPoints()
  end
  if anchor and menu.SetPoint then
    menu:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, 0)
  end
  if menu.Show then
    menu:Show()
  end
  remember(menu)
  refreshCatcher()
end

function Menus.OpenOrToggle(menu, anchor, owner, toggle)
  toggle = toggle or anchor
  if menu and menuShown(menu) and menu.ksomToggle == toggle then
    Menus.Close(menu)
    return false
  end
  Menus.Open(menu, anchor, owner, toggle)
  return true
end

return Menus
