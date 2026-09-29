---Echolocation pulses (spec v2 §6, §14–17, §20–21). A pulse is the character clicking their tongue: it
---plays a click, makes a real world noise zombies may hear, captures a snapshot of what the wave reaches,
---hands it to the renderer, and awards Echolocation XP.
---  * manual: the echolocation key (mod options, default K), with a short cooldown; full XP.
---  * automatic: optional, every N seconds (mod options, bounded by a server minimum); tiny XP. It also waits
---    until the previous picture is complete, so it cannot turn pulses into live tracking.
local Config = require("TotalBlindness/Config")
local Log = require("TotalBlindness/Log")
local Settings = require("TotalBlindness/Settings")
local BlindnessManager = require("TotalBlindness/BlindnessManager")
local EcholocationSkill = require("TotalBlindness/EcholocationSkill")
local EcholocationScan = require("TotalBlindness/EcholocationScan")
local EcholocationRenderer = require("TotalBlindness/EcholocationRenderer")
local PlayerOptions = require("TotalBlindness/PlayerOptions")
local Darkness = require("TotalBlindness/Darkness")
local Pulse = require("TotalBlindness/Pulse")
local SpatialMemory = require("TotalBlindness/SpatialMemory")

local EcholocationController = {}

---playerIndex -> ms timestamp of the last pulse
local lastPulse = {}

---playerIndex -> ms timestamp when the last pulse's picture is complete (front stopped, hold over)
local settled = {}

---The last pulse, for DebugOverlay.
EcholocationController.lastPulse = nil

---The click is a real noise (native zombie hearing through addSound). Its radius varies downwards per
---click, so zombies near the edge hear it only sometimes (spec §20's "40–50 %" as an approximation).
local function emitNoise(player)
    local radius = Settings.get("EchoNoiseRadius")
    if radius <= 0 then
        return 0
    end
    local spread = math.max(0, math.min(1, Settings.get("EchoNoiseSpread")))
    local heard = math.floor(radius * (1 - ZombRandFloat(0, spread)) + 0.5)
    if heard > 0 then
        addSound(player, math.floor(player:getX()), math.floor(player:getY()), math.floor(player:getZ()), heard, heard)
    end
    return heard
end

---Performs one pulse. No checks: callers decide whether a pulse is allowed.
---@param player IsoPlayer
---@param automatic boolean
function EcholocationController.pulse(player, automatic)
    local now = getTimestampMs()
    local playerIndex = player:getPlayerNum()
    lastPulse[playerIndex] = now
    player:getEmitter():playSound(Config.click.sound)
    local noise = emitNoise(player)
    local radius = EcholocationSkill.range(player)
    settled[playerIndex] = now + Pulse.settleMs(radius, Config.echo.waveSpeed, Config.echo.holdMs)
    local snapshot, reached = EcholocationScan.capture(player, radius,
        Darkness.mode(playerIndex) == PlayerOptions.MODE_TILES, now, automatic)
    EcholocationRenderer.show(playerIndex, snapshot)
    SpatialMemory.learnFromPulse(player, snapshot, reached, automatic)
    EcholocationSkill.award(player, automatic)
    EcholocationController.lastPulse = {
        automatic = automatic,
        radius = radius,
        noise = noise,
        shapes = #snapshot.shapes,
        entities = #snapshot.entities,
        tiles = snapshot.tiles and #snapshot.tiles or 0,
        ms = getTimestampMs() - now,
    }
    Log.debug("pulse (" .. (automatic and "auto" or "manual") .. "): radius " .. tostring(radius) .. ", "
        .. tostring(#snapshot.shapes) .. " shapes, " .. tostring(#snapshot.entities) .. " characters, noise "
        .. tostring(noise) .. " tiles, " .. tostring(EcholocationController.lastPulse.ms) .. " ms")
end

local function canPulse(player)
    return player ~= nil and not player:isDead() and BlindnessManager.isActive(player)
end

---OnKeyPressed: the keyboard belongs to player 0. The engine sends no key events while a text field is being
---typed in (GameKeyboard.update); a paused game gets no pulses, as in vanilla key handlers.
---@param key integer
function EcholocationController.onKeyPressed(key)
    if key ~= PlayerOptions.echoKey() or isGamePaused() then
        return
    end
    local player = getSpecificPlayer(0)
    if not canPulse(player) then
        return
    end
    if lastPulse[0] ~= nil and getTimestampMs() - lastPulse[0] < Config.click.cooldownMs then
        return
    end
    EcholocationController.pulse(player, false)
end

---OnPlayerUpdate: automatic pulses for player 0 when enabled in the mod options.
---@param player IsoPlayer
function EcholocationController.update(player)
    if player:getPlayerNum() ~= 0 or not PlayerOptions.autoEcho() or not canPulse(player) then
        return
    end
    local now = getTimestampMs()
    if lastPulse[0] ~= nil then
        local intervalMs = math.max(PlayerOptions.autoIntervalSeconds(), Settings.get("EchoAutoMinInterval")) * 1000
        if now - lastPulse[0] < intervalMs or now < settled[0] then
            return
        end
    end
    EcholocationController.pulse(player, true)
end

---@param playerIndex integer
function EcholocationController.reset(playerIndex)
    lastPulse[playerIndex] = nil
    settled[playerIndex] = nil
end

return EcholocationController
