local addonName, ns = ...
ns = ns or {}

local Database = ns.Database
local Stats = ns.Stats
local Gambler = ns.Gambler
local Export = ns.Export
local Layout = ns.Layout
local Compat = ns.Compat

local ExportFrame = {}
ns.ExportFrame = ExportFrame

local frame
local HINT = "Press Ctrl+C to copy, then paste into Google Sheets or Excel"

local function dealerCsv(mode)
  local filter = Stats.NormalizeFilter(Database.Settings().statsFilter)
  local view = Database.GetStatsView("alltime", filter)
  if mode == "totals" then
    return Export.DealerTotalsCsv(view.rows, view.history)
  end
  if mode == "tabs" then
    local TabLedger = ns.TabLedger
    local rows = TabLedger and TabLedger.Rows(Database.Get().tabLedger) or {}
    return Export.DealerTabsCsv(rows)
  end
  return Export.DealerHistoryCsv(view.history, Database.Debts(), Stats)
end

local function gamblerCsv(mode)
  local db = Database.Get()
  if mode == "totals" then
    return Export.GamblerTotalsCsv(db.gamblerStats, Gambler)
  end
  return Export.GamblerHistoryCsv(db.gamblerHistory or {})
end

local function currentCsv()
  if not frame then
    return ""
  end
  if frame.source == "gambler" then
    return gamblerCsv(frame.mode)
  end
  return dealerCsv(frame.mode)
end

local function refreshText()
  if not frame or not frame.editBox then
    return
  end
  local csv = currentCsv()
  frame.editBox:SetText(csv)
  frame.editBox:SetFocus()
  frame.editBox:HighlightText()
  if frame.modeHistory then
    if frame.mode == "history" then
      frame.modeHistory:Disable()
      frame.modeTotals:Enable()
    else
      frame.modeHistory:Enable()
      frame.modeTotals:Disable()
    end
  end
  if frame.sourceLabel then
    if frame.source == "gambler" then
      frame.sourceLabel:SetText("Gambler My Stats")
    else
      local filter = Stats.FilterLabel(Database.Settings().statsFilter)
      frame.sourceLabel:SetText("Dealer Stats · " .. filter)
    end
  end
end

local function applySize()
  if not frame then
    return
  end
  local width = frame:GetWidth() or 520
  local height = frame:GetHeight() or 360
  if frame.scroll then
    frame.scroll:SetSize(math.max(200, width - 48), math.max(120, height - 110))
  end
  if frame.editBox then
    frame.editBox:SetWidth(math.max(180, width - 72))
    local textHeight = frame.editBox.GetStringHeight and frame.editBox:GetStringHeight() or 120
    frame.editBox:SetHeight(math.max(textHeight + 20, (frame.scroll and frame.scroll:GetHeight()) or 120))
  end
end

function ExportFrame.Create()
  if frame then
    return frame
  end

  frame = CreateFrame("Frame", "KSOMExportFrame", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
  frame:SetSize(560, 380)
  frame:SetPoint("CENTER")
  frame:SetFrameStrata("DIALOG")
  frame:SetMovable(true)
  frame:SetResizable(true)
  frame:EnableMouse(true)
  frame:RegisterForDrag("LeftButton")
  frame:SetClampedToScreen(true)
  if frame.SetResizeBounds then
    frame:SetResizeBounds(420, 260, 900, 700)
  end
  if frame.SetBackdrop then
    frame:SetBackdrop({
      bgFile = "Interface\\Buttons\\WHITE8X8",
      edgeFile = "Interface\\Buttons\\WHITE8X8",
      edgeSize = 1,
    })
    frame:SetBackdropColor(0.05, 0.07, 0.06, 0.96)
    frame:SetBackdropBorderColor(0.18, 0.55, 0.32, 1)
  end
  frame:SetScript("OnDragStart", frame.StartMoving)
  frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
  frame:Hide()
  tinsert(UISpecialFrames, frame:GetName())

  local title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  title:SetPoint("TOPLEFT", 16, -14)
  title:SetText("Export stats")
  frame.title = title

  local sourceLabel = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  sourceLabel:SetPoint("LEFT", title, "RIGHT", 12, 0)
  frame.sourceLabel = sourceLabel

  local historyButton = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
  historyButton:SetSize(120, 22)
  historyButton:SetPoint("TOPLEFT", 16, -40)
  historyButton:SetText("Round history")
  historyButton:SetScript("OnClick", function()
    frame.mode = "history"
    refreshText()
  end)
  frame.modeHistory = historyButton

  local totalsButton = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
  totalsButton:SetSize(120, 22)
  totalsButton:SetPoint("LEFT", historyButton, "RIGHT", 8, 0)
  totalsButton:SetText("Player totals")
  totalsButton:SetScript("OnClick", function()
    frame.mode = "totals"
    refreshText()
  end)
  frame.modeTotals = totalsButton

  local tabsButton = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
  tabsButton:SetSize(80, 22)
  tabsButton:SetPoint("LEFT", totalsButton, "RIGHT", 8, 0)
  tabsButton:SetText("Tabs")
  tabsButton:SetScript("OnClick", function()
    frame.mode = "tabs"
    refreshText()
  end)
  frame.modeTabs = tabsButton

  local hint = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  hint:SetPoint("TOPLEFT", historyButton, "BOTTOMLEFT", 0, -8)
  hint:SetPoint("RIGHT", frame, "RIGHT", -16, 0)
  hint:SetJustifyH("LEFT")
  hint:SetText(HINT)
  frame.hint = hint

  local scroll = CreateFrame("ScrollFrame", "KSOMExportScroll", frame, "UIPanelScrollFrameTemplate")
  scroll:SetPoint("TOPLEFT", hint, "BOTTOMLEFT", 0, -8)
  scroll:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -32, 44)
  frame.scroll = scroll

  local editBox = CreateFrame("EditBox", nil, scroll)
  editBox:SetMultiLine(true)
  editBox:SetAutoFocus(true)
  editBox:SetFontObject(ChatFontNormal or GameFontHighlightSmall)
  editBox:SetWidth(480)
  editBox:SetHeight(240)
  editBox:SetScript("OnEscapePressed", function()
    frame:Hide()
  end)
  scroll:SetScrollChild(editBox)
  frame.editBox = editBox

  local closeButton = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
  closeButton:SetSize(80, 22)
  closeButton:SetPoint("BOTTOMRIGHT", -16, 14)
  closeButton:SetText("Close")
  closeButton:SetScript("OnClick", function()
    frame:Hide()
  end)
  frame.closeButton = closeButton

  local grip = CreateFrame("Button", nil, frame)
  grip:SetSize(16, 16)
  grip:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -4, 4)
  grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
  grip:SetScript("OnMouseDown", function()
    frame:StartSizing("BOTTOMRIGHT")
  end)
  grip:SetScript("OnMouseUp", function()
    frame:StopMovingOrSizing()
    applySize()
  end)
  frame.resizeGrip = grip

  frame:SetScript("OnSizeChanged", applySize)
  frame.source = "dealer"
  frame.mode = "history"
  return frame
end

function ExportFrame.Open(source, mode)
  ExportFrame.Create()
  frame.source = source == "gambler" and "gambler" or "dealer"
  frame.mode = Export.NormalizeMode(mode)
  frame:Show()
  applySize()
  refreshText()
  return frame
end

function ExportFrame.Toggle(source)
  ExportFrame.Create()
  if frame:IsShown() and frame.source == (source == "gambler" and "gambler" or "dealer") then
    frame:Hide()
    return
  end
  ExportFrame.Open(source)
end

return ExportFrame
