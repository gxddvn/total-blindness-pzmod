---Echolocation pulses (spec v2 §6, §14–17, §20–21). A pulse is the character clicking their tongue: it
---plays a click, makes a real world noise zombies may hear, captures a snapshot of what the wave reaches,
---hands it to the renderer, and awards Echolocation XP.
---  * manual: the echolocation key (mod options, default K), with a short cooldown; full XP.
---  * automatic: optional, every N seconds as the player sets it in the mod options (0.5-15 s); a server may set
---    a longer minimum (EchoAutoMinInterval) against near-live tracking, and the player is told when it does.
---    Tiny XP, and every pulse makes noise. A new pulse sweeps through the previous picture instead of
---    blanking it (Pulse.sweep), so any interval shows a whole picture.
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

---The automatic interval in use, and whether the server's minimum set it (DebugOverlay reads this).
EcholocationController.autoSeconds = nil
EcholocationController.autoLimited = false

local limitToldFor = nil -- "player/server" values the player was last told about

---OnPlayerUpdate: automatic pulses for player 0 when enabled in the mod options, at the player's interval unless
---the server's minimum is longer; the player is told once when that happens.
---@param player IsoPlayer
function EcholocationController.update(player)
    if player:getPlayerNum() ~= 0 or not PlayerOptions.autoEcho() or not canPulse(player) then
        EcholocationController.autoSeconds = nil
        return
    end
    local wanted, minimum = PlayerOptions.autoIntervalSeconds(), Settings.get("EchoAutoMinInterval")
    local seconds, limited = Pulse.autoInterval(wanted, minimum)
    EcholocationController.autoSeconds, EcholocationController.autoLimited = seconds, limited
    local told = tostring(wanted) .. "/" .. tostring(minimum)
    if limited and limitToldFor ~= told then
        limitToldFor = told
        HaloTextHelper.addText(player, getText("IGUI_TotalBlindness_AutoLimited", string.format("%.1f", seconds)))
    end
    local now = getTimestampMs()
    if lastPulse[0] ~= nil and now - lastPulse[0] < seconds * 1000 then
        return
    end
    EcholocationController.pulse(player, true)
end

---@param playerIndex integer
function EcholocationController.reset(playerIndex)
    lastPulse[playerIndex] = nil
end

return EcholocationController
