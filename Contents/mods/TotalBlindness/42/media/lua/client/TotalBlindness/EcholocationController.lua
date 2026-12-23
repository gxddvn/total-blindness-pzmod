---Echolocation pulses (spec v2 §6, §14–17, §20–21). A pulse is the character clicking their tongue: it
---plays a click, makes a real world noise zombies may hear, sends a wave from the player (EchoPulse: what it reaches
---is shown and remembered), and awards Echolocation XP. Sounds the player makes send waves of their own (OwnSounds).
---  * manual: the echolocation key (mod options, default Z, the game's seat key too: SeatKey; the keyboard belongs to
---    player 0) or, with a gamepad, the D-pad wheel (JoypadEcho), after a pause the server sets (EchoClickCooldown,
---    0.8 s) from any click; full XP.
---  * automatic: optional, every N seconds as the player sets it in the mod options (0.5-15 s); a server may set
---    a longer minimum (EchoAutoMinInterval) against near-live tracking, and the player is told when it does.
---    The mod option is every local player's default; the D-pad wheel switches it for one player until their
---    character changes. Tiny XP, and every pulse makes noise. A new pulse sweeps through the previous picture
---    instead of blanking it (Pulse.layers), so any interval shows a whole picture.
local Config = require("TotalBlindness/Config")
local Log = require("TotalBlindness/Log")
local Settings = require("TotalBlindness/Settings")
local BlindnessManager = require("TotalBlindness/BlindnessManager")
local EcholocationSkill = require("TotalBlindness/EcholocationSkill")
local EchoPulse = require("TotalBlindness/EchoPulse")
local EngineEcho = require("TotalBlindness/EngineEcho")
local OwnSounds = require("TotalBlindness/OwnSounds")
local PlayerOptions = require("TotalBlindness/PlayerOptions")
local Pulse = require("TotalBlindness/Pulse")
local SeatKey = require("TotalBlindness/SeatKey")
local Lang = require("TotalBlindness/Lang")

local EcholocationController = {}

---playerIndex -> ms timestamp of the last pulse
local lastPulse = {}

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
    OwnSounds.clicked(player, now) -- the noise is the click's: it is not echoed again as a sound the player made
    local noise = emitNoise(player)
    local radius = EngineEcho.limit(player, EcholocationSkill.range(player)) -- a running engine drowns it (design D15)
    local snapshot = EchoPulse.send(player, radius, automatic, automatic and "auto" or "click")
    EcholocationSkill.award(player, automatic)
    EchoPulse.last.noise = noise
    Log.debug("pulse (" .. (automatic and "auto" or "manual") .. "): radius " .. tostring(radius) .. ", "
        .. tostring(#snapshot.shapes) .. " shapes, " .. tostring(#snapshot.entities) .. " characters, noise "
        .. tostring(noise) .. " tiles, " .. tostring(EchoPulse.last.ms) .. " ms")
end

local function canPulse(player)
    return player ~= nil and not player:isDead() and BlindnessManager.isActive(player)
end

---A manual pulse, if the player may pulse now: blind, alive, the game not paused, and the pause after their last click
---(of either kind) over.
---@param player IsoPlayer
---@return boolean whether it pulsed
function EcholocationController.manualPulse(player)
    if isGamePaused() or not canPulse(player) then
        return false
    end
    local last = lastPulse[player:getPlayerNum()]
    if last ~= nil and getTimestampMs() - last < Settings.get("EchoClickCooldown") * 1000 then
        return false
    end
    EcholocationController.pulse(player, false)
    return true
end

local armed = false -- the click key went down and the press is a click's; its release clicks

---OnKeyStartPressed: the click key goes down. The press is not a click when the game takes it (SeatKey) or when an open
---window does: this event does not come then, only the release may (closing the seat window with the same key).
---@param key integer
function EcholocationController.onKeyStartPressed(key)
    if key == PlayerOptions.echoKey() then
        armed = not SeatKey.takesPress(getSpecificPlayer(0), key)
    end
end

---OnKeyPressed: the key is let go. The keyboard belongs to player 0. The engine sends no key events while a text field
---is being typed in (GameKeyboard.update); a paused game gets no pulses, as in vanilla key handlers.
---@param key integer
function EcholocationController.onKeyPressed(key)
    if key == PlayerOptions.echoKey() and armed then
        armed = false
        EcholocationController.manualPulse(getSpecificPlayer(0))
    end
end

local automaticSet = {} -- playerIndex -> true/false chosen on the D-pad wheel; nil follows the mod option
local auto = {}         -- playerIndex -> { seconds, limited, told }: the interval in use (DebugOverlay reads it)

---@return boolean whether automatic pulses are on for this local player
function EcholocationController.isAutomatic(playerIndex)
    local chosen = automaticSet[playerIndex]
    if chosen ~= nil then
        return chosen
    end
    return PlayerOptions.autoEcho()
end

---Switches automatic pulses for one local player (the D-pad wheel), until their character changes.
function EcholocationController.setAutomatic(playerIndex, on)
    automaticSet[playerIndex] = on == true
end

---@return number|nil seconds between automatic pulses for the player, nil when they are off;
---  boolean whether the server's minimum set it
function EcholocationController.autoState(playerIndex)
    local state = auto[playerIndex]
    if state == nil or state.seconds == nil then
        return nil, false
    end
    return state.seconds, state.limited
end

---OnPlayerUpdate: automatic pulses for each local player who has them on, at the chosen interval unless the
---server's minimum is longer; the player is told once when that happens.
---@param player IsoPlayer
function EcholocationController.update(player)
    local playerIndex = player:getPlayerNum()
    local state = auto[playerIndex]
    if state == nil then
        state = {}
        auto[playerIndex] = state
    end
    if not EcholocationController.isAutomatic(playerIndex) or not canPulse(player) then
        state.seconds = nil
        return
    end
    local wanted, minimum = PlayerOptions.autoIntervalSeconds(), Settings.get("EchoAutoMinInterval")
    local seconds, limited = Pulse.autoInterval(wanted, minimum)
    state.seconds, state.limited = seconds, limited
    local told = tostring(wanted) .. "/" .. tostring(minimum)
    if limited and state.told ~= told then
        state.told = told
        HaloTextHelper.addText(player, Lang.text("IGUI_TotalBlindness_AutoLimited", string.format("%.1f", seconds)))
    end
    local last = lastPulse[playerIndex]
    if last ~= nil and getTimestampMs() - last < seconds * 1000 then
        return
    end
    EcholocationController.pulse(player, true)
end

---@param playerIndex integer
function EcholocationController.reset(playerIndex)
    lastPulse[playerIndex] = nil
    automaticSet[playerIndex] = nil
    auto[playerIndex] = nil
end

return EcholocationController
