-- Data-driven addon settings: defaults, validation, and migration.
-- No WoW UI APIs: this file can be loaded and unit-tested outside the game.
--
-- How to add a setting later:
-- 1. Add one row to Settings.SCHEMA below (key, kind, default, label, tooltip).
-- 2. If the value needs a limit, set min/max/step or choices on that same row.
-- 3. Read it in game code with Database.Settings().yourKey, or Settings.Get("yourKey").
-- 4. Add a migration assertion in tests/settings_spec.lua if the default matters.
-- The Options panel is built from SCHEMA, so a new checkbox, slider, or dropdown
-- appears automatically after /reload.

local Settings = {}

Settings.VERSION = 1

Settings.CHANNELS = {
  { value = "RAID", label = "Raid" },
  { value = "PARTY", label = "Party" },
  { value = "GUILD", label = "Guild" },
  { value = "SAY", label = "Say" },
}

-- Panel options. Position and size are saved separately and are not listed here.
Settings.SCHEMA = {
  {
    key = "flavor",
    kind = "boolean",
    default = true,
    label = "Kurt's flavor lines",
    tooltip = "Add Kurt's casino one-liners to chat announcements.",
  },
  {
    key = "lastChannel",
    kind = "choice",
    default = "RAID",
    choices = Settings.CHANNELS,
    label = "Default announce channel",
    tooltip = "Channel used when a round starts and for Stats posts.",
  },
  {
    key = "defaultWager",
    kind = "number",
    default = 1000000,
    min = 2,
    max = 1000000,
    step = 100,
    label = "Default wager",
    tooltip = "Gold amount filled in when the dealer window opens. The maximum is 1,000,000 because that is the /roll limit.",
  },
  {
    key = "chatCooldown",
    kind = "number",
    default = 3,
    min = 0,
    max = 10,
    step = 0.5,
    label = "Chat button cooldown (seconds)",
    tooltip = "How long Open, Start, Remind, Finish, Cancel, and Stats ignore repeat clicks after posting.",
  },
  {
    key = "lockWindow",
    kind = "boolean",
    default = false,
    label = "Lock window position",
    tooltip = "Prevent dragging the dealer window.",
  },
  {
    key = "windowScale",
    kind = "number",
    default = 1,
    min = 0.8,
    max = 1.4,
    step = 0.05,
    label = "Window scale",
    tooltip = "Make the dealer window smaller or larger.",
  },
  {
    key = "showPortrait",
    kind = "boolean",
    default = true,
    label = "Show Kurt portrait",
    tooltip = "Show or hide Kurt's photo in the dealer window.",
  },
  {
    key = "announcePlug",
    kind = "boolean",
    default = true,
    label = "CurseForge plug on open",
    tooltip = "When entries open, also post a short CurseForge download line.",
  },
}

-- Saved window placement. These are migrated, but they are not Options controls.
Settings.WINDOW_DEFAULTS = {
  point = "CENTER",
  relativePoint = "CENTER",
  x = 0,
  y = 0,
  width = 480,
  height = 560,
}

local function copyDefaults()
  local defaults = {}
  for i = 1, #Settings.SCHEMA do
    local option = Settings.SCHEMA[i]
    defaults[option.key] = option.default
  end
  for key, value in pairs(Settings.WINDOW_DEFAULTS) do
    defaults[key] = value
  end
  defaults.settingsVersion = Settings.VERSION
  return defaults
end

Settings.DEFAULTS = copyDefaults()

local function findOption(key)
  for i = 1, #Settings.SCHEMA do
    if Settings.SCHEMA[i].key == key then
      return Settings.SCHEMA[i]
    end
  end
  return nil
end

local function choiceAllowed(option, value)
  local choices = option.choices or {}
  for i = 1, #choices do
    if choices[i].value == value then
      return true
    end
  end
  return false
end

local function clampNumber(value, option)
  value = tonumber(value)
  if not value then
    return option.default
  end
  if option.min and value < option.min then
    value = option.min
  end
  if option.max and value > option.max then
    value = option.max
  end
  return value
end

function Settings.SanitizeValue(key, value)
  local option = findOption(key)
  if not option then
    return value
  end
  if option.kind == "boolean" then
    if type(value) == "boolean" then
      return value
    end
    if value == 1 or value == "1" or value == "true" then
      return true
    end
    if value == 0 or value == "0" or value == "false" then
      return false
    end
    return option.default
  end
  if option.kind == "choice" then
    if choiceAllowed(option, value) then
      return value
    end
    return option.default
  end
  if option.kind == "number" then
    return clampNumber(value, option)
  end
  if value == nil then
    return option.default
  end
  return value
end

local function sanitizeWindow(settings)
  local defaults = Settings.WINDOW_DEFAULTS
  if type(settings.point) ~= "string" or settings.point == "" then
    settings.point = defaults.point
  end
  if type(settings.relativePoint) ~= "string" or settings.relativePoint == "" then
    settings.relativePoint = defaults.relativePoint
  end
  settings.x = tonumber(settings.x) or defaults.x
  settings.y = tonumber(settings.y) or defaults.y
  settings.width = tonumber(settings.width) or defaults.width
  settings.height = tonumber(settings.height) or defaults.height
end

function Settings.Migrate(settings)
  if type(settings) ~= "table" then
    settings = {}
  end

  for key, defaultValue in pairs(Settings.DEFAULTS) do
    if settings[key] == nil then
      settings[key] = defaultValue
    end
  end

  for i = 1, #Settings.SCHEMA do
    local key = Settings.SCHEMA[i].key
    settings[key] = Settings.SanitizeValue(key, settings[key])
  end
  sanitizeWindow(settings)
  settings.settingsVersion = Settings.VERSION
  return settings
end

function Settings.GetOption(key)
  return findOption(key)
end

function Settings.ApplyWindowReset(settings)
  if type(settings) ~= "table" then
    settings = {}
  end
  local window = Settings.WINDOW_DEFAULTS
  settings.point = window.point
  settings.relativePoint = window.relativePoint
  settings.x = window.x
  settings.y = window.y
  settings.width = window.width
  settings.height = window.height
  settings.windowScale = Settings.DEFAULTS.windowScale
  return settings
end

local addonName, ns = ...
if type(ns) == "table" then
  ns.Settings = Settings
else
  _G.KSOM_Settings = Settings
end

return Settings
