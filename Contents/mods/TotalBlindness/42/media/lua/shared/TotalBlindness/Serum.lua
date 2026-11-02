---The Optic Nerve Serum (spec v2 §48–53): a rare, one-dose treatment for Total Blindness. An injection succeeds
---with the sandbox chance SerumSuccessChance (25 % by default), and the world's last serum always does: the
---SerumCount-th injected in the world, whoever injects it (SerumLastAlwaysWorks, on by default; design D18).
---Success turns Total Blindness into vanilla's Short Sighted (§52: use the game's own myopia), failure leaves the
---blindness and uses the dose, with no other effect (§53). The treatment runs in the action's complete(), so in
---multiplayer the server applies it and sends the traits to the player (docs/game-api.md §8); the injections are
---counted there, in world ModData, like the serums spawned.
---Spawning: SerumCount per world (2), counted in global ModData so no login or restart adds more (§51);
---high chance in secure labs and military storage, low in pharmacies (§49–50, server/TotalBlindness/SerumSpawn.lua).
local Log = require("TotalBlindness/Log")
local Settings = require("TotalBlindness/Settings")
local Registries = require("TotalBlindness/Registries")
local BlindnessManager = require("TotalBlindness/BlindnessManager")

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

---Pure: whether a filled container gets a serum. Two serums should be at two different places (§51), so a
---building that already had one gets no other; pharmacies may take at most one, so the rest is left for the
---secure places (§49–50).
---facts: { place (from placeKind), spawned, maxCount, secureChance, pharmacyChance, pharmacySpawned,
---  buildingHasOne }
---@param roll number 0..1
function Serum.shouldSpawn(facts, roll)
    if facts.place == nil or facts.spawned >= facts.maxCount or facts.buildingHasOne then
        return false
    end
    if facts.place == Serum.PHARMACY then
        return facts.pharmacySpawned < math.min(1, facts.maxCount - 1) and roll < facts.pharmacyChance
    end
    return roll < facts.secureChance
end

---Pure: whether a treatment works.
function Serum.succeeds(chance, roll)
    return roll < chance
end

---Pure: the chance of the next injection in a world where `used` serums were injected before, of `count` the world
---has. The last of them, and any beyond (a debug one), always works when `lastWorks`.
function Serum.chanceFor(chance, used, count, lastWorks)
    if lastWorks and used + 1 >= count then
        return 1
    end
    return chance
end

---The serums injected in this world so far, by anyone (world ModData: saved with the world, on the server in
---multiplayer).
function Serum.used()
    return ModData.getOrCreate(Serum.MOD_DATA).serumsUsed or 0
end

function Serum.setUsed(used)
    ModData.getOrCreate(Serum.MOD_DATA).serumsUsed = used
end

---Uses the dose on the player and applies the result. Runs where the game applies action results (single
---player, or the server in multiplayer).
---@return boolean cured
function Serum.treat(player, item)
    if not BlindnessManager.isActive(player) then
        return false -- checked again where it is applied: a dose is never wasted on someone who can see
    end
    local inventory = player:getInventory()
    inventory:Remove(item)
    if isServer() then
        sendRemoveItemFromContainer(inventory, item)
    end
    local used = Serum.used()
    Serum.setUsed(used + 1)
    local chance = Serum.chanceFor(Settings.get("SerumSuccessChance"), used, Settings.get("SerumCount"),
        Settings.get("SerumLastAlwaysWorks"))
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
        .. " (serum " .. tostring(used + 1) .. " of " .. tostring(Settings.get("SerumCount")) .. " in the world, chance "
        .. tostring(chance) .. ")")
    return cured
end

return Serum
