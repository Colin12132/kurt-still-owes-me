-- Real-round chat joins. The dealer and other players must enter with "1".
-- Run from the repository root: lua tests/chatjoin_spec.lua

local function scriptDir()
  local source = debug.getinfo(1, "S").source
  if source:sub(1, 1) == "@" then
    source = source:sub(2)
  end
  return source:match("^(.*)[/\\]") or "."
end

local ROOT = scriptDir() .. "/.."
local Engine = dofile(ROOT .. "/KurtStillOwesMe/Core/Engine.lua")
local ChatJoin = dofile(ROOT .. "/KurtStillOwesMe/Core/ChatJoin.lua")
local Simulate = dofile(ROOT .. "/KurtStillOwesMe/Core/Simulate.lua")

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

local function openSay()
  local engine = Engine.new()
  engine:OpenEntries(100, "SAY", true, { mode = "highlow" })
  return engine
end

do
  ok("no sim means chat is not intercepted", ChatJoin.ShouldUseSim(false, "IDLE") == false)
  ok("idle sim flag does not intercept", ChatJoin.ShouldUseSim(false, "ACCEPTING_ENTRIES") == false)
  ok("a running sim intercepts only while the real round is idle", ChatJoin.ShouldUseSim(true, "IDLE") == true)
  ok("a real open round is never intercepted", ChatJoin.ShouldUseSim(true, "ACCEPTING_ENTRIES") == false)
  ok("a real rolling round is never intercepted", ChatJoin.ShouldUseSim(true, "ROLLING") == false)
end

do
  local engine = openSay()
  eq("dealer short name joins from say", ChatJoin.ApplyRealJoin(engine, "1", "Rubymonk"), "entered")
  eq("dealer short name is an entrant", engine:GetEntrantNames()[1], "Rubymonk")

  local realmEngine = openSay()
  eq("dealer Name-Realm joins from say", ChatJoin.ApplyRealJoin(realmEngine, "1", "Rubymonk-Gurubashi"), "entered")
  eq("dealer Name-Realm is an entrant", realmEngine:GetEntrantNames()[1], "Rubymonk-Gurubashi")

  local other = openSay()
  ChatJoin.ApplyRealJoin(other, "1", "Rubymonk")
  eq("another player's say 1 joins", ChatJoin.ApplyRealJoin(other, "1", "Mira"), "entered")
  eq("real round has the dealer and one other player", #other:GetEntrantNames(), 2)
  ok("dealer plus one other player can start", other:StartRolls() == true)
  other:HandleRollMessage("Rubymonk rolls 40 (1-100)")
  other:HandleRollMessage("Mira rolls 12 (1-100)")
  eq("real round with dealer and one other reaches a result", other:GetState(), "COMPLETE")
  eq("higher real roll wins", other.result and other.result.winner, "Rubymonk")
end

do
  local engine = openSay()
  local consumed = false
  local simActive = false
  if ChatJoin.ShouldUseSim(simActive, engine:GetState()) then
    consumed = true
    Simulate.HandlePlayerChat(engine, "CHAT_MSG_SAY", "1", "Rubymonk", "Rubymonk")
  else
    ChatJoin.ApplyRealJoin(engine, "1", "Rubymonk-Gurubashi")
  end
  ok("with no sim active the sim handler does not consume the join", consumed == false)
  eq("real join still adds the dealer", engine:GetEntrantNames()[1], "Rubymonk-Gurubashi")
end

io.stdout:write(string.format("\n%d passed, %d failed\n", passed, failed))
if failed > 0 then
  os.exit(1)
end
