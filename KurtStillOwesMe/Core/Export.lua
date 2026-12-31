-- CSV export for dealer and gambler stats.
-- No WoW UI APIs: this file can be loaded and unit-tested outside the game.

local Export = {}

Export.HISTORY_CAP = 100
Export.MODES = {
  { value = "history", label = "Round history" },
  { value = "totals", label = "Player totals" },
}

local function num(value)
  return tonumber(value) or 0
end

function Export.Escape(value)
  if value == nil then
    return ""
  end
  local text = tostring(value)
  if text:find('[,"\r\n]') then
    return '"' .. text:gsub('"', '""') .. '"'
  end
  return text
end

function Export.Row(fields)
  local cells = {}
  for i = 1, #(fields or {}) do
    cells[i] = Export.Escape(fields[i])
  end
  return table.concat(cells, ",")
end

function Export.Join(rows)
  return table.concat(rows or {}, "\n")
end

function Export.PlainNumber(value)
  local number = tonumber(value)
  if not number then
    return ""
  end
  if number == math.floor(number) then
    return string.format("%d", number)
  end
  return tostring(number)
end

function Export.IsoDate(entry)
  entry = entry or {}
  if entry.time and os and os.date then
    return os.date("%Y-%m-%d %H:%M:%S", entry.time)
  end
  if type(entry.date) == "string" and entry.date ~= "" then
    return entry.date
  end
  if entry.time then
    return tostring(entry.time)
  end
  return ""
end

function Export.EntrantText(entrants)
  if type(entrants) ~= "table" or #entrants == 0 then
    return ""
  end
  return table.concat(entrants, "; ")
end

local function namesMatch(a, b)
  if type(a) ~= "string" or type(b) ~= "string" then
    return false
  end
  local left = string.lower((a:gsub("%s+", ""):match("^([^%-]+)") or a))
  local right = string.lower((b:gsub("%s+", ""):match("^([^%-]+)") or b))
  return left ~= "" and left == right
end

function Export.PaidStatus(entry, debts)
  entry = entry or {}
  if entry.practice or entry.forFun or entry.push or num(entry.amount or entry.payout) <= 0 then
    return ""
  end
  debts = debts or {}
  local amount = num(entry.amount or entry.payout)
  for i = 1, #debts do
    local debt = debts[i]
    if debt and namesMatch(debt.loser, entry.loser) and namesMatch(debt.winner, entry.winner) and num(debt.amount) == amount then
      if entry.time and debt.time and math.abs(num(debt.time) - num(entry.time)) > 120 then
        -- Same players and amount, but a different round.
      else
        return debt.status or ""
      end
    end
  end
  return ""
end

local function capHistory(history, cap)
  history = history or {}
  cap = tonumber(cap) or Export.HISTORY_CAP
  if #history <= cap then
    return history
  end
  local trimmed = {}
  local start = #history - cap + 1
  for i = start, #history do
    trimmed[#trimmed + 1] = history[i]
  end
  return trimmed
end

function Export.DealerHistoryCsv(history, debts, stats)
  local rows = {
    Export.Row({
      "date",
      "type",
      "wager",
      "entrants",
      "winner",
      "winning_roll",
      "loser",
      "losing_roll",
      "payout",
      "paid_status",
    }),
  }
  history = capHistory(history, Export.HISTORY_CAP)
  for i = 1, #history do
    local entry = history[i]
    if stats and stats.MigrateHistoryEntry then
      stats.MigrateHistoryEntry(entry)
    end
    local typeLabel = entry.kind or ""
    if stats and stats.HistoryLabel then
      typeLabel = stats.HistoryLabel(entry)
    end
    rows[#rows + 1] = Export.Row({
      Export.IsoDate(entry),
      typeLabel,
      Export.PlainNumber(entry.wager),
      Export.EntrantText(entry.entrants),
      entry.winner or entry.player or "",
      Export.PlainNumber(entry.high),
      entry.loser or "",
      Export.PlainNumber(entry.low),
      Export.PlainNumber(entry.amount or entry.payout or 0),
      Export.PaidStatus(entry, debts),
    })
  end
  return Export.Join(rows)
end

local function goldFromHistory(history)
  local won, lost = {}, {}
  history = history or {}
  for i = 1, #history do
    local entry = history[i]
    local amount = num(entry.amount or entry.payout)
    if not entry.practice and not entry.forFun and not entry.push and amount > 0 then
      if entry.winner then
        won[entry.winner] = (won[entry.winner] or 0) + amount
      end
      if entry.loser then
        lost[entry.loser] = (lost[entry.loser] or 0) + amount
      end
    end
  end
  return won, lost
end

function Export.DealerTotalsCsv(playerRows, history)
  local rows = {
    Export.Row({ "player", "rounds", "wins", "losses", "gold_won", "gold_lost", "net" }),
  }
  local won, lost = goldFromHistory(history)
  playerRows = playerRows or {}
  local sorted = {}
  for i = 1, #playerRows do
    sorted[i] = playerRows[i]
  end
  table.sort(sorted, function(a, b)
    return string.lower(a.name or "") < string.lower(b.name or "")
  end)
  for i = 1, #sorted do
    local row = sorted[i]
    local name = row.name or ""
    rows[#rows + 1] = Export.Row({
      name,
      Export.PlainNumber(row.games or 0),
      Export.PlainNumber(row.wins or 0),
      Export.PlainNumber(row.losses or 0),
      Export.PlainNumber(won[name] or 0),
      Export.PlainNumber(lost[name] or 0),
      Export.PlainNumber(row.net or 0),
    })
  end
  return Export.Join(rows)
end

function Export.DealerTabsCsv(rows)
  local lines = {
    Export.Row({ "player", "owed", "date", "round" }),
  }
  rows = rows or {}
  for i = 1, #rows do
    local row = rows[i]
    lines[#lines + 1] = Export.Row({
      row.name or "",
      Export.PlainNumber(row.owed or 0),
      row.date or "",
      row.round or "",
    })
  end
  return Export.Join(lines)
end

function Export.GamblerHistoryCsv(history)
  local rows = {
    Export.Row({
      "date",
      "type",
      "wager",
      "entrants",
      "winner",
      "winning_roll",
      "loser",
      "losing_roll",
      "payout",
      "paid_status",
      "outcome",
    }),
  }
  history = capHistory(history, Export.HISTORY_CAP)
  for i = 1, #history do
    local entry = history[i]
    rows[#rows + 1] = Export.Row({
      Export.IsoDate(entry),
      entry.typeLabel or entry.kind or "",
      Export.PlainNumber(entry.wager),
      Export.EntrantText(entry.entrants),
      entry.winner or "",
      Export.PlainNumber(entry.high),
      entry.loser or "",
      Export.PlainNumber(entry.low),
      Export.PlainNumber(entry.payout or 0),
      "",
      entry.outcome or "",
    })
  end
  return Export.Join(rows)
end

function Export.GamblerTotalsCsv(stats, gambler)
  local rows = {
    Export.Row({ "type", "rounds", "wins", "losses", "gold_won", "gold_lost", "net" }),
  }
  local filters = {
    { key = "all", label = "All" },
    { key = "highlow", label = "High-Low" },
    { key = "fun", label = "For Fun" },
    { key = "deathroll", label = "Deathroll" },
    { key = "practice", label = "Practice" },
  }
  for i = 1, #filters do
    local summary = gambler and gambler.Summary and gambler.Summary(stats, filters[i].key) or {}
    rows[#rows + 1] = Export.Row({
      filters[i].label,
      Export.PlainNumber(summary.games or 0),
      Export.PlainNumber(summary.wins or 0),
      Export.PlainNumber(summary.losses or 0),
      Export.PlainNumber(summary.goldWon or 0),
      Export.PlainNumber(summary.goldLost or 0),
      Export.PlainNumber(summary.net or 0),
    })
  end
  return Export.Join(rows)
end

function Export.NormalizeMode(mode)
  if mode == "totals" then
    return "totals"
  end
  return "history"
end

local addonName, ns = ...
if type(ns) == "table" then
  ns.Export = Export
else
  _G.KSOM_Export = Export
end

return Export
