-- Kurt List (blacklist) name rules and entry checks.
-- No WoW UI APIs: this file can be loaded and unit-tested outside the game.
--
-- Entries are stored by character key so a later Battle.net match can sit
-- beside the same record. This version matches character Name-Realm only.
-- The addon cannot see BattleTags for strangers, so it does not ban by Bnet.

local KurtList = {}

KurtList.DEFAULT_REASON = "Didn't pay"
KurtList.PUBLIC_LINE = "Kurt: You're on the Kurt List, pal. Pay up first."

local function trim(value)
  if type(value) ~= "string" then
    return ""
  end
  return (value:gsub("^%s+", ""):gsub("%s+$", ""))
end

local function titleCase(value)
  value = string.lower(trim(value):gsub("%s+", ""))
  if value == "" then
    return ""
  end
  return value:sub(1, 1):upper() .. value:sub(2)
end

function KurtList.NormalizeRealm(realm)
  realm = trim(realm or "")
  realm = realm:gsub("%s+", "")
  if realm == "" then
    return nil
  end
  return titleCase(realm)
end

function KurtList.Split(fullName)
  local cleaned = trim(fullName or "")
  local name, realm = cleaned:match("^([^%-]+)%-(.+)$")
  if name then
    return trim(name), trim(realm)
  end
  return cleaned, nil
end

-- Returns display name "Name-Realm", match key, and a future-proof record stub.
function KurtList.Normalize(fullName, dealerRealm)
  local name, realm = KurtList.Split(fullName)
  name = titleCase(name)
  if name == "" then
    return nil, "Enter a character name."
  end
  realm = KurtList.NormalizeRealm(realm) or KurtList.NormalizeRealm(dealerRealm)
  if not realm then
    return nil, "Add a realm, or use this while logged in so the dealer realm can be filled in."
  end
  local display = name .. "-" .. realm
  local key = string.lower(name) .. "-" .. string.lower(realm)
  return display, key
end

function KurtList.EmptyList()
  return {}
end

function KurtList.Migrate(list)
  if type(list) ~= "table" then
    return {}
  end
  local migrated = {}
  for key, entry in pairs(list) do
    if type(entry) == "table" and type(entry.name) == "string" then
      local display, matchKey = KurtList.Normalize(entry.name, entry.realm)
      if display then
        migrated[matchKey] = {
          name = display,
          reason = (type(entry.reason) == "string" and trim(entry.reason) ~= "" and trim(entry.reason)) or KurtList.DEFAULT_REASON,
          added = tonumber(entry.added) or nil,
          date = entry.date,
          match = entry.match or { kind = "character", key = matchKey },
          bnet = entry.bnet,
        }
      end
    elseif type(key) == "string" and type(entry) == "string" then
      local display, matchKey = KurtList.Normalize(entry)
      if display then
        migrated[matchKey] = {
          name = display,
          reason = KurtList.DEFAULT_REASON,
          match = { kind = "character", key = matchKey },
        }
      end
    end
  end
  return migrated
end

function KurtList.Find(list, fullName, dealerRealm)
  list = list or {}
  local display, key = KurtList.Normalize(fullName, dealerRealm)
  if not key then
    -- A roll or chat name may already include a realm. If normalize failed
    -- because no dealer realm was given, try the raw name only.
    local name, realm = KurtList.Split(fullName)
    if realm then
      display, key = KurtList.Normalize(name .. "-" .. realm, realm)
    end
  end
  if not key then
    return nil
  end
  return list[key], key, display
end

function KurtList.IsBanned(list, fullName, dealerRealm)
  local entry = KurtList.Find(list, fullName, dealerRealm)
  return entry ~= nil, entry
end

function KurtList.Add(list, fullName, reason, dealerRealm, stamp)
  list = list or {}
  local display, keyOrErr = KurtList.Normalize(fullName, dealerRealm)
  if not display then
    return false, keyOrErr
  end
  stamp = stamp or {}
  reason = trim(reason or "")
  if reason == "" then
    reason = KurtList.DEFAULT_REASON
  end
  list[keyOrErr] = {
    name = display,
    reason = reason,
    added = stamp.time,
    date = stamp.date,
    match = { kind = "character", key = keyOrErr },
    bnet = nil,
  }
  return true, list[keyOrErr]
end

function KurtList.Remove(list, fullName, dealerRealm)
  list = list or {}
  local entry, key = KurtList.Find(list, fullName, dealerRealm)
  if not entry then
    return false, "That name is not on the Kurt List."
  end
  list[key] = nil
  return true, entry
end

function KurtList.Rows(list)
  local rows = {}
  for _, entry in pairs(list or {}) do
    rows[#rows + 1] = entry
  end
  table.sort(rows, function(a, b)
    return string.lower(a.name or "") < string.lower(b.name or "")
  end)
  return rows
end

-- Entry blocking: a banned player who types 1 is not added.
function KurtList.ShouldBlockEntry(list, fullName, message, dealerRealm)
  local text = trim(message or "")
  if text ~= "1" then
    return false
  end
  return KurtList.IsBanned(list, fullName, dealerRealm)
end

function KurtList.ShouldIgnoreRoll(list, fullName, dealerRealm)
  return KurtList.IsBanned(list, fullName, dealerRealm)
end

function KurtList.AnnounceKey(fullName, dealerRealm)
  local _, key = KurtList.Normalize(fullName, dealerRealm)
  return key
end

local addonName, ns = ...
if type(ns) == "table" then
  ns.KurtList = KurtList
else
  _G.KSOM_KurtList = KurtList
end

return KurtList
