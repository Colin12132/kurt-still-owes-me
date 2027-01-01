-- Per-character first-run setup. Role is stored in SavedVariablesPerCharacter.

local addonName, ns = ...
ns = ns or {}

local Database = ns.Database
local CharStore = ns.CharStore
local Settings = ns.Settings
local Layout = ns.Layout
local Compat = ns.Compat

local Wizard = {}
ns.SetupWizard = Wizard

local frame
local draft
local step

local function defaults()
  local settings = Database.Settings()
  return {
    role = settings.role == "gambler" and "gambler" or "dealer",
    casinoName = settings.casinoName or Settings.DEFAULT_CASINO_NAME,
    dealerName = settings.dealerName or Settings.DEFAULT_DEALER_NAME,
    dealerTitle = settings.dealerTitle or Settings.DEFAULT_DEALER_TITLE,
    flavor = settings.flavor ~= false,
    announcePlug = settings.announcePlug ~= false,
    autoCloseEntries = settings.autoCloseEntries ~= false,
    entryTime = settings.entryTime or 30,
    lastChannel = settings.lastChannel or "RAID",
    gamblerNickname = settings.gamblerNickname or "",
    showWagerPopup = settings.showWagerPopup ~= false,
    showMinimapButton = settings.showMinimapButton ~= false,
    uiScale = settings.uiScale or 1,
    textSize = settings.textSize or 1,
  }
end

local function hideAll()
  if not frame then
    return
  end
  for i = 1, #frame.widgets do
    local widget = frame.widgets[i]
    widget:Hide()
    if widget.SetParent then
      widget:SetParent(nil)
    end
    if widget.label then
      widget.label:Hide()
    end
  end
  frame.widgets = {}
  frame.casinoBox = nil
  frame.dealerBox = nil
  frame.titleBox = nil
  frame.flavorCheck = nil
  frame.plugCheck = nil
  frame.closeCheck = nil
  frame.entryBox = nil
  frame.nickBox = nil
  frame.popupCheck = nil
  frame.minimapCheck = nil
end

local function track(widget)
  frame.widgets[#frame.widgets + 1] = widget
  return widget
end

local function label(text, y)
  local font = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  font:SetPoint("TOPLEFT", 20, y)
  font:SetText(text)
  return track(font)
end

local function edit(value, y, maxLetters)
  local box = CreateFrame("EditBox", nil, frame, "InputBoxTemplate")
  box:SetSize(240, 20)
  box:SetPoint("TOPLEFT", 20, y)
  box:SetAutoFocus(false)
  box:SetMaxLetters(maxLetters or 32)
  box:SetText(value or "")
  return track(box)
end

local function check(text, checked, y)
  local button = CreateFrame("CheckButton", nil, frame, "UICheckButtonTemplate")
  button:SetPoint("TOPLEFT", 16, y)
  button:SetChecked(checked and true or false)
  local font = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  font:SetPoint("LEFT", button, "RIGHT", 4, 0)
  font:SetText(text)
  button.label = track(font)
  return track(button)
end

local function applyDraft()
  local settings = Database.Settings()
  local charDb = Database.Char()
  if draft.showMinimapButton == nil then
    draft.showMinimapButton = true
  end
  for key, value in pairs(draft) do
    -- Keep a value the player already saved when the wizard field was left as-is.
    if charDb[key] == nil or value ~= nil then
      settings[key] = value
    end
  end
  CharStore.Apply(charDb, draft)
  settings.setupDone = true
  if Layout and Layout.MainTab then
    settings.lastTab = Layout.MainTab(settings.role)
  end
end

local function finish()
  applyDraft()
  frame:Hide()
  if ns.UI and ns.UI.ApplyRole then
    ns.UI.ApplyRole()
  end
  if ns.UI and ns.UI.Show then
    ns.UI.Show()
  end
  if ns.MinimapButton and ns.MinimapButton.ApplyVisibility then
    ns.MinimapButton.ApplyVisibility()
  end
  if ns.Controller and ns.Controller.BroadcastNickname then
    ns.Controller.BroadcastNickname()
  end
end

local function render()
  hideAll()
  frame.back:SetShown(step > 1)
  frame.next:SetShown(step < 5)
  frame.finish:SetShown(step == 5)
  if step == 1 then
    frame.title:SetText("Are you a Dealer or a Gambler?")
    label("This choice is saved for this character only.", -48)
    local dealer = track(CreateFrame("Button", nil, frame, "UIPanelButtonTemplate"))
    dealer:SetSize(100, 22)
    dealer:SetPoint("TOPLEFT", 20, -80)
    dealer:SetText("Dealer")
    dealer:SetScript("OnClick", function()
      draft.role = "dealer"
      step = 2
      render()
    end)
    local gambler = track(CreateFrame("Button", nil, frame, "UIPanelButtonTemplate"))
    gambler:SetSize(100, 22)
    gambler:SetPoint("LEFT", dealer, "RIGHT", 12, 0)
    gambler:SetText("Gambler")
    gambler:SetScript("OnClick", function()
      draft.role = "gambler"
      step = 2
      render()
    end)
    frame.next:Hide()
    return
  end
  if step == 2 then
    frame.title:SetText("Sizing")
    label("UI scale and text size. These apply right away.", -48)
    label("UI scale: " .. string.format("%.2f", draft.uiScale or 1), -78)
    local uiSlider = track(CreateFrame("Slider", nil, frame, "OptionsSliderTemplate"))
    uiSlider:SetPoint("TOPLEFT", 24, -100)
    uiSlider:SetWidth(220)
    uiSlider:SetMinMaxValues(0.75, 2)
    uiSlider:SetValueStep(0.05)
    uiSlider:SetObeyStepOnDrag(true)
    uiSlider:SetValue(draft.uiScale or 1)
    uiSlider:SetScript("OnValueChanged", function(_, value)
      draft.uiScale = value
      Database.Settings().uiScale = value
      if ns.Sizing and ns.Sizing.Apply then
        ns.Sizing.Apply()
      end
    end)
    label("Text size: " .. string.format("%.2f", draft.textSize or 1), -140)
    local textSlider = track(CreateFrame("Slider", nil, frame, "OptionsSliderTemplate"))
    textSlider:SetPoint("TOPLEFT", 24, -162)
    textSlider:SetWidth(220)
    textSlider:SetMinMaxValues(0.8, 1.5)
    textSlider:SetValueStep(0.05)
    textSlider:SetObeyStepOnDrag(true)
    textSlider:SetValue(draft.textSize or 1)
    textSlider:SetScript("OnValueChanged", function(_, value)
      draft.textSize = value
      Database.Settings().textSize = value
      if ns.Sizing and ns.Sizing.Apply then
        ns.Sizing.Apply()
      end
    end)
    local preview = label("Preview: Nickname (Character)  1000000", -210)
    if ns.Fonts and ns.Fonts.Walk then
      ns.Fonts.Walk(frame)
    end
    preview:SetText("Preview: Nickname (Character)  1000000")
    return
  end
  if step == 3 and draft.role == "dealer" then
    frame.title:SetText("Dealer setup")
    label("Casino name", -44)
    frame.casinoBox = edit(draft.casinoName, -62, Settings.CASINO_NAME_MAX)
    label("Dealer name", -90)
    frame.dealerBox = edit(draft.dealerName, -108, Settings.DEALER_NAME_MAX)
    label("Dealer title", -136)
    frame.titleBox = edit(draft.dealerTitle, -154, Settings.DEALER_TITLE_MAX)
    frame.flavorCheck = check("Flavor lines", draft.flavor, -184)
    local link = track(CreateFrame("Button", nil, frame, "UIPanelButtonTemplate"))
    link:SetSize(150, 20)
    link:SetPoint("TOPLEFT", 180, -186)
    link:SetText("Edit flavor lines")
    link:SetScript("OnClick", function()
      if ns.FlavorEditor and ns.FlavorEditor.Open then
        ns.FlavorEditor.Open()
      end
    end)
    frame.plugCheck = check("CurseForge ad", draft.announcePlug, -212)
    frame.closeCheck = check("Auto-close entries", draft.autoCloseEntries, -240)
    label("Entry seconds", -268)
    frame.entryBox = edit(tostring(draft.entryTime or 30), -286, 3)
    label("Default channel: " .. tostring(draft.lastChannel or "RAID"), -314)
    local channels = Settings.CHANNELS or {}
    local previous
    for i = 1, #channels do
      local button = track(CreateFrame("Button", nil, frame, "UIPanelButtonTemplate"))
      button:SetSize(70, 20)
      if previous then
        button:SetPoint("LEFT", previous, "RIGHT", 6, 0)
      else
        button:SetPoint("TOPLEFT", 20, -334)
      end
      button:SetText(channels[i].label)
      button:SetScript("OnClick", function()
        draft.lastChannel = channels[i].value
        render()
      end)
      previous = button
    end
    return
  end
  if step == 3 then
    frame.title:SetText("Gambler setup")
    label("Gambler nickname", -48)
    frame.nickBox = edit(draft.gamblerNickname, -68, CharStore.NICKNAME_MAX)
    frame.popupCheck = check("Wager pop-up", draft.showWagerPopup, -100)
    frame.minimapCheck = check("Show minimap button", draft.showMinimapButton ~= false, -128)
    return
  end
  if step == 4 then
    frame.title:SetText("Check these choices")
    local lines
    if draft.role == "dealer" then
      lines = {
        "Role: Dealer",
        "Casino: " .. tostring(draft.casinoName),
        "Dealer: " .. tostring(draft.dealerName) .. " · " .. tostring(draft.dealerTitle),
        "Flavor lines: " .. (draft.flavor and "on" or "off"),
        "Ad: " .. (draft.announcePlug and "on" or "off"),
        "Auto-close: " .. (draft.autoCloseEntries and (tostring(draft.entryTime) .. "s") or "off"),
        "Channel: " .. tostring(draft.lastChannel),
      }
    else
      lines = {
        "Role: Gambler",
        "Nickname: " .. (draft.gamblerNickname ~= "" and draft.gamblerNickname or "character name"),
        "Wager pop-up: " .. (draft.showWagerPopup and "on" or "off"),
        "Minimap button: " .. (draft.showMinimapButton and "on" or "off"),
      }
    end
    for i = 1, #lines do
      label(lines[i], -40 - (i - 1) * 18)
    end
    frame.next:SetText("Finish")
    return
  end
end

local function capture()
  if not frame or not draft then
    return
  end
  if frame.casinoBox and frame.casinoBox:IsShown() then
    draft.casinoName = frame.casinoBox:GetText()
    draft.dealerName = frame.dealerBox:GetText()
    draft.dealerTitle = frame.titleBox:GetText()
    draft.flavor = frame.flavorCheck:GetChecked() and true or false
    draft.announcePlug = frame.plugCheck:GetChecked() and true or false
    draft.autoCloseEntries = frame.closeCheck:GetChecked() and true or false
    draft.entryTime = tonumber(frame.entryBox:GetText()) or draft.entryTime
  end
  if frame.nickBox and frame.nickBox:IsShown() then
    draft.gamblerNickname = CharStore.SanitizeNickname(frame.nickBox:GetText())
    draft.showWagerPopup = frame.popupCheck:GetChecked() and true or false
    -- Only the gambler step shows this checkbox. A hidden or missing box
    -- must not write false over a dealer's saved minimap choice.
    if frame.minimapCheck and frame.minimapCheck:IsShown() then
      draft.showMinimapButton = frame.minimapCheck:GetChecked() and true or false
    end
  end
end

function Wizard.Show()
  draft = defaults()
  step = 1
  if frame then
    frame:Show()
    render()
    return frame
  end
  frame = CreateFrame("Frame", "KSOMSetupWizard", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
  frame:SetSize(400, 460)
  frame:SetPoint("CENTER")
  frame:SetFrameStrata("DIALOG")
  frame:EnableMouse(true)
  if frame.SetBackdrop then
    frame:SetBackdrop({
      bgFile = "Interface\\Buttons\\WHITE8X8",
      edgeFile = "Interface\\Buttons\\WHITE8X8",
      edgeSize = 1,
    })
    frame:SetBackdropColor(0.05, 0.07, 0.06, 0.96)
    frame:SetBackdropBorderColor(0.18, 0.55, 0.32, 1)
  end
  frame.widgets = {}
  frame.title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  frame.title:SetPoint("TOP", 0, -16)
  frame.back = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
  frame.back:SetSize(70, 22)
  frame.back:SetPoint("BOTTOMLEFT", 16, 14)
  frame.back:SetText("Back")
  frame.back:SetScript("OnClick", function()
    capture()
    step = math.max(1, step - 1)
    frame.next:SetText("Next")
    render()
  end)
  frame.next = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
  frame.next:SetSize(70, 22)
  frame.next:SetPoint("BOTTOMRIGHT", -16, 14)
  frame.next:SetText("Next")
  frame.next:SetScript("OnClick", function()
    capture()
    if step == 4 then
      finish()
      return
    end
    step = math.min(4, step + 1)
    render()
  end)
  frame.finish = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
  frame.finish:SetSize(70, 22)
  frame.finish:SetPoint("BOTTOMRIGHT", -16, 14)
  frame.finish:SetText("Finish")
  frame.finish:SetScript("OnClick", function()
    capture()
    finish()
  end)
  frame.skip = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
  frame.skip:SetSize(70, 22)
  frame.skip:SetPoint("BOTTOM", 0, 14)
  frame.skip:SetText("Skip")
  frame.skip:SetScript("OnClick", function()
    CharStore.Skip(Database.Char(), Database.Get().settings)
    Database.Settings().setupDone = true
    Database.Char().setupDone = true
    frame:Hide()
    if ns.UI and ns.UI.ApplyRole then
      ns.UI.ApplyRole()
    end
    if ns.UI and ns.UI.Show then
      ns.UI.Show()
    end
  end)
  if ns.Sizing and ns.Sizing.Register then
    ns.Sizing.Register(frame)
  end
  render()
  return frame
end

function Wizard.ShowIfNeeded()
  if CharStore and CharStore.NeedsSetup(Database.Char()) then
    Wizard.Show()
    return true
  end
  return false
end

return Wizard
