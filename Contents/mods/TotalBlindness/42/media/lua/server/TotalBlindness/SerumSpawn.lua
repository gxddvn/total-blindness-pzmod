---Places the Optic Nerve Serum in the world (spec v2 §48–51): when a container is filled with loot for the
---first time (Events.OnFillContainer, server side, once per container), a secure lab or military storage gets
---one with SerumChanceSecure, a pharmacy storeroom with SerumChancePharmacy, until SerumCount serums exist.
---The count lives in global ModData, saved with the world, so no login or restart adds more.
local Log = require("TotalBlindness/Log")
local Settings = require("TotalBlindness/Settings")
local Serum = require("TotalBlindness/Serum")

local SerumSpawn = {}

local failed = false

local function onFillContainer(roomName, containerType, container)
    local place = Serum.placeKind(roomName, containerType)
    if place == nil then
        return
    end
    local data = ModData.getOrCreate(Serum.MOD_DATA)
    local spawned = data.serumsSpawned or 0
    if not Serum.shouldSpawn(place, spawned, Settings.get("SerumCount"), Settings.get("SerumChanceSecure"),
        Settings.get("SerumChancePharmacy"), ZombRandFloat(0, 1)) then
        return
    end
    container:AddItem(Serum.TYPE)
    data.serumsSpawned = spawned + 1
    local parent = container:getParent()
    local square = parent and parent:getSquare()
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
