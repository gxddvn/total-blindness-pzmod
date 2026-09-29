---Draws each blind player's echolocation (spec v3, design D7): the abstract shapes their pulses detected
---(EchoShapes, drawn by EchoPainter) over the world the shader keeps black, in that player's own viewport. Nothing of
---the game's own image is shown and nothing is revealed in a circle: a pulse front grows from where the click was
---made, each shape appears when the front reaches it (a wall only as far as the front has come), and the picture
---stays, then fades. A new pulse sweeps through the previous picture instead of blanking it: inside the new front the
---new shapes show, beyond it the previous ones (Pulse.sweep). Characters stand frozen as they were at the pulse,
---unless the server lets their silhouettes follow them (sandbox FreezeMovingEntities off).
---Nothing is drawn outside a pulse, and the range itself is never drawn: the front's dashed ring fades before it
---stops.
local Config = require("TotalBlindness/Config")
local Log = require("TotalBlindness/Log")
local Settings = require("TotalBlindness/Settings")
local Darkness = require("TotalBlindness/Darkness")
local Pulse = require("TotalBlindness/Pulse")
local Projection = require("TotalBlindness/Projection")
local LinePainter = require("TotalBlindness/LinePainter")
local EchoShapes = require("TotalBlindness/EchoShapes")
local EchoPainter = require("TotalBlindness/EchoPainter")

local EcholocationRenderer = {}

---Numbers from the last frame, for DebugOverlay.
EcholocationRenderer.stats = { shapes = 0, lines = 0, ms = 0 }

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

local MIN_ALPHA = 0.03   -- fainter shapes are not drawn
local RING_TRAIL = 0.5   -- tiles between the front's ring and the fainter one behind it

local current = {}     -- playerIndex -> latest snapshot
local previous = {}    -- playerIndex -> the snapshot before it, while it is still visible
local views = {}       -- playerIndex -> Pulse.sweep result, reused every frame
local projections = {} -- playerIndex -> Projection, reused every frame
local parts = {}       -- visibleParts result, reused
local failedKinds = {} -- shape kind -> true once drawing it failed; the other kinds go on
local failed = false   -- everything stops only when the frame itself fails

---@param snapshot table from EcholocationScan.capture; its shapes are built here, once per pulse
function EcholocationRenderer.show(playerIndex, snapshot)
    snapshot.drawables = EchoShapes.build(snapshot)
    previous[playerIndex] = current[playerIndex]
    current[playerIndex] = snapshot
end

---Forgets the player's snapshots (death, new character).
function EcholocationRenderer.reset(playerIndex)
    current[playerIndex], previous[playerIndex], views[playerIndex] = nil, nil, nil
end

---@return table|nil the player's latest snapshot
function EcholocationRenderer.latest(playerIndex)
    return current[playerIndex]
end

---Where a shape stands, for when the front reaches it and for the sweep.
local function anchor(s)
    local kind = s.kind
    if kind == EchoShapes.FIGURE then
        return s.x, s.y
    elseif kind == EchoShapes.VEHICLE then
        return s.cx, s.cy
    elseif s.x1 ~= nil then
        return (s.x1 + s.x2) / 2, (s.y1 + s.y2) / 2 -- doors and windows
    end
    return s.x + 0.5, s.y + 0.5
end

local RUNS = { [EchoShapes.WALL] = true, [EchoShapes.FENCE] = true }

-- Per-frame state.
local frozen = true
local drawingKind = nil -- the kind being drawn, to know which one failed

---A figure following its living character: drawn where the character is now, if it still lives, is still in the
---world, and is no further from where the pulse found it than the pulse reached (the game reuses zombie objects, so
---one far away may be another zombie by now).
local function drawLive(s, a, detail, reach)
    local object = s.object
    if object == nil or object:isDead() or object:getCurrentSquare() == nil then
        return
    end
    local x, y = object:getX(), object:getY()
    local dx, dy = x - s.x, y - s.y
    if dx * dx + dy * dy <= reach * reach then
        EchoPainter.figureAt(s, a, detail, x, y, object:getZ())
    end
end

---Draws a snapshot's shapes the front has reached (`front` from where it was sent); with `swept`, only those the new
---front has not reached yet, measured from the new pulse's origin.
---@return integer shapes drawn
local function drawSnapshot(snapshot, front, visibility, swept)
    local shapes = snapshot.drawables
    local radius = snapshot.radius
    local ox, oy = snapshot.x, snapshot.y
    local count = 0
    for i = 1, #shapes do
        local s = shapes[i]
        if s.dist > front or LinePainter.remaining() <= 0 then
            break -- nearest first: the rest are not reached yet, or the frame's lines are spent
        end
        local kind = s.kind
        local a = visibility * EchoPainter.strength(s.dist, radius)
        if a >= MIN_ALPHA and not failedKinds[kind] then
            drawingKind = kind
            local detail = EchoPainter.detail(s.dist, radius)
            if RUNS[kind] then
                EchoShapes.visibleParts(s.x1, s.y1, s.x2, s.y2, ox, oy, front, swept, parts)
                if #parts > 0 then
                    EchoPainter.draw(s, a, detail, parts)
                    count = count + 1
                end
            else
                local shown = true
                if swept ~= nil then
                    local x, y = anchor(s)
                    local dx, dy = x - swept.originX, y - swept.originY
                    shown = dx * dx + dy * dy > swept.currentFront * swept.currentFront
                end
                if shown then
                    if kind == EchoShapes.FIGURE and not frozen then
                        drawLive(s, a, detail, radius)
                    else
                        EchoPainter.draw(s, a, detail)
                    end
                    count = count + 1
                end
            end
        end
    end
    drawingKind = nil
    return count
end

-- Exposed for unit tests only.
EcholocationRenderer._drawSnapshot = drawSnapshot

---The new pulse's front: a dashed ring and a fainter one just behind it, gone before the front stops.
local function drawFront(view, snapshot)
    local strength = view.currentRing * view.currentVisibility
    if strength <= 0 or failedKinds.front then
        return
    end
    drawingKind = "front"
    EchoPainter.color(Config.echo.ringColor)
    EchoPainter.front(view.originX, view.originY, snapshot.z, view.currentFront, strength)
    if view.currentFront > RING_TRAIL then
        EchoPainter.front(view.originX, view.originY, snapshot.z, view.currentFront - RING_TRAIL, strength * 0.35)
    end
    drawingKind = nil
end

local function renderPlayer(playerIndex, player, now)
    local latest, older = current[playerIndex], previous[playerIndex]
    local view = Pulse.sweep(latest, older, now, EcholocationRenderer.waveSpeed(), EcholocationRenderer.holdMs(),
        EcholocationRenderer.fadeMs(), Config.echo.ringFadeFrom, views[playerIndex])
    views[playerIndex] = view
    if older ~= nil and view.previousVisibility <= 0 then
        previous[playerIndex], older = nil, nil -- swept over, or gone before the new pulse began
    end
    if latest ~= nil and view.currentVisibility <= 0 then
        current[playerIndex], latest = nil, nil
    end
    if latest == nil then
        previous[playerIndex] = nil -- never outlives the latest picture
        return 0
    end
    local p = projections[playerIndex]
    if p == nil then
        p = {}
        projections[playerIndex] = p
    end
    EchoPainter.begin(Projection.update(p, playerIndex, player:getX(), player:getY(), player:getZ()))
    LinePainter.begin(Config.echo.maxLinesPerFrame)
    LinePainter.clipTo(playerIndex)
    EchoPainter.color(Config.echo.color)
    local count = drawSnapshot(latest, view.currentFront, view.currentVisibility, nil)
    if older ~= nil then
        count = count + drawSnapshot(older, view.previousFront, view.previousVisibility, view)
    end
    drawFront(view, latest)
    EcholocationRenderer.stats.lines = EcholocationRenderer.stats.lines + Config.echo.maxLinesPerFrame
        - LinePainter.remaining()
    return count
end

local function renderAll()
    local now = getTimestampMs()
    local stats = EcholocationRenderer.stats
    stats.shapes, stats.lines = 0, 0
    frozen = Settings.get("FreezeMovingEntities")
    for playerIndex = 0, 3 do
        local player = getSpecificPlayer(playerIndex)
        if player ~= nil and not player:isDead() and Darkness.isActive(playerIndex) then
            stats.shapes = stats.shapes + renderPlayer(playerIndex, player, now)
        else
            current[playerIndex], previous[playerIndex] = nil, nil -- not blind (any more) or gone: nothing stays
        end
    end
    stats.ms = getTimestampMs() - now
end

---OnPreUIDraw, after remembered structure. A failing line call switches LinePainter to its next way of drawing
---lines; a failing kind of shape is logged once and no longer drawn, so one bad shape cannot take the whole echo
---away; anything else switches the echo off, logged once.
function EcholocationRenderer.render()
    if failed then
        return
    end
    local ok, err = pcall(renderAll)
    if ok then
        return
    end
    local mode = LinePainter.modeName()
    if LinePainter.drawFailed() then
        if LinePainter.fallBack() then
            Log.warn("echolocation lines with " .. mode .. " failed (" .. tostring(err) .. "); switching to "
                .. LinePainter.modeName())
        else
            failed = true
            Log.error("echolocation lines failed with every way of drawing them; the echo is switched off: "
                .. tostring(err))
        end
    elseif drawingKind ~= nil then
        failedKinds[drawingKind] = true
        Log.error("echolocation " .. drawingKind .. " shapes failed and are no longer drawn: " .. tostring(err))
    else
        failed = true
        Log.error("echolocation drawing failed and is switched off: " .. tostring(err))
    end
    drawingKind = nil
end

return EcholocationRenderer
