local addonName, ns = ...
ns = ns or {}

local Compat = ns.Compat
local Database = ns.Database
local Engine = ns.Engine

local UI = {}
ns.UI = UI

local FRAME_WIDTH = 440
local FRAME_HEIGHT = 520
local ROW_HEIGHT = 20
local VISIBLE_ROWS = 12

local CHANNELS = {
  { id = "PARTY", label = "Party" },
  { id = "RAID", label = "Raid" },
  { id = "GUILD", label = "Guild" },
  { id = "SAY", label = "Say" },
}

local STATE_LABELS = {
  IDLE = "Idle",
  ACCEPTING_ENTRIES = "Accepting entries",
  ROLLING = "Rolling",
  TIEBREAKER = "Tie-breaker",
  COMPLETE = "Complete",
}

local frame
local rows = {}

local function colorForStatus(status)
  if status == "rolled" or status == "tie_rolled" then
    return 0.45, 0.95, 0.55
  end
  if status == "waiting" or status == "tie_waiting" then
    return 1.00, 0.82, 0.25
  end
  return 0.85, 0.85, 0.85
end

local function statusText(entry)
  if entry.status == "waiting" then
    return "waiting"
  end
  if entry.status == "tie_waiting" then
    return "tie-break"
  end
  if entry.status == "tie_rolled" and entry.tieRoll then
    return "tie " .. tostring(entry.tieRoll)
  end
  if entry.roll then
    return tostring(entry.roll)
  end
  return "in"
end

local function setButtonEnabled(button, enabled)
  if not button then
    return
  end
  if enabled then
    button:Enable()
  else
    button:Disable()
  end
end

function UI.GetFrame()
  return frame
end

function UI.Refresh()
  if not frame or not ns.engine then
    return
  end

  local snapshot = ns.engine:GetSnapshot()
  local settings = Database.Settings()

  frame.wagerBox:SetText(tostring(snapshot.wager or settings.defaultWager or 10000))
  frame.stateText:SetText(STATE_LABELS[snapshot.state] or snapshot.state)

  local selected = snapshot.channel or settings.lastChannel or "RAID"
  for i = 1, #frame.channelButtons do
    local button = frame.channelButtons[i]
    if button.channelId == selected then
      button:LockHighlight()
    else
      button:UnlockHighlight()
    end
  end

  frame.flavorCheck:SetChecked(settings.flavor ~= false)

  local entrants = snapshot.entrants or {}
  FauxScrollFrame_Update(frame.scroll, #entrants, VISIBLE_ROWS, ROW_HEIGHT)
  local offset = FauxScrollFrame_GetOffset(frame.scroll)
  for i = 1, VISIBLE_ROWS do
    local row = rows[i]
    local entry = entrants[i + offset]
    if entry then
      row.name:SetText(entry.name)
      row.status:SetText(statusText(entry))
      local r, g, b = colorForStatus(entry.status)
      row.status:SetTextColor(r, g, b)
      row:Show()
    else
      row:Hide()
    end
  end

  if snapshot.state == "COMPLETE" and snapshot.result then
    if snapshot.result.push then
      frame.footer:SetText("Push — nobody owes gold.")
    else
      frame.footer:SetText(string.format(
        "%s owes %s %sg",
        snapshot.result.loser or "?",
        snapshot.result.winner or "?",
        Engine.FormatGold(snapshot.result.payout or 0)
      ))
    end
  elseif snapshot.state == "TIEBREAKER" then
    frame.footer:SetText("Tie-breaker in progress. Only tied players roll.")
  elseif snapshot.state == "ROLLING" then
    frame.footer:SetText(#snapshot.pending .. " player(s) still need to roll.")
  elseif snapshot.state == "ACCEPTING_ENTRIES" then
    frame.footer:SetText(#entrants .. " entered. Type 1 in " .. (snapshot.channel or "chat") .. " to join.")
  else
    frame.footer:SetText("Benjamin is ready to deal.")
  end

  local idleOrDone = snapshot.state == "IDLE" or snapshot.state == "COMPLETE"
  setButtonEnabled(frame.openButton, idleOrDone)
  setButtonEnabled(frame.startButton, snapshot.state == "ACCEPTING_ENTRIES")
  setButtonEnabled(frame.remindButton, snapshot.state == "ROLLING" or snapshot.state == "TIEBREAKER")
  setButtonEnabled(frame.finishButton, snapshot.state == "ROLLING" or snapshot.state == "TIEBREAKER")
  setButtonEnabled(frame.cancelButton, not idleOrDone)
  if frame.wagerBox.SetEnabled then
    frame.wagerBox:SetEnabled(idleOrDone)
  elseif idleOrDone then
    frame.wagerBox:Enable()
  else
    frame.wagerBox:Disable()
  end
end

local function makeButton(parent, text, width)
  local button = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
  button:SetSize(width or 96, 22)
  button:SetText(text)
  return button
end

function UI.Create()
  if frame then
    return frame
  end

  frame = CreateFrame("Frame", "BenjaminsGamblingExtravaganzaFrame", UIParent, "BasicFrameTemplateWithInset")
  frame:SetSize(FRAME_WIDTH, FRAME_HEIGHT)
  frame:SetFrameStrata("DIALOG")
  frame:SetClampedToScreen(true)
  frame:SetMovable(true)
  frame:EnableMouse(true)
  frame:RegisterForDrag("LeftButton")
  frame:SetScript("OnDragStart", frame.StartMoving)
  frame:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    Database.SavePosition(self)
  end)
  frame:Hide()

  if frame.TitleText then
    frame.TitleText:SetText("Benjamin's Gambling Extravaganza")
  elseif frame.title then
    frame.title:SetText("Benjamin's Gambling Extravaganza")
  end

  Database.RestorePosition(frame)
  tinsert(UISpecialFrames, frame:GetName())

  local portrait = frame:CreateTexture(nil, "ARTWORK")
  portrait:SetSize(48, 48)
  portrait:SetPoint("TOPLEFT", frame, "TOPLEFT", 12, -28)
  Compat.SetPortrait(portrait)
  frame.portrait = portrait

  local subtitle = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  subtitle:SetPoint("LEFT", portrait, "RIGHT", 8, 8)
  subtitle:SetText("Goblin dealer  ·  high-low gold rolls")

  local stateText = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  stateText:SetPoint("LEFT", portrait, "RIGHT", 8, -10)
  frame.stateText = stateText

  local wagerLabel = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  wagerLabel:SetPoint("TOPLEFT", portrait, "BOTTOMLEFT", 0, -12)
  wagerLabel:SetText("Wager")

  local wagerBox = CreateFrame("EditBox", nil, frame, "InputBoxTemplate")
  wagerBox:SetSize(90, 20)
  wagerBox:SetPoint("LEFT", wagerLabel, "RIGHT", 12, 0)
  wagerBox:SetAutoFocus(false)
  wagerBox:SetNumeric(true)
  wagerBox:SetMaxLetters(7)
  wagerBox:SetScript("OnEnterPressed", function(self)
    self:ClearFocus()
  end)
  wagerBox:SetScript("OnEscapePressed", function(self)
    self:ClearFocus()
  end)
  frame.wagerBox = wagerBox

  local goldSuffix = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  goldSuffix:SetPoint("LEFT", wagerBox, "RIGHT", 4, 0)
  goldSuffix:SetText("gold")

  frame.channelButtons = {}
  local previous
  for i = 1, #CHANNELS do
    local info = CHANNELS[i]
    local button = makeButton(frame, info.label, 70)
    button.channelId = info.id
    if i == 1 then
      button:SetPoint("TOPLEFT", wagerLabel, "BOTTOMLEFT", 0, -10)
    else
      button:SetPoint("LEFT", previous, "RIGHT", 6, 0)
    end
    button:SetScript("OnClick", function()
      if ns.engine and ns.engine:GetState() ~= "IDLE" and ns.engine:GetState() ~= "COMPLETE" then
        Compat.Print("Finish or cancel the current round before changing channels.")
        return
      end
      Database.Settings().lastChannel = info.id
      UI.Refresh()
    end)
    frame.channelButtons[i] = button
    previous = button
  end

  local flavorCheck = CreateFrame("CheckButton", nil, frame, "UICheckButtonTemplate")
  flavorCheck:SetPoint("TOPLEFT", frame.channelButtons[1], "BOTTOMLEFT", -4, -6)
  flavorCheck:SetScript("OnClick", function(self)
    Database.Settings().flavor = self:GetChecked() and true or false
  end)
  local flavorLabel = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  flavorLabel:SetPoint("LEFT", flavorCheck, "RIGHT", 2, 0)
  flavorLabel:SetText("Benjamin's flavor lines")
  frame.flavorCheck = flavorCheck

  local listTitle = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  listTitle:SetPoint("TOPLEFT", flavorCheck, "BOTTOMLEFT", 4, -8)
  listTitle:SetText("Entrants")

  local listBg = Compat.CreateBackdropFrame("Frame", nil, frame)
  listBg:SetPoint("TOPLEFT", listTitle, "BOTTOMLEFT", 0, -6)
  listBg:SetSize(390, VISIBLE_ROWS * ROW_HEIGHT + 10)
  Compat.ApplyBackdrop(listBg)

  local scroll = CreateFrame("ScrollFrame", "BenjaminsGamblingExtravaganzaScroll", listBg, "FauxScrollFrameTemplate")
  scroll:SetPoint("TOPLEFT", 6, -4)
  scroll:SetPoint("BOTTOMRIGHT", -26, 4)
  scroll:SetScript("OnVerticalScroll", function(self, offset)
    FauxScrollFrame_OnVerticalScroll(self, offset, ROW_HEIGHT, UI.Refresh)
  end)
  frame.scroll = scroll

  for i = 1, VISIBLE_ROWS do
    local row = CreateFrame("Frame", nil, listBg)
    row:SetSize(350, ROW_HEIGHT)
    if i == 1 then
      row:SetPoint("TOPLEFT", listBg, "TOPLEFT", 8, -6)
    else
      row:SetPoint("TOPLEFT", rows[i - 1], "BOTTOMLEFT", 0, 0)
    end
    row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.name:SetPoint("LEFT", 0, 0)
    row.name:SetWidth(240)
    row.name:SetJustifyH("LEFT")
    row.status = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.status:SetPoint("RIGHT", 0, 0)
    row.status:SetJustifyH("RIGHT")
    rows[i] = row
  end

  local footer = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  footer:SetPoint("TOPLEFT", listBg, "BOTTOMLEFT", 0, -8)
  footer:SetPoint("RIGHT", frame, "RIGHT", -16, 0)
  footer:SetJustifyH("LEFT")
  frame.footer = footer

  local openButton = makeButton(frame, "Open Entries", 120)
  openButton:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 16, 42)
  openButton:SetScript("OnClick", function()
    ns.Controller.OpenEntries(frame.wagerBox:GetText(), Database.Settings().lastChannel)
  end)
  frame.openButton = openButton

  local startButton = makeButton(frame, "Start Rolls", 100)
  startButton:SetPoint("LEFT", openButton, "RIGHT", 6, 0)
  startButton:SetScript("OnClick", function()
    ns.Controller.StartRolls()
  end)
  frame.startButton = startButton

  local remindButton = makeButton(frame, "Remind", 80)
  remindButton:SetPoint("LEFT", startButton, "RIGHT", 6, 0)
  remindButton:SetScript("OnClick", function()
    ns.Controller.Remind()
  end)
  frame.remindButton = remindButton

  local finishButton = makeButton(frame, "Finish", 80)
  finishButton:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 16, 14)
  finishButton:SetScript("OnClick", function()
    ns.Controller.Finish()
  end)
  frame.finishButton = finishButton

  local cancelButton = makeButton(frame, "Cancel", 80)
  cancelButton:SetPoint("LEFT", finishButton, "RIGHT", 6, 0)
  cancelButton:SetScript("OnClick", function()
    ns.Controller.Cancel()
  end)
  frame.cancelButton = cancelButton

  local statsButton = makeButton(frame, "Stats", 80)
  statsButton:SetPoint("LEFT", cancelButton, "RIGHT", 6, 0)
  statsButton:SetScript("OnClick", function()
    ns.Controller.Stats()
  end)
  frame.statsButton = statsButton

  UI.Refresh()
  return frame
end

function UI.Toggle()
  UI.Create()
  if frame:IsShown() then
    frame:Hide()
  else
    frame:Show()
    UI.Refresh()
  end
end

function UI.Show()
  UI.Create()
  frame:Show()
  UI.Refresh()
end

return UI
