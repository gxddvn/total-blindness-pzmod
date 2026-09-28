---Hides the world for blind players with the engine's SearchMode vignette (the foraging overlay):
---everything outside a small radius around the player goes dark.
---The vanilla foraging manager (ISSearchManager) drives that overlay every tick. setOverrideSearchManager
---hands it to us: the engine raises OnOverrideSearchManager, and the manager stops updating the overlay
---and leaves search mode.
local Config = require("TotalBlindness/Config")
local Log = require("TotalBlindness/Log")
local BlindnessManager = require("TotalBlindness/BlindnessManager")

local Darkness = {}

---playerIndex -> true while this module owns that player's overlay
local applied = {}

---Sets both targets of an overlay parameter (exterior = outdoors, interior = indoors), clamped to the
---engine's range for it. The engine fades from the current value to the target.
local function setTargets(parameter, value)
    local clamped = math.max(parameter:getMin(), math.min(parameter:getMax(), value))
    parameter:setTargets(clamped, clamped)
end

---The engine forwards setOverrideSearchManager to vanilla through Events.OnOverrideSearchManager.
---Calling vanilla's handler directly as well keeps the foraging manager in sync even if that event does
---not fire; a second call with the same state changes nothing.
local function syncForagingManager(playerIndex, overridden)
    if ISSearchManager and ISSearchManager.handleOverride then
        ISSearchManager.handleOverride(overridden, playerIndex)
    end
end

local function apply(playerIndex)
    local searchMode = getSearchMode()
    searchMode:setOverrideSearchManager(playerIndex, true)
    syncForagingManager(playerIndex, true)
    local overlay = searchMode:getSearchModeForPlayer(playerIndex)
    local settings = Config.darkness
    setTargets(overlay:getRadius(), settings.radius)
    setTargets(overlay:getGradientWidth(), settings.gradientWidth)
    setTargets(overlay:getDarkness(), settings.darkness)
    setTargets(overlay:getBlur(), settings.blur)
    setTargets(overlay:getDesat(), settings.desaturation)
    searchMode:setEnabled(playerIndex, true)
    applied[playerIndex] = true
    Log.info("darkness on for player " .. tostring(playerIndex))
end

local function release(playerIndex)
    local searchMode = getSearchMode()
    searchMode:setEnabled(playerIndex, false)
    searchMode:setOverrideSearchManager(playerIndex, false)
    syncForagingManager(playerIndex, false)
    applied[playerIndex] = nil
    Log.info("darkness off for player " .. tostring(playerIndex))
end

---Runs on every player update: switches the overlay when blindness changes, and re-enables it if
---something else turned it off.
---@param player IsoPlayer
function Darkness.update(player)
    local playerIndex = player:getPlayerNum()
    if BlindnessManager.isActive(player) then
        if not applied[playerIndex] then
            apply(playerIndex)
        elseif not getSearchMode():isEnabled(playerIndex) then
            getSearchMode():setEnabled(playerIndex, true)
        end
    elseif applied[playerIndex] then
        release(playerIndex)
    end
end

---A new player object took this index (new character, loaded save, respawn). Its fresh vanilla search
---manager doesn't know about our override, so hand the overlay back; the next update re-applies it
---if the new player is blind.
---@param playerIndex integer
function Darkness.onPlayerCreated(playerIndex)
    if applied[playerIndex] or getSearchMode():isOverrideSearchManager(playerIndex) then
        release(playerIndex)
    end
end

return Darkness
