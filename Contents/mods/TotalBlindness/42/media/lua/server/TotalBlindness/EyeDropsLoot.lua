---Eye drops (EyeInfection) spawn wherever vitamins do, rarer than them: bathrooms, pharmacies, clinics, first aid kits.
---Not at all when the world has eye injuries switched off.
local Log = require("TotalBlindness/Log")
local Settings = require("TotalBlindness/Settings")
local LootLists = require("TotalBlindness/LootLists")
local EyeInfection = require("TotalBlindness/EyeInfection")

local EyeDropsLoot = {}

local RATIO = 0.4 -- of the vitamins' weight in the same list

---Pure: what to add next to vitamins, for LootLists.
function EyeDropsLoot.companions(name, weight)
    if name ~= "PillsVitamins" and name ~= "Base.PillsVitamins" then
        return nil
    end
    return { EyeInfection.DROPS, weight * RATIO }
end

local function onPreDistributionMerge()
    if Settings.get("EyeInjuries") then
        local added = LootLists.addEverywhere(EyeDropsLoot.companions)
        Log.info("eye drops added to " .. tostring(added) .. " loot entries")
    end
end

Events.OnPreDistributionMerge.Add(onPreDistributionMerge)

return EyeDropsLoot
