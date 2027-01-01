-- Minimap button math for Kurt Owes Me Gold.
-- No WoW UI APIs: this file can be loaded and unit-tested outside the game.

local Minimap = {}

Minimap.DEFAULT_ANGLE = 220
Minimap.DEFAULT_RADIUS = 80
Minimap.COIN_TEXTURE = "Interface\\AddOns\\KurtStillOwesMe\\Media\\minimap_coin.tga"
Minimap.COIN_TEXTURE_NO_EXT = "Interface\\AddOns\\KurtStillOwesMe\\Media\\minimap_coin"
Minimap.DEFAULT_ICON = Minimap.COIN_TEXTURE
Minimap.FULL_CROP = { 0, 1, 0, 1 }

function Minimap.NormalizeAngle(angle)
  angle = tonumber(angle) or Minimap.DEFAULT_ANGLE
  if angle ~= angle then
    angle = Minimap.DEFAULT_ANGLE
  end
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

function Minimap.ResolveIcon(settings, existsFn)
  -- Saved minimapIconSource values are ignored. The button always uses the gold coin.
  if textureExists(existsFn, Minimap.COIN_TEXTURE) then
    return { kind = "coin", texture = Minimap.COIN_TEXTURE }
  end
  if textureExists(existsFn, Minimap.COIN_TEXTURE_NO_EXT) then
    return { kind = "coin", texture = Minimap.COIN_TEXTURE_NO_EXT }
  end
  return { kind = "coin", texture = Minimap.COIN_TEXTURE }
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

-- One-time restore for saves whose minimap button was hidden by the
-- per-character settings split. Later deliberate hides stay hidden.
function Minimap.MigrateShow(accountSettings, charDb)
  accountSettings = accountSettings or {}
  if accountSettings.minimapShowMigrated then
    return false
  end
  accountSettings.showMinimapButton = true
  if type(charDb) == "table" then
    charDb.showMinimapButton = true
  end
  accountSettings.minimapShowMigrated = true
  Minimap.EnsureDb(accountSettings)
  return true
end

function Minimap.Shown(settings)
  settings = settings or {}
  return settings.showMinimapButton ~= false
end

-- Keep a scaled button on the minimap edge. Scale grows the button, so the
-- orbit radius shrinks by the extra half-size instead of letting it drift off.
function Minimap.ScaledRadius(minimapRadius, uiScale)
  minimapRadius = tonumber(minimapRadius) or Minimap.DEFAULT_RADIUS
  uiScale = tonumber(uiScale) or 1
  if uiScale < 0.75 then
    uiScale = 0.75
  end
  if uiScale > 2 then
    uiScale = 2
  end
  local extra = 16 * (uiScale - 1)
  local radius = minimapRadius - extra
  if radius < 40 then
    radius = 40
  end
  return radius
end

local addonName, ns = ...
if type(ns) == "table" then
  ns.Minimap = Minimap
else
  _G.KSOM_Minimap = Minimap
end

return Minimap
