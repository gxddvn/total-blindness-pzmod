---Draws a player's latest echolocation snapshot (spec v2 §2, §7–10). A pulse front grows from the player,
---stays visible, then fades. Two techniques, chosen per player in the mod options (PlayerOptions):
---  * shader: the mod's screen.frag shows the world inside the front as a dark scanned picture with
---    pulse rings (ScanShader). Static geometry is shown live, which is identical to a snapshot. Moving
---    characters (zombies, animals, other players) are hidden from the live picture and shown frozen
---    instead (FrozenEntities).
---  * tiles: the captured sprites are redrawn frozen over the black canvas (IsoSprite:RenderGhostTileColor).
---Nothing is drawn outside a pulse, and the range itself is never drawn.
local Config = require("TotalBlindness/Config")
local Log = require("TotalBlindness/Log")
local Settings = require("TotalBlindness/Settings")
local Darkness = require("TotalBlindness/Darkness")
local PlayerOptions = require("TotalBlindness/PlayerOptions")
local ScanShader = require("TotalBlindness/ScanShader")
local FrozenEntities = require("TotalBlindness/FrozenEntities")
local GeometryScanner = require("TotalBlindness/GeometryScanner")
local Pulse = require("TotalBlindness/Pulse")

local EcholocationRenderer = {}

local HIDE_RANGE = 56 -- tiles: live characters this close are hidden; beyond the engine's largest radius (50)

local snapshots = {} -- playerIndex -> latest snapshot
local drawn = {}     -- playerIndex -> true while that player's pulses are being drawn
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

---Live characters must not show in the live scanned picture: the snapshot shows them frozen instead.
---The engine sets each character's alpha for each player from line of sight during that player's update
---(IsoPlayer.updateLOS, after OnPlayerUpdate), and a character whose alpha is 0 is not rendered. OnTick
---comes after the world update and before rendering, so alpha set there holds for the frame. When hiding
---stops, the engine's own line of sight brings the characters back (docs/game-api.md §8).
local function hideLiveCharacters(player, playerIndex)
    local px, py = player:getX(), player:getY()
    local objects = getCell():getObjectListForLua()
    for i = 0, objects:size() - 1 do
        local object = objects:get(i)
        if object ~= player and GeometryScanner.characterKind(object) ~= nil then
            local dx, dy = object:getX() - px, object:getY() - py
            if dx * dx + dy * dy <= HIDE_RANGE * HIDE_RANGE then
                object:setAlpha(playerIndex, 0)
                object:setTargetAlpha(playerIndex, 0)
            end
        end
    end
end

local function renderPlayer(playerIndex, mode, now)
    local echo = Config.echo
    local front, visibility, ring = 0, 0, 0
    local snapshot = snapshots[playerIndex]
    if snapshot ~= nil then
        front, visibility, ring = Pulse.timeline(snapshot, now, echo.waveSpeed, echo.holdMs, echo.fadeMs,
            echo.ringFadeFrom)
        if visibility <= 0 then
            snapshots[playerIndex] = nil
        end
    end
    if mode == PlayerOptions.MODE_SHADER then
        guarded("shader", ScanShader.set, playerIndex, front, visibility, ring)
    elseif snapshot ~= nil and visibility > 0 then
        guarded("tile snapshot", drawTiles, snapshot, front, visibility)
    end
    guarded("frozen characters", FrozenEntities.update, playerIndex, front, visibility)
end

---OnPreUIDraw, after Darkness. When a player stops being drawn (blindness ended, left the game), their
---frozen characters are hidden at once, so none stays on screen.
function EcholocationRenderer.render()
    local now = getTimestampMs()
    for playerIndex = 0, 3 do
        local player = getSpecificPlayer(playerIndex)
        local mode = Darkness.mode(playerIndex)
        if player ~= nil and not player:isDead() and mode ~= nil then
            drawn[playerIndex] = true
            renderPlayer(playerIndex, mode, now)
        elseif drawn[playerIndex] then
            drawn[playerIndex] = nil
            snapshots[playerIndex] = nil
            guarded("frozen characters", FrozenEntities.clear, playerIndex)
        end
    end
end

---OnTick: keeps live characters hidden in each blind player's shader picture while frozen characters are on.
function EcholocationRenderer.onTick()
    if not Settings.get("FreezeMovingEntities") then
        return
    end
    for playerIndex = 0, 3 do
        local player = getSpecificPlayer(playerIndex)
        if player ~= nil and Darkness.mode(playerIndex) == PlayerOptions.MODE_SHADER then
            guarded("hiding live characters", hideLiveCharacters, player, playerIndex)
        end
    end
end

return EcholocationRenderer
