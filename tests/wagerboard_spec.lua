-- Automated tests for the live wager board rows.
-- Run from the repository root: lua tests/wagerboard_spec.lua

local function scriptDir()
  local source = debug.getinfo(1, "S").source
  if source:sub(1, 1) == "@" then
    source = source:sub(2)
  end
  return source:match("^(.*)[/\\]") or "."
end

local ROOT = scriptDir() .. "/.."
local WagerBoard = dofile(ROOT .. "/KurtStillOwesMe/Core/WagerBoard.lua")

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
  eq("gold header shows the wager", WagerBoard.Header({ wager = 10000, mode = "highlow" }), "High-Low · 10000g")
  eq("for fun header shows the roll range", WagerBoard.Header({ forFun = true, wager = 100 }), "For Fun · roll to 100")
  eq("deathroll header names the mode", WagerBoard.Header({ mode = "deathroll", wager = 5000 }), "Deathroll · 5000g")
end

do
  local rows = WagerBoard.FromDealer({
    state = "ROLLING",
    entrants = {
      { name = "Alice-Realm", roll = 42, status = "rolled" },
      { name = "Bob", status = "waiting" },
    },
  })
  eq("dealer board lists the short character name", rows[1].name, "Alice")
  eq("dealer board shows a recorded roll", rows[1].text, "42")
  eq("dealer board marks a missing roll as waiting", rows[2].text, "waiting")
end

do
  local rows = WagerBoard.FromDealer({
    state = "COMPLETE",
    winner = "Alice",
    loser = "Bob",
    entrants = {
      { name = "Alice", roll = 90, status = "rolled" },
      { name = "Bob", roll = 10, status = "rolled" },
    },
  })
  eq("finished dealer board highlights the winner", rows[1].highlight, "winner")
  eq("finished dealer board highlights the loser", rows[2].highlight, "loser")
end

do
  local rows = WagerBoard.FromGambler({
    state = "rolling",
    entrants = { "Alice", "Bob" },
    rolls = { Alice = 17 },
  })
  eq("gambler board shows a live roll", rows[1].text, "17")
  eq("gambler board waits on the other player", rows[2].text, "waiting")
  local done = WagerBoard.FromGambler({
    state = "complete",
    entrants = { "Alice", "Bob" },
    rolls = { Alice = 17, Bob = 3 },
    result = { winner = "Alice", loser = "Bob" },
  })
  eq("finished gambler board highlights the winner", done[1].highlight, "winner")
  eq("finished gambler board highlights the loser", done[2].highlight, "loser")
end

io.stdout:write(string.format("\n%d passed, %d failed\n", passed, failed))
if failed > 0 then
  os.exit(1)
end
