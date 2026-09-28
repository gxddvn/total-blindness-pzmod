---Passive hearing: what a blind player notices without clicking (design Q5). Each heard sound becomes a
---faint marker near its source, never an exact outline or a tracker (spec §21, §22).
---Two sources:
---  * world sounds: the engine's noise events (Events.OnWorldSound), e.g. doors, gunshots, breaking glass.
---    The player's own sounds are ignored; the click has its own echo.
---  * nearby zombies: Lua gets no event for zombie voices or steps, so zombies in range are polled a few
---    times a second, and a zombie is "heard" with a chance that depends on what it is doing. This is an
---    approximation, documented in docs/technical-research.md.
---Loud or near sounds are brighter and more precise; faint or far ones are dimmer and placed with error.
local Config = require("TotalBlindness/Config")
local Log = require("TotalBlindness/Log")
local BlindnessManager = require("TotalBlindness/BlindnessManager")
local EchoEvent = require("TotalBlindness/EchoEvent")
local EchoStore = require("TotalBlindness/EchoStore")

local Hearing = {}

---Pure: how a sound is perceived at a distance.
---@param distance number tiles from the listener
---@param radius number tiles the sound carries (before the hearing multiplier)
---@param loudness number 0..1
---@param multiplier number hearing multiplier (traits)
---@return number|nil intensity 0..1, number confidence 0..1; nil when not heard
function Hearing.perceive(distance, radius, loudness, multiplier, minIntensity)
    local reach = radius * multiplier
    if reach <= 0 or distance > reach then
        return nil
    end
    local closeness = 1 - distance / reach
    local intensity = loudness * closeness
    if intensity < minIntensity then
        return nil
    end
    return intensity, closeness
end

---@return string source type for EchoEvent.sourceType
local function sourceTypeOf(source)
    if source == nil then
        return "unknown"
    elseif instanceof(source, "IsoZombie") then
        return "zombie"
    elseif instanceof(source, "IsoPlayer") then
        return "player"
    elseif instanceof(source, "BaseVehicle") then
        return "vehicle"
    elseif instanceof(source, "IsoObject") then
        return "object"
    end
    return "unknown"
end

---Adds a sound marker for the player, placed with an error that grows as confidence drops.
local function addMarker(playerIndex, x, y, z, intensity, confidence, sourceType, now)
    local settings = Config.hearing
    local jitter = settings.maxJitter * (1 - confidence)
    local event = EchoEvent.new(EchoEvent.SOUND, x + ZombRandFloat(-jitter, jitter), y + ZombRandFloat(-jitter, jitter), z,
        now, {
            intensity = intensity,
            radius = 0.3 + 0.5 * intensity + jitter * 0.5,
            duration = settings.markerMs,
            sourceType = sourceType,
            confidence = confidence,
        })
    EchoStore.add(playerIndex, event, settings.maxMarkers)
end

local worldSoundSamples = 0
local worldSoundFailed = false

local function handleWorldSound(x, y, z, radius, volume, source)
    if worldSoundSamples < 3 then
        -- The argument order comes from community event docs, not vanilla code: show real samples.
        worldSoundSamples = worldSoundSamples + 1
        Log.debug("OnWorldSound sample: x=" .. tostring(x) .. " y=" .. tostring(y) .. " z=" .. tostring(z)
            .. " radius=" .. tostring(radius) .. " volume=" .. tostring(volume) .. " source=" .. tostring(source))
    end
    local settings = Config.hearing
    local loudness = math.min(1, math.max(0.25, volume / settings.loudVolume))
    local now = getTimestampMs()
    for playerIndex = 0, 3 do
        local player = getSpecificPlayer(playerIndex)
        if player ~= nil and source ~= player and not player:isDead() and BlindnessManager.isActive(player) then
            local dx, dy = x - player:getX(), y - player:getY()
            local intensity, confidence = Hearing.perceive(math.sqrt(dx * dx + dy * dy), radius, loudness,
                BlindnessManager.hearingMultiplier(player), settings.minIntensity)
            if intensity ~= nil then
                addMarker(playerIndex, x + 0.5, y + 0.5, z, intensity, confidence, sourceTypeOf(source), now)
            end
        end
    end
end

---Events.OnWorldSound(x, y, z, radius, volume, source). A failure is logged once and switches world-sound
---markers off instead of erroring on every sound.
function Hearing.onWorldSound(x, y, z, radius, volume, source)
    if worldSoundFailed then
        return
    end
    local ok, err = pcall(handleWorldSound, x, y, z, radius, volume, source)
    if not ok then
        worldSoundFailed = true
        Log.error("world-sound hearing failed and is switched off: " .. tostring(err))
    end
end

-- Zombie polling -----------------------------------------------------------------------------------

local lastPoll = {}      -- playerIndex -> ms
local lastPositions = {} -- playerIndex -> zombie -> { x, y } at the previous poll
local lastHeard = {}     -- playerIndex -> zombie -> ms
local pollFailed = false

---Pure: chance and loudness of hearing a zombie during one poll.
---@param moved number tiles it moved since the last poll (0 if unknown)
---@param approached number tiles it got closer to the listener since the last poll
---@return number chance, number loudness
function Hearing.zombieActivity(attacking, moved, approached, distance, settings)
    if attacking then
        return settings.chanceAttacking, 1.0
    end
    if moved > 0.05 then
        if approached > 0.03 then
            return settings.chanceApproaching, 0.8
        end
        if distance <= settings.footstepRange then
            return settings.chanceMoving, 0.5
        end
        return 0, 0
    end
    return settings.chanceIdle, 0.4
end

local function pollZombies(player, playerIndex, now)
    local settings = Config.hearing
    local previousPositions = lastPositions[playerIndex] or {}
    local previousHeard = lastHeard[playerIndex] or {}
    local px, py = player:getX(), player:getY()
    local multiplier = BlindnessManager.hearingMultiplier(player)
    local range = settings.zombieRange * multiplier
    local positions, heard = {}, {}
    local objects = getCell():getObjectListForLua() -- the cell list vanilla Lua uses (DebugContextMenu.lua:601)
    for i = 0, objects:size() - 1 do
        local zombie = objects:get(i)
        if instanceof(zombie, "IsoZombie") and not zombie:isDead() then
            local zx, zy = zombie:getX(), zombie:getY()
            local dx, dy = zx - px, zy - py
            local distance = math.sqrt(dx * dx + dy * dy)
            if distance <= range then
                positions[zombie] = { zx, zy }
                heard[zombie] = previousHeard[zombie]
                local moved, approached = 0, 0
                local previous = previousPositions[zombie]
                if previous ~= nil then
                    local mx, my = zx - previous[1], zy - previous[2]
                    moved = math.sqrt(mx * mx + my * my)
                    local ox, oy = previous[1] - px, previous[2] - py
                    approached = math.sqrt(ox * ox + oy * oy) - distance
                end
                local chance, loudness = Hearing.zombieActivity(zombie:isAttacking(), moved, approached, distance,
                    settings)
                if chance > 0 and (heard[zombie] == nil or now - heard[zombie] >= settings.zombieCooldownMs)
                    and ZombRandFloat(0, 1) < chance then
                    local intensity, confidence = Hearing.perceive(distance, settings.zombieRange, loudness,
                        multiplier, settings.minIntensity)
                    if intensity ~= nil then
                        heard[zombie] = now
                        addMarker(playerIndex, zx, zy, zombie:getZ(), intensity, confidence, "zombie", now)
                    end
                end
            end
        end
    end
    -- Rebuilt every poll, so zombies that left the range are forgotten.
    lastPositions[playerIndex], lastHeard[playerIndex] = positions, heard
end

---Runs on every player update; polls nearby zombies every Config.hearing.pollMs. A failure is logged once
---and switches zombie hearing off instead of erroring every poll.
---@param player IsoPlayer
function Hearing.update(player)
    if pollFailed then
        return
    end
    local playerIndex = player:getPlayerNum()
    local now = getTimestampMs()
    if lastPoll[playerIndex] ~= nil and now - lastPoll[playerIndex] < Config.hearing.pollMs then
        return
    end
    lastPoll[playerIndex] = now
    if player:isDead() or not BlindnessManager.isActive(player) then
        return
    end
    local ok, err = pcall(pollZombies, player, playerIndex, now)
    if not ok then
        pollFailed = true
        Log.error("zombie hearing failed and is switched off: " .. tostring(err))
    end
end

---@param playerIndex integer
function Hearing.reset(playerIndex)
    lastPoll[playerIndex] = nil
    lastPositions[playerIndex] = nil
    lastHeard[playerIndex] = nil
end

return Hearing
