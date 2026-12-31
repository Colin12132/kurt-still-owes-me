-- Per-character setup and personalization for Kurt Owes Me Gold.
-- SavedVariablesPerCharacter keeps a main as Dealer and alts as Gamblers.
-- Shared stats, history, debts, and the ban list stay in KurtStillOwesMeDB.
-- No WoW UI APIs: this file can be loaded and unit-tested outside the game.

local CharStore = {}

CharStore.KEYS = {
  role = true,
  setupDone = true,
  casinoName = true,
  dealerName = true,
  dealerTitle = true,
  flavor = true,
  announcePlug = true,
  autoCloseEntries = true,
  entryTime = true,
  lastChannel = true,
  lastTab = true,
  gamblerNickname = true,
  showWagerPopup = true,
  showMinimapButton = true,
}

CharStore.NICKNAME_MAX = 24
CharStore.ADDON_PREFIX = "KSOMNAME"

local function trim(value)
  if type(value) ~= "string" then
    return ""
  end
  return (value:gsub("^%s+", ""):gsub("%s+$", ""))
end

function CharStore.SanitizeNickname(value)
  value = trim(value)
  value = value:gsub("|", "")
  value = value:gsub("[%c]", "")
  if #value > CharStore.NICKNAME_MAX then
    value = value:sub(1, CharStore.NICKNAME_MAX)
  end
  return value
end

function CharStore.Ensure(charDb)
  if type(charDb) ~= "table" then
    charDb = {}
  end
  return charDb
end

function CharStore.NeedsSetup(charDb)
  charDb = CharStore.Ensure(charDb)
  return charDb.setupDone ~= true
end

function CharStore.Prefill(charDb, accountSettings)
  charDb = CharStore.Ensure(charDb)
  accountSettings = accountSettings or {}
  for key in pairs(CharStore.KEYS) do
    if key ~= "setupDone" and charDb[key] == nil and accountSettings[key] ~= nil then
      charDb[key] = accountSettings[key]
    end
  end
  if charDb.gamblerNickname == nil then
    charDb.gamblerNickname = ""
  end
  return charDb
end

function CharStore.Apply(charDb, values)
  charDb = CharStore.Ensure(charDb)
  values = values or {}
  for key in pairs(CharStore.KEYS) do
    if values[key] ~= nil then
      charDb[key] = values[key]
    end
  end
  charDb.gamblerNickname = CharStore.SanitizeNickname(charDb.gamblerNickname)
  if charDb.role ~= "gambler" then
    charDb.role = "dealer"
  end
  charDb.setupDone = true
  return charDb
end

function CharStore.Skip(charDb, accountSettings)
  charDb = CharStore.Prefill(charDb, accountSettings)
  if charDb.role ~= "dealer" and charDb.role ~= "gambler" then
    charDb.role = "dealer"
  end
  charDb.setupDone = true
  return charDb
end

-- A character that already finished setup on the account save should not see
-- the wizard again. The wizard would otherwise rewrite the draft on Finish.
function CharStore.AdoptSetup(charDb, accountSettings)
  charDb = CharStore.Ensure(charDb)
  accountSettings = accountSettings or {}
  if charDb.setupDone ~= true and accountSettings.setupDone == true then
    charDb.setupDone = true
  end
  return charDb
end

local function isDefaultValue(value, defaultValue)
  return defaultValue ~= nil and value == defaultValue
end

-- One-time recovery after the per-character split. Prefer a custom value that
-- still lives on the account table when the character table is empty or was
-- reset to the schema default. Later loads leave both tables alone.
function CharStore.Recover(charDb, accountSettings, defaults)
  charDb = CharStore.Ensure(charDb)
  accountSettings = accountSettings or {}
  defaults = defaults or {}
  if accountSettings.charSettingsRecovered then
    return charDb
  end
  for key in pairs(CharStore.KEYS) do
    if key ~= "setupDone" then
      local accountValue = accountSettings[key]
      local charValue = charDb[key]
      if accountValue ~= nil then
        if charValue == nil then
          charDb[key] = accountValue
        elseif isDefaultValue(charValue, defaults[key]) and accountValue ~= defaults[key] then
          charDb[key] = accountValue
        end
      end
    end
  end
  CharStore.AdoptSetup(charDb, accountSettings)
  accountSettings.charSettingsRecovered = true
  return charDb
end

function CharStore.DisplayName(characterName, nickname)
  characterName = trim(characterName or "")
  nickname = CharStore.SanitizeNickname(nickname)
  local short = characterName:match("^([^%-]+)") or characterName
  if nickname == "" or string.lower(nickname) == string.lower(short) then
    return short
  end
  return nickname .. " (" .. short .. ")"
end

function CharStore.EncodeNick(nickname)
  nickname = CharStore.SanitizeNickname(nickname)
  return "NICK\t" .. nickname
end

function CharStore.DecodeNick(message)
  if type(message) ~= "string" then
    return nil
  end
  local nickname = message:match("^NICK\t(.*)$")
  if nickname == nil then
    return nil
  end
  return CharStore.SanitizeNickname(nickname)
end

local addonName, ns = ...
if type(ns) == "table" then
  ns.CharStore = CharStore
else
  _G.KSOM_CharStore = CharStore
end

return CharStore
