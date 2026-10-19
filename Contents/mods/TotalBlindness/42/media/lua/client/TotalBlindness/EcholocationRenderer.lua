---Draws each blind player's echolocation (spec v3, look G: design D8): the solids of what their pulses detected
---(EchoShapes → EchoSolids, drawn by EchoPainter) over the world the shader keeps black, in that player's own viewport.
---Nothing of the game's own image is shown and nothing is revealed in a circle: a pulse front runs out on the floor
---from where the click was made, only where the wave can go (walls stop it); each solid appears when the front reaches
---it and flashes as it does, then the picture stays and fades. Solids are drawn back to front, so nearer ones hide what
---is behind them. A new pulse sweeps through the previous picture instead of blanking it: inside the new front the new
---picture shows, beyond it the previous one (Pulse.sweep). Characters stand frozen as they were at the pulse, unless
---the server lets their silhouettes follow them (sandbox FreezeMovingEntities off).
---Nothing is drawn outside a pulse, and the range itself is never drawn: the front's rings fade before it stops.
local Config = require("TotalBlindness/Config")
local Log = require("TotalBlindness/Log")
local Settings = require("TotalBlindness/Settings")
local Darkness = require("TotalBlindness/Darkness")
local Pulse = require("TotalBlindness/Pulse")
local Projection = require("TotalBlindness/Projection")
local LinePainter = require("TotalBlindness/LinePainter")
local EchoShapes = require("TotalBlindness/EchoShapes")
local EchoSolids = require("TotalBlindness/EchoSolids")
local EchoPainter = require("TotalBlindness/EchoPainter")
local EcholocationScan = require("TotalBlindness/EcholocationScan")

local EcholocationRenderer = {}

---Numbers from the last frame, for DebugOverlay: solids drawn, lines and quads spent, milliseconds.
EcholocationRenderer.stats = { solids = 0, draws = 0, ms = 0 }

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

local MIN_ALPHA = 0.03 -- fainter solids are not drawn
local HARD_CAP = 1.5   -- the frame's hard limit, over the planned budget: a safety net, never what decides

local current = {}     -- playerIndex -> latest snapshot
local previous = {}    -- playerIndex -> the snapshot before it, while it is still visible
local views = {}       -- playerIndex -> Pulse.sweep result, reused every frame
local projections = {} -- playerIndex -> Projection, reused every frame
local failedKinds = {} -- solid kind -> true once drawing it failed; the other kinds go on
local failed = false   -- everything stops only when the frame itself fails

---@param snapshot table from EcholocationScan.capture; its shapes and solids are built here, once per pulse, and
---  how far its solids may be drawn: the nearest that fit the frame's budget beside the front's ring. Drawn back to
---  front, a frame must never run out midway, or the solids nearest the camera would be the ones missing.
function EcholocationRenderer.show(playerIndex, snapshot)
    snapshot.drawables = EchoShapes.build(snapshot)
    snapshot.solids = EchoSolids.build(snapshot.drawables, snapshot.x, snapshot.y)
    snapshot.reach = EchoSolids.reach(snapshot.solids,
        Config.echo.maxDrawsPerFrame - EchoPainter.frontCost(snapshot.radius))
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

---Where a solid stands, for the sweep.
local function anchor(s)
    local kind = s.kind
    if kind == EchoSolids.PRISM then
        return s.cx, s.cy
    elseif kind == EchoSolids.FIGURE then
        return s.shape.x, s.shape.y
    elseif kind == EchoSolids.GLASS then
        return (s.ax + s.bx) / 2, (s.ay + s.by) / 2
    end
    return s.x, s.y
end

-- Per-frame state.
local frozen = true
local drawingKind = nil -- the kind being drawn, to know which one failed
local reachedSet = nil  -- the latest snapshot's reached squares, for the front

local function wasReached(x, y)
    return reachedSet[EcholocationScan.reachedKey(x, y)] == true
end

---A figure following its living character: drawn where the character is now, if it still lives, is still in the
---world, and is no further from where the pulse found it than the pulse reached (the game reuses zombie objects, so
---one far away may be another zombie by now).
local function drawLive(shape, a, flash, detail, reach)
    local object = shape.object
    if object == nil or object:isDead() or object:getCurrentSquare() == nil then
        return
    end
    local x, y = object:getX(), object:getY()
    local dx, dy = x - shape.x, y - shape.y
    if dx * dx + dy * dy <= reach * reach then
        EchoPainter.figureAt(shape, a, flash, detail, x, y, object:getZ())
    end
end

---Draws a snapshot's solids the front has reached (`front` from where it was sent), back to front; with `swept`, only
---those the new front has not reached yet, measured from the new pulse's origin.
---@return integer solids drawn
local function drawSnapshot(snapshot, front, visibility, swept, now)
    local solids = snapshot.solids
    local radius = snapshot.radius
    local reach = math.min(front, snapshot.reach or math.huge)
    local elapsed = now - snapshot.time
    local speed = math.max(EcholocationRenderer.waveSpeed(), 0.001)
    local settle = Config.echo.flashMs
    local count = 0
    for i = 1, #solids do
        if LinePainter.remaining() <= 0 then
            break -- the frame's lines and quads are spent
        end
        local s = solids[i]
        local dist = s.dist
        if dist <= reach and not failedKinds[s.from] then
            local a = visibility * EchoPainter.strength(dist, radius)
            local shown = a >= MIN_ALPHA
            if shown and swept ~= nil then
                local x, y = anchor(s)
                local dx, dy = x - swept.originX, y - swept.originY
                shown = dx * dx + dy * dy > swept.currentFront * swept.currentFront
            end
            if shown then
                drawingKind = s.from
                local hit = dist / speed * 1000
                local flash = elapsed >= hit and math.exp(-(elapsed - hit) / settle) or 0
                local detail = EchoPainter.detail(dist, radius)
                if s.kind == EchoSolids.FIGURE and not frozen then
                    drawLive(s.shape, a, flash, detail, radius)
                else
                    EchoPainter.solid(s, a, flash, detail)
                end
                count = count + 1
            end
        end
    end
    drawingKind = nil
    return count
end

-- Exposed for unit tests only.
EcholocationRenderer._drawSnapshot = drawSnapshot

---The new pulse's front: a ring with two fainter ripples behind it, only where the wave went, gone before it stops.
local function drawFront(view, snapshot)
    local strength = view.currentRing * view.currentVisibility
    if strength <= 0 or failedKinds.front then
        return
    end
    drawingKind = "front"
    reachedSet = snapshot.reached
    EchoPainter.front(view.originX, view.originY, snapshot.z, view.currentFront, strength,
        reachedSet ~= nil and wasReached or nil)
    reachedSet = nil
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
    Projection.update(p, playerIndex, player:getX(), player:getY(), player:getZ())
    local budget = math.floor(Config.echo.maxDrawsPerFrame * HARD_CAP)
    LinePainter.begin(budget)
    LinePainter.clipTo(playerIndex)
    EchoPainter.leaveRoomForText(player, p)
    EchoPainter.begin(p, latest.x, latest.y, EchoPainter.LIVE)
    drawFront(view, latest) -- on the floor, under every solid
    local count = 0
    if older ~= nil then
        EchoPainter.begin(p, older.x, older.y, EchoPainter.LIVE) -- its walls are cut as they were from its origin
        count = drawSnapshot(older, view.previousFront, view.previousVisibility, view, now)
        EchoPainter.begin(p, latest.x, latest.y, EchoPainter.LIVE)
    end
    count = count + drawSnapshot(latest, view.currentFront, view.currentVisibility, nil, now)
    EcholocationRenderer.stats.draws = EcholocationRenderer.stats.draws + budget - LinePainter.remaining()
    return count
end

local function renderAll()
    local now = getTimestampMs()
    local stats = EcholocationRenderer.stats
    stats.solids, stats.draws = 0, 0
    frozen = Settings.get("FreezeMovingEntities")
    for playerIndex = 0, 3 do
        local player = getSpecificPlayer(playerIndex)
        if player ~= nil and not player:isDead() and Darkness.isActive(playerIndex) then
            stats.solids = stats.solids + renderPlayer(playerIndex, player, now)
        else
            current[playerIndex], previous[playerIndex] = nil, nil -- not blind (any more) or gone: nothing stays
        end
    end
    stats.ms = getTimestampMs() - now
end

---OnPreUIDraw, after remembered structure. A failing game call switches LinePainter to its next way of drawing
---(quads off, or the next way of drawing lines); a failing kind of solid is logged once and no longer drawn, so one
---bad solid cannot take the whole echo away; anything else switches the echo off, logged once.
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
            Log.warn("echolocation drawing with " .. mode .. " failed (" .. tostring(err) .. "); switching to "
                .. LinePainter.modeName())
        else
            failed = true
            Log.error("echolocation drawing failed with every way of drawing; the echo is switched off: "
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
