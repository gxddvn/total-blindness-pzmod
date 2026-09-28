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

---@param playerIndex integer
---@return boolean whether the player is blind and the darkness is on
function Darkness.isActive(playerIndex)
    return active[playerIndex] == true
end

local failed = false
local suspended = false

---Stops drawing the black canvas while something else (the shader experiment) darkens the world.
---@param on boolean
function Darkness.setSuspended(on)
    suspended = on
end

-- SpriteRenderer.renderRect has no live vanilla Lua caller; if it throws, fall back to a renderPoly quad.
local FILL_MODES = { "renderRect", "renderPoly" }
local fillMode = 1

local function blackRect(x, y, w, h)
    if fillMode == 1 then
        getRenderer():renderRect(x, y, w, h, 0, 0, 0, 1)
    else
        getRenderer():renderPoly(x, y, x + w, y, x + w, y + h, x, y + h, 0, 0, 0, 1)
    end
end

local function fill()
    for playerIndex in pairs(active) do
        if getSpecificPlayer(playerIndex) == nil then
            active[playerIndex] = nil
        else
            blackRect(getPlayerScreenLeft(playerIndex), getPlayerScreenTop(playerIndex),
                getPlayerScreenWidth(playerIndex), getPlayerScreenHeight(playerIndex))
        end
    end
end

---OnPreUIDraw: black over each blind player's viewport. Forgets players that no longer exist, such as
---after quitting to the main menu. A failure is logged once instead of erroring every frame.
function Darkness.render()
    if failed or suspended then
        return
    end
    local ok, err = pcall(fill)
    if not ok then
        if fillMode < #FILL_MODES then
            Log.warn("darkness with " .. FILL_MODES[fillMode] .. " failed (" .. tostring(err) .. "); switching to "
                .. FILL_MODES[fillMode + 1])
            fillMode = fillMode + 1
        else
            failed = true
            Log.error("darkness drawing failed and is switched off: " .. tostring(err))
        end
    end
end

return Darkness
