local addonName, ns = ...
ns = ns or {}

local Database = ns.Database
local Settings = ns.Settings
local UI = ns.UI

local Panel = {}
ns.SettingsPanel = Panel

-- Retail names the options API Settings. Alias it so this file can keep using
-- the addon's own Settings module through ns.Settings.
local SettingsAPI = _G.Settings

local category
local registeredSettings = {}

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

local function applyChange(key, value)
  local settings = Database.Settings()
  settings[key] = Settings.SanitizeValue(key, value)
  if key == "chatCooldown" and ns.throttle then
    ns.throttle.cooldown = settings.chatCooldown
  end
  if UI and UI.ApplySettings then
    UI.ApplySettings()
  end
  if UI and UI.Refresh then
    UI.Refresh()
  end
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

function Panel.Register()
  if category or not SettingsAPI or not SettingsAPI.RegisterVerticalLayoutCategory then
    return category
  end

  Database.Init()
  local saved = Database.Settings()
  local layout
  category, layout = SettingsAPI.RegisterVerticalLayoutCategory("Kurt Still Owes Me")
  SettingsAPI.RegisterAddOnCategory(category)

  if layout and layout.AddInitializer and CreateSettingsListSectionHeaderInitializer then
    layout:AddInitializer(CreateSettingsListSectionHeaderInitializer("Dealer defaults"))
  end

  for i = 1, #Settings.SCHEMA do
    local option = Settings.SCHEMA[i]
    local setting = SettingsAPI.RegisterAddOnSetting(
      category,
      "KSOM_" .. option.key,
      option.key,
      saved,
      variableType(option.default),
      option.label,
      option.default
    )
    setting:SetValueChangedCallback(function(_, value)
      applyChange(option.key, value)
    end)
    registeredSettings[option.key] = setting

    if option.kind == "boolean" then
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

  return category
end

function Panel.SyncSetting(key)
  local setting = registeredSettings[key]
  local value = Database.Settings()[key]
  if setting and setting.SetValue and value ~= nil then
    setting:SetValue(value)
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
