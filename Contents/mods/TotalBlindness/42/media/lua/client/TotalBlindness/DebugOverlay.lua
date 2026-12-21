---On-screen numbers for testing (spec §15): Echolocation level and range, sound markers, memory, what the echo
---draws each frame, and the last pulse. Shown when Config.debugOverlay is true, or when it is nil and the game runs
---with -debug.
local Config = require("TotalBlindness/Config")
local Darkness = require("TotalBlindness/Darkness")
local SoundRenderer = require("TotalBlindness/SoundRenderer")
local EcholocationController = require("TotalBlindness/EcholocationController")
local EcholocationRenderer = require("TotalBlindness/EcholocationRenderer")
local EchoPulse = require("TotalBlindness/EchoPulse")
local EcholocationSkill = require("TotalBlindness/EcholocationSkill")
local SpatialMemory = require("TotalBlindness/SpatialMemory")
local MemoryRenderer = require("TotalBlindness/MemoryRenderer")

local DebugOverlay = {}

local function enabled()
    if Config.debugOverlay ~= nil then
        return Config.debugOverlay
    end
    return isDebugEnabled() == true
end

---Last in WorldLayer, after the echolocation picture, sound markers and the player's figure.
function DebugOverlay.render()
    if not enabled() then
        return
    end
    for playerIndex = 0, 3 do
        local player = Darkness.isActive(playerIndex) and getSpecificPlayer(playerIndex) or nil
        if player ~= nil then
            local text = "Total Blindness  Echolocation " .. tostring(EcholocationSkill.level(player))
                .. " (range " .. string.format("%.1f", EcholocationSkill.range(player)) .. ")"
                .. "  sounds " .. tostring(SoundRenderer.stats.markers) .. " (recognized "
                .. tostring(SoundRenderer.stats.recognized) .. ", partial " .. tostring(SoundRenderer.stats.partial)
                .. ", unknown " .. tostring(SoundRenderer.stats.unknown) .. ", "
                .. tostring(SoundRenderer.stats.figures) .. " still heard)"
            local memory = SpatialMemory.map(playerIndex)
            if memory ~= nil then
                text = text .. "  memory " .. tostring(memory:count()) .. " (" .. tostring(MemoryRenderer.stats.draws)
                    .. " draws)"
            end
            local echo = EcholocationRenderer.stats
            text = text .. "  echo " .. tostring(echo.pulses) .. " pulses, " .. tostring(echo.solids) .. " solids, "
                .. tostring(echo.draws) .. " draws, " .. tostring(echo.ms) .. " ms"
            local autoSeconds, autoLimited = EcholocationController.autoState(playerIndex)
            if autoSeconds ~= nil then
                text = text .. "  auto every " .. string.format("%.1f", autoSeconds) .. " s"
                    .. (autoLimited and " (server minimum)" or "")
            end
            local pulse = EchoPulse.last
            if pulse ~= nil then
                text = text .. "  last pulse: " .. tostring(pulse.kind) .. ", radius "
                    .. string.format("%.1f", pulse.radius) .. ", " .. tostring(pulse.shapes) .. " shapes, "
                    .. tostring(pulse.entities) .. " characters, " .. tostring(pulse.vehicles) .. " vehicles, "
                    .. (pulse.noise ~= nil and ("noise " .. tostring(pulse.noise) .. ", ") or "")
                    .. tostring(pulse.ms) .. " ms"
            end
            getTextManager():DrawString(UIFont.Small, getPlayerScreenLeft(playerIndex) + 12,
                getPlayerScreenTop(playerIndex) + getPlayerScreenHeight(playerIndex) - 40, text, 1, 1, 1, 0.7)
        end
    end
end

return DebugOverlay
