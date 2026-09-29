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

function tests.never_more_than_the_world_count()
    T.truthy(Serum.shouldSpawn(Serum.SECURE, 0, 2, 0.3, 0.02, 0.1), "lab roll under 30 %")
    T.eq(Serum.shouldSpawn(Serum.SECURE, 0, 2, 0.3, 0.02, 0.5), false, "lab roll over")
    T.eq(Serum.shouldSpawn(Serum.PHARMACY, 0, 2, 0.3, 0.02, 0.1), false, "pharmacy needs under 2 %")
    T.eq(Serum.shouldSpawn(Serum.SECURE, 2, 2, 0.3, 0.02, 0), false, "two already: never a third")
    T.eq(Serum.shouldSpawn(nil, 0, 2, 1, 1, 0), false, "not a serum place")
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
    local container = { AddItem = function(_, fullType) if fullType == Serum.TYPE then added = added + 1 end end,
        getParent = function() return nil end }
    for _ = 1, 5 do SerumSpawn.onFillContainer("laboratory", "counter", container) end
    SerumSpawn.onFillContainer("kitchen", "fridge", container)
    T.eq(added, 2, "two serums, however many labs are looted")
    T.eq(store[Serum.MOD_DATA].serumsSpawned, 2, "counted in world ModData")
    ZombRandFloat = saved
    ModData = nil
end

return tests
