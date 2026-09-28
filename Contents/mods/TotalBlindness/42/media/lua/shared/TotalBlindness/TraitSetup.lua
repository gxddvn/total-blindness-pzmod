---Boot-time adjustments to trait definitions.
local Log = require("TotalBlindness/Log")
local Registries = require("TotalBlindness/Registries")

local TraitSetup = {}

---Makes the exclusions from our script (MutuallyExclusiveTraits) work in both directions.
---Character creation only checks the exclusion list of the trait being offered
---(CharacterCreationProfession:isTraitExcluded), and vanilla traits don't list ours. Without this,
---Deaf could still be picked after Total Blindness.
function TraitSetup.makeExclusionsMutual()
    local ours = Registries.getTotalBlindnessTrait()
    local ourDefinition = ours and CharacterTraitDefinition.getCharacterTraitDefinition(ours)
    if ourDefinition == nil then
        return -- a missing registration is reported by BlindnessManager
    end
    local exclusive = ourDefinition:getMutuallyExclusiveTraits()
    for i = 0, exclusive:size() - 1 do
        local other = exclusive:get(i)
        local otherDefinition = CharacterTraitDefinition.getCharacterTraitDefinition(other)
        if otherDefinition ~= nil then
            local list = otherDefinition:getMutuallyExclusiveTraits()
            if not list:contains(ours) then
                pcall(function() list:add(ours) end)
            end
            local mutual = otherDefinition:getMutuallyExclusiveTraits():contains(ours)
            Log.info("exclusion with " .. tostring(other) .. " is "
                .. (mutual and "mutual" or "ONE-WAY: pick order matters"))
        end
    end
end

return TraitSetup
