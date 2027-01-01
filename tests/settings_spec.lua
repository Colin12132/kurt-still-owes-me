-- Automated tests for Kurt Still Owes Me settings defaults and migration.
-- Run from the repository root: lua tests/settings_spec.lua

local function scriptDir()
  local source = debug.getinfo(1, "S").source
  if source:sub(1, 1) == "@" then
    source = source:sub(2)
  end
  return source:match("^(.*)[/\\]") or "."
end

local ROOT = scriptDir() .. "/.."
local Settings = dofile(ROOT .. "/KurtStillOwesMe/Core/Settings.lua")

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
  eq("flavor defaults on", Settings.DEFAULTS.flavor, true)
  eq("default channel is raid", Settings.DEFAULTS.lastChannel, "RAID")
  eq("default wager is the /roll maximum", Settings.DEFAULTS.defaultWager, 1000000)
  eq("default chat cooldown is 3", Settings.DEFAULTS.chatCooldown, 3)
  eq("window starts unlocked", Settings.DEFAULTS.lockWindow, false)
  eq("default window scale is 1", Settings.DEFAULTS.windowScale, 1)
  eq("portrait defaults on", Settings.DEFAULTS.showPortrait, true)
  eq("minimap button defaults on", Settings.DEFAULTS.showMinimapButton, true)
  eq("minimap button toggle label is clear", Settings.GetOption("showMinimapButton").label, "Show minimap button")
  eq("gambler mode defaults on", Settings.DEFAULTS.gamblerMode, true)
  eq("gambler mode toggle label is clear", Settings.GetOption("gamblerMode").label, "Gambler mode")
  eq("auto-open gambler defaults on", Settings.DEFAULTS.autoOpenGambler, true)
  eq("auto-open toggle label is clear", Settings.GetOption("autoOpenGambler").label, "Auto-open when a game starts")
  eq("curseforge plug defaults on", Settings.DEFAULTS.announcePlug, true)
  eq("curseforge ad toggle label is clear", Settings.GetOption("announcePlug").label, "Post CurseForge ad (every 5 rounds)")
  eq("default dealer name is Kurt", Settings.DEFAULTS.dealerName, "Kurt")
  eq("default dealer title is the casino dealer line", Settings.DEFAULTS.dealerTitle, "Undermine casino dealer")
  eq("default casino name is the current name", Settings.DEFAULTS.casinoName, "Kurt Owes Me Gold")
  eq("default picture source is Kurt", Settings.DEFAULTS.pictureSource, "kurt")
  eq("default casino icon is the coin icon", Settings.DEFAULTS.casinoIcon, 134400)
  eq("default ban list name is Kurt List", Settings.DEFAULTS.banListName, "Kurt List")
  eq("ban list name is capped at 24", Settings.BAN_LIST_NAME_MAX, 24)
  ok("minimap icon choice is gone from settings", Settings.GetOption("minimapIconSource") == nil)
  ok("minimap icon sources are gone", Settings.MINIMAP_ICON_SOURCES == nil)
  eq("kurt list public line defaults on", Settings.DEFAULTS.kurtListAnnounce, true)
  eq("dealer collects defaults off", Settings.DEFAULTS.dealerCollects, false)
  eq("unpaid deadline defaults to 7 days", Settings.DEFAULTS.debtOverdueDays, 7)
  eq("auto-add non-payers defaults on", Settings.DEFAULTS.autoAddNonPayers, true)
  eq("public payment announcements default off", Settings.DEFAULTS.announcePayments, false)
  eq("default game mode is high-low", Settings.DEFAULTS.gameMode, "highlow")
  eq("deathroll starting roll defaults to the wager", Settings.DEFAULTS.deathrollStart, 0)
  eq("deathroll first player defaults to a coin flip", Settings.DEFAULTS.deathrollFirst, "coin")
  eq("settings version is 4", Settings.DEFAULTS.settingsVersion, 4)
  eq("default role choice is dealer", Settings.DEFAULTS.role, "dealer")
  eq("wager pop-up defaults on", Settings.DEFAULTS.showWagerPopup, true)
  eq("loot-style roll pop-up defaults on", Settings.DEFAULTS.showLootRollPopup, true)
  eq("loot-style roll pop-up label is clear", Settings.GetOption("showLootRollPopup").label, "Loot-style roll pop-up")
  eq("UI scale defaults to 100 percent", Settings.DEFAULTS.uiScale, 1)
  eq("text size defaults to 100 percent", Settings.DEFAULTS.textSize, 1)
  eq("pop-up scale follows UI scale by default", Settings.DEFAULTS.popupScaleFollowUI, true)
  eq("winner pop-up defaults on", Settings.DEFAULTS.showWinnerPopup, true)
  eq("winner pop-up stays open until closed by default", Settings.DEFAULTS.winnerPopupSeconds, 0)
  eq("UI scale clamps below the minimum", Settings.SanitizeValue("uiScale", 0.2), 0.75)
  eq("UI scale clamps above the maximum", Settings.SanitizeValue("uiScale", 3), 2)
  eq("text size clamps below the minimum", Settings.SanitizeValue("textSize", 0.2), 0.8)
  eq("text size clamps above the maximum", Settings.SanitizeValue("textSize", 2), 1.5)
  eq("pop-up follows the UI scale", Settings.PopupScale({ uiScale = 1.5, popupScaleFollowUI = true, popupScale = 2 }), 1.5)
  eq("pop-up can use its own scale", Settings.PopupScale({ uiScale = 1.5, popupScaleFollowUI = false, popupScale = 1.8 }), 1.8)
  local sizing = Settings.ApplySizingReset({ uiScale = 1.8, textSize = 1.4, popupScaleFollowUI = false, popupScale = 2 })
  eq("reset sizing restores UI scale", sizing.uiScale, 1)
  eq("reset sizing restores text size", sizing.textSize, 1)
  eq("reset sizing restores pop-up follow", sizing.popupScaleFollowUI, true)
  local popup = Settings.ApplyPopupReset({ popupSized = true, popupWidth = 400, popupX = 10 })
  eq("reset pop-up clears the saved size flag", popup.popupSized, false)
  eq("reset pop-up restores the default x", popup.popupX, 220)
  ok("schema is a list the options panel can walk", type(Settings.SCHEMA) == "table" and #Settings.SCHEMA >= 8)
end

do
  local settings = Settings.Migrate({})
  eq("empty table gets flavor default", settings.flavor, true)
  eq("empty table gets raid channel", settings.lastChannel, "RAID")
  eq("empty table gets the new default wager", settings.defaultWager, 1000000)
  eq("empty table gets 3 second cooldown", settings.chatCooldown, 3)
  eq("empty table gets unlocked window", settings.lockWindow, false)
  eq("empty table gets scale 1", settings.windowScale, 1)
  eq("empty table shows portrait", settings.showPortrait, true)
  eq("empty table shows the minimap button", settings.showMinimapButton, true)
  eq("empty table turns the curseforge plug on", settings.announcePlug, true)
  eq("empty table gets the default casino name", settings.casinoName, "Kurt Owes Me Gold")
  eq("empty table gets Kurt as the picture source", settings.pictureSource, "kurt")
  eq("empty table gets the default casino icon", settings.casinoIcon, 134400)
  eq("empty table turns the Kurt List public line on", settings.kurtListAnnounce, true)
  eq("empty table keeps dealer collects off", settings.dealerCollects, false)
  eq("empty table gets a 7 day unpaid deadline", settings.debtOverdueDays, 7)
  eq("empty table turns auto-add non-payers on", settings.autoAddNonPayers, true)
  eq("empty table keeps public payment announcements off", settings.announcePayments, false)
  eq("empty table turns auto-close entries on", settings.autoCloseEntries, true)
  eq("empty table gets a 30 second entry time", settings.entryTime, 30)
  eq("empty table gets centered point", settings.point, "CENTER")
  eq("empty table gets default width", settings.width, 480)
  eq("empty table gets default height", settings.height, 560)
  eq("empty table is stamped with current version", settings.settingsVersion, 4)
end

do
  local settings = Settings.Migrate({
    flavor = false,
    lastChannel = "GUILD",
    defaultWager = 2500,
    point = "TOPLEFT",
    relativePoint = "TOPLEFT",
    x = 40,
    y = -20,
    width = 500,
    height = 600,
  })
  eq("existing flavor off is kept", settings.flavor, false)

  local optedOut = Settings.Migrate({ announcePlug = false })
  eq("existing curseforge plug off is kept", optedOut.announcePlug, false)
  eq("existing guild channel is kept", settings.lastChannel, "GUILD")
  eq("existing wager is kept", settings.defaultWager, 2500)
  eq("existing window point is kept", settings.point, "TOPLEFT")
  eq("existing window x is kept", settings.x, 40)
  eq("existing window width is kept", settings.width, 500)
  eq("missing cooldown is filled for old saves", settings.chatCooldown, 3)
  eq("missing lock flag is filled for old saves", settings.lockWindow, false)
  eq("missing scale is filled for old saves", settings.windowScale, 1)
  eq("missing portrait flag is filled for old saves", settings.showPortrait, true)
  eq("missing minimap flag is filled on for old saves", settings.showMinimapButton, true)
  eq("missing curseforge plug is filled on for old saves", settings.announcePlug, true)
  eq("migrated save is stamped with current version", settings.settingsVersion, 4)
end

do
  local settings = Settings.Migrate({
    flavor = "yes",
    lastChannel = "YELL",
    defaultWager = "nope",
    chatCooldown = 99,
    windowScale = 0.1,
    lockWindow = 1,
    showPortrait = 0,
    width = "wide",
    x = "left",
  })
  eq("invalid flavor text falls back to default", settings.flavor, true)
  eq("unknown channel falls back to raid", settings.lastChannel, "RAID")
  eq("invalid wager falls back to default", settings.defaultWager, 1000000)
  eq("cooldown above max is clamped", settings.chatCooldown, 10)
  eq("scale below min is clamped", settings.windowScale, 0.8)
  eq("truthy lock value becomes true", settings.lockWindow, true)
  eq("zero portrait value becomes false", settings.showPortrait, false)
  eq("invalid width falls back to default", settings.width, 480)
  eq("invalid x falls back to default", settings.x, 0)
end

do
  eq("sanitize keeps a valid channel", Settings.SanitizeValue("lastChannel", "SAY"), "SAY")
  eq("sanitize rejects a bad channel", Settings.SanitizeValue("lastChannel", "WHISPER"), "RAID")
  eq("sanitize clamps a tiny wager", Settings.SanitizeValue("defaultWager", 1), 2)
  eq("sanitize clamps a wager above the roll cap", Settings.SanitizeValue("defaultWager", 9999999), 1000000)

  local bumpedOldDefault = Settings.Migrate({ defaultWager = 10000 })
  eq("old default wager of 10000 is bumped to the roll maximum", bumpedOldDefault.defaultWager, 1000000)
  local bumpedMinBug = Settings.Migrate({ defaultWager = 2, settingsVersion = 1 })
  eq("saved minimum wager from the slider bug is bumped to the roll maximum", bumpedMinBug.defaultWager, 1000000)
  local keptCustom = Settings.Migrate({ defaultWager = 2500, settingsVersion = 1 })
  eq("a custom saved wager is kept", keptCustom.defaultWager, 2500)
  local keptLaterMin = Settings.Migrate({ defaultWager = 2, settingsVersion = 2 })
  eq("a deliberate minimum wager after migration is kept", keptLaterMin.defaultWager, 2)
  eq("sanitize clamps cooldown below zero", Settings.SanitizeValue("chatCooldown", -4), 0)
  eq("sanitize clamps the unpaid deadline to 30 days", Settings.SanitizeValue("debtOverdueDays", 90), 30)
  eq("sanitize clamps the unpaid deadline to 1 day", Settings.SanitizeValue("debtOverdueDays", 0), 1)
end

do
  local settings = {
    point = "TOPLEFT",
    relativePoint = "TOPLEFT",
    x = 40,
    y = -20,
    width = 600,
    height = 700,
    windowScale = 1.4,
    flavor = false,
    defaultWager = 2500,
  }
  Settings.ApplyWindowReset(settings)
  eq("reset restores default window scale", settings.windowScale, Settings.DEFAULTS.windowScale)
  eq("reset restores default width", settings.width, Settings.WINDOW_DEFAULTS.width)
  eq("reset restores default height", settings.height, Settings.WINDOW_DEFAULTS.height)
  eq("reset restores centered point", settings.point, "CENTER")
  eq("reset restores zero x", settings.x, 0)
  eq("reset leaves flavor alone", settings.flavor, false)
  eq("reset leaves default wager alone", settings.defaultWager, 2500)
end

do
  local kept = Settings.Migrate({
    casinoName = "Lucky Shoe",
    pictureSource = "icon",
    casinoIcon = 133784,
  })
  eq("existing casino name is kept", kept.casinoName, "Lucky Shoe")
  eq("existing picture source is kept", kept.pictureSource, "icon")
  eq("existing casino icon is kept", kept.casinoIcon, 133784)

  local repaired = Settings.Migrate({
    casinoName = "   ",
    pictureSource = "photo",
    casinoIcon = "nope",
  })
  eq("blank casino name falls back to the default", repaired.casinoName, "Kurt Owes Me Gold")
  eq("unknown picture source falls back to Kurt", repaired.pictureSource, "kurt")
  eq("invalid casino icon falls back to the default", repaired.casinoIcon, 134400)

  local longName = Settings.SanitizeCasinoName(string.rep("A", 40))
  eq("casino name is capped at the max length", #longName, Settings.CASINO_NAME_MAX)
  eq("window title uses the casino name", Settings.WindowTitle("Lucky Shoe"), "Lucky Shoe")
  eq("dealer name drops pipes and trims", Settings.DealerName("  Ruby|cff00ff00  "), "Rubycff00ff00")
  eq("blank dealer name falls back to Kurt", Settings.DealerName("   "), "Kurt")
  eq("dealer title is capped", #Settings.DealerTitle(string.rep("T", 50)), Settings.DEALER_TITLE_MAX)
  eq("subtitle uses dealer name and title", Settings.DealerSubtitle({ dealerName = "Ruby", dealerTitle = "High roller" }), "Ruby  ·  High roller")
  eq("saved dealer name rebuilds the subtitle", Settings.DealerSubtitle({ dealerName = "Mara", dealerTitle = "Night dealer" }), "Mara  ·  Night dealer")
  eq("ruby dealer subtitle is a single line", Settings.DealerSubtitle({ dealerName = "Ruby", dealerTitle = "Dealer" }), "Ruby  ·  Dealer")
  ok("plain name and title counts as a duplicate subtitle", Settings.IsDuplicateSubtitle("Ruby Dealer", { dealerName = "Ruby", dealerTitle = "Dealer" }))
  ok("the doubled screenshot line counts as a duplicate subtitle", Settings.IsDuplicateSubtitle("Ruby · DealerRuby Dealer", { dealerName = "Ruby", dealerTitle = "Dealer" }))
  ok("the real subtitle is not treated as a duplicate", not Settings.IsDuplicateSubtitle("Ruby  ·  Dealer", { dealerName = "Ruby", dealerTitle = "Dealer" }))
  eq("auto-close entries defaults on", Settings.DEFAULTS.autoCloseEntries, true)
  eq("entry time defaults to 30 seconds", Settings.DEFAULTS.entryTime, 30)
  eq("entry time clamps to the minimum", Settings.SanitizeValue("entryTime", 5), 15)
  eq("entry time clamps to the maximum", Settings.SanitizeValue("entryTime", 200), 120)
  local radios = Settings.ExclusiveChoice(Settings.PICTURE_SOURCES, "icon")
  ok("picture radios check only the saved source", radios.icon == true and radios.kurt == false and radios.player == false and radios.custom == false)
  local migratedCasinoIcon = Settings.Migrate({ minimapIconSource = "casino" })
  ok("saved casino minimap choice is cleared on load", migratedCasinoIcon.minimapIconSource == nil)
  local migratedDice = Settings.Migrate({ minimapIconSource = "dice" })
  ok("saved dice minimap choice is cleared on load", migratedDice.minimapIconSource == nil)
  eq("custom ban list name is sanitized", Settings.BanListName("  Deadbeats  "), "Deadbeats")
  eq("blank ban list name falls back to Kurt List", Settings.BanListName("   "), "Kurt List")

  local renamed = Settings.Migrate({
    casinoName = "Kurt Still Owes Me",
    settingsVersion = 2,
  })
  eq("old default casino name migrates to the new display name", renamed.casinoName, "Kurt Owes Me Gold")

  local custom = Settings.Migrate({
    casinoName = "Lucky Shoe",
    settingsVersion = 2,
  })
  eq("custom casino name is left alone", custom.casinoName, "Lucky Shoe")

  local keptOldName = Settings.Migrate({
    casinoName = "Kurt Still Owes Me",
    settingsVersion = 3,
  })
  eq("a later custom use of the old default name is kept", keptOldName.casinoName, "Kurt Still Owes Me")
end

do
  local missing = Settings.ResolvePortrait({ pictureSource = "custom" }, function()
    return false
  end)
  eq("missing custom image falls back to Kurt", missing.kind, "kurt")
  ok("missing custom image is marked as a fallback", missing.fallback == true)

  local persistent = Settings.ResolvePortrait({ pictureSource = "custom" }, function(path)
    return path == Settings.CUSTOM_IMAGE_INTERFACE
  end)
  eq("custom image prefers the Interface file", persistent.path, Settings.CUSTOM_IMAGE_INTERFACE)
  ok("found custom image is not a fallback", persistent.fallback == false)

  local addonFile = Settings.ResolvePortrait({ pictureSource = "custom" }, function(path)
    return path == Settings.CUSTOM_IMAGE_ADDON
  end)
  eq("custom image can use the addon Custom file", addonFile.path, Settings.CUSTOM_IMAGE_ADDON)

  local player = Settings.ResolvePortrait({ pictureSource = "player" })
  eq("player picture source resolves to the character portrait", player.kind, "player")

  local icon = Settings.ResolvePortrait({ pictureSource = "icon", casinoIcon = 133784 })
  eq("icon picture source keeps the saved icon", icon.icon, 133784)

  ok("custom help names the Interface path", Settings.CUSTOM_IMAGE_HELP:find("Interface\\KSOMCasino.tga", 1, true) ~= nil)
  ok("custom help names the addon Custom path", Settings.CUSTOM_IMAGE_HELP:find("KurtStillOwesMe\\Custom\\casino.tga", 1, true) ~= nil)
  ok("custom help says to fully restart WoW", Settings.CUSTOM_IMAGE_HELP:find("Fully restart World of Warcraft", 1, true) ~= nil)
  ok("custom help mentions CurseForge wipe risk", Settings.CUSTOM_IMAGE_HELP:find("CurseForge updates may wipe", 1, true) ~= nil)
end

do
  local fresh = Settings.ApplyRoleDefault({}, true)
  ok("a new install waits for the role prompt", fresh.needsRolePrompt == true and fresh.role == nil)
  local upgraded = Settings.ApplyRoleDefault({ role = "dealer" }, false)
  eq("an existing save keeps its prefilled role", upgraded.role, "dealer")
  ok("an existing character still sees setup once", upgraded.needsRolePrompt == true)
  local chosen = Settings.ApplyRoleDefault({ role = "gambler", setupDone = true }, false)
  eq("a saved gambler role is kept", chosen.role, "gambler")
  ok("finished setup does not prompt again", chosen.needsRolePrompt == false)
end

io.stdout:write(string.format("\n%d passed, %d failed\n", passed, failed))
if failed > 0 then
  os.exit(1)
end
