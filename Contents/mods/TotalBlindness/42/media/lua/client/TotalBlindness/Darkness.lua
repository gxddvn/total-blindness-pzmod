---Hides the world for blind players (design D4: nothing of the world is visible). After the world is drawn
---and before the UI (OnPreUIDraw), each blind player's part of the screen is filled with black.
---Whatever the player perceives is drawn on top: PlayerAvatar now, echo outlines later.
---Foraging search mode is taken over and kept off, because its item icons are UI and would show through.
local Log = require("TotalBlindness/Log")
local BlindnessManager = require("TotalBlindness/BlindnessManager")

local Darkness = {}

---playerIndex -> true while that player is blind and the darkness is on
local active = {}

---The engine forwards setOverrideSearchManager to vanilla through Events.OnOverrideSearchManager.
---Calling vanilla's handler directly as well keeps the foraging manager in sync even if that event does
---not fire; a second call with the same state changes nothing.
local function syncForagingManager(playerIndex, overridden)
    if ISSearchManager and ISSearchManager.handleOverride then
        ISSearchManager.handleOverride(overridden, playerIndex)
    end
end

local function takeForaging(playerIndex)
    local searchMode = getSearchMode()
    searchMode:setOverrideSearchManager(playerIndex, true)
    syncForagingManager(playerIndex, true)
    searchMode:setEnabled(playerIndex, false)
end

local function releaseForaging(playerIndex)
    getSearchMode():setOverrideSearchManager(playerIndex, false)
    syncForagingManager(playerIndex, false)
end

---Runs on every player update: switches the darkness when blindness changes.
---@param player IsoPlayer
function Darkness.update(player)
    local playerIndex = player:getPlayerNum()
    local blind = BlindnessManager.isActive(player)
    if blind and not active[playerIndex] then
        takeForaging(playerIndex)
        active[playerIndex] = true
        Log.info("darkness on for player " .. tostring(playerIndex))
    elseif not blind and active[playerIndex] then
        releaseForaging(playerIndex)
        active[playerIndex] = nil
        Log.info("darkness off for player " .. tostring(playerIndex))
    end
end

---A new player object took this index (new character, loaded save, respawn). Its fresh vanilla search
---manager doesn't know about our override, so hand foraging back; the next update takes it again if
---the new player is blind.
---@param playerIndex integer
function Darkness.onPlayerCreated(playerIndex)
    if active[playerIndex] or getSearchMode():isOverrideSearchManager(playerIndex) then
        releaseForaging(playerIndex)
        active[playerIndex] = nil
    end
end

---OnPreUIDraw: black over each blind player's viewport. Forgets players that no longer exist, such as
---after quitting to the main menu.
function Darkness.render()
    for playerIndex in pairs(active) do
        if getSpecificPlayer(playerIndex) == nil then
            active[playerIndex] = nil
        else
            getRenderer():renderRect(getPlayerScreenLeft(playerIndex), getPlayerScreenTop(playerIndex),
                getPlayerScreenWidth(playerIndex), getPlayerScreenHeight(playerIndex), 0, 0, 0, 1)
        end
    end
end

return Darkness
