-- Automated tests for Kurt Still Owes Me open announcements.
-- Run from the repository root: lua tests/announcer_spec.lua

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
local FlavorLines = dofile(ROOT .. "/KurtStillOwesMe/Core/FlavorLines.lua")
_G.KSOM_FlavorLines = FlavorLines
local Announcer = dofile(ROOT .. "/KurtStillOwesMe/Core/Announcer.lua")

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

local function underLimit(name, message)
  ok(name, type(message) == "string" and #message <= Announcer.CHAT_LIMIT, "length " .. tostring(message and #message) .. " exceeds " .. tostring(Announcer.CHAT_LIMIT))
end

local function poolContains(pool, line)
  for i = 1, #pool do
    if pool[i] == line then
      return true
    end
  end
  return false
end

local function openFlavorLine(message)
  local prefix = "[KSOM] Kurt Owes Me Gold is open for 10,000g — type 1 to enter or -1 to opt out. "
  if message:sub(1, #prefix) ~= prefix then
    return nil
  end
  local line = message:sub(#prefix + 1)
  return line:gsub("^Kurt: ", "")
end

do
  Announcer.ResetFlavorMemory()
  local messages = Announcer.BuildOpenMessages(10000, true, true)
  eq("plug on sends two open lines", #messages, 2)
  local flavorLine = openFlavorLine(messages[1])
  ok("open line with 10000g includes a flavor line", flavorLine ~= nil and poolContains(FlavorLines.DEFAULTS, flavorLine))
  eq(
    "plug line uses the short curseforge url",
    messages[2],
    "[KSOM] Download the addon as a gambler for a better experience! Stats tracking, In game rolling interface and more! curseforge.com/wow/addons/kurt-owes-me-gold"
  )
  ok("plug line includes the curseforge path", messages[2]:find("curseforge.com/wow/addons/kurt-owes-me-gold", 1, true) ~= nil)
  underLimit("flavored open line stays under the chat limit", messages[1])
  underLimit("plug line stays under the chat limit", messages[2])
end

do
  local messages = Announcer.BuildOpenMessages(10000, true, false)
  eq("plug off sends only the open line", #messages, 1)
  ok("plug off omits the curseforge url", messages[1]:find("curseforge.com", 1, true) == nil)
end

do
  local messages = Announcer.BuildOpenMessages(1000000, true, true)
  eq("largest wager still sends the plug as a second line", #messages, 2)
  underLimit("largest wager open line stays under the chat limit", messages[1])
  underLimit("largest wager plug line stays under the chat limit", messages[2])
  ok("largest wager open line includes formatted gold", messages[1]:find("1,000,000g", 1, true) ~= nil)
end

do
  local messages = Announcer.BuildOpenMessages(10000, false, true)
  eq("flavor off still sends the plug line", #messages, 2)
  ok("flavor off open line has no kurt quip", messages[1]:find("Kurt:", 1, true) == nil)
  underLimit("plain open line stays under the chat limit", messages[1])
end

do
  local required = {
    open = "Step right up, the house is open!",
    rolls = "Dice don't lie. The vig does.",
    remind = "Somebody still owes the table a roll.",
    payout = "Pay up. Funny how that works.",
    push = "Dead even. Nobody pays. This time.",
    tie = "Tied dice! Roll again, hotshot.",
    cancel = "Table's closed. Come back flush.",
  }
  for key, line in pairs(required) do
    ok("keeps original " .. key .. " flavor", poolContains(Announcer.FLAVOR[key], line))
    local maxLines = (key == "remind" or key == "payout") and 8 or 4
    ok(key .. " pool stays within its line budget", #Announcer.FLAVOR[key] >= 2 and #Announcer.FLAVOR[key] <= maxLines)
  end
  ok("owner starsplinter line is in the payout pool", poolContains(Announcer.FLAVOR.payout, "Bro that wasn't my starsplinter"))
  ok("owner starsplinter line is in the remind pool", poolContains(Announcer.FLAVOR.remind, "Bro that wasn't my starsplinter"))
  ok("owner hit line is in the payout pool", poolContains(Announcer.FLAVOR.payout, "Dude I never get hit by those"))
  ok("owner hit line is in the remind pool", poolContains(Announcer.FLAVOR.remind, "Dude I never get hit by those"))
  local ownerLines = {
    "I swear that guy is trolling",
    "I cant make it to raid new WOOF patch just dropped",
    "Im telling you man that guy T-Boned me. I'm in the hospital rn",
    "THIS GUYS TROLLING",
  }
  for i = 1, #ownerLines do
    ok("owner line is in the payout pool: " .. ownerLines[i], poolContains(Announcer.FLAVOR.payout, ownerLines[i]))
    ok("owner line is in the remind pool: " .. ownerLines[i], poolContains(Announcer.FLAVOR.remind, ownerLines[i]))
    ok("owner line is in the fun payout pool: " .. ownerLines[i], poolContains(Announcer.FLAVOR.fun_payout, ownerLines[i]))
    ok("owner line is in the fun remind pool: " .. ownerLines[i], poolContains(Announcer.FLAVOR.fun_remind, ownerLines[i]))
  end
end

do
  Announcer.ResetFlavorMemory()
  local first = Announcer.PickFlavor("payout", function()
    return 1
  end)
  local second = Announcer.PickFlavor("payout", function()
    return 1
  end)
  ok("flavor picker returns a payout line", poolContains(Announcer.FLAVOR.payout, first))
  ok("flavor picker avoids the previous payout line", second ~= first)
  ok("second payout pick is still from the pool", poolContains(Announcer.FLAVOR.payout, second))
end

do
  local openBase = "[KSOM] Kurt Owes Me Gold is open for 1,000,000g — type 1 to enter or -1 to opt out."
  for i = 1, #Announcer.FLAVOR.open do
    underLimit("open flavor " .. i .. " stays under the chat limit", openBase .. " " .. Announcer.FLAVOR.open[i])
  end
  underLimit("plug line stays under the chat limit with flavor pools", Announcer.PLUG_MESSAGE)

  Announcer.ResetFlavorMemory()
  local longRemind = "[KSOM] Still waiting on: " .. string.rep("Name", 52)
  ok("remind base fits before flavor", #longRemind <= Announcer.CHAT_LIMIT)
  ok("remind plus flavor would exceed the chat limit", #longRemind + 1 + #Announcer.FLAVOR.remind[1] > Announcer.CHAT_LIMIT)
  local guarded = Announcer.ApplyFlavor(longRemind, "remind", true)
  eq("flavor is skipped when it would break the chat limit", guarded, longRemind)
  underLimit("guarded remind stays under the chat limit", guarded)
end

do
  Announcer.ResetFlavorMemory()
  local timedOpen = Announcer.BuildOpenMessage(10000, false, false, "Kurt Owes Me Gold", "highlow", 30)
  ok("open announcement mentions the entry time", timedOpen:find("(30s)", 1, true) ~= nil)
  local messages = Announcer.BuildOpenMessages(100, true, true, true)
  eq("fun open with plug sends two lines", #messages, 2)
  ok("fun open line says for fun", messages[1]:find("For Fun round!", 1, true) ~= nil)
  ok("fun open line says type 1", messages[1]:find("Type 1 to enter", 1, true) ~= nil)
  ok("fun open line says no gold", messages[1]:find("No gold, just bragging rights.", 1, true) ~= nil)
  ok("fun open line does not mention a gold wager", messages[1]:find("open for", 1, true) == nil)
  local flavorLine = messages[1]:match("bragging rights%. Kurt: (.+)$")
  ok("fun open includes a fun flavor line", flavorLine ~= nil and poolContains(FlavorLines.DEFAULTS, flavorLine))
  eq("fun open still sends the curseforge plug", messages[2], Announcer.PLUG_MESSAGE)
  underLimit("fun open line stays under the chat limit", messages[1])
  underLimit("fun plug line stays under the chat limit", messages[2])
end

do
  local messages = Announcer.BuildOpenMessages(100, false, false, true)
  eq("fun open with flavor and plug off is one line", #messages, 1)
  eq(
    "plain fun open line matches the requested wording",
    messages[1],
    "[KSOM] For Fun round! Type 1 to enter. No gold, just bragging rights."
  )
end

do
  local startMessage = Announcer.BuildStartMessage(2, 100, false, true)
  eq("fun start line asks for the fun roll range", startMessage, "[KSOM] 2 players are in. Everyone roll /roll 100 now!")
  eq("one entrant uses singular start grammar", Announcer.BuildStartMessage(1, 10000, false, false), "[KSOM] 1 player is in. Everyone roll /roll 10000 now!")
  underLimit("fun start line stays under the chat limit", startMessage)

  local result = Announcer.BuildResultMessage({
    forFun = true,
    winner = "Alice",
    loser = "Bob",
    high = 87,
    low = 12,
    payout = 0,
  }, false)
  eq(
    "fun result announces bragging rights",
    result,
    "[KSOM] Alice rolled 87, Bob rolled 12. Alice wins bragging rights!"
  )
  ok("fun result does not say owes", result:find("owes", 1, true) == nil)
  underLimit("fun result stays under the chat limit", result)

  local practice = Announcer.BuildResultMessage({
    practice = true,
    forFun = true,
    player = "Alice",
    high = 42,
  }, false)
  ok("solo fun practice mentions for fun", practice:find("Solo For Fun practice", 1, true) ~= nil)
  ok("solo fun practice says no gold", practice:find("No gold", 1, true) ~= nil)

  local push = Announcer.BuildResultMessage({
    forFun = true,
    push = true,
    high = 50,
  }, false)
  ok("fun push mentions bragging rights", push:find("bragging rights stay put", 1, true) ~= nil)
end

do
  local funKeys = { "fun_open", "fun_rolls", "fun_remind", "fun_payout", "fun_push", "fun_tie", "fun_cancel", "fun_practice" }
  for i = 1, #funKeys do
    local key = funKeys[i]
    local maxLines = (key == "fun_remind" or key == "fun_payout") and 8 or 4
    ok(key .. " pool stays within its line budget", Announcer.FLAVOR[key] and #Announcer.FLAVOR[key] >= 2 and #Announcer.FLAVOR[key] <= maxLines)
  end
  ok("fun payout pool avoids pay-up gold lines", not poolContains(Announcer.FLAVOR.fun_payout, "Pay up. Funny how that works."))
  ok("fun open pool avoids gold-on-the-table lines", not poolContains(Announcer.FLAVOR.fun_open, "Gold on the table. Excuses stay outside."))

  local longWinner = string.rep("A", 80)
  local longLoser = string.rep("B", 80)
  local longResult = Announcer.BuildResultMessage({
    forFun = true,
    winner = longWinner,
    loser = longLoser,
    high = 1000000,
    low = 1,
  }, true)
  underLimit("long fun result stays under the chat limit", longResult)
  ok("overlong fun result is clipped to the chat limit", #longResult == Announcer.CHAT_LIMIT)
end

do
  local custom = Announcer.BuildOpenMessage(1000000, false, false, "Lucky Shoe")
  eq("custom casino name is used in the open announcement", custom, "[KSOM] Lucky Shoe is open for 1,000,000g — type 1 to enter or -1 to opt out.")

  local longName = string.rep("N", Settings.CASINO_NAME_MAX)
  Announcer.ResetFlavorMemory()
  local longOpen = Announcer.BuildOpenMessage(1000000, true, false, longName)
  underLimit("longest casino name still fits the open announcement", longOpen)
  ok("long casino name is present in the open announcement", longOpen:find(longName, 1, true) ~= nil)
end

do
  local startKeys = {
    "open",
    "rolls",
    "fun_open",
    "fun_rolls",
    "death_open",
    "death_rolls",
    "practice",
    "fun_practice",
    "remind",
    "payout",
    "fun_remind",
    "fun_payout",
  }
  for i = 1, #startKeys do
    local key = startKeys[i]
    local pool = Announcer.FLAVOR[key]
    Announcer.ResetFlavorMemory()
    local seen = {}
    local previous = nil
    local repeats = false
    for _ = 1, #pool do
      local line = Announcer.PickFlavor(key)
      if previous and line == previous then
        repeats = true
      end
      seen[line] = true
      previous = line
    end
    local missing = false
    for j = 1, #pool do
      if not seen[pool[j]] then
        missing = true
      end
    end
    ok(key .. " consecutive picks do not repeat", not repeats)
    ok(key .. " shuffle bag shows every line", not missing)
    local nextLine = Announcer.PickFlavor(key)
    ok(key .. " next cycle still avoids the last line", nextLine ~= previous)
  end

  Announcer.ResetFlavorMemory()
  local highLowOpen = Announcer.BuildOpenMessage(10000, true, false, "Kurt Owes Me Gold", "highlow")
  local funOpen = Announcer.BuildOpenMessage(100, true, true, "Kurt Owes Me Gold", "highlow")
  local deathOpen = Announcer.BuildOpenMessage(10000, true, false, "Kurt Owes Me Gold", "deathroll")
  ok("high-low open uses a line from the open pool", highLowOpen:find("Kurt:", 1, true) ~= nil)
  ok("for fun open uses a line from the fun open pool", funOpen:find("Kurt:", 1, true) ~= nil)
  ok("deathroll open uses a line from the deathroll open pool", deathOpen:find("Kurt:", 1, true) ~= nil)
  local highLowStart = Announcer.BuildStartMessage(2, 10000, true, false)
  local funStart = Announcer.BuildStartMessage(2, 100, true, true)
  ok("high-low roll start has no flavor line", highLowStart:find("Kurt:", 1, true) == nil)
  ok("for fun roll start has no flavor line", funStart:find("Kurt:", 1, true) == nil)
  eq("plain start line stays the start announcement", highLowStart, "[KSOM] 2 players are in. Everyone roll /roll 10000 now!")
  eq("default dealer prefix is Kurt", Announcer.PrefixedFlavor("THIS GUYS TROLLING"), "Kurt: THIS GUYS TROLLING")

  Announcer.ResetFlavorMemory()
  local flavoredResult = Announcer.BuildResultMessage({
    winner = "Alice",
    loser = "Bob",
    high = 90,
    low = 10,
    payout = 5000,
  }, true)
  ok("result line has no flavor line", flavoredResult:find("Kurt:", 1, true) == nil)
  local flavoredCancel = Announcer.BuildCancelMessage(false, true)
  ok("cancel line has no flavor line", flavoredCancel:find("Kurt:", 1, true) == nil)
  eq("cancel stays the plain cancel announcement", flavoredCancel, "[KSOM] Round cancelled.")
  local remind = Announcer.BuildRemindMessage({ "Alice", "Bob" })
  eq("remind stays the plain reminder", remind, "[KSOM] Still waiting on: Alice, Bob")
  ok("remind does not fill the flavor bag", Announcer.FlavorBagRemaining("remind") == 0)
  ok("result does not fill the payout flavor bag", Announcer.FlavorBagRemaining("payout") == 0)
  local openAgain = Announcer.BuildOpenMessage(10000, true, false, "Kurt Owes Me Gold", "highlow")
  ok("open still adds one flavor line", openAgain:find("Kurt:", 1, true) ~= nil)
  ok("open draws from the custom flavor list", openAgain:find("Kurt:", 1, true) ~= nil)
end

do
  local cancel = Announcer.BuildCancelMessage(false, true)
  ok("cancel line does not include the curseforge ad", cancel:find("curseforge.com", 1, true) == nil)
  ok("cancel line does not include the plug url", cancel:find(Announcer.PLUG_URL, 1, true) == nil)
  ok("flavored cancel still has no dealer quip", cancel:find("Kurt:", 1, true) == nil)
  local funCancel = Announcer.BuildCancelMessage(true, false)
  eq("plain cancel line stays the cancel announcement", funCancel, "[KSOM] Round cancelled.")

  local settings = { announcePlug = true, plugRoundCount = 0 }
  ok("no ad before any round is opened", Announcer.ShouldPostPlug(settings) == false)
  Announcer.NoteRoundOpened(settings)
  ok("ad posts on the first opened round", Announcer.ShouldPostPlug(settings) == true)
  for _ = 1, 4 do
    Announcer.NoteRoundOpened(settings)
    ok("ad stays quiet on rounds 2 through 5", Announcer.ShouldPostPlug(settings) == false)
  end
  Announcer.NoteRoundOpened(settings)
  eq("sixth opened round is counted", settings.plugRoundCount, 6)
  ok("ad posts again on the sixth opened round", Announcer.ShouldPostPlug(settings) == true)
  settings.announcePlug = false
  ok("ad never posts when the setting is off", Announcer.ShouldPostPlug(settings) == false)
end

io.stdout:write(string.format("\n%d passed, %d failed\n", passed, failed))
if failed > 0 then
  os.exit(1)
end
