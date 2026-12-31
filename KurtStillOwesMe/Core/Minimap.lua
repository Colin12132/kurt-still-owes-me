-- Minimap button math for Kurt Owes Me Gold.
-- No WoW UI APIs: this file can be loaded and unit-tested outside the game.

local Minimap = {}

Minimap.DEFAULT_ANGLE = 220
Minimap.DEFAULT_RADIUS = 80
Minimap.DEFAULT_ICON = 134400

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

function Minimap.Icon(settings)
  settings = settings or {}
  if settings.pictureSource == "icon" then
    local icon = tonumber(settings.casinoIcon)
    if icon and icon > 0 then
      return icon
    end
  end
  return Minimap.DEFAULT_ICON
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
