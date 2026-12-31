-- Automated tests for Kurt Still Owes Me settings defaults and migration.
-- Run from the repository root: lua tests/settings_spec.lua

local function scriptDir()
  local source = debug.getinfo(1, "S").source
  if source:sub(1, 1) == "@" then
    source = source:sub(2)
  end
  return source:match("^(.*)[/\\]") or "."
end

local ROOT = scriptDir() .. "/.."
local Settings = dofile(ROOT .. "/KurtStillOwesMe/Core/Settings.lua")

local passed = 0
local failed = 0

local function fail(name, message)
  failed = failed + 1
  io.stderr:write("FAIL  " .. name .. " — " .. message .. "\n")
end

local function ok(name, condition, message)
  if condition then
    passed = passed + 1
    io.stdout:write("PASS  " .. name .. "\n")
  else
    fail(name, message or "assertion failed")
  end
end

local function eq(name, actual, expected)
  if actual == expected then
    passed = passed + 1
    io.stdout:write("PASS  " .. name .. "\n")
  else
    fail(name, "expected " .. tostring(expected) .. ", got " .. tostring(actual))
  end
end

do
  eq("flavor defaults on", Settings.DEFAULTS.flavor, true)
  eq("default channel is raid", Settings.DEFAULTS.lastChannel, "RAID")
  eq("default wager is the /roll maximum", Settings.DEFAULTS.defaultWager, 1000000)
  eq("default chat cooldown is 3", Settings.DEFAULTS.chatCooldown, 3)
  eq("window starts unlocked", Settings.DEFAULTS.lockWindow, false)
  eq("default window scale is 1", Settings.DEFAULTS.windowScale, 1)
  eq("portrait defaults on", Settings.DEFAULTS.showPortrait, true)
  eq("curseforge plug defaults on", Settings.DEFAULTS.announcePlug, true)
  eq("settings version is 1", Settings.DEFAULTS.settingsVersion, 1)
  ok("schema is a list the options panel can walk", type(Settings.SCHEMA) == "table" and #Settings.SCHEMA >= 8)
end

do
  local settings = Settings.Migrate({})
  eq("empty table gets flavor default", settings.flavor, true)
  eq("empty table gets raid channel", settings.lastChannel, "RAID")
  eq("empty table gets the new default wager", settings.defaultWager, 1000000)
  eq("empty table gets 3 second cooldown", settings.chatCooldown, 3)
  eq("empty table gets unlocked window", settings.lockWindow, false)
  eq("empty table gets scale 1", settings.windowScale, 1)
  eq("empty table shows portrait", settings.showPortrait, true)
  eq("empty table turns the curseforge plug on", settings.announcePlug, true)
  eq("empty table gets centered point", settings.point, "CENTER")
  eq("empty table gets default width", settings.width, 480)
  eq("empty table gets default height", settings.height, 560)
  eq("empty table is stamped with current version", settings.settingsVersion, 1)
end

do
  local settings = Settings.Migrate({
    flavor = false,
    lastChannel = "GUILD",
    defaultWager = 2500,
    point = "TOPLEFT",
    relativePoint = "TOPLEFT",
    x = 40,
    y = -20,
    width = 500,
    height = 600,
  })
  eq("existing flavor off is kept", settings.flavor, false)

  local optedOut = Settings.Migrate({ announcePlug = false })
  eq("existing curseforge plug off is kept", optedOut.announcePlug, false)
  eq("existing guild channel is kept", settings.lastChannel, "GUILD")
  eq("existing wager is kept", settings.defaultWager, 2500)
  eq("existing window point is kept", settings.point, "TOPLEFT")
  eq("existing window x is kept", settings.x, 40)
  eq("existing window width is kept", settings.width, 500)
  eq("missing cooldown is filled for old saves", settings.chatCooldown, 3)
  eq("missing lock flag is filled for old saves", settings.lockWindow, false)
  eq("missing scale is filled for old saves", settings.windowScale, 1)
  eq("missing portrait flag is filled for old saves", settings.showPortrait, true)
  eq("missing curseforge plug is filled on for old saves", settings.announcePlug, true)
  eq("migrated save is stamped with current version", settings.settingsVersion, 1)
end

do
  local settings = Settings.Migrate({
    flavor = "yes",
    lastChannel = "YELL",
    defaultWager = "nope",
    chatCooldown = 99,
    windowScale = 0.1,
    lockWindow = 1,
    showPortrait = 0,
    width = "wide",
    x = "left",
  })
  eq("invalid flavor text falls back to default", settings.flavor, true)
  eq("unknown channel falls back to raid", settings.lastChannel, "RAID")
  eq("invalid wager falls back to default", settings.defaultWager, 1000000)
  eq("cooldown above max is clamped", settings.chatCooldown, 10)
  eq("scale below min is clamped", settings.windowScale, 0.8)
  eq("truthy lock value becomes true", settings.lockWindow, true)
  eq("zero portrait value becomes false", settings.showPortrait, false)
  eq("invalid width falls back to default", settings.width, 480)
  eq("invalid x falls back to default", settings.x, 0)
end

do
  eq("sanitize keeps a valid channel", Settings.SanitizeValue("lastChannel", "SAY"), "SAY")
  eq("sanitize rejects a bad channel", Settings.SanitizeValue("lastChannel", "WHISPER"), "RAID")
  eq("sanitize clamps a tiny wager", Settings.SanitizeValue("defaultWager", 1), 2)
  eq("sanitize clamps a wager above the roll cap", Settings.SanitizeValue("defaultWager", 9999999), 1000000)

  local unchangedOldDefault = Settings.Migrate({ defaultWager = 10000 })
  eq("saved 10000 wager is kept because a custom choice cannot be distinguished", unchangedOldDefault.defaultWager, 10000)
  eq("sanitize clamps cooldown below zero", Settings.SanitizeValue("chatCooldown", -4), 0)
end

do
  local settings = {
    point = "TOPLEFT",
    relativePoint = "TOPLEFT",
    x = 40,
    y = -20,
    width = 600,
    height = 700,
    windowScale = 1.4,
    flavor = false,
    defaultWager = 2500,
  }
  Settings.ApplyWindowReset(settings)
  eq("reset restores default window scale", settings.windowScale, Settings.DEFAULTS.windowScale)
  eq("reset restores default width", settings.width, Settings.WINDOW_DEFAULTS.width)
  eq("reset restores default height", settings.height, Settings.WINDOW_DEFAULTS.height)
  eq("reset restores centered point", settings.point, "CENTER")
  eq("reset restores zero x", settings.x, 0)
  eq("reset leaves flavor alone", settings.flavor, false)
  eq("reset leaves default wager alone", settings.defaultWager, 2500)
end

io.stdout:write(string.format("\n%d passed, %d failed\n", passed, failed))
if failed > 0 then
  os.exit(1)
end
