-- Saved settings must survive an addon update and a reload.
-- Run from the repository root: lua tests/persist_spec.lua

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
local Settings = dofile(ROOT .. "/KurtStillOwesMe/Core/Settings.lua")
_G.KSOM_Settings = Settings
local Stats = dofile(ROOT .. "/KurtStillOwesMe/Core/Stats.lua")
_G.KSOM_Stats = Stats
local KurtList = dofile(ROOT .. "/KurtStillOwesMe/Core/KurtList.lua")
_G.KSOM_KurtList = KurtList
local Debts = dofile(ROOT .. "/KurtStillOwesMe/Core/Debts.lua")
_G.KSOM_Debts = Debts
dofile(ROOT .. "/KurtStillOwesMe/Core/FlavorLines.lua")
dofile(ROOT .. "/KurtStillOwesMe/Core/TabLedger.lua")
local CharStore = dofile(ROOT .. "/KurtStillOwesMe/Core/CharStore.lua")
local Minimap = dofile(ROOT .. "/KurtStillOwesMe/Core/Minimap.lua")
_G.KSOM_Minimap = Minimap
local Database = dofile(ROOT .. "/KurtStillOwesMe/Core/Database.lua")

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

local function reload()
  Database.Init()
end

do
  KurtStillOwesMeDB = {
    settings = {
      settingsVersion = 2,
      casinoName = "Lucky Shoe",
      dealerName = "Ruby",
      dealerTitle = "High Roller",
      flavor = false,
      announcePlug = false,
      autoCloseEntries = false,
      entryTime = 45,
      defaultWager = 2500,
      showMinimapButton = false,
      uiScale = 1.2,
      textSize = 1.1,
      setupDone = true,
      role = "dealer",
    },
    flavorLines = { "Ruby is watching the dice." },
  }
  KurtStillOwesMeCharDB = nil
  reload()
  eq("version 2 account casino name survives reload", Database.Settings().casinoName, "Lucky Shoe")
  eq("version 2 dealer name survives reload", Database.Settings().dealerName, "Ruby")
  eq("version 2 dealer title survives reload", Database.Settings().dealerTitle, "High Roller")
  eq("version 2 flavor toggle survives reload", Database.Settings().flavor, false)
  eq("version 2 ad toggle survives reload", Database.Settings().announcePlug, false)
  eq("version 2 auto-close survives reload", Database.Settings().autoCloseEntries, false)
  eq("version 2 entry time survives reload", Database.Settings().entryTime, 45)
  eq("version 2 custom wager survives reload", Database.Settings().defaultWager, 2500)
  eq("version 2 UI scale survives reload", Database.Settings().uiScale, 1.2)
  eq("custom flavor line survives reload", KurtStillOwesMeDB.flavorLines[1], "Ruby is watching the dice.")
  eq("reload stamps settings version 4", KurtStillOwesMeDB.settings.settingsVersion, 4)
  reload()
  eq("second reload keeps the recovered casino name", Database.Settings().casinoName, "Lucky Shoe")
  eq("second reload keeps the custom wager", Database.Settings().defaultWager, 2500)
end

do
  KurtStillOwesMeDB = {
    settings = {
      settingsVersion = 3,
      casinoName = "Kurt Owes Me Gold",
      dealerName = "Kurt",
      dealerTitle = "Undermine casino dealer",
      defaultWager = 1000000,
      announcePlug = true,
      setupDone = true,
      charSettingsRecovered = false,
    },
  }
  KurtStillOwesMeCharDB = {
    setupDone = true,
    role = "dealer",
    casinoName = "Lucky Shoe",
    dealerName = "Ruby",
    dealerTitle = "High Roller",
    flavor = false,
    announcePlug = false,
    autoCloseEntries = false,
    entryTime = 60,
    showMinimapButton = true,
  }
  reload()
  eq("character casino name wins over the account default", Database.Settings().casinoName, "Lucky Shoe")
  eq("character dealer name survives reload", Database.Settings().dealerName, "Ruby")
  eq("character ad toggle survives reload", Database.Settings().announcePlug, false)
  eq("character auto-close survives reload", Database.Settings().autoCloseEntries, false)
  eq("wizard-done character stays finished", KurtStillOwesMeCharDB.setupDone, true)
  ok("wizard-done character does not need setup", not CharStore.NeedsSetup(KurtStillOwesMeCharDB))
  Database.Settings().casinoName = "Lucky Shoe"
  reload()
  eq("writing the casino name stays on the character table", KurtStillOwesMeCharDB.casinoName, "Lucky Shoe")
  eq("reload still reads the character casino name", Database.Settings().casinoName, "Lucky Shoe")
end

do
  KurtStillOwesMeDB = {
    settings = {
      settingsVersion = 3,
      casinoName = "Lucky Shoe",
      dealerName = "Ruby",
      dealerTitle = "High Roller",
      flavor = false,
      announcePlug = false,
      autoCloseEntries = false,
      defaultWager = 7500,
      uiScale = 0.9,
      textSize = 1.3,
      popupScale = 1.1,
      setupDone = true,
      role = "dealer",
    },
  }
  KurtStillOwesMeCharDB = {
    setupDone = true,
    role = "dealer",
    casinoName = "Kurt Owes Me Gold",
    dealerName = "Kurt",
    dealerTitle = "Undermine casino dealer",
    flavor = true,
    announcePlug = true,
    autoCloseEntries = true,
  }
  reload()
  eq("reset character casino name recovers the account custom name", Database.Settings().casinoName, "Lucky Shoe")
  eq("reset character dealer name recovers the account custom name", Database.Settings().dealerName, "Ruby")
  eq("reset character title recovers the account custom title", Database.Settings().dealerTitle, "High Roller")
  eq("reset character flavor recovers the account choice", Database.Settings().flavor, false)
  eq("reset character ad toggle recovers the account choice", Database.Settings().announcePlug, false)
  eq("account custom wager survives the character split", Database.Settings().defaultWager, 7500)
  eq("account UI scale survives reload", Database.Settings().uiScale, 0.9)
  eq("account text size survives reload", Database.Settings().textSize, 1.3)
  KurtStillOwesMeCharDB.casinoName = "Kurt Owes Me Gold"
  reload()
  eq("a later deliberate default is not recovered again", Database.Settings().casinoName, "Kurt Owes Me Gold")
end

do
  KurtStillOwesMeDB = {
    settings = {
      settingsVersion = 1,
      casinoName = "Kurt Still Owes Me",
      defaultWager = 10000,
      setupDone = true,
    },
  }
  KurtStillOwesMeCharDB = { setupDone = true, role = "dealer" }
  reload()
  eq("old default casino name migrates once", Database.Settings().casinoName, "Kurt Owes Me Gold")
  eq("old default wager migrates once", Database.Settings().defaultWager, Settings.DEFAULTS.defaultWager)
  KurtStillOwesMeDB.settings.casinoName = "Kurt Still Owes Me"
  KurtStillOwesMeCharDB.casinoName = "Kurt Still Owes Me"
  reload()
  eq("version 4 keeps a later use of the old default name", Database.Settings().casinoName, "Kurt Still Owes Me")
end

do
  KurtStillOwesMeDB = {
    settings = {
      settingsVersion = 3,
      casinoName = "Lucky Shoe",
      showMinimapButton = false,
      minimapShowMigrated = true,
      setupDone = true,
      charSettingsRecovered = true,
    },
  }
  KurtStillOwesMeCharDB = {
    setupDone = true,
    role = "gambler",
    casinoName = "Lucky Shoe",
    showMinimapButton = false,
    gamblerNickname = "Ace",
  }
  reload()
  eq("gambler nickname survives reload", Database.Settings().gamblerNickname, "Ace")
  eq("deliberate minimap hide survives reload", Database.Settings().showMinimapButton, false)
  eq("wizard-done gambler keeps the casino name", Database.Settings().casinoName, "Lucky Shoe")
  ok("wizard-done gambler does not reopen setup", not CharStore.NeedsSetup(KurtStillOwesMeCharDB))
end

do
  local kept = Settings.Migrate({
    settingsVersion = 4,
    casinoName = "Lucky Shoe",
    dealerName = "Ruby",
    defaultWager = 2500,
    announcePlug = false,
    uiScale = 1.4,
  })
  eq("version 4 migrate keeps a custom casino name", kept.casinoName, "Lucky Shoe")
  eq("version 4 migrate keeps a custom dealer name", kept.dealerName, "Ruby")
  eq("version 4 migrate keeps a custom wager", kept.defaultWager, 2500)
  eq("version 4 migrate keeps the ad toggle off", kept.announcePlug, false)
  eq("version 4 migrate keeps UI scale", kept.uiScale, 1.4)
  local again = Settings.Migrate(kept)
  eq("migrating twice keeps the custom casino name", again.casinoName, "Lucky Shoe")
  eq("migrating twice keeps the saved version", again.settingsVersion, 4)
end

io.stdout:write(string.format("\n%d passed, %d failed\n", passed, failed))
if failed > 0 then
  os.exit(1)
end
