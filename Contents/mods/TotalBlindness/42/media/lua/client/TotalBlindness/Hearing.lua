---Passive hearing: what a blind player notices without clicking (design Q5, spec v2 §22–27). Each heard
---sound becomes an EchoEvent. What the engine says about its source decides how it is shown
---(SoundClassifier): a clearly heard, known source is recognized and captured in echolocation's language as it was
---at that moment (a skeletal figure or an abstract shape, spec v3); a faint one only gets a sign of its kind; an
---unknown one only a pulsing indicator.
---A recognized character (a zombie, an animal, a person) stays as long as it keeps being heard (HeardFigures, design D9).
---Two sources:
---  * world sounds: the engine's noise events (Events.OnWorldSound), e.g. doors, gunshots, breaking glass.
---    The player's own sounds send echoes of their own instead (OwnSounds); their vehicle's are ignored.
---  * nearby zombies: Lua gets no event for zombie voices or steps, so zombies in range are polled a few
---    times a second, and a zombie is "heard" with a chance that depends on what it is doing. This is an
---    approximation, documented in docs/technical-research.md.
---Loud or near sounds are brighter and more precise; faint or far ones are dimmer and placed with error.
local Config = require("TotalBlindness/Config")
local Log = require("TotalBlindness/Log")
local BlindnessManager = require("TotalBlindness/BlindnessManager")
local EchoEvent = require("TotalBlindness/EchoEvent")
local EchoStore = require("TotalBlindness/EchoStore")
local SoundClassifier = require("TotalBlindness/SoundClassifier")
local GeometryScanner = require("TotalBlindness/GeometryScanner")
local EcholocationScan = require("TotalBlindness/EcholocationScan")
local EchoShapes = require("TotalBlindness/EchoShapes")
local VehicleShape = require("TotalBlindness/VehicleShape")
local HeardFigures = require("TotalBlindness/HeardFigures")
local OwnSounds = require("TotalBlindness/OwnSounds")
local Projection = require("TotalBlindness/Projection")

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

---The category of a sound's source object (SoundClassifier), or nil when the engine gave none we can use.
---Doors, windows, barricades, generators and vehicles pass themselves as the source of their sounds
---(docs/game-api.md §5). IsoAnimal is an IsoPlayer, so it is checked first; player-built doors and windows
---are IsoThumpables.
---@return string|nil
function Hearing.categoryOf(source)
    if source == nil then
        return nil
    elseif instanceof(source, "IsoZombie") then
        return SoundClassifier.ZOMBIE
    elseif instanceof(source, "IsoAnimal") then
        return SoundClassifier.ANIMAL
    elseif instanceof(source, "IsoPlayer") then
        return SoundClassifier.PERSON
    elseif instanceof(source, "BaseVehicle") then
        return SoundClassifier.VEHICLE
    elseif instanceof(source, "IsoDoor") then
        return SoundClassifier.DOOR
    elseif instanceof(source, "IsoWindow") then
        return SoundClassifier.WINDOW
    elseif instanceof(source, "IsoBarricade") then
        return SoundClassifier.BARRICADE
    elseif instanceof(source, "IsoThumpable") then
        if source:isDoor() then
            return SoundClassifier.DOOR
        elseif source:isWindow() then
            return SoundClassifier.WINDOW
        end
        return SoundClassifier.OBJECT
    elseif instanceof(source, "IsoGenerator") then
        return SoundClassifier.MACHINE
    elseif instanceof(source, "IsoObject") then
        return SoundClassifier.OBJECT
    end
    return nil
end

---A door's, window's or barricade's edge as a shape: the north or west side of the square it stands on, cut down
---when it faces the camera from where the listener is (as pulses do, EchoShapes).
local function edgeOf(object, kind, player)
    local square = object:getSquare()
    if square == nil then
        return nil
    end
    local x, y = square:getX(), square:getY()
    local north = object:getNorth()
    return { kind = kind, x1 = x, y1 = y, x2 = north and x + 1 or x, y2 = north and y or y + 1, z = square:getZ(),
        cut = EchoShapes.facesCamera(not north, north and y or x, player:getX(), player:getY()) }
end

---What a recognized sound shows, captured now and never updated (the snapshot rule, spec v2 §10): a character's
---figure in its pose, or its source as a shape (EchoShapes records, drawn by EchoPainter).
---@return table|nil EchoEvent.reveal
local function captureReveal(category, source, player)
    if SoundClassifier.shownAs(category) == SoundClassifier.FIGURE then
        return EchoShapes.figure(EcholocationScan.character(source, category, source:getX(), source:getY(),
            source:getZ(), 0))
    elseif category == SoundClassifier.VEHICLE then
        local footprint = VehicleShape.footprint(source)
        return { kind = EchoShapes.VEHICLE, corners = footprint.corners, z = footprint.z, cx = source:getX(),
            cy = source:getY() }
    elseif category == SoundClassifier.DOOR then
        local shape = edgeOf(source, EchoShapes.DOOR, player)
        if shape ~= nil then
            shape.open = source:IsOpen()
        end
        return shape
    elseif category == SoundClassifier.WINDOW then
        return edgeOf(source, EchoShapes.WINDOW, player)
    elseif category == SoundClassifier.BARRICADE then
        -- A barricade stands on the door or window it covers (IsoBarricade.getBarricadedObject).
        local covered = source:getBarricadedObject()
        local shape = covered ~= nil and edgeOf(covered, EchoShapes.BARRICADE, player) or nil
        if shape ~= nil then
            shape.planks = source:getNumPlanks()
        end
        return shape
    end
    local square = source:getSquare()
    if square == nil then
        return nil
    end
    local kind, facing, detail = GeometryScanner.furnitureOfObject(source)
    if kind == nil and category == SoundClassifier.MACHINE then
        kind = "appliance"
    end
    return { kind = EchoShapes.BOX, x = square:getX(), y = square:getY(), z = square:getZ(), category = kind,
        facing = facing, detail = detail }
end

local revealFailed = {} -- category -> true once capturing it failed; those sounds are shown as partly recognized

---Adds a heard sound for the player. A recognized one is shown where its source really is; the others are
---placed with an error that grows as confidence drops.
local function addSound(player, x, y, z, intensity, confidence, category, source, now)
    local settings = Config.hearing
    local reveal
    if category ~= nil and not revealFailed[category] and source ~= nil and confidence >= settings.recognizeFrom then
        local ok, result = pcall(captureReveal, category, source, player)
        if ok then
            reveal = result
        else
            revealFailed[category] = true
            Log.error("capturing recognized " .. category .. " sounds failed and is switched off: " .. tostring(result))
        end
    end
    local recognition = SoundClassifier.recognition(category, confidence, settings.recognizeFrom, reveal ~= nil)
    if recognition == SoundClassifier.RECOGNIZED and reveal.kind == EchoShapes.FIGURE then
        -- A character stays where it was last heard while it keeps being heard; the marker below is only its ring.
        HeardFigures.hear(player:getPlayerNum(), source, reveal, now, settings.maxFigures)
    end
    local rings, duration = SoundClassifier.indicator(intensity, settings.markerMs, settings.maxRings)
    local jitter = recognition == SoundClassifier.RECOGNIZED and 0 or settings.maxJitter * (1 - confidence)
    local event = EchoEvent.new(EchoEvent.SOUND, x + ZombRandFloat(-jitter, jitter), y + ZombRandFloat(-jitter, jitter), z,
        now, {
            intensity = intensity,
            radius = 0.3 + 0.5 * intensity + jitter * 0.5,
            duration = duration,
            confidence = confidence,
            category = category,
            recognition = recognition,
            rings = rings,
            reveal = reveal,
        })
    EchoStore.add(player:getPlayerNum(), event, settings.maxMarkers)
end

local worldSoundSamples = 0
local worldSoundFailed = false
local ownFor = {} -- playerIndex -> whether the sound being handled is that player's own

-- Sources heard lately, in two generations that swap, so the tables stay small without removing entries.
local recent, older, swappedAt = {}, {}, 0

---Whether this source already made a sound shown within Config.hearing.sourceCooldownMs. A running engine
---or a zombie beating on a door sends world sounds again and again (BaseVehicle.updateWorldSounds uses
---addSoundRepeating); one marker per source and moment is enough.
local function heardLately(source, now)
    local cooldown = Config.hearing.sourceCooldownMs
    if now - swappedAt >= cooldown then
        older, recent, swappedAt = recent, {}, now
    end
    local last = recent[source] or older[source]
    if last ~= nil and now - last < cooldown then
        return true
    end
    recent[source] = now
    return false
end

local function handleWorldSound(x, y, z, radius, volume, source)
    local category = Hearing.categoryOf(source)
    if worldSoundSamples < 8 then
        -- The arguments are read from bytecode (docs/game-api.md §5); the samples show which sources and
        -- categories arrive in practice.
        worldSoundSamples = worldSoundSamples + 1
        Log.debug("OnWorldSound sample: x=" .. tostring(x) .. " y=" .. tostring(y) .. " z=" .. tostring(z)
            .. " radius=" .. tostring(radius) .. " volume=" .. tostring(volume) .. " source=" .. tostring(source)
            .. " category=" .. tostring(category))
    end
    local settings = Config.hearing
    local loudness = math.min(1, math.max(0.25, volume / settings.loudVolume))
    local now = getTimestampMs()
    -- A sound a player made sends their own echo (OwnSounds), before the per-source pause below: their steps would
    -- otherwise hold back their next shot.
    for playerIndex = 0, 3 do
        local player = getSpecificPlayer(playerIndex)
        ownFor[playerIndex] = player ~= nil and not player:isDead() and BlindnessManager.isActive(player)
            and OwnSounds.fromWorldSound(player, x, y, z, radius, volume, source, category, now)
    end
    if source ~= nil and heardLately(source, now) then
        return
    end
    for playerIndex = 0, 3 do
        local player = getSpecificPlayer(playerIndex)
        -- The player's own sounds, and those of the vehicle they sit in, are not news to them.
        -- Sounds of other floors are not shown: drawn where they are, above or below, they would stand by the player.
        if player ~= nil and source ~= player and not ownFor[playerIndex] and not player:isDead()
            and BlindnessManager.isActive(player) and (source == nil or source ~= player:getVehicle())
            and Projection.floorOf(z) == Projection.floorOf(player:getZ()) then
            local dx, dy = x - player:getX(), y - player:getY()
            local intensity, confidence = Hearing.perceive(math.sqrt(dx * dx + dy * dy), radius, loudness,
                BlindnessManager.hearingMultiplier(player), settings.minIntensity)
            if intensity ~= nil then
                addSound(player, x + 0.5, y + 0.5, z, intensity, confidence, category, source, now)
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
    local floor = Projection.floorOf(player:getZ())
    local multiplier = BlindnessManager.hearingMultiplier(player)
    local range = settings.zombieRange * multiplier
    local positions, heard = {}, {}
    local objects = getCell():getObjectListForLua() -- the cell list vanilla Lua uses (DebugContextMenu.lua:601)
    for i = 0, objects:size() - 1 do
        local zombie = objects:get(i)
        -- Only zombies on the player's floor: one above or below, drawn where it is, would stand by the player.
        if instanceof(zombie, "IsoZombie") and not zombie:isDead() and Projection.floorOf(zombie:getZ()) == floor then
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
                        addSound(player, zx, zy, zombie:getZ(), intensity, confidence, SoundClassifier.ZOMBIE,
                            zombie, now)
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
    HeardFigures.clear(playerIndex)
end

return Hearing
