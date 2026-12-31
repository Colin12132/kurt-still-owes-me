-- Dealer-tab simulation runner. Drives a local engine and the real pop-ups.

local addonName, ns = ...
ns = ns or {}

local Compat = ns.Compat
local Database = ns.Database
local Engine = ns.Engine
local Simulate = ns.Simulate

local Runner = {}
ns.SimulateUI = Runner

local sim
local botCount = 0
local view = "gambler"
local generation = 0
local syncGambler

local function playerName()
  if Compat and Compat.PlayerFullName then
    return Compat.PlayerFullName()
  end
  if UnitName then
    return UnitName("player")
  end
  return "Dealer"
end

local function printSim(text)
  if Compat and Compat.Print then
    Compat.Print("SIMULATION: " .. tostring(text))
  end
end

local function refresh()
  syncGambler()
  if ns.UI and ns.UI.Refresh then
    ns.UI.Refresh()
  end
  if ns.GamblerUI and ns.GamblerUI.Refresh then
    ns.GamblerUI.Refresh()
  end
  if ns.WagerPopup and ns.WagerPopup.Refresh then
    ns.WagerPopup.Refresh()
  end
end

local ending = false
Runner.holdTabEnd = false

function Runner.EndSimulation(reason)
  if ending then
    return
  end
  if not sim and not (ns.gamblerSession and ns.gamblerSession.simulation) then
    return
  end
  ending = true
  generation = generation + 1
  if sim and sim.engine then
    sim.engine:Reset()
  end
  sim = nil
  if ns.gamblerSession and ns.gamblerSession.simulation then
    ns.gamblerSession = ns.Gambler and ns.Gambler.NewSession and ns.Gambler.NewSession() or { active = false, state = "idle" }
  end
  if ns.WagerPopup and ns.WagerPopup.GetFrame and ns.WagerPopup.GetFrame() then
    ns.WagerPopup.GetFrame():Hide()
  end
  if reason ~= "finished" and _G.KSOMWinnerPopup then
    _G.KSOMWinnerPopup:Hide()
  end
  if reason ~= "quiet" then
    printSim(reason == "finished" and "Finished. Dealer controls restored." or "Stopped.")
  end
  refresh()
  if ns.UI and ns.UI.RefreshDealerControls then
    ns.UI.RefreshDealerControls()
  end
  ending = false
end

function Runner.IsActive()
  return sim ~= nil and sim.engine ~= nil
end

function Runner.Engine()
  return sim and sim.engine or nil
end

function Runner.BotCount()
  return botCount
end

function Runner.View()
  return view
end

function Runner.SetView(nextView)
  view = nextView == "dealer" and "dealer" or "gambler"
  return view
end

syncGambler = function()
  if not sim or not sim.engine or view ~= "gambler" then
    return
  end
  local Gambler = ns.Gambler
  if not Gambler or not Gambler.SessionFromDealer then
    return
  end
  local snapshot = sim.engine:GetSnapshot()
  local session = Gambler.SessionFromDealer(snapshot)
  session.simulation = true
  session.casinoName = Database.Settings().casinoName
  session.dealerName = Database.Settings().dealerName
  session.wager = snapshot.wager
  session.range = snapshot.wager
  session.result = snapshot.result
  if snapshot.state == "COMPLETE" then
    session.state = "complete"
    session.active = false
  elseif snapshot.state ~= "IDLE" then
    session.active = true
  end
  ns.gamblerSession = session
end

function Runner.SetBotCount(count)
  botCount = Simulate.ClampBots(count)
  return botCount
end

local function later(delay, token, fn)
  local function run()
    if token ~= generation or not sim then
      return
    end
    fn()
  end
  if Compat and Compat.After then
    Compat.After(delay, run)
  else
    run()
  end
end

local function finishIfDone()
  if not sim or not sim.engine then
    return
  end
  if sim.engine:GetState() ~= Engine.STATE.COMPLETE then
    refresh()
    return
  end
  local result = sim.engine.result
  printSim("Round complete. Nothing was recorded.")
  if ns.WinnerPopup and ns.WinnerPopup.ShowResult and result then
    ns.WinnerPopup.ShowResult(result)
  end
  Runner.EndSimulation("finished")
end

local function nextBotName(engine)
  local pending = engine:GetPendingRollers()
  local me = playerName()
  for i = 1, #pending do
    if pending[i] ~= me then
      if engine.mode ~= Engine.MODE.DEATHROLL then
        return pending[i]
      end
      local turn = engine.currentTurn and engine.entrants[engine.currentTurn]
      if turn and turn.name == pending[i] then
        return pending[i]
      end
    end
  end
  return nil
end

local function autoRollBots()
  if not sim or not sim.engine then
    return
  end
  local engine = sim.engine
  local state = engine:GetState()
  if state ~= Engine.STATE.ROLLING and state ~= Engine.STATE.TIEBREAKER then
    finishIfDone()
    return
  end
  local name = nextBotName(engine)
  if not name then
    refresh()
    return
  end
  local maxRoll = engine.wager
  if engine.mode == Engine.MODE.DEATHROLL then
    maxRoll = engine.currentMax or engine.wager
  end
  Simulate.ApplyRoll(engine, name, Simulate.BotRoll(maxRoll))
  printSim(name .. " rolled locally.")
  if engine:GetState() == Engine.STATE.COMPLETE then
    finishIfDone()
    return
  end
  refresh()
  later(0.7, generation, autoRollBots)
end

function Runner.PlayerRoll()
  if not Runner.IsActive() then
    return false
  end
  local engine = sim.engine
  local state = engine:GetState()
  if state ~= Engine.STATE.ROLLING and state ~= Engine.STATE.TIEBREAKER then
    return false
  end
  local maxRoll = engine.wager
  if engine.mode == Engine.MODE.DEATHROLL then
    maxRoll = engine.currentMax or engine.startRoll or engine.wager
  end
  local roll = Simulate.DealerRoll(maxRoll, engine.mode == Engine.MODE.DEATHROLL)
  local status = Simulate.ApplyRoll(engine, playerName(), roll)
  printSim(string.format("Local roll %d. No /roll was sent.", roll))
  refresh()
  if engine:GetState() ~= Engine.STATE.COMPLETE then
    later(0.6, generation, autoRollBots)
  end
  finishIfDone()
  return status == "recorded"
end

function Runner.DealerRoll()
  return Runner.PlayerRoll()
end

function Runner.Stop()
  Runner.EndSimulation("stopped")
end

function Runner.Start()
  local real = ns.engine
  if real and Simulate.RealRoundActive(real:GetState()) then
    printSim("Finish or cancel the real round first.")
    return false
  end
  if Runner.IsActive() then
    Runner.EndSimulation("quiet")
  end
  generation = generation + 1
  local token = generation
  local settings = Database.Settings()
  local engine = Engine.new({
    rollFormat = real and real.rollFormat or (Compat and Compat.GetRollFormat and Compat.GetRollFormat()),
    simulation = true,
  })
  local forFun = settings.forFun == true
  local wager = forFun and (settings.funRollRange or Engine.DEFAULT_FUN_RANGE) or (settings.defaultWager or Engine.DEFAULT_WAGER)
  local ok, err = engine:OpenEntries(wager, settings.lastChannel or "RAID", forFun, {
    mode = settings.gameMode,
    startRoll = settings.deathrollStart,
    firstMode = "order",
  })
  if not ok then
    printSim(err or "Could not start.")
    return false
  end
  engine.simulation = true
  sim = { engine = engine, bots = botCount }
  printSim("Local round started as " .. (view == "dealer" and "Dealer" or "Gambler") .. ". No chat, stats, or debts will be saved.")
  if view == "gambler" and ns.UI and ns.UI.SelectTab then
    Runner.holdTabEnd = true
    ns.UI.SelectTab("gambler")
    Runner.holdTabEnd = false
  end
  if ns.WagerPopup and ns.WagerPopup.RoundOpened then
    ns.WagerPopup.RoundOpened()
  end
  refresh()

  later(0.4, token, function()
    engine:HandleChat(playerName(), "1")
    printSim("You joined.")
    refresh()
  end)

  local bots = botCount
  if engine.mode == Engine.MODE.DEATHROLL and bots > 1 then
    bots = 1
    printSim("Deathroll uses at most one bot.")
  end
  for i = 1, bots do
    later(0.4 + i * 0.35, token, function()
      local name = Simulate.BotName(i)
      engine:HandleChat(name, "1")
      printSim(name .. " joined.")
      refresh()
    end)
  end

  later(Simulate.ENTRY_SECONDS, token, function()
    local started, startErr = engine:StartRolls()
    if not started then
      printSim(startErr or "Could not start rolls.")
      Runner.EndSimulation("error")
      return
    end
    printSim("Entries closed. Click the dice to roll.")
    refresh()
  end)
  return true
end

return Runner
