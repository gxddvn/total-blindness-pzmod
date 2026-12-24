-- The test kit's scenarios of losing sight (tools/testkit, design D19): every scene can be played with what the kit
-- has, and one runs from start to end against the mod's own modules.
local KIT = "tools/testkit/TotalBlindnessTestKit/42/media/lua/client/?.lua;"
if not string.find(package.path, KIT, 1, true) then package.path = KIT .. package.path end

local tests = {}

function tests.every_step_of_every_scene_has_a_handler()
    local Scenarios = require("TotalBlindnessScenarios")
    T.truthy(#Scenarios.SCENES >= 10, "scenes")
    for _, spec in ipairs(Scenarios.SCENES) do
        for _, step in ipairs(spec.steps) do
            T.truthy(step.kind == "wait" or Scenarios.Steps[step.kind] ~= nil, spec.label .. ": " .. step.kind)
        end
    end
end

function tests.a_scene_hurts_an_eye_through_the_mod_and_puts_everything_back()
    local names = { "Events", "isGamePaused", "getTimestampMs", "triggerEvent", "SandboxVars", "HaloTextHelper",
        "sendSyncPlayerFields", "ZombRandFloat", "instanceof", "isClient", "ItemBodyLocation" }
    local saved = {}
    for _, name in ipairs(names) do saved[name] = _G[name] end
    local handlers, now, traits = {}, 0, {}
    Events = setmetatable({}, { __index = function(_, name)
        return { Add = function(fn) handlers[name] = handlers[name] or {}; table.insert(handlers[name], fn) end }
    end })
    local function fire(name, ...)
        for _, fn in ipairs(handlers[name] or {}) do fn(...) end
    end
    isGamePaused = function() return false end
    getTimestampMs = function() return now end
    triggerEvent = fire
    SandboxVars = { TotalBlindness = { EyeChanceCar = 0.1 } }
    HaloTextHelper = { addText = function() end, addBadText = function() end }
    sendSyncPlayerFields = function() end
    ZombRandFloat = function() return 0.5 end
    instanceof = function(object, class) return object.class == class end
    isClient = function() return false end
    ItemBodyLocation = {}
    package.loaded["TimedActions/ISDrinkFluidAction"] = true
    package.loaded["TotalBlindness/EyeHazardEvents"], package.loaded["TotalBlindnessScenarios"] = nil, nil
    local ok, err = pcall(function()
        require("TotalBlindness/EyeHazardEvents")
        local Scenarios = require("TotalBlindnessScenarios")
        local god, healed = true, 0
        local player = { class = "IsoPlayer" }
        function player:hasTrait(trait) return traits[trait] == true end
        function player:getCharacterTraits()
            return { add = function(_, t) traits[t] = true end, remove = function(_, t) traits[t] = nil end }
        end
        function player:getUsername() return "sam" end
        function player:isDead() return false end
        function player:isGodMod() return god end
        function player:setGodMod(on) god = on end
        function player:isInvisible() return false end
        function player:setInvisible() end
        function player:getVehicle() return nil end
        function player:getAttackedBy() return nil end
        function player:getWornItem() return nil end
        function player:getBodyDamage()
            return { RestoreToFullHealth = function() healed = healed + 1 end, setInfected = function() end }
        end
        local car
        for _, spec in ipairs(Scenarios.SCENES) do
            if spec.steps[1].kind == "car" then car = spec end
        end
        Scenarios.play(player, car)
        T.eq(SandboxVars.TotalBlindness.EyeChanceCar, 1, "sure while it plays")
        T.eq(god, false, "god mode would keep the eyes safe")
        for _ = 1, 40 do
            now = now + 200
            fire("OnTick")
        end
        T.truthy(traits["totalblindness:righteyeblind"], "the mod blinded one eye")
        T.eq(traits["totalblindness:lefteyeblind"], nil, "one only")
        T.eq(SandboxVars.TotalBlindness.EyeChanceCar, 0.1, "the world's chance is back")
        T.eq(SandboxVars.TotalBlindness.EyeProtectionGlasses, nil, "a setting the world never had is gone again")
        T.eq(god, true)
        T.eq(healed, 1)
    end)
    for _, name in ipairs(names) do _G[name] = saved[name] end
    if not ok then error(err, 0) end
end

-- «з першого разу може і ні, а от з третього по-любому ... це тільки для тесту» (the owner, 2026-12-24)
function tests.the_third_operation_always_works_in_the_kit_only()
    local names = { "Events", "SandboxVars", "HaloTextHelper", "sendSyncPlayerFields", "ZombRandFloat", "isServer" }
    local saved = {}
    for _, name in ipairs(names) do saved[name] = _G[name] end
    Events = setmetatable({}, { __index = function() return { Add = function() end } end })
    SandboxVars = { TotalBlindness = {} }
    HaloTextHelper = { addText = function() end, addBadText = function() end, addGoodText = function() end }
    sendSyncPlayerFields = function() end
    ZombRandFloat = function() return 0.99 end -- as unlucky as can be
    isServer = function() return false end
    package.loaded["TotalBlindnessScenarios"] = nil
    local ok, err = pcall(function()
        local Scenarios, Eyes = require("TotalBlindnessScenarios"), require("TotalBlindness/Eyes")
        local function person()
            local traits, items = {}, {}
            local inventory = {}
            function inventory:AddItem(item)
                if type(item) == "string" then
                    local fullType = item
                    item = { fullType = fullType, updateAge = function() end, isFresh = function() return true end,
                        UseAndSync = function() end, getContainer = function() return inventory end }
                end
                items[#items + 1] = item
                return item
            end
            function inventory:Remove(item)
                for i = #items, 1, -1 do
                    if items[i] == item then table.remove(items, i) end
                end
            end
            function inventory:getFirstTypeRecurse(fullType)
                for _, item in ipairs(items) do
                    if item.fullType == fullType then return item end
                end
            end
            function inventory:getAllTypeRecurse(fullType)
                local item = inventory:getFirstTypeRecurse(fullType)
                return { size = function() return item and 1 or 0 end, get = function() return item end }
            end
            return { hasTrait = function(_, t) return traits[t] == true end, getUsername = function() return "x" end,
                getInventory = function() return inventory end, getCharacterTraits = function()
                    return { add = function(_, t) traits[t] = true end, remove = function(_, t) traits[t] = nil end }
                end }
        end
        local s = { player = person(), attacker = person(), saved = {} }
        Eyes.set(s.player, "left", Eyes.LOST)
        Scenarios.operateOn(s)
        T.eq(Eyes.state(s.player, "left"), Eyes.BLIND, "the first may fail: the new eye is blind")
        Scenarios.operateOn(s)
        T.eq(Eyes.state(s.player, "left"), Eyes.BLIND, "the second may fail too")
        Scenarios.operateOn(s)
        T.eq(Eyes.state(s.player, "left"), Eyes.HEALTHY, "the third always works")
    end)
    for _, name in ipairs(names) do _G[name] = saved[name] end
    if not ok then error(err, 0) end
end

return tests
