-- Gambling tab ledger for Kurt Owes Me Gold.
-- No WoW UI APIs: this file can be loaded and unit-tested outside the game.

local TabLedger = {}

TabLedger.STATUS = {
  OPEN = "Open",
  PARTIAL = "Partial",
  PAID = "Paid",
  FORGIVEN = "Forgiven",
}
TabLedger.DEFAULT_MAX = 10000

local function trim(value)
  if type(value) ~= "string" then
    return ""
  end
  return (value:gsub("^%s+", ""):gsub("%s+$", ""))
end

local function num(value)
  return tonumber(value) or 0
end

function TabLedger.NameKey(fullName, dealerRealm)
  local cleaned = trim(fullName or ""):gsub("%s+", "")
  if cleaned == "" then
    return ""
  end
  local name, realm = cleaned:match("^([^%-]+)%-(.+)$")
  if not name then
    name = cleaned
    realm = dealerRealm
  end
  name = string.lower(name or "")
  realm = string.lower((realm or ""):gsub("%s+", ""))
  if realm == "" then
    return name
  end
  return name .. "-" .. realm
end

function TabLedger.Ensure(ledger)
  if type(ledger) ~= "table" then
    ledger = {}
  end
  ledger.players = type(ledger.players) == "table" and ledger.players or {}
  ledger.nextId = tonumber(ledger.nextId) or 1
  return ledger
end

function TabLedger.Remaining(entry)
  if not entry or entry.status == TabLedger.STATUS.PAID or entry.status == TabLedger.STATUS.FORGIVEN then
    return 0
  end
  local left = num(entry.amount) - num(entry.paid)
  if left < 0 then
    return 0
  end
  return left
end

function TabLedger.Refresh(entry)
  if not entry then
    return nil
  end
  if entry.status == TabLedger.STATUS.FORGIVEN then
    return entry.status
  end
  local left = TabLedger.Remaining(entry)
  if left <= 0 then
    entry.status = TabLedger.STATUS.PAID
    entry.paid = num(entry.amount)
  elseif num(entry.paid) > 0 then
    entry.status = TabLedger.STATUS.PARTIAL
  else
    entry.status = TabLedger.STATUS.OPEN
  end
  return entry.status
end

function TabLedger.Player(ledger, name, dealerRealm)
  ledger = TabLedger.Ensure(ledger)
  local key = TabLedger.NameKey(name, dealerRealm)
  if key == "" then
    return nil
  end
  local row = ledger.players[key]
  if type(row) ~= "table" then
    row = { name = name, entries = {}, owed = 0 }
    ledger.players[key] = row
  end
  row.name = row.name or name
  row.entries = type(row.entries) == "table" and row.entries or {}
  return row
end

function TabLedger.Owed(ledger, name, dealerRealm)
  local row = TabLedger.Player(ledger, name, dealerRealm)
  if not row then
    return 0
  end
  local owed = 0
  for i = 1, #row.entries do
    owed = owed + TabLedger.Remaining(row.entries[i])
  end
  row.owed = owed
  return owed
end

function TabLedger.CanAdd(ledger, name, amount, maxTab, allowTabs, dealerRealm)
  if not allowTabs then
    return false, "Tabs are off."
  end
  amount = num(amount)
  if amount <= 0 then
    return false, "Nothing to put on tab."
  end
  maxTab = num(maxTab)
  if maxTab <= 0 then
    maxTab = TabLedger.DEFAULT_MAX
  end
  local owed = TabLedger.Owed(ledger, name, dealerRealm)
  if owed + amount > maxTab then
    return false, "That would put them over the tab limit."
  end
  return true
end

function TabLedger.Add(ledger, name, amount, stamp, roundLabel, maxTab, allowTabs, dealerRealm)
  ledger = TabLedger.Ensure(ledger)
  local ok, err = TabLedger.CanAdd(ledger, name, amount, maxTab, allowTabs, dealerRealm)
  if not ok then
    return nil, err
  end
  local row = TabLedger.Player(ledger, name, dealerRealm)
  stamp = stamp or {}
  local entry = {
    id = ledger.nextId,
    amount = num(amount),
    paid = 0,
    status = TabLedger.STATUS.OPEN,
    time = stamp.time,
    date = stamp.date or "",
    round = roundLabel or "",
  }
  ledger.nextId = ledger.nextId + 1
  row.entries[#row.entries + 1] = entry
  row.name = name
  TabLedger.Owed(ledger, name, dealerRealm)
  return entry
end

function TabLedger.Pay(ledger, name, amount, dealerRealm)
  local row = TabLedger.Player(ledger, name, dealerRealm)
  if not row then
    return nil, "No tab for that player."
  end
  amount = num(amount)
  if amount <= 0 then
    amount = TabLedger.Owed(ledger, name, dealerRealm)
  end
  if amount <= 0 then
    return nil, "Nothing left on that tab."
  end
  local leftToPay = amount
  for i = 1, #row.entries do
    local entry = row.entries[i]
    local remaining = TabLedger.Remaining(entry)
    if remaining > 0 and leftToPay > 0 then
      local applied = math.min(remaining, leftToPay)
      entry.paid = num(entry.paid) + applied
      leftToPay = leftToPay - applied
      TabLedger.Refresh(entry)
    end
  end
  TabLedger.Owed(ledger, name, dealerRealm)
  return row
end

function TabLedger.Forgive(ledger, name, dealerRealm)
  local row = TabLedger.Player(ledger, name, dealerRealm)
  if not row then
    return nil, "No tab for that player."
  end
  for i = 1, #row.entries do
    local entry = row.entries[i]
    if TabLedger.Remaining(entry) > 0 then
      entry.status = TabLedger.STATUS.FORGIVEN
    end
  end
  TabLedger.Owed(ledger, name, dealerRealm)
  return row
end

function TabLedger.OverLimit(ledger, name, maxTab, dealerRealm)
  maxTab = num(maxTab)
  if maxTab <= 0 then
    maxTab = TabLedger.DEFAULT_MAX
  end
  return TabLedger.Owed(ledger, name, dealerRealm) > maxTab
end

function TabLedger.Rows(ledger)
  ledger = TabLedger.Ensure(ledger)
  local rows = {}
  for _, row in pairs(ledger.players) do
    if type(row) == "table" then
      local owed = 0
      local latest = ""
      local round = ""
      for i = 1, #(row.entries or {}) do
        local entry = row.entries[i]
        TabLedger.Refresh(entry)
        local left = TabLedger.Remaining(entry)
        owed = owed + left
        if left > 0 then
          latest = entry.date or latest
          round = entry.round or round
        end
      end
      if owed > 0 then
        rows[#rows + 1] = {
          name = row.name,
          owed = owed,
          date = latest,
          round = round,
        }
      end
    end
  end
  table.sort(rows, function(a, b)
    return string.lower(a.name or "") < string.lower(b.name or "")
  end)
  return rows
end

local addonName, ns = ...
if type(ns) == "table" then
  ns.TabLedger = TabLedger
else
  _G.KSOM_TabLedger = TabLedger
end

return TabLedger
