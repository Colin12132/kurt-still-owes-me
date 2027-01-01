local addonName, ns = ...
ns = ns or {}

local Database = ns.Database
local Settings = ns.Settings

local Panel = {}
ns.SettingsPanel = Panel

-- Retail names the options API Settings. Alias it so this file can keep using
-- the addon's own Settings module through ns.Settings.
local SettingsAPI = _G.Settings

local category
local registeredSettings = {}
local casinoCanvas
local registering = false
local syncingSetting = false
-- Retail can fire setting callbacks after Register() returns. Those writes
-- are not user edits. Keep ignoring them until login finishes restoring saves.
local loginLocked = false
local loginSnapshot = nil
-- Plain table for the Retail Settings API. The live settings object is a
-- metatable view, and the API can write schema defaults back onto whatever
-- table it was given during registration.
local settingsMirror = {}

local function refreshMirror()
  local live = Database.Settings()
  for i = 1, #Settings.SCHEMA do
    local key = Settings.SCHEMA[i].key
    settingsMirror[key] = live[key]
  end
end

local function variableType(defaultValue)
  local kind = type(defaultValue)
  if SettingsAPI and SettingsAPI.VarType then
    if kind == "boolean" then
      return SettingsAPI.VarType.Boolean
    end
    if kind == "number" then
      return SettingsAPI.VarType.Number
    end
    return SettingsAPI.VarType.String
  end
  return kind
end

local function refreshAfterSave(key)
  local UI = ns.UI
  if UI and UI.ApplySettings then
    UI.ApplySettings()
  end
  if UI and UI.RefreshSubtitle then
    UI.RefreshSubtitle()
  end
  if UI and UI.Refresh then
    UI.Refresh()
  end
  if ns.GamblerUI and ns.GamblerUI.Refresh then
    ns.GamblerUI.Refresh()
  end
  if key == "banListName" and ns.UI and ns.UI.RefreshPersona then
    ns.UI.RefreshPersona()
  end
  if key == "role" and ns.UI and ns.UI.ApplyRole then
    ns.UI.ApplyRole()
  end
  if key == "showWagerPopup" and ns.WagerPopup and ns.WagerPopup.Refresh then
    ns.WagerPopup.Refresh()
  end
  if key == "showLootRollPopup" and ns.LootRollPopup and ns.LootRollPopup.Refresh then
    ns.LootRollPopup.Refresh()
  end
  if key == "uiScale" or key == "textSize" or key == "popupScale" or key == "popupScaleFollowUI" then
    if ns.Sizing and ns.Sizing.Apply then
      ns.Sizing.Apply()
    end
  end
  if key == "showMinimapButton" or key == "casinoIcon" or key == "pictureSource" then
    if ns.MinimapButton and ns.MinimapButton.ApplyVisibility then
      ns.MinimapButton.ApplyVisibility()
    end
  end
end

local function applyChange(key, value, force)
  -- Retail sliders can fire their callback while the panel is registering.
  -- That write used the slider minimum, which saved default wager as 2.
  -- User-initiated casino saves pass force so a stuck registering flag
  -- cannot swallow OK / Enter / Reset.
  if registering and not force then
    return
  end
  if loginLocked and not force then
    return
  end
  if syncingSetting and not force then
    return
  end
  local settings = Database.Settings()
  settings[key] = Settings.SanitizeValue(key, value)
  settingsMirror[key] = settings[key]
  if key == "chatCooldown" and ns.throttle then
    ns.throttle.cooldown = settings.chatCooldown
  end
  refreshAfterSave(key)
end

local function addChoiceOptions(option)
  return function()
    local container = SettingsAPI.CreateControlTextContainer()
    local choices = option.choices or {}
    for i = 1, #choices do
      container:Add(choices[i].value, choices[i].label)
    end
    return container:GetData()
  end
end

function Panel.SyncSetting(key)
  local setting = registeredSettings[key]
  local value = Database.Settings()[key]
  if setting and setting.SetValue and value ~= nil then
    syncingSetting = true
    local ok = pcall(setting.SetValue, setting, value)
    syncingSetting = false
    if not ok then
      -- Keep the saved addon value even if the Settings API rejects the write.
    end
    -- Retail can write the previous registered value back onto the table.
    Database.Settings()[key] = Settings.SanitizeValue(key, value)
    settingsMirror[key] = Database.Settings()[key]
  end
end

local function saveCasinoValue(key, value)
  if casinoCanvas and not casinoCanvas.ready then
    return
  end
  local sanitized = Settings.SanitizeValue(key, value)
  applyChange(key, sanitized, true)
  Panel.SyncSetting(key)
  Database.Settings()[key] = sanitized
  refreshAfterSave(key)
  if casinoCanvas and casinoCanvas.Refresh then
    casinoCanvas:Refresh()
  end
end

local function setRadioChecked(radio, checked)
  if not radio then
    return
  end
  radio:SetChecked(checked and true or false)
  local texture = radio.GetCheckedTexture and radio:GetCheckedTexture()
  if texture and texture.SetShown then
    texture:SetShown(checked and true or false)
  end
end

local function refreshRadioGroup(radios, selected)
  radios = radios or {}
  for i = 1, #radios do
    setRadioChecked(radios[i], radios[i].source == selected)
  end
end

local function collectIcons()
  local icons = {}
  local seen = {}
  local function addFrom(getter)
    if type(getter) ~= "function" then
      return
    end
    local list = {}
    getter(list)
    for i = 1, #list do
      local icon = list[i]
      if icon and not seen[icon] then
        seen[icon] = true
        icons[#icons + 1] = icon
      end
    end
  end
  addFrom(GetMacroIcons)
  addFrom(GetMacroItemIcons)
  if #icons == 0 then
    icons = { 134400, 133784, 134414, 135725, 136243, 132089 }
  end
  return icons
end

local function openIconPicker(onPicked)
  if IconSelectorPopupFrame and IconSelectorPopupFrame.Show then
    IconSelectorPopupFrame.selectedIcon = Database.Settings().casinoIcon
    IconSelectorPopupFrame:Show()
    if IconSelectorPopupFrame.OkayButton then
      IconSelectorPopupFrame.OkayButton:SetScript("OnClick", function()
        local icon = IconSelectorPopupFrame.selectedIcon
        if not icon and IconSelectorPopupFrame.IconSelector then
          icon = IconSelectorPopupFrame.IconSelector.selectedIcon
        end
        if icon then
          onPicked(icon)
        end
        IconSelectorPopupFrame:Hide()
      end)
    end
    return
  end

  local picker = Panel.iconPicker
  if not picker then
    picker = CreateFrame("Frame", "KSOMIconPicker", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    picker:SetSize(360, 320)
    picker:SetPoint("CENTER")
    picker:SetFrameStrata("DIALOG")
    picker:EnableMouse(true)
    if picker.SetBackdrop then
      picker:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Buttons\\WHITE8X8",
        edgeSize = 1,
      })
      picker:SetBackdropColor(0.05, 0.07, 0.06, 0.96)
      picker:SetBackdropBorderColor(0.18, 0.55, 0.32, 1)
    end
    local title = picker:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    title:SetPoint("TOP", 0, -10)
    title:SetText("Pick an icon")
    local search = CreateFrame("EditBox", nil, picker, "InputBoxTemplate")
    search:SetSize(180, 20)
    search:SetPoint("TOPLEFT", 16, -32)
    search:SetAutoFocus(false)
    picker.search = search
    local hint = picker:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    hint:SetPoint("LEFT", search, "RIGHT", 8, 0)
    hint:SetText("Search by file ID")
    picker.buttons = {}
    picker:Hide()
    Panel.iconPicker = picker
  end

  local icons = collectIcons()
  local function refreshGrid()
    local query = picker.search:GetText() or ""
    local shown = 0
    for i = 1, #picker.buttons do
      picker.buttons[i]:Hide()
    end
    for i = 1, #icons do
      local icon = icons[i]
      if query == "" or tostring(icon):find(query, 1, true) then
        shown = shown + 1
        if shown > 48 then
          break
        end
        local button = picker.buttons[shown]
        if not button then
          button = CreateFrame("Button", nil, picker)
          button:SetSize(32, 32)
          local tex = button:CreateTexture(nil, "ARTWORK")
          tex:SetAllPoints()
          button.icon = tex
          picker.buttons[shown] = button
        end
        local col = (shown - 1) % 8
        local row = math.floor((shown - 1) / 8)
        button:ClearAllPoints()
        button:SetPoint("TOPLEFT", 16 + col * 40, -60 - row * 40)
        button.icon:SetTexture(icon)
        button:SetScript("OnClick", function()
          onPicked(icon)
          picker:Hide()
        end)
        button:Show()
      end
    end
  end
  picker.search:SetScript("OnTextChanged", refreshGrid)
  picker.search:SetText("")
  refreshGrid()
  picker:Show()
end

function Panel.BuildCasinoCanvas(parentCategory)
  if casinoCanvas or not SettingsAPI or not SettingsAPI.RegisterCanvasLayoutSubcategory then
    return casinoCanvas
  end

  local canvas = CreateFrame("Frame", "KSOMCasinoSettingsCanvas", UIParent)
  canvas:SetSize(600, 740)
  casinoCanvas = canvas

  local header = canvas:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  header:SetPoint("TOPLEFT", 16, -16)
  header:SetText("Your Casino")

  local nameLabel = canvas:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  nameLabel:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 0, -16)
  nameLabel:SetText("Casino name")

  local nameBox = CreateFrame("EditBox", nil, canvas, "InputBoxTemplate")
  nameBox:SetSize(240, 20)
  nameBox:SetPoint("LEFT", nameLabel, "RIGHT", 12, 0)
  nameBox:SetAutoFocus(false)
  nameBox:SetMaxLetters(Settings.CASINO_NAME_MAX)
  nameBox:SetText(Database.Settings().casinoName or Settings.DEFAULT_CASINO_NAME)
  local nameOk = CreateFrame("Button", nil, canvas, "UIPanelButtonTemplate")
  nameOk:SetSize(40, 20)
  nameOk:SetPoint("LEFT", nameBox, "RIGHT", 8, 0)
  nameOk:SetText("OK")
  local function applyCasinoName()
    saveCasinoValue("casinoName", nameBox:GetText())
  end
  nameBox:SetScript("OnEnterPressed", function(self)
    applyCasinoName()
    self:ClearFocus()
  end)
  nameBox:SetScript("OnEditFocusLost", applyCasinoName)
  nameOk:SetScript("OnClick", applyCasinoName)
  canvas.nameBox = nameBox
  canvas.nameOk = nameOk

  local nameHint = canvas:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  nameHint:SetPoint("TOPLEFT", nameLabel, "BOTTOMLEFT", 0, -6)
  nameHint:SetText("Up to " .. Settings.CASINO_NAME_MAX .. " characters. This replaces the window title and the name in chat announcements.")

  local function makeDealerField(labelText, key, maxLetters, anchor)
    local label = canvas:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    label:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -16)
    label:SetText(labelText)
    local box = CreateFrame("EditBox", nil, canvas, "InputBoxTemplate")
    box:SetSize(200, 20)
    box:SetPoint("LEFT", label, "RIGHT", 12, 0)
    box:SetAutoFocus(false)
    box:SetMaxLetters(maxLetters)
    local current = Database.Settings()[key]
    local option = Settings.GetOption(key)
    box:SetText(current or (option and option.default) or "")
    local okButton = CreateFrame("Button", nil, canvas, "UIPanelButtonTemplate")
    okButton:SetSize(40, 20)
    okButton:SetPoint("LEFT", box, "RIGHT", 8, 0)
    okButton:SetText("OK")
    local resetButton = CreateFrame("Button", nil, canvas, "UIPanelButtonTemplate")
    resetButton:SetSize(60, 20)
    resetButton:SetPoint("LEFT", okButton, "RIGHT", 6, 0)
    resetButton:SetText("Reset")
    local function apply()
      saveCasinoValue(key, box:GetText())
    end
    box:SetScript("OnEnterPressed", function(self)
      apply()
      self:ClearFocus()
    end)
    box:SetScript("OnEditFocusLost", apply)
    okButton:SetScript("OnClick", apply)
    resetButton:SetScript("OnClick", function()
      local option = Settings.GetOption(key)
      saveCasinoValue(key, option and option.default or "")
    end)
    return label, box
  end

  local dealerNameLabel, dealerNameBox = makeDealerField("Dealer name", "dealerName", Settings.DEALER_NAME_MAX, nameHint)
  canvas.dealerNameBox = dealerNameBox
  local dealerTitleLabel, dealerTitleBox = makeDealerField("Dealer title", "dealerTitle", Settings.DEALER_TITLE_MAX, dealerNameLabel)
  canvas.dealerTitleBox = dealerTitleBox
  local banListLabel, banListBox = makeDealerField("Ban list name", "banListName", Settings.BAN_LIST_NAME_MAX, dealerTitleLabel)
  canvas.banListBox = banListBox

  local pictureLabel = canvas:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  pictureLabel:SetPoint("TOPLEFT", banListLabel, "BOTTOMLEFT", 0, -16)
  pictureLabel:SetText("Picture source")

  canvas.radios = {}
  local previous = pictureLabel
  for i = 1, #Settings.PICTURE_SOURCES do
    local info = Settings.PICTURE_SOURCES[i]
    local radio = CreateFrame("CheckButton", nil, canvas, "UIRadioButtonTemplate")
    radio:SetPoint("TOPLEFT", previous, "BOTTOMLEFT", 0, -8)
    radio.source = info.value
    local label = canvas:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    label:SetPoint("LEFT", radio, "RIGHT", 4, 0)
    label:SetText(info.label)
    radio:SetScript("OnClick", function(self)
      refreshRadioGroup(canvas.radios, info.value)
      saveCasinoValue("pictureSource", info.value)
      setRadioChecked(self, true)
    end)
    canvas.radios[i] = radio
    previous = radio
  end

  local explanation = canvas:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  explanation:SetPoint("TOPLEFT", previous, "BOTTOMLEFT", 0, -8)
  explanation:SetPoint("RIGHT", canvas, "RIGHT", -16, 0)
  explanation:SetJustifyH("LEFT")
  canvas.explanation = explanation

  local pickButton = CreateFrame("Button", nil, canvas, "UIPanelButtonTemplate")
  pickButton:SetSize(120, 22)
  pickButton:SetPoint("TOPLEFT", explanation, "BOTTOMLEFT", 0, -8)
  pickButton:SetText("Pick an icon")
  pickButton:SetScript("OnClick", function()
    openIconPicker(function(icon)
      saveCasinoValue("casinoIcon", icon)
      saveCasinoValue("pictureSource", "icon")
    end)
  end)
  canvas.pickButton = pickButton

  local iconPreview = canvas:CreateTexture(nil, "ARTWORK")
  iconPreview:SetSize(32, 32)
  iconPreview:SetPoint("LEFT", pickButton, "RIGHT", 8, 0)
  canvas.iconPreview = iconPreview

  local helpBox = CreateFrame("Frame", nil, canvas, BackdropTemplateMixin and "BackdropTemplate" or nil)
  helpBox:SetPoint("TOPLEFT", pickButton, "BOTTOMLEFT", 0, -12)
  helpBox:SetPoint("RIGHT", canvas, "RIGHT", -16, 0)
  helpBox:SetHeight(230)
  if helpBox.SetBackdrop then
    helpBox:SetBackdrop({
      bgFile = "Interface\\Buttons\\WHITE8X8",
      edgeFile = "Interface\\Buttons\\WHITE8X8",
      edgeSize = 1,
    })
    helpBox:SetBackdropColor(0.05, 0.07, 0.06, 0.92)
    helpBox:SetBackdropBorderColor(0.18, 0.55, 0.32, 1)
  end
  local helpText = helpBox:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  helpText:SetPoint("TOPLEFT", 8, -8)
  helpText:SetPoint("BOTTOMRIGHT", -8, 8)
  helpText:SetJustifyH("LEFT")
  helpText:SetJustifyV("TOP")
  helpText:SetText(Settings.CUSTOM_IMAGE_HELP)
  canvas.helpBox = helpBox
  canvas.helpText = helpText

  function canvas:Refresh()
    local settings = Database.Settings()
    if not self.nameBox:HasFocus() then
      self.nameBox:SetText(settings.casinoName or Settings.DEFAULT_CASINO_NAME)
    end
    if self.dealerNameBox and not self.dealerNameBox:HasFocus() then
      self.dealerNameBox:SetText(settings.dealerName or Settings.DEFAULT_DEALER_NAME)
    end
    if self.dealerTitleBox and not self.dealerTitleBox:HasFocus() then
      self.dealerTitleBox:SetText(settings.dealerTitle or Settings.DEFAULT_DEALER_TITLE)
    end
    if self.banListBox and not self.banListBox:HasFocus() then
      self.banListBox:SetText(settings.banListName or Settings.DEFAULT_BAN_LIST_NAME)
    end
    local source = settings.pictureSource or "kurt"
    refreshRadioGroup(self.radios, source)
    self.explanation:SetText(Settings.PictureExplanation(source))
    self.pickButton:SetShown(source == "icon")
    self.iconPreview:SetShown(source == "icon")
    if source == "icon" then
      self.iconPreview:SetTexture(settings.casinoIcon or Settings.DEFAULT_CASINO_ICON)
    end
    self.helpBox:SetShown(source == "custom")
  end

  canvas:SetScript("OnShow", function(self)
    self:Refresh()
    self.ready = true
  end)

  SettingsAPI.RegisterCanvasLayoutSubcategory(parentCategory, canvas, "Your Casino")
  canvas:Refresh()
  canvas.ready = true
  return canvas
end

function Panel.Register()
  if category or not SettingsAPI or not SettingsAPI.RegisterVerticalLayoutCategory then
    return category
  end

  Database.Init()
  refreshMirror()
  local snapshot = {}
  for key, value in pairs(settingsMirror) do
    snapshot[key] = value
  end
  local layout
  registering = true
  loginLocked = true
  loginSnapshot = snapshot
  local ok, err = pcall(function()
    category, layout = SettingsAPI.RegisterVerticalLayoutCategory("Kurt Owes Me Gold")
    SettingsAPI.RegisterAddOnCategory(category)

    if layout and layout.AddInitializer and CreateSettingsListSectionHeaderInitializer then
      layout:AddInitializer(CreateSettingsListSectionHeaderInitializer("Dealer defaults"))
    end

    local debtsHeaderAdded = false
    for i = 1, #Settings.SCHEMA do
      local option = Settings.SCHEMA[i]
      local setting = SettingsAPI.RegisterAddOnSetting(
        category,
        "KSOM_" .. option.key,
        option.key,
        settingsMirror,
        variableType(option.default),
        option.label,
        option.default
      )
      setting:SetValueChangedCallback(function(_, value)
        applyChange(option.key, value)
      end)
      registeredSettings[option.key] = setting

      if option.panel == "debts" and not debtsHeaderAdded and layout and layout.AddInitializer and CreateSettingsListSectionHeaderInitializer then
        layout:AddInitializer(CreateSettingsListSectionHeaderInitializer("Ban list / debts"))
        debtsHeaderAdded = true
      end

      if option.panel == "casino" then
        -- Your Casino uses a custom canvas so the name box, picture radios,
        -- icon picker, and help text can sit together.
      elseif option.kind == "boolean" then
        SettingsAPI.CreateCheckbox(category, setting, option.tooltip)
      elseif option.kind == "number" then
        local sliderOptions = SettingsAPI.CreateSliderOptions(option.min, option.max, option.step)
        if sliderOptions.SetLabelFormatter and MinimalSliderWithSteppersMixin then
          sliderOptions:SetLabelFormatter(MinimalSliderWithSteppersMixin.Label.Right)
        end
        SettingsAPI.CreateSlider(category, setting, sliderOptions, option.tooltip)
      elseif option.kind == "choice" then
        SettingsAPI.CreateDropdown(category, setting, addChoiceOptions(option), option.tooltip)
      end
    end

    if layout and layout.AddInitializer and CreateSettingsButtonInitializer then
      layout:AddInitializer(CreateSettingsButtonInitializer(
        "Run setup again",
        "Run setup again",
        function()
          if ns.SetupWizard and ns.SetupWizard.Show then
            ns.SetupWizard.Show()
          end
        end,
        "Open the per-character setup wizard again.",
        true
      ))
      layout:AddInitializer(CreateSettingsButtonInitializer(
        "Edit flavor lines",
        "Edit flavor lines",
        function()
          if ns.FlavorEditor and ns.FlavorEditor.Open then
            ns.FlavorEditor.Open()
          end
        end,
        "Add, edit, or delete the dealer flavor lines.",
        true
      ))
      layout:AddInitializer(CreateSettingsButtonInitializer(
        "Reset sizing",
        "Reset sizing",
        function()
          if ns.Settings and ns.Settings.ApplySizingReset then
            ns.Settings.ApplySizingReset(Database.Settings())
          end
          if ns.SettingsPanel and ns.SettingsPanel.SyncSetting then
            ns.SettingsPanel.SyncSetting("uiScale")
            ns.SettingsPanel.SyncSetting("textSize")
            ns.SettingsPanel.SyncSetting("popupScale")
            ns.SettingsPanel.SyncSetting("popupScaleFollowUI")
          end
          if ns.Sizing and ns.Sizing.Apply then
            ns.Sizing.Apply()
          end
        end,
        "Restore UI scale, text size, and pop-up scale to their defaults.",
        true
      ))
      layout:AddInitializer(CreateSettingsButtonInitializer(
        "Reset pop-up size",
        "Reset pop-up size",
        function()
          if ns.WagerPopup and ns.WagerPopup.ResetSize then
            ns.WagerPopup.ResetSize()
          elseif ns.Settings and ns.Settings.ApplyPopupReset then
            ns.Settings.ApplyPopupReset(Database.Settings())
          end
        end,
        "Restore the wager pop-up size and position. Right-click the pop-up grip to do the same.",
        true
      ))
      layout:AddInitializer(CreateSettingsButtonInitializer(
        "Reset window",
        "Reset window",
        function()
          if UI and UI.ResetWindow then
            UI.ResetWindow()
          end
        end,
        "Restore the dealer window's default size, scale, and position.",
        true
      ))
    end

    Panel.BuildCasinoCanvas(category)
  end)
  registering = false
  -- Registration must not replace saved values with schema defaults.
  Panel.RestoreLoginSnapshot()
  if not ok then
    error(err)
  end
  return category
end

function Panel.RestoreLoginSnapshot()
  local snapshot = loginSnapshot
  if type(snapshot) ~= "table" then
    return
  end
  for key, value in pairs(snapshot) do
    if value ~= nil then
      Database.Settings()[key] = value
      settingsMirror[key] = value
    end
  end
end

function Panel.FinishLogin()
  Panel.RestoreLoginSnapshot()
  loginLocked = false
  if ns.MinimapButton and ns.MinimapButton.ApplyVisibility then
    ns.MinimapButton.ApplyVisibility()
  end
end

function Panel.Open()
  local registered = Panel.Register()
  if registered and SettingsAPI and SettingsAPI.OpenToCategory then
    SettingsAPI.OpenToCategory(registered:GetID())
    return true
  end
  if ns.Compat and ns.Compat.Print then
    ns.Compat.Print("Settings panel is not available on this client.")
  end
  return false
end

return Panel
