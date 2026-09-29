---Per-player preferences in the game's mod options (spec v2 §16, §18–19): the echolocation key, automatic
---mode and its interval, and which technique draws the echolocation picture. Server-wide balance is in
---Settings (sandbox options).
require "PZAPI/ModOptions"
local Config = require("TotalBlindness/Config")

local PlayerOptions = {}

PlayerOptions.MODE_SHADER = "shader"
PlayerOptions.MODE_TILES = "tiles"

local options = PZAPI.ModOptions:create(Config.MOD_ID, getText("UI_TotalBlindness_Options"))
local keyOption = options:addKeyBind("echoClick", getText("UI_TotalBlindness_EchoKey"), Keyboard.KEY_K,
    getText("UI_TotalBlindness_EchoKeyTooltip"))
local autoOption = options:addTickBox("echoAuto", getText("UI_TotalBlindness_AutoEcho"), false,
    getText("UI_TotalBlindness_AutoEchoTooltip"))
local intervalOption = options:addSlider("echoAutoInterval", getText("UI_TotalBlindness_AutoEchoInterval"),
    0.25, 5, 0.25, 0.5, getText("UI_TotalBlindness_AutoEchoIntervalTooltip"))
local modeOption = options:addComboBox("renderMode", getText("UI_TotalBlindness_RenderMode"),
    getText("UI_TotalBlindness_RenderModeTooltip"))
modeOption:addItem("UI_TotalBlindness_RenderMode_Shader", true)
modeOption:addItem("UI_TotalBlindness_RenderMode_Tiles", false)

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

---@return string PlayerOptions.MODE_SHADER or PlayerOptions.MODE_TILES
function PlayerOptions.renderMode()
    if modeOption:getValue() == 2 then
        return PlayerOptions.MODE_TILES
    end
    return PlayerOptions.MODE_SHADER
end

return PlayerOptions
