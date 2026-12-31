-- Live wager pop-up: entrants, rolls, and the round result.

local addonName, ns = ...
ns = ns or {}

local Compat = ns.Compat
local Database = ns.Database
local Layout = ns.Layout
local ListBox = ns.ListBox
local WagerBoard = ns.WagerBoard
local Gambler = ns.Gambler

local WagerPopup = {}
ns.WagerPopup = WagerPopup

local frame
local closedForRound = false

local function enabled()
  local settings = Database.Settings()
  return not settings or settings.showWagerPopup ~= false
end

local function initRow(row, data)
  row:SetHeight(Layout.ROW_HEIGHT)
  if not row.name then
    row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.name:SetJustifyH("LEFT")
    row.name:SetPoint("LEFT", 4, 0)
    row.roll = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.roll:SetJustifyH("RIGHT")
    row.roll:SetPoint("RIGHT", -4, 0)
    row.roll:SetWidth(72)
    row.name:SetPoint("RIGHT", row.roll, "LEFT", -8, 0)
  end
  row.name:SetText(data.name or "")
  row.roll:SetText(data.text or "")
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

local function boardData()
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
  return {
    header = WagerBoard.Header(session),
    rows = WagerBoard.FromGambler(session),
    open = session.active or session.state == "complete" or session.state == "cancelled",
    done = session.state == "complete" or session.state == "cancelled",
  }
end

function WagerPopup.Create()
  if frame then
    return frame
  end
  frame = CreateFrame("Frame", "KSOMWagerPopup", UIParent, "BasicFrameTemplateWithInset")
  frame:SetSize(260, 280)
  frame:SetPoint("CENTER", 220, 40)
  frame:SetFrameStrata("DIALOG")
  frame:SetClampedToScreen(true)
  frame:SetMovable(true)
  frame:EnableMouse(true)
  frame:RegisterForDrag("LeftButton")
  frame:SetScript("OnDragStart", frame.StartMoving)
  frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
  if frame.TitleText then
    frame.TitleText:SetText("Wager")
  end
  frame:SetScript("OnHide", function()
    closedForRound = true
  end)

  local header = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  header:SetPoint("TOPLEFT", 12, -32)
  header:SetPoint("RIGHT", frame, "RIGHT", -12, 0)
  header:SetJustifyH("LEFT")
  frame.header = header

  local listBg = ListBox and ListBox.CreateContainer and ListBox.CreateContainer(frame) or Compat.CreateBackdropFrame("Frame", nil, frame)
  listBg:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 0, -8)
  listBg:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -12, 40)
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

  local rollButton = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
  rollButton:SetSize(70, 22)
  rollButton:SetPoint("LEFT", optOutButton, "RIGHT", 6, 0)
  rollButton:SetText("Roll")
  rollButton:SetScript("OnClick", function()
    if ns.GamblerUI and ns.GamblerUI.Roll then
      ns.GamblerUI.Roll()
    end
  end)
  frame.rollButton = rollButton

  frame:Hide()
  return frame
end

function WagerPopup.Refresh()
  if not enabled() then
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
  frame.header:SetText(data.header or "Wager")
  if frame.scrollBox and ListBox and ListBox.SetData then
    ListBox.SetData(frame.scrollBox, data.rows or {})
  end
  local session = ns.gamblerSession or {}
  local player = UnitName and UnitName("player")
  local buttons = Gambler and Gambler.Buttons and Gambler.Buttons(session, player) or {}
  local dealing = Gambler and Gambler.IsDealing and Gambler.IsDealing(ns.engine)
  frame.joinButton:SetShown(not dealing)
  frame.optOutButton:SetShown(not dealing)
  frame.rollButton:SetShown(not dealing)
  if not dealing then
    frame.joinButton:SetEnabled(buttons.join and true or false)
    frame.optOutButton:SetEnabled(buttons.optOut and true or false)
    frame.rollButton:SetEnabled(buttons.roll and true or false)
  end
  frame:Show()
end

function WagerPopup.RoundOpened()
  closedForRound = false
  WagerPopup.Refresh()
end

return WagerPopup
