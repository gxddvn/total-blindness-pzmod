---Client entry point: subscribes to game events and calls into modules. Keeps no logic of its own.
local Config = require("TotalBlindness/Config")
local Log = require("TotalBlindness/Log")
local BlindnessManager = require("TotalBlindness/BlindnessManager")
local TraitSetup = require("TotalBlindness/TraitSetup")
local Darkness = require("TotalBlindness/Darkness")
local PlayerAvatar = require("TotalBlindness/PlayerAvatar")
local EchoStore = require("TotalBlindness/EchoStore")
local SoundRenderer = require("TotalBlindness/SoundRenderer")
local SoundFigures = require("TotalBlindness/SoundFigures")
local EcholocationController = require("TotalBlindness/EcholocationController")
local JoypadEcho = require("TotalBlindness/JoypadEcho")
local EcholocationRenderer = require("TotalBlindness/EcholocationRenderer")
local Hearing = require("TotalBlindness/Hearing")
local SpatialMemory = require("TotalBlindness/SpatialMemory")
local MemoryRenderer = require("TotalBlindness/MemoryRenderer")
local MapBlock = require("TotalBlindness/MapBlock")
local ReadingMenu = require("TotalBlindness/ReadingMenu")
local SerumMenu = require("TotalBlindness/SerumMenu")
local SurgeryMenu = require("TotalBlindness/SurgeryMenu")
local DebugOverlay = require("TotalBlindness/DebugOverlay")

local modules = { Config, Log, BlindnessManager, TraitSetup, Darkness, PlayerAvatar, EchoStore, SoundRenderer,
    SoundFigures, EcholocationController, JoypadEcho, EcholocationRenderer, Hearing, SpatialMemory, MemoryRenderer,
    MapBlock, ReadingMenu, SerumMenu, SurgeryMenu, DebugOverlay }
for i = 1, #modules do
    if type(modules[i]) ~= "table" then
        print("[TotalBlindness] ERROR: require() did not return module tables; see docs/troubleshooting.md")
        return
    end
end

local function onGameBoot()
    Log.info("v" .. Config.VERSION .. " loaded (game " .. tostring(getCore():getVersion()) .. ")")
    local runs = TotalBlindness and TotalBlindness.logModuleRuns or 0
    if runs > 1 then
        Log.warn("module files ran more than once (" .. tostring(runs) .. "x); see docs/troubleshooting.md")
    end
    TraitSetup.makeExclusionsMutual()
    MapBlock.install()
    ReadingMenu.install()
    JoypadEcho.install()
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
    PlayerAvatar.onPlayerCreated(playerIndex)
    EcholocationRenderer.reset(playerIndex)
    EcholocationController.reset(playerIndex)
    EchoStore.clear(playerIndex)
    SoundFigures.reset(playerIndex)
    Hearing.reset(playerIndex)
    SpatialMemory.reset(playerIndex)
    Log.info("player " .. tostring(playerIndex) .. " entered the game; Total Blindness " .. blindnessState(player))
end

---Fires once per newly created character, not on save load.
---@param player IsoPlayer
local function onNewGame(player)
    Log.info("new character for player " .. tostring(player:getPlayerNum()) .. "; Total Blindness "
        .. blindnessState(player))
end

---@param player IsoPlayer
local function onPlayerUpdate(player)
    Darkness.update(player)
    PlayerAvatar.update(player)
    EcholocationController.update(player)
    Hearing.update(player)
    SpatialMemory.update(player)
    MapBlock.update(player)
end

---@param player IsoPlayer
local function onPlayerDeath(player)
    local playerIndex = player:getPlayerNum()
    PlayerAvatar.onPlayerDeath(player)
    EcholocationRenderer.reset(playerIndex)
    EchoStore.clear(playerIndex)
    SoundFigures.reset(playerIndex)
    SpatialMemory.reset(playerIndex)
end

Events.OnGameBoot.Add(onGameBoot)
Events.OnCreatePlayer.Add(onCreatePlayer)
Events.OnNewGame.Add(onNewGame)
Events.OnPlayerUpdate.Add(onPlayerUpdate)
-- OnTick fires after the world update and before rendering: the only place alpha set by Lua outlasts the
-- engine's line-of-sight pass (EcholocationRenderer.onTick).
Events.OnTick.Add(EcholocationRenderer.onTick)
Events.OnPlayerDeath.Add(onPlayerDeath)
Events.OnClothingUpdated.Add(PlayerAvatar.onClothingUpdated)
Events.OnFillInventoryObjectContextMenu.Add(SerumMenu.onFillInventoryContextMenu)
Events.OnFillWorldObjectContextMenu.Add(SurgeryMenu.onFillWorldObjectContextMenu)
Events.EveryTenMinutes.Add(SpatialMemory.everyTenMinutes)
Events.EveryDays.Add(SpatialMemory.everyDay)
Events.OnKeyPressed.Add(EcholocationController.onKeyPressed)
Events.OnKeyPressed.Add(PlayerAvatar.onKeyPressed)
-- Draw order before the UI: black canvas (tile technique), remembered structure, pulse picture, sounds, debug
-- numbers. Frozen characters (pulses and recognized sounds) and the player's own body are UI models and come after.
Events.OnPreUIDraw.Add(Darkness.render)
Events.OnPreUIDraw.Add(MemoryRenderer.render)
Events.OnPreUIDraw.Add(EcholocationRenderer.render)
Events.OnPreUIDraw.Add(SoundRenderer.render)
Events.OnPreUIDraw.Add(SoundFigures.render)
Events.OnPreUIDraw.Add(DebugOverlay.render)
if Events.OnWorldSound ~= nil then
    Events.OnWorldSound.Add(Hearing.onWorldSound)
else
    Log.warn("Events.OnWorldSound is not available; world sounds will not be shown")
end
