---Per-player preferences in the game's mod options (spec v2 §16, §18–19): the echolocation key, automatic
---mode and its interval. Server-wide balance is in Settings (sandbox options).
require "PZAPI/ModOptions"
local Config = require("TotalBlindness/Config")

local PlayerOptions = {}

local options = PZAPI.ModOptions:create(Config.MOD_ID, getText("UI_TotalBlindness_Options"))
local keyOption = options:addKeyBind("echoClick", getText("UI_TotalBlindness_EchoKey"), Keyboard.KEY_K,
    getText("UI_TotalBlindness_EchoKeyTooltip"))
local autoOption = options:addTickBox("echoAuto", getText("UI_TotalBlindness_AutoEcho"), false,
    getText("UI_TotalBlindness_AutoEchoTooltip"))
local intervalOption = options:addSlider("echoAutoInterval", getText("UI_TotalBlindness_AutoEchoInterval"),
    0.5, 15, 0.5, 4, getText("UI_TotalBlindness_AutoEchoIntervalTooltip"))

---@return integer
function PlayerOptions.echoKey()
    return keyOption:getValue()
end

---@return boolean
function PlayerOptions.autoEcho()
    return autoOption:getValue() == true
end

---@return number seconds
function PlayerOptions.autoIntervalSeconds()
    return intervalOption:getValue()
end

return PlayerOptions
