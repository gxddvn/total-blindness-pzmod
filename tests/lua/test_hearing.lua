-- Hearing requires modules that touch game globals at call time only; stubs keep the require clean.
local Hearing = require("TotalBlindness/Hearing")
local Config = require("TotalBlindness/Config")

local tests = {}

function tests.nothing_is_heard_beyond_reach()
    T.eq(Hearing.perceive(10.1, 10, 1, 1, 0), nil, "beyond radius")
    T.eq(Hearing.perceive(12, 10, 1, 1.25, 0) ~= nil, true, "keen hearing reaches further")
    T.eq(Hearing.perceive(8, 10, 1, 0.7, 0), nil, "hard of hearing does not")
end

function tests.intensity_falls_with_distance_and_loudness()
    local near = Hearing.perceive(1, 10, 1, 1, 0)
    local far = Hearing.perceive(9, 10, 1, 1, 0)
    local quiet = Hearing.perceive(1, 10, 0.5, 1, 0)
    T.truthy(near > far, "nearer is louder")
    T.near(quiet, near / 2, 1e-9, "half as loud")
    local _, confidence = Hearing.perceive(5, 10, 1, 1, 0)
    T.near(confidence, 0.5, 1e-9, "confidence is closeness")
end

function tests.sources_map_to_categories_animals_before_people()
    local classes = {
        zombie = { IsoZombie = true, IsoPlayer = false },
        cow = { IsoAnimal = true, IsoPlayer = true },
        survivor = { IsoPlayer = true },
        car = { BaseVehicle = true },
        door = { IsoDoor = true, IsoObject = true },
        window = { IsoWindow = true, IsoObject = true },
        planks = { IsoBarricade = true, IsoObject = true },
        generator = { IsoGenerator = true, IsoObject = true },
        crate = { IsoObject = true },
        square = {},
    }
    local built = {
        door = { IsoThumpable = true, IsoObject = true, isDoor = function() return true end,
            isWindow = function() return false end },
        wall = { IsoThumpable = true, IsoObject = true, isDoor = function() return false end,
            isWindow = function() return false end },
    }
    local saved = instanceof
    instanceof = function(object, class)
        local classesOf = type(object) == "table" and object or classes[object]
        return classesOf[class] == true
    end
    T.eq(Hearing.categoryOf("zombie"), "zombie", "zombie")
    T.eq(Hearing.categoryOf("cow"), "animal", "animal, not person")
    T.eq(Hearing.categoryOf("survivor"), "person", "person")
    T.eq(Hearing.categoryOf("car"), "vehicle", "vehicle")
    T.eq(Hearing.categoryOf("door"), "door", "door")
    T.eq(Hearing.categoryOf("window"), "window", "window")
    T.eq(Hearing.categoryOf("planks"), "barricade", "barricade")
    T.eq(Hearing.categoryOf("generator"), "machine", "generator")
    T.eq(Hearing.categoryOf("crate"), "object", "any other object")
    T.eq(Hearing.categoryOf(built.door), "door", "player-built door")
    T.eq(Hearing.categoryOf(built.wall), "object", "other thumpable")
    T.eq(Hearing.categoryOf("square"), nil, "not an object")
    T.eq(Hearing.categoryOf(nil), nil, "no source")
    instanceof = saved
end

function tests.faint_sounds_are_dropped()
    T.eq(Hearing.perceive(9.5, 10, 1, 1, 0.08), nil, "5% intensity below the threshold")
end

function tests.zombie_activity_ranks_attack_approach_steps_idle()
    local s = Config.hearing
    local attack = Hearing.zombieActivity(true, 0, 0, 5, s)
    local approach = Hearing.zombieActivity(false, 0.5, 0.4, 10, s)
    local stepsNear = Hearing.zombieActivity(false, 0.5, 0, s.footstepRange - 1, s)
    local stepsFar = Hearing.zombieActivity(false, 0.5, 0, s.footstepRange + 1, s)
    local idle = Hearing.zombieActivity(false, 0, 0, 3, s)
    T.truthy(attack > approach and approach > stepsNear and stepsNear > idle, "ranking")
    T.eq(stepsFar, 0, "steps are only heard close")
end

-- World sounds as Events.OnWorldSound brings them, for one blind player 0 standing at (10.5, 10.5).
local function inWorld(test)
    local BlindnessManager = require("TotalBlindness/BlindnessManager")
    local EchoPulse = require("TotalBlindness/EchoPulse")
    local EchoStore = require("TotalBlindness/EchoStore")
    local HeardFigures = require("TotalBlindness/HeardFigures")
    local OwnSounds = require("TotalBlindness/OwnSounds")
    local real = { instanceof = instanceof, getSpecificPlayer = getSpecificPlayer, getTimestampMs = getTimestampMs,
        getCell = getCell, isActive = BlindnessManager.isActive, multiplier = BlindnessManager.hearingMultiplier,
        send = EchoPulse.send }
    local sent = {}
    local player = { classes = { IsoPlayer = true } }
    function player:getPlayerNum() return 0 end
    function player:getX() return 10.5 end
    function player:getY() return 10.5 end
    function player:getZ() return 0 end
    function player:isDead() return false end
    function player:isPlayerMoving() return false end
    function player:isSpeaking() return false end
    function player:isDoingActionThatCanBeCancelled() return true end
    function player:getVehicle() return nil end
    instanceof = function(object, class)
        return type(object) == "table" and object.classes ~= nil and object.classes[class] == true
    end
    getSpecificPlayer = function(i) return i == 0 and player or nil end
    getTimestampMs = function() return 100000 end
    getCell = function() return { getGridSquare = function() return nil end } end
    BlindnessManager.isActive = function() return true end
    BlindnessManager.hearingMultiplier = function() return 1 end
    EchoPulse.send = function(_, radius, _, kind) sent[#sent + 1] = { radius = radius, kind = kind } end
    EchoStore.clear(0)
    HeardFigures.clear(0)
    OwnSounds.reset(0)
    local ok, err = pcall(test, player, sent, EchoStore, HeardFigures, OwnSounds)
    instanceof, getSpecificPlayer, getTimestampMs, getCell = real.instanceof, real.getSpecificPlayer,
        real.getTimestampMs, real.getCell
    BlindnessManager.isActive, BlindnessManager.hearingMultiplier = real.isActive, real.multiplier
    EchoPulse.send = real.send
    EchoStore.clear(0)
    HeardFigures.clear(0)
    if not ok then
        error(err, 0)
    end
end

function tests.the_players_own_sound_echoes_and_is_no_marker()
    inWorld(function(player, sent, EchoStore, _, OwnSounds)
        Hearing.onWorldSound(10, 10, 0, 20, 10, player) -- hammering where they stand
        T.eq(EchoStore.count(0), 0, "not a sound they hear")
        OwnSounds.update(player)
        T.eq(#sent, 1, "an echo of its own")
    end)
end

function tests.a_zombie_heard_clearly_stays_as_a_silhouette()
    inWorld(function(_, sent, EchoStore, HeardFigures)
        local zombie = { classes = { IsoZombie = true } }
        function zombie:getX() return 13.5 end
        function zombie:getY() return 10.5 end
        function zombie:getZ() return 0 end
        function zombie:getDir() return { dx = function() return -1 end, dy = function() return 0 end } end
        function zombie:isCrawling() return false end
        function zombie:isOnFloor() return false end
        function zombie:isAttacking() return false end
        Hearing.onWorldSound(13, 10, 0, 20, 20, zombie)
        T.eq(#sent, 0, "a zombie's sound is no echo of the player's")
        T.eq(EchoStore.count(0), 1, "its ring shows")
        T.truthy(HeardFigures.heardSince(0, zombie, 0), "and it stays as a silhouette while it is heard")
    end)
end

local function zombieAt(x, y, z, floor, front)
    local zombie = { classes = { IsoZombie = true } }
    function zombie:getX() return x end
    function zombie:getY() return y end
    function zombie:getZ() return z end
    function zombie:getDir() return { dx = function() return -1 end, dy = function() return 0 end } end
    function zombie:isCrawling() return false end
    function zombie:isOnFloor() return floor == true end
    function zombie:isFallOnFront() return front == true end
    function zombie:isAttacking() return true end
    function zombie:isDead() return false end
    return zombie
end

-- «коли зомбі лежить теж не показує що він лежить» (the owner, 2026-10-20, design D14).
function tests.a_zombie_heard_lying_lies_on_its_back_or_front()
    inWorld(function(_, _, _, HeardFigures)
        local back, front = zombieAt(13.5, 10.5, 0, true, false), zombieAt(12.5, 11.5, 0, true, true)
        Hearing.onWorldSound(13, 10, 0, 20, 20, back)
        Hearing.onWorldSound(12, 11, 0, 20, 20, front)
        local poses = {}
        HeardFigures.forEach(0, 100000, 3000, 1500, function(record)
            poses[record.source] = record.figure.pose
        end)
        T.eq(poses[back], "lieback", "on its back")
        T.eq(poses[front], "liefront", "on its front")
    end)
end

function tests.a_crawler_crawls_and_an_unreadable_side_lies_on_its_back()
    local EcholocationScan = require("TotalBlindness/EcholocationScan")
    inWorld(function(_, _, _, HeardFigures)
        local crawler = zombieAt(13.5, 10.5, 0, true, true)
        function crawler:isCrawling() return true end
        local odd = zombieAt(12.5, 11.5, 0, true, true)
        function odd:isFallOnFront() error("no such method") end
        Hearing.onWorldSound(13, 10, 0, 20, 20, crawler)
        Hearing.onWorldSound(12, 11, 0, 20, 20, odd)
        local poses = {}
        HeardFigures.forEach(0, 100000, 3000, 1500, function(record)
            poses[record.source] = record.figure.pose
        end)
        T.eq(poses[crawler], "crawl", "crawling on the floor is crawling")
        T.eq(poses[odd], "lieback", "a side that cannot be read: on its back")
    end)
    EcholocationScan._resetFailures()
end

-- Drawn where they are, a floor up or down, they would stand by the player (the owner, 2026-10-20).
function tests.a_sound_on_another_floor_shows_nothing()
    inWorld(function(_, _, EchoStore, HeardFigures)
        local above = zombieAt(13.5, 10.5, 1)
        Hearing.onWorldSound(13, 10, 1, 20, 20, above)
        T.eq(EchoStore.count(0), 0, "no ring for a zombie upstairs")
        T.truthy(not HeardFigures.heardSince(0, above, 0), "and no silhouette")
        Hearing.onWorldSound(13, 10, -1, 20, 20, zombieAt(13.5, 10.5, -1))
        T.eq(EchoStore.count(0), 0, "nor for one in the basement")
        Hearing.onWorldSound(12, 10, 0.5, 20, 20, zombieAt(12.5, 10.5, 0.5))
        T.eq(EchoStore.count(0), 1, "one half way up the stairs is still on the player's floor")
    end)
end

function tests.only_zombies_on_the_players_floor_are_heard_moaning()
    inWorld(function(player, _, EchoStore, HeardFigures)
        local here, above, below = zombieAt(12.5, 10.5, 0), zombieAt(10.5, 11.5, 1), zombieAt(11.5, 10.5, -1)
        local list = { here, above, below }
        getCell = function()
            return { getGridSquare = function() return nil end, getObjectListForLua = function()
                return { size = function() return #list end, get = function(_, i) return list[i + 1] end }
            end }
        end
        Hearing.reset(0)
        Hearing.update(player)
        T.eq(EchoStore.count(0), 1, "only the zombie on the player's floor")
        T.truthy(HeardFigures.heardSince(0, here, 0), "it stays as a silhouette")
        T.truthy(not HeardFigures.heardSince(0, above, 0), "not the one upstairs")
        T.truthy(not HeardFigures.heardSince(0, below, 0), "nor the one below")
        Hearing.reset(0)
    end)
end

return tests
