-- Automated tests for Kurt List name normalization and entry blocking.
-- Run from the repository root: lua tests/kurtlist_spec.lua

local function scriptDir()
  local source = debug.getinfo(1, "S").source
  if source:sub(1, 1) == "@" then
    source = source:sub(2)
  end
  return source:match("^(.*)[/\\]") or "."
end

local ROOT = scriptDir() .. "/.."
local KurtList = dofile(ROOT .. "/KurtStillOwesMe/Core/KurtList.lua")
local Engine = dofile(ROOT .. "/KurtStillOwesMe/Core/Engine.lua")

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
  local display, key = KurtList.Normalize("alice", "Area 52")
  eq("bare name uses the dealer realm", display, "Alice-Area52")
  eq("bare name key is lowercase", key, "alice-area52")

  display, key = KurtList.Normalize("ALICE-area52", "OtherRealm")
  eq("explicit realm is kept and normalized", display, "Alice-Area52")
  eq("explicit realm key ignores dealer realm", key, "alice-area52")

  display = KurtList.Normalize("Bob-Moon Guard", nil)
  eq("realm spaces are removed", display, "Bob-Moonguard")

  local missing, err = KurtList.Normalize("Alice", nil)
  ok("name without a realm is rejected when dealer realm is unknown", missing == nil)
  ok("missing realm error is a string", type(err) == "string")
end

do
  local list = {}
  local added, entry = KurtList.Add(list, "alice", nil, "Area52", { time = 10, date = "2026-12-31" })
  ok("add stores the banned character", added == true)
  eq("default reason is Didn't pay", entry.reason, "Didn't pay")
  eq("added date is stored", entry.date, "2026-12-31")
  eq("record is structured for a later bnet match", entry.match.kind, "character")
  ok("bnet field is reserved and empty", entry.bnet == nil)

  ok("same realm bare name is banned", KurtList.IsBanned(list, "Alice", "Area52"))
  ok("full name with different case is banned", KurtList.IsBanned(list, "ALICE-AREA52", "Other"))
  ok("same name on another realm is not banned", not KurtList.IsBanned(list, "Alice-OtherRealm", "Area52"))

  ok("typing 1 is blocked for a banned player", KurtList.ShouldBlockEntry(list, "alice-area52", "1", "Area52"))
  ok("typing -1 is not treated as an entry attempt", not KurtList.ShouldBlockEntry(list, "alice-area52", "-1", "Area52"))
  ok("an unbanned player is not blocked", not KurtList.ShouldBlockEntry(list, "Bob", "1", "Area52"))
  ok("a banned player's roll is ignored", KurtList.ShouldIgnoreRoll(list, "Alice", "Area52"))

  local engine = Engine.new()
  assert(engine:OpenEntries(100, "SAY", true))
  if not KurtList.ShouldBlockEntry(list, "Alice", "1", "Area52") then
    engine:HandleChat("Alice-Area52", "1")
  end
  engine:HandleChat("Bob-Area52", "1")
  eq("blocked player is not an entrant", #engine:GetEntrantNames(), 1)
  eq("unbanned player still enters", engine:GetEntrantNames()[1], "Bob-Area52")

  local removed = KurtList.Remove(list, "Alice", "Area52")
  ok("remove clears the banned character", removed == true)
  ok("removed player is no longer banned", not KurtList.IsBanned(list, "Alice-Area52", "Area52"))
end

do
  local migrated = KurtList.Migrate({
    old = { name = "carol-area 52", reason = "" },
  })
  ok("migration rewrites the stored name", migrated["carol-area52"] ~= nil)
  eq("migration fills the default reason", migrated["carol-area52"].reason, "Didn't pay")
end

io.stdout:write(string.format("\n%d passed, %d failed\n", passed, failed))
if failed > 0 then
  os.exit(1)
end
