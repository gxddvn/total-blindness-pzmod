local Config = require("TotalBlindness/Config")
local BlindnessManager = require("TotalBlindness/BlindnessManager")
local EcholocationSkill = require("TotalBlindness/EcholocationSkill")
local EchoPulse = require("TotalBlindness/EchoPulse")
local EngineEcho = require("TotalBlindness/EngineEcho")

local tests = {}

-- «від заведенної машини постійно має йти ехо ... але щоб не було абьюзу, треба різати круг обзору, наче втрачається
-- фокус» (the owner, 2026-10-21, design D15); four tiles around the car (the owner, 2026-10-21).
function tests.the_engine_pulses_every_half_second_standing_and_faster_at_speed()
    local settings = Config.engine
    T.eq(EngineEcho.interval(0, settings), 500, "standing")
    T.eq(EngineEcho.interval(20, settings), 375, "half way to fast")
    T.eq(EngineEcho.interval(40, settings), 250, "fast")
    T.eq(EngineEcho.interval(90, settings), 250, "no faster than that")
    T.eq(EngineEcho.interval(-20, settings), 375, "in reverse as forwards")
end

function tests.a_running_car_cuts_the_range_to_tiles_past_its_body()
    T.eq(EngineEcho.radius(2.25, 4, 16), 6.25, "four tiles past a 4.5-tile car's ends, though the skill reaches 16")
    T.eq(EngineEcho.radius(2.25, 4, 5), 5, "never further than the player's own echolocation")
    T.eq(EngineEcho.radius(2.25, 0, 16), 2.25, "0: only the car")
    T.eq(EngineEcho.radius(2.25, -1, 16), 2.25, "nothing less than the car")
end

-- A player in a car; pulses are recorded instead of sent. restore() puts the real ones back.
local real = { send = EchoPulse.send, isActive = BlindnessManager.isActive, range = EcholocationSkill.range,
    getTimestampMs = getTimestampMs, sandbox = SandboxVars }
local sent, clock

local function newCar(running, kmh)
    local car = { x = 30.5, y = 40.5, z = 0, running = running, kmh = kmh or 0 }
    function car:getX() return self.x end
    function car:getY() return self.y end
    function car:getZ() return self.z end
    function car:isEngineRunning() return self.running end
    function car:getCurrentSpeedKmHour() return self.kmh end
    function car:getScript()
        return { getExtents = function() return { z = function() return 4.5 end } end }
    end
    return car
end

local function newPlayer(car)
    local p = { car = car }
    function p:getPlayerNum() return 0 end
    function p:isDead() return false end
    function p:getVehicle() return self.car end
    return p
end

local function inWorld(fn)
    sent, clock = {}, 0
    EchoPulse.send = function(_, radius, automatic, kind, x, y, z)
        sent[#sent + 1] = { radius = radius, automatic = automatic, kind = kind, x = x, y = y, z = z }
    end
    BlindnessManager.isActive = function() return true end
    EcholocationSkill.range = function() return 16 end
    getTimestampMs = function() return clock end
    SandboxVars = nil
    EngineEcho.reset(0)
    local ok, err = pcall(fn)
    EchoPulse.send, BlindnessManager.isActive, EcholocationSkill.range = real.send, real.isActive, real.range
    getTimestampMs, SandboxVars = real.getTimestampMs, real.sandbox
    EngineEcho.reset(0)
    if not ok then
        error(err, 0)
    end
end

function tests.a_running_engine_echoes_from_the_car_at_once_then_at_its_pace()
    inWorld(function()
        local car = newCar(true, 0)
        local player = newPlayer(car)
        EngineEcho.update(player)
        T.eq(#sent, 1, "the engine starts: a pulse at once")
        T.eq(sent[1].kind, "engine", "the engine's")
        T.eq(sent[1].x, 30.5, "from the car")
        T.eq(sent[1].radius, 6.25, "four tiles past its body")
        T.truthy(sent[1].automatic, "memory learns from it as from an automatic pulse")
        clock = 400
        EngineEcho.update(player)
        T.eq(#sent, 1, "not before half a second standing")
        clock = 500
        EngineEcho.update(player)
        T.eq(#sent, 2, "then the next")
        car.kmh = 50
        clock = 750
        EngineEcho.update(player)
        T.eq(#sent, 3, "a quarter of a second at speed")
    end)
end

function tests.a_car_whose_engine_is_off_or_no_car_sends_nothing()
    inWorld(function()
        local car = newCar(false)
        local player = newPlayer(car)
        EngineEcho.update(player)
        T.eq(#sent, 0, "the engine is off")
        player.car = nil
        EngineEcho.update(player)
        T.eq(#sent, 0, "on foot")
        car.running, player.car = true, car
        clock = 100
        EngineEcho.update(player)
        T.eq(#sent, 1, "started again: a pulse at once")
    end)
end

function tests.every_pulse_in_a_running_car_reaches_no_further()
    inWorld(function()
        local car = newCar(true)
        local player = newPlayer(car)
        T.eq(EngineEcho.limit(player, 16), 6.25, "the click is cut too")
        T.eq(EngineEcho.limit(player, 4), 4, "a short echolocation stays as it is")
        SandboxVars = { TotalBlindness = { EchoEngineRadius = 1 } }
        T.eq(EngineEcho.limit(player, 16), 3.25, "the server sets how far past the car")
        car.running = false
        T.eq(EngineEcho.limit(player, 16), 16, "the engine off: the whole range")
        player.car = nil
        T.eq(EngineEcho.limit(player, 16), 16, "on foot: the whole range")
    end)
end

function tests.an_engine_pulse_that_fails_leaves_the_cut_on()
    inWorld(function()
        local player = newPlayer(newCar(true))
        EchoPulse.send = function() error("the scan broke") end
        EngineEcho.update(player)
        T.eq(EngineEcho.limit(player, 16), 6.25, "clicks in a running car are still cut")
    end)
    EngineEcho._resetFailures()
end

-- Someone else in a car sits in the echo; those in the player's own car go with it (PlayerAvatar draws them).
function tests.passengers_sit_and_those_in_the_players_car_are_left_out_of_their_pulses()
    local EcholocationScan = require("TotalBlindness/EcholocationScan")
    local GeometryScanner = require("TotalBlindness/GeometryScanner")
    local realInstanceof, realGetCell = instanceof, getCell
    instanceof = function(object, class)
        return type(object) == "table" and object.classes ~= nil and object.classes[class] == true
    end
    getCell = function() return {} end
    local car, otherCar = newCar(true), newCar(false)
    local function person(vehicle)
        local p = { classes = { IsoPlayer = true }, vehicle = vehicle }
        function p:getVehicle() return self.vehicle end
        function p:isDead() return false end
        function p:isOnFloor() return false end
        function p:isSitOnGround() return false end
        function p:isSittingOnFurniture() return false end
        function p:isPlayerMoving() return true end
        function p:getDir() return { dx = function() return 0 end, dy = function() return -1 end } end
        function p:getX() return 1.5 end
        function p:getY() return 1.5 end
        function p:getZ() return 0 end
        return p
    end
    local player, beside, elsewhere, walking = person(car), person(car), person(otherCar), person(nil)
    local ok, err = pcall(function()
        T.eq(EcholocationScan.character(elsewhere, GeometryScanner.PERSON, 1.5, 1.5, 0, 1).pose, "sit",
            "in a car: sitting, though the car moves")
        T.eq(EcholocationScan.character(walking, GeometryScanner.PERSON, 1.5, 1.5, 0, 1).pose, "walk", "on foot")
        local list = { player, beside, elsewhere, walking }
        local square = { getMovingObjects = function()
            return { size = function() return #list end, get = function(_, i) return list[i + 1] end }
        end }
        local caught = {}
        GeometryScanner.gameGrid(player).characters(square, function(_, _, _, object) caught[#caught + 1] = object end)
        T.eq(#caught, 2, "the player and who sits with them are left out")
        T.eq(caught[1], elsewhere, "someone in another car is caught")
        T.eq(caught[2], walking, "and someone on foot")
    end)
    instanceof, getCell = realInstanceof, realGetCell
    if not ok then
        error(err, 0)
    end
end

return tests
