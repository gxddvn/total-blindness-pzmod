local BlindnessManager = require("TotalBlindness/BlindnessManager")
local DashboardCheck = require("TotalBlindness/DashboardCheck")

local tests = {}

local function scene(driver)
    local clock = { now = 0 }
    local dashboard = { shown = false, set = 0 }
    function dashboard:isReallyVisible() return self.shown end
    function dashboard:setVehicle(vehicle)
        self.set = self.set + 1
        self.shown = vehicle ~= nil
    end
    local vehicle = {}
    function vehicle:getSeat() return driver and 0 or 1 end
    function vehicle:isDriver() return driver end
    local player = { vehicle = vehicle }
    function player:getPlayerNum() return 0 end
    function player:getVehicle() return self.vehicle end
    function player:isDead() return false end
    return clock, dashboard, vehicle, player
end

local function run(test)
    local real = { isActive = BlindnessManager.isActive, now = getTimestampMs, dash = getPlayerVehicleDashboard }
    local ok, err = pcall(test)
    BlindnessManager.isActive, getTimestampMs, getPlayerVehicleDashboard = real.isActive, real.now, real.dash
    DashboardCheck.reset(0)
    if not ok then
        error(err, 0)
    end
end

function tests.a_blind_driver_gets_the_dashboard_back_once()
    run(function()
        local clock, dashboard, _, player = scene(true)
        BlindnessManager.isActive = function() return true end
        getTimestampMs = function() return clock.now end
        getPlayerVehicleDashboard = function() return dashboard end
        DashboardCheck.update(player)
        T.eq(dashboard.set, 0, "not at once: vanilla shows it as the driver gets in")
        local logged = #LOG_LINES
        clock.now = 1200
        DashboardCheck.update(player)
        T.eq(dashboard.set, 1, "a moment later, hidden: shown again")
        T.truthy(LOG_LINES[logged + 1]:find("seat 0, driver true, dashboard hidden", 1, true), "what was found is logged")
        T.truthy(LOG_LINES[logged + 2]:find("shown again: true", 1, true), "and that it was shown")
        dashboard.shown = false
        clock.now = 5000
        DashboardCheck.update(player)
        T.eq(dashboard.set, 1, "once a ride")
    end)
end

function tests.a_passenger_has_no_dashboard_and_it_is_left_alone()
    run(function()
        local clock, dashboard, _, player = scene(false)
        BlindnessManager.isActive = function() return true end
        getTimestampMs = function() return clock.now end
        getPlayerVehicleDashboard = function() return dashboard end
        DashboardCheck.update(player)
        clock.now = 1200
        DashboardCheck.update(player)
        T.eq(dashboard.set, 0, "vanilla shows it only to the driver")
        T.truthy(LOG_LINES[#LOG_LINES]:find("driver false", 1, true), "the seat is logged")
    end)
end

function tests.not_over_a_gamepads_open_inventory()
    run(function()
        local clock, dashboard, _, player = scene(true)
        local realFocus = getFocusForPlayer
        BlindnessManager.isActive = function() return true end
        getTimestampMs = function() return clock.now end
        getPlayerVehicleDashboard = function() return dashboard end
        getFocusForPlayer = function() return {} end -- the inventory has the gamepad
        DashboardCheck.update(player)
        clock.now = 1200
        DashboardCheck.update(player)
        getFocusForPlayer = realFocus
        T.eq(dashboard.set, 0, "vanilla hides it while the inventory is open: left so")
    end)
end

return tests
