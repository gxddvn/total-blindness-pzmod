---The single answer to "is this player blind?". Other modules call isActive instead of checking the
---trait themselves (docs/architecture.md, rule 1).
local Log = require("TotalBlindness/Log")
local Registries = require("TotalBlindness/Registries")

local BlindnessManager = {}

local reportedMissingTrait = false

---@param player IsoPlayer|nil
---@return boolean
function BlindnessManager.isActive(player)
    if player == nil then
        return false
    end
    local trait = Registries.getTotalBlindnessTrait()
    if trait == nil then
        if not reportedMissingTrait then
            reportedMissingTrait = true
            Log.error("trait '" .. Registries.TOTAL_BLINDNESS_TRAIT_ID
                .. "' is not registered; media/registries.lua did not run or failed")
        end
        return false
    end
    return player:hasTrait(trait)
end

return BlindnessManager
