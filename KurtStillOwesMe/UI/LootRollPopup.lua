-- Group-loot style roll pop-up. The dice starts the same roll as the Gambler
-- tab. Simulation never calls RandomRoll. Escape hides the frame and does not pass.

local addonName, ns = ...
ns = ns or {}

local Compat = ns.Compat
local Database = ns.Database
local Engine = ns.Engine
local Gambler = ns.Gambler
local LootRoll = ns.LootRoll

local Popup = {}
ns.LootRollPopup = Popup

local frame
local reel
local spinning = false
local holdLeft = 0
local dismissedKey
local preview = false
local waitingForSystem = false
local timeoutLeft = 0
local lastOutcome
local randomRollCalls = 0

local function settings()
  return Database and Database.Settings and Database.Settings() or {}
end

local function enabled()
  return settings().showLootRollPopup ~= false
end

local function playerName()
  if Compat and Compat.PlayerFullName then
    return Compat.PlayerFullName()
  end
  if UnitName then
    return UnitName("player")
  end
  return "Player"
end

local function currentSession()
  if ns.GamblerUI and ns.GamblerUI.CurrentRollSession then
    return ns.GamblerUI.CurrentRollSession()
  end
  return ns.gamblerSession or {}
end

local function sessionKey(session)
  session = session or {}
  return tostring(session.state or "") .. ":" .. tostring(session.range or session.wager or "") .. ":" .. tostring(#(session.entrants or {}))
end

local function playSound(kitName, fallback)
  local kit = SOUNDKIT and SOUNDKIT[kitName]
  local id = kit or fallback
  if id and PlaySound then
    pcall(PlaySound, id)
  end
end

local function savePosition()
  if not frame then
    return
  end
  local point, _, relativePoint, x, y = frame:GetPoint(1)
  local saved = settings()
  saved.lootRollPoint = point or "TOP"
  saved.lootRollRelativePoint = relativePoint or "TOP"
  saved.lootRollX = x or 0
  saved.lootRollY = y or -140
end

local function restorePosition()
  if not frame then
    return
  end
  local saved = settings()
  frame:ClearAllPoints()
  frame:SetPoint(
    saved.lootRollPoint or "TOP",
    UIParent,
    saved.lootRollRelativePoint or "TOP",
    saved.lootRollX or 0,
    saved.lootRollY or -140
  )
end

local function applyScale()
  if not frame then
    return
  end
  if ns.Sizing and ns.Sizing.Register then
    ns.Sizing.Register(frame)
  end
  if frame.SetScale and ns.Sizing and ns.Sizing.PopupScale then
    frame:SetScale(ns.Sizing.PopupScale())
  elseif frame.SetScale and ns.Sizing and ns.Sizing.UIScale then
    frame:SetScale(ns.Sizing.UIScale())
  end
  if ns.Fonts and ns.Fonts.Walk then
    ns.Fonts.Walk(frame)
  end
end

local function setDiceArt(button)
  if not button then
    return
  end
  if button.SetNormalTexture then
    button:SetNormalTexture(LootRoll.DICE_UP)
  end
  if button.SetPushedTexture then
    button:SetPushedTexture(LootRoll.DICE_DOWN)
  end
  if button.SetHighlightTexture then
    button:SetHighlightTexture(LootRoll.DICE_HIGHLIGHT)
  end
end

local function shakeDice()
  if not frame or not frame.dice then
    return
  end
  if frame.dice.spin then
    frame.dice.spin:Stop()
    frame.dice.spin:Play()
  end
end

local function paintReel()
  if not frame or not reel then
    return
  end
  if frame.number then
    frame.number:SetText(tostring(reel.display or ""))
  end
  if reel.phase == "landed" or reel.phase == "timeout" then
    if frame.result then
      frame.result:SetText(LootRoll.ResultText(reel) or "")
      frame.result:Show()
    end
    if frame.glow then
      frame.glow:Show()
    end
    if frame.number and frame.number.SetScale then
      frame.number:SetScale(1.25)
    end
  end
end

local function hideFrame()
  spinning = false
  waitingForSystem = false
  preview = false
  holdLeft = 0
  timeoutLeft = 0
  if frame then
    frame:Hide()
  end
end

function Popup.Hide()
  hideFrame()
end

function Popup.GetFrame()
  return frame
end

function Popup.RandomRollCalls()
  return randomRollCalls
end

local function finishHold()
  hideFrame()
  if ns.WagerPopup and ns.WagerPopup.Refresh then
    ns.WagerPopup.Refresh()
  end
end

function Popup.Tick(dt)
  dt = tonumber(dt) or 0
  if not reel then
    return
  end
  if spinning then
    if waitingForSystem then
      timeoutLeft = timeoutLeft - dt
    end
    LootRoll.Tick(reel, dt)
    if reel.phase == "spinning" or reel.phase == "landing" then
      shakeDice()
    end
    paintReel()
    if reel.phase == "landed" or reel.phase == "timeout" then
      spinning = false
      waitingForSystem = false
      holdLeft = LootRoll.HOLD_SECONDS
      playSound("UI_BONUS_LOOT_ROLL_END", 31578)
      playSound("LOOT_WINDOW_COIN_SOUND", 120)
      if reel.phase == "timeout" then
        holdLeft = 1.2
      end
    end
  elseif holdLeft > 0 then
    holdLeft = holdLeft - dt
    if holdLeft <= 0 then
      finishHold()
    end
  end
end

local function beginSpin(maxRoll)
  reel = LootRoll.NewReel(maxRoll or 100)
  LootRoll.Start(reel)
  spinning = true
  holdLeft = 0
  if frame then
    if frame.result then
      frame.result:Hide()
    end
    if frame.glow then
      frame.glow:Hide()
    end
    if frame.number then
      if frame.number.SetScale then
        frame.number:SetScale(1)
      end
      frame.number:Show()
    end
    frame:Show()
  end
  playSound("UI_BONUS_LOOT_ROLL_START", 31579)
  shakeDice()
  paintReel()
end

function Popup.OnLocalRoll(roll)
  if not enabled() and not preview then
    return
  end
  beginSpin(100)
  LootRoll.SetResult(reel, roll or 67)
  waitingForSystem = false
end

function Popup.OnRealRollStarted(maxRoll)
  if not enabled() then
    return
  end
  beginSpin(maxRoll or 100)
  waitingForSystem = true
  timeoutLeft = LootRoll.TIMEOUT_SECONDS
end

function Popup.HandleSystem(message)
  if not spinning or not waitingForSystem or not reel then
    return false
  end
  local format = (ns.engine and ns.engine.rollFormat) or (Compat and Compat.GetRollFormat and Compat.GetRollFormat()) or "%s rolls %d (%d-%d)"
  if not Engine or not Engine.ParseRollMessage then
    return false
  end
  local name, roll = Engine.ParseRollMessage(message, format)
  if not name or not roll then
    return false
  end
  local me = playerName()
  local short = tostring(me or ""):match("^([^%-]+)") or me
  local rolledShort = tostring(name):match("^([^%-]+)") or name
  if string.lower(tostring(short)) ~= string.lower(tostring(rolledShort)) then
    return false
  end
  LootRoll.SetResult(reel, roll)
  waitingForSystem = false
  return true
end

function Popup.ClickDice()
  if spinning then
    return false
  end
  local session = currentSession()
  local range = Gambler and Gambler.RollRange and Gambler.RollRange(session) or 100
  if preview then
    beginSpin(range)
    LootRoll.SetResult(reel, 67)
    return true
  end
  -- Use the same roll path as the Gambler tab and wager pop-up so chat is
  -- sent only by the normal RandomRoll, and a simulation never calls it.
  if ns.GamblerUI and ns.GamblerUI.Roll then
    ns.GamblerUI.Roll()
    return true
  end
  if ns.SimulateUI and ns.SimulateUI.IsActive and ns.SimulateUI.IsActive() then
    if ns.SimulateUI.PlayerRoll then
      ns.SimulateUI.PlayerRoll()
    end
    Popup.OnLocalRoll(67)
    return true
  end
  if ns.GamblerUI and ns.GamblerUI.CanRollNow and not ns.GamblerUI.CanRollNow() then
    return false
  end
  Popup.OnRealRollStarted(range)
  if RandomRoll then
    randomRollCalls = randomRollCalls + 1
    RandomRoll(1, range)
  elseif Compat and Compat.Print then
    Compat.Print("Use /roll " .. tostring(range))
  end
  return true
end

function Popup.Preview()
  preview = true
  dismissedKey = nil
  Popup.Create()
  if frame then
    if frame.title then
      frame.title:SetText("For Fun · /roll 100")
    end
    if frame.pass then
      frame.pass:Hide()
    end
    if frame.timer then
      frame.timer:Hide()
    end
    frame:Show()
  end
  beginSpin(100)
  LootRoll.SetResult(reel, 67)
  return true
end

function Popup.OnRoundResult(result)
  lastOutcome = LootRoll.PlayerWon(result, playerName())
  if not frame or not frame:IsShown() then
    return
  end
  if lastOutcome == true and frame.SetBackdropBorderColor then
    frame:SetBackdropBorderColor(1, 0.82, 0.2, 1)
  elseif lastOutcome == false and frame.number then
    frame.number:SetTextColor(0.65, 0.65, 0.65)
  end
end

local function passAllowed(session)
  if not Gambler or not Gambler.Buttons then
    return false
  end
  local buttons = Gambler.Buttons(session, playerName())
  return buttons and buttons.optOut == true
end

function Popup.Create()
  if frame then
    return frame
  end
  frame = CreateFrame("Frame", "KSOMLootRollPopup", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
  frame:SetSize(248, 92)
  frame:SetFrameStrata("DIALOG")
  if frame.SetClampedToScreen then
    frame:SetClampedToScreen(true)
  end
  if frame.SetMovable then
    frame:SetMovable(true)
  end
  if frame.EnableMouse then
    frame:EnableMouse(true)
  end
  if frame.RegisterForDrag then
    frame:RegisterForDrag("LeftButton")
  end
  if frame.SetBackdrop then
    frame:SetBackdrop({
      bgFile = "Interface\\Buttons\\WHITE8X8",
      edgeFile = "Interface\\Buttons\\WHITE8X8",
      edgeSize = 1,
      insets = { left = 1, right = 1, top = 1, bottom = 1 },
    })
    frame:SetBackdropColor(0.05, 0.07, 0.06, 0.94)
    frame:SetBackdropBorderColor(0.18, 0.55, 0.32, 1)
  end
  frame:SetScript("OnDragStart", frame.StartMoving)
  frame:SetScript("OnDragStop", function(self)
    if self.StopMovingOrSizing then
      self:StopMovingOrSizing()
    end
    savePosition()
  end)
  frame:SetScript("OnHide", function()
    -- Escape hides the frame. It does not pass or opt out.
    if spinning or holdLeft > 0 then
      return
    end
    dismissedKey = sessionKey(currentSession())
  end)
  if frame.EnableKeyboard then
    frame:EnableKeyboard(true)
  end
  frame:SetScript("OnKeyDown", function(self, key)
    if key == "ESCAPE" then
      if self.SetPropagateKeyboardInput then
        self:SetPropagateKeyboardInput(false)
      end
      dismissedKey = sessionKey(currentSession())
      hideFrame()
    elseif self.SetPropagateKeyboardInput then
      self:SetPropagateKeyboardInput(true)
    end
  end)
  restorePosition()

  frame.icon = frame:CreateTexture(nil, "ARTWORK")
  frame.icon:SetSize(36, 36)
  frame.icon:SetPoint("LEFT", 10, 6)
  if frame.icon.SetTexture then
    frame.icon:SetTexture(134400)
  end

  frame.title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  frame.title:SetPoint("TOPLEFT", frame.icon, "TOPRIGHT", 8, 2)
  frame.title:SetPoint("RIGHT", frame, "RIGHT", -78, 0)
  frame.title:SetJustifyH("LEFT")
  frame.title:SetText("Roll")

  frame.dice = CreateFrame("Button", nil, frame)
  frame.dice:SetSize(40, 40)
  frame.dice:SetPoint("RIGHT", frame, "RIGHT", -10, 6)
  setDiceArt(frame.dice)
  if frame.dice.RegisterForClicks then
    frame.dice:RegisterForClicks("LeftButtonUp")
  end
  if frame.dice.CreateAnimationGroup then
    local spin = frame.dice:CreateAnimationGroup()
    local rotate = spin:CreateAnimation("Rotation")
    if rotate.SetDegrees then
      rotate:SetDegrees(28)
    end
    if rotate.SetDuration then
      rotate:SetDuration(0.08)
    end
    if rotate.SetOrder then
      rotate:SetOrder(1)
    end
    local wobble = spin:CreateAnimation("Translation")
    if wobble.SetOffset then
      wobble:SetOffset(2, 0)
    end
    if wobble.SetDuration then
      wobble:SetDuration(0.06)
    end
    if wobble.SetOrder then
      wobble:SetOrder(1)
    end
    local back = spin:CreateAnimation("Rotation")
    if back.SetDegrees then
      back:SetDegrees(-28)
    end
    if back.SetDuration then
      back:SetDuration(0.08)
    end
    if back.SetOrder then
      back:SetOrder(2)
    end
    frame.dice.spin = spin
  end
  frame.dice:SetScript("OnClick", function()
    Popup.ClickDice()
  end)

  frame.pass = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
  frame.pass:SetSize(52, 18)
  frame.pass:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -8, 8)
  if frame.pass.SetText then
    frame.pass:SetText("Pass")
  end
  frame.pass:SetScript("OnClick", function()
    if ns.GamblerUI and ns.GamblerUI.OptOut then
      ns.GamblerUI.OptOut()
    end
  end)
  frame.pass:Hide()

  frame.number = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
  frame.number:SetPoint("CENTER", frame, "CENTER", 8, 4)
  frame.number:SetText("")

  frame.result = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  frame.result:SetPoint("BOTTOM", frame, "BOTTOM", 0, 18)
  frame.result:Hide()

  frame.glow = frame:CreateTexture(nil, "OVERLAY")
  frame.glow:SetPoint("CENTER", frame.number, "CENTER", 0, 0)
  frame.glow:SetSize(54, 54)
  if frame.glow.SetColorTexture then
    frame.glow:SetColorTexture(1, 0.86, 0.25, 0.28)
  end
  frame.glow:Hide()

  local timer = CreateFrame("StatusBar", nil, frame)
  timer:SetPoint("BOTTOMLEFT", 8, 6)
  timer:SetPoint("BOTTOMRIGHT", -8, 6)
  timer:SetHeight(8)
  if timer.SetStatusBarTexture then
    timer:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
  end
  if timer.SetStatusBarColor then
    timer:SetStatusBarColor(0.2, 0.7, 0.3)
  end
  if timer.SetMinMaxValues then
    timer:SetMinMaxValues(0, 1)
  end
  timer:Hide()
  frame.timer = timer

  frame:SetScript("OnUpdate", function(_, elapsed)
    Popup.Tick(elapsed)
    if frame.timer and frame.timer:IsShown() and frame.timerLeft then
      frame.timerLeft = math.max(0, frame.timerLeft - (elapsed or 0))
      if frame.timer.SetValue and frame.timerMax and frame.timerMax > 0 then
        frame.timer:SetValue(frame.timerLeft / frame.timerMax)
      end
    end
  end)

  if UISpecialFrames and tinsert and frame.GetName then
    tinsert(UISpecialFrames, frame:GetName())
  end
  applyScale()
  frame:Hide()
  return frame
end

local function rollTimeLeft(session)
  if ns.SimulateUI and ns.SimulateUI.IsActive and ns.SimulateUI.IsActive() then
    return nil
  end
  if session and tonumber(session.rollLeft) then
    return tonumber(session.rollLeft), tonumber(session.rollSeconds) or tonumber(session.rollLeft)
  end
  return nil
end

function Popup.Refresh()
  local session = currentSession()
  local me = playerName()
  if preview or spinning or holdLeft > 0 then
    Popup.Create()
    applyScale()
    return
  end
  if not enabled() then
    if frame then
      frame:Hide()
    end
    return
  end
  if not LootRoll.ShouldShow(session, me, true) then
    if frame and not spinning then
      frame:Hide()
    end
    return
  end
  local key = sessionKey(session)
  if dismissedKey == key then
    if frame then
      frame:Hide()
    end
    return
  end
  Popup.Create()
  restorePosition()
  applyScale()
  frame.title:SetText(LootRoll.Caption(session))
  if frame.icon and frame.icon.SetTexture then
    frame.icon:SetTexture(LootRoll.Icon(session))
  end
  if frame.pass then
    if frame.pass.SetShown then
      frame.pass:SetShown(passAllowed(session))
    elseif passAllowed(session) then
      frame.pass:Show()
    else
      frame.pass:Hide()
    end
  end
  local left, total = rollTimeLeft(session)
  if left and frame.timer then
    frame.timer:Show()
    frame.timerLeft = left
    frame.timerMax = total or left
    if frame.timer.SetValue and frame.timerMax > 0 then
      frame.timer:SetValue(left / frame.timerMax)
    end
  elseif frame.timer then
    frame.timer:Hide()
  end
  if frame.number and not spinning then
    frame.number:SetText("")
  end
  if frame.result and not spinning then
    frame.result:Hide()
  end
  frame:Show()
end

return Popup
