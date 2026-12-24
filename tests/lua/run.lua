-- Lua 5.1 unit-test runner for the mod's pure-logic modules.
-- Run from the repo root: docker run --rm -v "$PWD":/repo -w /repo total-blindness-lua:latest lua5.1 tests/lua/run.lua
-- (python3 -m unittest discover -s tests runs it too when the Docker image exists).
--
-- Mod modules are loaded with the same require paths the game uses ("TotalBlindness/X"). Game globals
-- are stubbed here with the minimum each module touches; tests replace them as needed.

local MOD_LUA = "Contents/mods/TotalBlindness/42/media/lua/"
package.path = MOD_LUA .. "shared/?.lua;" .. MOD_LUA .. "client/?.lua;" .. MOD_LUA .. "server/?.lua;tests/lua/?.lua;"
    .. package.path

-- Game global stubs ------------------------------------------------------------------------------
-- Lua 5.1 globals the game's Lua (Kahlua) does not have [bytecode: BaseLib, TableLib, the game's stdlib.lua]: a module
-- calling one fails in the game (next() switched spatial memory off), so it fails here too. pairs() keeps working.
next, xpcall, load, loadfile, dofile, gcinfo, newproxy = nil, nil, nil, nil, nil, nil, nil
isDebugEnabled = function() return false end
-- Events.X.Add(fn) at module load: accepted and ignored.
Events = setmetatable({}, { __index = function(events, name)
    local event = { Add = function() end, Remove = function() end }
    rawset(events, name, event)
    return event
end })
getTimestampMs = function() return 0 end
-- Single player: neither a multiplayer client nor a server.
isClient = function() return false end
isServer = function() return false end
-- The game's trait registry: an id is its own trait here.
ResourceLocation = { of = function(id) return id end }
CharacterTrait = { get = function(id) return id end }
-- A texture as the game hands one out (getTexture): 4096 rows high, UVs 0..1. Rows quads take their v from it.
FAKE_TEXTURE = { getHeight = function() return 4096 end, getXStart = function() return 0 end,
    getXEnd = function() return 1 end, getYStart = function() return 0 end, getYEnd = function() return 1 end }
getTexture = function() return FAKE_TEXTURE end
ZombRandFloat = function(min, max) return (min + max) / 2 end
LOG_LINES = {}
print = (function(realPrint)
    return function(...)
        local parts = {}
        for i = 1, select("#", ...) do parts[#parts + 1] = tostring(select(i, ...)) end
        LOG_LINES[#LOG_LINES + 1] = table.concat(parts, " ")
    end
end)(print)
local out = io.write

-- Minimal assertions -----------------------------------------------------------------------------
T = {}
function T.eq(actual, expected, label)
    if actual ~= expected then
        error((label or "value") .. ": expected " .. tostring(expected) .. ", got " .. tostring(actual), 2)
    end
end
function T.near(actual, expected, tolerance, label)
    if math.abs(actual - expected) > (tolerance or 1e-6) then
        error((label or "value") .. ": expected ~" .. tostring(expected) .. ", got " .. tostring(actual), 2)
    end
end
function T.truthy(value, label)
    if not value then error((label or "condition") .. " is not true", 2) end
end

-- Runner -----------------------------------------------------------------------------------------
-- Suites to run: names given on the command line, or all of them.
local SUITES = { "test_echo_store", "test_projection", "test_dashes", "test_geometry_scanner", "test_hearing",
    "test_echolocation", "test_sound_classifier", "test_memory_map", "test_spatial_memory", "test_braille",
    "test_audiobooks", "test_read_aloud", "test_serum", "test_surgery", "test_eyes", "test_one_eyed_sight",
    "test_eyes_multiplayer", "test_eye_hazards", "test_eye_infection", "test_transplant", "test_scenarios", "test_echo_server", "test_echo_shapes",
    "test_echo_solids", "test_line_painter", "test_echo_painter", "test_memory_renderer",
    "test_echolocation_renderer", "test_echo_floor", "test_heard_figures", "test_own_sounds", "test_player_avatar",
    "test_figure_sprites", "test_dashboard_check", "test_look_sprites", "test_player_look", "test_zombie_reactions",
    "test_engine_echo", "test_director", "test_lang", "test_language_hooks", "test_world_layer", "test_click_key" }
if arg and #arg > 0 then SUITES = arg end

local failures, passed = 0, 0
for _, suiteName in ipairs(SUITES) do
    local suite = require(suiteName)
    local names = {}
    for name in pairs(suite) do names[#names + 1] = name end
    table.sort(names)
    for _, name in ipairs(names) do
        local ok, err = pcall(suite[name])
        if ok then
            passed = passed + 1
        else
            failures = failures + 1
            out("FAIL ", suiteName, ".", name, ": ", tostring(err), "\n")
        end
    end
end
out(string.format("%d passed, %d failed\n", passed, failures))
os.exit(failures == 0 and 0 or 1)
