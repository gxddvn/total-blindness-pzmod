---Switches a player's world to black through the mod's branch in media/shaders/screen.frag (design D7), using that
---player's SearchMode override values: the pair desaturation 1 + darkness 1 is the signature the branch looks for,
---and the other values are held at 0. The branch never shows any of the game's own picture; everything the blind
---player perceives is drawn by the mod's Lua on top.
---Under override the engine passes these values to the shader exactly as set, with no fading (WeatherShader,
---SearchMode; docs/game-api.md §8). Without the mod's shader, vanilla draws them as a dark vignette whose clear circle
---has radius 0, so the world is mostly dark but not guaranteed black (docs/troubleshooting.md).
local Log = require("TotalBlindness/Log")

local ScanShader = {}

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

---Sets the black signature. Darkness calls it every frame as well, so nothing that touches the player's search mode
---(another mod, a vanilla key) can bring the picture back for long.
function ScanShader.hold(playerIndex)
    local overlay = getSearchMode():getSearchModeForPlayer(playerIndex)
    setParam(overlay:getDesat(), 1, "desaturation")
    setParam(overlay:getDarkness(), 1, "darkness")
    setParam(overlay:getRadius(), 0, "radius")
    setParam(overlay:getBlur(), 0, "blur")
    setParam(overlay:getGradientWidth(), 0, "gradient")
end

function ScanShader.enable(playerIndex)
    local searchMode = getSearchMode()
    searchMode:setOverride(playerIndex, true)
    searchMode:setEnabled(playerIndex, true)
    ScanShader.hold(playerIndex)
    if not active[playerIndex] then
        Log.debug("black world on for player " .. tostring(playerIndex))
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
