---The enucleation spoon and the eye container (Transplant) spawn wherever a scalpel does, rarer than it: hospitals,
---clinics, morgues, laboratories, doctors' bags. Not at all when the world has eye transplants switched off.
local Log = require("TotalBlindness/Log")
local LootLists = require("TotalBlindness/LootLists")
local Transplant = require("TotalBlindness/Transplant")

local SurgeryLoot = {}

local SPOON_RATIO, CONTAINER_RATIO = 0.3, 0.5 -- of the scalpel's weight in the same list

---Pure: what to add next to a scalpel, for LootLists.
function SurgeryLoot.companions(name, weight)
    if name ~= "Scalpel" and name ~= "Base.Scalpel" then
        return nil
    end
    return { Transplant.SPOON, weight * SPOON_RATIO, Transplant.CONTAINER, weight * CONTAINER_RATIO }
end

local function onPreDistributionMerge()
    if Transplant.enabled() then
        local added = LootLists.addEverywhere(SurgeryLoot.companions)
        Log.info("eye surgery tools added to " .. tostring(added) .. " loot entries")
    end
end

Events.OnPreDistributionMerge.Add(onPreDistributionMerge)

return SurgeryLoot
