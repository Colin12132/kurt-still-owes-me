-- Custom dealer flavor lines for Kurt Owes Me Gold.
-- No WoW UI APIs: this file can be loaded and unit-tested outside the game.

local FlavorLines = {}

FlavorLines.CHAT_LIMIT = 255
FlavorLines.DEFAULTS = {
  "I swear that guy is trolling",
  "I cant make it to raid new WOOF patch just dropped",
  "Im telling you man that guy T-Boned me. I'm in the hospital rn",
  "THIS GUYS TROLLING",
}

local function trim(value)
  if type(value) ~= "string" then
    return ""
  end
  return (value:gsub("^%s+", ""):gsub("%s+$", ""))
end

function FlavorLines.Sanitize(text)
  text = trim(text)
  -- SendChatMessage treats | as an escape. Drop those sequences and control bytes.
  text = text:gsub("|c%x%x%x%x%x%x%x%x", "")
  text = text:gsub("|r", "")
  text = text:gsub("|H.-|h(.-)|h", "%1")
  text = text:gsub("|T.-|t", "")
  text = text:gsub("|A.-|a", "")
  text = text:gsub("|K.-|k", "")
  text = text:gsub("|", "")
  text = text:gsub("[%c]", " ")
  text = trim(text:gsub("%s+", " "))
  if #text > FlavorLines.CHAT_LIMIT then
    text = text:sub(1, FlavorLines.CHAT_LIMIT)
  end
  return text
end

function FlavorLines.CopyDefaults()
  local lines = {}
  for i = 1, #FlavorLines.DEFAULTS do
    lines[i] = FlavorLines.DEFAULTS[i]
  end
  return lines
end

function FlavorLines.Migrate(lines)
  if type(lines) ~= "table" then
    return FlavorLines.CopyDefaults()
  end
  local cleaned = {}
  for i = 1, #lines do
    local line = FlavorLines.Sanitize(lines[i])
    if line ~= "" then
      cleaned[#cleaned + 1] = line
    end
  end
  return cleaned
end

function FlavorLines.Add(lines, text)
  lines = FlavorLines.Migrate(lines)
  local line = FlavorLines.Sanitize(text)
  if line == "" then
    return lines, "Enter a flavor line."
  end
  lines[#lines + 1] = line
  return lines
end

function FlavorLines.Edit(lines, index, text)
  lines = FlavorLines.Migrate(lines)
  index = tonumber(index)
  if not index or not lines[index] then
    return lines, "That flavor line is gone."
  end
  local line = FlavorLines.Sanitize(text)
  if line == "" then
    return lines, "Enter a flavor line."
  end
  lines[index] = line
  return lines
end

function FlavorLines.Delete(lines, index)
  lines = FlavorLines.Migrate(lines)
  index = tonumber(index)
  if not index or not lines[index] then
    return lines, "That flavor line is gone."
  end
  table.remove(lines, index)
  return lines
end

function FlavorLines.Reset()
  return FlavorLines.CopyDefaults()
end

function FlavorLines.Pick(lines, randomFn)
  lines = FlavorLines.Migrate(lines)
  if #lines == 0 then
    return nil
  end
  randomFn = randomFn or math.random
  local index = randomFn(#lines)
  if type(index) ~= "number" or index < 1 or index > #lines then
    index = 1
  end
  return lines[math.floor(index)]
end

local addonName, ns = ...
if type(ns) == "table" then
  ns.FlavorLines = FlavorLines
else
  _G.KSOM_FlavorLines = FlavorLines
end

return FlavorLines
