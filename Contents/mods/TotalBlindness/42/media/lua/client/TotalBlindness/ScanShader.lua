---Drives the mod's scan branch in media/shaders/screen.frag through a player's SearchMode override values
---(docs/v2-assessment.md, R1). The pair desaturation 1 + darkness 1 is the signature that switches the
---branch on. radius carries the pulse front (tiles), blur the pulse visibility (0..1), gradient the ring
---width. With visibility 0 the branch draws black: that is a blind player's baseline.
---Without the mod's shader, vanilla draws the same values as a dark vignette with a clear circle.
local Log = require("TotalBlindness/Log")

local ScanShader = {}

local RING_TILES = 0.6

---playerIndex -> true while the override is ours
local active = {}

local function setParam(param, value)
    local clamped = math.max(param:getMin(), math.min(param:getMax(), value))
    param:setExterior(clamped)
    param:setInterior(clamped)
end

---@param frontTiles number pulse front radius
---@param visibility number 0..1
function ScanShader.set(playerIndex, frontTiles, visibility)
    local overlay = getSearchMode():getSearchModeForPlayer(playerIndex)
    setParam(overlay:getDesat(), 1)
    setParam(overlay:getDarkness(), 1)
    setParam(overlay:getRadius(), frontTiles)
    setParam(overlay:getBlur(), visibility)
    setParam(overlay:getGradientWidth(), RING_TILES)
end

function ScanShader.enable(playerIndex)
    local searchMode = getSearchMode()
    searchMode:setOverride(playerIndex, true)
    searchMode:setEnabled(playerIndex, true)
    ScanShader.set(playerIndex, 0, 0)
    if not active[playerIndex] then
        local radius = searchMode:getSearchModeForPlayer(playerIndex):getRadius()
        Log.debug("scan shader on for player " .. tostring(playerIndex) .. "; engine radius range "
            .. tostring(radius:getMin()) .. ".." .. tostring(radius:getMax()) .. " tiles")
    end
    active[playerIndex] = true
end

function ScanShader.disable(playerIndex)
    if not active[playerIndex] then
        return
    end
    local searchMode = getSearchMode()
    searchMode:setOverride(playerIndex, false)
    searchMode:setEnabled(playerIndex, false)
    active[playerIndex] = nil
end

---@return boolean
function ScanShader.isActive(playerIndex)
    return active[playerIndex] == true
end

return ScanShader
