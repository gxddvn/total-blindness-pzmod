local Config = require("TotalBlindness/Config")
local BlindnessManager = require("TotalBlindness/BlindnessManager")
local EchoPulse = require("TotalBlindness/EchoPulse")
local OwnSounds = require("TotalBlindness/OwnSounds")

local tests = {}

local SETTINGS = Config.ownSounds

-- Stubs: pulses are recorded instead of sent, every player is blind, classes come from the fake objects, the world is
-- empty unless a test builds one. restore() puts the real ones back for the other suites.
local sent
local clock = 0
local real = { send = EchoPulse.send, isActive = BlindnessManager.isActive, getTimestampMs = getTimestampMs,
    instanceof = instanceof, getCell = getCell, getSpecificPlayer = getSpecificPlayer, queue = ISTimedActionQueue }
local world
local actions = {} -- player -> the timed action under way, as vanilla's queue holds it

local function stub()
    sent = {}
    EchoPulse.send = function(_, radius, automatic, kind, x, y, z)
        sent[#sent + 1] = { radius = radius, automatic = automatic, kind = kind, x = x, y = y, z = z }
    end
    BlindnessManager.isActive = function() return true end
    getTimestampMs = function() return clock end
    instanceof = function(object, class)
        return type(object) == "table" and object.classes ~= nil and object.classes[class] == true
    end
    world({})
    actions = {}
    ISTimedActionQueue = {
        getTimedActionQueue = function(character) return { queue = { actions[character] } } end,
    }
end

local function restore()
    EchoPulse.send, BlindnessManager.isActive = real.send, real.isActive
    getTimestampMs, instanceof, getCell, getSpecificPlayer = real.getTimestampMs, real.instanceof, real.getCell,
        real.getSpecificPlayer
    ISTimedActionQueue = real.queue
end

local function newPlayer(index, x, y)
    local p = { x = x, y = y, moving = false, speaking = false, acting = false }
    function p:getPlayerNum() return index end
    function p:getX() return self.x end
    function p:getY() return self.y end
    function p:getZ() return 0 end
    function p:isDead() return false end
    function p:isPlayerMoving() return self.moving end
    function p:isSpeaking() return self.speaking end
    function p:isDoingActionThatCanBeCancelled() return self.acting end
    function p:getVehicle() return nil end
    return p
end

local function square(x, y, objects)
    local list = objects or {}
    return {
        getX = function() return x end,
        getY = function() return y end,
        getZ = function() return 0 end,
        getObjects = function()
            return { size = function() return #list end, get = function(_, i) return list[i + 1] end }
        end,
    }
end

-- A door on the north side of square (x, y).
local function door(x, y)
    local d = { classes = { IsoDoor = true, IsoObject = true }, open = false }
    local home = square(x, y, { d })
    function d:IsOpen() return self.open end
    function d:getNorth() return true end
    function d:getSquare() return home end
    return d, home
end

world = function(squares)
    getCell = function()
        return {
            getGridSquare = function(_, x, y)
                for _, s in ipairs(squares) do
                    if s.getX() == x and s.getY() == y then
                        return s
                    end
                end
                return nil
            end,
        }
    end
end

function tests.louder_sounds_reach_further_within_bounds()
    T.eq(OwnSounds.radiusFor(0, SETTINGS), SETTINGS.minRadius, "a quiet one: the smallest pulse")
    T.near(OwnSounds.radiusFor(20, SETTINGS), 6, 1e-9, "a smashed window (volume 20): six tiles")
    T.eq(OwnSounds.radiusFor(200, SETTINGS), SETTINGS.maxRadius, "a shot: the largest")
end

function tests.a_door_pulse_starts_on_the_players_side_of_it()
    local x, y = OwnSounds.edgeOrigin(4, 7, true, 4.5, 6.2)
    T.near(x, 4.5, 1e-9, "the middle of a north edge")
    T.truthy(y < 7, "north of it, where the player is")
    x, y = OwnSounds.edgeOrigin(4, 7, true, 4.5, 7.6)
    T.truthy(y > 7, "or south of it")
    x, y = OwnSounds.edgeOrigin(4, 7, false, 3.4, 7.5)
    T.truthy(x < 4 and y == 7.5, "a west edge: the player's side of x = 4")
end

function tests.steps_and_the_clicks_noise_are_the_players_but_send_nothing()
    stub()
    OwnSounds.reset(0)
    local player = newPlayer(0, 10.5, 10.5)
    player.moving = true
    T.eq(OwnSounds.fromWorldSound(player, 10, 10, 0, 12, 12, player, "person", 0), true, "a step is the player's")
    OwnSounds.update(player)
    T.eq(#sent, 0, "and sends no echo")
    player.moving = false
    clock = 5000
    OwnSounds.clicked(player, 5000)
    T.eq(OwnSounds.fromWorldSound(player, 10, 10, 0, 8, 8, player, "person", 5000), true, "the click's noise")
    OwnSounds.update(player)
    T.eq(#sent, 0, "has its own echo already")
    restore()
end

function tests.a_sound_made_standing_echoes_from_the_player_unless_it_was_the_voice()
    stub()
    OwnSounds.reset(0)
    local player = newPlayer(0, 10.5, 10.5)
    clock = 9000
    T.eq(OwnSounds.fromWorldSound(player, 10, 10, 0, 5, 5, player, "person", clock), true,
        "a sound of the player's outside any action: the last step as they stop, a cough, a shout")
    OwnSounds.update(player)
    T.eq(#sent, 0, "sends nothing")
    player.acting = true
    clock = 10000
    T.eq(OwnSounds.fromWorldSound(player, 10, 10, 0, 20, 10, player, "person", clock), true, "hammering")
    T.eq(#sent, 0, "waits for the next update")
    OwnSounds.update(player)
    T.eq(#sent, 1, "then echoes")
    T.near(sent[1].radius, 6, 1e-9, "as far as it is loud")
    T.eq(sent[1].x, 10.5, "from the player")
    T.eq(sent[1].automatic, true, "teaching memory as an automatic pulse does")
    clock = 20000
    OwnSounds.fromWorldSound(player, 10, 10, 0, 30, 30, player, "person", clock)
    player.speaking = true -- a shout during the work: its speech comes right after its sound
    OwnSounds.update(player)
    T.eq(#sent, 1, "the voice sends none")
    restore()
end

function tests.an_object_next_to_the_player_is_theirs_only_when_they_swing_at_it_or_work_on_it()
    stub()
    OwnSounds.reset(0)
    local player = newPlayer(0, 4.5, 6.5)
    local window = { classes = { IsoWindow = true, IsoObject = true } }
    local home = square(4, 7)
    function window:getSquare() return home end
    function window:getNorth() return true end
    clock = 30000
    T.eq(OwnSounds.fromWorldSound(player, 4, 7, 0, 10, 20, window, "window", clock), false,
        "a zombie smashing it while the player stands by: a sound they hear")
    player.acting = true
    actions[player] = { Type = "ISReadABook", character = player, item = {} }
    T.eq(OwnSounds.fromWorldSound(player, 4, 7, 0, 10, 20, window, "window", clock), false,
        "nor while they read next to it")
    T.eq(#sent, 0, "no echo")
    actions[player] = { Type = "ISSmashWindow", character = player, window = window }
    T.eq(OwnSounds.fromWorldSound(player, 4, 7, 0, 10, 20, window, "window", clock), true, "the player smashing it")
    T.eq(#sent, 1, "echoes")
    T.near(sent[1].radius, 6, 1e-9, "as loud as a smashed window")
    T.truthy(sent[1].y < 7, "from the player's side of the window")
    player.acting = false
    actions[player] = nil
    local far = newPlayer(1, 9.5, 9.5)
    T.eq(OwnSounds.fromWorldSound(far, 4, 7, 0, 10, 20, window, "window", clock), false, "too far to be theirs")
    T.eq(OwnSounds.fromWorldSound(player, 4, 7, 0, 10, 20, {}, "vehicle", clock), false, "an engine never is")
    getSpecificPlayer = function(i) return i == 0 and player or nil end
    clock = 40000
    OwnSounds.onSwingHitPoint(player, { getSoundRadius = function() return 10 end })
    T.eq(OwnSounds.fromWorldSound(player, 4, 7, 0, 10, 20, window, "window", clock + 300), true,
        "hit with a weapon a moment ago: theirs")
    restore()
end

function tests.a_swing_echoes_from_the_player_even_on_the_move()
    stub()
    OwnSounds.reset(0)
    local player = newPlayer(0, 2.5, 2.5)
    player.moving = true
    getSpecificPlayer = function(i) return i == 0 and player or nil end
    clock = 40000
    OwnSounds.onSwingHitPoint(player, { getSoundRadius = function() return 50 end })
    T.eq(#sent, 1, "a shot")
    T.eq(sent[1].radius, SETTINGS.maxRadius, "as far as the loudest")
    T.eq(sent[1].kind, "swing", "a swing")
    clock = 40100
    OwnSounds.onSwingHitPoint(player, { getSoundRadius = function() return 50 end })
    T.eq(#sent, 1, "one pulse from the player's sounds per moment")
    OwnSounds.onSwingHitPoint(newPlayer(5, 0, 0), nil)
    T.eq(#sent, 1, "nobody else's swing")
    restore()
end

-- «навіть якщо в людини вкачана ехо ... на 15 блоків ... то авто ріже це» (the owner, 2026-10-21, design D15).
function tests.a_shot_from_a_car_with_its_engine_running_reaches_no_further_than_its_echoes()
    stub()
    OwnSounds.reset(0)
    local player = newPlayer(0, 2.5, 2.5)
    local car = { running = true }
    function car:isEngineRunning() return self.running end
    function car:getScript() return { getExtents = function() return { z = function() return 4.5 end } end } end
    function player:getVehicle() return car end
    getSpecificPlayer = function(i) return i == 0 and player or nil end
    clock = 60000
    OwnSounds.onSwingHitPoint(player, { getSoundRadius = function() return 50 end })
    T.eq(sent[1].radius, 6.25, "four tiles past the car's body, not the loudest's 8")
    car.running = false
    clock = clock + SETTINGS.cooldownMs
    OwnSounds.onSwingHitPoint(player, { getSoundRadius = function() return 50 end })
    T.eq(sent[2].radius, SETTINGS.maxRadius, "the engine off: as far as it is loud")
    restore()
end

function tests.getting_into_or_out_of_a_car_echoes_from_its_door()
    local EcholocationRenderer = require("TotalBlindness/EcholocationRenderer")
    stub()
    OwnSounds.reset(0)
    local player = newPlayer(0, 5.5, 5.5)
    local car = { x = 6.5, y = 5.5 }
    function car:getX() return self.x end
    function car:getY() return self.y end
    function car:getZ() return 0 end
    function car:isEngineRunning() return false end
    local forget, forgot = EcholocationRenderer.forgetVehicle, nil
    EcholocationRenderer.forgetVehicle = function(_, vehicle) forgot = vehicle end
    clock = 70000
    OwnSounds.update(player)
    T.eq(#sent, 0, "on foot: nothing")
    function player:getVehicle() return car end
    clock = clock + SETTINGS.cooldownMs
    OwnSounds.update(player)
    T.eq(#sent, 1, "getting in: its door")
    T.eq(sent[1].kind, "cardoor", "a car door")
    T.eq(sent[1].x, 6.5, "from the car")
    T.eq(sent[1].radius, SETTINGS.doorRadius, "as far as a door's")
    T.eq(forgot, car, "and the car leaves the pictures it stood in: it goes with the player now")
    clock = clock + SETTINGS.sourceCooldownMs
    OwnSounds.update(player)
    T.eq(#sent, 1, "sitting: nothing more")
    function player:getVehicle() return nil end
    car.x = 20.5 -- driven there
    OwnSounds.update(player)
    T.eq(#sent, 2, "getting out: its door again")
    T.eq(sent[2].x, 20.5, "where the car stands now, so it shows there")
    EcholocationRenderer.forgetVehicle = forget
    restore()
end

function tests.a_door_next_to_the_player_echoes_when_it_opens_or_closes()
    stub()
    OwnSounds.reset(0)
    local player = newPlayer(0, 3.5, 3.5)
    local d, home = door(3, 4) -- the south side of the player's square
    world({ home })
    clock = 50000
    OwnSounds.update(player)
    T.eq(#sent, 0, "a door the player only came near says nothing")
    d.open = true
    clock = clock + SETTINGS.pollMs
    OwnSounds.update(player)
    T.eq(#sent, 1, "opened: a pulse")
    T.eq(sent[1].radius, SETTINGS.doorRadius, "a door's")
    T.eq(sent[1].kind, "door", "from the door")
    T.truthy(sent[1].y < 4 and sent[1].y > 3.5, "just on the player's side of its line")
    clock = clock + SETTINGS.pollMs
    OwnSounds.update(player)
    T.eq(#sent, 1, "nothing while it stays open")
    d.open = false
    clock = clock + SETTINGS.sourceCooldownMs
    OwnSounds.update(player)
    T.eq(#sent, 2, "closed: another")
    getSpecificPlayer = function(i) return i == 0 and player or nil end
    clock = clock + SETTINGS.sourceCooldownMs
    OwnSounds.onSwingHitPoint(player, { getSoundRadius = function() return 10 end }) -- a pulse of its own
    d.open = true
    clock = clock + SETTINGS.pollMs
    OwnSounds.update(player)
    T.eq(#sent, 3, "opened right after a swing: not yet, the swing's pulse was a moment ago")
    clock = clock + SETTINGS.cooldownMs
    OwnSounds.update(player)
    T.eq(#sent, 4, "but at the next check")
    T.eq(sent[4].kind, "door", "the door's")
    restore()
end

return tests
