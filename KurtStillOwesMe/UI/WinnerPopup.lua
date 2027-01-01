-- Winner announcement after a round ends.

local addonName, ns = ...
ns = ns or {}

local Compat = ns.Compat
local Database = ns.Database
local Layout = ns.Layout
local PlayerRecord = ns.PlayerRecord
local CharStore = ns.CharStore

local WinnerPopup = {}
ns.WinnerPopup = WinnerPopup

local frame
local pendingName
local cache = {}
local lastRequest = 0
local shownKey

local CLASS_ICONS = "Interface\\TargetingFrame\\UI-Classes-Circles"

local function enabled()
  return Database.Settings().showWinnerPopup ~= false
end

local function textSize()
  return ns.Sizing and ns.Sizing.TextSize and ns.Sizing.TextSize() or 1
end

local function shortKey(name)
  return string.lower((tostring(name or ""):match("^([^%-]+)") or ""))
end

local function displayName(name)
  if ns.Controller and ns.Controller.DisplayPlayerName then
    return ns.Controller.DisplayPlayerName(name)
  end
  return name
end

local function unitFor(name)
  local want = shortKey(name)
  if want == "" then
    return nil
  end
  if UnitName and shortKey(UnitName("player")) == want then
    return "player"
  end
  if UnitName and UnitName("target") and shortKey(UnitName("target")) == want then
    return "target"
  end
  local raid = GetNumGroupMembers and GetNumGroupMembers() or 0
  if raid > 0 and IsInRaid and IsInRaid() then
    for i = 1, raid do
      local unit = "raid" .. i
      if UnitName(unit) and shortKey(UnitName(unit)) == want then
        return unit
      end
    end
  else
    for i = 1, 4 do
      local unit = "party" .. i
      if UnitName and UnitName(unit) and shortKey(UnitName(unit)) == want then
        return unit
      end
    end
  end
  return nil
end

local function paintPortrait(name)
  if not frame or not frame.portrait then
    return
  end
  local unit = unitFor(name)
  if unit and SetPortraitTexture and UnitExists and UnitExists(unit) then
    SetPortraitTexture(frame.portrait, unit)
    frame.portrait:SetTexCoord(0, 1, 0, 1)
    return
  end
  local classFile
  if unit and UnitClass then
    local _
    _, classFile = UnitClass(unit)
  end
  if classFile and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[classFile] then
    frame.portrait:SetTexture(CLASS_ICONS)
    local coords = CLASS_ICON_TCOORDS[classFile]
    frame.portrait:SetTexCoord(coords[1], coords[2], coords[3], coords[4])
    return
  end
  frame.portrait:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
  frame.portrait:SetTexCoord(0.08, 0.92, 0.08, 0.92)
end

local function statsText(record)
  if not record then
    return "Stats unavailable"
  end
  local rate = math.floor((record.winRate or 0) * 100 + 0.5)
  return string.format(
    "Wins %d   Losses %d   Net %dg\nWin rate %d%%   Biggest win %dg",
    record.wins or 0,
    record.losses or 0,
    record.net or 0,
    rate,
    record.biggestWin or 0
  )
end

local function localRecord()
  local Gambler = ns.Gambler
  local db = Database.Get()
  local career = PlayerRecord.Empty()
  if Gambler and Gambler.Summary then
    career = PlayerRecord.FromSummary(Gambler.Summary(db.gamblerStats, "all"), db.gamblerHistory)
  end
  local dealerRolls = db.dealerRollStats or PlayerRecord.Empty()
  return PlayerRecord.Combine(career, dealerRolls), dealerRolls
end

local function savePopup()
  if not frame then
    return
  end
  local settings = Database.Settings()
  local point, _, relativePoint, x, y = frame:GetPoint(1)
  settings.winnerPoint = point or "CENTER"
  settings.winnerRelativePoint = relativePoint or "CENTER"
  settings.winnerX = x or 0
  settings.winnerY = y or 40
  settings.winnerWidth = frame:GetWidth()
  settings.winnerHeight = frame:GetHeight()
  settings.winnerSized = true
end

local function applyLayout()
  if not frame or not frame.portrait then
    return
  end
  local portrait = Layout.Scaled and Layout.Scaled(48, textSize()) or 48
  frame.portrait:SetSize(portrait, portrait)
  if ns.Fonts and ns.Fonts.Walk then
    ns.Fonts.Walk(frame)
  end
end

local function restorePopup()
  if not frame then
    return
  end
  local settings = Database.Settings()
  frame:ClearAllPoints()
  frame:SetPoint(settings.winnerPoint or "CENTER", UIParent, settings.winnerRelativePoint or "CENTER", settings.winnerX or 0, settings.winnerY or 40)
  local width = settings.winnerSized and tonumber(settings.winnerWidth) or 320
  local height = settings.winnerSized and tonumber(settings.winnerHeight) or 220
  frame:SetSize(math.max(280, width or 320), math.max(180, height or 220))
end

local function requestStats(name)
  local key = shortKey(name)
  if cache[key] and cache[key].record then
    frame.stats:SetText(statsText(cache[key].record))
    return
  end
  local me = UnitName and UnitName("player")
  if me and shortKey(me) == key then
    local record = localRecord()
    cache[key] = { record = record, at = time and time() or 0 }
    frame.stats:SetText(statsText(record))
    return
  end
  frame.stats:SetText("Stats unavailable")
  pendingName = name
  local now = GetTime and GetTime() or 0
  if now - lastRequest < (PlayerRecord.REQUEST_GAP or 3) then
    return
  end
  lastRequest = now
  if C_ChatInfo and C_ChatInfo.SendAddonMessage then
    local channel = (ns.gamblerSession and ns.gamblerSession.channel)
      or (ns.engine and ns.engine.channel)
      or Database.Settings().lastChannel
      or "RAID"
    if channel == "SAY" then
      C_ChatInfo.SendAddonMessage(PlayerRecord.ADDON_PREFIX, "STATSREQ", "WHISPER", name)
    else
      C_ChatInfo.SendAddonMessage(PlayerRecord.ADDON_PREFIX, "STATSREQ", channel)
    end
  end
  if C_Timer and C_Timer.After then
    C_Timer.After(PlayerRecord.REPLY_TIMEOUT or 2, function()
      if pendingName and shortKey(pendingName) == key and frame and frame:IsShown() then
        if not (cache[key] and cache[key].record) then
          frame.stats:SetText("Stats unavailable")
        end
      end
    end)
  end
end

function WinnerPopup.HandleAddon(prefix, message, sender)
  if not PlayerRecord or prefix ~= PlayerRecord.ADDON_PREFIX then
    return false
  end
  if PlayerRecord.IsRequest(message) then
    local record = localRecord()
    if C_ChatInfo and C_ChatInfo.SendAddonMessage and sender then
      C_ChatInfo.SendAddonMessage(PlayerRecord.ADDON_PREFIX, PlayerRecord.Encode(record), "WHISPER", sender)
    end
    return true
  end
  local record = PlayerRecord.Decode(message)
  if record and sender then
    cache[shortKey(sender)] = { record = record, at = time and time() or 0 }
    if frame and frame:IsShown() and pendingName and shortKey(pendingName) == shortKey(sender) then
      frame.stats:SetText(statsText(record))
    end
  end
  return true
end

function WinnerPopup.Create()
  if frame then
    return frame
  end
  frame = CreateFrame("Frame", "KSOMWinnerPopup", UIParent, "BasicFrameTemplateWithInset")
  frame:SetSize(320, 220)
  frame:SetFrameStrata("DIALOG")
  frame:SetClampedToScreen(true)
  frame:SetMovable(true)
  frame:SetResizable(true)
  frame:EnableMouse(true)
  frame:RegisterForDrag("LeftButton")
  frame:SetScript("OnDragStart", frame.StartMoving)
  frame:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    savePopup()
  end)
  frame:SetScript("OnSizeChanged", function()
    applyLayout()
  end)
  if frame.TitleText then
    frame.TitleText:SetText("Winner")
  end
  local creating = true
  frame:HookScript("OnHide", function()
    if creating then
      return
    end
    if ns.SimulateUI and ns.SimulateUI.suppressPopupEnd then
      return
    end
    if ns.SimulateUI and ns.SimulateUI.EndSimulation then
      ns.SimulateUI.EndSimulation("quiet")
    end
  end)
  frame.finishCreate = function()
    creating = false
  end
  frame.simBadge = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  frame.simBadge:SetPoint("TOP", frame, "TOP", 0, -6)
  frame.simBadge:SetText("SIMULATION")
  frame.simBadge:Hide()
  tinsert(UISpecialFrames, frame:GetName())
  restorePopup()

  frame.portrait = frame:CreateTexture(nil, "ARTWORK")
  frame.portrait:SetSize(48, 48)
  frame.portrait:SetPoint("TOPLEFT", 16, -32)

  frame.nameText = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  frame.nameText:SetPoint("LEFT", frame.portrait, "RIGHT", 10, 10)
  frame.nameText:SetPoint("RIGHT", frame, "RIGHT", -28, 0)
  frame.nameText:SetJustifyH("LEFT")
  frame.nameText:SetWordWrap(false)

  frame.rollText = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  frame.rollText:SetPoint("LEFT", frame.portrait, "RIGHT", 10, -12)
  frame.rollText:SetJustifyH("LEFT")

  frame.stats = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  frame.stats:SetPoint("TOPLEFT", frame.portrait, "BOTTOMLEFT", 0, -12)
  frame.stats:SetPoint("RIGHT", frame, "RIGHT", -16, 0)
  frame.stats:SetJustifyH("LEFT")

  frame.personal = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  frame.personal:SetPoint("TOPLEFT", frame.stats, "BOTTOMLEFT", 0, -8)
  frame.personal:SetPoint("RIGHT", frame, "RIGHT", -16, 0)
  frame.personal:SetJustifyH("LEFT")

  local grip = CreateFrame("Button", nil, frame)
  grip:SetSize(16, 16)
  grip:SetPoint("BOTTOMRIGHT", -4, 4)
  grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
  grip:SetScript("OnMouseDown", function()
    frame:StartSizing("BOTTOMRIGHT")
  end)
  grip:SetScript("OnMouseUp", function()
    frame:StopMovingOrSizing()
    savePopup()
    applyLayout()
  end)
  frame.resizeGrip = grip

  if frame.SetResizeBounds then
    frame:SetResizeBounds(280, 180, 640, 420)
  end
  if ns.Sizing and ns.Sizing.Register then
    ns.Sizing.Register(frame)
  end
  frame:Hide()
  if frame.finishCreate then
    frame.finishCreate()
  end
  return frame
end

function WinnerPopup.ShowResult(result)
  if not result or not result.winner then
    return
  end
  if ns.LootRollPopup and ns.LootRollPopup.OnRoundResult then
    ns.LootRollPopup.OnRoundResult(result)
  end
  if not result.simulation and (not enabled() or result.practice) then
    return
  end
  local key = tostring(result.winner) .. ":" .. tostring(result.payout or 0) .. ":" .. tostring(result.high or result.low or "")
  if shownKey == key and frame and frame:IsShown() then
    return
  end
  shownKey = key
  WinnerPopup.Create()
  restorePopup()
  applyLayout()
  local winner = result.winner
  frame.nameText:SetText(displayName(winner))
  local gold = tonumber(result.payout) or 0
  if result.forFun or result.push then
    gold = 0
  end
  local winningRoll = result.high or result.winningRoll
  if result.deathroll and not winningRoll then
    winningRoll = result.lastRoll or "1"
  end
  frame.rollText:SetText(string.format("Roll %s    Won %dg", tostring(winningRoll or "?"), gold))
  paintPortrait(winner)
  if frame.simBadge then
    frame.simBadge:SetShown(result.simulation and true or false)
  end
  if frame.TitleText then
    frame.TitleText:SetText(result.simulation and "SIMULATION" or "Winner")
  end
  if result.simulation then
    frame.stats:SetText("SIMULATION — no stats recorded")
  else
    requestStats(winner)
  end
  local me = UnitName and UnitName("player")
  local dealerRolls = Database.Get().dealerRollStats
  if me and shortKey(me) == shortKey(winner) and dealerRolls and (dealerRolls.games or 0) > 0 then
    frame.personal:SetText(string.format("My rolls: %d wins, %d losses, net %dg", dealerRolls.wins or 0, dealerRolls.losses or 0, dealerRolls.net or 0))
  else
    frame.personal:SetText("")
  end
  if ns.Sizing and ns.Sizing.Apply then
    ns.Sizing.Apply()
  end
  frame:Show()
  local seconds = tonumber(Database.Settings().winnerPopupSeconds) or 0
  if seconds > 0 and C_Timer and C_Timer.After then
    local token = (frame.closeToken or 0) + 1
    frame.closeToken = token
    C_Timer.After(seconds, function()
      if frame and frame.closeToken == token then
        frame:Hide()
      end
    end)
  end
end

function WinnerPopup.MaybeShow(result, wasWatching)
  if not result then
    return
  end
  local me = UnitName and UnitName("player")
  if Compat and Compat.PlayerFullName then
    me = Compat.PlayerFullName() or me
  end
  local inRound = PlayerRecord and PlayerRecord.DealerPlayed(result, me)
  local dealing = ns.engine and ns.engine.GetState and ns.engine:GetState() == "COMPLETE"
  if dealing or inRound or wasWatching then
    WinnerPopup.ShowResult(result)
  end
end

return WinnerPopup
