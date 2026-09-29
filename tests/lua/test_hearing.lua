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

return tests
