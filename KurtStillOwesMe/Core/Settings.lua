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

Settings.VERSION = 4
Settings.OLD_DEFAULT_WAGER = 10000
Settings.OLD_DEFAULT_CASINO_NAME = "Kurt Still Owes Me"

Settings.DEFAULT_CASINO_NAME = "Kurt Owes Me Gold"
Settings.CASINO_NAME_MAX = 32
Settings.DEFAULT_DEALER_NAME = "Kurt"
Settings.DEALER_NAME_MAX = 24
Settings.DEFAULT_DEALER_TITLE = "Undermine casino dealer"
Settings.DEALER_TITLE_MAX = 40
Settings.DEFAULT_BAN_LIST_NAME = "Kurt List"
Settings.BAN_LIST_NAME_MAX = 24
Settings.DEFAULT_CASINO_ICON = 134400
Settings.CUSTOM_IMAGE_INTERFACE = "Interface\\KSOMCasino.tga"
Settings.CUSTOM_IMAGE_ADDON = "Interface\\AddOns\\KurtStillOwesMe\\Custom\\casino.tga"

Settings.PICTURE_SOURCES = {
  {
    value = "kurt",
    label = "Kurt",
    explanation = "Uses Kurt's current portrait from the addon Media folder.",
  },
  {
    value = "player",
    label = "My character portrait",
    explanation = "Uses your character portrait and refreshes it when that portrait changes.",
  },
  {
    value = "icon",
    label = "Pick an icon",
    explanation = "Opens an icon picker. The chosen icon is saved and shown on the Dealer tab.",
  },
  {
    value = "custom",
    label = "Custom image",
    explanation = "Uses your own square .tga. Follow the steps in the help box. If the file is missing, Kurt is shown instead.",
  },
}

Settings.CUSTOM_IMAGE_HELP = table.concat({
  "Custom image steps:",
  "1. Make a square image, for example 256x256.",
  "2. Save or convert it as an uncompressed 32-bit .tga.",
  "3. Preferred path, which survives CurseForge addon updates:",
  "   World of Warcraft\\_retail_\\Interface\\KSOMCasino.tga",
  "4. Addon-folder path:",
  "   World of Warcraft\\_retail_\\Interface\\AddOns\\KurtStillOwesMe\\Custom\\casino.tga",
  "   Create the Custom folder if it is missing. The file name must be exactly casino.tga.",
  "5. Fully restart World of Warcraft the first time. /reload is not enough for a new texture file.",
  "6. Then select Custom image here.",
  "",
  "If the file is missing, the portrait falls back to Kurt.",
  "",
  "Tradeoff: KSOMCasino.tga in Interface\\ stays after a CurseForge update, but it sits outside the addon folder. casino.tga inside KurtStillOwesMe\\Custom\\ is easier to find, but CurseForge updates may wipe files inside the addon folder. Back up the image before updating either way.",
}, "\n")

Settings.ROLES = {
  { value = "dealer", label = "Dealer" },
  { value = "gambler", label = "Gambler" },
}

Settings.GAME_MODES = {
  { value = "highlow", label = "High-Low" },
  { value = "deathroll", label = "Deathroll" },
}

Settings.DEATHROLL_FIRST = {
  { value = "coin", label = "Coin flip" },
  { value = "order", label = "Entry order" },
}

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
    label = "Flavor lines",
    tooltip = "Add one dealer one-liner to the open announcement. Later round messages stay plain.",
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
    key = "gameMode",
    kind = "choice",
    default = "highlow",
    choices = Settings.GAME_MODES,
    label = "Default game mode",
    tooltip = "High-Low is the usual table. Deathroll is classic 1v1.",
  },
  {
    key = "deathrollStart",
    kind = "number",
    default = 0,
    min = 0,
    max = 1000000,
    step = 100,
    label = "Deathroll starting roll",
    tooltip = "0 uses the wager as the first /roll range. Otherwise this is the starting roll, capped at 1,000,000.",
  },
  {
    key = "deathrollFirst",
    kind = "choice",
    default = "coin",
    choices = Settings.DEATHROLL_FIRST,
    label = "Deathroll first player",
    tooltip = "Coin flip, or whoever typed 1 first.",
  },
  {
    key = "autoCloseEntries",
    kind = "boolean",
    default = true,
    label = "Auto-close entries",
    tooltip = "Close entries and start rolls when the entry timer runs out. Deathroll still waits for Start Rolls once two players are in.",
  },
  {
    key = "entryTime",
    kind = "number",
    default = 30,
    min = 15,
    max = 120,
    step = 5,
    label = "Entry time",
    tooltip = "Seconds players have to type 1 after Open Entries. From 15 to 120. Default 30.",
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
    label = "Show casino portrait",
    tooltip = "Show or hide the casino picture on the Dealer tab.",
  },
  {
    key = "showMinimapButton",
    kind = "boolean",
    default = true,
    label = "Show minimap button",
    tooltip = "Show the gold coin button on the minimap. This applies to dealers and gamblers.",
  },
  {
    key = "role",
    kind = "choice",
    default = "dealer",
    choices = Settings.ROLES,
    label = "Default role",
    tooltip = "Gambler puts the Gambler tab first. Dealer puts the Dealer tab first. Every tab stays visible.",
  },
  {
    key = "gamblerMode",
    kind = "boolean",
    default = true,
    label = "Gambler mode",
    tooltip = "Show the Gambler window so you can follow and play a round without typing every command.",
  },
  {
    key = "autoOpenGambler",
    kind = "boolean",
    default = true,
    label = "Auto-open when a game starts",
    tooltip = "Open the Gambler window when another player's addon opens a game in your group or guild.",
  },
  {
    key = "dealerCollects",
    kind = "boolean",
    default = false,
    panel = "debts",
    label = "Dealer collects payments",
    tooltip = "Match incoming gold to open debts even when the dealer was not the winner.",
  },
  {
    key = "debtOverdueDays",
    kind = "number",
    default = 7,
    min = 1,
    max = 30,
    step = 1,
    panel = "debts",
    label = "Unpaid deadline (days)",
    tooltip = "A gold debt that stays unpaid or partial past this many days can be added to the ban list.",
  },
  {
    key = "autoAddNonPayers",
    kind = "boolean",
    default = true,
    panel = "debts",
    label = "Auto-add non-payers to the ban list",
    tooltip = "When a debt stays unpaid past the deadline, add the loser to the ban list. Turn this off to use the one-click suggestion instead.",
  },
  {
    key = "announcePayments",
    kind = "boolean",
    default = false,
    panel = "debts",
    label = "Announce payments publicly",
    tooltip = "Post a public payment line when flavor lines are on. Off by default.",
  },
  {
    key = "kurtListAnnounce",
    kind = "boolean",
    default = true,
    label = "Ban list public line",
    tooltip = "When a banned player tries to enter, post the dealer's short public line once per round.",
  },
  {
    key = "showWagerPopup",
    kind = "boolean",
    default = true,
    label = "Show wager pop-up",
    tooltip = "Show a live entrant list while a round is open. Rolls appear next to each name.",
  },
  {
    key = "showLootRollPopup",
    kind = "boolean",
    default = true,
    label = "Loot-style roll pop-up",
    tooltip = "When rolls open, show a group-loot style dice pop-up for a locked-in entrant who still needs to roll. /ksom testroll previews the animation.",
  },
  {
    key = "announcePlug",
    kind = "boolean",
    default = true,
    label = "Post CurseForge ad (every 5 rounds)",
    tooltip = "Post the CurseForge download line on the 1st opened round, then every 5th round after that. Cancel never posts the ad. Turn this off to hide it.",
  },
  {
    key = "casinoName",
    kind = "string",
    default = Settings.DEFAULT_CASINO_NAME,
    maxLength = Settings.CASINO_NAME_MAX,
    panel = "casino",
    label = "Casino name",
    tooltip = "Name shown on the dealer window and in chat announcements.",
  },
  {
    key = "dealerName",
    kind = "string",
    default = Settings.DEFAULT_DEALER_NAME,
    maxLength = Settings.DEALER_NAME_MAX,
    panel = "casino",
    label = "Dealer name",
    tooltip = "Name shown on the dealer subtitle and in front of the dealer's chat lines.",
  },
  {
    key = "dealerTitle",
    kind = "string",
    default = Settings.DEFAULT_DEALER_TITLE,
    maxLength = Settings.DEALER_TITLE_MAX,
    panel = "casino",
    label = "Dealer title",
    tooltip = "Title shown after the dealer name on the dealer window.",
  },
  {
    key = "banListName",
    kind = "string",
    default = Settings.DEFAULT_BAN_LIST_NAME,
    maxLength = Settings.BAN_LIST_NAME_MAX,
    panel = "casino",
    label = "Ban list name",
    tooltip = "Name shown on the ban-list tab, buttons, and public chat line. The default is Kurt List.",
  },
  {
    key = "pictureSource",
    kind = "choice",
    default = "kurt",
    choices = Settings.PICTURE_SOURCES,
    panel = "casino",
    label = "Picture source",
    tooltip = "Portrait shown on the Dealer tab.",
  },
  {
    key = "casinoIcon",
    kind = "number",
    default = Settings.DEFAULT_CASINO_ICON,
    min = 1,
    max = 9999999,
    step = 1,
    panel = "casino",
    label = "Casino icon",
    tooltip = "Icon file ID used when Picture source is Pick an icon.",
  },
  {
    key = "allowTabs",
    kind = "boolean",
    default = false,
    label = "Allow tabs",
    tooltip = "Let the dealer put a loser's gold on tab, up to the max tab per player.",
  },
  {
    key = "maxTabPerPlayer",
    kind = "number",
    default = 10000,
    min = 1,
    max = 1000000,
    step = 100,
    label = "Max tab per player",
    tooltip = "Most gold one player can owe on tab.",
  },
  {
    key = "blockOverTabLimit",
    kind = "boolean",
    default = false,
    label = "Block joins over the tab limit",
    tooltip = "Off warns a player who is over the tab limit. On also blocks them from joining.",
  },
  {
    key = "uiScale",
    kind = "number",
    default = 1,
    min = 0.75,
    max = 2,
    step = 0.05,
    label = "UI scale",
    tooltip = "Scale every Kurt Owes Me Gold window. 1 is the normal size.",
  },
  {
    key = "textSize",
    kind = "number",
    default = 1,
    min = 0.8,
    max = 1.5,
    step = 0.05,
    label = "Text size",
    tooltip = "Scale addon text without changing the window size. 1 is the normal size.",
  },
  {
    key = "popupScaleFollowUI",
    kind = "boolean",
    default = true,
    label = "Pop-up scale follows UI scale",
    tooltip = "On uses the UI scale for the wager pop-up. Off uses the pop-up scale below.",
  },
  {
    key = "popupScale",
    kind = "number",
    default = 1,
    min = 0.75,
    max = 2,
    step = 0.05,
    label = "Pop-up scale",
    tooltip = "Scale for the wager pop-up when it does not follow the UI scale.",
  },
  {
    key = "showWinnerPopup",
    kind = "boolean",
    default = true,
    label = "Show winner pop-up",
    tooltip = "Show a winner pop-up when a round ends.",
  },
  {
    key = "winnerPopupSeconds",
    kind = "number",
    default = 0,
    min = 0,
    max = 60,
    step = 1,
    label = "Winner pop-up auto-close",
    tooltip = "Seconds before the winner pop-up closes. 0 leaves it open until you close it.",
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

Settings.POPUP_DEFAULTS = {
  popupPoint = "CENTER",
  popupRelativePoint = "CENTER",
  popupX = 220,
  popupY = 40,
  popupWidth = 0,
  popupHeight = 0,
  popupSized = false,
}

Settings.WINNER_DEFAULTS = {
  winnerPoint = "CENTER",
  winnerRelativePoint = "CENTER",
  winnerX = 0,
  winnerY = 40,
  winnerWidth = 320,
  winnerHeight = 220,
  winnerSized = false,
}

Settings.LOOT_ROLL_DEFAULTS = {
  lootRollPoint = "TOP",
  lootRollRelativePoint = "TOP",
  lootRollX = 0,
  lootRollY = -140,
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
  for key, value in pairs(Settings.POPUP_DEFAULTS) do
    defaults[key] = value
  end
  for key, value in pairs(Settings.WINNER_DEFAULTS) do
    defaults[key] = value
  end
  for key, value in pairs(Settings.LOOT_ROLL_DEFAULTS) do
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
  if option.kind == "string" then
    return Settings.SanitizeCasinoName(value, option)
  end
  if value == nil then
    return option.default
  end
  return value
end

function Settings.SanitizeCasinoName(value, option)
  option = option or Settings.GetOption("casinoName") or {}
  local fallback = option.default or Settings.DEFAULT_CASINO_NAME
  local maxLength = option.maxLength or Settings.CASINO_NAME_MAX
  if type(value) ~= "string" then
    return fallback
  end
  value = value:gsub("^%s+", ""):gsub("%s+$", "")
  value = value:gsub("[%c|]", "")
  if value == "" then
    return fallback
  end
  if #value > maxLength then
    value = value:sub(1, maxLength)
  end
  return value
end

function Settings.PictureExplanation(source)
  for i = 1, #Settings.PICTURE_SOURCES do
    if Settings.PICTURE_SOURCES[i].value == source then
      return Settings.PICTURE_SOURCES[i].explanation
    end
  end
  return Settings.PICTURE_SOURCES[1].explanation
end

function Settings.ResolveCustomImage(existsFn)
  existsFn = existsFn or function()
    return false
  end
  if existsFn(Settings.CUSTOM_IMAGE_INTERFACE) then
    return Settings.CUSTOM_IMAGE_INTERFACE, false
  end
  if existsFn(Settings.CUSTOM_IMAGE_ADDON) then
    return Settings.CUSTOM_IMAGE_ADDON, false
  end
  return nil, true
end

function Settings.ResolvePortrait(settings, existsFn)
  settings = settings or {}
  local source = Settings.SanitizeValue("pictureSource", settings.pictureSource or "kurt")
  if source == "player" then
    return { kind = "player", fallback = false }
  end
  if source == "icon" then
    local icon = Settings.SanitizeValue("casinoIcon", settings.casinoIcon or Settings.DEFAULT_CASINO_ICON)
    return { kind = "icon", icon = icon, fallback = false }
  end
  if source == "custom" then
    local path, missing = Settings.ResolveCustomImage(existsFn)
    if path then
      return { kind = "texture", path = path, fallback = false }
    end
    return { kind = "kurt", fallback = true }
  end
  return { kind = "kurt", fallback = false }
end

function Settings.WindowTitle(casinoName)
  return Settings.SanitizeCasinoName(casinoName)
end

function Settings.DealerName(value)
  return Settings.SanitizeCasinoName(value, Settings.GetOption("dealerName"))
end

function Settings.DealerTitle(value)
  return Settings.SanitizeCasinoName(value, Settings.GetOption("dealerTitle"))
end

function Settings.BanListName(value)
  return Settings.SanitizeCasinoName(value, Settings.GetOption("banListName"))
end

function Settings.DealerSubtitle(settings)
  settings = settings or {}
  return Settings.DealerName(settings.dealerName) .. "  ·  " .. Settings.DealerTitle(settings.dealerTitle)
end

function Settings.DealerSubtitlePlain(settings)
  settings = settings or {}
  return Settings.DealerName(settings.dealerName) .. " " .. Settings.DealerTitle(settings.dealerTitle)
end

-- True when a second font string is repeating the dealer name and title.
function Settings.IsDuplicateSubtitle(text, settings)
  text = tostring(text or ""):gsub("^%s+", ""):gsub("%s+$", "")
  if text == "" then
    return false
  end
  local subtitle = Settings.DealerSubtitle(settings)
  local plain = Settings.DealerSubtitlePlain(settings)
  if text == plain then
    return true
  end
  local compact = text:gsub("%s+", "")
  local compactSubtitle = subtitle:gsub("%s+", "")
  local compactPlain = plain:gsub("%s+", "")
  if compact == compactSubtitle .. compactPlain or compact == compactSubtitle .. compactSubtitle then
    return true
  end
  if text ~= subtitle and text:find(subtitle, 1, true) and text:find(plain, 1, true) then
    return true
  end
  return false
end

function Settings.FlavorCheckboxLabel(dealerName)
  return Settings.DealerName(dealerName) .. "'s flavor lines"
end

-- Replace the dealer persona name in user-facing text. Brand names stay put:
-- Kurt Owes Me Gold, Kurt Still Owes Me, Kurt List, KurtStillOwesMe, and /kurt.
function Settings.ApplyPersona(text, dealerName)
  if type(text) ~= "string" or text == "" then
    return text
  end
  dealerName = Settings.DealerName(dealerName)
  local protected = {
    { "Kurt Owes Me Gold", "\1KOMG\1" },
    { "Kurt Still Owes Me", "\1KSOME\1" },
    { "KurtStillOwesMe", "\1KSOMDB\1" },
    { "Kurt List", "\1KLIST\1" },
    { "/kurt", "\1KURTCMD\1" },
  }
  for i = 1, #protected do
    text = text:gsub(protected[i][1], protected[i][2])
  end
  text = text:gsub("Kurt's", dealerName .. "'s")
  text = text:gsub("Kurt", dealerName)
  for i = 1, #protected do
    text = text:gsub(protected[i][2], protected[i][1])
  end
  return text
end

function Settings.ExclusiveChoice(choices, selected)
  local checked = {}
  choices = choices or {}
  for i = 1, #choices do
    local value = choices[i].value or choices[i]
    checked[value] = value == selected
  end
  return checked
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

  local previousVersion = tonumber(settings.settingsVersion) or 0

  for key, defaultValue in pairs(Settings.DEFAULTS) do
    if settings[key] == nil then
      if type(defaultValue) == "table" then
        local copy = {}
        for nestedKey, nestedValue in pairs(defaultValue) do
          copy[nestedKey] = nestedValue
        end
        settings[key] = copy
      else
        settings[key] = defaultValue
      end
    elseif type(defaultValue) == "table" and type(settings[key]) == "table" then
      for nestedKey, nestedValue in pairs(defaultValue) do
        if settings[key][nestedKey] == nil then
          settings[key][nestedKey] = nestedValue
        end
      end
    end
  end

  -- The minimap button always uses the gold coin. Drop any old icon choice.
  settings.minimapIconSource = nil

  for i = 1, #Settings.SCHEMA do
    local key = Settings.SCHEMA[i].key
    settings[key] = Settings.SanitizeValue(key, settings[key])
  end
  sanitizeWindow(settings)

  -- Version 2: the old default was 10000. A later slider-min bug could also
  -- save 2, the minimum wager. Bump those leftovers to the /roll maximum.
  -- Leave any other custom wager alone, including a later deliberate 2.
  if previousVersion < 2 then
    if settings.defaultWager == Settings.OLD_DEFAULT_WAGER or settings.defaultWager == 2 then
      settings.defaultWager = Settings.DEFAULTS.defaultWager
    end
  end

  -- Version 3: rename the old default casino name. Leave custom names alone.
  if previousVersion < 3 and settings.casinoName == Settings.OLD_DEFAULT_CASINO_NAME then
    settings.casinoName = Settings.DEFAULT_CASINO_NAME
  end

  -- Version 4 recovery of split per-character settings runs in Database.Init.
  -- The version is stamped here so a standalone migrate still saves it.
  settings.settingsVersion = Settings.VERSION
  if settings.role ~= "dealer" and settings.role ~= "gambler" then
    settings.role = nil
  end
  return settings
end

-- Role is per character. A character with no setup yet sees the wizard once.
function Settings.ApplyRoleDefault(settings, freshInstall)
  settings = settings or {}
  if settings.setupDone then
    settings.needsRolePrompt = false
    settings.roleChosen = true
    if settings.role ~= "dealer" and settings.role ~= "gambler" then
      settings.role = "dealer"
    end
    return settings
  end
  settings.needsRolePrompt = true
  settings.roleChosen = false
  if freshInstall and settings.role ~= "dealer" and settings.role ~= "gambler" then
    settings.role = nil
  end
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

function Settings.ClampScale(value, fallback)
  value = tonumber(value)
  if not value then
    return fallback or 1
  end
  if value < 0.75 then
    return 0.75
  end
  if value > 2 then
    return 2
  end
  return math.floor(value * 20 + 0.5) / 20
end

function Settings.ClampTextSize(value)
  value = tonumber(value)
  if not value then
    return 1
  end
  if value < 0.8 then
    return 0.8
  end
  if value > 1.5 then
    return 1.5
  end
  return math.floor(value * 20 + 0.5) / 20
end

function Settings.PopupScale(settings)
  settings = settings or {}
  if settings.popupScaleFollowUI ~= false then
    return Settings.ClampScale(settings.uiScale, 1)
  end
  return Settings.ClampScale(settings.popupScale, 1)
end

function Settings.ApplySizingReset(settings)
  settings = settings or {}
  settings.uiScale = 1
  settings.textSize = 1
  settings.popupScaleFollowUI = true
  settings.popupScale = 1
  return settings
end

function Settings.ApplyPopupReset(settings)
  settings = settings or {}
  local popup = Settings.POPUP_DEFAULTS
  settings.popupPoint = popup.popupPoint
  settings.popupRelativePoint = popup.popupRelativePoint
  settings.popupX = popup.popupX
  settings.popupY = popup.popupY
  settings.popupWidth = 0
  settings.popupHeight = 0
  settings.popupSized = false
  return settings
end

local addonName, ns = ...
if type(ns) == "table" then
  ns.Settings = Settings
else
  _G.KSOM_Settings = Settings
end

return Settings
