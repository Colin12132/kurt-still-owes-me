-- Pure stats aggregation for Kurt Still Owes Me.
-- No WoW UI APIs: this file can be loaded and unit-tested outside the game.
--
-- Older saves only have net gold in allTime and For Fun win/loss counts.
-- Migration keeps those values and fills wins, losses, games, biggest
-- results, and round history as new rounds finish.

local Stats = {}

Stats.HISTORY_LIMIT = 100
Stats.DEFAULT_TAB = "dealer"
Stats.DEFAULT_FILTER = "all"
Stats.FILTERS = {
  { value = "all", label = "All" },
  { value = "highlow", label = "High-Low" },
  { value = "fun", label = "For Fun" },
  { value = "deathroll", label = "Deathroll" },
  { value = "practice", label = "Practice" },
}
Stats.TABS = {
  dealer = true,
  stats = true,
  kurtlist = true,
  gambler = true,
}

local function ensureTable(value)
  if type(value) ~= "table" then
    return {}
  end
  return value
end

local function num(value)
  return tonumber(value) or 0
end

function Stats.NormalizeTab(tab)
  if Stats.TABS[tab] then
    return tab
  end
  return Stats.DEFAULT_TAB
end

function Stats.NormalizeFilter(filter)
  filter = string.lower(tostring(filter or ""))
  for i = 1, #Stats.FILTERS do
    if Stats.FILTERS[i].value == filter then
      return filter
    end
  end
  return Stats.DEFAULT_FILTER
end

function Stats.FilterLabel(filter)
  filter = Stats.NormalizeFilter(filter)
  for i = 1, #Stats.FILTERS do
    if Stats.FILTERS[i].value == filter then
      return Stats.FILTERS[i].label
    end
  end
  return "All"
end

function Stats.GameType(entry)
  entry = entry or {}
  if entry.practice then
    return "practice"
  end
  if entry.deathroll then
    return "deathroll"
  end
  if entry.forFun then
    return "fun"
  end
  return "highlow"
end

function Stats.MatchesFilter(entry, filter)
  filter = Stats.NormalizeFilter(filter)
  if filter == "all" then
    return true
  end
  return Stats.GameType(entry) == filter
end

function Stats.FilterHistory(history, filter)
  local rows = {}
  history = history or {}
  for i = 1, #history do
    if Stats.MatchesFilter(history[i], filter) then
      rows[#rows + 1] = history[i]
    end
  end
  return rows
end

function Stats.EmptyPlayer(name)
  return {
    name = name,
    net = 0,
    wins = 0,
    losses = 0,
    games = 0,
    biggestWin = 0,
    biggestLoss = 0,
    funWins = 0,
    funLosses = 0,
    funGames = 0,
    deathWins = 0,
    deathLosses = 0,
    legacy = false,
  }
end

function Stats.EnsurePlayer(players, name)
  players = ensureTable(players)
  if type(name) ~= "string" or name == "" then
    return nil
  end
  local row = players[name]
  if type(row) ~= "table" then
    row = Stats.EmptyPlayer(name)
    players[name] = row
  end
  row.name = name
  row.net = num(row.net)
  row.wins = num(row.wins)
  row.losses = num(row.losses)
  row.games = num(row.games)
  row.biggestWin = num(row.biggestWin)
  row.biggestLoss = num(row.biggestLoss)
  row.funWins = num(row.funWins)
  row.funLosses = num(row.funLosses)
  row.funGames = num(row.funGames)
  row.deathWins = num(row.deathWins)
  row.deathLosses = num(row.deathLosses)
  row.legacy = row.legacy and true or false
  return row
end

function Stats.Migrate(db)
  db = ensureTable(db)
  db.allTime = ensureTable(db.allTime)
  db.funAllTime = ensureTable(db.funAllTime)
  db.players = ensureTable(db.players)
  db.history = ensureTable(db.history)

  for name, net in pairs(db.allTime) do
    local row = Stats.EnsurePlayer(db.players, name)
    if row then
      row.net = num(net)
      if row.games == 0 and row.wins == 0 and row.losses == 0 then
        row.legacy = true
      end
    end
  end

  for name, fun in pairs(db.funAllTime) do
    local row = Stats.EnsurePlayer(db.players, name)
    if row and type(fun) == "table" then
      row.funWins = num(fun.wins)
      row.funLosses = num(fun.losses)
      if row.funGames == 0 then
        row.funGames = row.funWins + row.funLosses
      end
    end
  end

  for i = 1, #db.history do
    Stats.MigrateHistoryEntry(db.history[i])
  end

  if #db.history > Stats.HISTORY_LIMIT then
    local trimmed = {}
    local start = #db.history - Stats.HISTORY_LIMIT + 1
    for i = start, #db.history do
      trimmed[#trimmed + 1] = db.history[i]
    end
    db.history = trimmed
  end

  return db
end

function Stats.FormatStamp(timestamp)
  timestamp = tonumber(timestamp)
  if not timestamp then
    return ""
  end
  if os and os.date then
    return os.date("%Y-%m-%d %H:%M", timestamp)
  end
  return tostring(timestamp)
end

function Stats.FormatStampIso(timestamp)
  timestamp = tonumber(timestamp)
  if not timestamp then
    return ""
  end
  if os and os.date then
    return os.date("%Y-%m-%d %H:%M:%S", timestamp)
  end
  return tostring(timestamp)
end

local function copyNames(list)
  local names = {}
  if type(list) ~= "table" then
    return names
  end
  for i = 1, #list do
    if type(list[i]) == "string" and list[i] ~= "" then
      names[#names + 1] = list[i]
    end
  end
  return names
end

function Stats.HistoryEntry(result, stamp)
  result = result or {}
  stamp = stamp or {}
  local kind = "gold"
  if result.practice then
    kind = "practice"
  elseif result.deathroll and result.forFun then
    kind = "fun-deathroll"
  elseif result.deathroll then
    kind = "deathroll"
  elseif result.forFun then
    kind = "fun"
  elseif result.push then
    kind = "push"
  end
  local amount = num(result.payout)
  if result.practice or result.push or result.forFun then
    amount = 0
  end
  local entry = {
    time = stamp.time,
    date = stamp.date or Stats.FormatStamp(stamp.time),
    kind = kind,
    forFun = result.forFun and true or false,
    deathroll = result.deathroll and true or false,
    practice = result.practice and true or false,
    push = result.push and true or false,
    wager = num(result.wager),
    winner = result.winner,
    loser = result.loser,
    player = result.player,
    amount = amount,
    high = result.high,
    low = result.low,
    entrants = copyNames(result.entrants),
  }
  if #entry.entrants == 0 then
    if entry.winner then
      entry.entrants[#entry.entrants + 1] = entry.winner
    end
    if entry.loser and entry.loser ~= entry.winner then
      entry.entrants[#entry.entrants + 1] = entry.loser
    end
    if entry.player and entry.player ~= entry.winner and entry.player ~= entry.loser then
      entry.entrants[#entry.entrants + 1] = entry.player
    end
  end
  entry.gameType = Stats.GameType(entry)
  return entry
end

function Stats.MigrateHistoryEntry(entry)
  if type(entry) ~= "table" then
    return entry
  end
  if entry.practice == nil and entry.kind == "practice" then
    entry.practice = true
  end
  if entry.forFun == nil and (entry.kind == "fun" or entry.kind == "fun-deathroll") then
    entry.forFun = true
  end
  if entry.deathroll == nil and (entry.kind == "deathroll" or entry.kind == "fun-deathroll") then
    entry.deathroll = true
  end
  if entry.push == nil and entry.kind == "push" then
    entry.push = true
  end
  entry.practice = entry.practice and true or false
  entry.forFun = entry.forFun and true or false
  entry.deathroll = entry.deathroll and true or false
  entry.push = entry.push and true or false
  if type(entry.entrants) ~= "table" then
    entry.entrants = {}
    if entry.winner then
      entry.entrants[#entry.entrants + 1] = entry.winner
    end
    if entry.loser and entry.loser ~= entry.winner then
      entry.entrants[#entry.entrants + 1] = entry.loser
    end
    if entry.player and entry.player ~= entry.winner and entry.player ~= entry.loser then
      entry.entrants[#entry.entrants + 1] = entry.player
    end
  end
  entry.gameType = Stats.GameType(entry)
  return entry
end

function Stats.AppendHistory(history, entry)
  history = ensureTable(history)
  history[#history + 1] = entry
  while #history > Stats.HISTORY_LIMIT do
    table.remove(history, 1)
  end
  return history
end

local function applyGoldPlayer(players, name, delta, won)
  local row = Stats.EnsurePlayer(players, name)
  if not row then
    return
  end
  row.legacy = false
  row.games = row.games + 1
  row.net = row.net + delta
  if won then
    row.wins = row.wins + 1
    if delta > row.biggestWin then
      row.biggestWin = delta
    end
  else
    row.losses = row.losses + 1
    local lost = -delta
    if lost > row.biggestLoss then
      row.biggestLoss = lost
    end
  end
end

local function applyFunPlayer(players, name, won)
  local row = Stats.EnsurePlayer(players, name)
  if not row then
    return
  end
  row.funGames = row.funGames + 1
  if won then
    row.funWins = row.funWins + 1
  else
    row.funLosses = row.funLosses + 1
  end
end

local function applyDeathPlayer(players, name, won)
  local row = Stats.EnsurePlayer(players, name)
  if not row then
    return
  end
  if won then
    row.deathWins = row.deathWins + 1
  else
    row.deathLosses = row.deathLosses + 1
  end
end

function Stats.ApplyResult(players, result)
  players = ensureTable(players)
  if not result or result.practice or result.push or not result.winner or not result.loser then
    return players
  end

  if result.deathroll then
    applyDeathPlayer(players, result.winner, true)
    applyDeathPlayer(players, result.loser, false)
  end

  if result.forFun then
    applyFunPlayer(players, result.winner, true)
    applyFunPlayer(players, result.loser, false)
    return players
  end

  local payout = num(result.payout)
  if payout <= 0 then
    return players
  end
  applyGoldPlayer(players, result.winner, payout, true)
  applyGoldPlayer(players, result.loser, -payout, false)
  return players
end

function Stats.PlayerRows(players, allTime, funAllTime)
  players = ensureTable(players)
  allTime = ensureTable(allTime)
  funAllTime = ensureTable(funAllTime)
  local seen = {}
  local rows = {}

  local function add(name)
    if seen[name] or type(name) ~= "string" or name == "" then
      return
    end
    seen[name] = true
    local stored = players[name]
    local row = Stats.EmptyPlayer(name)
    if type(stored) == "table" then
      row.net = num(stored.net)
      row.wins = num(stored.wins)
      row.losses = num(stored.losses)
      row.games = num(stored.games)
      row.biggestWin = num(stored.biggestWin)
      row.biggestLoss = num(stored.biggestLoss)
      row.funWins = num(stored.funWins)
      row.funLosses = num(stored.funLosses)
      row.funGames = num(stored.funGames)
      row.deathWins = num(stored.deathWins)
      row.deathLosses = num(stored.deathLosses)
      row.legacy = stored.legacy and true or false
    end
    if allTime[name] ~= nil then
      row.net = num(allTime[name])
    end
    local fun = funAllTime[name]
    if type(fun) == "table" then
      row.funWins = num(fun.wins)
      row.funLosses = num(fun.losses)
      if row.funGames == 0 then
        row.funGames = row.funWins + row.funLosses
      end
    end
    rows[#rows + 1] = row
  end

  for name in pairs(players) do
    add(name)
  end
  for name in pairs(allTime) do
    add(name)
  end
  for name in pairs(funAllTime) do
    add(name)
  end
  return rows
end

local function compareValues(a, b, descending)
  if a == b then
    return nil
  end
  if descending then
    return a > b
  end
  return a < b
end

function Stats.SortRows(rows, key, descending)
  rows = rows or {}
  key = key or "net"
  descending = descending and true or false
  table.sort(rows, function(a, b)
    local left = a[key]
    local right = b[key]
    if key == "name" then
      left = string.lower(tostring(a.name or ""))
      right = string.lower(tostring(b.name or ""))
      if left == right then
        return false
      end
      if descending then
        return left > right
      end
      return left < right
    end
    left = num(left)
    right = num(right)
    local ordered = compareValues(left, right, descending)
    if ordered ~= nil then
      return ordered
    end
    return string.lower(tostring(a.name or "")) < string.lower(tostring(b.name or ""))
  end)
  return rows
end

function Stats.SortHistory(history, key, descending)
  local rows = {}
  history = history or {}
  for i = 1, #history do
    rows[i] = history[i]
  end
  key = key or "time"
  descending = descending ~= false
  table.sort(rows, function(a, b)
    local left = a[key]
    local right = b[key]
    if key == "kind" or key == "gameType" or key == "type" then
      left = string.lower(Stats.HistoryLabel(a))
      right = string.lower(Stats.HistoryLabel(b))
      if left == right then
        return num(a.time) > num(b.time)
      end
      if descending then
        return left > right
      end
      return left < right
    end
    if key == "date" or key == "winner" or key == "loser" or key == "player" then
      left = string.lower(tostring(left or a.player or ""))
      right = string.lower(tostring(right or b.player or ""))
      if left == right then
        return num(a.time) > num(b.time)
      end
      if descending then
        return left > right
      end
      return left < right
    end
    left = num(left)
    right = num(right)
    local ordered = compareValues(left, right, descending)
    if ordered ~= nil then
      return ordered
    end
    return num(a.time) > num(b.time)
  end)
  return rows
end

function Stats.AggregateHistory(history, filter)
  local players = {}
  history = Stats.FilterHistory(history, filter)
  for i = 1, #history do
    local entry = history[i]
    Stats.MigrateHistoryEntry(entry)
    if entry.practice then
      local name = entry.player or entry.winner
      local row = Stats.EnsurePlayer(players, name)
      if row then
        row.games = row.games + 1
      end
    elseif entry.winner and entry.loser and not entry.push then
      if entry.deathroll then
        applyDeathPlayer(players, entry.winner, true)
        applyDeathPlayer(players, entry.loser, false)
      end
      if entry.forFun then
        applyFunPlayer(players, entry.winner, true)
        applyFunPlayer(players, entry.loser, false)
      elseif num(entry.amount) > 0 then
        applyGoldPlayer(players, entry.winner, num(entry.amount), true)
        applyGoldPlayer(players, entry.loser, -num(entry.amount), false)
      end
    end
  end
  return players
end

function Stats.PlayerRowsFromHistory(history, filter)
  local players = Stats.AggregateHistory(history, filter)
  return Stats.PlayerRows(players, {}, {})
end

function Stats.Summary(players, allTime, funAllTime, history, filter)
  filter = Stats.NormalizeFilter(filter)
  if filter ~= "all" then
    history = Stats.FilterHistory(history, filter)
    players = Stats.AggregateHistory(history, "all")
    allTime = {}
    funAllTime = {}
    for name, row in pairs(players) do
      allTime[name] = row.net
    end
  end
  local rows = Stats.PlayerRows(players, allTime, funAllTime)
  local goldMoved = 0
  local topEarner, topAmount = nil, 0
  local owesMost, owesAmount = nil, 0
  for i = 1, #rows do
    local row = rows[i]
    if row.net > 0 then
      goldMoved = goldMoved + row.net
      if row.net > topAmount or (row.net == topAmount and (not topEarner or string.lower(row.name) < string.lower(topEarner))) then
        topEarner = row.name
        topAmount = row.net
      end
    elseif row.net < 0 then
      if row.net < owesAmount or (row.net == owesAmount and (not owesMost or string.lower(row.name) < string.lower(owesMost))) then
        owesMost = row.name
        owesAmount = row.net
      end
    end
  end

  local totalRounds = 0
  local practiceRounds = 0
  local funRounds = 0
  local deathrollRounds = 0
  history = history or {}
  for i = 1, #history do
    local entry = history[i]
    Stats.MigrateHistoryEntry(entry)
    if entry.practice then
      practiceRounds = practiceRounds + 1
    else
      totalRounds = totalRounds + 1
      if entry.forFun then
        funRounds = funRounds + 1
      end
      if entry.deathroll then
        deathrollRounds = deathrollRounds + 1
      end
    end
  end

  -- Old saves have gold totals but no history yet. Count those as unknown
  -- extra rounds only through the gold that already moved.
  if filter == "all" and totalRounds == 0 and goldMoved > 0 then
    totalRounds = nil
  end

  return {
    filter = filter,
    totalRounds = totalRounds,
    practiceRounds = practiceRounds,
    funRounds = funRounds,
    deathrollRounds = deathrollRounds,
    goldMoved = goldMoved,
    topEarner = topEarner,
    topAmount = topAmount,
    owesMost = owesMost,
    owesAmount = owesAmount,
    players = #rows,
  }
end

function Stats.SummaryLines(summary, formatGold, dealerName)
  summary = summary or {}
  formatGold = formatGold or tostring
  dealerName = dealerName or "Kurt"
  local roundsText
  if summary.totalRounds == nil then
    roundsText = "Rounds: recorded from older gold totals"
  else
    roundsText = "Rounds: " .. tostring(summary.totalRounds or 0)
    if (summary.funRounds or 0) > 0 then
      roundsText = roundsText .. "  ·  For Fun: " .. tostring(summary.funRounds)
    end
    if (summary.practiceRounds or 0) > 0 then
      roundsText = roundsText .. "  ·  Practice: " .. tostring(summary.practiceRounds)
    end
    if (summary.deathrollRounds or 0) > 0 then
      roundsText = roundsText .. "  ·  Deathroll: " .. tostring(summary.deathrollRounds)
    end
    if summary.filter and summary.filter ~= "all" then
      roundsText = Stats.FilterLabel(summary.filter) .. "  ·  " .. roundsText
    end
  end

  local earner = "Top earner: nobody yet"
  if summary.topEarner then
    earner = "Top earner: " .. summary.topEarner .. "  +" .. formatGold(summary.topAmount or 0) .. "g"
  end
  local owes = dealerName .. " is still waiting: nobody owes gold"
  if summary.owesMost then
    owes = dealerName .. " says " .. summary.owesMost .. " still owes " .. formatGold(-(summary.owesAmount or 0)) .. "g"
  end

  return {
    roundsText,
    "Gold moved: " .. formatGold(summary.goldMoved or 0) .. "g",
    earner,
    owes,
  }
end

function Stats.HistoryLabel(entry)
  entry = entry or {}
  Stats.MigrateHistoryEntry(entry)
  if entry.practice then
    if entry.forFun then
      return "Practice (For Fun)"
    end
    return "Practice"
  end
  if entry.deathroll and entry.forFun then
    return "Deathroll (For Fun)"
  end
  if entry.deathroll then
    return "Deathroll"
  end
  if entry.forFun then
    if entry.push then
      return "For Fun push"
    end
    return "For Fun"
  end
  if entry.push then
    return "High-Low push"
  end
  return "High-Low"
end

local function namesMatch(a, b)
  if type(a) ~= "string" or type(b) ~= "string" then
    return false
  end
  local left = string.lower((a:gsub("%s+", ""):match("^([^%-]+)") or a))
  local right = string.lower((b:gsub("%s+", ""):match("^([^%-]+)") or b))
  return left ~= "" and left == right
end

function Stats.RoundNet(entry, playerName)
  entry = entry or {}
  Stats.MigrateHistoryEntry(entry)
  if entry.practice or entry.forFun or entry.push then
    return 0
  end
  local amount = num(entry.amount or entry.payout)
  if amount <= 0 then
    return 0
  end
  if namesMatch(entry.winner, playerName) then
    return amount
  end
  if namesMatch(entry.loser, playerName) then
    return -amount
  end
  return 0
end

function Stats.ChartSeries(history, playerName, filter, limit)
  history = Stats.FilterHistory(history or {}, filter)
  limit = tonumber(limit)
  local start = 1
  if limit and limit > 0 and #history > limit then
    start = #history - limit + 1
  end
  local points = {}
  local running = 0
  local startNet = 0
  local minValue, maxValue = 0, 0
  for i = 1, #history do
    local delta = Stats.RoundNet(history[i], playerName)
    running = running + delta
    if i < start then
      startNet = running
    else
      points[#points + 1] = {
        index = #points + 1,
        round = i,
        net = running,
        delta = delta,
        date = history[i].date or "",
        mode = Stats.HistoryLabel(history[i]),
      }
      if running < minValue then
        minValue = running
      end
      if running > maxValue then
        maxValue = running
      end
    end
  end
  if startNet < minValue then
    minValue = startNet
  end
  if startNet > maxValue then
    maxValue = startNet
  end
  return {
    points = points,
    min = minValue,
    max = maxValue,
    startNet = startNet,
    empty = #points == 0,
    limit = limit or 0,
  }
end

function Stats.ChartRange(series, hoverIndex)
  series = series or {}
  local points = series.points or {}
  local startNet = num(series.startNet)
  local point = points[#points]
  if hoverIndex and points[hoverIndex] then
    point = points[hoverIndex]
  end
  local current = point and num(point.net) or startNet
  local change = current - startNet
  local pct
  if startNet ~= 0 then
    pct = (change / math.abs(startNet)) * 100
  end
  local tone = "flat"
  if change > 0 or (change == 0 and current > 0) then
    tone = "up"
  elseif change < 0 or (change == 0 and current < 0) then
    tone = "down"
  end
  return {
    current = current,
    startNet = startNet,
    change = change,
    pct = pct,
    tone = tone,
    point = point,
  }
end

function Stats.FormatAxisGold(amount)
  local n = num(amount)
  local sign = n < 0 and "-" or ""
  n = math.abs(n)
  local function trimDecimal(value)
    local text = string.format("%.1f", value)
    return (text:gsub("%.0$", ""))
  end
  if n >= 1000000 then
    return sign .. trimDecimal(n / 1000000) .. "M"
  end
  if n >= 1000 then
    return sign .. trimDecimal(n / 1000) .. "k"
  end
  return sign .. tostring(math.floor(n + 0.5))
end

function Stats.ChartTicks(minValue, maxValue, count)
  minValue = num(minValue)
  maxValue = num(maxValue)
  count = math.max(2, math.floor(tonumber(count) or 4))
  if minValue == maxValue then
    minValue = minValue - 1
    maxValue = maxValue + 1
  end
  if minValue > 0 then
    minValue = 0
  end
  if maxValue < 0 then
    maxValue = 0
  end
  local span = maxValue - minValue
  local raw = span / (count - 1)
  local mag = 10 ^ math.floor(math.log10(math.max(raw, 1)))
  local step = mag
  if raw / mag > 5 then
    step = 10 * mag
  elseif raw / mag > 2 then
    step = 5 * mag
  elseif raw / mag > 1 then
    step = 2 * mag
  end
  local first = math.floor(minValue / step) * step
  local ticks = {}
  local value = first
  while value <= maxValue + step * 0.01 do
    if value >= minValue - step * 0.01 then
      ticks[#ticks + 1] = value
    end
    value = value + step
  end
  local hasZero = false
  for i = 1, #ticks do
    if ticks[i] == 0 then
      hasZero = true
    end
  end
  if not hasZero and minValue < 0 and maxValue > 0 then
    ticks[#ticks + 1] = 0
    table.sort(ticks)
  end
  return ticks, first, math.max(maxValue, ticks[#ticks] or maxValue)
end

function Stats.NearestChartIndex(points, x, width)
  points = points or {}
  local count = #points
  if count == 0 then
    return nil
  end
  if count == 1 then
    return 1
  end
  width = math.max(1, num(width))
  x = math.max(0, math.min(width, num(x)))
  local best, bestDist = 1, math.huge
  for i = 1, count do
    local px = ((i - 1) / (count - 1)) * width
    local dist = math.abs(px - x)
    if dist < bestDist then
      best = i
      bestDist = dist
    end
  end
  return best
end

function Stats.ChartXLabels(points, maxLabels)
  points = points or {}
  maxLabels = math.max(2, math.floor(tonumber(maxLabels) or 4))
  local count = #points
  local labels = {}
  if count == 0 then
    return labels
  end
  if count == 1 then
    labels[1] = { index = 1, text = points[1].date ~= "" and points[1].date or ("#" .. tostring(points[1].round or 1)) }
    return labels
  end
  local used = {}
  local function add(index)
    if used[index] then
      return
    end
    used[index] = true
    local point = points[index]
    local text = "#" .. tostring(point.round or index)
    if point.date and point.date ~= "" and (index == 1 or index == count) then
      text = point.date
    end
    labels[#labels + 1] = { index = index, text = text }
  end
  add(1)
  local slots = math.min(maxLabels, count) - 2
  for i = 1, slots do
    add(math.floor(1 + (i * (count - 1) / (slots + 1)) + 0.5))
  end
  add(count)
  table.sort(labels, function(a, b)
    return a.index < b.index
  end)
  return labels
end

function Stats.ChartRangeLabel(limit)
  limit = tonumber(limit) or 0
  if limit == 10 or limit == 20 or limit == 50 then
    return "Last " .. tostring(limit)
  end
  return "All"
end

function Stats.ModeBars(history, playerName, filter)
  history = Stats.FilterHistory(history or {}, filter)
  local modes = {
    { key = "highlow", label = "High-Low", wins = 0, losses = 0 },
    { key = "fun", label = "For Fun", wins = 0, losses = 0 },
    { key = "deathroll", label = "Deathroll", wins = 0, losses = 0 },
    { key = "practice", label = "Practice", wins = 0, losses = 0 },
  }
  local byKey = {}
  for i = 1, #modes do
    byKey[modes[i].key] = modes[i]
  end
  for i = 1, #history do
    local entry = history[i]
    local mode = byKey[Stats.GameType(entry)]
    if mode then
      if namesMatch(entry.winner, playerName) or (entry.practice and namesMatch(entry.player, playerName)) then
        mode.wins = mode.wins + 1
      elseif namesMatch(entry.loser, playerName) then
        mode.losses = mode.losses + 1
      end
    end
  end
  local maxValue = 0
  for i = 1, #modes do
    if modes[i].wins > maxValue then
      maxValue = modes[i].wins
    end
    if modes[i].losses > maxValue then
      maxValue = modes[i].losses
    end
  end
  return { modes = modes, max = maxValue, empty = #history == 0 }
end

function Stats.ExtraSummary(history, playerName, filter)
  history = Stats.FilterHistory(history or {}, filter)
  local biggestWin, biggestLoss = 0, 0
  local streak, bestStreak = 0, 0
  local counts = { highlow = 0, fun = 0, deathroll = 0, practice = 0 }
  for i = 1, #history do
    local entry = history[i]
    local mode = Stats.GameType(entry)
    counts[mode] = (counts[mode] or 0) + 1
    local net = Stats.RoundNet(entry, playerName)
    if net > biggestWin then
      biggestWin = net
    end
    if -net > biggestLoss then
      biggestLoss = -net
    end
    local won = namesMatch(entry.winner, playerName)
    local lost = namesMatch(entry.loser, playerName)
    if won then
      streak = streak + 1
      if streak > bestStreak then
        bestStreak = streak
      end
    elseif lost then
      streak = 0
    end
  end
  local favorite, favoriteCount = nil, 0
  local order = { "highlow", "fun", "deathroll", "practice" }
  for i = 1, #order do
    local key = order[i]
    if (counts[key] or 0) > favoriteCount then
      favorite = key
      favoriteCount = counts[key]
    end
  end
  return {
    biggestWin = biggestWin,
    biggestLoss = biggestLoss,
    longestWinStreak = bestStreak,
    favoriteMode = favorite,
    favoriteLabel = favorite and Stats.FilterLabel(favorite) or "None yet",
    empty = #history == 0,
  }
end

local addonName, ns = ...
if type(ns) == "table" then
  ns.Stats = Stats
else
  _G.KSOM_Stats = Stats
end

return Stats
