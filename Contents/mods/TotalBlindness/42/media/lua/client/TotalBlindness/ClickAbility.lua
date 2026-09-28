---The echolocation click (design D2). A key makes the blind character click their tongue, which does three
---things: plays a click the player hears, makes a real world noise zombies hear and follow, and creates
---an echo whose wave reveals the geometry around the player (GeometryScanner).
---The key is bindable in the game's mod options (default K, unused by vanilla bindings).
require "PZAPI/ModOptions"
local Config = require("TotalBlindness/Config")
local Log = require("TotalBlindness/Log")
local BlindnessManager = require("TotalBlindness/BlindnessManager")
local EchoEvent = require("TotalBlindness/EchoEvent")
local EchoStore = require("TotalBlindness/EchoStore")
local GeometryScanner = require("TotalBlindness/GeometryScanner")

local ClickAbility = {}

local options = PZAPI.ModOptions:create(Config.MOD_ID, getText("UI_TotalBlindness_Options"))
local keyOption = options:addKeyBind("echoClick", getText("UI_TotalBlindness_EchoKey"), Keyboard.KEY_K,
    getText("UI_TotalBlindness_EchoKeyTooltip"))

---playerIndex -> ms timestamp of the last click
local lastClick = {}

---The last scan, for DebugOverlay: { shapes = n, ms = duration }
ClickAbility.lastScan = nil

---Performs one click for the player. No checks: callers decide whether a click is allowed.
---@param player IsoPlayer
---@param now number ms timestamp
function ClickAbility.click(player, now)
    local playerIndex = player:getPlayerNum()
    local x, y, z = player:getX(), player:getY(), player:getZ()
    local click, echo = Config.click, Config.echo

    player:getEmitter():playSound(click.sound)
    addSound(player, math.floor(x), math.floor(y), math.floor(z), click.noiseRadius, click.noiseVolume)

    local radius = echo.radius * BlindnessManager.hearingMultiplier(player)
    local shapes, farthest = GeometryScanner.scan(GeometryScanner.gameGrid(), x, y, z, radius, echo)
    local scanMs = getTimestampMs() - now
    EchoStore.add(playerIndex, EchoEvent.new(EchoEvent.CLICK, x, y, z, now, {
        radius = radius,
        duration = echo.fadeMs,
        sourceType = "self",
        shapes = shapes,
        lifetime = farthest / echo.waveSpeed * 1000 + echo.fadeMs,
    }), echo.maxClicks)

    ClickAbility.lastScan = { shapes = #shapes, ms = scanMs }
    Log.debug("click: " .. tostring(#shapes) .. " shapes in " .. tostring(scanMs) .. " ms, radius "
        .. tostring(radius))
end

---@return integer the key currently bound to the click
function ClickAbility.getKey()
    return keyOption:getValue()
end

---OnKeyPressed: the keyboard belongs to player 0.
---@param key integer
function ClickAbility.onKeyPressed(key)
    if key ~= keyOption:getValue() then
        return
    end
    local player = getSpecificPlayer(0)
    if player == nil or player:isDead() or not BlindnessManager.isActive(player) then
        return
    end
    local now = getTimestampMs()
    if lastClick[0] ~= nil and now - lastClick[0] < Config.click.cooldownMs then
        return
    end
    lastClick[0] = now
    ClickAbility.click(player, now)
end

return ClickAbility
