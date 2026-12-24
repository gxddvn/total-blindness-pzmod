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

function tests.from_the_guaranteed_injection_on_it_always_works()
    T.eq(Serum.chanceFor(0.25, 0, 2), 0.25, "the first injection: the chance")
    T.eq(Serum.chanceFor(0.25, 1, 2), 1, "the second: always")
    T.eq(Serum.chanceFor(0.25, 4, 2), 1, "any later one too")
    T.eq(Serum.chanceFor(0.25, 0, 1), 1, "guaranteed from the first")
    T.eq(Serum.chanceFor(0.25, 9, 0), 0.25, "0: never guaranteed")
end

local BORN = "totalblindness:totalblindness"

local function character(username, forename, blind)
    local traits = { [BORN] = blind }
    local player = {}
    function player:getUsername() return username end
    function player:getDescriptor()
        return { getForename = function() return forename end, getSurname = function() return "Ochoa" end }
    end
    function player:hasTrait(trait) return traits[trait] == true end
    function player:getCharacterTraits()
        return { remove = function(_, trait) traits[trait] = nil end, add = function(_, trait) traits[trait] = true end }
    end
    function player:getInventory() return { Remove = function() end } end
    return player, traits
end

function tests.injections_count_per_character_in_world_mod_data()
    local saved = { roll = ZombRandFloat, ModData = ModData,
        CharacterTrait = CharacterTrait, isServer = isServer, sendSyncPlayerFields = sendSyncPlayerFields,
        HaloTextHelper = HaloTextHelper, getText = getText, SandboxVars = SandboxVars }
    local store = {}
    ModData = { getOrCreate = function(name) store[name] = store[name] or {}; return store[name] end }
    CharacterTrait = { SHORT_SIGHTED = "short", get = function(id) return id end }
    isServer = function() return false end
    sendSyncPlayerFields = function() end
    HaloTextHelper = { addGoodText = function() end, addBadText = function() end }
    getText = function(key) return key end
    SandboxVars = nil -- the defaults: 25 %, always from the second injection
    ZombRandFloat = function() return 0.99 end -- every roll fails

    local first, traits = character("dom", "Dominga", true)
    T.eq(Serum.treat(first, {}), false, "the first injection with an unlucky roll: no effect")
    T.eq(Serum.treat(first, {}), true, "the second: cured whatever the roll")
    T.truthy(traits.short and not traits[BORN], "Short Sighted instead of Total Blindness")
    T.eq(Serum.tries(first), 2, "two injections counted")
    local another = character("dom", "Maria", true)
    T.eq(Serum.treat(another, {}), false, "the same player's next character starts afresh")
    local sighted = character("sam", "Sam", false)
    T.eq(Serum.treat(sighted, {}), false, "nothing to treat")
    T.eq(Serum.tries(sighted), 0, "a dose is never counted for someone who can see")
    T.eq(store[Serum.MOD_DATA].serumTries["dom|Dominga Ochoa"], 2, "kept in world ModData by account and name")
    local mixed, mixedTraits = character("ann", "Ann", nil)
    mixedTraits["totalblindness:lefteyelost"], mixedTraits["totalblindness:righteyeblind"] = true, true
    Serum.setTries(mixed, 1)
    T.eq(Serum.treat(mixed, {}), true, "one eye lost, the other blind: the blind one is treated")
    T.truthy(mixedTraits["totalblindness:lefteyelost"] and not mixedTraits["totalblindness:righteyeblind"],
        "the lost eye stays lost")
    local lost, lostTraits = character("bob", "Bob", nil)
    lostTraits["totalblindness:lefteyelost"], lostTraits["totalblindness:righteyelost"] = true, true
    T.eq(Serum.treat(lost, {}), false, "both eyes gone: nothing the serum can do")
    T.eq(Serum.tries(lost), 0, "and the dose is not counted")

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
