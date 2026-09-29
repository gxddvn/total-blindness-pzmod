---Drives the mod's scan branch in media/shaders/screen.frag through a player's SearchMode override values
---(docs/v2-assessment.md, R1). The pair desaturation 1 + darkness 1 is the signature that switches the
---branch on. radius carries the pulse front (tiles), blur the picture's visibility (0..1), gradient the
---rings' strength. With visibility 0 the branch draws black: that is a blind player's baseline.
---Under override the engine passes these values to the shader unscaled, with no fading, and gradient as
---gradient × tile width / 2 pixels (WeatherShader; docs/game-api.md §8).
---Without the mod's shader, vanilla draws the same values as a dark vignette with a clear circle.
local Log = require("TotalBlindness/Log")

local ScanShader = {}

---Gradient width that means full-strength rings: the shader reads ParamInfo.z / tile width = 2 / 2 = 1.
local RING_FULL = 2

---playerIndex -> true while the override is ours
local active = {}

---parameter name -> true once its clamping was reported
local warned = {}

local function setParam(param, value, name)
    local low, high = param:getMin(), param:getMax()
    local clamped = math.max(low, math.min(high, value))
    if clamped ~= value and not warned[name] then
        warned[name] = true
        Log.warn("scan shader " .. name .. " " .. tostring(value) .. " is outside the engine range " .. tostring(low)
            .. ".." .. tostring(high) .. " and was clamped")
    end
    param:setExterior(clamped)
    param:setInterior(clamped)
end

---@param frontTiles number pulse front radius
---@param visibility number picture visibility 0..1
---@param ring number|nil ring strength 0..1
function ScanShader.set(playerIndex, frontTiles, visibility, ring)
    local overlay = getSearchMode():getSearchModeForPlayer(playerIndex)
    setParam(overlay:getDesat(), 1, "desaturation")
    setParam(overlay:getDarkness(), 1, "darkness")
    setParam(overlay:getRadius(), frontTiles, "radius")
    setParam(overlay:getBlur(), visibility, "visibility")
    setParam(overlay:getGradientWidth(), (ring or 0) * RING_FULL, "ring")
end

local function range(param)
    return tostring(param:getMin()) .. ".." .. tostring(param:getMax())
end

function ScanShader.enable(playerIndex)
    local searchMode = getSearchMode()
    searchMode:setOverride(playerIndex, true)
    searchMode:setEnabled(playerIndex, true)
    ScanShader.set(playerIndex, 0, 0, 0)
    if not active[playerIndex] then
        local overlay = searchMode:getSearchModeForPlayer(playerIndex)
        Log.debug("scan shader on for player " .. tostring(playerIndex) .. "; engine ranges: radius "
            .. range(overlay:getRadius()) .. " tiles, desaturation " .. range(overlay:getDesat()) .. ", darkness "
            .. range(overlay:getDarkness()) .. ", gradient " .. range(overlay:getGradientWidth()))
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
