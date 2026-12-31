-- Kurt List (blacklist) name rules and entry checks.
-- No WoW UI APIs: this file can be loaded and unit-tested outside the game.
--
-- Character bans match Name-Realm for anyone. Battle.net account bans match
-- only friends on the dealer's Battle.net friends list, using the friend's
-- current character from gameAccountInfo. Strangers cannot be banned by
-- BattleTag because the addon cannot see those tags.

local KurtList = {}

KurtList.DEFAULT_REASON = "Didn't pay"
KurtList.REASON_MAX = 100
KurtList.DEFAULT_LIST_NAME = "Kurt List"
KurtList.PUBLIC_BODY = "You're on the Kurt List, pal. Pay up first."
KurtList.PUBLIC_LINE = "Kurt: You're on the Kurt List, pal. Pay up first."

function KurtList.ListName(listName)
  if type(listName) == "string" and listName ~= "" then
    return listName
  end
  return KurtList.DEFAULT_LIST_NAME
end

function KurtList.PublicBody(listName)
  return "You're on the " .. KurtList.ListName(listName) .. ", pal. Pay up first."
end

function KurtList.EmptyText(listName)
  return "Nobody's on the " .. KurtList.ListName(listName) .. " yet."
end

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

function KurtList.SanitizeReason(reason)
  reason = trim(reason or "")
  reason = reason:gsub("[%c]", "")
  if reason == "" then
    return KurtList.DEFAULT_REASON
  end
  if #reason > KurtList.REASON_MAX then
    reason = reason:sub(1, KurtList.REASON_MAX)
  end
  return reason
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
function KurtList.CombineNameRealm(nameText, realmText, dealerRealm)
  local name, embeddedRealm = KurtList.Split(nameText)
  name = trim(name)
  local realm = trim(realmText or "")
  if realm == "" then
    realm = embeddedRealm or dealerRealm
  end
  if name == "" then
    return nil, "Enter a character name."
  end
  if realm and trim(realm) ~= "" then
    return name .. "-" .. realm
  end
  return name
end

function KurtList.PrepareAdd(list, nameText, realmText, dealerRealm, listName)
  local combined, combineErr = KurtList.CombineNameRealm(nameText, realmText, dealerRealm)
  if not combined then
    return nil, combineErr, "empty"
  end
  local display, keyOrErr = KurtList.Normalize(combined, dealerRealm)
  if not display then
    return nil, keyOrErr, "invalid"
  end
  if list and list[keyOrErr] then
    return display, "That name is already on the " .. KurtList.ListName(listName) .. ". Update the reason instead.", "exists", keyOrErr
  end
  return display, keyOrErr, nil
end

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

function KurtList.BnetKey(accountID, battleTag)
  if accountID ~= nil and tostring(accountID) ~= "" then
    return "bnet:" .. tostring(accountID)
  end
  if type(battleTag) == "string" and trim(battleTag) ~= "" then
    return "bnettag:" .. string.lower(trim(battleTag))
  end
  return nil
end

function KurtList.Migrate(list)
  if type(list) ~= "table" then
    return {}
  end
  local migrated = {}
  for key, entry in pairs(list) do
    if type(entry) == "table" and entry.bnet and (entry.match and entry.match.kind == "bnet" or entry.bnet.bnetAccountID or entry.bnet.battleTag) then
      local bnetKey = KurtList.BnetKey(entry.bnet.bnetAccountID, entry.bnet.battleTag)
      if bnetKey then
        migrated[bnetKey] = {
          name = entry.name or entry.bnet.battleTag or bnetKey,
          reason = KurtList.SanitizeReason(entry.reason),
          added = tonumber(entry.added) or nil,
          date = entry.date,
          match = {
            kind = "bnet",
            bnetAccountID = entry.bnet.bnetAccountID,
            battleTag = entry.bnet.battleTag,
          },
          bnet = {
            bnetAccountID = entry.bnet.bnetAccountID,
            battleTag = entry.bnet.battleTag,
          },
        }
      end
    elseif type(entry) == "table" and type(entry.name) == "string" then
      local display, matchKey = KurtList.Normalize(entry.name, entry.realm)
      if display then
        migrated[matchKey] = {
          name = display,
          reason = KurtList.SanitizeReason(entry.reason),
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

function KurtList.CharacterKey(characterName, realmName, dealerRealm)
  if type(characterName) ~= "string" or trim(characterName) == "" then
    return nil
  end
  local full = characterName
  if realmName and trim(realmName) ~= "" then
    full = characterName .. "-" .. realmName
  end
  local _, key = KurtList.Normalize(full, dealerRealm)
  return key
end

function KurtList.FriendCharacters(friend, dealerRealm)
  local keys = {}
  if type(friend) ~= "table" then
    return keys
  end
  local accounts = {}
  if type(friend.gameAccountInfo) == "table" then
    accounts[#accounts + 1] = friend.gameAccountInfo
  end
  if type(friend.gameAccounts) == "table" then
    for i = 1, #friend.gameAccounts do
      accounts[#accounts + 1] = friend.gameAccounts[i]
    end
  end
  for i = 1, #accounts do
    local info = accounts[i]
    if type(info) == "table" then
      local realm = info.realmName or info.realmDisplayName
      local key = KurtList.CharacterKey(info.characterName, realm, dealerRealm)
      if key then
        keys[key] = true
      end
    end
  end
  return keys
end

function KurtList.FindFriendForCharacter(friends, fullName, dealerRealm)
  if type(friends) ~= "table" then
    return nil
  end
  local _, wantKey = KurtList.Normalize(fullName, dealerRealm)
  if not wantKey then
    return nil
  end
  for i = 1, #friends do
    local friend = friends[i]
    local keys = KurtList.FriendCharacters(friend, dealerRealm)
    if keys[wantKey] then
      return friend
    end
  end
  return nil
end

function KurtList.FindBnetBan(list, friend)
  if type(list) ~= "table" or type(friend) ~= "table" then
    return nil
  end
  local key = KurtList.BnetKey(friend.bnetAccountID, friend.battleTag)
  if key and list[key] then
    return list[key], key
  end
  if friend.battleTag then
    local tagKey = KurtList.BnetKey(nil, friend.battleTag)
    if tagKey and list[tagKey] then
      return list[tagKey], tagKey
    end
  end
  return nil
end

function KurtList.IsBanned(list, fullName, dealerRealm, friends)
  local entry = KurtList.Find(list, fullName, dealerRealm)
  if entry then
    return true, entry
  end
  local friend = KurtList.FindFriendForCharacter(friends, fullName, dealerRealm)
  local bnetEntry = KurtList.FindBnetBan(list, friend)
  if bnetEntry then
    return true, bnetEntry
  end
  return false, nil
end

function KurtList.Add(list, fullName, reason, dealerRealm, stamp)
  list = list or {}
  local display, keyOrErr = KurtList.Normalize(fullName, dealerRealm)
  if not display then
    return false, keyOrErr
  end
  stamp = stamp or {}
  reason = KurtList.SanitizeReason(reason)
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

function KurtList.AddBnet(list, friend, reason, stamp)
  list = list or {}
  if type(friend) ~= "table" then
    return false, "Battle.net friend info is missing."
  end
  local key = KurtList.BnetKey(friend.bnetAccountID, friend.battleTag)
  if not key then
    return false, "That Battle.net friend has no account id or BattleTag."
  end
  stamp = stamp or {}
  reason = KurtList.SanitizeReason(reason)
  local label = friend.battleTag or ("Battle.net " .. tostring(friend.bnetAccountID))
  list[key] = {
    name = label,
    reason = reason,
    added = stamp.time,
    date = stamp.date,
    match = {
      kind = "bnet",
      bnetAccountID = friend.bnetAccountID,
      battleTag = friend.battleTag,
    },
    bnet = {
      bnetAccountID = friend.bnetAccountID,
      battleTag = friend.battleTag,
    },
  }
  return true, list[key]
end

function KurtList.FindEntry(list, fullName, dealerRealm)
  list = list or {}
  if type(fullName) == "string" and list[fullName] then
    return list[fullName], fullName
  end
  local entry, key = KurtList.Find(list, fullName, dealerRealm)
  if entry then
    return entry, key
  end
  for listKey, row in pairs(list) do
    if row and (row.name == fullName or (row.bnet and row.bnet.battleTag == fullName)) then
      return row, listKey
    end
  end
  return nil
end

function KurtList.SetReason(list, fullName, reason, dealerRealm, listName)
  local entry = KurtList.FindEntry(list, fullName, dealerRealm)
  if not entry then
    return false, "That name is not on the " .. KurtList.ListName(listName) .. "."
  end
  entry.reason = KurtList.SanitizeReason(reason)
  return true, entry
end

function KurtList.Remove(list, fullName, dealerRealm, listName)
  list = list or {}
  if type(fullName) == "string" and list[fullName] then
    local entry = list[fullName]
    list[fullName] = nil
    return true, entry
  end
  local entry, key = KurtList.Find(list, fullName, dealerRealm)
  if not entry then
    for listKey, row in pairs(list) do
      if row and (row.name == fullName or (row.bnet and row.bnet.battleTag == fullName)) then
        list[listKey] = nil
        return true, row
      end
    end
    return false, "That name is not on the " .. KurtList.ListName(listName) .. "."
  end
  list[key] = nil
  return true, entry
end

KurtList.EMPTY_TEXT = KurtList.EmptyText()
KurtList.COLUMNS = {
  { key = "name", label = "Name-Realm" },
  { key = "reason", label = "Reason" },
  { key = "date", label = "Added" },
  { key = "kind", label = "Type" },
}

function KurtList.RowKind(entry)
  entry = entry or {}
  if (entry.match and entry.match.kind == "bnet") or entry.bnet then
    return "Battle.net"
  end
  return "Character"
end

function KurtList.Rows(list)
  local rows = {}
  for _, entry in pairs(list or {}) do
    if type(entry) == "table" then
      rows[#rows + 1] = {
        name = entry.name or "",
        reason = entry.reason or "",
        date = entry.date or "",
        added = entry.added,
        kind = KurtList.RowKind(entry),
        match = entry.match,
        bnet = entry.bnet,
      }
    end
  end
  table.sort(rows, function(a, b)
    return string.lower(a.name or "") < string.lower(b.name or "")
  end)
  return rows
end

function KurtList.ListState(list, listName)
  local rows = KurtList.Rows(list)
  return {
    headers = KurtList.COLUMNS,
    rows = rows,
    empty = #rows == 0,
    emptyText = KurtList.EmptyText(listName),
  }
end

-- Entry blocking: a banned player who types 1 is not added.
function KurtList.ShouldBlockEntry(list, fullName, message, dealerRealm, friends)
  local text = trim(message or "")
  if text ~= "1" then
    return false
  end
  return KurtList.IsBanned(list, fullName, dealerRealm, friends)
end

function KurtList.ShouldIgnoreRoll(list, fullName, dealerRealm, friends)
  return KurtList.IsBanned(list, fullName, dealerRealm, friends)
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
