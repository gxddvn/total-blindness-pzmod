---The click key and the game's seat key: both are Z by default. The game answers it on the press, near a car too:
---ISVehicleMenu.onKeyStartPressed opens the car's seat window for a player sitting in one or standing within reach of
---it (docs/game-api.md, "Input and options"). One press must do one thing, so for a blind player whose click key it is:
---  * in a car the key stays the game's and does not click (a running engine sends echoes itself, EngineEcho);
---  * on foot it clicks, and the seat window stays closed; the car's menu (V) still opens it, and E gets in.
---Give either of the two another key and both work everywhere.
local Log = require("TotalBlindness/Log")
local BlindnessManager = require("TotalBlindness/BlindnessManager")
local PlayerOptions = require("TotalBlindness/PlayerOptions")

local SeatKey = {}

SeatKey.BINDING = "VehicleSwitchSeat" -- the game's name for it (shared/keyBinding.lua)

local installed = false

---Whether pressing `key` now is the game's: the player sits in a car and it is the seat key.
---@param player IsoPlayer|nil
---@param key integer
---@return boolean
function SeatKey.takesPress(player, key)
    return player ~= nil and player:getVehicle() ~= nil and getCore():isKey(SeatKey.BINDING, key)
end

---Whether the seat window is being opened by a press that clicks instead. The car's menu opens the same window with
---the mouse, so the key must be down now, as it is while the game answers its press (OnKeyStartPressed).
---@param player IsoPlayer
---@return boolean
function SeatKey.clicksInstead(player)
    if player:getPlayerNum() ~= 0 or player:getVehicle() ~= nil or not BlindnessManager.isActive(player) then
        return false
    end
    local key = PlayerOptions.echoKey()
    return isKeyDown(key) and getCore():isKey(SeatKey.BINDING, key)
end

---Wraps ISVehicleMenu.onShowSeatUI once (OnGameBoot, after vanilla's UI files have loaded). The game's key handler
---looks it up in the table on every press, so the wrapper is what runs.
function SeatKey.install()
    if installed then
        return
    end
    installed = true
    if ISVehicleMenu == nil or ISVehicleMenu.onShowSeatUI == nil then
        Log.warn("ISVehicleMenu.onShowSeatUI not found; near a car the click key may open its seat window too")
        return
    end
    local original = ISVehicleMenu.onShowSeatUI
    ISVehicleMenu.onShowSeatUI = function(playerObj, ...)
        local ok, clicks = pcall(SeatKey.clicksInstead, playerObj)
        if not ok then
            Log.error("the seat window's key check failed: " .. tostring(clicks))
        elseif clicks then
            return
        end
        return original(playerObj, ...)
    end
end

return SeatKey
