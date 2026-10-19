---Keeps the car's dashboard up for a blind driver (design D10). In the owner's game it did not show while they sat in a
---car blind, and nothing in vanilla's code ties it to the darkness: vanilla shows it as its driver gets in
---(ISVehicleDashboard.onEnterVehicle) and only for the driver. A second after a blind player takes a seat, this logs
---once which seat it is and whether the dashboard shows; when they are the driver and it does not, it asks vanilla to
---show it again (ISVehicleDashboard:setVehicle).
local Log = require("TotalBlindness/Log")
local BlindnessManager = require("TotalBlindness/BlindnessManager")

local DashboardCheck = {}

local CHECK_AFTER_MS = 1000

local rides = {} -- playerIndex -> { vehicle, seat, since, checked }
local failed = false

local function check(player, playerIndex, vehicle, seat)
    local driver = vehicle:isDriver(player)
    local dashboard = getPlayerVehicleDashboard ~= nil and getPlayerVehicleDashboard(playerIndex) or nil
    local shown = dashboard ~= nil and dashboard:isReallyVisible()
    Log.info("player " .. tostring(playerIndex) .. " in a vehicle: seat " .. tostring(seat) .. ", driver "
        .. tostring(driver) .. ", dashboard " .. (dashboard == nil and "missing" or (shown and "shown" or "hidden")))
    -- Not while a gamepad has the inventory open: vanilla hides the dashboard then (ISInventoryPage:onGainJoypadFocus).
    local inventoryFocused = getFocusForPlayer ~= nil and getFocusForPlayer(playerIndex) ~= nil
    if driver and dashboard ~= nil and not shown and not inventoryFocused then
        dashboard:setVehicle(vehicle)
        Log.info("dashboard for player " .. tostring(playerIndex) .. " shown again: "
            .. tostring(dashboard:isReallyVisible()))
    end
end

local function follow(player, playerIndex, vehicle)
    local seat = vehicle:getSeat(player)
    local now = getTimestampMs()
    local ride = rides[playerIndex]
    if ride == nil or ride.vehicle ~= vehicle or ride.seat ~= seat then
        rides[playerIndex] = { vehicle = vehicle, seat = seat, since = now, checked = false }
    elseif not ride.checked and now - ride.since >= CHECK_AFTER_MS then
        ride.checked = true
        check(player, playerIndex, vehicle, seat)
    end
end

---OnPlayerUpdate.
---@param player IsoPlayer
function DashboardCheck.update(player)
    if failed then
        return
    end
    local playerIndex = player:getPlayerNum()
    local vehicle = player:getVehicle()
    if vehicle == nil or player:isDead() or not BlindnessManager.isActive(player) then
        rides[playerIndex] = nil
        return
    end
    local ok, err = pcall(follow, player, playerIndex, vehicle)
    if not ok then
        failed = true
        Log.warn("checking the vehicle dashboard failed and is switched off: " .. tostring(err))
    end
end

---@param playerIndex integer
function DashboardCheck.reset(playerIndex)
    rides[playerIndex] = nil
end

return DashboardCheck
