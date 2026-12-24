---The single answer to "is this player blind?", plus how well a blind player hears. Other modules ask
---here instead of checking traits themselves (docs/architecture.md, rule 1).
local Config = require("TotalBlindness/Config")
local Log = require("TotalBlindness/Log")
local Registries = require("TotalBlindness/Registries")
local Eyes = require("TotalBlindness/Eyes")

local BlindnessManager = {}

local reportedMissingTrait = false

---Blind from the start (the trait), or both eyes went out during the game (Eyes).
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
    return Eyes.bornBlind(player) or Eyes.bothInjured(player)
end

---Scales every hearing distance (echo reach, sound range): Keen Hearing hears further, Hard of Hearing
---less far. Deaf cannot be combined with Total Blindness.
---@param player IsoPlayer
---@return number
function BlindnessManager.hearingMultiplier(player)
    local multiplier = 1
    local keen = Registries.getTrait("base:keenhearing")
    if keen ~= nil and player:hasTrait(keen) then
        multiplier = multiplier * Config.hearing.keenMultiplier
    end
    local hard = Registries.getTrait("base:hardofhearing")
    if hard ~= nil and player:hasTrait(hard) then
        multiplier = multiplier * Config.hearing.hardMultiplier
    end
    return multiplier
end

return BlindnessManager
