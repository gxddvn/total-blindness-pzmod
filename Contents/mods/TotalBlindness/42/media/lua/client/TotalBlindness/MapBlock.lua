---A blind character cannot use maps (spec v2 §39–40, §59, §81). Blocks the world map and the minimap through
---vanilla's own gates (ISWorldMap.IsAllowed, ISMiniMap.IsAllowed; the map button and key check these), and
---paper map items through ISInventoryPaneContextMenu.onCheckMap. Other UI is untouched.
---Known limit: the gates take no player, so in split-screen one blind player blocks maps for everyone.
local BlindnessManager = require("TotalBlindness/BlindnessManager")
local Log = require("TotalBlindness/Log")

local MapBlock = {}

local installed = false

local function anyLocalPlayerBlind()
    for playerIndex = 0, 3 do
        local player = getSpecificPlayer(playerIndex)
        if player ~= nil and BlindnessManager.isActive(player) then
            return true
        end
    end
    return false
end

---Wraps a vanilla gate so it answers false while a local player is blind.
local function wrapGate(owner, name)
    local original = owner[name]
    owner[name] = function(...)
        if anyLocalPlayerBlind() then
            return false
        end
        return original(...)
    end
end

---Installs the wrappers once; call after vanilla UI files have loaded (OnGameBoot).
function MapBlock.install()
    if installed then
        return
    end
    installed = true
    if ISWorldMap ~= nil and ISWorldMap.IsAllowed ~= nil then
        wrapGate(ISWorldMap, "IsAllowed")
    else
        Log.warn("ISWorldMap.IsAllowed not found; the world map is not blocked")
    end
    if ISMiniMap ~= nil and ISMiniMap.IsAllowed ~= nil then
        wrapGate(ISMiniMap, "IsAllowed")
    else
        Log.warn("ISMiniMap.IsAllowed not found; the minimap is not blocked")
    end
    if ISInventoryPaneContextMenu ~= nil and ISInventoryPaneContextMenu.onCheckMap ~= nil then
        local original = ISInventoryPaneContextMenu.onCheckMap
        ISInventoryPaneContextMenu.onCheckMap = function(map, player, ...)
            local playerObj = getSpecificPlayer(player)
            if playerObj ~= nil and BlindnessManager.isActive(playerObj) then
                playerObj:Say(getText("IGUI_TotalBlindness_CannotSeeMap"))
                return
            end
            return original(map, player, ...)
        end
    else
        Log.warn("ISInventoryPaneContextMenu.onCheckMap not found; paper maps are not blocked")
    end
end

return MapBlock
