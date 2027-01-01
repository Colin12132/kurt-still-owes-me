-- Real-round chat join routing for Kurt Owes Me Gold.
-- No WoW UI APIs: this file can be loaded and unit-tested outside the game.
-- A simulation may watch chat only while it is running and no real round is open.

local ChatJoin = {}

local REAL_ROUND = {
  ACCEPTING_ENTRIES = true,
  ROLLING = true,
  TIEBREAKER = true,
}

function ChatJoin.RealRoundOpen(state)
  return REAL_ROUND[state] == true
end

-- Sim interception is off unless a sim is actually running and the real
-- dealer engine is idle. A stale sim flag must not eat a real "1".
function ChatJoin.ShouldUseSim(simActive, realState)
  return simActive == true and not ChatJoin.RealRoundOpen(realState)
end

function ChatJoin.CleanMessage(message)
  if type(message) ~= "string" then
    return ""
  end
  return (message:gsub("^%s+", ""):gsub("%s+$", ""))
end

-- Keep both "Name" and "Name-Realm". The engine matches either form.
function ChatJoin.SenderName(sender)
  if type(sender) ~= "string" then
    return nil
  end
  sender = ChatJoin.CleanMessage(sender)
  if sender == "" then
    return nil
  end
  return sender
end

function ChatJoin.ApplyRealJoin(engine, message, sender)
  if not engine or not engine.HandleChat then
    return "ignored"
  end
  local name = ChatJoin.SenderName(sender)
  if not name then
    return "ignored"
  end
  return engine:HandleChat(name, ChatJoin.CleanMessage(message))
end

local addonName, ns = ...
if type(ns) == "table" then
  ns.ChatJoin = ChatJoin
else
  _G.KSOM_ChatJoin = ChatJoin
end

return ChatJoin
