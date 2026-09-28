---Client entry point: subscribes to game events and calls into modules. Keeps no logic of its own.
local Config = require("TotalBlindness/Config")
local Log = require("TotalBlindness/Log")
local BlindnessManager = require("TotalBlindness/BlindnessManager")
local TraitSetup = require("TotalBlindness/TraitSetup")
local Darkness = require("TotalBlindness/Darkness")

if type(Config) ~= "table" or type(Log) ~= "table" or type(BlindnessManager) ~= "table"
    or type(TraitSetup) ~= "table" or type(Darkness) ~= "table" then
    print("[TotalBlindness] ERROR: require() did not return module tables; see docs/troubleshooting.md")
    return
end

local function onGameBoot()
    Log.info("v" .. Config.VERSION .. " loaded (game " .. tostring(getCore():getVersion()) .. ")")
    local runs = TotalBlindness and TotalBlindness.logModuleRuns or 0
    if runs > 1 then
        Log.warn("module files ran more than once (" .. tostring(runs) .. "x); see docs/troubleshooting.md")
    end
    TraitSetup.makeExclusionsMutual()
end

---@param player IsoPlayer|nil
---@return string
local function blindnessState(player)
    return BlindnessManager.isActive(player) and "ACTIVE" or "inactive"
end

---Fires for every local player entering the game: new characters and loaded saves.
---@param playerIndex integer
---@param player IsoPlayer|nil
local function onCreatePlayer(playerIndex, player)
    player = player or getSpecificPlayer(playerIndex)
    Darkness.onPlayerCreated(playerIndex)
    Log.info("player " .. tostring(playerIndex) .. " entered the game; Total Blindness " .. blindnessState(player))
end

---Fires once per newly created character, not on save load.
---@param player IsoPlayer
local function onNewGame(player)
    Log.info("new character for player " .. tostring(player:getPlayerNum()) .. "; Total Blindness "
        .. blindnessState(player))
end

Events.OnGameBoot.Add(onGameBoot)
Events.OnCreatePlayer.Add(onCreatePlayer)
Events.OnNewGame.Add(onNewGame)
Events.OnPlayerUpdate.Add(Darkness.update)
