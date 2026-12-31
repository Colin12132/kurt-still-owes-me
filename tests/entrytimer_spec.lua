-- Automated tests for the entry countdown state machine.
-- Run from the repository root: lua tests/entrytimer_spec.lua

local function scriptDir()
  local source = debug.getinfo(1, "S").source
  if source:sub(1, 1) == "@" then
    source = source:sub(2)
  end
  return source:match("^(.*)[/\\]") or "."
end

local ROOT = scriptDir() .. "/.."
local EntryTimer = dofile(ROOT .. "/KurtStillOwesMe/Core/EntryTimer.lua")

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
  eq("default entry time is 30", EntryTimer.Clamp(nil), 30)
  eq("entry time clamps low", EntryTimer.Clamp(4), 15)
  eq("entry time clamps high", EntryTimer.Clamp(180), 120)
  eq("high-low needs one entrant", EntryTimer.RequiredEntrants("highlow"), 1)
  eq("deathroll needs two entrants", EntryTimer.RequiredEntrants("deathroll"), 2)
  eq("open suffix includes the seconds", EntryTimer.OpenSuffix(true, 30), " (30s)")
  eq("disabled auto-close adds no suffix", EntryTimer.OpenSuffix(false, 30), "")
  eq("status line shows remaining seconds", EntryTimer.StatusText("Accepting entries", 24), "Accepting entries · 24s")
  eq("warning line stays plain", EntryTimer.WarnMessage(), "[KSOM] Entries close in 10 seconds! Type 1 to get in.")
  ok("warning line has no flavor", EntryTimer.WarnMessage():find("Kurt:", 1, true) == nil)
  eq("short cancel line", EntryTimer.ShortCancelMessage(), "[KSOM] Not enough players joined. Round cancelled.")
  eq("open text parses the entry seconds", EntryTimer.ParseSeconds("[KSOM] open (30s)"), 30)
end

do
  local timer = EntryTimer.new()
  timer:Start(30, "highlow")
  eq("countdown starts at the entry time", timer:Remaining(), 30)
  local warned = false
  for _ = 1, 20 do
    local action = timer:Tick(1)
    if action == "warn" then
      warned = true
    end
  end
  ok("warning fires at 10 seconds left", warned)
  eq("twenty ticks leave 10 seconds", timer:Remaining(), 10)
  eq("warning does not repeat on the next tick", timer:Tick(1), nil)
  for _ = 1, 8 do
    eq("countdown keeps running before zero", timer:Tick(1), nil)
  end
  eq("one second remains before close", timer:Remaining(), 1)
  eq("high-low with one entrant starts at zero", timer:Tick(1), "start")
  ok("timer stops after starting", not timer:IsRunning())
end

do
  local timer = EntryTimer.new()
  timer:Start(15, "highlow")
  for _ = 1, 14 do
    timer:Tick(0)
  end
  eq("empty high-low table cancels at zero", timer:Tick(0), "cancel")
end

do
  local timer = EntryTimer.new()
  timer:Start(15, "deathroll")
  eq("deathroll stops once two players are in", timer:NoteEntrants(2), "stop")
  ok("deathroll timer is stopped after two entrants", not timer:IsRunning())
  local short = EntryTimer.new()
  short:Start(15, "deathroll")
  for _ = 1, 14 do
    short:Tick(1)
  end
  eq("deathroll with one entrant cancels at zero", short:Tick(1), "cancel")
end

do
  local timer = EntryTimer.new()
  local first = timer:Start(30, "highlow")
  timer:Stop()
  ok("stop invalidates the old generation", timer.generation ~= first)
  ok("stopped timer ignores later ticks", timer:Tick(2) == nil)
  local second = timer:Start(20, "highlow")
  ok("a new round gets a new generation", second ~= first)
  eq("new round starts at its own duration", timer:Remaining(), 20)
end

io.stdout:write(string.format("\n%d passed, %d failed\n", passed, failed))
if failed > 0 then
  os.exit(1)
end
