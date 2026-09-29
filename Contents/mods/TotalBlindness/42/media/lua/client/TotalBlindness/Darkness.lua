---Hides the world for blind players (design D4). The technique follows the player's mod option:
---  * shader (default): the mod's screen.frag draws black outside echolocation pulses (ScanShader);
---  * tiles: a black rectangle over the player's viewport in OnPreUIDraw, after the world, before the UI.
---What the player perceives is drawn on top: pulses (EcholocationRenderer), sound rings (SoundRenderer),
---their own body (PlayerAvatar). Foraging search mode is taken over and kept off, because its item icons
---are UI and would show through.
local Log = require("TotalBlindness/Log")
local BlindnessManager = require("TotalBlindness/BlindnessManager")
local PlayerOptions = require("TotalBlindness/PlayerOptions")
local ScanShader = require("TotalBlindness/ScanShader")

local Darkness = {}

---playerIndex -> PlayerOptions.MODE_* while that player is blind
local modes = {}

---setOverrideSearchManager only sets a Java flag: the engine never raises Events.OnOverrideSearchManager
---(docs/game-api.md §6). Vanilla's handler is therefore called directly; it is what makes the foraging
---manager stand down. It needs the player object, so it is never called for a player who has left.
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

---Runs on every player update: switches the darkness, and its technique, when they change.
---@param player IsoPlayer
function Darkness.update(player)
    local playerIndex = player:getPlayerNum()
    local current = modes[playerIndex]
    local wanted = BlindnessManager.isActive(player) and PlayerOptions.renderMode() or nil
    if wanted == current then
        return
    end
    if current == nil then
        takeForaging(playerIndex)
    end
    if current == PlayerOptions.MODE_SHADER then
        ScanShader.disable(playerIndex)
    end
    if wanted == PlayerOptions.MODE_SHADER then
        ScanShader.enable(playerIndex)
    elseif wanted == nil then
        releaseForaging(playerIndex)
    end
    modes[playerIndex] = wanted
    Log.info("darkness for player " .. tostring(playerIndex) .. ": " .. tostring(wanted or "off"))
end

---A new player object took this index (new character, loaded save, respawn). Its fresh vanilla search
---manager doesn't know about our override, so hand everything back; the next update takes it again if
---the new player is blind.
---@param playerIndex integer
function Darkness.onPlayerCreated(playerIndex)
    if modes[playerIndex] ~= nil or getSearchMode():isOverrideSearchManager(playerIndex) then
        ScanShader.disable(playerIndex)
        releaseForaging(playerIndex)
        modes[playerIndex] = nil
    end
end

---@return boolean whether the player is blind and the darkness is on
function Darkness.isActive(playerIndex)
    return modes[playerIndex] ~= nil
end

---@return string|nil the player's darkness technique (PlayerOptions.MODE_*), nil when not blind
function Darkness.mode(playerIndex)
    return modes[playerIndex]
end

local failed = false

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

---A split-screen player who left keeps nothing of ours: no darkness, no scan override, no foraging handover.
local function dropLeftPlayers()
    for playerIndex = 0, 3 do
        if modes[playerIndex] ~= nil and getSpecificPlayer(playerIndex) == nil then
            ScanShader.disable(playerIndex)
            getSearchMode():setOverrideSearchManager(playerIndex, false)
            modes[playerIndex] = nil
            Log.info("darkness for player " .. tostring(playerIndex) .. ": off (left the game)")
        end
    end
end

local function fill()
    for playerIndex, mode in pairs(modes) do
        if mode == PlayerOptions.MODE_TILES then
            blackRect(getPlayerScreenLeft(playerIndex), getPlayerScreenTop(playerIndex),
                getPlayerScreenWidth(playerIndex), getPlayerScreenHeight(playerIndex))
        end
    end
end

---OnPreUIDraw: black over the viewport of each blind player using the tile technique. A failure tries the
---fallback quad, then is logged once instead of erroring every frame.
function Darkness.render()
    dropLeftPlayers()
    if failed then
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
