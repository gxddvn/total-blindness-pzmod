---Echoes of the running engine of the car a blind player sits in (design D15). «від звуку та вібрації двигуна машини
---йдуть імпульси та вібрація ... від заведенної машини постійно має йти ехо ... але щоб не було абьюзу, треба різати
---круг обзору, наче втрачається фокус» (the owner, 2026-10-21). While the engine runs, the car sends a pulse of its own
---every half second, more often as it goes faster (Config.engine), reaching only EchoEngineRadius tiles past its body
---(sandbox, 4 by default), and never further than the player's own echolocation; every other pulse of theirs in that
---car, the click's too, reaches no further (limit). The engine's pulses make no noise of their own (the engine is loud
---enough) and give no experience; driver and passengers have them alike, standing or driving. The car itself goes with
---the player: pulses leave it out (EcholocationScan) and PlayerAvatar draws it where it is.
local Config = require("TotalBlindness/Config")
local Log = require("TotalBlindness/Log")
local Settings = require("TotalBlindness/Settings")
local BlindnessManager = require("TotalBlindness/BlindnessManager")
local EcholocationSkill = require("TotalBlindness/EcholocationSkill")
local EchoPulse = require("TotalBlindness/EchoPulse")

local EngineEcho = {}

local lastPulse = {} -- playerIndex -> ms of the engine's last pulse
-- Each switches itself off alone, logged once: an engine pulse failing (anywhere in the capture) keeps the limit on.
local pulseFailed, limitFailed = false, false

---Pure: ms between the engine's pulses at `kmh` (forwards or in reverse): restMs standing, fastMs at fastKmh and
---faster, in proportion between.
function EngineEcho.interval(kmh, settings)
    local share = math.min(1, math.abs(kmh or 0) / settings.fastKmh)
    return settings.restMs + (settings.fastMs - settings.restMs) * share
end

---Pure: how far a pulse sent in a running car reaches: `extra` tiles past the body of a car `halfLength` tiles from
---its middle to either end, and never further than `range`, the player's own.
function EngineEcho.radius(halfLength, extra, range)
    return math.min(range, halfLength + math.max(0, extra))
end

-- The car the player sits in with its engine running (BaseVehicle.isEngineRunning, vanilla Vehicles.lua), else nil.
local function runningCar(player)
    local vehicle = player:getVehicle()
    if vehicle ~= nil and vehicle:isEngineRunning() then
        return vehicle
    end
    return nil
end

-- Half the car's length: its script extents, as VehicleShape takes its footprint (z is the length).
local function halfLength(vehicle)
    return vehicle:getScript():getExtents():z() / 2
end

local function limited(player, range)
    local vehicle = runningCar(player)
    if vehicle == nil then
        return range
    end
    return EngineEcho.radius(halfLength(vehicle), Settings.get("EchoEngineRadius"), range)
end

---How far a pulse of the player's may reach now: `range`, or less in a car with its engine running.
---@param player IsoPlayer
---@param range number tiles their echolocation reaches (EcholocationSkill.range)
function EngineEcho.limit(player, range)
    if limitFailed then
        return range
    end
    local ok, result = pcall(limited, player, range)
    if ok then
        return result
    end
    limitFailed = true
    Log.error("cutting pulses in a running car failed and is switched off: " .. tostring(result))
    return range
end

local function tick(player, playerIndex)
    local vehicle = runningCar(player)
    if vehicle == nil then
        lastPulse[playerIndex] = nil -- the next start of an engine pulses at once
        return
    end
    local now = getTimestampMs()
    local last = lastPulse[playerIndex]
    if last ~= nil and now - last < EngineEcho.interval(vehicle:getCurrentSpeedKmHour(), Config.engine) then
        return
    end
    lastPulse[playerIndex] = now
    local radius = EngineEcho.radius(halfLength(vehicle), Settings.get("EchoEngineRadius"),
        EcholocationSkill.range(player))
    EchoPulse.send(player, radius, true, "engine", vehicle:getX(), vehicle:getY(), vehicle:getZ())
end

---OnPlayerUpdate: the engine's pulses for a blind player in a car whose engine runs. A failure is logged once and
---switches them off; the limit stays.
---@param player IsoPlayer
function EngineEcho.update(player)
    if pulseFailed then
        return
    end
    local playerIndex = player:getPlayerNum()
    if player:isDead() or not BlindnessManager.isActive(player) then
        lastPulse[playerIndex] = nil
        return
    end
    local ok, err = pcall(tick, player, playerIndex)
    if not ok then
        pulseFailed = true
        Log.error("echoes of a running engine failed and are switched off: " .. tostring(err))
    end
end

---Tests only: forget that a part failed.
function EngineEcho._resetFailures()
    pulseFailed, limitFailed = false, false
end

---@param playerIndex integer
function EngineEcho.reset(playerIndex)
    lastPulse[playerIndex] = nil
end

return EngineEcho
