---The server side of echolocation XP in multiplayer (EcholocationSkill.award): a client sends one command per
---pulse, and the server grants the XP. A client could send them faster than it can pulse, so each player gets at most
---one grant of each kind (a click's, an automatic pulse's) about as often as they can pulse that way (minInterval), and
---only while blind.
local Log = require("TotalBlindness/Log")
local Settings = require("TotalBlindness/Settings")
local BlindnessManager = require("TotalBlindness/BlindnessManager")
local EcholocationSkill = require("TotalBlindness/EcholocationSkill")

local EchoServer = {}

local JITTER = 0.75 -- commands may arrive closer together than they were sent: this share of the gap passes

local lastGrant = { click = {}, automatic = {} } -- kind -> player -> ms of the last grant

---Pure: whether a grant at `now` respects the minimum interval after `last`.
function EchoServer.allowed(last, now, minInterval)
    return last == nil or now - last >= minInterval
end

---The shortest gap (ms) the server accepts between two grants of one kind: a little under the pause between clicks
---(EchoClickCooldown), or the automatic interval's minimum (EchoAutoMinInterval).
function EchoServer.minInterval(automatic)
    local seconds = automatic and Settings.get("EchoAutoMinInterval") or Settings.get("EchoClickCooldown")
    return seconds * 1000 * JITTER
end

---Events.OnClientCommand(module, command, player, args)
function EchoServer.onClientCommand(module, command, player, args)
    if module ~= EcholocationSkill.COMMAND_MODULE or command ~= EcholocationSkill.COMMAND_XP or player == nil then
        return
    end
    local now = getTimestampMs()
    local automatic = args ~= nil and args.automatic == true
    local grants = automatic and lastGrant.automatic or lastGrant.click
    if not BlindnessManager.isActive(player) or not EchoServer.allowed(grants[player], now,
        EchoServer.minInterval(automatic)) then
        return
    end
    grants[player] = now
    local ok, err = pcall(EcholocationSkill.grant, player, automatic)
    if not ok then
        Log.error("echolocation XP for " .. tostring(player:getUsername()) .. " failed: " .. tostring(err))
    end
end

Events.OnClientCommand.Add(EchoServer.onClientCommand)

return EchoServer
