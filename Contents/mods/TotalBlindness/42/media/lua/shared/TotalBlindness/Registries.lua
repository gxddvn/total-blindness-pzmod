---Lua access to the ids registered in media/registries.lua. Objects are looked up by id in the game's
---registry (as vanilla does, e.g. shared/Foraging/forageSystem.lua), so nothing depends on Lua globals
---surviving a Lua reload.
local Registries = {}

Registries.TOTAL_BLINDNESS_TRAIT_ID = "totalblindness:totalblindness"

local totalBlindnessTrait = nil

---@return CharacterTrait|nil nil if the id was never registered
function Registries.getTotalBlindnessTrait()
    if totalBlindnessTrait == nil then
        totalBlindnessTrait = CharacterTrait.get(ResourceLocation.of(Registries.TOTAL_BLINDNESS_TRAIT_ID))
    end
    return totalBlindnessTrait
end

return Registries
