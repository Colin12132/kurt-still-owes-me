-- Addon-owned font objects so text size can change without /reload.

local addonName, ns = ...
ns = ns or {}

local Fonts = {}
ns.Fonts = Fonts

local SPECS = {
  normal = { name = "KSOMFontNormal", template = "GameFontNormal", size = 12 },
  highlight = { name = "KSOMFontHighlight", template = "GameFontHighlight", size = 12 },
  small = { name = "KSOMFontHighlightSmall", template = "GameFontHighlightSmall", size = 10 },
  large = { name = "KSOMFontNormalLarge", template = "GameFontNormalLarge", size = 16 },
}

local objects = {}

local function templateFont(template, fallbackSize)
  local source = _G[template]
  if source and source.GetFont then
    local path, size, flags = source:GetFont()
    if path then
      return path, size or fallbackSize, flags
    end
  end
  return "Fonts\\FRIZQT__.TTF", fallbackSize, ""
end

function Fonts.Ensure()
  for kind, spec in pairs(SPECS) do
    if not objects[kind] then
      local path, size, flags = templateFont(spec.template, spec.size)
      spec.baseSize = size or spec.size
      spec.path = path
      spec.flags = flags
      if CreateFont then
        local font = _G[spec.name] or CreateFont(spec.name)
        font:SetFont(path, spec.baseSize, flags)
        objects[kind] = font
      else
        objects[kind] = spec
      end
    end
  end
  return objects
end

function Fonts.ApplySize(textSize)
  Fonts.Ensure()
  textSize = tonumber(textSize) or 1
  for kind, spec in pairs(SPECS) do
    local font = objects[kind]
    local size = math.max(8, math.floor((spec.baseSize or spec.size) * textSize + 0.5))
    if font and font.SetFont and spec.path then
      font:SetFont(spec.path, size, spec.flags)
    end
    spec.currentSize = size
  end
end

function Fonts.Object(kind)
  Fonts.Ensure()
  return objects[kind or "highlight"] or objects.highlight
end

local function applyString(fontString, kind)
  if not fontString or not fontString.SetFontObject then
    return
  end
  local object = Fonts.Object(kind)
  if object and object.GetFont then
    fontString:SetFontObject(object)
  elseif object and object.path and fontString.SetFont then
    fontString:SetFont(object.path, object.currentSize or object.baseSize or 12, object.flags)
  end
  if fontString.SetWordWrap then
    fontString:SetWordWrap(false)
  end
end

function Fonts.KindFor(fontString)
  local object = fontString.GetFontObject and fontString:GetFontObject()
  local name = object and object.GetName and object:GetName() or ""
  if type(name) == "string" and (name:find("Large") or name:find("large")) then
    return "large"
  end
  if type(name) == "string" and (name:find("Small") or name:find("small")) then
    return "small"
  end
  if type(name) == "string" and name:find("Normal") then
    return "normal"
  end
  return "highlight"
end

function Fonts.Walk(frame, depth)
  if not frame or (depth or 0) > 8 then
    return
  end
  if frame.GetFontString then
    local label = frame:GetFontString()
    if label then
      applyString(label, Fonts.KindFor(label))
    end
  end
  if frame.GetRegions then
    local regions = { frame:GetRegions() }
    for i = 1, #regions do
      local region = regions[i]
      if region and region.GetObjectType and region:GetObjectType() == "FontString" then
        applyString(region, Fonts.KindFor(region))
      end
    end
  end
  if frame.GetChildren then
    local children = { frame:GetChildren() }
    for i = 1, #children do
      Fonts.Walk(children[i], (depth or 0) + 1)
    end
  end
end

return Fonts
