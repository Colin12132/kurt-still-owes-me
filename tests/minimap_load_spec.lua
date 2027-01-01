-- Full load cycle for the minimap button, including Retail settings registration.
-- Run from the repository root: lua tests/minimap_load_spec.lua

local function scriptDir()
  local source = debug.getinfo(1, "S").source
  if source:sub(1, 1) == "@" then
    source = source:sub(2)
  end
  return source:match("^(.*)[/\\]") or "."
end

local ROOT = scriptDir() .. "/.."

local passed = 0
local failed = 0

local function fail(name, message)
  failed = failed + 1
  io.stderr:write("FAIL  " .. name .. " — " .. message .. "\n")
end

local function ok(name, condition, message)
  if condition then
    passed = passed + 1
    io.stdout:write("PASS  " .. name .. "\n")
  else
    fail(name, message or "assertion failed")
  end
end

local function eq(name, actual, expected)
  if actual == expected then
    passed = passed + 1
    io.stdout:write("PASS  " .. name .. "\n")
  else
    fail(name, "expected " .. tostring(expected) .. ", got " .. tostring(actual))
  end
end

local function newRegion()
  local region = { shown = true, text = "" }
  function region:SetText(text) self.text = text or "" end
  function region:GetText() return self.text end
  function region:Show() self.shown = true end
  function region:Hide() self.shown = false end
  function region:SetShown(shown) self.shown = shown and true or false end
  function region:IsShown() return self.shown end
  function region:SetPoint() end
  function region:SetAllPoints() end
  function region:ClearAllPoints() end
  function region:SetWidth() end
  function region:SetHeight() end
  function region:SetSize() end
  function region:SetJustifyH() end
  function region:SetJustifyV() end
  function region:SetWordWrap() end
  function region:SetTextColor() end
  function region:SetTexture(path) self.texture = path end
  function region:SetTexCoord() end
  function region:SetMask() end
  function region:GetObjectType() return "FontString" end
  return region
end

function CreateFrame(_, name)
  local frame = { shown = true, scripts = {}, width = 32, height = 32, scale = 1, points = {} }
  function frame:SetScript(script, fn) self.scripts[script] = fn end
  function frame:HookScript(script, fn) self.scripts[script] = fn end
  function frame:Show() self.shown = true end
  function frame:Hide() self.shown = false end
  function frame:SetShown(shown) self.shown = shown and true or false end
  function frame:IsShown() return self.shown end
  function frame:IsVisible() return self.shown end
  function frame:SetSize(w, h) self.width = w; self.height = h end
  function frame:SetWidth(w) self.width = w end
  function frame:SetHeight(h) self.height = h end
  function frame:GetWidth() return self.width end
  function frame:GetHeight() return self.height end
  function frame:SetPoint(...) self.points[#self.points + 1] = { ... } end
  function frame:ClearAllPoints() self.points = {} end
  function frame:GetPoint(i)
    local p = self.points[i or 1]
    if not p then
      return "CENTER", Minimap, "CENTER", 0, 0
    end
    return p[1], p[2], p[3], p[4], p[5]
  end
  function frame:GetNumPoints() return #self.points end
  function frame:SetFrameStrata(s) self.strata = s end
  function frame:GetFrameStrata() return self.strata end
  function frame:SetFrameLevel(l) self.level = l end
  function frame:GetFrameLevel() return self.level or 1 end
  function frame:SetClampedToScreen() end
  function frame:SetMovable() end
  function frame:EnableMouse() end
  function frame:RegisterForDrag() end
  function frame:RegisterForClicks() end
  function frame:RegisterEvent() end
  function frame:SetScale(s) self.scale = s end
  function frame:GetScale() return self.scale end
  function frame:GetEffectiveScale() return self.scale end
  function frame:CreateFontString() return newRegion() end
  function frame:CreateTexture() return newRegion() end
  function frame:GetName() return name or "Frame" end
  function frame:GetParent() return self.parent end
  function frame:SetParent(p) self.parent = p end
  function frame:SetChecked(v) self.checked = v end
  function frame:GetChecked() return self.checked end
  function frame:SetText() end
  function frame:GetText() return "" end
  function frame:Enable() end
  function frame:Disable() end
  function frame:SetAutoFocus() end
  function frame:SetMaxLetters() end
  function frame:HasFocus() return false end
  function frame:ClearFocus() end
  function frame:SetBackdrop() end
  function frame:SetBackdropColor() end
  function frame:SetBackdropBorderColor() end
  function frame:GetCheckedTexture() return newRegion() end
  if name then
    _G[name] = frame
  end
  return frame
end

Minimap = CreateFrame("Frame", "Minimap")
Minimap:SetSize(140, 140)
function Minimap:GetCenter() return 100, 100 end
UIParent = CreateFrame("Frame", "UIParent")
function GetCursorPosition() return 100, 100 end

local deferred = {}
local printed = {}
_G.Settings = {
  VarType = { Boolean = "boolean", Number = "number", String = "string" },
  RegisterVerticalLayoutCategory = function()
    return { GetID = function() return 1 end }, { AddInitializer = function() end }
  end,
  RegisterAddOnCategory = function() end,
  RegisterAddOnSetting = function(_, _, key, tbl, _, _, defaultValue)
    if tbl[key] == nil then
      tbl[key] = defaultValue
    end
    local setting = { value = tbl[key] }
    function setting:SetValue(value)
      self.value = value
      tbl[key] = value
      if self.callback then
        self.callback(self, value)
      end
    end
    function setting:SetValueChangedCallback(fn)
      self.callback = fn
      deferred[#deferred + 1] = function()
        fn(setting, false)
      end
    end
    return setting
  end,
  CreateCheckbox = function() end,
  CreateSlider = function() end,
  CreateDropdown = function() end,
  CreateSliderOptions = function() return {} end,
  CreateControlTextContainer = function()
    return { Add = function() end, GetData = function() return {} end }
  end,
  RegisterCanvasLayoutSubcategory = function() end,
}

local function loadAddon()
  local ns = {}
  local function load(path)
    local chunk = assert(loadfile(ROOT .. path))
    return chunk("KurtStillOwesMe", ns)
  end
  load("/KurtStillOwesMe/Core/Engine.lua")
  load("/KurtStillOwesMe/Core/Settings.lua")
  load("/KurtStillOwesMe/Core/Stats.lua")
  load("/KurtStillOwesMe/Core/KurtList.lua")
  load("/KurtStillOwesMe/Core/Debts.lua")
  load("/KurtStillOwesMe/Core/FlavorLines.lua")
  load("/KurtStillOwesMe/Core/TabLedger.lua")
  load("/KurtStillOwesMe/Core/CharStore.lua")
  load("/KurtStillOwesMe/Core/Minimap.lua")
  load("/KurtStillOwesMe/Core/Database.lua")
  ns.Compat = {
    Print = function(msg) printed[#printed + 1] = msg end,
    TextureExists = function() return true end,
  }
  load("/KurtStillOwesMe/UI/SettingsPanel.lua")
  load("/KurtStillOwesMe/UI/MinimapButton.lua")
  return ns
end

local function login(ns)
  ns.Database.Init()
  ns.SettingsPanel.Register()
  for i = 1, #deferred do
    deferred[i]()
  end
  ns.MinimapButton.Create()
  ns.SettingsPanel.FinishLogin()
  ns.MinimapButton.LoginHint()
end

do
  deferred = {}
  printed = {}
  KurtStillOwesMeDB = {
    settings = {
      settingsVersion = 4,
      showMinimapButton = true,
      minimapShowMigrated = true,
      charSettingsRecovered = true,
      setupDone = true,
    },
  }
  KurtStillOwesMeCharDB = {
    setupDone = true,
    role = "dealer",
    showMinimapButton = true,
  }
  local ns = loadAddon()
  login(ns)
  eq("load cycle keeps the live minimap setting on", ns.Database.Settings().showMinimapButton, true)
  eq("load cycle keeps the character minimap setting on", KurtStillOwesMeCharDB.showMinimapButton, true)
  local button = _G.KurtOwesMeGoldMinimapButton
  ok("load cycle shows the minimap button", button and button:IsShown() == true)
  ok("shown button does not print the hidden hint", #printed == 0)
end

do
  deferred = {}
  printed = {}
  KurtStillOwesMeDB = {
    settings = {
      settingsVersion = 4,
      showMinimapButton = false,
      minimapShowMigrated = true,
      charSettingsRecovered = true,
      setupDone = true,
    },
  }
  KurtStillOwesMeCharDB = {
    setupDone = true,
    role = "dealer",
    showMinimapButton = false,
  }
  local ns = loadAddon()
  login(ns)
  eq("a deliberate hide stays hidden after settings registration", ns.Database.Settings().showMinimapButton, false)
  local button = _G.KurtOwesMeGoldMinimapButton
  ok("a deliberate hide keeps the button hidden", button and button:IsShown() == false)
  eq("hidden login prints the one-time hint", printed[1], "Minimap button is hidden. Type /ksom minimap to show it.")
  ns.MinimapButton.LoginHint()
  eq("hidden hint prints only once", #printed, 1)
  ns.MinimapButton.Reset()
  eq("minimap reset turns the live setting back on", ns.Database.Settings().showMinimapButton, true)
  eq("minimap reset restores the default angle", ns.MinimapButton.DebugStatus().angle, 220)
  ok("minimap reset shows the button", _G.KurtOwesMeGoldMinimapButton:IsShown() == true)
end

do
  local MinimapMath = dofile(ROOT .. "/KurtStillOwesMe/Core/Minimap.lua")
  eq("NaN angle falls back to the default", MinimapMath.NormalizeAngle(0 / 0), MinimapMath.DEFAULT_ANGLE)
  local wizard = assert(io.open(ROOT .. "/KurtStillOwesMe/UI/SetupWizard.lua", "r")):read("*a")
  ok("wizard captures the minimap checkbox only while it is shown", wizard:find("frame.minimapCheck:IsShown()", 1, true) ~= nil)
  ok("dealer wizard step does not create the minimap checkbox", wizard:find('step == 3 and draft.role == "dealer"', 1, true) ~= nil)
end

io.stdout:write(string.format("\n%d passed, %d failed\n", passed, failed))
if failed > 0 then
  os.exit(1)
end
