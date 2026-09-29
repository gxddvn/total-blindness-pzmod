---Places the Optic Nerve Serum in the world (spec v2 §48–51): when a container is filled with loot for the
---first time (Events.OnFillContainer, server side, once per container), a secure lab or military storage gets
---one with SerumChanceSecure, a pharmacy storeroom with SerumChancePharmacy, until SerumCount serums exist.
---The count lives in global ModData, saved with the world, so no login or restart adds more.
local Log = require("TotalBlindness/Log")
local Settings = require("TotalBlindness/Settings")
local Serum = require("TotalBlindness/Serum")

local SerumSpawn = {}

local failed = false

---The building a container stands in, as its key id (vanilla gives each building def one), or nil outdoors.
local function buildingKey(container)
    local parent = container:getParent()
    local square = parent and parent:getSquare()
    local building = square and square:getBuilding()
    local def = building and building:getDef()
    return def and def:getKeyId() or nil, square
end

local function onFillContainer(roomName, containerType, container)
    local place = Serum.placeKind(roomName, containerType)
    if place == nil then
        return
    end
    local data = ModData.getOrCreate(Serum.MOD_DATA)
    data.serumBuildings = data.serumBuildings or {}
    local building, square = buildingKey(container)
    local facts = {
        place = place,
        spawned = data.serumsSpawned or 0,
        maxCount = Settings.get("SerumCount"),
        secureChance = Settings.get("SerumChanceSecure"),
        pharmacyChance = Settings.get("SerumChancePharmacy"),
        pharmacySpawned = data.serumsInPharmacies or 0,
        buildingHasOne = building ~= nil and data.serumBuildings[building] == true,
    }
    if not Serum.shouldSpawn(facts, ZombRandFloat(0, 1)) then
        return
    end
    container:AddItem(Serum.TYPE)
    data.serumsSpawned = facts.spawned + 1
    if place == Serum.PHARMACY then
        data.serumsInPharmacies = facts.pharmacySpawned + 1
    end
    if building ~= nil then
        data.serumBuildings[building] = true
    end
    Log.info("serum " .. tostring(data.serumsSpawned) .. " placed in " .. tostring(roomName) .. "/"
        .. tostring(containerType) .. (square and (" at " .. square:getX() .. "," .. square:getY() .. "," .. square:getZ()) or ""))
end

---Events.OnFillContainer(roomName, containerType, container). A failure is logged once and stops spawning.
function SerumSpawn.onFillContainer(roomName, containerType, container)
    if failed then
        return
    end
    local ok, err = pcall(onFillContainer, roomName, containerType, container)
    if not ok then
        failed = true
        Log.error("serum spawning failed and is switched off: " .. tostring(err))
    end
end

Events.OnFillContainer.Add(SerumSpawn.onFillContainer)

return SerumSpawn
