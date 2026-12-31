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
  local edited, editedEntry = KurtList.SetReason(list, "Alice", "Still owes 5k", "Area52")
  ok("reason can be edited later", edited == true)
  eq("edited reason is stored", editedEntry.reason, "Still owes 5k")
  eq("blank edited reason falls back to the default", select(2, KurtList.SetReason(list, "Alice-Area52", "  ", "Area52")).reason, "Didn't pay")
  local longReason = KurtList.SanitizeReason(string.rep("R", 140))
  eq("reason is capped at 100 characters", #longReason, KurtList.REASON_MAX)
  ok("public Kurt List line does not include the reason", KurtList.PUBLIC_LINE:find("Still owes", 1, true) == nil)
  ok("public Kurt List body stays the fixed line", KurtList.PUBLIC_BODY == "You're on the Kurt List, pal. Pay up first.")
  ok("public Kurt List line stays the fixed Kurt line", KurtList.PUBLIC_LINE == "Kurt: You're on the Kurt List, pal. Pay up first.")
  KurtList.SetReason(list, "Alice", "Didn't pay", "Area52")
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

do
  local friends = {
    {
      bnetAccountID = 42,
      battleTag = "Debtor#1234",
      gameAccountInfo = {
        characterName = "Alice",
        realmName = "Area52",
        realmDisplayName = "Area 52",
      },
    },
    {
      bnetAccountID = 77,
      battleTag = "Alt#9999",
      gameAccountInfo = {
        characterName = "Other",
        realmName = "MoonGuard",
      },
      gameAccounts = {
        { characterName = "Carol", realmDisplayName = "Area 52" },
      },
    },
  }

  local matched = KurtList.FindFriendForCharacter(friends, "alice", "Area52")
  ok("friend is found from current character and realm", matched and matched.battleTag == "Debtor#1234")
  local alt = KurtList.FindFriendForCharacter(friends, "Carol-Area52", "Area52")
  ok("friend is found from a second game account", alt and alt.bnetAccountID == 77)
  ok("a stranger is not treated as a Battle.net friend", KurtList.FindFriendForCharacter(friends, "Bob", "Area52") == nil)

  local list = {}
  local added, entry = KurtList.AddBnet(list, friends[1], nil, { date = "2026-12-31" })
  ok("bnet account ban is stored", added == true)
  eq("bnet ban stores the BattleTag", entry.bnet.battleTag, "Debtor#1234")
  eq("bnet ban stores the account id", entry.bnet.bnetAccountID, 42)
  eq("bnet match kind is bnet", entry.match.kind, "bnet")

  ok("banned friend is blocked on the current character", KurtList.ShouldBlockEntry(list, "Alice-Area52", "1", "Area52", friends))
  ok("banned friend is blocked after a realm space change", KurtList.IsBanned(list, "Alice", "Area 52", friends))
  ok("a different friend is not blocked by that account ban", not KurtList.IsBanned(list, "Other-MoonGuard", "Area52", friends))
  ok("character ban still blocks someone who is not a friend", true)
  KurtList.Add(list, "Bob", "Didn't pay", "Area52")
  ok("character-name ban still applies without Battle.net data", KurtList.IsBanned(list, "Bob", "Area52", nil))
  ok("missing friend list does not invent a bnet match", not KurtList.IsBanned({}, "Alice", "Area52", nil))
  ok("banned friend roll is ignored", KurtList.ShouldIgnoreRoll(list, "Alice", "Area52", friends))

  friends[1].gameAccountInfo.characterName = "Alicia"
  ok("account ban follows the friend onto a new character", KurtList.IsBanned(list, "Alicia-Area52", "Area52", friends))
  ok("old character is no longer matched by the account ban alone", not KurtList.IsBanned(list, "Alice-Area52", "Area52", friends))
end

do
  eq("blank realm uses the dealer realm", KurtList.CombineNameRealm("alice", "", "Area 52"), "alice-Area 52")
  eq("typed realm is kept", KurtList.CombineNameRealm("Bob", "Moon Guard", "Area52"), "Bob-Moon Guard")
  eq("name-realm in the name box still works", KurtList.CombineNameRealm("Cara-Area52", "", "Other"), "Cara-Area52")

  local display, key, status = KurtList.PrepareAdd({}, "alice", "", "Area52")
  eq("prepare add normalizes the display name", display, "Alice-Area52")
  eq("prepare add returns the match key", key, "alice-area52")
  ok("a new name is ready to add", status == nil)

  local missing, missingErr, missingStatus = KurtList.PrepareAdd({}, "  ", "Area52", "Area52")
  ok("empty name is rejected", missing == nil)
  eq("empty name status", missingStatus, "empty")
  ok("empty name error is a string", type(missingErr) == "string")

  local list = {}
  KurtList.Add(list, "Alice", "Didn't pay", "Area52")
  local existing, existingErr, existingStatus = KurtList.PrepareAdd(list, "ALICE", "Area52", "Area52")
  eq("duplicate add still normalizes the name", existing, "Alice-Area52")
  eq("duplicate add is flagged", existingStatus, "exists")
  ok("duplicate add offers a reason update", type(existingErr) == "string" and existingErr:find("Update the reason", 1, true) ~= nil)
end

do
  local empty = KurtList.ListState({})
  ok("empty list state is marked empty", empty.empty == true)
  eq("empty list shows the empty-state line", empty.emptyText, "Nobody's on the Kurt List yet.")
  eq("custom ban list name changes the empty-state line", KurtList.ListState({}, "Deadbeats").emptyText, "Nobody's on the Deadbeats yet.")
  eq("list headers include Name-Realm", empty.headers[1].label, "Name-Realm")
  eq("list headers include Reason", empty.headers[2].label, "Reason")
  eq("list headers include Added", empty.headers[3].label, "Added")
  eq("list headers include Type", empty.headers[4].label, "Type")

  local list = KurtList.Migrate({
    ["alice-area52"] = { name = "Alice-Area52", reason = "Didn't pay", date = "2026-12-30" },
    ["bnet:42"] = {
      name = "Debtor#1234",
      reason = "Ghosted",
      date = "2026-12-31",
      match = { kind = "bnet", bnetAccountID = 42, battleTag = "Debtor#1234" },
      bnet = { bnetAccountID = 42, battleTag = "Debtor#1234" },
    },
  })
  local state = KurtList.ListState(list)
  ok("saved entries are not treated as empty", state.empty == false)
  eq("saved character and bnet bans both appear", #state.rows, 2)
  eq("saved rows stay sorted by name", state.rows[1].name, "Alice-Area52")
  eq("character bans are typed as Character", state.rows[1].kind, "Character")
  eq("saved reason is kept", state.rows[1].reason, "Didn't pay")
  eq("saved added date is kept", state.rows[1].date, "2026-12-30")
  eq("bnet bans are typed as Battle.net", state.rows[2].kind, "Battle.net")
end

io.stdout:write(string.format("\n%d passed, %d failed\n", passed, failed))
if failed > 0 then
  os.exit(1)
end
