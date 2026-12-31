-- Debt records and payment matching for Kurt Still Owes Me.
-- No WoW UI APIs: this file can be loaded and unit-tested outside the game.

local Debts = {}

Debts.STATUS = {
  UNPAID = "Unpaid",
  PARTIAL = "Partial",
  PAID = "Paid",
  FORGIVEN = "Forgiven",
}
Debts.ADDON_PREFIX = "KSOMDEBT"
Debts.DEFAULT_OVERDUE_DAYS = 7

local function trim(value)
  if type(value) ~= "string" then
    return ""
  end
  return (value:gsub("^%s+", ""):gsub("%s+$", ""))
end

local function num(value)
  return tonumber(value) or 0
end

function Debts.NameKey(fullName, dealerRealm)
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

function Debts.NamesMatch(a, b, dealerRealm)
  local left = Debts.NameKey(a, dealerRealm)
  local right = Debts.NameKey(b, dealerRealm)
  if left == "" or right == "" then
    return false
  end
  if left == right then
    return true
  end
  local leftName = left:match("^([^%-]+)") or left
  local rightName = right:match("^([^%-]+)") or right
  local leftRealm = left:match("%-(.+)$")
  local rightRealm = right:match("%-(.+)$")
  if leftName ~= rightName then
    return false
  end
  return not leftRealm or not rightRealm or leftRealm == rightRealm
end

function Debts.Remaining(debt)
  if not debt or debt.status == Debts.STATUS.FORGIVEN or debt.status == Debts.STATUS.PAID then
    return 0
  end
  local left = num(debt.amount) - num(debt.paid)
  if left < 0 then
    return 0
  end
  return left
end

function Debts.RefreshStatus(debt)
  if not debt then
    return nil
  end
  if debt.status == Debts.STATUS.FORGIVEN then
    return debt.status
  end
  local paid = num(debt.paid)
  local amount = num(debt.amount)
  if paid <= 0 then
    debt.status = Debts.STATUS.UNPAID
  elseif paid < amount then
    debt.status = Debts.STATUS.PARTIAL
  else
    debt.status = Debts.STATUS.PAID
    debt.paid = amount
  end
  return debt.status
end

function Debts.Migrate(list)
  if type(list) ~= "table" then
    return {}
  end
  local out = {}
  for i = 1, #list do
    local debt = list[i]
    if type(debt) == "table" and debt.loser and debt.winner then
      debt.amount = num(debt.amount)
      debt.paid = num(debt.paid)
      debt.id = debt.id or ("debt-" .. i)
      debt.autoListed = debt.autoListed and true or false
      debt.dealerOverride = debt.dealerOverride and true or false
      Debts.RefreshStatus(debt)
      out[#out + 1] = debt
    end
  end
  return out
end

function Debts.CreateFromResult(result, stamp, nextId)
  if not result or result.practice or result.forFun or result.push then
    return nil
  end
  if not result.loser or not result.winner or num(result.payout) <= 0 then
    return nil
  end
  stamp = stamp or {}
  return {
    id = nextId or ("debt-" .. tostring(stamp.time or 0)),
    loser = result.loser,
    winner = result.winner,
    amount = num(result.payout),
    paid = 0,
    date = stamp.date,
    time = stamp.time,
    roundId = stamp.roundId or nextId,
    status = Debts.STATUS.UNPAID,
    pendingMail = false,
    autoListed = false,
    dealerOverride = false,
  }
end

function Debts.OpenDebts(list)
  local open = {}
  for i = 1, #(list or {}) do
    local debt = list[i]
    if Debts.Remaining(debt) > 0 then
      open[#open + 1] = debt
    end
  end
  table.sort(open, function(a, b)
    return num(a.time) < num(b.time)
  end)
  return open
end

function Debts.FindById(list, id)
  for i = 1, #(list or {}) do
    if list[i].id == id then
      return list[i], i
    end
  end
  return nil
end

function Debts.CanCollect(debt, dealerName, dealerCollects, dealerRealm)
  if not debt then
    return false
  end
  if dealerCollects then
    return true
  end
  return Debts.NamesMatch(debt.winner, dealerName, dealerRealm)
end

-- Apply gold from payer. Returns applied amount, leftover, and changed debts.
function Debts.ApplyPayment(list, payer, gold, opts)
  opts = opts or {}
  gold = math.floor(num(gold))
  local applied = 0
  local changed = {}
  if gold <= 0 or trim(payer or "") == "" then
    return 0, gold, changed
  end
  local open = Debts.OpenDebts(list)
  for i = 1, #open do
    if gold <= 0 then
      break
    end
    local debt = open[i]
    if Debts.NamesMatch(debt.loser, payer, opts.dealerRealm) and Debts.CanCollect(debt, opts.dealerName, opts.dealerCollects, opts.dealerRealm) then
      local take = math.min(gold, Debts.Remaining(debt))
      debt.paid = num(debt.paid) + take
      debt.pendingMail = false
      Debts.RefreshStatus(debt)
      gold = gold - take
      applied = applied + take
      changed[#changed + 1] = debt
    end
  end
  return applied, gold, changed
end

function Debts.SetStatus(list, id, status, paid)
  local debt = Debts.FindById(list, id)
  if not debt then
    return false, "No debt with that id."
  end
  if status == Debts.STATUS.FORGIVEN then
    debt.status = Debts.STATUS.FORGIVEN
    debt.pendingMail = false
    return true, debt
  end
  if status == Debts.STATUS.UNPAID then
    debt.paid = 0
    debt.status = Debts.STATUS.UNPAID
    return true, debt
  end
  if status == Debts.STATUS.PAID then
    debt.paid = num(debt.amount)
    debt.status = Debts.STATUS.PAID
    debt.pendingMail = false
    return true, debt
  end
  if status == Debts.STATUS.PARTIAL then
    local amount = num(paid)
    if amount <= 0 or amount >= num(debt.amount) then
      return false, "Partial payment must be more than 0 and less than the debt."
    end
    debt.paid = amount
    debt.status = Debts.STATUS.PARTIAL
    return true, debt
  end
  return false, "Unknown debt status."
end

function Debts.MarkPaidByWinner(list, id, sender, dealerRealm)
  local debt = Debts.FindById(list, id)
  if not debt then
    return false, "No debt with that id."
  end
  if not Debts.NamesMatch(debt.winner, sender, dealerRealm) then
    return false, "Only the winner can confirm that payment."
  end
  debt.paid = num(debt.amount)
  debt.status = Debts.STATUS.PAID
  debt.confirmedBy = sender
  debt.pendingMail = false
  return true, debt
end

function Debts.WinnerMessage(id)
  return "PAID:" .. tostring(id or "")
end

function Debts.ParseWinnerMessage(message)
  if type(message) ~= "string" then
    return nil
  end
  return message:match("^PAID:(.+)$")
end

function Debts.ClampDeadlineDays(days)
  days = tonumber(days)
  if not days then
    return Debts.DEFAULT_OVERDUE_DAYS
  end
  days = math.floor(days + 0.5)
  if days < 1 then
    return 1
  end
  if days > 30 then
    return 30
  end
  return days
end

function Debts.IsOverdue(debt, now, days)
  if not debt or debt.status == Debts.STATUS.PAID or debt.status == Debts.STATUS.FORGIVEN then
    return false
  end
  if Debts.Remaining(debt) <= 0 then
    return false
  end
  days = Debts.ClampDeadlineDays(days)
  now = num(now)
  local started = num(debt.time)
  if now <= 0 or started <= 0 then
    return false
  end
  return (now - started) >= days * 86400
end

function Debts.Overdue(list, now, days)
  local rows = {}
  for i = 1, #(list or {}) do
    if Debts.IsOverdue(list[i], now, days) then
      rows[#rows + 1] = list[i]
    end
  end
  return rows
end

function Debts.AutoAddReason(debt)
  local amount = Debts.Remaining(debt)
  return "Didn't pay " .. tostring(amount) .. "g"
end

function Debts.IsNeverAutoBan(exempt, fullName, dealerRealm)
  if type(exempt) ~= "table" then
    return false
  end
  local key = Debts.NameKey(fullName, dealerRealm)
  if key ~= "" and exempt[key] then
    return true
  end
  for stored, enabled in pairs(exempt) do
    if enabled and Debts.NamesMatch(stored, fullName, dealerRealm) then
      return true
    end
  end
  return false
end

function Debts.SetNeverAutoBan(exempt, fullName, enabled, dealerRealm)
  exempt = exempt or {}
  local key = Debts.NameKey(fullName, dealerRealm)
  if key == "" then
    return false, "Enter a character name."
  end
  if enabled then
    exempt[key] = true
  else
    exempt[key] = nil
    for stored in pairs(exempt) do
      if Debts.NamesMatch(stored, fullName, dealerRealm) then
        exempt[stored] = nil
      end
    end
  end
  return true, exempt
end

-- Dealer unban wins over an earlier auto-add. The same debt cannot auto-add again.
function Debts.RecordDealerUnban(list, fullName, dealerRealm)
  local marked = {}
  for i = 1, #(list or {}) do
    local debt = list[i]
    if Debts.NamesMatch(debt.loser, fullName, dealerRealm) and Debts.Remaining(debt) > 0 then
      debt.dealerOverride = true
      marked[#marked + 1] = debt
    end
  end
  return marked
end

function Debts.CanAutoAdd(debt, now, days, exempt, dealerRealm)
  if not debt or debt.dealerOverride or debt.autoListed then
    return false
  end
  if Debts.IsNeverAutoBan(exempt, debt.loser, dealerRealm) then
    return false
  end
  return Debts.IsOverdue(debt, now, days)
end

-- Returns debts that should be auto-added. Partial payments still count as unpaid.
function Debts.PendingAutoAdds(list, now, days, autoAdd, opts)
  if not autoAdd then
    return {}
  end
  opts = opts or {}
  local rows = {}
  for i = 1, #(list or {}) do
    if Debts.CanAutoAdd(list[i], now, days, opts.neverAutoBan, opts.dealerRealm) then
      rows[#rows + 1] = list[i]
    end
  end
  return rows
end

-- When auto-add is off, these overdue debts can be added with one dealer click.
function Debts.PendingSuggestions(list, now, days, autoAdd, opts)
  if autoAdd then
    return {}
  end
  return Debts.PendingAutoAdds(list, now, days, true, opts)
end

-- Addon messages may confirm a payment. They never change the Kurt List.
function Debts.RemoteMayChangeKurtList()
  return false
end

function Debts.ApplyRemoteMessage(list, message, sender, dealerRealm)
  local result = {
    ok = false,
    changedKurtList = false,
    promptUnban = nil,
    debt = nil,
    error = nil,
  }
  local id = Debts.ParseWinnerMessage(message)
  if not id then
    result.error = "Ignored addon message."
    return result
  end
  local ok, debtOrErr = Debts.MarkPaidByWinner(list, id, sender, dealerRealm)
  if not ok then
    result.error = debtOrErr
    return result
  end
  result.ok = true
  result.debt = debtOrErr
  result.promptUnban = debtOrErr.loser
  return result
end

function Debts.PlayerTotals(list, dealerRealm)
  local totals = {}
  local function row(name)
    local key = Debts.NameKey(name, dealerRealm)
    totals[key] = totals[key] or { name = name, owed = 0, paid = 0 }
    return totals[key]
  end
  for i = 1, #(list or {}) do
    local debt = list[i]
    if debt.status ~= Debts.STATUS.FORGIVEN then
      local loser = row(debt.loser)
      loser.owed = loser.owed + Debts.Remaining(debt)
      loser.paid = loser.paid + num(debt.paid)
    end
  end
  return totals
end

-- Trade session: money is counted only after a completed trade.
function Debts.NewTrade()
  return {
    partner = nil,
    targetMoney = 0,
    playerMoney = 0,
    accepted = false,
    completed = false,
    applied = false,
  }
end

function Debts.TradeShow(session, partner, playerMoney)
  session = session or Debts.NewTrade()
  session.partner = partner
  session.targetMoney = 0
  session.playerMoney = num(playerMoney)
  session.accepted = false
  session.completed = false
  session.applied = false
  return session
end

function Debts.TradeMoney(session, targetMoney)
  session = session or Debts.NewTrade()
  session.targetMoney = num(targetMoney)
  return session
end

function Debts.TradeAccept(session, playerAccepted, targetAccepted)
  session = session or Debts.NewTrade()
  session.accepted = playerAccepted and targetAccepted and true or false
  return session
end

function Debts.TradeInfoMessage(session, message)
  session = session or Debts.NewTrade()
  local text = string.lower(tostring(message or ""))
  if text:find("complete", 1, true) then
    session.completed = true
  end
  return session
end

function Debts.TradeClosed(session, playerMoneyNow)
  session = session or Debts.NewTrade()
  if session.applied or not session.completed or not session.partner then
    return session, 0
  end
  local received = num(session.targetMoney)
  local delta = num(playerMoneyNow) - num(session.playerMoney)
  if received <= 0 then
    return session, 0
  end
  -- Cross-check: if a money delta is available, it should not be smaller than the trade gold.
  if playerMoneyNow ~= nil and delta > 0 and delta < received then
    received = delta
  end
  session.applied = true
  return session, received
end

function Debts.MailKey(sender, money, index)
  return tostring(sender or "") .. ":" .. tostring(money or 0) .. ":" .. tostring(index or 0)
end

function Debts.ScanMail(headers, takenKeys)
  takenKeys = takenKeys or {}
  local pending = {}
  for i = 1, #(headers or {}) do
    local header = headers[i]
    local money = num(header and header.money)
    if header and money > 0 and header.sender then
      local key = Debts.MailKey(header.sender, money, header.index or i)
      pending[#pending + 1] = {
        key = key,
        sender = header.sender,
        money = money,
        taken = takenKeys[key] and true or false,
      }
    end
  end
  return pending
end

local addonName, ns = ...
if type(ns) == "table" then
  ns.Debts = Debts
else
  _G.KSOM_Debts = Debts
end

return Debts
