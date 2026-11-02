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

function tests.the_worlds_last_serum_always_works()
    T.eq(Serum.chanceFor(0.25, 0, 2, true), 0.25, "the first of two: the chance")
    T.eq(Serum.chanceFor(0.25, 1, 2, true), 1, "the second of two is the last: always")
    T.eq(Serum.chanceFor(0.25, 4, 2, true), 1, "one beyond the world's count (debug): always")
    T.eq(Serum.chanceFor(0.25, 1, 3, true), 0.25, "the second of three: the chance")
    T.eq(Serum.chanceFor(0.25, 0, 1, true), 1, "a world of one serum: it is the last")
    T.eq(Serum.chanceFor(0.25, 1, 2, false), 0.25, "switched off: only the chance")
end

local function character(username, blind)
    local traits = { blind = blind }
    local player = {}
    function player:getUsername() return username end
    function player:hasTrait(trait) return traits[trait] == true end
    function player:getCharacterTraits()
        return { remove = function(_, trait) traits[trait] = nil end, add = function(_, trait) traits[trait] = true end }
    end
    function player:getInventory() return { Remove = function() end } end
    return player, traits
end

function tests.injections_count_for_the_whole_world()
    local Registries = require("TotalBlindness/Registries")
    local saved = { trait = Registries.getTotalBlindnessTrait, roll = ZombRandFloat, ModData = ModData,
        CharacterTrait = CharacterTrait, isServer = isServer, sendSyncPlayerFields = sendSyncPlayerFields,
        HaloTextHelper = HaloTextHelper, getText = getText, SandboxVars = SandboxVars }
    local store = {}
    ModData = { getOrCreate = function(name) store[name] = store[name] or {}; return store[name] end }
    Registries.getTotalBlindnessTrait = function() return "blind" end
    CharacterTrait = { SHORT_SIGHTED = "short" }
    isServer = function() return false end
    sendSyncPlayerFields = function() end
    HaloTextHelper = { addGoodText = function() end, addBadText = function() end }
    getText = function(key) return key end
    SandboxVars = nil -- the defaults: 25 %, two serums a world, the last always works
    ZombRandFloat = function() return 0.99 end -- every roll fails

    local sighted = character("sam", false)
    T.eq(Serum.treat(sighted, {}), false, "nothing to treat")
    T.eq(Serum.used(), 0, "a dose is never counted for someone who can see")
    local first = character("ann", true)
    T.eq(Serum.treat(first, {}), false, "the world's first serum with an unlucky roll: no effect")
    local second, traits = character("bob", true)
    T.eq(Serum.treat(second, {}), true, "the world's last serum, whoever injects it: cured whatever the roll")
    T.truthy(traits.short and not traits.blind, "Short Sighted instead of Total Blindness")
    T.eq(store[Serum.MOD_DATA].serumsUsed, 2, "counted in world ModData")

    Registries.getTotalBlindnessTrait = saved.trait
    ZombRandFloat, ModData, CharacterTrait, isServer = saved.roll, saved.ModData, saved.CharacterTrait, saved.isServer
    sendSyncPlayerFields, HaloTextHelper, getText = saved.sendSyncPlayerFields, saved.HaloTextHelper, saved.getText
    SandboxVars = saved.SandboxVars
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
