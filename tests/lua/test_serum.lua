local Serum = require("TotalBlindness/Serum")
local SerumSpawn = require("TotalBlindness/SerumSpawn")

local tests = {}

function tests.serums_go_to_secure_places_first()
    T.eq(Serum.placeKind("laboratory", "counter"), Serum.SECURE, "lab")
    T.eq(Serum.placeKind("armystorage", "shelves"), Serum.SECURE, "military storage")
    T.eq(Serum.placeKind("warehouse", "militarycrate"), Serum.SECURE, "military crate anywhere")
    T.eq(Serum.placeKind("pharmacystorage", "shelves"), Serum.PHARMACY, "pharmacy storeroom")
    T.eq(Serum.placeKind("kitchen", "fridge"), nil, "anywhere else: never")
    T.eq(Serum.placeKind(nil, nil), nil, "nothing")
end

local function facts(place, overrides)
    local f = { place = place, spawned = 0, maxCount = 2, secureChance = 0.3, pharmacyChance = 0.02,
        pharmacySpawned = 0, buildingHasOne = false }
    for k, v in pairs(overrides or {}) do f[k] = v end
    return f
end

function tests.never_more_than_the_world_count_and_one_per_building()
    T.truthy(Serum.shouldSpawn(facts(Serum.SECURE), 0.1), "lab roll under 30 %")
    T.eq(Serum.shouldSpawn(facts(Serum.SECURE), 0.5), false, "lab roll over")
    T.eq(Serum.shouldSpawn(facts(Serum.PHARMACY), 0.1), false, "pharmacy needs under 2 %")
    T.truthy(Serum.shouldSpawn(facts(Serum.PHARMACY), 0.01), "pharmacy under 2 %")
    T.eq(Serum.shouldSpawn(facts(Serum.SECURE, { spawned = 2 }), 0), false, "two already: never a third")
    T.eq(Serum.shouldSpawn(facts(nil), 0), false, "not a serum place")
    T.eq(Serum.shouldSpawn(facts(Serum.SECURE, { buildingHasOne = true }), 0), false, "a second in the same building: no")
    T.eq(Serum.shouldSpawn(facts(Serum.PHARMACY, { pharmacySpawned = 1 }), 0), false,
        "pharmacies take at most one: the other is left for a secure place")
    T.eq(Serum.shouldSpawn(facts(Serum.PHARMACY, { maxCount = 1 }), 0), false, "with one serum, only secure places")
end

function tests.treatment_is_not_guaranteed()
    T.truthy(Serum.succeeds(0.1, 0.05), "a lucky roll")
    T.eq(Serum.succeeds(0.1, 0.5), false, "most rolls fail")
    T.eq(Serum.succeeds(0, 0), false, "chance 0 never works")
end

function tests.spawning_counts_in_world_mod_data()
    local store = {}
    ModData = { getOrCreate = function(name) store[name] = store[name] or {}; return store[name] end }
    local saved = ZombRandFloat
    ZombRandFloat = function() return 0 end -- every roll succeeds
    SandboxVars = nil
    local added = 0
    local function containerIn(keyId)
        local square = { getX = function() return 1 end, getY = function() return 2 end, getZ = function() return 0 end,
            getBuilding = function() return { getDef = function() return { getKeyId = function() return keyId end } end } end }
        return { AddItem = function(_, fullType) if fullType == Serum.TYPE then added = added + 1 end end,
            getParent = function() return { getSquare = function() return square end } end }
    end
    for _ = 1, 5 do SerumSpawn.onFillContainer("laboratory", "counter", containerIn(7)) end
    T.eq(added, 1, "one lab building gives one serum, however many containers it has")
    for building = 8, 12 do SerumSpawn.onFillContainer("laboratory", "counter", containerIn(building)) end
    SerumSpawn.onFillContainer("kitchen", "fridge", containerIn(99))
    T.eq(added, 2, "two serums, in two buildings, however many labs are looted")
    T.eq(store[Serum.MOD_DATA].serumsSpawned, 2, "counted in world ModData")
    ZombRandFloat = saved
    ModData = nil
end

return tests
