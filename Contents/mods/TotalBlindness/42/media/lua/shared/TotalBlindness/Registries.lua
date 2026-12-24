---Lua access to the ids registered in media/registries.lua, and to vanilla traits by id. Objects are
---looked up in the game's registry (as vanilla does, e.g. shared/Foraging/forageSystem.lua), so nothing
---depends on Lua globals surviving a Lua reload.
local Registries = {}

Registries.TOTAL_BLINDNESS_TRAIT_ID = "totalblindness:totalblindness"

---side -> what happened to that eye -> trait id (Eyes); an infected one still sees
Registries.EYE_TRAIT_IDS = {
    left = { blind = "totalblindness:lefteyeblind", lost = "totalblindness:lefteyelost",
        infected = "totalblindness:lefteyeinfected" },
    right = { blind = "totalblindness:righteyeblind", lost = "totalblindness:righteyelost",
        infected = "totalblindness:righteyeinfected" },
}

---id -> CharacterTrait (only successful lookups are cached)
local traits = {}

---@param id string e.g. "base:keenhearing"
---@return CharacterTrait|nil nil if the id is not registered
function Registries.getTrait(id)
    local trait = traits[id]
    if trait == nil then
        trait = CharacterTrait.get(ResourceLocation.of(id))
        traits[id] = trait
    end
    return trait
end

---@return CharacterTrait|nil nil if the id was never registered
function Registries.getTotalBlindnessTrait()
    return Registries.getTrait(Registries.TOTAL_BLINDNESS_TRAIT_ID)
end

return Registries
