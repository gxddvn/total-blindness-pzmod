---Client entry point: subscribes to game events and calls into modules. Keeps no logic of its own.
local Config = require("TotalBlindness/Config")
local Log = require("TotalBlindness/Log")

if type(Config) ~= "table" or type(Log) ~= "table" then
    print("[TotalBlindness] ERROR: require() did not return module tables; see docs/troubleshooting.md")
    return
end

local function onGameBoot()
    Log.info("v" .. Config.VERSION .. " loaded (game " .. tostring(getCore():getVersion()) .. ")")
    local runs = TotalBlindness and TotalBlindness.logModuleRuns or 0
    if runs > 1 then
        Log.warn("module files ran more than once (" .. tostring(runs) .. "x); see docs/troubleshooting.md")
    end
end

---@param playerIndex integer
local function onCreatePlayer(playerIndex)
    Log.info("player " .. tostring(playerIndex) .. " entered the game")
end

Events.OnGameBoot.Add(onGameBoot)
Events.OnCreatePlayer.Add(onCreatePlayer)
