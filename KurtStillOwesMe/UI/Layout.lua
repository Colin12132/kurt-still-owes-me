-- Pure layout math for the dealer window.
-- No WoW UI APIs: this file can be loaded and unit-tested outside the game.

local addonName, ns = ...
ns = ns or {}

local Layout = {}
ns.Layout = Layout

Layout.DEFAULT_WIDTH = 480
Layout.DEFAULT_HEIGHT = 560
Layout.MIN_WIDTH = 440
-- Tabs sit inside the window, so the minimum height keeps room for the list.
Layout.MIN_HEIGHT = 490
-- Fallback caps used only when the screen size is unknown.
Layout.MAX_WIDTH = 720
Layout.MAX_HEIGHT = 860
Layout.SCREEN_MARGIN = 40
-- Kept for older layout callers. The Stats list no longer reserves this gap.
Layout.STATS_CHART_HEIGHT = 120
Layout.TAB_HEIGHT = 26
-- Selected tabs draw a taller highlight, so the row is taller than one tab.
Layout.TAB_SELECTED_EXTRA = 8
Layout.TAB_ROW_HEIGHT = Layout.TAB_HEIGHT + Layout.TAB_SELECTED_EXTRA
-- BasicFrameTemplateWithInset paints the gold title bar down to y = -21.
-- The tab row sits 5px under that bar, not under TitleText or the close button.
Layout.TITLE_BAR_HEIGHT = 21
Layout.TAB_TITLE_GAP = 5
Layout.TAB_TOP = Layout.TITLE_BAR_HEIGHT + Layout.TAB_TITLE_GAP
Layout.TITLE_BUTTON_SIZE = 17
Layout.TITLE_BUTTON_GAP = 3
Layout.CHANNEL_BUTTON_GAP = 6
Layout.CHANNEL_BUTTON_MIN_WIDTH = 88
Layout.MODE_BUTTON_WIDTH = 100
Layout.MODE_BUTTON_GAP = 6
Layout.BUTTON_TEXT_INSET = 24
Layout.CONTENT_INSET = 16
Layout.TAB_INSET = 12
Layout.TAB_PADDING = 16
Layout.TAB_GAP = 6
Layout.TAB_MIN_WIDTH = 56
-- Breathing room between the tab row and the content under it.
Layout.TAB_CONTENT_GAP = 10
-- Fallback offset when a window has no tab bar yet.
Layout.CONTENT_TOP = Layout.TAB_TOP + Layout.TAB_ROW_HEIGHT + Layout.TAB_CONTENT_GAP

Layout.ROW_HEIGHT = 20
Layout.LIST_PADDING = 6
Layout.SCROLLBAR_GUTTER = 22

-- Distances used by the anchored layout. Header is measured from the top of
-- the frame down to the top of the Entrants box. Bottom reserve is the space
-- kept under the list for the status line and the two button rows.
Layout.HEADER_BOTTOM = 239
Layout.FOOTER_HEIGHT = 28
Layout.BUTTON_BLOCK = 98
Layout.SIM_BUTTON_WIDTH = 90
Layout.SIM_VIEW_WIDTH = 100
Layout.SIM_BOT_BUTTON = 24
Layout.SIM_COUNT_WIDTH = 20
Layout.SIM_LABEL_WIDTH = 36
Layout.SIM_GAP = 6
Layout.LIST_GAP = 8
Layout.MIN_VISIBLE_ROWS = 5

function Layout.ListBottomReserve()
  return Layout.FOOTER_HEIGHT + Layout.LIST_GAP + Layout.BUTTON_BLOCK
end

function Layout.MinListHeight()
  return Layout.LIST_PADDING * 2 + Layout.ROW_HEIGHT * Layout.MIN_VISIBLE_ROWS
end

function Layout.EstimatedListHeight(frameHeight)
  frameHeight = tonumber(frameHeight) or 0
  return frameHeight - Layout.HEADER_BOTTOM - Layout.ListBottomReserve()
end

function Layout.VisibleRows(listHeight)
  local usable = (tonumber(listHeight) or 0) - Layout.LIST_PADDING * 2
  if usable < Layout.ROW_HEIGHT then
    return 1
  end
  return math.floor(usable / Layout.ROW_HEIGHT)
end

function Layout.NeedsScrollbar(entrantCount, visibleRows)
  return (tonumber(entrantCount) or 0) > (tonumber(visibleRows) or 0)
end

function Layout.HasRoomForStatusAndButtons(frameHeight)
  return Layout.EstimatedListHeight(frameHeight) >= Layout.MinListHeight()
end

local function clampNumber(value, minValue, maxValue, fallback)
  value = tonumber(value)
  if not value then
    return fallback
  end
  if value < minValue then
    return minValue
  end
  if value > maxValue then
    return maxValue
  end
  return math.floor(value + 0.5)
end

function Layout.MaxSizeForScreen(screenWidth, screenHeight, scale)
  scale = tonumber(scale) or 1
  if scale <= 0 then
    scale = 1
  end
  local maxWidth = Layout.MAX_WIDTH
  local maxHeight = Layout.MAX_HEIGHT
  if type(screenWidth) == "number" and screenWidth > 0 then
    maxWidth = math.max(Layout.MIN_WIDTH, math.floor((screenWidth / scale) - Layout.SCREEN_MARGIN + 0.5))
  end
  if type(screenHeight) == "number" and screenHeight > 0 then
    maxHeight = math.max(Layout.MIN_HEIGHT, math.floor((screenHeight / scale) - Layout.SCREEN_MARGIN + 0.5))
  end
  return maxWidth, maxHeight
end

function Layout.ClampSize(width, height, maxWidth, maxHeight)
  maxWidth = math.max(Layout.MIN_WIDTH, tonumber(maxWidth) or Layout.MAX_WIDTH)
  maxHeight = math.max(Layout.MIN_HEIGHT, tonumber(maxHeight) or Layout.MAX_HEIGHT)
  local clampedWidth = clampNumber(width, Layout.MIN_WIDTH, maxWidth, Layout.DEFAULT_WIDTH)
  local clampedHeight = clampNumber(height, Layout.MIN_HEIGHT, maxHeight, Layout.DEFAULT_HEIGHT)
  return clampedWidth, clampedHeight
end

local function columnMin(column)
  return tonumber(column.minWidth) or tonumber(column.width) or 24
end

function Layout.ScaleColumns(columns, availableWidth)
  columns = columns or {}
  availableWidth = tonumber(availableWidth) or 0
  local scaled = {}
  local preferredTotal, minTotal = 0, 0
  for i = 1, #columns do
    preferredTotal = preferredTotal + (tonumber(columns[i].width) or 0)
    minTotal = minTotal + columnMin(columns[i])
  end
  if #columns == 0 then
    return scaled
  end
  if availableWidth <= 0 or preferredTotal <= 0 then
    for i = 1, #columns do
      scaled[i] = {
        key = columns[i].key,
        label = columns[i].label,
        width = columns[i].width,
        minWidth = columnMin(columns[i]),
        align = columns[i].align,
      }
    end
    return scaled
  end

  local used = 0
  if availableWidth >= preferredTotal then
    for i = 1, #columns do
      local width = math.floor(((tonumber(columns[i].width) or 0) / preferredTotal) * availableWidth)
      if i == #columns then
        width = math.max(columnMin(columns[i]), availableWidth - used)
      end
      scaled[i] = {
        key = columns[i].key,
        label = columns[i].label,
        width = width,
        minWidth = columnMin(columns[i]),
        align = columns[i].align,
      }
      used = used + width
    end
    return scaled
  end

  local floorTotal = math.min(minTotal, availableWidth)
  local extra = math.max(0, availableWidth - floorTotal)
  local growTotal = math.max(0, preferredTotal - minTotal)
  for i = 1, #columns do
    local minWidth = columnMin(columns[i])
    if minTotal > availableWidth then
      minWidth = math.max(16, math.floor((minWidth / minTotal) * availableWidth))
    end
    local grow = math.max(0, (tonumber(columns[i].width) or 0) - columnMin(columns[i]))
    local width = minWidth
    if growTotal > 0 and extra > 0 then
      width = minWidth + math.floor((grow / growTotal) * extra)
    end
    if i == #columns then
      width = math.max(minWidth, availableWidth - used)
    end
    scaled[i] = {
      key = columns[i].key,
      label = columns[i].label,
      width = width,
      minWidth = columnMin(columns[i]),
      align = columns[i].align,
    }
    used = used + width
  end
  return scaled
end

function Layout.DisplayDate(stamp, columnWidth)
  stamp = tostring(stamp or "")
  if (tonumber(columnWidth) or 0) >= 108 or stamp == "" then
    return stamp
  end
  local year, month, day, clock = stamp:match("^(%d%d%d%d)%-(%d%d)%-(%d%d)%s+(.+)$")
  if year then
    return month .. "-" .. day .. " " .. clock
  end
  return stamp
end

function Layout.DisplayRoll(amount, columnWidth)
  amount = tonumber(amount) or 0
  local full = tostring(amount)
  if (tonumber(columnWidth) or 0) >= 56 or amount < 10000 then
    return full
  end
  if amount >= 1000000 and amount % 100000 == 0 then
    local millions = amount / 1000000
    if millions == math.floor(millions) then
      return tostring(millions) .. "M"
    end
    return string.format("%.1fM", millions)
  end
  if amount >= 1000 and amount % 1000 == 0 then
    return tostring(amount / 1000) .. "k"
  end
  return full
end

function Layout.StatusText(entry)
  if not entry then
    return ""
  end
  if entry.status == "waiting" then
    return "waiting"
  end
  if entry.status == "tie_waiting" then
    return "tie-break"
  end
  if entry.status == "tie_rolled" and entry.tieRoll then
    return "tie " .. tostring(entry.tieRoll)
  end
  if entry.roll then
    return tostring(entry.roll)
  end
  return "in"
end

function Layout.StatusColor(status)
  if status == "rolled" or status == "tie_rolled" then
    return 0.45, 0.95, 0.55
  end
  if status == "waiting" or status == "tie_waiting" then
    return 1.00, 0.82, 0.25
  end
  return 0.85, 0.85, 0.85
end

Layout.WAGER_MAX_LETTERS = 7
Layout.MAX_WAGER = 1000000

function Layout.WagerBoxLocked(state)
  return state ~= "IDLE" and state ~= "COMPLETE" and state ~= nil
end

function Layout.RoundOptionLocked(state)
  return Layout.WagerBoxLocked(state)
end

function Layout.AmountBoxLabel(forFun)
  if forFun then
    return "Roll to"
  end
  return "Wager"
end

function Layout.AmountBoxSuffix(forFun)
  if forFun then
    return "max"
  end
  return "gold"
end

function Layout.Plural(count, singular, plural)
  count = tonumber(count) or 0
  if count == 1 then
    return singular
  end
  return plural or (singular .. "s")
end

function Layout.CountText(count, singular, plural)
  count = tonumber(count) or 0
  return tostring(count) .. " " .. Layout.Plural(count, singular, plural)
end

function Layout.FooterText(snapshot, entrantCount, dealerName)
  snapshot = snapshot or {}
  dealerName = dealerName or "Kurt"
  local result = snapshot.result
  if snapshot.state == "COMPLETE" and result then
    if result.practice then
      if result.forFun then
        return "Solo For Fun practice. No gold, no debt."
      end
      return "Solo practice round. No debt recorded."
    end
    if result.forFun then
      if result.push then
        return "For Fun push — bragging rights stay put."
      end
      return (result.winner or "?") .. " wins bragging rights."
    end
    if result.push then
      return "Push — nobody owes gold."
    end
    return string.format(
      "%s owes %s %sg",
      result.loser or "?",
      result.winner or "?",
      tostring(result.payout or 0)
    )
  end
  if snapshot.state == "TIEBREAKER" then
    return "Tie-breaker in progress. Only tied players roll."
  end
  if snapshot.state == "ROLLING" then
    local pending = #(snapshot.pending or {})
    local verb = pending == 1 and "needs" or "need"
    return Layout.CountText(pending, "player") .. " still " .. verb .. " to roll."
  end
  if snapshot.state == "ACCEPTING_ENTRIES" then
    local prefix = snapshot.forFun and "For Fun. " or ""
    local count = tonumber(entrantCount) or 0
    local verb = count == 1 and "has" or "have"
    return prefix .. Layout.CountText(count, "player") .. " " .. verb .. " entered. Type 1 in " .. (snapshot.channel or "chat") .. " to join."
  end
  if snapshot.forFun then
    return dealerName .. " is ready to deal a For Fun round."
  end
  return dealerName .. " is ready to deal."
end

function Layout.NextWagerBoxText(opts)
  opts = opts or {}
  local defaultText = tostring(opts.defaultWager or 1000000)
  if opts.locked then
    return tostring(opts.roundWager or defaultText)
  end
  if opts.hasFocus then
    return opts.currentText or ""
  end
  local current = opts.currentText or ""
  if current == "" or current == tostring(opts.syncedDefault or "") then
    return defaultText
  end
  return current
end

Layout.POPUP_MIN_ROWS = 3
Layout.POPUP_MAX_ROWS = 12
Layout.POPUP_ROLL_WIDTH = 78
Layout.POPUP_NAME_CHARS = 28
Layout.POPUP_CHROME_HEIGHT = 118
Layout.POPUP_BUTTON_ROW = 52

function Layout.ClampTextSize(value)
  value = tonumber(value) or 1
  if value < 0.8 then
    return 0.8
  end
  if value > 1.5 then
    return 1.5
  end
  return value
end

function Layout.ClampUIScale(value)
  value = tonumber(value) or 1
  if value < 0.75 then
    return 0.75
  end
  if value > 2 then
    return 2
  end
  return value
end

function Layout.Scaled(base, textSize)
  base = tonumber(base) or 0
  return math.max(1, math.floor(base * Layout.ClampTextSize(textSize) + 0.5))
end

function Layout.RowHeight(textSize)
  return Layout.Scaled(Layout.ROW_HEIGHT, textSize)
end

function Layout.PopupMinSize(textSize)
  textSize = Layout.ClampTextSize(textSize)
  local width = Layout.Scaled(24 + Layout.POPUP_NAME_CHARS * 7 + Layout.POPUP_ROLL_WIDTH + 28, textSize)
  local height = Layout.Scaled(Layout.POPUP_CHROME_HEIGHT, textSize) + Layout.RowHeight(textSize) * Layout.POPUP_MIN_ROWS
  return width, height
end

function Layout.PopupContentSize(rowCount, textSize)
  rowCount = math.max(Layout.POPUP_MIN_ROWS, tonumber(rowCount) or 0)
  local visible = math.min(rowCount, Layout.POPUP_MAX_ROWS)
  local width = Layout.PopupMinSize(textSize)
  local height = Layout.Scaled(Layout.POPUP_CHROME_HEIGHT, textSize) + Layout.RowHeight(textSize) * visible
  return width, height
end

function Layout.PopupMaxSize(screenWidth, screenHeight, scale)
  scale = Layout.ClampUIScale(scale)
  screenWidth = tonumber(screenWidth) or 1280
  screenHeight = tonumber(screenHeight) or 720
  local width = math.floor((screenWidth / scale) * 0.5)
  local height = math.floor((screenHeight / scale) * 0.5)
  local minWidth, minHeight = Layout.PopupMinSize(1)
  return math.max(minWidth, width), math.max(minHeight, height)
end

function Layout.ClampPopupSize(width, height, textSize, screenWidth, screenHeight, scale)
  local minWidth, minHeight = Layout.PopupMinSize(textSize)
  local maxWidth, maxHeight = Layout.PopupMaxSize(screenWidth, screenHeight, scale)
  if maxWidth < minWidth then
    maxWidth = minWidth
  end
  if maxHeight < minHeight then
    maxHeight = minHeight
  end
  width = tonumber(width) or minWidth
  height = tonumber(height) or minHeight
  if width < minWidth then
    width = minWidth
  end
  if height < minHeight then
    height = minHeight
  end
  if width > maxWidth then
    width = maxWidth
  end
  if height > maxHeight then
    height = maxHeight
  end
  return math.floor(width + 0.5), math.floor(height + 0.5)
end

function Layout.TabBarTopOffset()
  return (Layout.TITLE_BAR_HEIGHT or 21) + (Layout.TAB_TITLE_GAP or 5)
end

-- Tab anchors are relative to the title bar, never to window height.
function Layout.TabBarAnchor(frameHeight)
  return {
    point = "TOPLEFT",
    relativePoint = "BOTTOMLEFT",
    x = Layout.TAB_INSET,
    y = -(Layout.TAB_TITLE_GAP or 5),
    titleBarHeight = Layout.TITLE_BAR_HEIGHT or 21,
    usesWindowHeight = false,
    frameHeight = nil,
  }
end

function Layout.SameTabAnchor(beforeHeight, afterHeight)
  local before = Layout.TabBarAnchor(beforeHeight)
  local after = Layout.TabBarAnchor(afterHeight)
  return before.point == after.point
    and before.relativePoint == after.relativePoint
    and before.x == after.x
    and before.y == after.y
    and before.titleBarHeight == after.titleBarHeight
    and before.usesWindowHeight == false
    and after.usesWindowHeight == false
end

function Layout.ContentWidth(frameWidth, inset)
  frameWidth = tonumber(frameWidth) or Layout.DEFAULT_WIDTH
  inset = tonumber(inset) or Layout.CONTENT_INSET
  return math.max(0, frameWidth - inset * 2)
end

function Layout.ChannelButtonWidth(frameWidth, count, gap, inset)
  count = tonumber(count) or 4
  gap = tonumber(gap) or Layout.CHANNEL_BUTTON_GAP
  local available = Layout.ContentWidth(frameWidth, inset)
  if count < 1 then
    return Layout.CHANNEL_BUTTON_MIN_WIDTH
  end
  local width = math.floor((available - gap * (count - 1)) / count)
  if width < Layout.CHANNEL_BUTTON_MIN_WIDTH then
    return Layout.CHANNEL_BUTTON_MIN_WIDTH
  end
  return width
end

function Layout.FlavorLabelMaxWidth(frameWidth, inset)
  local available = Layout.ContentWidth(frameWidth, inset)
  local reserved = 26 + 10 + Layout.MODE_BUTTON_WIDTH * 2 + Layout.MODE_BUTTON_GAP
  return math.max(72, available - reserved)
end

function Layout.ModeRowWidth(frameWidth, flavorWidth, inset)
  flavorWidth = tonumber(flavorWidth) or 0
  return 26 + 2 + flavorWidth + 10 + Layout.MODE_BUTTON_WIDTH * 2 + Layout.MODE_BUTTON_GAP
end

function Layout.ModeRowFits(frameWidth, flavorWidth, inset)
  return Layout.ModeRowWidth(frameWidth, flavorWidth, inset) <= Layout.ContentWidth(frameWidth, inset) + 8
end

function Layout.SimLabelWidth(textSize)
  return Layout.Scaled(Layout.SIM_LABEL_WIDTH, textSize)
end

function Layout.SimCountWidth(textSize)
  return Layout.Scaled(Layout.SIM_COUNT_WIDTH, textSize)
end

-- Simulate, view, Bots label, and the - count + spinner on one row.
function Layout.SimRowWidth(textSize)
  local gap = Layout.SIM_GAP
  return Layout.SIM_BUTTON_WIDTH
    + gap
    + Layout.SIM_VIEW_WIDTH
    + gap
    + Layout.SimLabelWidth(textSize)
    + 4
    + Layout.SIM_BOT_BUTTON
    + 4
    + Layout.SimCountWidth(textSize)
    + 4
    + Layout.SIM_BOT_BUTTON
end

function Layout.SimRowFits(frameWidth, textSize)
  frameWidth = tonumber(frameWidth) or Layout.DEFAULT_WIDTH
  local available = frameWidth - (Layout.CONTENT_INSET * 2)
  return Layout.SimRowWidth(textSize) <= available
end

function Layout.ButtonTextWidth(buttonWidth)
  buttonWidth = tonumber(buttonWidth) or 0
  return math.max(8, buttonWidth - (Layout.BUTTON_TEXT_INSET or 24))
end

function Layout.TabButtonWidth(textWidth, padding, minWidth)
  textWidth = tonumber(textWidth) or 0
  padding = tonumber(padding) or Layout.TAB_PADDING
  minWidth = tonumber(minWidth) or Layout.TAB_MIN_WIDTH
  local width = math.floor(textWidth + padding + 0.5)
  if width < minWidth then
    return minWidth
  end
  return width
end

function Layout.TabsTotalWidth(widths, gap)
  widths = widths or {}
  gap = tonumber(gap) or Layout.TAB_GAP
  local total = 0
  for i = 1, #widths do
    total = total + (tonumber(widths[i]) or 0)
    if i > 1 then
      total = total + gap
    end
  end
  return total
end

function Layout.TabsFit(frameWidth, widths, gap, inset)
  frameWidth = tonumber(frameWidth) or 0
  inset = tonumber(inset) or Layout.TAB_INSET
  return Layout.TabsTotalWidth(widths, gap) <= (frameWidth - inset * 2)
end

function Layout.NormalizeRole(role)
  if role == "gambler" then
    return "gambler"
  end
  return "dealer"
end

function Layout.TabOrder(role)
  if Layout.NormalizeRole(role) == "gambler" then
    return { "gambler", "stats", "kurtlist", "dealer" }
  end
  return { "dealer", "stats", "kurtlist", "gambler" }
end

function Layout.MainTab(role)
  return Layout.TabOrder(role)[1]
end

function Layout.NormalizeTab(tab)
  if tab == "stats" or tab == "kurtlist" or tab == "gambler" then
    return tab
  end
  return "dealer"
end

function Layout.StatsListHeight(frameHeight)
  frameHeight = tonumber(frameHeight) or 0
  -- Content below the tabs, summary, view buttons, column headers,
  -- and the bottom action row. The list runs down to those buttons.
  return frameHeight - Layout.CONTENT_TOP - 110 - 36
end

function Layout.EntrantRows(entrants)
  local rows = {}
  entrants = entrants or {}
  for i = 1, #entrants do
    local entry = entrants[i]
    local r, g, b = Layout.StatusColor(entry.status)
    local shown = entry.name
    if ns.Controller and ns.Controller.DisplayPlayerName then
      shown = ns.Controller.DisplayPlayerName(entry.name)
    end
    rows[i] = {
      name = shown,
      entrantName = entry.name,
      statusText = Layout.StatusText(entry),
      r = r,
      g = g,
      b = b,
    }
  end
  return rows
end

return Layout
