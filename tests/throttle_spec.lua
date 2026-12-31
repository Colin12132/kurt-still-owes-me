-- Automated tests for Kurt Still Owes Me chat-button throttle.
-- Run from the repository root: lua tests/throttle_spec.lua

local function scriptDir()
  local source = debug.getinfo(1, "S").source
  if source:sub(1, 1) == "@" then
    source = source:sub(2)
  end
  return source:match("^(.*)[/\\]") or "."
end

local ROOT = scriptDir() .. "/.."
local Throttle = dofile(ROOT .. "/KurtStillOwesMe/Core/Throttle.lua")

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
  local clock = 10
  local throttle = Throttle.new({
    cooldown = 3,
    now = function()
      return clock
    end,
  })

  ok("first stats click is allowed", throttle:Try("stats"))
  ok("immediate stats repeat is blocked", not throttle:Try("stats"))
  ok("stats stays blocked before 3 seconds", not throttle:Ready("stats", 12.9))
  ok("stats is allowed again after 3 seconds", throttle:Ready("stats", 13))
  ok("stats try succeeds after cooldown", throttle:Try("stats", 13))
  ok("stats blocks again after the second post", not throttle:Try("stats", 13.1))
end

do
  local throttle = Throttle.new({ cooldown = 3 })
  ok("stats and remind start independent", throttle:Try("stats", 0) and throttle:Ready("remind", 0))
  ok("remind can post while stats is cooling down", throttle:Try("remind", 0.2))
  ok("stats remains blocked after remind posts", not throttle:Ready("stats", 1))
  ok("remind remains blocked after its own post", not throttle:Ready("remind", 1))
  ok("open is unaffected by stats and remind", throttle:Try("open", 1))
  ok("finish is unaffected by other buttons", throttle:Try("finish", 1))
  ok("cancel is unaffected by other buttons", throttle:Try("cancel", 1))
  ok("start is unaffected by other buttons", throttle:Try("start", 1))
end

do
  local throttle = Throttle.new({ cooldown = 3 })
  eq("fresh action has no remaining cooldown", throttle:Remaining("stats", 0), 0)
  throttle:Trigger("stats", 5)
  eq("remaining cooldown starts at 3 seconds", throttle:Remaining("stats", 5), 3)
  eq("remaining cooldown counts down", throttle:Remaining("stats", 6.5), 1.5)
  eq("remaining cooldown is zero at 3 seconds", throttle:Remaining("stats", 8), 0)
end

do
  local throttle = Throttle.new({ cooldown = 3 })
  throttle:Trigger("stats", 0)
  throttle:Reset("stats")
  ok("reset clears one action cooldown", throttle:Ready("stats", 0.1))
  throttle:Trigger("stats", 1)
  throttle:Trigger("remind", 1)
  throttle:Reset()
  ok("reset without a key clears every action", throttle:Ready("stats", 1.1) and throttle:Ready("remind", 1.1))
end

eq("default cooldown is 3 seconds", Throttle.DEFAULT_COOLDOWN, 3)

io.stdout:write(string.format("\n%d passed, %d failed\n", passed, failed))
if failed > 0 then
  os.exit(1)
end
