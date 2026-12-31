-- Texture graphs for the Stats tab. No external chart libraries.

local addonName, ns = ...
ns = ns or {}

local Stats = ns.Stats
local Layout = ns.Layout
local Database = ns.Database
local Engine = ns.Engine

local Graphs = {}
ns.StatsGraphs = Graphs

local GREEN = { 0.18, 0.80, 0.44 }
local RED = { 0.91, 0.30, 0.28 }
local GOLD = { 0.85, 0.72, 0.28 }

local function textSize()
  if ns.Sizing and ns.Sizing.TextSize then
    return ns.Sizing.TextSize()
  end
  return 1
end

local function scaled(value)
  if Layout and Layout.Scaled then
    return Layout.Scaled(value, textSize())
  end
  return value
end

local function toneColor(tone)
  if tone == "down" then
    return RED
  end
  if tone == "up" then
    return GREEN
  end
  return GOLD
end

local function clearPool(pool)
  pool = pool or {}
  for i = 1, #pool do
    pool[i]:Hide()
  end
  return pool
end

local function textureAt(plot, pool, index)
  local texture = pool[index]
  if not texture then
    texture = plot:CreateTexture(nil, "ARTWORK")
    pool[index] = texture
  end
  texture:Show()
  return texture
end

local function lineAt(plot, pool, index)
  local line = pool[index]
  if not line then
    if plot.CreateLine then
      line = plot:CreateLine(nil, "ARTWORK")
    else
      line = plot:CreateTexture(nil, "ARTWORK")
    end
    pool[index] = line
  end
  line:Show()
  return line
end

local function paintLine(line, plot, x1, y1, x2, y2, color, thickness)
  thickness = thickness or 2
  if line.SetStartPoint and line.SetEndPoint then
    line:SetStartPoint("BOTTOMLEFT", plot, x1, y1)
    line:SetEndPoint("BOTTOMLEFT", plot, x2, y2)
    if line.SetThickness then
      line:SetThickness(thickness)
    end
    if line.SetColorTexture then
      line:SetColorTexture(color[1], color[2], color[3], color[4] or 1)
    end
    return
  end
  line:SetColorTexture(color[1], color[2], color[3], color[4] or 1)
  line:SetSize(math.max(thickness, math.abs(x2 - x1)), thickness)
  line:ClearAllPoints()
  line:SetPoint("BOTTOMLEFT", plot, "BOTTOMLEFT", math.min(x1, x2), math.min(y1, y2))
end

local function formatSigned(amount)
  local formatGold = Engine and Engine.FormatGold or tostring
  local n = tonumber(amount) or 0
  if n > 0 then
    return "+" .. formatGold(n) .. "g"
  end
  if n < 0 then
    return "-" .. formatGold(-n) .. "g"
  end
  return "0g"
end

local function headerText(range, limit)
  local formatGold = Engine and Engine.FormatGold or tostring
  local current = formatGold(range.current or 0) .. "g"
  local change = formatSigned(range.change or 0)
  local pct = ""
  if range.pct then
    local rounded = math.floor(range.pct * 10 + (range.pct >= 0 and 0.5 or -0.5)) / 10
    local sign = rounded > 0 and "+" or ""
    pct = string.format(" (%s%s%%)", sign, tostring(rounded))
  end
  return current, change .. pct .. "  " .. Stats.ChartRangeLabel(limit)
end

function Graphs.Create(panel)
  if panel.graphs then
    return panel.graphs
  end
  local graphs = CreateFrame("Frame", nil, panel)
  graphs:SetPoint("TOPLEFT", panel, "TOPLEFT", 0, -74)
  graphs:SetPoint("RIGHT", panel, "RIGHT", 0, 0)
  graphs:SetHeight(220)
  panel.graphs = graphs

  graphs.netValue = graphs:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  graphs.netValue:SetPoint("TOPLEFT", 0, 0)
  graphs.netValue:SetJustifyH("LEFT")

  graphs.netChange = graphs:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  graphs.netChange:SetPoint("TOPLEFT", graphs.netValue, "BOTTOMLEFT", 0, -2)
  graphs.netChange:SetJustifyH("LEFT")

  graphs.rangeButtons = {}
  local ranges = { 10, 20, 50, 0 }
  local labels = { "10", "20", "50", "All" }
  graphs.limit = 20
  for i = 1, #ranges do
    local button = CreateFrame("Button", nil, graphs)
    button:SetSize(32, 18)
    button.limit = ranges[i]
    button.label = button:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    button.label:SetAllPoints()
    button.label:SetText(labels[i])
    button:SetScript("OnClick", function()
      graphs.limit = button.limit
      if panel.hostFrame then
        ns.StatsTab.Refresh(panel.hostFrame)
      end
    end)
    graphs.rangeButtons[i] = button
  end

  graphs.netPlot = CreateFrame("Frame", nil, graphs)
  graphs.netPlot:SetPoint("TOPLEFT", 0, -52)
  graphs.netPlot:SetSize(280, 96)
  graphs.netPlot:EnableMouse(true)
  graphs.netEmpty = graphs.netPlot:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  graphs.netEmpty:SetPoint("CENTER")
  graphs.netEmpty:SetText("No rounds yet")

  graphs.axisLabels = {}
  graphs.xLabels = {}
  graphs.lines = {}
  graphs.fills = {}
  graphs.grids = {}
  graphs.marks = {}

  graphs.crosshair = graphs.netPlot:CreateTexture(nil, "OVERLAY")
  graphs.crosshair:SetColorTexture(1, 1, 1, 0.35)
  graphs.crosshair:SetWidth(1)
  graphs.crosshair:Hide()
  graphs.hoverDot = graphs.netPlot:CreateTexture(nil, "OVERLAY")
  graphs.hoverDot:SetSize(8, 8)
  graphs.hoverDot:Hide()

  graphs.modeLabel = graphs:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  graphs.modeLabel:SetText("W/L by mode")
  graphs.modePlot = CreateFrame("Frame", nil, graphs)
  graphs.modePlot:SetSize(200, 56)
  graphs.modeEmpty = graphs.modePlot:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  graphs.modeEmpty:SetPoint("CENTER")
  graphs.modeEmpty:SetText("No rounds yet")

  graphs.extra = graphs:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  graphs.extra:SetJustifyH("LEFT")
  graphs.extra:SetPoint("RIGHT", graphs, "RIGHT", 0, 0)

  graphs.netPlot:SetScript("OnUpdate", function(self)
    if not self:IsMouseOver() or not graphs.series or graphs.series.empty then
      return
    end
    Graphs.Hover(graphs)
  end)
  graphs.netPlot:SetScript("OnLeave", function()
    Graphs.ClearHover(graphs)
  end)
  return graphs
end

function Graphs.Layout(panel)
  local graphs = panel and panel.graphs
  if not graphs then
    return
  end
  local width = panel:GetWidth() or 400
  local plotHeight = scaled(96)
  local header = scaled(36)
  graphs:SetHeight(header + plotHeight + scaled(18) + scaled(78) + scaled(18))
  graphs.netPlot:ClearAllPoints()
  graphs.netPlot:SetPoint("TOPLEFT", 0, -header)
  graphs.netPlot:SetSize(math.max(160, width - scaled(42)), plotHeight)
  graphs.modeLabel:ClearAllPoints()
  graphs.modeLabel:SetPoint("TOPLEFT", graphs.netPlot, "BOTTOMLEFT", 0, -scaled(16))
  graphs.modePlot:ClearAllPoints()
  graphs.modePlot:SetPoint("TOPLEFT", graphs.modeLabel, "BOTTOMLEFT", 0, -4)
  graphs.modePlot:SetSize(math.max(160, width - 8), scaled(52))
  graphs.extra:ClearAllPoints()
  graphs.extra:SetPoint("TOPLEFT", graphs.modePlot, "BOTTOMLEFT", 0, -4)
  graphs.extra:SetPoint("RIGHT", graphs, "RIGHT", 0, 0)

  local buttonWidth = scaled(32)
  for i = 1, #graphs.rangeButtons do
    local button = graphs.rangeButtons[i]
    button:SetSize(buttonWidth, scaled(18))
    button:ClearAllPoints()
    if i == 1 then
      button:SetPoint("TOPRIGHT", graphs, "TOPRIGHT", 0, 0)
    else
      button:SetPoint("RIGHT", graphs.rangeButtons[i - 1], "LEFT", -4, 0)
    end
    local selected = button.limit == graphs.limit
    button.label:SetTextColor(selected and 1 or 0.7, selected and 0.82 or 0.7, selected and 0.28 or 0.7)
  end

  if panel.playersButton then
    local top = 74 + (graphs:GetHeight() or 220) + 8
    panel.playersButton:ClearAllPoints()
    panel.playersButton:SetPoint("TOPLEFT", panel, "TOPLEFT", 0, -top)
  end
end

local function yFor(value, minValue, maxValue, height)
  local span = math.max(1, maxValue - minValue)
  return 4 + ((value - minValue) / span) * (height - 8)
end

local function xFor(index, count, width)
  if count <= 1 then
    return width / 2
  end
  return ((index - 1) / (count - 1)) * width
end

local function drawNet(graphs, series)
  graphs.lines = clearPool(graphs.lines)
  graphs.fills = clearPool(graphs.fills)
  graphs.grids = clearPool(graphs.grids)
  graphs.marks = clearPool(graphs.marks)
  for i = 1, #graphs.axisLabels do
    graphs.axisLabels[i]:Hide()
  end
  for i = 1, #graphs.xLabels do
    graphs.xLabels[i]:Hide()
  end
  graphs.netEmpty:SetShown(series.empty)
  graphs.crosshair:Hide()
  graphs.hoverDot:Hide()
  if series.empty then
    return
  end

  local plot = graphs.netPlot
  local width = plot:GetWidth() or 200
  local height = plot:GetHeight() or 90
  local ticks, axisMin, axisMax = Stats.ChartTicks(series.min, series.max, 4)
  local range = Stats.ChartRange(series)
  local color = toneColor(range.tone)
  local count = #series.points
  local zeroY = yFor(0, axisMin, axisMax, height)

  for i = 1, #ticks do
    local y = yFor(ticks[i], axisMin, axisMax, height)
    local grid = textureAt(plot, graphs.grids, i)
    grid:ClearAllPoints()
    if ticks[i] == 0 then
      grid:Hide()
      local dashes = 18
      for d = 1, dashes do
        local dash = textureAt(plot, graphs.grids, #ticks + d)
        local x = ((d - 1) / dashes) * width
        dash:SetColorTexture(0.85, 0.72, 0.28, 0.55)
        dash:SetSize(math.max(4, width / dashes - 4), 1)
        dash:ClearAllPoints()
        dash:SetPoint("BOTTOMLEFT", plot, "BOTTOMLEFT", x, y)
      end
    else
      grid:SetColorTexture(1, 1, 1, 0.12)
      grid:SetSize(width, 1)
      grid:SetPoint("BOTTOMLEFT", plot, "BOTTOMLEFT", 0, y)
    end
    local label = graphs.axisLabels[i]
    if not label then
      label = graphs:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
      graphs.axisLabels[i] = label
    end
    label:ClearAllPoints()
    label:SetPoint("LEFT", plot, "BOTTOMLEFT", width + 4, y)
    label:SetText(Stats.FormatAxisGold(ticks[i]))
    label:Show()
  end

  local strips = math.max(count, math.floor(width / 3))
  for s = 1, strips do
    local t = strips == 1 and 0 or ((s - 1) / (strips - 1))
    local pos = t * (count - 1) + 1
    local left = math.floor(pos)
    local right = math.min(count, left + 1)
    local frac = pos - left
    local net = series.points[left].net + (series.points[right].net - series.points[left].net) * frac
    local x = t * width
    local y = yFor(net, axisMin, axisMax, height)
    local fill = textureAt(plot, graphs.fills, s)
    local top = math.max(y, zeroY)
    local bottom = math.min(y, zeroY)
    local fillColor = net >= 0 and GREEN or RED
    fill:SetColorTexture(fillColor[1], fillColor[2], fillColor[3], 0.18)
    fill:SetSize(math.max(2, width / strips + 1), math.max(1, top - bottom))
    fill:ClearAllPoints()
    fill:SetPoint("BOTTOMLEFT", plot, "BOTTOMLEFT", x, bottom)
  end

  local lineIndex = 0
  for i = 2, count do
    local prev = series.points[i - 1]
    local point = series.points[i]
    local x1 = xFor(i - 1, count, width)
    local y1 = yFor(prev.net, axisMin, axisMax, height)
    local x2 = xFor(i, count, width)
    local y2 = yFor(point.net, axisMin, axisMax, height)
    local segment = color
    if (prev.net >= 0 and point.net < 0) or (prev.net < 0 and point.net >= 0) then
      segment = point.net >= 0 and GREEN or RED
    elseif point.net < 0 and prev.net < 0 then
      segment = RED
    elseif point.net >= 0 and prev.net >= 0 then
      segment = GREEN
    end
    lineIndex = lineIndex + 1
    paintLine(lineAt(plot, graphs.lines, lineIndex), plot, x1, y1, x2, y2, { segment[1], segment[2], segment[3], 0.95 }, 2)
  end

  if count == 1 then
    local mark = textureAt(plot, graphs.marks, 1)
    mark:SetColorTexture(color[1], color[2], color[3], 1)
    mark:SetSize(8, 8)
    mark:ClearAllPoints()
    mark:SetPoint("CENTER", plot, "BOTTOMLEFT", xFor(1, 1, width), yFor(series.points[1].net, axisMin, axisMax, height))
  end

  local labels = Stats.ChartXLabels(series.points, 4)
  for i = 1, #labels do
    local label = graphs.xLabels[i]
    if not label then
      label = graphs:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
      graphs.xLabels[i] = label
    end
    label:ClearAllPoints()
    label:SetPoint("TOP", plot, "BOTTOMLEFT", xFor(labels[i].index, count, width), -2)
    label:SetText(labels[i].text)
    label:Show()
  end

  graphs.axisMin = axisMin
  graphs.axisMax = axisMax
end

local function drawModes(graphs, bars)
  graphs.modeBits = clearPool(graphs.modeBits or {})
  graphs.modeEmpty:SetShown(bars.empty)
  if bars.empty then
    return
  end
  local width = graphs.modePlot:GetWidth() or 200
  local height = graphs.modePlot:GetHeight() or 52
  local group = width / #bars.modes
  local maxValue = math.max(1, bars.max or 1)
  local index = 0
  for i = 1, #bars.modes do
    local mode = bars.modes[i]
    local winH = (mode.wins / maxValue) * (height - 8)
    local lossH = (mode.losses / maxValue) * (height - 8)
    index = index + 1
    local win = textureAt(graphs.modePlot, graphs.modeBits, index)
    win:SetColorTexture(0.35, 0.82, 0.48, 0.95)
    win:SetSize(math.max(6, group / 3), math.max(1, winH))
    win:ClearAllPoints()
    win:SetPoint("BOTTOMLEFT", graphs.modePlot, "BOTTOMLEFT", (i - 1) * group + 4, 4)
    index = index + 1
    local loss = textureAt(graphs.modePlot, graphs.modeBits, index)
    loss:SetColorTexture(0.85, 0.32, 0.28, 0.95)
    loss:SetSize(math.max(6, group / 3), math.max(1, lossH))
    loss:ClearAllPoints()
    loss:SetPoint("BOTTOMLEFT", graphs.modePlot, "BOTTOMLEFT", (i - 1) * group + group / 3 + 6, 4)
  end
end

local function paintHeader(graphs, hoverIndex)
  local series = graphs.series or { empty = true, points = {} }
  local range = Stats.ChartRange(series, hoverIndex)
  local current, change = headerText(range, graphs.limit)
  local color = toneColor(range.tone)
  graphs.netValue:SetText(current)
  graphs.netValue:SetTextColor(color[1], color[2], color[3])
  graphs.netChange:SetText(series.empty and "No rounds yet" or change)
  graphs.netChange:SetTextColor(color[1], color[2], color[3])
end

function Graphs.ClearHover(graphs)
  if not graphs then
    return
  end
  graphs.hoverIndex = nil
  if graphs.crosshair then
    graphs.crosshair:Hide()
  end
  if graphs.hoverDot then
    graphs.hoverDot:Hide()
  end
  if GameTooltip then
    GameTooltip:Hide()
  end
  paintHeader(graphs)
end

function Graphs.Hover(graphs)
  local series = graphs.series
  if not series or series.empty then
    return
  end
  local plot = graphs.netPlot
  local scale = plot:GetEffectiveScale() or 1
  local cursor = GetCursorPosition and select(1, GetCursorPosition()) or 0
  local left = plot:GetLeft() or 0
  local x = (cursor / scale) - left
  local width = plot:GetWidth() or 1
  local index = Stats.NearestChartIndex(series.points, x, width)
  if not index then
    return
  end
  graphs.hoverIndex = index
  local point = series.points[index]
  local height = plot:GetHeight() or 90
  local px = xFor(index, #series.points, width)
  local py = yFor(point.net, graphs.axisMin or series.min, graphs.axisMax or series.max, height)
  graphs.crosshair:ClearAllPoints()
  graphs.crosshair:SetPoint("BOTTOMLEFT", plot, "BOTTOMLEFT", px, 0)
  graphs.crosshair:SetHeight(height)
  graphs.crosshair:Show()
  local color = toneColor(Stats.ChartRange(series, index).tone)
  graphs.hoverDot:SetColorTexture(color[1], color[2], color[3], 1)
  graphs.hoverDot:ClearAllPoints()
  graphs.hoverDot:SetPoint("CENTER", plot, "BOTTOMLEFT", px, py)
  graphs.hoverDot:Show()
  paintHeader(graphs, index)
  if GameTooltip then
    if ns.Sizing and ns.Sizing.ApplyTooltip then
      ns.Sizing.ApplyTooltip(GameTooltip)
    end
    GameTooltip:SetOwner(plot, "ANCHOR_CURSOR")
    GameTooltip:SetText("Round " .. tostring(point.round or index))
    GameTooltip:AddLine(point.date ~= "" and point.date or "No date", 0.9, 0.9, 0.9)
    GameTooltip:AddLine(point.mode or "High-Low", 0.9, 0.9, 0.9)
    GameTooltip:AddLine("Result: " .. formatSigned(point.delta or 0), 1, 1, 1)
    GameTooltip:AddLine("Running total: " .. formatSigned(point.net or 0), 1, 0.82, 0.28)
    GameTooltip:Show()
  end
end

function Graphs.Refresh(panel, history, playerName, filter)
  local graphs = Graphs.Create(panel)
  graphs.history = history
  graphs.playerName = playerName
  graphs.filter = filter
  Graphs.Layout(panel)
  local series = Stats.ChartSeries(history, playerName, filter, graphs.limit)
  graphs.series = series
  local bars = Stats.ModeBars(history, playerName, filter)
  local extra = Stats.ExtraSummary(history, playerName, filter)
  paintHeader(graphs, graphs.hoverIndex)
  drawNet(graphs, series)
  drawModes(graphs, bars)
  local formatGold = Engine and Engine.FormatGold or tostring
  graphs.extra:SetText(string.format(
    "Biggest win: %sg   Biggest loss: %sg   Longest win streak: %d   Favorite: %s",
    formatGold(extra.biggestWin or 0),
    formatGold(extra.biggestLoss or 0),
    extra.longestWinStreak or 0,
    extra.favoriteLabel or "None yet"
  ))
  if ns.Fonts and ns.Fonts.Walk then
    ns.Fonts.Walk(graphs)
  end
end

return Graphs
