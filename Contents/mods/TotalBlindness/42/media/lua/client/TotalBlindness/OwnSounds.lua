---Echoes of the sounds a blind player makes (design D9): a door or a window they open or close, a window they smash, a
---shot, a blow, hammering, sawing, breaking things. Each sends a pulse of its own from where it was made (EchoPulse),
---as far as it is loud: a door's about 3 tiles, the loudest 8. Steps and the voice (a shout, a whisper) send none, and
---neither does the click's own noise, which has its echo already. What counts as the player's:
---  * a door or a window next to them that opens or closes. The game makes no world sound for that, only the
---    character's own sound (docs/game-api.md §5), so the ones around the player are checked a few times a second;
---  * a world sound whose source is the player while they stand doing an action (hammering, sawing, digging, breaking
---    furniture): steps are world sounds too, and so are a shout, a cough, being hit, the last step as one stops;
---    none of those comes from an action. A shout during one is a world sound followed by speech, so such a sound is
---    decided on the next update;
---  * a world sound of an object right next to them that they just swung at, or that their current action is on: a
---    window smashed, a door or a barricade hit, a tree chopped. Anything else hitting it (a zombie at the door while
---    they read) is a sound they hear (Hearing);
---  * a weapon swing (Events.OnWeaponSwingHitPoint, which vanilla uses for shots): a shot or a blow, also on the move;
---  * a car's door as they get in or out (design D15): getting in, the car leaves the pictures it stood in, as it goes
---    with them now (PlayerAvatar draws it); getting out, its door's pulse shows it again where it stands.
local Config = require("TotalBlindness/Config")
local Log = require("TotalBlindness/Log")
local BlindnessManager = require("TotalBlindness/BlindnessManager")
local SoundClassifier = require("TotalBlindness/SoundClassifier")
local EchoPulse = require("TotalBlindness/EchoPulse")
local EngineEcho = require("TotalBlindness/EngineEcho")
local EcholocationRenderer = require("TotalBlindness/EcholocationRenderer")

local OwnSounds = {}

local NUDGE = 0.1 -- tiles: a door's or a window's pulse starts this far off its line, on the player's side

-- The categories of objects whose sounds can be the player's (SoundClassifier); not vehicles or machines, which run.
local OBJECT_CATEGORIES = {
    [SoundClassifier.DOOR] = true,
    [SoundClassifier.WINDOW] = true,
    [SoundClassifier.BARRICADE] = true,
    [SoundClassifier.OBJECT] = true,
}

-- What emit did.
local SENT, BUSY, REPEATED = "sent", "busy", "repeated"

-- Per player (playerIndex ->).
local clickedAt = {} -- ms of the last click: its noise is no sound to echo again
local swungAt = {}   -- ms of the last weapon swing
local pulsedAt = {}  -- ms of the last pulse from the player's sounds
local sourceAt = {}  -- source -> ms it last sent a pulse
local pending = {}   -- a sound of the player's waiting for the next update: { x, y, z, loudness, at }
local watched = {}   -- door or window -> whether it was open at the last check, next to the player
local checkedAt = {} -- ms of that check
local riding = {}    -- the car the player sat in at the last update
-- "world", "doors", "swing", "pulse", "speech", "car" -> true once that part failed; it is off (or assumed) from then on.
local failed = {}
local stale = {}     -- sources to forget, reused

---Pure: how far a sound's pulse goes: a share of how far zombies hear it (the louder of its radius and volume, as the
---game passes them), at least minRadius and at most maxRadius.
function OwnSounds.radiusFor(loudness, settings)
    return math.max(settings.minRadius, math.min(settings.maxRadius, loudness * settings.radiusShare))
end

---Pure: where a door's or a window's pulse starts: the middle of its edge, just off it on the player's side, so the
---wave starts where the player is and goes through only if it is an open door. A north edge of square (x, y) runs
---along y = y, a west edge along x = x.
---@return number x, number y
function OwnSounds.edgeOrigin(x, y, north, playerX, playerY)
    if north then
        return x + 0.5, playerY < y and y - NUDGE or y + NUDGE
    end
    return playerX < x and x - NUDGE or x + NUDGE, y + 0.5
end

---Sends the pulse unless the player's sounds sent one moments ago (BUSY), or this source did (REPEATED).
---@return string SENT, BUSY or REPEATED
local function emit(player, x, y, z, radius, kind, source, now)
    local playerIndex = player:getPlayerNum()
    local settings = Config.ownSounds
    local last = pulsedAt[playerIndex]
    if failed.pulse or (last ~= nil and now - last < settings.cooldownMs) then
        return BUSY
    end
    if source ~= nil then
        local sources = sourceAt[playerIndex]
        if sources == nil then
            sources = {}
            sourceAt[playerIndex] = sources
        end
        local n = 0
        for other, at in pairs(sources) do
            if now - at >= settings.sourceCooldownMs then
                n = n + 1
                stale[n] = other
            end
        end
        for i = 1, n do
            sources[stale[i]] = nil -- forgotten after the loop: tables are not changed while traversed
            stale[i] = nil
        end
        if sources[source] ~= nil then
            return REPEATED -- a window smashed and its glass heard at once: one pulse
        end
        sources[source] = now
    end
    pulsedAt[playerIndex] = now
    radius = EngineEcho.limit(player, radius) -- in a car with its engine running, no further than its echoes (D15)
    local ok, err = pcall(EchoPulse.send, player, radius, true, kind, x, y, z)
    if not ok then
        failed.pulse = true
        Log.error("pulses from the player's own sounds failed and are switched off: " .. tostring(err))
    end
    return SENT
end

---Where a door's, a window's or a barricade's pulse starts (on the player's side of it), or another object's (its
---square's middle).
local function originOf(object, category, player)
    local edge = object
    if category == SoundClassifier.BARRICADE then
        edge = object:getBarricadedObject() -- a barricade stands on the door or window it covers
    end
    local square = edge ~= nil and edge:getSquare() or nil
    if square == nil then
        return nil
    end
    local x, y, z = square:getX(), square:getY(), square:getZ()
    if category == SoundClassifier.OBJECT then
        return x + 0.5, y + 0.5, z
    end
    local ox, oy = OwnSounds.edgeOrigin(x, y, edge:getNorth(), player:getX(), player:getY())
    return ox, oy, z
end

---Whether the player's current timed action is on `object` (or `other`): one of the action's fields is it, as vanilla
---actions keep what they work on (ISSmashWindow's window, ISBarricadeAction's item). Another action, reading while a
---zombie thumps the window, is not.
local function workingOn(player, object, other)
    local queue = ISTimedActionQueue ~= nil and ISTimedActionQueue.getTimedActionQueue(player) or nil
    local action = queue ~= nil and queue.queue ~= nil and queue.queue[1] or nil
    if type(action) ~= "table" then
        return false
    end
    for _, value in pairs(action) do
        if value == object or (other ~= nil and value == other) then
            return true
        end
    end
    return false
end

local function judge(player, radius, volume, source, category, now)
    local playerIndex = player:getPlayerNum()
    local settings = Config.ownSounds
    local loudness = math.max(radius, volume)
    if source == player then
        local clicked = clickedAt[playerIndex]
        if (clicked ~= nil and now - clicked < settings.clickMs) or player:isPlayerMoving()
            or not player:isDoingActionThatCanBeCancelled() then
            return true -- the click's noise, which has its echo; steps, the voice and the rest, which have none
        end
        pending[playerIndex] = { x = player:getX(), y = player:getY(), z = player:getZ(), loudness = loudness, at = now }
        return true
    end
    if not OBJECT_CATEGORIES[category] then
        return false
    end
    local square = source:getSquare()
    if square == nil then
        return false
    end
    local dx, dy = square:getX() + 0.5 - player:getX(), square:getY() + 0.5 - player:getY()
    if dx * dx + dy * dy > settings.nearTiles * settings.nearTiles then
        return false
    end
    local swung = swungAt[playerIndex]
    if not (swung ~= nil and now - swung < settings.actionMs) then
        local covered = category == SoundClassifier.BARRICADE and source:getBarricadedObject() or nil
        if not workingOn(player, source, covered) then
            return false -- something else hit it, a zombie at the door: a sound the player hears
        end
    end
    local x, y, z = originOf(source, category, player)
    if x ~= nil then
        emit(player, x, y, z, OwnSounds.radiusFor(loudness, settings), category, source, now)
    end
    return true
end

---A world sound (Events.OnWorldSound, through Hearing) reaching a blind player.
---@param category string|nil the source's SoundClassifier category (Hearing.categoryOf)
---@return boolean whether it is the player's own sound: then it is not shown as a sound they hear as well
function OwnSounds.fromWorldSound(player, x, y, z, radius, volume, source, category, now)
    if source == nil then
        return false
    end
    if failed.world then
        return source == player -- the player's own sounds were never shown as heard ones
    end
    local ok, own = pcall(judge, player, radius, volume, source, category, now)
    if ok then
        return own
    end
    failed.world = true
    Log.error("echoes of the player's own sounds failed and are switched off: " .. tostring(own))
    return source == player
end

-- A door or a window the player can open, and whether it is open now; nil for anything else.
local function openness(object)
    if instanceof(object, "IsoDoor") or instanceof(object, "IsoWindow") then
        return object:IsOpen(), instanceof(object, "IsoDoor") and SoundClassifier.DOOR or SoundClassifier.WINDOW
    elseif instanceof(object, "IsoThumpable") then
        if object:isDoor() then
            return object:IsOpen(), SoundClassifier.DOOR
        elseif object:isWindow() then
            return object:IsOpen(), SoundClassifier.WINDOW
        end
    end
    return nil
end

---The doors and windows on and around the player's square: one that opened or closed since the last check sends a
---pulse; one the player only came near says nothing. A change that comes while the player's sounds just sent a pulse
---is kept for the next check.
local function checkDoors(player, playerIndex, now)
    local settings = Config.ownSounds
    local before = watched[playerIndex] or {}
    local seen = {}
    local cell = getCell()
    local px, py, pz = math.floor(player:getX()), math.floor(player:getY()), math.floor(player:getZ())
    for dx = -1, 1 do
        for dy = -1, 1 do
            local square = cell:getGridSquare(px + dx, py + dy, pz)
            if square ~= nil then
                local objects = square:getObjects()
                for i = 0, objects:size() - 1 do
                    local object = objects:get(i)
                    local open, kind = openness(object)
                    if open ~= nil then
                        seen[object] = open
                        local was = before[object]
                        if was ~= nil and was ~= open then
                            local x, y = OwnSounds.edgeOrigin(square:getX(), square:getY(), object:getNorth(),
                                player:getX(), player:getY())
                            if emit(player, x, y, square:getZ(), settings.doorRadius, kind, object, now) == BUSY then
                                seen[object] = was -- not now: the next check sends it
                            end
                        end
                    end
                end
            end
        end
    end
    watched[playerIndex] = seen
end

-- Getting into or out of a car: a pulse from its door's sound, from the car (D15).
local function checkCar(player, playerIndex, now)
    local vehicle = player:getVehicle()
    local was = riding[playerIndex]
    if vehicle == was then
        return
    end
    riding[playerIndex] = vehicle
    if vehicle ~= nil then
        EcholocationRenderer.forgetVehicle(playerIndex, vehicle)
    end
    local car = vehicle or was
    emit(player, car:getX(), car:getY(), car:getZ(), Config.ownSounds.doorRadius, "cardoor", car, now)
end

local function speaking(player)
    return player:isSpeaking()
end

---OnPlayerUpdate: decides the sound waiting from the last update (speech by now means it was the voice: no echo),
---and checks the doors and windows around the player a few times a second.
---@param player IsoPlayer
function OwnSounds.update(player)
    local playerIndex = player:getPlayerNum()
    local sound = pending[playerIndex]
    pending[playerIndex] = nil
    if player:isDead() or not BlindnessManager.isActive(player) then
        watched[playerIndex], riding[playerIndex] = nil, nil
        return
    end
    local now = getTimestampMs()
    local settings = Config.ownSounds
    if not failed.car then
        local ok, err = pcall(checkCar, player, playerIndex, now)
        if not ok then
            failed.car = true
            Log.error("echoes of car doors failed and are switched off: " .. tostring(err))
        end
    end
    if sound ~= nil and now - sound.at < settings.voiceMs then
        local voice = false
        if not failed.speech then
            local ok, result = pcall(speaking, player)
            if ok then
                voice = result
            else
                failed.speech = true
                Log.warn("reading whether the player speaks failed; a shout during an action may echo: "
                    .. tostring(result))
            end
        end
        if not voice then
            emit(player, sound.x, sound.y, sound.z, OwnSounds.radiusFor(sound.loudness, settings), "action", nil, now)
        end
    end
    if failed.doors or (checkedAt[playerIndex] ~= nil and now - checkedAt[playerIndex] < settings.pollMs) then
        return
    end
    checkedAt[playerIndex] = now
    local ok, err = pcall(checkDoors, player, playerIndex, now)
    if not ok then
        failed.doors = true
        Log.error("watching doors and windows for the player's own sounds failed and is switched off: "
            .. tostring(err))
    end
end

---Marks a click: its own noise (EcholocationController) is no sound of the player's to echo again.
function OwnSounds.clicked(player, now)
    clickedAt[player:getPlayerNum()] = now
end

local function swing(character, weapon)
    for playerIndex = 0, 3 do
        local player = getSpecificPlayer(playerIndex)
        if player ~= nil and player == character then
            if not player:isDead() and BlindnessManager.isActive(player) then
                local now = getTimestampMs()
                swungAt[playerIndex] = now
                local loudness = weapon ~= nil and weapon:getSoundRadius() or 0
                emit(player, player:getX(), player:getY(), player:getZ(),
                    OwnSounds.radiusFor(loudness, Config.ownSounds), "swing", nil, now)
            end
            return
        end
    end
end

---Events.OnWeaponSwingHitPoint(character, weapon): a local blind player's shot or blow sends a pulse from them, as far
---as the weapon is loud (HandWeapon:getSoundRadius, which vanilla reads for shots in ISReloadWeaponAction).
function OwnSounds.onSwingHitPoint(character, weapon)
    if failed.swing then
        return
    end
    local ok, err = pcall(swing, character, weapon)
    if not ok then
        failed.swing = true
        Log.error("echoes of weapon swings failed and are switched off: " .. tostring(err))
    end
end

---@param playerIndex integer
function OwnSounds.reset(playerIndex)
    clickedAt[playerIndex], swungAt[playerIndex], pulsedAt[playerIndex] = nil, nil, nil
    sourceAt[playerIndex], pending[playerIndex], watched[playerIndex], checkedAt[playerIndex] = nil, nil, nil, nil
    riding[playerIndex] = nil
end

return OwnSounds
