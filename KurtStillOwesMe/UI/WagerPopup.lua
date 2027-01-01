-- Live wager pop-up: entrants, rolls, and the round result.

local addonName, ns = ...
ns = ns or {}

local Compat = ns.Compat
local Database = ns.Database
local Layout = ns.Layout
local ListBox = ns.ListBox
local WagerBoard = ns.WagerBoard
local Gambler = ns.Gambler
local Settings = ns.Settings

local WagerPopup = {}
ns.WagerPopup = WagerPopup

local frame
local closedForRound = false
local applyingSize = false

local function enabled()
  local settings = Database.Settings()
  return not settings or settings.showWagerPopup ~= false
end

local function textSize()
  if ns.Sizing and ns.Sizing.TextSize then
    return ns.Sizing.TextSize()
  end
  return 1
end

local function popupScale()
  if ns.Sizing and ns.Sizing.PopupScale then
    return ns.Sizing.PopupScale()
  end
  return 1
end

local function screenSize()
  local width = UIParent and UIParent.GetWidth and UIParent:GetWidth() or 1280
  local height = UIParent and UIParent.GetHeight and UIParent:GetHeight() or 720
  return width, height
end

local function initRow(row, data)
  local rowHeight = Layout.RowHeight and Layout.RowHeight(textSize()) or Layout.ROW_HEIGHT
  row:SetHeight(rowHeight)
  if not row.name then
    row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.name:SetJustifyH("LEFT")
    row.name:SetPoint("LEFT", 4, 0)
    row.roll = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.roll:SetJustifyH("RIGHT")
    row.roll:SetPoint("RIGHT", -4, 0)
    row.name:SetPoint("RIGHT", row.roll, "LEFT", -8, 0)
  end
  local rollWidth = Layout.Scaled and Layout.Scaled(Layout.POPUP_ROLL_WIDTH or 78, textSize()) or 78
  row.roll:SetWidth(rollWidth)
  row.name:SetWordWrap(false)
  row.roll:SetWordWrap(false)
  if row.name.SetMaxLines then
    row.name:SetMaxLines(1)
  end
  row.name:SetText(data.name or "")
  row.roll:SetText(data.text or "")
  if ns.Fonts and ns.Fonts.Walk then
    ns.Fonts.Walk(row)
  end
  if data.highlight == "winner" then
    row.name:SetTextColor(0.4, 1, 0.45)
    row.roll:SetTextColor(0.4, 1, 0.45)
  elseif data.highlight == "loser" then
    row.name:SetTextColor(1, 0.35, 0.35)
    row.roll:SetTextColor(1, 0.35, 0.35)
  else
    row.name:SetTextColor(0.9, 0.9, 0.9)
    row.roll:SetTextColor(0.85, 0.85, 0.85)
  end
end

local function simEngine()
  if ns.SimulateUI and ns.SimulateUI.IsActive and ns.SimulateUI.IsActive() then
    return ns.SimulateUI.Engine()
  end
  return nil
end

local function boardData()
  local sim = simEngine()
  if sim and ns.SimulateUI.View() == "dealer" then
    local snapshot = sim:GetSnapshot()
    return {
      header = "SIMULATION · " .. WagerBoard.Header(snapshot),
      rows = WagerBoard.FromDealer(snapshot),
      open = snapshot.state ~= "IDLE",
      done = snapshot.state == "COMPLETE",
    }
  end
  if sim and ns.SimulateUI.View() == "gambler" and ns.SimulateUI.GamblerSession then
    local session = ns.SimulateUI.GamblerSession() or {}
    return {
      header = "SIMULATION · " .. WagerBoard.Header(session),
      rows = WagerBoard.FromGambler(session),
      open = session.active or session.state == "complete" or session.state == "cancelled",
      done = session.state == "complete" or session.state == "cancelled",
    }
  end
  local engine = ns.engine
  if Gambler and Gambler.IsDealing and Gambler.IsDealing(engine) then
    local snapshot = engine:GetSnapshot()
    return {
      header = WagerBoard.Header(snapshot),
      rows = WagerBoard.FromDealer(snapshot),
      open = snapshot.state ~= "IDLE",
      done = snapshot.state == "COMPLETE",
    }
  end
  local session = ns.gamblerSession or {}
  local header = WagerBoard.Header(session)
  if session.simulation then
    header = "SIMULATION · " .. header
  end
  return {
    header = header,
    rows = WagerBoard.FromGambler(session),
    open = session.active or session.state == "complete" or session.state == "cancelled",
    done = session.state == "complete" or session.state == "cancelled",
  }
end

local function savePopup()
  if not frame then
    return
  end
  local settings = Database.Settings()
  local point, _, relativePoint, x, y = frame:GetPoint(1)
  settings.popupPoint = point or "CENTER"
  settings.popupRelativePoint = relativePoint or "CENTER"
  settings.popupX = x or 0
  settings.popupY = y or 0
  settings.popupWidth = frame:GetWidth()
  settings.popupHeight = frame:GetHeight()
  settings.popupSized = true
end

local function restorePosition()
  if not frame then
    return
  end
  local settings = Database.Settings()
  frame:ClearAllPoints()
  frame:SetPoint(
    settings.popupPoint or "CENTER",
    UIParent,
    settings.popupRelativePoint or "CENTER",
    settings.popupX or 220,
    settings.popupY or 40
  )
end

function WagerPopup.GetFrame()
  return frame
end

function WagerPopup.ApplyLayout(rowCount)
  if not frame then
    return
  end
  local settings = Database.Settings()
  local screenWidth, screenHeight = screenSize()
  local width, height
  if settings.popupSized and tonumber(settings.popupWidth) and settings.popupWidth > 0 then
    width, height = Layout.ClampPopupSize(settings.popupWidth, settings.popupHeight, textSize(), screenWidth, screenHeight, popupScale())
  else
    width, height = Layout.PopupContentSize(rowCount or 0, textSize())
    width, height = Layout.ClampPopupSize(width, height, textSize(), screenWidth, screenHeight, popupScale())
  end
  applyingSize = true
  frame:SetSize(width, height)
  applyingSize = false
  local buttonHeight = Layout.Scaled and Layout.Scaled(22, textSize()) or 22
  local buttonWidth = Layout.Scaled and Layout.Scaled(70, textSize()) or 70
  local rollHeight = Layout.Scaled and Layout.Scaled(26, textSize()) or 26
  local rollWidth = Layout.Scaled and Layout.Scaled(88, textSize()) or 88
  if frame.joinButton then
    frame.joinButton:SetSize(buttonWidth, buttonHeight)
  end
  if frame.optOutButton then
    frame.optOutButton:SetSize(buttonWidth, buttonHeight)
  end
  if frame.rollButton then
    local dice = Layout.Scaled and Layout.Scaled(32, textSize()) or 32
    frame.rollButton:SetSize(dice, dice)
  end
  if frame.header then
    frame.header:SetWordWrap(false)
    if frame.header.SetMaxLines then
      frame.header:SetMaxLines(1)
    end
  end
  if frame.scrollBox and frame.scrollBox.FullUpdate then
    frame.scrollBox:FullUpdate()
  end
  if ns.Fonts and ns.Fonts.Walk then
    ns.Fonts.Walk(frame)
  end
end

function WagerPopup.ResetSize()
  if Settings and Settings.ApplyPopupReset then
    Settings.ApplyPopupReset(Database.Settings())
  else
    Database.Settings().popupSized = false
  end
  restorePosition()
  local data = boardData()
  WagerPopup.ApplyLayout(#(data.rows or {}))
end

local function applyResizeBounds()
  if not frame then
    return
  end
  local screenWidth, screenHeight = screenSize()
  local minWidth, minHeight = Layout.PopupMinSize(textSize())
  local maxWidth, maxHeight = Layout.PopupMaxSize(screenWidth, screenHeight, popupScale())
  if frame.SetResizeBounds then
    frame:SetResizeBounds(minWidth, minHeight, maxWidth, maxHeight)
  end
end

function WagerPopup.Create()
  if frame then
    return frame
  end
  frame = CreateFrame("Frame", "KSOMWagerPopup", UIParent, "BasicFrameTemplateWithInset")
  frame:SetSize(280, 220)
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
    if applyingSize then
      return
    end
    if frame.scrollBox and frame.scrollBox.FullUpdate then
      frame.scrollBox:FullUpdate()
    end
  end)
  if frame.TitleText then
    frame.TitleText:SetText("Wager")
  end
  local creating = true
  frame:SetScript("OnHide", function()
    -- Create() hides the frame once before it is ever shown. That hide must
    -- not cancel a simulation that just started.
    if creating then
      return
    end
    closedForRound = true
    if ns.SimulateUI and ns.SimulateUI.suppressPopupEnd then
      return
    end
    if ns.SimulateUI and ns.SimulateUI.IsActive and ns.SimulateUI.IsActive() and ns.SimulateUI.EndSimulation then
      ns.SimulateUI.EndSimulation("quiet")
    end
  end)
  restorePosition()

  local header = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  header:SetPoint("TOPLEFT", 12, -32)
  header:SetPoint("RIGHT", frame, "RIGHT", -12, 0)
  header:SetJustifyH("LEFT")
  header:SetWordWrap(false)
  frame.header = header

  local listBg = ListBox and ListBox.CreateContainer and ListBox.CreateContainer(frame) or Compat.CreateBackdropFrame("Frame", nil, frame)
  listBg:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 0, -8)
  listBg:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -12, 52)
  if not ListBox or not ListBox.CreateContainer then
    Compat.ApplyBackdrop(listBg)
  end
  frame.listBg = listBg
  local ok = pcall(function()
    if ListBox and ListBox.CreateScroll then
      frame.scrollBox = ListBox.CreateScroll(listBg, initRow)
    end
  end)
  if not ok then
    frame.scrollBox = nil
  end

  local joinButton = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
  joinButton:SetSize(70, 22)
  joinButton:SetPoint("BOTTOMLEFT", 12, 12)
  joinButton:SetText("Join")
  joinButton:SetScript("OnClick", function()
    if ns.GamblerUI and ns.GamblerUI.Join then
      ns.GamblerUI.Join()
    end
  end)
  frame.joinButton = joinButton

  local optOutButton = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
  optOutButton:SetSize(70, 22)
  optOutButton:SetPoint("LEFT", joinButton, "RIGHT", 6, 0)
  optOutButton:SetText("Opt out")
  optOutButton:SetScript("OnClick", function()
    if ns.GamblerUI and ns.GamblerUI.OptOut then
      ns.GamblerUI.OptOut()
    end
  end)
  frame.optOutButton = optOutButton

  local rollButton = ns.DiceButton.Create(frame, function()
    if ns.GamblerUI and ns.GamblerUI.CanRollNow and not ns.GamblerUI.CanRollNow() then
      return
    end
    if ns.GamblerUI and ns.GamblerUI.Roll then
      ns.GamblerUI.Roll()
    end
  end)
  rollButton:SetPoint("LEFT", optOutButton, "RIGHT", 10, 8)
  frame.rollButton = rollButton
  frame.rollGlow = rollButton.glow

  local grip = CreateFrame("Button", nil, frame)
  grip:SetSize(16, 16)
  grip:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -4, 4)
  grip:SetFrameLevel(frame:GetFrameLevel() + 8)
  grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
  grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
  grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
  grip:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  grip:SetScript("OnMouseDown", function(_, button)
    if button == "LeftButton" then
      applyResizeBounds()
      frame:StartSizing("BOTTOMRIGHT")
    end
  end)
  grip:SetScript("OnMouseUp", function(_, button)
    frame:StopMovingOrSizing()
    if button == "RightButton" then
      WagerPopup.ResetSize()
      return
    end
    savePopup()
    WagerPopup.ApplyLayout()
  end)
  grip:SetScript("OnEnter", function(self)
    if GameTooltip then
      if ns.Sizing and ns.Sizing.ApplyTooltip then
        ns.Sizing.ApplyTooltip(GameTooltip)
      end
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      GameTooltip:SetText("Drag to resize. Right-click to reset pop-up size.")
      GameTooltip:Show()
    end
  end)
  grip:SetScript("OnLeave", function()
    if GameTooltip then
      GameTooltip:Hide()
    end
    if ns.Sizing and ns.Sizing.RestoreTooltip then
      ns.Sizing.RestoreTooltip(GameTooltip)
    end
  end)
  frame.resizeGrip = grip

  if ns.Sizing and ns.Sizing.Register then
    ns.Sizing.Register(frame)
  end
  frame:Hide()
  creating = false
  return frame
end

function WagerPopup.Refresh()
  local simActive = ns.SimulateUI and ns.SimulateUI.IsActive and ns.SimulateUI.IsActive()
  if not enabled() and not simActive then
    if frame then
      frame:Hide()
    end
    return
  end
  local data = boardData()
  if not data.open then
    closedForRound = false
    if frame then
      frame:Hide()
    end
    return
  end
  if closedForRound and not data.done then
    return
  end
  if data.done then
    closedForRound = false
  end
  WagerPopup.Create()
  restorePosition()
  frame.header:SetText(data.header or "Wager")
  WagerPopup.ApplyLayout(#(data.rows or {}))
  if frame.scrollBox and ListBox and ListBox.SetData then
    ListBox.SetData(frame.scrollBox, data.rows or {})
  end
  ns.wagerPopupWasOpen = true
  local sim = simEngine()
  -- During a simulation the Join button stays visible in both views.
  local dealing = (not sim) and Gambler and Gambler.IsDealing and Gambler.IsDealing(ns.engine)
  local session = ns.gamblerSession or {}
  if sim and ns.SimulateUI.View() == "gambler" and ns.SimulateUI.GamblerSession then
    session = ns.SimulateUI.GamblerSession() or session
  elseif sim then
    session = Gambler.SessionFromDealer(sim:GetSnapshot())
  elseif dealing and Gambler.SessionFromDealer and ns.engine and ns.engine.GetSnapshot then
    session = Gambler.SessionFromDealer(ns.engine:GetSnapshot())
  end
  local player = UnitName and UnitName("player")
  if ns.Compat and ns.Compat.PlayerFullName then
    player = ns.Compat.PlayerFullName() or player
  end
  local buttons = Gambler and Gambler.Buttons and Gambler.Buttons(session, player) or {}
  frame.joinButton:SetShown(not dealing)
  frame.optOutButton:SetShown(not dealing)
  if dealing then
    frame.rollButton:ClearAllPoints()
    frame.rollButton:SetPoint("BOTTOMLEFT", 12, 12)
  else
    frame.rollButton:ClearAllPoints()
    frame.rollButton:SetPoint("LEFT", frame.optOutButton, "RIGHT", 6, 0)
  end
  if not dealing then
    frame.joinButton:SetEnabled(buttons.join and true or false)
    frame.optOutButton:SetEnabled(buttons.optOut and true or false)
  end
  local rolling = session.state == "rolling" or session.state == "tie"
  if sim and session.simulation ~= false then
    rolling = rolling or (session.state == "entries")
  end
  local canRoll = buttons.roll == true
  local throttle = ns.throttle
  if throttle and not throttle:Ready("gamblerRoll") then
    canRoll = false
  end
  local range = Gambler and Gambler.RollRange and Gambler.RollRange(session)
  if ns.DiceButton and ns.DiceButton.SetReady then
    ns.DiceButton.SetReady(frame.rollButton, rolling, canRoll, range)
  else
    frame.rollButton:SetShown(rolling)
    frame.rollButton:SetEnabled(canRoll)
  end
  if ns.Sizing and ns.Sizing.Apply then
    ns.Sizing.Apply()
  end
  frame:Show()
end

function WagerPopup.RoundOpened()
  closedForRound = false
  WagerPopup.Refresh()
end

return WagerPopup
