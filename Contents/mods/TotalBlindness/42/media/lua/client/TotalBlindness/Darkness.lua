---Hides the world for blind players (design D4, D7): the mod's screen shader paints their world black (ScanShader).
---What the player perceives is drawn on top (WorldLayer): remembered structure (MemoryRenderer), pulses
---(EcholocationRenderer), sounds (SoundRenderer), and their own body (PlayerAvatar). Foraging search mode is taken over
---and kept off, because its item icons are UI and would show through.
local Log = require("TotalBlindness/Log")
local BlindnessManager = require("TotalBlindness/BlindnessManager")
local ScanShader = require("TotalBlindness/ScanShader")

local Darkness = {}

---playerIndex -> true while that player is blind and their world is black
local active = {}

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

---Runs on every player update: switches the darkness on or off when blindness changes.
---@param player IsoPlayer
function Darkness.update(player)
    local playerIndex = player:getPlayerNum()
    local wanted = BlindnessManager.isActive(player) or nil
    if wanted == active[playerIndex] then
        return
    end
    if wanted then
        takeForaging(playerIndex)
        ScanShader.enable(playerIndex)
    else
        ScanShader.disable(playerIndex)
        releaseForaging(playerIndex)
    end
    active[playerIndex] = wanted
    Log.info("darkness for player " .. tostring(playerIndex) .. ": " .. (wanted and "on" or "off"))
end

---A new player object took this index (new character, loaded save, respawn). Its fresh vanilla search
---manager doesn't know about our override, so hand everything back; the next update takes it again if
---the new player is blind.
---@param playerIndex integer
function Darkness.onPlayerCreated(playerIndex)
    if active[playerIndex] or getSearchMode():isOverrideSearchManager(playerIndex) then
        ScanShader.disable(playerIndex)
        releaseForaging(playerIndex)
        active[playerIndex] = nil
    end
end

---@return boolean whether the player is blind and the darkness is on
function Darkness.isActive(playerIndex)
    return active[playerIndex] == true
end

local failed = false

---A split-screen player who left keeps nothing of ours: no darkness, no shader override, no foraging handover.
local function dropLeftPlayers()
    for playerIndex = 0, 3 do
        if active[playerIndex] and getSpecificPlayer(playerIndex) == nil then
            ScanShader.disable(playerIndex)
            getSearchMode():setOverrideSearchManager(playerIndex, false)
            active[playerIndex] = nil
            Log.info("darkness for player " .. tostring(playerIndex) .. ": off (left the game)")
        end
    end
end

local function holdAll()
    for playerIndex = 0, 3 do
        if active[playerIndex] then
            ScanShader.hold(playerIndex)
        end
    end
end

---First in WorldLayer: drops players who left and holds each blind player's world black. A failure is logged once
---instead of erroring every frame; the black set when the darkness came on stays.
function Darkness.render()
    dropLeftPlayers()
    if failed then
        return
    end
    local ok, err = pcall(holdAll)
    if not ok then
        failed = true
        Log.error("holding the black world failed and is switched off: " .. tostring(err))
    end
end

return Darkness
