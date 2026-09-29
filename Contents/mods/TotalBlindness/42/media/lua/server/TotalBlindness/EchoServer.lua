---The server side of echolocation XP in multiplayer (EcholocationSkill.award): a client sends one command per
---pulse, and the server grants the XP. A client could send them faster than it can pulse, so each player
---gets at most one grant per MIN_INTERVAL_MS (the manual cooldown is longer), and only while blind.
local Log = require("TotalBlindness/Log")
local BlindnessManager = require("TotalBlindness/BlindnessManager")
local EcholocationSkill = require("TotalBlindness/EcholocationSkill")

local EchoServer = {}

local MIN_INTERVAL_MS = 1000

local lastGrant = {} -- player -> ms of the last grant

---Pure: whether a grant at `now` respects the minimum interval after `last`.
function EchoServer.allowed(last, now, minInterval)
    return last == nil or now - last >= minInterval
end

---Events.OnClientCommand(module, command, player, args)
function EchoServer.onClientCommand(module, command, player, args)
    if module ~= EcholocationSkill.COMMAND_MODULE or command ~= EcholocationSkill.COMMAND_XP or player == nil then
        return
    end
    local now = getTimestampMs()
    if not BlindnessManager.isActive(player) or not EchoServer.allowed(lastGrant[player], now, MIN_INTERVAL_MS) then
        return
    end
    lastGrant[player] = now
    local ok, err = pcall(EcholocationSkill.grant, player, args ~= nil and args.automatic == true)
    if not ok then
        Log.error("echolocation XP for " .. tostring(player:getUsername()) .. " failed: " .. tostring(err))
    end
end

Events.OnClientCommand.Add(EchoServer.onClientCommand)

return EchoServer
