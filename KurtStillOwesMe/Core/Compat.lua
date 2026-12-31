-- Retail / Classic API wrappers. Keep game-facing calls here so Engine.lua stays pure.

local addonName, ns = ...
ns = ns or {}

local Compat = {}
ns.Compat = Compat

local ADDON_FOLDER = "KurtStillOwesMe"
local FALLBACK_PORTRAIT = "Interface\\Icons\\INV_Misc_Head_Goblin_01"
local KURT_PORTRAIT = "Interface\\AddOns\\" .. ADDON_FOLDER .. "\\Media\\kurt.tga"
local KURT_PORTRAIT_NO_EXT = "Interface\\AddOns\\" .. ADDON_FOLDER .. "\\Media\\kurt"

function Compat.IsSecret(value)
  return issecretvalue and issecretvalue(value) or false
end

function Compat.CanUse(value)
  if Compat.IsSecret(value) then
    return false
  end
  if canaccessvalue and not canaccessvalue(value) then
    return false
  end
  return true
end

function Compat.Print(message)
  if DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.AddMessage then
    DEFAULT_CHAT_FRAME:AddMessage("|cff00ff98[KSOM]|r " .. tostring(message))
  elseif print then
    print("[KSOM] " .. tostring(message))
  end
end

function Compat.Ambiguate(fullName, context)
  if type(fullName) ~= "string" or fullName == "" then
    return fullName
  end
  if not Compat.CanUse(fullName) then
    return nil
  end
  if Ambiguate then
    local ok, result = pcall(Ambiguate, fullName, context or "none")
    if ok and type(result) == "string" and result ~= "" then
      return result
    end
  end
  return fullName
end

function Compat.NormalizePlayerName(fullName)
  return Compat.Ambiguate(fullName, "none")
end

local function safeCall(fn, ...)
  if type(fn) ~= "function" then
    return nil
  end
  local ok, a, b, c = pcall(fn, ...)
  if not ok then
    return nil
  end
  return a, b, c
end

function Compat.BattleNetAvailable()
  return C_BattleNet ~= nil and type(C_BattleNet.GetFriendAccountInfo) == "function"
end

local function addGameAccount(friend, info)
  if type(info) ~= "table" then
    return
  end
  friend.gameAccounts = friend.gameAccounts or {}
  friend.gameAccounts[#friend.gameAccounts + 1] = {
    characterName = info.characterName,
    realmName = info.realmName,
    realmDisplayName = info.realmDisplayName,
  }
  if not friend.gameAccountInfo then
    friend.gameAccountInfo = friend.gameAccounts[1]
  end
end

function Compat.GetBattleNetFriends()
  local friends = {}
  if not Compat.BattleNetAvailable() then
    return friends
  end
  local count = safeCall(C_BattleNet.GetNumFriends) or (BNGetNumFriends and safeCall(BNGetNumFriends)) or 0
  count = tonumber(count) or 0
  for index = 1, count do
    local info = safeCall(C_BattleNet.GetFriendAccountInfo, index)
    if type(info) == "table" then
      local friend = {
        bnetAccountID = info.bnetAccountID,
        battleTag = info.battleTag,
        accountName = info.accountName,
        gameAccounts = {},
      }
      addGameAccount(friend, info.gameAccountInfo)
      local extra = safeCall(C_BattleNet.GetFriendNumGameAccounts, index) or 0
      extra = tonumber(extra) or 0
      for gameIndex = 1, extra do
        addGameAccount(friend, safeCall(C_BattleNet.GetFriendGameAccountInfo, index, gameIndex))
      end
      friends[#friends + 1] = friend
    end
  end
  return friends
end

function Compat.PlayerRealm()
  if GetNormalizedRealmName then
    local realm = GetNormalizedRealmName()
    if type(realm) == "string" and realm ~= "" then
      return realm
    end
  end
  if UnitFullName then
    local _, realm = UnitFullName("player")
    if realm and realm ~= "" then
      return realm
    end
  end
  if GetRealmName then
    return GetRealmName()
  end
  return nil
end

function Compat.PlayerFullName()
  if UnitFullName then
    local name, realm = UnitFullName("player")
    if name and name ~= "" then
      if realm and realm ~= "" then
        return name .. "-" .. realm
      end
      return name
    end
  end
  if UnitName then
    return UnitName("player")
  end
  return nil
end

function Compat.InChatLockdown()
  if C_ChatInfo and C_ChatInfo.InChatMessagingLockdown then
    local ok, locked = pcall(C_ChatInfo.InChatMessagingLockdown)
    if ok then
      return locked and true or false
    end
  end
  return false
end

function Compat.SendChatMessage(message, chatType, target)
  if type(message) ~= "string" or message == "" then
    return false
  end
  if Compat.InChatLockdown() then
    Compat.Print(message)
    return false
  end

  chatType = chatType or "SAY"
  if C_ChatInfo and C_ChatInfo.SendChatMessage then
    local ok = pcall(C_ChatInfo.SendChatMessage, message, chatType, nil, target)
    if ok then
      return true
    end
  end
  if SendChatMessage then
    local ok = pcall(SendChatMessage, message, chatType, nil, target)
    if ok then
      return true
    end
  end

  Compat.Print(message)
  return false
end

function Compat.GetRollFormat()
  if type(RANDOM_ROLL_RESULT) == "string" and RANDOM_ROLL_RESULT ~= "" then
    return RANDOM_ROLL_RESULT
  end
  return "%s rolls %d (%d-%d)"
end

function Compat.After(delay, callback)
  if C_Timer and C_Timer.After then
    C_Timer.After(delay, callback)
  elseif callback then
    callback()
  end
end

function Compat.ApplyBackdrop(frame, options)
  if not frame then
    return
  end
  options = options or {}
  if frame.SetBackdrop then
    frame:SetBackdrop({
      bgFile = options.bgFile or "Interface\\Buttons\\WHITE8X8",
      edgeFile = options.edgeFile or "Interface\\Buttons\\WHITE8X8",
      edgeSize = options.edgeSize or 1,
      insets = options.insets or { left = 1, right = 1, top = 1, bottom = 1 },
    })
    local bg = options.bgColor or { 0.05, 0.07, 0.06, 0.92 }
    local border = options.borderColor or { 0.18, 0.55, 0.32, 1 }
    frame:SetBackdropColor(bg[1], bg[2], bg[3], bg[4] or 1)
    frame:SetBackdropBorderColor(border[1], border[2], border[3], border[4] or 1)
  elseif frame.SetColorTexture then
    -- Fallback for templates that already provide chrome.
  end
end

local function textureExists(path)
  if not UIParent or not UIParent.CreateTexture then
    return false
  end
  if not Compat._probe then
    Compat._probe = UIParent:CreateTexture(nil, "BACKGROUND")
    Compat._probe:Hide()
  end
  local probe = Compat._probe
  -- A missing file leaves the sentinel in place on modern clients.
  probe:SetTexture("?")
  probe:SetTexture(path)
  local current = probe.GetTexture and probe:GetTexture()
  return current ~= nil and current ~= "?"
end

local function kurtPortraitPath()
  -- Prefer the explicit .tga path Colin drops in, then the extensionless TOC form.
  local candidates = {
    KURT_PORTRAIT,
    KURT_PORTRAIT_NO_EXT,
  }
  for i = 1, #candidates do
    if textureExists(candidates[i]) then
      return candidates[i]
    end
  end
  return nil
end

function Compat.TextureExists(path)
  return textureExists(path)
end

function Compat.SetPortrait(texture, settings)
  if not texture then
    return FALLBACK_PORTRAIT
  end

  local Settings = ns.Settings or _G.KSOM_Settings
  local resolved = Settings and Settings.ResolvePortrait and Settings.ResolvePortrait(settings or {}, textureExists) or { kind = "kurt" }

  if resolved.kind == "player" and SetPortraitTexture then
    SetPortraitTexture(texture, "player")
    return "player"
  end

  if resolved.kind == "icon" and resolved.icon then
    texture:SetTexture(resolved.icon)
    return resolved.icon
  end

  if resolved.kind == "texture" and resolved.path then
    texture:SetTexture(resolved.path)
    return resolved.path
  end

  local portrait = kurtPortraitPath()
  if portrait then
    texture:SetTexture(portrait)
    return portrait
  end

  texture:SetTexture(FALLBACK_PORTRAIT)
  return FALLBACK_PORTRAIT
end

function Compat.CreateBackdropFrame(frameType, name, parent)
  local template = BackdropTemplateMixin and "BackdropTemplate" or nil
  return CreateFrame(frameType or "Frame", name, parent, template)
end

Compat.FALLBACK_PORTRAIT = FALLBACK_PORTRAIT
Compat.KURT_PORTRAIT = KURT_PORTRAIT
Compat.ADDON_FOLDER = ADDON_FOLDER

return Compat
