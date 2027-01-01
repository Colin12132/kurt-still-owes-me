-- End-to-end simulation flow with a fake clock, frame hide/show scripts, and
-- the real Gambler tab refresh. Run from the repository root: lua tests/sim_flow_spec.lua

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

local timers = {}
local now = 0

C_Timer = {
  After = function(delay, callback)
    timers[#timers + 1] = { at = now + (tonumber(delay) or 0), callback = callback }
  end,
}

local function advance(seconds)
  local target = now + seconds
  while true do
    local nextIndex, nextAt
    for i = 1, #timers do
      if not nextAt or timers[i].at < nextAt then
        nextIndex = i
        nextAt = timers[i].at
      end
    end
    if not nextIndex or nextAt > target then
      break
    end
    now = nextAt
    local job = table.remove(timers, nextIndex)
    job.callback()
  end
  now = target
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
  function region:ClearAllPoints() end
  function region:SetWidth() end
  function region:SetHeight() end
  function region:SetSize() end
  function region:GetWidth() return 120 end
  function region:GetHeight() return 20 end
  function region:SetJustifyH() end
  function region:SetJustifyV() end
  function region:SetWordWrap() end
  function region:SetMaxLines() end
  function region:SetTextColor() end
  function region:GetStringWidth() return 40 end
  function region:GetStringHeight() return 12 end
  function region:GetObjectType() return "FontString" end
  function region:SetTexture() end
  function region:SetColorTexture() end
  function region:SetDesaturated() end
  function region:SetTexCoord() end
  return region
end

function CreateFrame(_, name)
  local frame = { shown = false, scripts = {}, width = 200, height = 100, enabled = true }
  function frame:SetScript(script, fn) self.scripts[script] = fn end
  function frame:HookScript(script, fn)
    local previous = self.scripts[script]
    self.scripts[script] = function(...)
      if previous then previous(...) end
      fn(...)
    end
  end
  function frame:Show()
    local was = self.shown
    self.shown = true
    if not was and self.scripts.OnShow then self.scripts.OnShow(self) end
  end
  function frame:Hide()
    local was = self.shown
    self.shown = false
    if was and self.scripts.OnHide then self.scripts.OnHide(self) end
  end
  function frame:SetShown(shown)
    if shown then self:Show() else self:Hide() end
  end
  function frame:IsShown() return self.shown end
  function frame:SetSize(w, h) self.width = w; self.height = h end
  function frame:GetWidth() return self.width end
  function frame:GetHeight() return self.height end
  function frame:SetWidth(w) self.width = w end
  function frame:SetHeight(h) self.height = h end
  function frame:SetPoint() end
  function frame:ClearAllPoints() end
  function frame:GetPoint() return "CENTER", UIParent, "CENTER", 0, 0 end
  function frame:SetFrameStrata() end
  function frame:SetFrameLevel() end
  function frame:GetFrameLevel() return 1 end
  function frame:SetClampedToScreen() end
  function frame:SetMovable() end
  function frame:SetResizable() end
  function frame:EnableMouse() end
  function frame:RegisterForDrag() end
  function frame:RegisterForClicks() end
  function frame:SetText(text) self.text = text end
  function frame:GetText() return self.text or "" end
  function frame:Enable() self.enabled = true end
  function frame:Disable() self.enabled = false end
  function frame:SetEnabled(enabled) self.enabled = enabled and true or false end
  function frame:CreateFontString() return newRegion() end
  function frame:CreateTexture() return newRegion() end
  function frame:GetFontString()
    self.fontString = self.fontString or newRegion()
    return self.fontString
  end
  function frame:SetNormalTexture() end
  function frame:SetPushedTexture() end
  function frame:SetHighlightTexture() end
  function frame:GetNormalTexture() return newRegion() end
  function frame:GetName() return self.name or "Frame" end
  function frame:SetScale() end
  function frame:GetLeft() return 10 end
  function frame:GetRight() return 200 end
  function frame:GetTop() return 200 end
  function frame:GetBottom() return 10 end
  function frame:GetRegions() return end
  function frame:GetChildren() return end
  if name then _G[name] = frame end
  return frame
end

UISpecialFrames = {}
function tinsert(list, value) list[#list + 1] = value end
UIParent = CreateFrame("Frame", "UIParent")
UIParent:Show()
function UnitName() return "Rubymonk" end
function UnitFullName() return "Rubymonk", "Gurubashi" end

local function loadAll()
  local ns = {}
  local function load(path)
    local chunk = assert(loadfile(ROOT .. path))
    return chunk("KurtStillOwesMe", ns)
  end
  load("/KurtStillOwesMe/Core/Engine.lua")
  load("/KurtStillOwesMe/Core/Gambler.lua")
  load("/KurtStillOwesMe/Core/WagerBoard.lua")
  load("/KurtStillOwesMe/Core/Simulate.lua")
  load("/KurtStillOwesMe/Core/EntryTimer.lua")
  load("/KurtStillOwesMe/UI/Layout.lua")
  ns.Compat = {
    PlayerFullName = function() return "Rubymonk-Gurubashi" end,
    Print = function() end,
    After = function(delay, callback) C_Timer.After(delay, callback) end,
    GetRollFormat = function() return "%s rolls %d (%d-%d)" end,
    SetPortrait = function() end,
    CreateBackdropFrame = function() return CreateFrame("Frame") end,
    ApplyBackdrop = function() end,
  }
  local settings = {
    forFun = true,
    funRollRange = 100,
    defaultWager = 1000000,
    lastChannel = "SAY",
    gameMode = "highlow",
    casinoName = "Lucky Shoe",
    dealerName = "Kurt",
    dealerTitle = "Dealer",
    lastTab = "dealer",
    showWagerPopup = true,
    gamblerNickname = "",
  }
  ns.Database = {
    Settings = function() return settings end,
    Get = function() return { tabLedger = {} } end,
  }
  ns.engine = ns.Engine.new()
  load("/KurtStillOwesMe/UI/Fonts.lua")
  load("/KurtStillOwesMe/UI/ListBox.lua")
  load("/KurtStillOwesMe/UI/Sizing.lua")
  load("/KurtStillOwesMe/UI/DiceButton.lua")
  load("/KurtStillOwesMe/UI/Simulate.lua")
  load("/KurtStillOwesMe/UI/GamblerFrame.lua")
  load("/KurtStillOwesMe/UI/WagerPopup.lua")
  load("/KurtStillOwesMe/UI/WinnerPopup.lua")
  local host = CreateFrame("Frame", "KurtStillOwesMeFrame")
  host:Show()
  ns.UI = {
    SelectTab = function(tab)
      settings.lastTab = tab
      if ns.SimulateUI.IsActive() and not ns.SimulateUI.holdTabEnd then
        ns.SimulateUI.EndSimulation("quiet")
      end
      ns.GamblerUI.SetPanelShown(tab == "gambler")
      ns.GamblerUI.Refresh()
    end,
    Refresh = function()
      ns.GamblerUI.Refresh()
    end,
    RefreshDealerControls = function() end,
  }
  ns.GamblerUI.CreatePanel(host)
  return ns
end

local function entrantText(ns)
  local panel = ns.GamblerUI and nil
  local session = ns.SimulateUI.IsActive() and ns.SimulateUI.View() == "gambler" and ns.SimulateUI.GamblerSession() or nil
  if not session and ns.SimulateUI.Engine() then
    session = { entrants = ns.SimulateUI.Engine():GetEntrantNames() }
  end
  return session and table.concat(session.entrants or {}, ",") or ""
end

local function runCase(view, bots)
  timers = {}
  now = 0
  local ns = loadAll()
  ns.SimulateUI.SetView(view)
  ns.SimulateUI.SetBotCount(bots)
  local started = ns.SimulateUI.Start()
  ok(view .. " sim with " .. bots .. " bots starts", started == true)
  ok(view .. " sim schedules timers", #timers > 0)
  local popup = ns.WagerPopup.GetFrame()
  ok(view .. " sim opens the wager pop-up", popup and popup:IsShown() == true)
  if view == "dealer" then
    ns.SimulateUI.PlayerJoin()
  end
  local joinWait = 0.5 + bots * 0.35
  if joinWait < 3 then
    joinWait = 3
  end
  advance(joinWait)
  local names = ns.SimulateUI.Engine():GetEntrantNames()
  ok(view .. " sim with " .. bots .. " bots has the player", table.concat(names, ","):find("Rubymonk", 1, true) ~= nil)
  eq(view .. " sim with " .. bots .. " bots seats every bot", #names, bots + 1)
  if view == "gambler" then
    local session = ns.SimulateUI.GamblerSession()
    eq("gambler tab lists the player and bots", #session.entrants, bots + 1)
    ok("gambler tab shows a countdown", session.entryLeft ~= nil and session.entryLeft > 0)
  end
  advance(12)
  eq(view .. " sim with " .. bots .. " bots closes entries", ns.SimulateUI.Engine():GetState(), "ROLLING")
  local rolled = ns.SimulateUI.PlayerRoll()
  ok(view .. " sim accepts the player dice", rolled == true)
  advance(14)
  local engine = ns.SimulateUI.Engine()
  ok(view .. " sim with " .. bots .. " bots finished the round", ns.SimulateUI.IsActive() == false)
  local winner = _G.KSOMWinnerPopup
  ok(view .. " sim with " .. bots .. " bots shows the winner pop-up", winner and winner:IsShown() == true)
  ok(view .. " sim with " .. bots .. " bots returns to idle", ns.SimulateUI.IsActive() == false)
  if winner then
    winner:Hide()
  end
end

for bots = 0, 10 do
  runCase("gambler", bots)
end
runCase("dealer", 0)
runCase("dealer", 3)
runCase("dealer", 10)

do
  timers = {}
  now = 0
  local ns = loadAll()
  ns.SimulateUI.SetView("gambler")
  ns.SimulateUI.SetBotCount(5)
  ns.SimulateUI.Start()
  advance(12)
  eq("watchdog case closes entries", ns.SimulateUI.Engine():GetState(), "ROLLING")
  ns.SimulateUI.PlayerRoll()
  -- Drop the normal bot-roll chain and keep only the later watchdog.
  local kept = {}
  for i = 1, #timers do
    if timers[i].at >= now + 2 then
      kept[#kept + 1] = timers[i]
    end
  end
  timers = kept
  advance(8)
  ok("watchdog finishes a 5-bot sim after the roll chain is dropped", ns.SimulateUI.IsActive() == false)
  local winner = _G.KSOMWinnerPopup
  ok("watchdog still shows the winner pop-up", winner and winner:IsShown() == true)
  if winner then
    winner:Hide()
  end
end

io.stdout:write(string.format("\n%d passed, %d failed\n", passed, failed))
if failed > 0 then
  os.exit(1)
end
