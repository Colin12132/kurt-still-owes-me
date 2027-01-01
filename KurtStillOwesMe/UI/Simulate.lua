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
local entryLeft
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
  local function run(label, fn)
    if not fn then
      return
    end
    local ok, err = pcall(fn)
    if not ok then
      Runner.lastError = label .. ": " .. tostring(err)
    end
  end
  run("UI", ns.UI and ns.UI.Refresh)
  run("Gambler", ns.GamblerUI and ns.GamblerUI.Refresh)
  run("Popup", ns.WagerPopup and ns.WagerPopup.Refresh)
  run("LootRoll", ns.LootRollPopup and ns.LootRollPopup.Refresh)
end

local ending = false
Runner.holdTabEnd = false

function Runner.EndSimulation(reason)
  -- Always clear sim state. A stalled or half-started sim must still stop.
  ending = true
  generation = generation + 1
  Runner.suppressPopupEnd = true
  Runner.holdTabEnd = false
  if sim and sim.engine and sim.engine.Reset then
    sim.engine:Reset()
  end
  sim = nil
  entryLeft = nil
  Runner.phase = "idle"
  Runner.pendingTimers = 0
  if ns.gamblerSession and ns.gamblerSession.simulation then
    ns.gamblerSession = ns.Gambler and ns.Gambler.NewSession and ns.Gambler.NewSession() or { active = false, state = "idle" }
  end
  if ns.WagerPopup and ns.WagerPopup.GetFrame and ns.WagerPopup.GetFrame() then
    ns.WagerPopup.GetFrame():Hide()
  end
  if ns.LootRollPopup and ns.LootRollPopup.Hide then
    ns.LootRollPopup.Hide()
  end
  if reason ~= "finished" and _G.KSOMWinnerPopup then
    _G.KSOMWinnerPopup:Hide()
  end
  if reason ~= "quiet" and reason ~= "finished" then
    printSim("Stopped.")
  elseif reason == "finished" then
    printSim("Finished. Dealer controls restored.")
  end
  refresh()
  if ns.UI and ns.UI.RefreshDealerControls then
    ns.UI.RefreshDealerControls()
  end
  Runner.suppressPopupEnd = false
  ending = false
end

function Runner.IsActive()
  return sim ~= nil and sim.engine ~= nil
end

function Runner.Engine()
  return sim and sim.engine or nil
end

function Runner.GamblerSession()
  if not sim or not sim.engine then
    return nil
  end
  syncGambler()
  return sim.gamblerSession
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
  if not Simulate.GamblerSessionFromEngine then
    return
  end
  local settings = Database.Settings()
  local session = Simulate.GamblerSessionFromEngine(sim.engine, {
    casinoName = settings.casinoName,
    dealerName = settings.dealerName,
    dealerTitle = settings.dealerTitle,
    entryLeft = entryLeft,
    entrySeconds = Simulate.ENTRY_SECONDS,
  })
  sim.gamblerSession = session
  ns.gamblerSession = session
end

function Runner.SetBotCount(count)
  botCount = Simulate.ClampBots(count)
  return botCount
end

local function later(delay, token, fn)
  Runner.pendingTimers = (Runner.pendingTimers or 0) + 1
  local function run()
    Runner.pendingTimers = math.max(0, (Runner.pendingTimers or 1) - 1)
    if token ~= generation or not sim then
      return
    end
    local ok, err = pcall(fn)
    if not ok then
      Runner.lastError = tostring(err)
    end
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
  local pending = Simulate.PendingBotNames and Simulate.PendingBotNames(engine, playerName()) or engine:GetPendingRollers()
  local me = playerName()
  for i = 1, #pending do
    if pending[i] ~= me and not Simulate.IsOwnMessage(pending[i], me) then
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

local function rollOneBot(engine, name)
  local maxRoll = engine.wager
  if engine.mode == Engine.MODE.DEATHROLL then
    maxRoll = engine.currentMax or engine.wager
  end
  local preset = Simulate.BotPresetRoll and Simulate.BotPresetRoll(Simulate.BotIndex(name), maxRoll, sim.playerLoses)
  local status = Simulate.ApplyRoll(engine, name, preset or Simulate.BotRoll(maxRoll))
  if status ~= "recorded" and status ~= "duplicate" then
    Simulate.ApplyRoll(engine, name, Simulate.BotRoll(maxRoll))
  end
  printSim(name .. " rolled locally.")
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
  rollOneBot(engine, name)
  if engine:GetState() == Engine.STATE.COMPLETE then
    finishIfDone()
    return
  end
  refresh()
  later(Simulate.BOT_ROLL_GAP or 0.7, generation, autoRollBots)
end

local function runWatchdog()
  if not sim or not sim.engine then
    return
  end
  local engine = sim.engine
  local state = engine:GetState()
  if state ~= Engine.STATE.ROLLING and state ~= Engine.STATE.TIEBREAKER then
    finishIfDone()
    return
  end
  local pending = Simulate.PendingBotNames(engine, playerName())
  if #pending == 0 then
    refresh()
    return
  end
  printSim("Watchdog rolling " .. table.concat(pending, ", ") .. ".")
  Simulate.ForcePendingBotRolls(engine, playerName(), sim.playerLoses)
  if engine:GetState() == Engine.STATE.COMPLETE then
    finishIfDone()
    return
  end
  refresh()
  -- A tie-break can leave bots waiting again. Give the normal chain a moment,
  -- then force any leftover bot so the sim cannot hang.
  later(Simulate.WATCHDOG_EXTRA or 2, generation, runWatchdog)
end

local function scheduleWatchdog(firstDelay)
  local bots = sim and sim.bots or botCount
  local delay = Simulate.WatchdogDelay and Simulate.WatchdogDelay(bots, firstDelay) or ((firstDelay or 0.6) + 2)
  later(delay, generation, runWatchdog)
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
    later(Simulate.FIRST_BOT_DELAY or 0.6, generation, autoRollBots)
    scheduleWatchdog(Simulate.FIRST_BOT_DELAY or 0.6)
  end
  finishIfDone()
  return status == "recorded"
end

function Runner.DealerRoll()
  return Runner.PlayerRoll()
end

function Runner.Stop()
  ending = false
  Runner.EndSimulation("stopped")
end

function Runner.EntrySecondsLeft()
  if not Runner.IsActive() then
    return nil
  end
  return entryLeft
end

local function playerJoined(engine)
  if not engine or not engine.GetEntrantNames then
    return false
  end
  local me = playerName()
  local names = engine:GetEntrantNames()
  for i = 1, #names do
    if Simulate.IsOwnMessage(names[i], me) then
      return true
    end
  end
  return false
end

function Runner.PlayerJoin()
  if not Runner.IsActive() then
    return false
  end
  local status = sim.engine:HandleChat(playerName(), "1")
  if status == "entered" then
    printSim("You joined.")
  end
  refresh()
  return status == "entered" or status == "duplicate"
end

function Runner.PlayerLeave()
  if not Runner.IsActive() then
    return false
  end
  local status = sim.engine:HandleChat(playerName(), "-1")
  if status == "left" or status == "forfeit" then
    printSim("You left.")
  end
  refresh()
  return status == "left" or status == "forfeit"
end

function Runner.HandlePlayerChat(event, message, sender)
  if not Runner.IsActive() then
    return "ignored"
  end
  local status = Simulate.HandlePlayerChat(sim.engine, event, message, sender, playerName())
  if status == "entered" then
    printSim("You joined.")
    refresh()
  elseif status == "left" or status == "forfeit" then
    printSim("You left.")
    refresh()
  end
  return status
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
  sim = { engine = engine, bots = botCount, playerLoses = (botCount % 2 == 0) and botCount > 0 }
  entryLeft = Simulate.ENTRY_SECONDS
  Runner.phase = "entries"
  Runner.pendingTimers = 0
  printSim("Local round started as " .. (view == "dealer" and "Dealer" or "Gambler") .. ". No chat, stats, or debts will be saved.")
  -- Schedule the scripted round before any UI refresh. A pop-up error must not
  -- leave the sim sitting in entries with no bots and no close timer.
  -- Gambler view still seats the player automatically so the preview can roll.
  -- Dealer view waits for the player's own "1", or the Join button.
  if view == "gambler" then
    later(0.4, token, function()
      engine:HandleChat(playerName(), "1")
      printSim("You joined.")
      refresh()
    end)
  else
    printSim("Type 1 or click Join to enter. Other players' chat is ignored.")
  end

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

  local closeAt = Simulate.ENTRY_SECONDS
  local lastJoin = 0.4 + bots * 0.35
  if lastJoin + 1 > closeAt then
    closeAt = lastJoin + Simulate.ENTRY_SECONDS
  end
  entryLeft = math.ceil(closeAt)
  local function tickCountdown(left)
    if left <= 0 then
      return
    end
    later(1, token, function()
      entryLeft = left - 1
      refresh()
      tickCountdown(left - 1)
    end)
  end
  tickCountdown(entryLeft)

  later(closeAt, token, function()
    local entrants = engine.GetEntrantNames and engine:GetEntrantNames() or {}
    if #entrants == 0 then
      printSim("Nobody joined. Simulation cancelled.")
      Runner.EndSimulation("error")
      return
    end
    local started, startErr = engine:StartRolls()
    if not started then
      printSim(startErr or "Could not start rolls.")
      Runner.EndSimulation("error")
      return
    end
    entryLeft = nil
    Runner.phase = "rolling"
    if playerJoined(engine) then
      printSim("Entries closed. Click the dice to roll.")
      refresh()
    else
      -- The dealer stayed out, so the bots play the round without a player roll.
      printSim("You did not join. The bots are rolling.")
      refresh()
      autoRollBots()
      scheduleWatchdog(0)
    end
  end)

  -- Sync the fake-dealer gambler session before any refresh. A refresh against
  -- the idle chat session hides the wager pop-up, and that hide stops the sim.
  Runner.suppressPopupEnd = true
  syncGambler()
  if view == "gambler" and ns.UI and ns.UI.SelectTab then
    Runner.holdTabEnd = true
    local ok, err = pcall(ns.UI.SelectTab, "gambler")
    Runner.holdTabEnd = false
    if not ok then
      Runner.lastError = "SelectTab: " .. tostring(err)
    end
  end
  if ns.WagerPopup and ns.WagerPopup.RoundOpened then
    local ok, err = pcall(ns.WagerPopup.RoundOpened)
    if not ok then
      Runner.lastError = "Popup: " .. tostring(err)
    end
  end
  refresh()
  Runner.suppressPopupEnd = false
  return true
end

function Runner.DebugStatus()
  local engine = sim and sim.engine
  local names = {}
  if engine and engine.GetEntrantNames then
    names = engine:GetEntrantNames()
  end
  local session = sim and sim.gamblerSession
  return {
    active = Runner.IsActive(),
    view = view,
    phase = engine and engine.GetState and engine:GetState() or "IDLE",
    bots = botCount,
    entryLeft = entryLeft,
    timers = Runner.pendingTimers or 0,
    entrants = names,
    gamblerEntrants = session and session.entrants or {},
    lastError = Runner.lastError,
  }
end

return Runner
