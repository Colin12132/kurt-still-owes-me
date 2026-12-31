-- Per-action cooldown helper. No WoW UI APIs: this file can be unit-tested outside the game.

local Throttle = {}
Throttle.__index = Throttle

Throttle.DEFAULT_COOLDOWN = 3

local function defaultNow()
  if GetTime then
    return GetTime()
  end
  return 0
end

function Throttle.new(options)
  options = options or {}
  return setmetatable({
    cooldown = options.cooldown or Throttle.DEFAULT_COOLDOWN,
    now = options.now or defaultNow,
    stamps = {},
  }, Throttle)
end

function Throttle:Now(now)
  if now ~= nil then
    return now
  end
  if self.now then
    return self.now()
  end
  return 0
end

function Throttle:Ready(key, now)
  if not key then
    return true
  end
  local last = self.stamps[key]
  if not last then
    return true
  end
  return (self:Now(now) - last) >= self.cooldown
end

function Throttle:Remaining(key, now)
  if self:Ready(key, now) then
    return 0
  end
  local last = self.stamps[key] or 0
  local remaining = self.cooldown - (self:Now(now) - last)
  if remaining < 0 then
    return 0
  end
  return remaining
end

function Throttle:Trigger(key, now)
  if not key then
    return
  end
  self.stamps[key] = self:Now(now)
end

function Throttle:Try(key, now)
  if not self:Ready(key, now) then
    return false
  end
  self:Trigger(key, now)
  return true
end

function Throttle:Reset(key)
  if key then
    self.stamps[key] = nil
  else
    self.stamps = {}
  end
end

local addonName, ns = ...
if type(ns) == "table" then
  ns.Throttle = Throttle
else
  _G.KSOM_Throttle = Throttle
end

return Throttle
