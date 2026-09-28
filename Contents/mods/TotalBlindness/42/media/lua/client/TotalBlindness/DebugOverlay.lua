---On-screen numbers for testing (spec §15): echoes, dashes drawn this frame, and the last click's scan.
---Shown when Config.debugOverlay is true, or when it is nil and the game runs with -debug.
local Config = require("TotalBlindness/Config")
local Darkness = require("TotalBlindness/Darkness")
local EchoRenderer = require("TotalBlindness/EchoRenderer")
local ClickAbility = require("TotalBlindness/ClickAbility")

local DebugOverlay = {}

local function enabled()
    if Config.debugOverlay ~= nil then
        return Config.debugOverlay
    end
    return isDebugEnabled() == true
end

---OnPreUIDraw, after EchoRenderer.
function DebugOverlay.render()
    if not enabled() then
        return
    end
    for playerIndex = 0, 3 do
        if Darkness.isActive(playerIndex) then
            local stats = EchoRenderer.stats
            local scan = ClickAbility.lastScan
            local text = "Total Blindness  echoes " .. tostring(stats.echoes) .. "  dashes " .. tostring(stats.dashes)
            if scan ~= nil then
                text = text .. "  last click: " .. tostring(scan.shapes) .. " shapes, " .. tostring(scan.ms) .. " ms"
            end
            getTextManager():DrawString(UIFont.Small, getPlayerScreenLeft(playerIndex) + 12,
                getPlayerScreenTop(playerIndex) + getPlayerScreenHeight(playerIndex) - 40, text, 1, 1, 1, 0.7)
        end
    end
end

return DebugOverlay
