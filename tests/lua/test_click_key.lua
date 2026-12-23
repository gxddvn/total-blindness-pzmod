-- The click key: Z since 0.9.1, K before (PlayerOptions.lua), and the game's seat key, Z too (SeatKey.lua).
local tests = {}

local K, Z, J, SHIFT = 37, 44, 36, 42

-- The game's mod options as far as the key needs them: a line per option, "type|mod|option|value"; load() keeps the
-- lines of options it does not know in OtherOptions, save() writes the known ones and then those (vanilla
-- client/PZAPI/ModOptions.lua, 42.23).
local function modOptions(file)
    local api = { OtherOptions = {}, data = {}, dict = {}, file = file }
    function api.create()
        local options = { data = {} }
        local function add(kind, id, field, value)
            local option = { type = kind, id = id, field = field }
            option[field] = value
            option.getValue = function(self) return self[field] end
            options.data[#options.data + 1] = option
            if id ~= nil then
                api.data[#api.data + 1], api.dict[id] = option, option
            end
            return option
        end
        function options:addComboBox(id) return add("combobox", id, "selected", 1) end
        function options:addDescription(text) add("description", nil, "text", text) end
        function options:addKeyBind(id, _, key) return add("keybind", id, "key", key) end
        function options:addTickBox(id, _, value) return add("tickbox", id, "value", value) end
        function options:addSlider(id, _, _, _, _, value) return add("slider", id, "value", value) end
        return options
    end
    function api.load()
        api.OtherOptions = {}
        for _, line in ipairs(api.file) do
            local fields = luautils.split(line, "|")
            local option = fields[2] == "TotalBlindness" and api.dict[fields[3]] or nil
            if option == nil then
                table.insert(api.OtherOptions, line)
            elseif tonumber(fields[4]) ~= nil then
                option[option.field] = tonumber(fields[4])
            end
        end
    end
    function api.save()
        api.file = {}
        for _, option in ipairs(api.data) do
            table.insert(api.file, option.type .. "|TotalBlindness|" .. option.id .. "|" .. tostring(option:getValue()))
        end
        for _, line in ipairs(api.OtherOptions) do
            table.insert(api.file, line)
        end
    end
    return api
end

-- Runs fn(PlayerOptions, api) with the mod's options read from `file`, as when the game starts.
local function withSavedOptions(file, fn)
    local saved = { PZAPI = PZAPI, Keyboard = Keyboard, luautils = luautils,
        options = package.loaded["TotalBlindness/PlayerOptions"] }
    Keyboard = { KEY_K = K, KEY_Z = Z }
    luautils = { split = function(text, separator)
        local parts = {}
        for part in string.gmatch(text, "([^" .. separator .. "]+)") do parts[#parts + 1] = part end
        return parts
    end }
    local function start(lines)
        local api = modOptions(lines)
        PZAPI = { ModOptions = api }
        package.preload["PZAPI/ModOptions"] = function() end
        package.loaded["TotalBlindness/PlayerOptions"] = nil
        local PlayerOptions = require("TotalBlindness/PlayerOptions")
        PZAPI.ModOptions:load()
        return PlayerOptions, api
    end
    local ok, err = pcall(function()
        local PlayerOptions, api = start(file)
        fn(PlayerOptions, api, start)
    end)
    package.preload["PZAPI/ModOptions"] = nil
    package.loaded["TotalBlindness/PlayerOptions"] = saved.options
    PZAPI, Keyboard, luautils = saved.PZAPI, saved.Keyboard, saved.luautils
    if not ok then error(err, 0) end
end

local function has(lines, wanted)
    for _, line in ipairs(lines) do
        if line == wanted then return true end
    end
    return false
end

function tests.z_is_the_key_of_a_new_player()
    withSavedOptions({}, function(PlayerOptions)
        T.eq(PlayerOptions.echoKey(), Z)
    end)
end

function tests.the_old_default_k_becomes_z_and_a_k_chosen_after_that_stays()
    local file = { "keybind|OtherMod|jump|57", "keybind|TotalBlindness|echoClick|37",
        "slider|TotalBlindness|echoAutoInterval|7" }
    withSavedOptions(file, function(PlayerOptions, api, start)
        T.eq(PlayerOptions.echoKey(), Z, "the K of 0.9.0")
        T.eq(PlayerOptions.autoIntervalSeconds(), 7, "the other options as they were")
        PZAPI.ModOptions:load()
        T.eq(PlayerOptions.echoKey(), Z, "the options screen reads the same file again")
        api.dict.echoKey.key = K -- the player sets K in the options screen and saves
        api:save()
        T.truthy(has(api.file, "keybind|TotalBlindness|echoKey|37"), "saved under the new name")
        T.truthy(has(api.file, "keybind|OtherMod|jump|57"), "another mod's line kept")
        T.eq(has(api.file, "keybind|TotalBlindness|echoClick|37"), false, "the old line gone")
        T.eq(start(api.file).echoKey(), K, "the next start: their K stays")
    end)
end

function tests.a_key_the_player_chose_before_stays_until_they_change_it()
    withSavedOptions({ "keybind|TotalBlindness|echoClick|36" }, function(PlayerOptions, api, start)
        T.eq(PlayerOptions.echoKey(), J, "their own key")
        api:save()
        T.eq(start(api.file).echoKey(), J, "after a save too")
        PZAPI.ModOptions.dict.echoKey.key = Z
        PZAPI.ModOptions:save()
        T.eq(start(PZAPI.ModOptions.file).echoKey(), Z, "and what they pick later wins")
    end)
end

function tests.a_line_glued_to_another_mods_is_left_alone()
    -- The game writes the lines of mods that are off without line ends.
    local glued = "keybind|TotalBlindness|echoClick|37tickbox|OtherMod|fast|true"
    withSavedOptions({ glued }, function(PlayerOptions, api)
        T.eq(PlayerOptions.echoKey(), Z)
        T.eq(api.OtherOptions[1], glued)
    end)
end

-- One press as the engine sends it [bytecode: GameKeyboard.update]: an open window that takes keys gets it first; what
-- it does not take goes to the game's handler (ISVehicleMenu.onKeyStartPressed) and to the mod's.
local function withKeyboard(fn)
    local clicks, windowOpen, down = 0, false, {}
    local world = { car = nil, near = nil, blind = true, clickKey = Z, seatKey = Z }
    local player = {}
    function player:getPlayerNum() return 0 end
    function player:getVehicle() return world.car end
    local saved = { menu = ISVehicleMenu, core = getCore, down = isKeyDown, get = getSpecificPlayer }
    local modules = { "PlayerOptions", "EcholocationController", "SeatKey" }
    for _, name in ipairs(modules) do
        saved[name] = package.loaded["TotalBlindness/" .. name]
        package.loaded["TotalBlindness/" .. name] = nil
    end
    package.loaded["TotalBlindness/PlayerOptions"] = { echoKey = function() return world.clickKey end }
    getCore = function()
        return { isKey = function(_, name, key) return name == "VehicleSwitchSeat" and key == world.seatKey end }
    end
    isKeyDown = function(key) return down[key] == true end
    getSpecificPlayer = function() return player end
    ISVehicleMenu = { onShowSeatUI = function() windowOpen = not windowOpen end }
    local BlindnessManager = require("TotalBlindness/BlindnessManager")
    local isActive = BlindnessManager.isActive
    BlindnessManager.isActive = function() return world.blind end
    local ok, err = pcall(function()
        local EcholocationController = require("TotalBlindness/EcholocationController")
        require("TotalBlindness/SeatKey").install()
        EcholocationController.manualPulse = function(who)
            if world.blind and who == player then clicks = clicks + 1 end
        end
        function world.press(key)
            clicks = 0
            down[key] = true
            if windowOpen then
                if key == world.seatKey then windowOpen = false end
            else
                if key == world.seatKey and (world.car or world.near) ~= nil then
                    ISVehicleMenu.onShowSeatUI(player, world.car or world.near)
                end
                EcholocationController.onKeyStartPressed(key)
            end
            down[key] = nil
            if not windowOpen then
                EcholocationController.onKeyPressed(key)
            end
            return clicks, windowOpen
        end
        function world.menuOpensWindow() ISVehicleMenu.onShowSeatUI(player, world.near) end
        fn(world)
    end)
    BlindnessManager.isActive = isActive
    for _, name in ipairs(modules) do
        package.loaded["TotalBlindness/" .. name] = saved[name]
    end
    ISVehicleMenu, getCore, isKeyDown, getSpecificPlayer = saved.menu, saved.core, saved.down, saved.get
    if not ok then error(err, 0) end
end

local function check(world, key, clicks, windowOpen, label)
    local gotClicks, gotWindow = world.press(key)
    T.eq(gotClicks, clicks, label .. ": clicks")
    T.eq(gotWindow, windowOpen, label .. ": seat window open")
end

function tests.on_foot_the_key_clicks_near_a_car_too()
    withKeyboard(function(world)
        check(world, Z, 1, false, "away from cars")
        check(world, SHIFT, 0, false, "another key")
        world.near = {}
        check(world, Z, 1, false, "near a car: a click, no seat window")
        world.menuOpensWindow()
        check(world, Z, 0, false, "the window opened from the car's menu: the key only closes it")
        check(world, Z, 1, false, "and clicks again after that")
    end)
end

function tests.in_a_car_the_key_is_the_games()
    withKeyboard(function(world)
        world.car = {}
        check(world, Z, 0, true, "opens the seat window")
        check(world, Z, 0, false, "closes it")
        world.car = nil
        check(world, Z, 1, false, "out of the car it clicks")
    end)
end

function tests.with_different_keys_both_work_everywhere()
    withKeyboard(function(world)
        world.clickKey, world.car = J, {}
        check(world, J, 1, false, "clicks in a car")
        check(world, Z, 0, true, "the seat window as ever")
        check(world, Z, 0, false, "and closed")
        world.car, world.near = nil, {}
        check(world, Z, 0, true, "near a car too")
    end)
end

function tests.a_sighted_player_keeps_the_games_seat_key()
    withKeyboard(function(world)
        world.blind, world.near = false, {}
        check(world, Z, 0, true, "near a car")
    end)
end

return tests
