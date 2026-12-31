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

do
  local messages = Announcer.BuildOpenMessages(10000, true, true)
  eq("plug on sends two open lines", #messages, 2)
  eq(
    "open line with 10000g and flavor",
    messages[1],
    "[KSOM] Kurt Still Owes Me is open for 10,000g — type 1 to enter or -1 to opt out. Kurt: Step right up, the house is open!"
  )
  eq(
    "plug line uses the short curseforge url",
    messages[2],
    "[KSOM] Like the table? Kurt Owes Me Gold: curseforge.com/wow/addons/kurt-owes-me-gold"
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
  ok("flavor off open line has no kurt quip", messages[1]:find("Step right up", 1, true) == nil)
  underLimit("plain open line stays under the chat limit", messages[1])
end

io.stdout:write(string.format("\n%d passed, %d failed\n", passed, failed))
if failed > 0 then
  os.exit(1)
end
