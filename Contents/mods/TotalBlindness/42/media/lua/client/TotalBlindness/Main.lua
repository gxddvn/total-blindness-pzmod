---Client entry point: subscribes to game events and calls into modules. Keeps no logic of its own.
local Config = require("TotalBlindness/Config")
local Log = require("TotalBlindness/Log")
local BlindnessManager = require("TotalBlindness/BlindnessManager")
local TraitSetup = require("TotalBlindness/TraitSetup")
local Darkness = require("TotalBlindness/Darkness")
local OneEyedSight = require("TotalBlindness/OneEyedSight")
local PlayerAvatar = require("TotalBlindness/PlayerAvatar")
local PlayerLook = require("TotalBlindness/PlayerLook")
local EchoStore = require("TotalBlindness/EchoStore")
local SoundRenderer = require("TotalBlindness/SoundRenderer")
local EcholocationController = require("TotalBlindness/EcholocationController")
local JoypadEcho = require("TotalBlindness/JoypadEcho")
local SeatKey = require("TotalBlindness/SeatKey")
local EcholocationRenderer = require("TotalBlindness/EcholocationRenderer")
local Hearing = require("TotalBlindness/Hearing")
local OwnSounds = require("TotalBlindness/OwnSounds")
local ZombieReactions = require("TotalBlindness/ZombieReactions")
local EngineEcho = require("TotalBlindness/EngineEcho")
local DashboardCheck = require("TotalBlindness/DashboardCheck")
local SpatialMemory = require("TotalBlindness/SpatialMemory")
local MemoryRenderer = require("TotalBlindness/MemoryRenderer")
local MapBlock = require("TotalBlindness/MapBlock")
local ReadingMenu = require("TotalBlindness/ReadingMenu")
local HealthPanelEyes = require("TotalBlindness/HealthPanelEyes")
local SerumMenu = require("TotalBlindness/SerumMenu")
local EyeDropsMenu = require("TotalBlindness/EyeDropsMenu")
local SurgeryMenu = require("TotalBlindness/SurgeryMenu")
local ServerNews = require("TotalBlindness/ServerNews")
local DebugOverlay = require("TotalBlindness/DebugOverlay")
local WorldLayer = require("TotalBlindness/WorldLayer")

local modules = { Config, Log, BlindnessManager, TraitSetup, Darkness, OneEyedSight, PlayerAvatar, EchoStore,
    SoundRenderer, EcholocationController, JoypadEcho, SeatKey, EcholocationRenderer, Hearing, OwnSounds,
    ZombieReactions, EngineEcho, DashboardCheck, SpatialMemory, MemoryRenderer, MapBlock, ReadingMenu, SerumMenu,
    EyeDropsMenu, SurgeryMenu, ServerNews, DebugOverlay, WorldLayer }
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
    HealthPanelEyes.install()
    JoypadEcho.install()
    SeatKey.install()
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
    OneEyedSight.reset(playerIndex)
    PlayerAvatar.onPlayerCreated(playerIndex)
    EcholocationRenderer.reset(playerIndex)
    EcholocationController.reset(playerIndex)
    EchoStore.clear(playerIndex)
    Hearing.reset(playerIndex)
    OwnSounds.reset(playerIndex)
    ZombieReactions.reset(playerIndex)
    EngineEcho.reset(playerIndex)
    DashboardCheck.reset(playerIndex)
    SpatialMemory.reset(playerIndex)
    ServerNews.onPlayerCreated(playerIndex)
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
    if not player:isLocalPlayer() then
        return -- a character nobody plays (another mod's) shares player 0's number: it must not touch their picture
    end
    Darkness.update(player)
    OneEyedSight.update(player)
    EcholocationController.update(player)
    Hearing.update(player)
    OwnSounds.update(player)
    ZombieReactions.update(player)
    EngineEcho.update(player)
    DashboardCheck.update(player)
    SpatialMemory.update(player)
    MapBlock.update(player)
    ServerNews.update(player:getPlayerNum(), player)
end

---@param player IsoPlayer
local function onPlayerDeath(player)
    local playerIndex = player:getPlayerNum()
    PlayerAvatar.onPlayerDeath(player)
    OneEyedSight.reset(playerIndex)
    EcholocationRenderer.reset(playerIndex)
    EchoStore.clear(playerIndex)
    Hearing.reset(playerIndex)
    OwnSounds.reset(playerIndex)
    ZombieReactions.reset(playerIndex)
    EngineEcho.reset(playerIndex)
    SpatialMemory.reset(playerIndex)
end

Events.OnGameBoot.Add(onGameBoot)
Events.OnCreatePlayer.Add(onCreatePlayer)
Events.OnNewGame.Add(onNewGame)
Events.OnPlayerUpdate.Add(onPlayerUpdate)
Events.OnPlayerDeath.Add(onPlayerDeath)
Events.OnTick.Add(OneEyedSight.onTick)
Events.OnFillInventoryObjectContextMenu.Add(SerumMenu.onFillInventoryContextMenu)
Events.OnFillInventoryObjectContextMenu.Add(EyeDropsMenu.onFillInventoryContextMenu)
Events.OnFillWorldObjectContextMenu.Add(SurgeryMenu.onFillWorldObjectContextMenu)
Events.OnServerCommand.Add(ServerNews.onServerCommand)
Events.EveryTenMinutes.Add(SpatialMemory.everyTenMinutes)
Events.EveryDays.Add(SpatialMemory.everyDay)
Events.OnKeyStartPressed.Add(EcholocationController.onKeyStartPressed)
Events.OnKeyPressed.Add(EcholocationController.onKeyPressed)
Events.OnClothingUpdated.Add(PlayerLook.onClothingUpdated)
Events.OnEquipPrimary.Add(PlayerLook.onEquip)
if Events.OnWeaponSwing ~= nil then
    Events.OnWeaponSwing.Add(PlayerAvatar.onWeaponSwing)
else
    Log.warn("Events.OnWeaponSwing is not available; the player's figure will not swing")
end
if Events.OnWeaponSwingHitPoint ~= nil then
    Events.OnWeaponSwingHitPoint.Add(OwnSounds.onSwingHitPoint)
else
    Log.warn("Events.OnWeaponSwingHitPoint is not available; shots and blows will not echo")
end
-- Draw order over the world the shader painted black: holding the black, remembered structure, pulse shapes, sounds,
-- the player's own body, debug numbers. WorldLayer draws them under the game's text above heads and its progress bar,
-- or before the UI when it cannot.
WorldLayer.add(Darkness.render)
WorldLayer.add(OneEyedSight.render) -- one eye out: none of the rest draws anything then
WorldLayer.add(MemoryRenderer.render)
WorldLayer.add(EcholocationRenderer.render)
WorldLayer.add(SoundRenderer.render)
WorldLayer.add(PlayerAvatar.render)
WorldLayer.add(DebugOverlay.render)
Events.OnPreUIDraw.Add(WorldLayer.onPreUIDraw)
if Events.OnWorldSound ~= nil then
    Events.OnWorldSound.Add(Hearing.onWorldSound)
else
    Log.warn("Events.OnWorldSound is not available; world sounds will not be shown")
end
