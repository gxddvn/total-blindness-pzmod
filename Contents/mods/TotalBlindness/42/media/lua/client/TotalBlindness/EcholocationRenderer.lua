---Draws a player's latest echolocation snapshot (spec v2 §2, §7–10). A pulse front grows from the player,
---stays visible, then fades. Two techniques, chosen per player in the mod options (PlayerOptions):
---  * shader: the mod's screen.frag shows the world inside the front as a dark scanned picture with
---    pulse rings (ScanShader). Static geometry is shown live, which is identical to a snapshot. Moving
---    characters are hidden from the live picture and shown frozen instead (FrozenEntities).
---  * tiles: the captured sprites are redrawn frozen over the black canvas (IsoSprite:RenderGhostTileColor).
---Nothing is drawn outside a pulse, and the range itself is never drawn.
local Config = require("TotalBlindness/Config")
local Log = require("TotalBlindness/Log")
local Settings = require("TotalBlindness/Settings")
local Darkness = require("TotalBlindness/Darkness")
local PlayerOptions = require("TotalBlindness/PlayerOptions")
local ScanShader = require("TotalBlindness/ScanShader")
local FrozenEntities = require("TotalBlindness/FrozenEntities")
local Pulse = require("TotalBlindness/Pulse")

local EcholocationRenderer = {}

local HIDE_RANGE = 40 -- tiles around a blind player within which live zombies are hidden (shader picture)

local snapshots = {} -- playerIndex -> latest snapshot
local failed = {}    -- part name -> true after its first error

---Runs fn in pcall; the first failure of each part is logged once and that part stops.
local function guarded(name, fn, ...)
    if failed[name] then
        return
    end
    local ok, err = pcall(fn, ...)
    if not ok then
        failed[name] = true
        Log.error("echolocation " .. name .. " failed and is switched off: " .. tostring(err))
    end
end

---@param snapshot table from EcholocationScan.capture
function EcholocationRenderer.show(playerIndex, snapshot)
    snapshots[playerIndex] = snapshot
    if Settings.get("FreezeMovingEntities") then
        guarded("frozen characters", FrozenEntities.show, playerIndex, snapshot)
    end
end

---Forgets the player's snapshot and frozen characters (death, new character).
function EcholocationRenderer.reset(playerIndex)
    snapshots[playerIndex] = nil
    FrozenEntities.reset(playerIndex)
end

---@return table|nil the player's latest snapshot (DebugOverlay)
function EcholocationRenderer.latest(playerIndex)
    return snapshots[playerIndex]
end

local function drawTiles(snapshot, front, visibility)
    local tiles = snapshot.tiles
    if tiles == nil then
        return
    end
    for i = 1, #tiles do
        local tile = tiles[i]
        if tile.dist > front then
            return -- nearest first: the rest are not reached yet
        end
        tile.sprite:RenderGhostTileColor(tile.x, tile.y, tile.z, 0.82, 0.82, 0.88, visibility)
    end
end

---Live zombies must not show in the live scanned picture: the snapshot shows them frozen instead.
local function hideLiveZombies(player, playerIndex)
    local px, py = player:getX(), player:getY()
    local objects = getCell():getObjectListForLua()
    for i = 0, objects:size() - 1 do
        local object = objects:get(i)
        if instanceof(object, "IsoZombie") then
            local dx, dy = object:getX() - px, object:getY() - py
            if dx * dx + dy * dy <= HIDE_RANGE * HIDE_RANGE then
                object:setAlpha(playerIndex, 0)
                object:setTargetAlpha(playerIndex, 0)
            end
        end
    end
end

local function renderPlayer(playerIndex, now)
    local mode = Darkness.mode(playerIndex)
    if mode == nil then
        return
    end
    local echo = Config.echo
    local front, visibility = 0, 0
    local snapshot = snapshots[playerIndex]
    if snapshot ~= nil then
        front, visibility = Pulse.timeline(snapshot, now, echo.waveSpeed, echo.holdMs, echo.fadeMs)
        if visibility <= 0 then
            snapshots[playerIndex] = nil
        end
    end
    if mode == PlayerOptions.MODE_SHADER then
        guarded("shader", ScanShader.set, playerIndex, front, visibility)
    elseif snapshot ~= nil and visibility > 0 then
        guarded("tile snapshot", drawTiles, snapshot, front, visibility)
    end
    guarded("frozen characters", FrozenEntities.update, playerIndex, front, visibility)
end

---OnPreUIDraw, after Darkness.
function EcholocationRenderer.render()
    local now = getTimestampMs()
    for playerIndex = 0, 3 do
        local player = getSpecificPlayer(playerIndex)
        if player ~= nil and not player:isDead() then
            renderPlayer(playerIndex, now)
        end
    end
end

---OnPlayerUpdate: keeps live zombies hidden in the shader picture while frozen characters are on.
---@param player IsoPlayer
function EcholocationRenderer.update(player)
    local playerIndex = player:getPlayerNum()
    if Darkness.mode(playerIndex) == PlayerOptions.MODE_SHADER and Settings.get("FreezeMovingEntities") then
        guarded("hiding live zombies", hideLiveZombies, player, playerIndex)
    end
end

return EcholocationRenderer
