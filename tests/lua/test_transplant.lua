-- Cutting out a zombie's eye and giving it to a player (Transplant, SurgeryLoot, design D19).
local Transplant = require("TotalBlindness/Transplant")
local Surgery = require("TotalBlindness/Surgery")
local Eyes = require("TotalBlindness/Eyes")

local tests = {}

local GLOBALS = { "sendSyncPlayerFields", "HaloTextHelper", "ZombRandFloat", "SandboxVars", "isServer", "getGameTime",
    "Perks" }

local function inGame(fn)
    local saved, world = {}, { roll = 0.99, hours = 100 }
    for _, name in ipairs(GLOBALS) do saved[name] = _G[name] end
    sendSyncPlayerFields = function() end
    HaloTextHelper = { addBadText = function() end, addGoodText = function() end }
    ZombRandFloat = function() return world.roll end
    SandboxVars = nil
    isServer = function() return false end
    getGameTime = function() return { getWorldAgeHours = function() return world.hours end } end
    Perks = { Doctor = "doctor" }
    local ok, err = pcall(fn, world)
    for _, name in ipairs(GLOBALS) do _G[name] = saved[name] end
    if not ok then error(err, 0) end
end

local function character(level, ...)
    local traits, items = {}, {}
    local inventory = {}
    function inventory:AddItem(fullType)
        local item = { fullType = fullType, age = 0 }
        function item:getContainer() return inventory end
        function item:getOffAge() return 1 end
        function item:setAge(age) self.age = age end
        function item:updateAge() end
        function item:isFresh() return self.age < 1 end
        function item:UseAndSync() inventory:Remove(self) end
        items[#items + 1] = item
        return item
    end
    function inventory:Remove(item)
        for i = #items, 1, -1 do
            if items[i] == item then table.remove(items, i) end
        end
    end
    function inventory:getAllTypeRecurse(fullType)
        local found = {}
        for _, item in ipairs(items) do
            if item.fullType == fullType then found[#found + 1] = item end
        end
        return { size = function() return #found end, get = function(_, i) return found[i + 1] end }
    end
    function inventory:getFirstTypeRecurse(fullType)
        local found = inventory:getAllTypeRecurse(fullType)
        return found:size() > 0 and found:get(0) or nil
    end
    for i = 1, select("#", ...) do inventory:AddItem(select(i, ...)) end
    return {
        getInventory = function() return inventory end,
        getPerkLevel = function() return level end,
        getUsername = function() return "ann" end,
        hasTrait = function(_, t) return traits[t] == true end,
        getCharacterTraits = function()
            return { add = function(_, t) traits[t] = true end, remove = function(_, t) traits[t] = nil end }
        end,
        has = function(fullType) return inventory:getFirstTypeRecurse(fullType) end,
    }
end

local function body(spec)
    local data = {}
    return { isZombie = function() return spec.human ~= true end, isSkeleton = function() return spec.bones == true end,
        getDeathTime = function() return spec.died or 99 end, getModData = function() return data end }
end

function tests.an_eye_comes_from_a_fresh_zombie_that_still_has_one()
    inGame(function(world)
        local ann = character(10, Transplant.SPOON)
        local function missing(spec) return Transplant.missingForHarvest(Transplant.harvestFacts(ann, body(spec))) end
        T.eq(#missing({}), 0)
        T.eq(missing({ human = true })[1], "UI_TotalBlindness_Harvest_Body", "not a person's")
        T.eq(missing({ bones = true })[1], "UI_TotalBlindness_Harvest_Body")
        T.eq(missing({ died = 87 })[1], "UI_TotalBlindness_Harvest_Body", "dead for 13 hours")
        T.eq(Transplant.missingForHarvest(Transplant.harvestFacts(character(10), body({})))[1],
            "UI_TotalBlindness_Harvest_Spoon")
        local zombie = body({})
        Transplant.harvest(ann, zombie)
        T.truthy(Transplant.canGive(zombie), "one eye left")
        world.roll = 0 -- skill 10 never ruins one
        T.truthy(Transplant.harvest(ann, zombie) ~= nil)
        T.eq(Transplant.canGive(zombie), false)
        T.eq(Transplant.missingForHarvest(Transplant.harvestFacts(ann, zombie))[1], "UI_TotalBlindness_Harvest_NoEyes")
    end)
end

function tests.a_container_keeps_the_eye_and_a_bare_one_has_two_hours()
    inGame(function()
        local ann = character(10, Transplant.SPOON, Transplant.CONTAINER)
        T.eq(Transplant.harvest(ann, body({})).fullType, Transplant.EYE_IN_CONTAINER)
        T.eq(ann.has(Transplant.CONTAINER), nil, "the container holds it now")
        local bare = Transplant.harvest(ann, body({}))
        T.eq(bare.fullType, Transplant.EYE)
        T.near((1 - bare.age) * 24, 2, 1e-6, "hours it stays fresh")
        T.eq(Transplant.findEye(ann.getInventory()).fullType, Transplant.EYE_IN_CONTAINER, "the kept one is used first")
        bare.age = 1.1
        ann.has(Transplant.EYE_IN_CONTAINER).age = 1
        T.eq(Transplant.findEye(ann.getInventory()), nil, "spoiled eyes are no use")
    end)
end

function tests.unskilled_hands_ruin_eyes_and_keep_the_container()
    inGame(function(world)
        T.near(Transplant.spoilChance(0), 0.5)
        T.near(Transplant.spoilChance(10), 0)
        local bob, zombie = character(0, Transplant.SPOON, Transplant.CONTAINER), body({})
        world.roll = 0.4
        T.eq(Transplant.harvest(bob, zombie), nil)
        T.truthy(bob.has(Transplant.CONTAINER) ~= nil)
        Transplant.harvest(bob, zombie)
        T.eq(Transplant.canGive(zombie), false, "a ruined eye is gone too")
    end)
end

function tests.a_new_eye_sees_or_stays_in_blind()
    inGame(function(world)
        local surgeon, patient = character(10, Transplant.EYE_IN_CONTAINER, "Base.SutureNeedle"), character(0)
        Eyes.set(patient, "left", Eyes.LOST)
        Eyes.set(patient, "right", Eyes.LOST)
        T.eq(Transplant.operate(surgeon, patient, "left"), false, "0.99 is over the 25 %")
        T.eq(Eyes.state(patient, "left"), Eyes.BLIND, "the serum or the surgery may still help")
        T.eq(surgeon.has(Transplant.EYE_IN_CONTAINER), nil, "the eye is used")
        T.eq(surgeon.has("Base.SutureNeedle"), nil, "so is the needle")
        T.eq(Transplant.operate(surgeon, patient, "right"), nil, "no eye: nothing happens")
        world.roll = 0.1
        surgeon.getInventory():AddItem(Transplant.EYE)
        T.eq(Transplant.operate(surgeon, patient, "left"), nil, "the left socket is taken: nothing is used")
        T.truthy(surgeon.has(Transplant.EYE) ~= nil)
        T.eq(Transplant.operate(surgeon, patient, "right"), true)
        T.eq(Eyes.state(patient, "right"), Eyes.HEALTHY)
        T.eq(Eyes.state(patient, "left"), Eyes.BLIND, "only the eye operated on")
    end)
end

function tests.the_world_can_switch_transplants_off()
    inGame(function(world)
        SandboxVars = { TotalBlindness = { EyeTransplants = false } }
        world.roll = 0
        local surgeon, patient = character(10, Transplant.EYE), character(0)
        Eyes.set(patient, "left", Eyes.LOST)
        T.eq(Transplant.operate(surgeon, patient, "left"), nil)
        T.eq(Eyes.state(patient, "left"), Eyes.LOST)
    end)
end

function tests.an_operation_without_an_eye_says_so()
    local tools = {}
    for i = 1, #Surgery.TOOLS do tools[Surgery.TOOLS[i].key] = true end
    local facts = { samePerson = false, patientBlind = true, surgeonLevel = 10, minLevel = 10, roomOk = true,
        patientSettled = true, distance = 1, tools = tools, eyeMissing = true }
    T.eq(Surgery.missing(facts)[1], "UI_TotalBlindness_Surgery_Eye")
    facts.eyeMissing = false
    T.eq(#Surgery.missing(facts), 0)
end

function tests.the_tools_spawn_next_to_scalpels_only()
    local SurgeryLoot = require("TotalBlindness/SurgeryLoot")
    local extra = SurgeryLoot.companions("Scalpel", 10)
    T.eq(extra[1], Transplant.SPOON)
    T.eq(extra[2], 3)
    T.eq(extra[4], 5)
    T.eq(SurgeryLoot.companions("Tweezers", 10), nil)
end

return tests
