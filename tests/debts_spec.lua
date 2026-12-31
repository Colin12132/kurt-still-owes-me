-- Automated tests for debt records, payments, deadlines, and Kurt List overrides.
-- Run from the repository root: lua tests/debts_spec.lua

local function scriptDir()
  local source = debug.getinfo(1, "S").source
  if source:sub(1, 1) == "@" then
    source = source:sub(2)
  end
  return source:match("^(.*)[/\\]") or "."
end

local ROOT = scriptDir() .. "/.."
local Debts = dofile(ROOT .. "/KurtStillOwesMe/Core/Debts.lua")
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

local DAY = 86400
local START = 1000000

local function goldResult(loser, winner, payout)
  return {
    loser = loser or "Bob-Area52",
    winner = winner or "Alice-Area52",
    payout = payout or 5000,
  }
end

local function makeDebt(id, stamp, loser, winner, payout)
  return Debts.CreateFromResult(goldResult(loser, winner, payout), {
    time = stamp or START,
    date = "2026-12-31",
    roundId = "round-" .. tostring(id),
  }, id or "debt-1")
end

do
  ok("fun rounds do not create debts", Debts.CreateFromResult({ forFun = true, loser = "Bob", winner = "Alice", payout = 5000 }, {}, "debt-1") == nil)
  ok("practice rounds do not create debts", Debts.CreateFromResult({ practice = true, player = "Alice", payout = 0 }, {}, "debt-1") == nil)
  ok("pushes do not create debts", Debts.CreateFromResult({ push = true, loser = "Bob", winner = "Alice", payout = 0 }, {}, "debt-1") == nil)

  local debt = makeDebt("debt-1")
  eq("gold debt starts unpaid", debt.status, Debts.STATUS.UNPAID)
  eq("gold debt stores the loser", debt.loser, "Bob-Area52")
  eq("gold debt stores the winner", debt.winner, "Alice-Area52")
  eq("gold debt stores the amount", debt.amount, 5000)
  eq("gold debt starts with nothing paid", debt.paid, 0)
  ok("new debt is not a dealer override", debt.dealerOverride == false)
end

do
  local list = { makeDebt("debt-1") }
  local applied, leftover, changed = Debts.ApplyPayment(list, "Bob-Area52", 2000, {
    dealerName = "Alice-Area52",
    dealerRealm = "Area52",
  })
  eq("partial trade payment is applied", applied, 2000)
  eq("partial trade payment has no leftover", leftover, 0)
  eq("partial payment marks the debt partial", list[1].status, Debts.STATUS.PARTIAL)
  eq("partial payment stores the paid amount", list[1].paid, 2000)
  eq("one debt changed", #changed, 1)

  applied = Debts.ApplyPayment(list, "Bob-Area52", 3000, {
    dealerName = "Alice-Area52",
    dealerRealm = "Area52",
  })
  eq("rest of the payment finishes the debt", applied, 3000)
  eq("full payment marks the debt paid", list[1].status, Debts.STATUS.PAID)
end

do
  local list = { makeDebt("debt-1", START, "Bob-Area52", "Cara-Area52", 4000) }
  local applied = Debts.ApplyPayment(list, "Bob-Area52", 4000, {
    dealerName = "Alice-Area52",
    dealerRealm = "Area52",
    dealerCollects = false,
  })
  eq("dealer does not collect when someone else won", applied, 0)
  applied = Debts.ApplyPayment(list, "Bob-Area52", 4000, {
    dealerName = "Alice-Area52",
    dealerRealm = "Area52",
    dealerCollects = true,
  })
  eq("dealer collects setting matches the payment anyway", applied, 4000)
end

do
  local session = Debts.NewTrade()
  Debts.TradeShow(session, "Bob-Area52", 10000)
  Debts.TradeMoney(session, 2500)
  Debts.TradeAccept(session, true, true)
  Debts.TradeInfoMessage(session, "Trade complete.")
  local _, received = Debts.TradeClosed(session, 12500)
  eq("completed trade counts the gold received", received, 2500)

  session = Debts.NewTrade()
  Debts.TradeShow(session, "Bob-Area52", 10000)
  Debts.TradeMoney(session, 2500)
  Debts.TradeInfoMessage(session, "Trade cancelled.")
  _, received = Debts.TradeClosed(session, 10000)
  eq("cancelled trade does not count gold", received, 0)
end

do
  local pending = Debts.ScanMail({
    { index = 1, sender = "Bob-Area52", money = 50000000 },
  }, {})
  eq("mailbox scan finds incoming gold", #pending, 1)
  eq("mailbox scan keeps the sender", pending[1].sender, "Bob-Area52")
  ok("unopened mail is not marked taken", pending[1].taken == false)
end

do
  local list = { makeDebt("debt-1") }
  ok("manual paid works", Debts.SetStatus(list, "debt-1", Debts.STATUS.PAID))
  eq("manual paid clears the remaining amount", Debts.Remaining(list[1]), 0)
  ok("manual unpaid works", Debts.SetStatus(list, "debt-1", Debts.STATUS.UNPAID))
  eq("manual unpaid restores the full amount", Debts.Remaining(list[1]), 5000)
  local partialOk, partialErr = Debts.SetStatus(list, "debt-1", Debts.STATUS.PARTIAL, 1500)
  ok("manual partial works", partialOk == true, partialErr)
  eq("manual partial stores the paid amount", list[1].paid, 1500)
  ok("manual forgive works", Debts.SetStatus(list, "debt-1", Debts.STATUS.FORGIVEN))
  eq("forgiven debt has nothing remaining", Debts.Remaining(list[1]), 0)
end

do
  eq("deadline default is 7", Debts.ClampDeadlineDays(nil), 7)
  eq("deadline cannot go below 1", Debts.ClampDeadlineDays(0), 1)
  eq("deadline cannot go above 30", Debts.ClampDeadlineDays(90), 30)

  local debt = makeDebt("debt-1", START)
  ok("1 day deadline is overdue after a day", Debts.IsOverdue(debt, START + DAY, 1))
  ok("1 day deadline is not overdue before a day", not Debts.IsOverdue(debt, START + DAY - 1, 1))
  ok("7 day deadline is overdue after a week", Debts.IsOverdue(debt, START + 7 * DAY, 7))
  ok("7 day deadline is not overdue after 6 days", not Debts.IsOverdue(debt, START + 6 * DAY, 7))
  ok("30 day deadline is overdue after 30 days", Debts.IsOverdue(debt, START + 30 * DAY, 30))
  ok("30 day deadline is not overdue after 29 days", not Debts.IsOverdue(debt, START + 29 * DAY, 30))
end

do
  local list = { makeDebt("debt-1", START) }
  local pending = Debts.PendingAutoAdds(list, START + 7 * DAY, 7, true, { dealerRealm = "Area52" })
  eq("overdue unpaid debt is auto-added when the toggle is on", #pending, 1)
  pending = Debts.PendingAutoAdds(list, START + 7 * DAY, 7, false, { dealerRealm = "Area52" })
  eq("auto-add toggle off skips automatic bans", #pending, 0)
  local suggestions = Debts.PendingSuggestions(list, START + 7 * DAY, 7, false, { dealerRealm = "Area52" })
  eq("auto-add toggle off still offers a one-click suggestion", #suggestions, 1)

  list[1].paid = 1000
  Debts.RefreshStatus(list[1])
  pending = Debts.PendingAutoAdds(list, START + 7 * DAY, 7, true, { dealerRealm = "Area52" })
  eq("partial payments still count as unpaid for the deadline", #pending, 1)
end

do
  local list = { makeDebt("debt-1", START) }
  local kurtList = {}
  KurtList.Add(kurtList, "Bob-Area52", Debts.AutoAddReason(list[1]), "Area52")
  list[1].autoListed = true
  ok("auto-add puts the loser on the Kurt List", KurtList.IsBanned(kurtList, "Bob-Area52", "Area52"))

  KurtList.Remove(kurtList, "Bob-Area52", "Area52")
  Debts.RecordDealerUnban(list, "Bob-Area52", "Area52")
  ok("dealer unban marks the debt as dealer override", list[1].dealerOverride == true)
  ok("dealer unban removes the Kurt List entry", not KurtList.IsBanned(kurtList, "Bob-Area52", "Area52"))

  local pending = Debts.PendingAutoAdds(list, START + 8 * DAY, 7, true, { dealerRealm = "Area52" })
  eq("same debt is not auto-added again after a dealer override", #pending, 0)

  list[#list + 1] = makeDebt("debt-2", START + 9 * DAY)
  pending = Debts.PendingAutoAdds(list, START + 16 * DAY, 7, true, { dealerRealm = "Area52" })
  eq("a new unpaid debt can auto-add the player again", #pending, 1)
  eq("the new auto-add is the new debt", pending[1].id, "debt-2")
end

do
  local list = { makeDebt("debt-1", START) }
  local exempt = {}
  Debts.SetNeverAutoBan(exempt, "Bob-Area52", true, "Area52")
  local pending = Debts.PendingAutoAdds(list, START + 7 * DAY, 7, true, {
    dealerRealm = "Area52",
    neverAutoBan = exempt,
  })
  eq("never auto-ban skips the overdue debt", #pending, 0)

  local kurtList = {}
  KurtList.Add(kurtList, "Bob-Area52", "Didn't pay", "Area52")
  ok("dealer can still manually ban a never-auto-ban player", KurtList.IsBanned(kurtList, "Bob-Area52", "Area52"))
end

do
  local list = { makeDebt("debt-1") }
  local kurtList = {}
  KurtList.Add(kurtList, "Bob-Area52", "Didn't pay", "Area52")

  local paid = Debts.ApplyRemoteMessage(list, "PAID:debt-1", "Alice-Area52", "Area52")
  ok("winner confirmation marks the debt paid", paid.ok == true)
  eq("winner confirmation sets paid status", list[1].status, Debts.STATUS.PAID)
  ok("winner confirmation does not change the Kurt List", paid.changedKurtList == false)
  ok("paid player stays on the Kurt List until the dealer unbans", KurtList.IsBanned(kurtList, "Bob-Area52", "Area52"))
  eq("winner confirmation offers a one-click unban prompt", paid.promptUnban, "Bob-Area52")

  local stranger = Debts.ApplyRemoteMessage({ makeDebt("debt-2") }, "PAID:debt-2", "Mallory-Area52", "Area52")
  ok("someone who is not the winner cannot confirm payment", stranger.ok == false)

  local banMsg = Debts.ApplyRemoteMessage(list, "BAN:Bob-Area52", "Alice-Area52", "Area52")
  ok("remote ban messages are ignored", banMsg.ok == false)
  local unbanMsg = Debts.ApplyRemoteMessage(list, "UNBAN:Bob-Area52", "Alice-Area52", "Area52")
  ok("remote unban messages are ignored", unbanMsg.ok == false)
  ok("Kurt List is unchanged after remote ban and unban messages", KurtList.IsBanned(kurtList, "Bob-Area52", "Area52"))
  ok("remote players cannot change the Kurt List", Debts.RemoteMayChangeKurtList() == false)
end

do
  local list = {
    makeDebt("debt-1", START, "Bob-Area52", "Alice-Area52", 5000),
    makeDebt("debt-2", START, "Cara-Area52", "Alice-Area52", 2000),
  }
  Debts.ApplyPayment(list, "Bob-Area52", 1500, {
    dealerName = "Alice-Area52",
    dealerRealm = "Area52",
  })
  local totals = Debts.PlayerTotals(list, "Area52")
  eq("owed total tracks remaining gold", totals["bob-area52"].owed, 3500)
  eq("paid total tracks gold already received", totals["bob-area52"].paid, 1500)
  eq("unpaid player still shows the full owed amount", totals["cara-area52"].owed, 2000)
end

io.stdout:write(string.format("\n%d passed, %d failed\n", passed, failed))
if failed > 0 then
  os.exit(1)
end
