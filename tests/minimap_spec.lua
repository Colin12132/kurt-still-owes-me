-- Automated tests for minimap button math and icon choice.
-- Run from the repository root: lua tests/minimap_spec.lua

local function scriptDir()
  local source = debug.getinfo(1, "S").source
  if source:sub(1, 1) == "@" then
    source = source:sub(2)
  end
  return source:match("^(.*)[/\\]") or "."
end

local ROOT = scriptDir() .. "/.."
local Minimap = dofile(ROOT .. "/KurtStillOwesMe/Core/Minimap.lua")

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

do
  eq("missing angle uses the default", Minimap.NormalizeAngle(nil), Minimap.DEFAULT_ANGLE)
  eq("negative angles wrap", Minimap.NormalizeAngle(-10), 350)
  eq("angles above 360 wrap", Minimap.NormalizeAngle(370), 10)

  local x, y = Minimap.ButtonOffset(0, 80)
  ok("zero degrees sits on the right edge", math.abs(x - 80) < 0.001)
  ok("zero degrees has no vertical offset", math.abs(y) < 0.001)

  eq("cursor to the right is 0 degrees", Minimap.AngleFromDelta(10, 0), 0)
  eq("cursor above is 90 degrees", Minimap.AngleFromDelta(0, 10), 90)
  eq("default icon is the gold coin", Minimap.Icon({}), Minimap.DEFAULT_ICON)
  eq("picked casino icon is used", Minimap.Icon({ pictureSource = "icon", casinoIcon = 133784 }), 133784)
  eq("kurt portrait still uses the coin on the minimap", Minimap.Icon({ pictureSource = "kurt", casinoIcon = 133784 }), Minimap.DEFAULT_ICON)

  local settings = { showMinimapButton = true, minimapAngle = 45 }
  local db = Minimap.EnsureDb(settings)
  eq("saved angle is copied into the minimap db", db.minimapPos, 45)
  eq("shown button is not hidden", db.hide, false)
  settings.showMinimapButton = false
  Minimap.EnsureDb(settings)
  eq("hiding the button sets the collector hide flag", settings.minimap.hide, true)
  settings.minimap.minimapPos = 400
  Minimap.EnsureDb(settings)
  eq("dragged positions wrap into 0-360", settings.minimap.minimapPos, 40)
end

io.stdout:write(string.format("\n%d passed, %d failed\n", passed, failed))
if failed > 0 then
  os.exit(1)
end
