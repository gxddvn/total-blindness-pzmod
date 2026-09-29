---The Optic Nerve Serum (spec v2 §48–53): a rare, one-dose treatment for Total Blindness. It succeeds only
---with the sandbox chance SerumSuccessChance (10 % by default); success turns Total Blindness into vanilla's
---Short Sighted (§52: use the game's own myopia), failure leaves the blindness and uses the dose, with no other
---effect (§53). The treatment runs in the action's complete(), so in multiplayer the server applies it and
---sends the traits to the player (docs/game-api.md §8).
---Spawning: SerumCount per world (2), counted in global ModData so no login or restart adds more (§51);
---high chance in secure labs and military storage, low in pharmacies (§49–50, server/TotalBlindness/SerumSpawn.lua).
local Log = require("TotalBlindness/Log")
local Settings = require("TotalBlindness/Settings")
local Registries = require("TotalBlindness/Registries")

local Serum = {}

Serum.TYPE = "TotalBlindness.OpticNerveSerum"
Serum.MOD_DATA = "TotalBlindness"

-- Loot rooms and containers (vanilla Distributions.lua names) and which chance applies there.
Serum.SECURE = "secure"
Serum.PHARMACY = "pharmacy"
local ROOMS = {
    laboratory = Serum.SECURE,
    armystorage = Serum.SECURE,
    medicalstorage = Serum.PHARMACY,
    pharmacystorage = Serum.PHARMACY,
}
local CONTAINERS = {
    militarycrate = Serum.SECURE,
}

---Pure: which kind of place a filled container is in, or nil for anywhere else.
---@return string|nil Serum.SECURE or Serum.PHARMACY
function Serum.placeKind(roomName, containerType)
    return (roomName ~= nil and ROOMS[roomName]) or (containerType ~= nil and CONTAINERS[containerType]) or nil
end

---Pure: whether a filled container gets a serum.
---@param place string|nil from placeKind
---@param spawned integer serums already in the world
---@param roll number 0..1
function Serum.shouldSpawn(place, spawned, maxCount, secureChance, pharmacyChance, roll)
    if place == nil or spawned >= maxCount then
        return false
    end
    local chance = place == Serum.SECURE and secureChance or pharmacyChance
    return roll < chance
end

---Pure: whether a treatment works.
function Serum.succeeds(chance, roll)
    return roll < chance
end

---Uses the dose on the player and applies the result. Runs where the game applies action results (single
---player, or the server in multiplayer).
---@return boolean cured
function Serum.treat(player, item)
    local inventory = player:getInventory()
    inventory:Remove(item)
    if isServer() then
        sendRemoveItemFromContainer(inventory, item)
    end
    local chance = Settings.get("SerumSuccessChance")
    local cured = Serum.succeeds(chance, ZombRandFloat(0, 1))
    if cured then
        local traits = player:getCharacterTraits()
        local blindness = Registries.getTotalBlindnessTrait()
        if blindness ~= nil then
            traits:remove(blindness)
        end
        if not player:hasTrait(CharacterTrait.SHORT_SIGHTED) then
            traits:add(CharacterTrait.SHORT_SIGHTED)
        end
        sendSyncPlayerFields(player, 0x00000002) -- PF_Traits (vanilla ISReadABook.lua:372)
        HaloTextHelper.addGoodText(player, getText("IGUI_TotalBlindness_SerumWorked"))
    else
        HaloTextHelper.addBadText(player, getText("IGUI_TotalBlindness_SerumFailed"))
    end
    Log.info("serum used by player " .. tostring(player:getUsername()) .. ": " .. (cured and "cured" or "no effect")
        .. " (chance " .. tostring(chance) .. ")")
    return cured
end

return Serum
