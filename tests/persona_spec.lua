-- Assert custom dealer names replace persona "Kurt" text, while brand names stay.
-- Run from the repository root: lua tests/persona_spec.lua

local function scriptDir()
  local source = debug.getinfo(1, "S").source
  if source:sub(1, 1) == "@" then
    source = source:sub(2)
  end
  return source:match("^(.*)[/\\]") or "."
end

local ROOT = scriptDir() .. "/.."
local Settings = dofile(ROOT .. "/KurtStillOwesMe/Core/Settings.lua")
_G.KSOM_Settings = Settings
local Layout = dofile(ROOT .. "/KurtStillOwesMe/UI/Layout.lua")
local Stats = dofile(ROOT .. "/KurtStillOwesMe/Core/Stats.lua")
local Announcer = dofile(ROOT .. "/KurtStillOwesMe/Core/Announcer.lua")
local KurtList = dofile(ROOT .. "/KurtStillOwesMe/Core/KurtList.lua")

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

local function stripBrand(text)
  text = tostring(text or "")
  text = text:gsub("Kurt Owes Me Gold", "")
  text = text:gsub("Kurt Still Owes Me", "")
  text = text:gsub("KurtStillOwesMe", "")
  text = text:gsub("Kurt List", "")
  text = text:gsub("/kurt", "")
  return text
end

local function assertNoPersonaKurt(name, text)
  local stripped = stripBrand(text)
  ok(name, stripped:find("Kurt", 1, true) == nil, "found persona Kurt in: " .. tostring(text))
end

do
  eq("default dealer name stays Kurt", Settings.DealerName(nil), "Kurt")
  eq("persona replace uses the custom name", Settings.ApplyPersona("Kurt is ready to deal.", "Ruby"), "Ruby is ready to deal.")
  eq("possessive persona uses the custom name", Settings.ApplyPersona("Kurt's flavor lines", "Ruby"), "Ruby's flavor lines")
  eq("brand title is left alone", Settings.ApplyPersona("Kurt Owes Me Gold", "Ruby"), "Kurt Owes Me Gold")
  eq("default Kurt List brand is left alone", Settings.ApplyPersona("You're on the Kurt List, pal. Pay up first.", "Ruby"), "You're on the Kurt List, pal. Pay up first.")
  eq("custom ban list name is used in the public line", "Ruby: " .. KurtList.PublicBody("Deadbeats"), "Ruby: You're on the Deadbeats, pal. Pay up first.")
  eq("slash command brand is left alone", Settings.ApplyPersona("/kurt", "Ruby"), "/kurt")
  eq("flavor checkbox uses the custom name", Settings.FlavorCheckboxLabel("Ruby"), "Ruby's flavor lines")
end

do
  eq("idle footer uses the custom dealer name", Layout.FooterText({}, 0, "Ruby"), "Ruby is ready to deal.")
  eq("for fun footer uses the custom dealer name", Layout.FooterText({ forFun = true }, 0, "Ruby"), "Ruby is ready to deal a For Fun round.")
  local lines = Stats.SummaryLines({ owesMost = nil }, tostring, "Ruby")
  eq("empty debt summary uses the custom dealer name", lines[4], "Ruby is still waiting: nobody owes gold")
  local owing = Stats.SummaryLines({ owesMost = "Bob", owesAmount = -5000 }, tostring, "Ruby")
  ok("owing summary uses the custom dealer name", owing[4]:find("Ruby says Bob still owes", 1, true) ~= nil)

  local strings = {
    Layout.FooterText({}, 0, "Ruby"),
    Layout.FooterText({ forFun = true }, 0, "Ruby"),
    Stats.SummaryLines({ owesMost = nil }, tostring, "Ruby")[4],
    Stats.SummaryLines({ owesMost = "Bob", owesAmount = -2500 }, tostring, "Ruby")[4],
    Settings.FlavorCheckboxLabel("Ruby"),
    Settings.ApplyPersona("Loaded. Type /ksom to open Kurt's table.", "Ruby"),
    Settings.ApplyPersona("Kurt says you're on the Kurt List. Pay up first, pal.", "Ruby"),
    "Ruby says you're on the Deadbeats. Pay up first, pal.",
    KurtList.EmptyText("Deadbeats"),
    Settings.DealerSubtitle({ dealerName = "Ruby", dealerTitle = "Dealer" }),
  }

  for key, pool in pairs(Announcer.FLAVOR) do
    for i = 1, #pool do
      strings[#strings + 1] = Settings.ApplyPersona(pool[i], "Ruby")
    end
  end
  strings[#strings + 1] = Settings.ApplyPersona(KurtList.PUBLIC_BODY, "Ruby")
  strings[#strings + 1] = "Ruby: " .. Settings.ApplyPersona(KurtList.PUBLIC_BODY, "Ruby")

  for i = 1, #strings do
    assertNoPersonaKurt("custom-name string " .. i .. " has no stray persona Kurt", strings[i])
  end
end

do
  local personaHits = {}
  local allowed = {
    ["Kurt Owes Me Gold"] = true,
    ["Kurt Still Owes Me"] = true,
    ["Kurt List"] = true,
    ["KurtStillOwesMe"] = true,
    ["/kurt"] = true,
  }
  local skipFiles = {
    ["KurtStillOwesMe/Core/Settings.lua"] = true, -- ApplyPersona and defaults live here
  }
  local handle = io.popen('find "' .. ROOT .. '/KurtStillOwesMe" -name "*.lua"')
  for path in handle:lines() do
    local rel = path:sub(#ROOT + 2)
    if not skipFiles[rel] and not rel:find("/Libs/", 1, true) then
      local file = io.open(path, "r")
      if file then
        local lineNo = 0
        for line in file:lines() do
          lineNo = lineNo + 1
          local commentOnly = line:match("^%s*%-%-")
          if not commentOnly then
            for quoted in line:gmatch('"([^"]*)"') do
              local stripped = stripBrand(quoted)
              if stripped:find("Kurt", 1, true) then
                local allowedQuote = quoted == "Kurt"
                  or quoted:find("portrait", 1, true)
                  or quoted:find("photo", 1, true)
                  or quoted:find("Media", 1, true)
                  or quoted:find("KurtStillOwesMe", 1, true)
                  or quoted:find("KurtOwesMeGold", 1, true)
                  or quoted:find("KSOMKurtList", 1, true)
                  or rel:find("Announcer.lua", 1, true)
                  or line:find("KURT_LIST_LINE", 1, true)
                  or line:find("PUBLIC_LINE", 1, true)
                if not allowedQuote then
                  personaHits[#personaHits + 1] = rel .. ":" .. lineNo .. " " .. quoted
                end
              end
            end
          end
        end
        file:close()
      end
    end
  end
  handle:close()
  ok("addon user-facing strings have no leftover Kurt persona text", #personaHits == 0, table.concat(personaHits, " | "))
end

io.stdout:write(string.format("\n%d passed, %d failed\n", passed, failed))
if failed > 0 then
  os.exit(1)
end
