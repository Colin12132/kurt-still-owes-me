-- Minimap button math for Kurt Owes Me Gold.
-- No WoW UI APIs: this file can be loaded and unit-tested outside the game.

local Minimap = {}

Minimap.DEFAULT_ANGLE = 220
Minimap.DEFAULT_RADIUS = 80
Minimap.COIN_TEXTURE = "Interface\\AddOns\\KurtStillOwesMe\\Media\\minimap_coin.tga"
Minimap.COIN_TEXTURE_NO_EXT = "Interface\\AddOns\\KurtStillOwesMe\\Media\\minimap_coin"
Minimap.DEFAULT_ICON = Minimap.COIN_TEXTURE
Minimap.CASINO_FALLBACK_ICON = 134400
Minimap.KURT_TEXTURE = "Interface\\AddOns\\KurtStillOwesMe\\Media\\kurt.tga"
Minimap.KURT_TEXTURE_NO_EXT = "Interface\\AddOns\\KurtStillOwesMe\\Media\\kurt"
Minimap.CUSTOM_IMAGE_INTERFACE = "Interface\\KSOMCasino.tga"
Minimap.CUSTOM_IMAGE_ADDON = "Interface\\AddOns\\KurtStillOwesMe\\Custom\\casino.tga"
Minimap.ICON_MASK = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
Minimap.ICON_CROP = { 0.08, 0.92, 0.08, 0.92 }
Minimap.FULL_CROP = { 0, 1, 0, 1 }
Minimap.ICON_SOURCES = {
  { value = "coin", label = "Gold coin" },
  { value = "casino", label = "Casino picture" },
}

function Minimap.NormalizeAngle(angle)
  angle = tonumber(angle) or Minimap.DEFAULT_ANGLE
  angle = angle % 360
  if angle < 0 then
    angle = angle + 360
  end
  return angle
end

function Minimap.ButtonOffset(angle, radius)
  angle = Minimap.NormalizeAngle(angle)
  radius = tonumber(radius) or Minimap.DEFAULT_RADIUS
  local radians = math.rad(angle)
  return math.cos(radians) * radius, math.sin(radians) * radius
end

function Minimap.AngleFromDelta(dx, dy)
  dx = tonumber(dx) or 0
  dy = tonumber(dy) or 0
  if dx == 0 and dy == 0 then
    return Minimap.DEFAULT_ANGLE
  end
  local angle = math.deg(math.atan2(dy, dx))
  return Minimap.NormalizeAngle(angle)
end

local function textureExists(existsFn, path)
  if type(existsFn) ~= "function" then
    return true
  end
  return existsFn(path) and true or false
end

local function kurtPortrait(existsFn)
  if textureExists(existsFn, Minimap.KURT_TEXTURE) then
    return Minimap.KURT_TEXTURE
  end
  if textureExists(existsFn, Minimap.KURT_TEXTURE_NO_EXT) then
    return Minimap.KURT_TEXTURE_NO_EXT
  end
  return nil
end

function Minimap.NormalizeIconSource(source)
  if source == "casino" then
    return "casino"
  end
  return "coin"
end

function Minimap.ResolveCasinoIcon(settings, existsFn)
  settings = settings or {}
  local source = settings.pictureSource
  if source == "icon" then
    local icon = tonumber(settings.casinoIcon)
    if icon and icon > 0 then
      return { kind = "icon", texture = icon }
    end
    return { kind = "default", texture = Minimap.CASINO_FALLBACK_ICON }
  end
  if source == "custom" then
    if textureExists(existsFn, Minimap.CUSTOM_IMAGE_INTERFACE) then
      return { kind = "texture", texture = Minimap.CUSTOM_IMAGE_INTERFACE }
    end
    if textureExists(existsFn, Minimap.CUSTOM_IMAGE_ADDON) then
      return { kind = "texture", texture = Minimap.CUSTOM_IMAGE_ADDON }
    end
    return { kind = "default", texture = Minimap.CASINO_FALLBACK_ICON }
  end
  if source == "player" then
    return { kind = "player", texture = kurtPortrait(existsFn) or Minimap.CASINO_FALLBACK_ICON }
  end
  if source == "kurt" then
    local texture = kurtPortrait(existsFn)
    if texture then
      return { kind = "texture", texture = texture }
    end
    return { kind = "default", texture = Minimap.CASINO_FALLBACK_ICON }
  end
  return { kind = "default", texture = Minimap.CASINO_FALLBACK_ICON }
end

function Minimap.ResolveIcon(settings, existsFn)
  settings = settings or {}
  if Minimap.NormalizeIconSource(settings.minimapIconSource) ~= "casino" then
    if textureExists(existsFn, Minimap.COIN_TEXTURE) then
      return { kind = "coin", texture = Minimap.COIN_TEXTURE }
    end
    if textureExists(existsFn, Minimap.COIN_TEXTURE_NO_EXT) then
      return { kind = "coin", texture = Minimap.COIN_TEXTURE_NO_EXT }
    end
    return { kind = "coin", texture = Minimap.COIN_TEXTURE }
  end
  return Minimap.ResolveCasinoIcon(settings, existsFn)
end

function Minimap.Icon(settings, existsFn)
  return Minimap.ResolveIcon(settings, existsFn).texture
end

function Minimap.EnsureDb(settings)
  settings = settings or {}
  if type(settings.minimap) ~= "table" then
    settings.minimap = {}
  end
  local db = settings.minimap
  if db.minimapPos == nil then
    db.minimapPos = Minimap.NormalizeAngle(settings.minimapAngle)
  else
    db.minimapPos = Minimap.NormalizeAngle(db.minimapPos)
  end
  settings.minimapAngle = db.minimapPos
  db.hide = settings.showMinimapButton == false
  return db
end

local addonName, ns = ...
if type(ns) == "table" then
  ns.Minimap = Minimap
else
  _G.KSOM_Minimap = Minimap
end

return Minimap
