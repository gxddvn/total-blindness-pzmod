---Draws a player's echolocation snapshots (spec v2 §2, §7–10, §66). A pulse front grows from the player,
---stays visible, then fades. A new pulse sweeps through the previous picture instead of blanking it: inside
---the new front the new snapshot shows, beyond it the previous one (Pulse.sweep). Two techniques, chosen per
---player in the mod options (PlayerOptions):
---  * shader: the mod's screen.frag shows the world inside the front as a dark scanned picture with
---    pulse rings (ScanShader). Static geometry is shown live, which is identical to a snapshot. Moving
---    characters (zombies, animals, other players) are hidden from the live picture and shown frozen
---    instead (FrozenEntities).
---  * tiles: the captured sprites are redrawn frozen over the black canvas (IsoSprite:RenderGhostTileColor),
---    and captured vehicles (3D models, not sprites) as scanned footprints (VehicleShape).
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
local Projection = require("TotalBlindness/Projection")
local LinePainter = require("TotalBlindness/LinePainter")
local VehicleShape = require("TotalBlindness/VehicleShape")

local EcholocationRenderer = {}

---Pulse timing (sandbox, spec v2 §69: pulse duration and snapshot visibility).
function EcholocationRenderer.waveSpeed()
    return Settings.get("EchoWaveSpeed")
end

function EcholocationRenderer.holdMs()
    return Settings.get("EchoHoldSeconds") * 1000
end

function EcholocationRenderer.fadeMs()
    return Settings.get("EchoFadeSeconds") * 1000
end

local HIDE_RANGE = 56 -- tiles: live characters this close are hidden; beyond the engine's largest radius (50)

local current = {}  -- playerIndex -> latest snapshot
local previous = {} -- playerIndex -> the snapshot before it, while it is still visible
local views = {}    -- playerIndex -> Pulse.sweep result, reused every frame
local projections = {} -- playerIndex -> Projection, reused every frame (tile snapshots' vehicles)
local SCAN_TINT = { 0.82, 0.82, 0.88 } -- the tile snapshot's colour
local drawn = {}    -- playerIndex -> true while that player's pulses are being drawn
local failed = {}   -- part name -> true after its first error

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
    previous[playerIndex] = current[playerIndex]
    current[playerIndex] = snapshot
    if Settings.get("FreezeMovingEntities") then
        guarded("frozen characters", FrozenEntities.show, playerIndex, snapshot)
    end
end

---Forgets the player's snapshots and frozen characters (death, new character).
function EcholocationRenderer.reset(playerIndex)
    current[playerIndex], previous[playerIndex] = nil, nil
    FrozenEntities.reset(playerIndex)
end

---@return table|nil the player's latest snapshot (DebugOverlay)
function EcholocationRenderer.latest(playerIndex)
    return current[playerIndex]
end

---Whether (x, y) lies beyond the new front, measured from the new pulse's origin: the previous snapshot shows
---only there (if the player moved between pulses, its own distances are from another spot).
local function beyondNewFront(view, x, y)
    local dx, dy = x - view.originX, y - view.originY
    return dx * dx + dy * dy > view.currentFront * view.currentFront
end

---Redraws a snapshot's captured sprites up to `to` from where it was taken; with `sweptView`, only those the
---new front has not reached yet.
local function drawTiles(snapshot, to, visibility, sweptView)
    local tiles = snapshot.tiles
    if tiles == nil or visibility <= 0 then
        return
    end
    for i = 1, #tiles do
        local tile = tiles[i]
        if tile.dist > to then
            return -- nearest first: the rest are not reached yet
        end
        if sweptView == nil or beyondNewFront(sweptView, tile.x + 0.5, tile.y + 0.5) then
            tile.sprite:RenderGhostTileColor(tile.x, tile.y, tile.z, SCAN_TINT[1], SCAN_TINT[2], SCAN_TINT[3], visibility)
        end
    end
end

local function drawVehiclesOf(proj, snapshot, to, visibility, sweptView)
    local vehicles = snapshot and snapshot.vehicles
    if vehicles == nil or visibility <= 0 then
        return
    end
    for i = 1, #vehicles do
        local vehicle = vehicles[i]
        if vehicle.dist <= to and (sweptView == nil or beyondNewFront(sweptView, vehicle.cx, vehicle.cy)) then
            VehicleShape.draw(proj, vehicle, visibility)
        end
    end
end

---Tile snapshots: the vehicles each snapshot caught, in the same sweep as its tiles.
local function drawVehicles(playerIndex, older, latest, view)
    local player = getSpecificPlayer(playerIndex)
    local p = projections[playerIndex]
    if p == nil then
        p = {}
        projections[playerIndex] = p
    end
    local proj = Projection.update(p, playerIndex, player:getX(), player:getY(), player:getZ())
    LinePainter.begin(Config.render.maxDashesPerFrame)
    LinePainter.style(SCAN_TINT[1], SCAN_TINT[2], SCAN_TINT[3], 1, 1)
    drawVehiclesOf(proj, older, view.previousFront, view.previousVisibility, view)
    drawVehiclesOf(proj, latest, view.currentFront, view.currentVisibility, nil)
end

local vehiclesFailed = false

---Like guarded, but a failing line call switches LinePainter to its fallback first (as the other overlays do).
local function tryDrawVehicles(playerIndex, older, latest, view)
    if vehiclesFailed then
        return
    end
    local ok, err = pcall(drawVehicles, playerIndex, older, latest, view)
    if not ok then
        local mode = LinePainter.modeName()
        if LinePainter.drawFailed() and LinePainter.fallBack() then
            Log.warn("snapshot vehicles with " .. mode .. " failed (" .. tostring(err) .. "); switching to "
                .. LinePainter.modeName())
        else
            vehiclesFailed = true
            Log.error("echolocation snapshot vehicles failed and are switched off: " .. tostring(err))
        end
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
    local latest, older = current[playerIndex], previous[playerIndex]
    local view = Pulse.sweep(latest, older, now, EcholocationRenderer.waveSpeed(), EcholocationRenderer.holdMs(),
        EcholocationRenderer.fadeMs(), Config.echo.ringFadeFrom, views[playerIndex])
    views[playerIndex] = view
    if older ~= nil and view.previousVisibility <= 0 then
        previous[playerIndex] = nil -- swept over, or gone before the new pulse began
        older = nil
    end
    if latest ~= nil and view.currentVisibility <= 0 then
        current[playerIndex] = nil
        latest = nil
    end
    if mode == PlayerOptions.MODE_SHADER then
        guarded("shader", ScanShader.set, playerIndex, view.front, view.visibility, view.ring)
    else
        if older ~= nil and view.previousVisibility > 0 then
            guarded("tile snapshot", drawTiles, older, view.previousFront, view.previousVisibility, view)
        end
        if latest ~= nil then
            guarded("tile snapshot", drawTiles, latest, view.currentFront, view.currentVisibility, nil)
        end
        if (latest ~= nil and latest.vehicles ~= nil) or (older ~= nil and older.vehicles ~= nil) then
            tryDrawVehicles(playerIndex, older, latest, view)
        end
    end
    guarded("frozen characters (update)", FrozenEntities.update, playerIndex, view)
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
            current[playerIndex], previous[playerIndex] = nil, nil
            -- Not behind a guard another part may have tripped: nothing may stay on screen.
            local ok, err = pcall(FrozenEntities.clear, playerIndex)
            if not ok then
                Log.error("clearing frozen characters failed: " .. tostring(err))
            end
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
