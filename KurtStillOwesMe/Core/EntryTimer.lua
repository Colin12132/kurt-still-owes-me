-- Pure entry-countdown state. No WoW UI APIs: this file can be unit-tested outside the game.

local addonName, ns = ...
ns = ns or {}

local EntryTimer = {}
EntryTimer.__index = EntryTimer
ns.EntryTimer = EntryTimer

EntryTimer.MIN = 15
EntryTimer.MAX = 120
EntryTimer.DEFAULT = 30
EntryTimer.WARN_AT = 10

function EntryTimer.Clamp(seconds)
  seconds = tonumber(seconds) or EntryTimer.DEFAULT
  seconds = math.floor(seconds + 0.5)
  if seconds < EntryTimer.MIN then
    return EntryTimer.MIN
  end
  if seconds > EntryTimer.MAX then
    return EntryTimer.MAX
  end
  return seconds
end

function EntryTimer.RequiredEntrants(mode)
  if mode == "deathroll" then
    return 2
  end
  return 1
end

function EntryTimer.OpenSuffix(enabled, seconds)
  if not enabled then
    return ""
  end
  return " (" .. tostring(EntryTimer.Clamp(seconds)) .. "s)"
end

function EntryTimer.StatusText(base, remaining)
  base = tostring(base or "")
  remaining = tonumber(remaining)
  if not remaining then
    return base
  end
  return base .. " · " .. tostring(math.max(0, math.floor(remaining))) .. "s"
end

function EntryTimer.WarnMessage()
  return "[KSOM] Entries close in 10 seconds! Type 1 to get in."
end

function EntryTimer.ShortCancelMessage()
  return "[KSOM] Not enough players joined. Round cancelled."
end

function EntryTimer.ParseSeconds(message)
  if type(message) ~= "string" then
    return nil
  end
  local seconds = message:match("%((%d+)s%)")
  return seconds and tonumber(seconds) or nil
end

function EntryTimer.new()
  return setmetatable({
    running = false,
    remaining = 0,
    duration = EntryTimer.DEFAULT,
    mode = "highlow",
    warned = false,
    generation = 0,
  }, EntryTimer)
end

function EntryTimer:Stop()
  self.running = false
  self.remaining = 0
  self.warned = false
  self.generation = (self.generation or 0) + 1
  return self.generation
end

function EntryTimer:Start(seconds, mode)
  self:Stop()
  self.running = true
  self.duration = EntryTimer.Clamp(seconds)
  self.remaining = self.duration
  self.mode = mode == "deathroll" and "deathroll" or "highlow"
  self.warned = false
  return self.generation
end

function EntryTimer:IsRunning()
  return self.running and true or false
end

function EntryTimer:Remaining()
  if not self.running then
    return nil
  end
  return self.remaining
end

function EntryTimer:NoteEntrants(count)
  if not self.running then
    return nil
  end
  count = tonumber(count) or 0
  if self.mode == "deathroll" and count >= EntryTimer.RequiredEntrants(self.mode) then
    self:Stop()
    return "stop"
  end
  return nil
end

-- Advance one second. Returns "warn", "start", "cancel", or nil.
function EntryTimer:Tick(entrantCount)
  if not self.running then
    return nil
  end
  self.remaining = self.remaining - 1
  if self.remaining < 0 then
    self.remaining = 0
  end
  if self.remaining > 0 then
    if not self.warned and self.remaining <= EntryTimer.WARN_AT then
      self.warned = true
      return "warn"
    end
    return nil
  end

  local count = tonumber(entrantCount) or 0
  local needed = EntryTimer.RequiredEntrants(self.mode)
  self:Stop()
  if count < needed then
    return "cancel"
  end
  return "start"
end

return EntryTimer
