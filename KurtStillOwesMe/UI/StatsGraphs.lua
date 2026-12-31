-- Texture graphs for the Stats tab. No external chart libraries.

local addonName, ns = ...
ns = ns or {}

local Stats = ns.Stats
local Layout = ns.Layout
local Database = ns.Database
local Engine = ns.Engine

local Graphs = {}
ns.StatsGraphs = Graphs

local function clearTextures(holder)
  holder.bits = holder.bits or {}
  for i = 1, #holder.bits do
    holder.bits[i]:Hide()
  end
end

local function bit(holder, index)
  holder.bits = holder.bits or {}
  local texture = holder.bits[index]
  if not texture then
    texture = holder:CreateTexture(nil, "ARTWORK")
    texture:SetColorTexture(0.35, 0.82, 0.48, 0.95)
    holder.bits[index] = texture
  end
  texture:Show()
  return texture
end

function Graphs.Create(panel)
  if panel.graphs then
    return panel.graphs
  end
  local graphs = CreateFrame("Frame", nil, panel)
  graphs:SetPoint("TOPLEFT", panel, "TOPLEFT", 0, -58)
  graphs:SetPoint("RIGHT", panel, "RIGHT", 0, 0)
  graphs:SetHeight(132)
  panel.graphs = graphs

  graphs.netLabel = graphs:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  graphs.netLabel:SetPoint("TOPLEFT", 0, 0)
  graphs.netLabel:SetText("Cumulative net gold")

  graphs.rangeButton = CreateFrame("Button", nil, graphs, "UIPanelButtonTemplate")
  graphs.rangeButton:SetSize(70, 18)
  graphs.rangeButton:SetPoint("LEFT", graphs.netLabel, "RIGHT", 8, 0)
  graphs.rangeButton:SetText("Last 20")
  graphs.limit = 20
  graphs.rangeButton:SetScript("OnClick", function()
    graphs.limit = graphs.limit == 20 and 0 or 20
    graphs.rangeButton:SetText(graphs.limit == 20 and "Last 20" or "All")
    if panel.hostFrame then
      ns.StatsTab.Refresh(panel.hostFrame)
    end
  end)

  graphs.netPlot = CreateFrame("Frame", nil, graphs)
  graphs.netPlot:SetPoint("TOPLEFT", 0, -18)
  graphs.netPlot:SetSize(220, 70)
  graphs.netEmpty = graphs.netPlot:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  graphs.netEmpty:SetPoint("CENTER")
  graphs.netEmpty:SetText("No rounds yet")

  graphs.minLabel = graphs:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  graphs.minLabel:SetPoint("TOPLEFT", graphs.netPlot, "BOTTOMLEFT", 0, -2)
  graphs.maxLabel = graphs:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  graphs.maxLabel:SetPoint("TOPRIGHT", graphs.netPlot, "BOTTOMRIGHT", 0, -2)

  graphs.modePlot = CreateFrame("Frame", nil, graphs)
  graphs.modePlot:SetPoint("TOPLEFT", graphs.netPlot, "TOPRIGHT", 16, 0)
  graphs.modePlot:SetSize(200, 70)
  graphs.modeEmpty = graphs.modePlot:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  graphs.modeEmpty:SetPoint("CENTER")
  graphs.modeEmpty:SetText("No rounds yet")

  graphs.extra = graphs:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  graphs.extra:SetPoint("TOPLEFT", graphs.netPlot, "BOTTOMLEFT", 0, -16)
  graphs.extra:SetPoint("RIGHT", graphs, "RIGHT", 0, 0)
  graphs.extra:SetJustifyH("LEFT")
  return graphs
end

function Graphs.Layout(panel)
  local graphs = panel and panel.graphs
  if not graphs then
    return
  end
  local width = panel:GetWidth() or 400
  local plotWidth = math.max(140, math.floor((width - 24) / 2))
  graphs.netPlot:SetWidth(plotWidth)
  graphs.modePlot:SetWidth(plotWidth)
end

local function drawNet(graphs, series)
  clearTextures(graphs.netPlot)
  graphs.netEmpty:SetShown(series.empty)
  graphs.minLabel:SetText(tostring(series.min or 0) .. "g")
  graphs.maxLabel:SetText(tostring(series.max or 0) .. "g")
  if series.empty then
    return
  end
  local width = graphs.netPlot:GetWidth() or 200
  local height = graphs.netPlot:GetHeight() or 70
  local span = math.max(1, (series.max or 0) - (series.min or 0))
  local count = #series.points
  for i = 1, count do
    local point = series.points[i]
    local x = count == 1 and width / 2 or ((i - 1) / (count - 1)) * (width - 4)
    local y = ((point.net - series.min) / span) * (height - 6)
    local mark = bit(graphs.netPlot, i)
    mark:SetSize(4, 4)
    mark:ClearAllPoints()
    mark:SetPoint("BOTTOMLEFT", graphs.netPlot, "BOTTOMLEFT", x, y)
    if i > 1 then
      local prev = series.points[i - 1]
      local px = ((i - 2) / (count - 1)) * (width - 4)
      local py = ((prev.net - series.min) / span) * (height - 6)
      local line = bit(graphs.netPlot, count + i)
      line:SetColorTexture(0.85, 0.72, 0.28, 0.9)
      line:SetSize(math.max(2, math.abs(x - px)), 2)
      line:ClearAllPoints()
      line:SetPoint("BOTTOMLEFT", graphs.netPlot, "BOTTOMLEFT", math.min(px, x), math.min(py, y))
    end
  end
end

local function drawModes(graphs, bars)
  clearTextures(graphs.modePlot)
  graphs.modeEmpty:SetShown(bars.empty)
  if bars.empty then
    return
  end
  local width = graphs.modePlot:GetWidth() or 200
  local height = graphs.modePlot:GetHeight() or 70
  local group = width / #bars.modes
  local maxValue = math.max(1, bars.max or 1)
  local index = 0
  for i = 1, #bars.modes do
    local mode = bars.modes[i]
    local winH = (mode.wins / maxValue) * (height - 16)
    local lossH = (mode.losses / maxValue) * (height - 16)
    index = index + 1
    local win = bit(graphs.modePlot, index)
    win:SetColorTexture(0.35, 0.82, 0.48, 0.95)
    win:SetSize(math.max(6, group / 3), math.max(1, winH))
    win:ClearAllPoints()
    win:SetPoint("BOTTOMLEFT", graphs.modePlot, "BOTTOMLEFT", (i - 1) * group + 4, 12)
    index = index + 1
    local loss = bit(graphs.modePlot, index)
    loss:SetColorTexture(0.85, 0.32, 0.28, 0.95)
    loss:SetSize(math.max(6, group / 3), math.max(1, lossH))
    loss:ClearAllPoints()
    loss:SetPoint("BOTTOMLEFT", graphs.modePlot, "BOTTOMLEFT", (i - 1) * group + group / 3 + 6, 12)
  end
end

function Graphs.Refresh(panel, history, playerName, filter)
  local graphs = Graphs.Create(panel)
  Graphs.Layout(panel)
  local series = Stats.ChartSeries(history, playerName, filter, graphs.limit)
  local bars = Stats.ModeBars(history, playerName, filter)
  local extra = Stats.ExtraSummary(history, playerName, filter)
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
end

return Graphs
