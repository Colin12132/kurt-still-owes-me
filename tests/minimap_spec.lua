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
  eq("default minimap icon is the gold coin texture", Minimap.DEFAULT_ICON, Minimap.COIN_TEXTURE)
  eq("unset settings use the gold coin", Minimap.Icon({}), Minimap.COIN_TEXTURE)
  eq("kurt picture still uses the gold coin", Minimap.Icon({ pictureSource = "kurt" }), Minimap.COIN_TEXTURE)
  eq("saved casino picture choice is ignored", Minimap.Icon({ minimapIconSource = "casino", pictureSource = "icon", casinoIcon = 133784 }), Minimap.COIN_TEXTURE)
  eq("saved dice choice is ignored", Minimap.Icon({ minimapIconSource = "dice" }), Minimap.COIN_TEXTURE)
  eq("gold coin uses full texcoords", Minimap.FULL_CROP[1], 0)
  eq("gold coin texcoord ends at 1", Minimap.FULL_CROP[2], 1)
  eq("missing coin file still resolves to the coin path", Minimap.Icon({}, function()
    return false
  end), Minimap.COIN_TEXTURE)
  eq("coin without extension is used when the tga is missing", Minimap.Icon({}, function(path)
    return path == Minimap.COIN_TEXTURE_NO_EXT
  end), Minimap.COIN_TEXTURE_NO_EXT)
  ok("casino picture resolver is gone", Minimap.ResolveCasinoIcon == nil)
  ok("minimap icon source normalizer is gone", Minimap.NormalizeIconSource == nil)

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
  ok("button shows by default", Minimap.Shown({}))
  ok("explicit hide stays hidden", not Minimap.Shown({ showMinimapButton = false }))
  local account = { showMinimapButton = false, minimapAngle = 80 }
  local charDb = { showMinimapButton = false }
  ok("one-time migration shows a hidden button", Minimap.MigrateShow(account, charDb))
  ok("migration turns the account flag on", account.showMinimapButton == true)
  ok("migration turns the character flag on", charDb.showMinimapButton == true)
  ok("migration keeps the saved angle", Minimap.EnsureDb(account).minimapPos == 80)
  charDb.showMinimapButton = false
  account.showMinimapButton = false
  ok("later deliberate hide is not migrated again", not Minimap.MigrateShow(account, charDb))
  ok("deliberate hide stays hidden after migration", account.showMinimapButton == false and charDb.showMinimapButton == false)
  local scaled = Minimap.ScaledRadius(80, 2)
  ok("larger UI scale keeps the button on the minimap edge", scaled < 80 and scaled >= 40)
  eq("normal UI scale keeps the default radius", Minimap.ScaledRadius(80, 1), 80)
  eq("NaN angle uses the default", Minimap.NormalizeAngle(0 / 0), Minimap.DEFAULT_ANGLE)
end

io.stdout:write(string.format("\n%d passed, %d failed\n", passed, failed))
if failed > 0 then
  os.exit(1)
end
