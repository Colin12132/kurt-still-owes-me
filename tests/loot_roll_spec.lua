-- Loot-style roll pop-up rules, reel landing, and sim/real roll paths.
-- Run from the repository root: lua tests/loot_roll_spec.lua

local function scriptDir()
  local source = debug.getinfo(1, "S").source
  if source:sub(1, 1) == "@" then
    source = source:sub(2)
  end
  return source:match("^(.*)[/\\]") or "."
end

local ROOT = scriptDir() .. "/.."
local Engine = dofile(ROOT .. "/KurtStillOwesMe/Core/Engine.lua")
_G.KSOM_Engine = Engine
dofile(ROOT .. "/KurtStillOwesMe/Core/Gambler.lua")
local LootRoll = dofile(ROOT .. "/KurtStillOwesMe/Core/LootRoll.lua")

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

local function session(overrides)
  local data = {
    active = true,
    state = "rolling",
    mode = "highlow",
    forFun = true,
    wager = 100,
    range = 100,
    entrants = { "Rubymonk-Gurubashi", "SimAnn" },
    rolls = {},
  }
  for key, value in pairs(overrides or {}) do
    data[key] = value
  end
  return data
end

do
  ok("locked-in entrant who still needs to roll sees the pop-up", LootRoll.ShouldShow(session(), "Rubymonk", true))
  ok("setting off hides the pop-up", not LootRoll.ShouldShow(session(), "Rubymonk", false))
  ok("player who is not entered does not see the pop-up", not LootRoll.ShouldShow(session(), "Other", true))
  ok("player who already rolled does not see the pop-up", not LootRoll.ShouldShow(session({
    rolls = { ["Rubymonk-Gurubashi"] = 67 },
  }), "Rubymonk", true))
  ok("entries phase does not show the roll pop-up", not LootRoll.ShouldShow(session({ state = "entries" }), "Rubymonk", true))
  ok("idle session does not show the roll pop-up", not LootRoll.ShouldShow(session({ active = false, state = "idle" }), "Rubymonk", true))
  eq("for fun caption uses the roll range", LootRoll.Caption(session()), "For Fun · /roll 100")
  eq("high-low caption uses the gold wager", LootRoll.Caption(session({ forFun = false, wager = 50000 })), "High-Low · 50,000g")
end

do
  local reel = LootRoll.NewReel(100, function()
    return 12
  end)
  LootRoll.Start(reel)
  LootRoll.SetResult(reel, 67)
  local guard = 0
  while reel.phase ~= "landed" and guard < 80 do
    LootRoll.Tick(reel, 0.05)
    guard = guard + 1
  end
  eq("reel lands on the parsed result", reel.display, 67)
  eq("landed reel reports the result text", LootRoll.ResultText(reel), "You rolled 67")
end

do
  local reel = LootRoll.NewReel(100, function()
    return 8
  end)
  LootRoll.Start(reel)
  local guard = 0
  while reel.phase ~= "timeout" and guard < 120 do
    LootRoll.Tick(reel, 0.05)
    guard = guard + 1
  end
  eq("timeout fallback lands on ?", reel.display, "?")
  eq("timeout fallback text is You rolled ?", LootRoll.ResultText(reel), "You rolled ?")
  ok("timeout fallback marks the reel", reel.timedOut == true)
end

do
  local name, roll = Engine.ParseRollMessage("Rubymonk rolls 67 (1-100)", "%s rolls %d (%d-%d)")
  eq("parsed roll name is the player", name, "Rubymonk")
  eq("parsed roll value is 67", roll, 67)
  local reel = LootRoll.NewReel(100, function()
    return 3
  end)
  LootRoll.Start(reel)
  LootRoll.SetResult(reel, roll)
  local guard = 0
  while reel.phase ~= "landed" and guard < 80 do
    LootRoll.Tick(reel, 0.05)
    guard = guard + 1
  end
  eq("reel lands on the parsed system roll", reel.display, 67)
end

do
  local function read(path)
    local file = assert(io.open(path, "r"))
    local text = file:read("*a")
    file:close()
    return text
  end
  local ui = read(ROOT .. "/KurtStillOwesMe/UI/LootRollPopup.lua")
  local core = read(ROOT .. "/KurtStillOwesMe/Core/LootRoll.lua")
  ok("loot roll core never calls RandomRoll", not core:find("RandomRoll", 1, true))
  ok("loot roll core never sends chat", not core:find("SendChatMessage", 1, true))
  ok("sim local roll path exists", ui:find("OnLocalRoll", 1, true) ~= nil)
  ok("loot dice uses the shared gambler roll path", ui:find("GamblerUI.Roll", 1, true) ~= nil)
end

do
  local randomRolls = 0
  RandomRoll = function()
    randomRolls = randomRolls + 1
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
    function region:SetSize() end
    function region:SetWidth() end
    function region:SetHeight() end
    function region:SetJustifyH() end
    function region:SetScale() end
    function region:SetTexture() end
    function region:SetColorTexture() end
    function region:SetTextColor() end
    return region
  end
  function CreateFrame(_, name)
    local frame = { shown = false, scripts = {} }
    function frame:SetScript(script, fn) self.scripts[script] = fn end
    function frame:Show() self.shown = true end
    function frame:Hide() self.shown = false end
    function frame:SetShown(shown) self.shown = shown and true or false end
    function frame:IsShown() return self.shown end
    function frame:SetSize() end
    function frame:SetPoint() end
    function frame:ClearAllPoints() end
    function frame:GetPoint() return "TOP", UIParent, "TOP", 0, -140 end
    function frame:SetFrameStrata() end
    function frame:SetClampedToScreen() end
    function frame:SetMovable() end
    function frame:EnableMouse() end
    function frame:RegisterForDrag() end
    function frame:RegisterForClicks() end
    function frame:EnableKeyboard() end
    function frame:SetScale() end
    function frame:CreateFontString() return newRegion() end
    function frame:CreateTexture() return newRegion() end
    function frame:SetNormalTexture() end
    function frame:SetPushedTexture() end
    function frame:SetHighlightTexture() end
    function frame:GetName() return name or "Frame" end
    function frame:SetBackdrop() end
    function frame:SetBackdropColor() end
    function frame:SetBackdropBorderColor() end
    function frame:SetStatusBarTexture() end
    function frame:SetStatusBarColor() end
    function frame:SetMinMaxValues() end
    function frame:SetValue() end
    function frame:SetHeight() end
    if name then
      _G[name] = frame
    end
    return frame
  end
  UIParent = CreateFrame("Frame", "UIParent")
  UISpecialFrames = {}
  function tinsert(list, value) list[#list + 1] = value end

  local ns = {
    Compat = {
      PlayerFullName = function() return "Rubymonk-Gurubashi" end,
      Print = function() end,
      GetRollFormat = function() return "%s rolls %d (%d-%d)" end,
    },
    Database = {
      Settings = function()
        return { showLootRollPopup = true }
      end,
    },
    Engine = Engine,
    Gambler = _G.KSOM_Gambler,
    LootRoll = LootRoll,
    SimulateUI = {
      active = true,
      IsActive = function(self) return self.active end,
      PlayerRoll = function() return true end,
    },
    GamblerUI = {
      CurrentRollSession = function()
        return session()
      end,
      CanRollNow = function() return true, 100 end,
    },
  }
  ns.SimulateUI.IsActive = function()
    return ns.SimulateUI.active
  end
  ns.GamblerUI.Roll = function()
    ns.LootRollPopup.OnLocalRoll(67)
  end
  local chunk = assert(loadfile(ROOT .. "/KurtStillOwesMe/UI/LootRollPopup.lua"))
  chunk("KurtStillOwesMe", ns)
  ns.LootRollPopup.Refresh()
  local frame = ns.LootRollPopup.GetFrame()
  ok("loot pop-up shows for a locked-in entrant who still needs to roll", frame and frame:IsShown() == true)
  ns.LootRollPopup.ClickDice()
  eq("sim path never calls RandomRoll", randomRolls, 0)
  local guard = 0
  while guard < 80 do
    ns.LootRollPopup.Tick(0.05)
    guard = guard + 1
  end
  ok("sim reel finishes without RandomRoll", randomRolls == 0)

  ns.SimulateUI.active = false
  ns.GamblerUI.Roll = function()
    ns.LootRollPopup.OnRealRollStarted(100)
    RandomRoll(1, 100)
  end
  ns.LootRollPopup.ClickDice()
  eq("real path calls RandomRoll once", randomRolls, 1)
  ns.LootRollPopup.HandleSystem("Rubymonk rolls 42 (1-100)")
  guard = 0
  while guard < 80 do
    ns.LootRollPopup.Tick(0.05)
    guard = guard + 1
  end
  eq("real path still used only the one RandomRoll", randomRolls, 1)
end

io.stdout:write(string.format("\n%d passed, %d failed\n", passed, failed))
if failed > 0 then
  os.exit(1)
end
