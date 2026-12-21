---The Optic Nerve Serum (spec v2 §48–53): a rare, one-dose treatment for Total Blindness. An injection succeeds
---with the sandbox chance SerumSuccessChance (25 % by default), and always from the character's
---SerumGuaranteedAfter-th injection on (the second by default, so finding both of a world's serums cures for sure;
---design D18). Success turns Total Blindness into vanilla's Short Sighted (§52: use the game's own myopia), failure
---leaves the blindness and uses the dose, with no other effect (§53). The treatment runs in the action's
---complete(), so in multiplayer the server applies it and sends the traits to the player (docs/game-api.md §8).
---Injections are counted per character in world ModData, on the server: a player's own modData would not do, as a
---client sends its whole copy there when its memory changes (SpatialMemory.everyTenMinutes).
---Spawning: SerumCount per world (2), counted in global ModData so no login or restart adds more (§51);
---high chance in secure labs and military storage, low in pharmacies (§49–50, server/TotalBlindness/SerumSpawn.lua).
local Log = require("TotalBlindness/Log")
local Settings = require("TotalBlindness/Settings")
local Registries = require("TotalBlindness/Registries")
local BlindnessManager = require("TotalBlindness/BlindnessManager")
local Lang = require("TotalBlindness/Lang")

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

---Pure: the chance of a character's next injection after `tries` earlier ones (all failed: a cured character has no
---more). From injection number `guaranteedAfter` on it always works; 0 never guarantees one.
function Serum.chanceFor(chance, tries, guaranteedAfter)
    if guaranteedAfter ~= nil and guaranteedAfter > 0 and tries + 1 >= guaranteedAfter then
        return 1
    end
    return chance
end

---Whom an injection counts for: the account and the character's name, so a player's next character starts afresh.
function Serum.characterKey(player)
    local descriptor = player:getDescriptor()
    return tostring(player:getUsername()) .. "|" .. tostring(descriptor:getForename()) .. " "
        .. tostring(descriptor:getSurname())
end

---The injections a character has had, kept in world ModData (saved with the world, on the server in multiplayer).
function Serum.tries(player)
    local data = ModData.getOrCreate(Serum.MOD_DATA)
    return data.serumTries and data.serumTries[Serum.characterKey(player)] or 0
end

function Serum.setTries(player, tries)
    local data = ModData.getOrCreate(Serum.MOD_DATA)
    data.serumTries = data.serumTries or {}
    data.serumTries[Serum.characterKey(player)] = tries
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
    local tries = Serum.tries(player)
    Serum.setTries(player, tries + 1)
    local chance = Serum.chanceFor(Settings.get("SerumSuccessChance"), tries, Settings.get("SerumGuaranteedAfter"))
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
        HaloTextHelper.addGoodText(player, Lang.text("IGUI_TotalBlindness_SerumWorked"))
    else
        HaloTextHelper.addBadText(player, Lang.text("IGUI_TotalBlindness_SerumFailed"))
    end
    Log.info("serum used by player " .. tostring(player:getUsername()) .. ": " .. (cured and "cured" or "no effect")
        .. " (injection " .. tostring(tries + 1) .. ", chance " .. tostring(chance) .. ")")
    return cured
end

return Serum
