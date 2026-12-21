---Echolocation with a gamepad (split-screen players, or anyone playing with a controller). The keyboard key
---belongs to player 0, so a blind player gets two entries on vanilla's D-pad right wheel (ISDPadWheels, the one
---with the map and the survival guide): a click, and automatic echolocation on or off for that player.
---The wheel is vanilla's own radial menu: hold D-pad right, point the stick at an entry, release.
local Log = require("TotalBlindness/Log")
local BlindnessManager = require("TotalBlindness/BlindnessManager")
local EcholocationController = require("TotalBlindness/EcholocationController")
local Lang = require("TotalBlindness/Lang")

local JoypadEcho = {}

local CLICK_ICON = "media/ui/TotalBlindness_EchoClick.png"
local AUTO_ICON = "media/ui/TotalBlindness_EchoAuto.png"

local installed = false

local function click(playerObj)
    EcholocationController.manualPulse(playerObj)
end

local function toggleAutomatic(playerObj)
    local playerIndex = playerObj:getPlayerNum()
    EcholocationController.setAutomatic(playerIndex, not EcholocationController.isAutomatic(playerIndex))
end

---Adds the echolocation entries to the wheel the vanilla function just built, if it is showing (vanilla builds
---nothing while the game is paused) and the player is blind.
local function addEntries(joypadData)
    local playerIndex = joypadData.player
    local playerObj = playerIndex ~= nil and getSpecificPlayer(playerIndex) or nil
    if playerObj == nil or playerObj:isDead() or not BlindnessManager.isActive(playerObj) then
        return
    end
    local menu = getPlayerRadialMenu(playerIndex)
    if menu == nil or not menu:isReallyVisible() then
        return
    end
    menu:addSlice(Lang.text("UI_TotalBlindness_EchoKey"), getTexture(CLICK_ICON), click, playerObj)
    local automatic = EcholocationController.isAutomatic(playerIndex)
    local label = automatic and "IGUI_TotalBlindness_AutoEchoTurnOff" or "IGUI_TotalBlindness_AutoEchoTurnOn"
    menu:addSlice(Lang.text(label), getTexture(AUTO_ICON), toggleAutomatic, playerObj)
end

---Wraps ISDPadWheels.onDisplayRight once (OnGameBoot, after vanilla's UI files have loaded). The gamepad code
---looks the function up in the table on every press (JoyPadSetup.lua), so the wrapper is what runs.
function JoypadEcho.install()
    if installed then
        return
    end
    installed = true
    if ISDPadWheels == nil or ISDPadWheels.onDisplayRight == nil then
        Log.warn("ISDPadWheels.onDisplayRight not found; no gamepad echolocation")
        return
    end
    local original = ISDPadWheels.onDisplayRight
    ISDPadWheels.onDisplayRight = function(joypadData, ...)
        local result = original(joypadData, ...)
        local ok, err = pcall(addEntries, joypadData)
        if not ok then
            Log.error("gamepad echolocation entries failed: " .. tostring(err))
        end
        return result
    end
end

return JoypadEcho
