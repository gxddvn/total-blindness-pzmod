---Draws each blind player's echolocation (spec v3, look G: design D8, D9): the solids of what their pulses detected
---(EchoShapes → EchoSolids, drawn by EchoPainter) over the world the shader keeps black, in that player's own viewport.
---Nothing of the game's own image is shown and nothing is revealed in a circle: a pulse front runs out on the floor
---from where the pulse was sent (the player's click, or a sound they made), only where the wave can go (walls stop
---it); the floor it went over carries dim rows that fade out towards the edge of the range; each solid appears when
---the front reaches it and flashes as it does, then the picture stays and fades. Solids are drawn back to front, so
---nearer ones hide what is behind them. A new pulse sweeps through the pictures before it instead of blanking them:
---inside its front its own picture shows, beyond it the older ones (Pulse.layers), so a small pulse from a door leaves
---the rest of a larger picture standing. Characters stand frozen as they were at the pulse, unless the server lets their
---silhouettes follow them (sandbox FreezeMovingEntities off); one heard after the pulse shows where it was heard
---instead (HeardFigures, SoundRenderer).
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
local EchoFloor = require("TotalBlindness/EchoFloor")
local EcholocationScan = require("TotalBlindness/EcholocationScan")
local HeardFigures = require("TotalBlindness/HeardFigures")

local EcholocationRenderer = {}

---Numbers from the last frame, for DebugOverlay: pulses shown, solids drawn, lines and quads spent, milliseconds.
EcholocationRenderer.stats = { pulses = 0, solids = 0, draws = 0, ms = 0 }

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
local MIN_FLOOR = 0.01 -- nor fainter floor
local FLASH_TAIL = 6   -- a flash is over after this many flashMs
local HARD_CAP = 1.5   -- the frame's hard limit, over the planned budget: a safety net, never what decides
local NEAR = 3         -- tiles: how far from a character something can stand and still cover it on screen
local REDRAW = 1500    -- lines and quads for drawing again what stands in front of the player (redrawInFront)

local stacks = {}      -- playerIndex -> the pulses still shown, newest first
local views = {}       -- playerIndex -> Pulse.layers views, reused every frame
local projections = {} -- playerIndex -> Projection, reused every frame
local failedKinds = {} -- solid kind -> true once drawing it failed; the other kinds go on
local failed = false   -- everything stops only when the frame itself fails
local drawnAt = {}     -- playerIndex -> the time their pulses were last drawn whole: only then are they drawn again

-- A snapshot's shapes and solids, with their costs by distance, so each frame can plan how far it may go (plan).
local function build(snapshot)
    snapshot.drawables = EchoShapes.build(snapshot)
    snapshot.solids = EchoSolids.build(snapshot.drawables, snapshot.x, snapshot.y)
    snapshot.costs = EchoSolids.costTable(snapshot.solids)
end

---@param snapshot table from EcholocationScan.capture; its shapes and solids are built here, once per pulse. Beyond
---  Config.echo.keptPulses the oldest goes, the oldest `background` one first (a running engine's steady pulses, design
---  D15), so they never push out a click's picture or a zombie's.
function EcholocationRenderer.show(playerIndex, snapshot)
    build(snapshot)
    snapshot.floor = snapshot.floor or {}
    local stack = stacks[playerIndex]
    if stack == nil then
        stack = {}
        stacks[playerIndex] = stack
    end
    if stack[1] ~= nil then
        stack[1].supersededAt = snapshot.time
    end
    table.insert(stack, 1, snapshot)
    while #stack > Config.echo.keptPulses do
        local drop = #stack
        for i = #stack, 2, -1 do
            if stack[i].background then
                drop = i
                break
            end
        end
        table.remove(stack, drop)
    end
end

---Leaves `vehicle` out of the player's pulses still shown: the car they just got into goes with them (design D15), so
---no picture of it stays where it stood.
function EcholocationRenderer.forgetVehicle(playerIndex, vehicle)
    local stack = stacks[playerIndex]
    if stack == nil then
        return
    end
    for i = 1, #stack do
        local snapshot = stack[i]
        local vehicles = snapshot.vehicles or {}
        local kept = {}
        for j = 1, #vehicles do
            if vehicles[j].vehicle ~= vehicle then
                kept[#kept + 1] = vehicles[j]
            end
        end
        if #kept < #vehicles then
            snapshot.vehicles = kept
            build(snapshot)
        end
    end
end

---Tests only: the player's pulses still shown, newest first.
function EcholocationRenderer._stack(playerIndex)
    return stacks[playerIndex]
end

---Forgets the player's pulses (death, new character).
function EcholocationRenderer.reset(playerIndex)
    stacks[playerIndex], views[playerIndex], drawnAt[playerIndex] = nil, nil, nil
end

---@return table|nil the player's latest snapshot
function EcholocationRenderer.latest(playerIndex)
    local stack = stacks[playerIndex]
    return stack and stack[1]
end

---Whether a pulse the player still sees caught `object` later than `since` (ms): then that pulse's silhouette of it is
---the newer news, and one from hearing it before is not drawn. Silhouettes that follow their characters (sandbox
---FreezeMovingEntities off) are always the newer.
function EcholocationRenderer.shows(playerIndex, object, since)
    local stack = stacks[playerIndex]
    if stack == nil then
        return false
    end
    local following = not Settings.get("FreezeMovingEntities")
    for i = 1, #stack do
        local snapshot = stack[i]
        if snapshot.objects ~= nil and snapshot.objects[object] and (following or snapshot.time > since) then
            return true
        end
    end
    return false
end

local anchor = EchoSolids.anchor -- where a solid stands, for the sweep

-- Per-frame state.
local frozen = true
local frameNow = 0      -- this frame's time, for drawing again in front of the player
local redrawFailed = false
-- While drawing again in front of the player: only solids nearer the camera than this depth, near (nearX, nearY).
local inFrontOf, nearX, nearY = nil, 0, 0
local drawingKind = nil -- the kind being drawn, to know which one failed
local drawingPlayer = 0
local drawingFloor = 0  -- the floor of the player drawn for: a pulse on another floor is not drawn (nor what moved there)
local reachedSet = nil  -- the drawn pulse's reached squares, for its front
-- The newer pulses over the one being drawn: their origins and fronts. Inside them, the newer pictures show.
local occluders = 0
local occluderX, occluderY, occluderFront = {}, {}, {}

local function hidden(x, y)
    for j = 1, occluders do
        local dx, dy = x - occluderX[j], y - occluderY[j]
        local front = occluderFront[j]
        if dx * dx + dy * dy <= front * front then
            return true
        end
    end
    return false
end

local function wasReached(x, y)
    return reachedSet[EcholocationScan.reachedKey(x, y)] == true and (occluders == 0 or not hidden(x + 0.5, y + 0.5))
end

local function onFloor(snapshot)
    return Projection.floorOf(snapshot.z) == drawingFloor
end

-- The newer pulses of the same floor over pulse i of the stack: their fronts hide it inside them.
local function setOccluders(stack, layers, i)
    occluders = 0
    for j = 1, i - 1 do
        if onFloor(stack[j]) then
            occluders = occluders + 1
            occluderX[occluders], occluderY[occluders], occluderFront[occluders] = stack[j].x, stack[j].y,
                layers[j].front
        end
    end
end

---A figure following its living character: drawn where the character is now, if it still lives, is still in the
---world, on the player's floor, and is no further from where the pulse found it than the pulse reached (the game
---reuses zombie objects, so one far away may be another zombie by now).
local function drawLive(shape, a, flash, detail, reach)
    local object = shape.object
    if object == nil or object:isDead() or object:getCurrentSquare() == nil
        or Projection.floorOf(object:getZ()) ~= drawingFloor then
        return
    end
    local x, y = object:getX(), object:getY()
    local dx, dy = x - shape.x, y - shape.y
    if dx * dx + dy * dy <= reach * reach then
        EchoPainter.figureAt(shape, a, flash, detail, x, y, object:getZ())
    end
end

---Draws a snapshot's solids the front has reached (`front` from where it was sent) up to `reach` (the frame's plan),
---back to front, except where a newer pulse's front has come (occluders).
---@return integer solids drawn
local function drawSnapshot(snapshot, front, visibility, now, reach)
    local solids = snapshot.solids
    local radius = snapshot.radius
    reach = math.min(front, reach or math.huge)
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
            if shown and inFrontOf ~= nil then
                local x, y = anchor(s)
                shown = s.depth > inFrontOf and math.abs(x - nearX) < NEAR and math.abs(y - nearY) < NEAR
            end
            if shown and occluders > 0 then
                local x, y = anchor(s)
                shown = not hidden(x, y)
            end
            if shown and frozen and s.kind == EchoSolids.FIGURE then
                local object = s.shape.object
                local superseded = snapshot.superseded
                if superseded ~= nil and superseded[object] then
                    shown = false
                elseif object ~= nil and HeardFigures.heardSince(drawingPlayer, object, snapshot.time) then
                    -- Heard since the pulse: it shows where it was heard, and never again here, even once that fades.
                    if superseded == nil then
                        superseded = {}
                        snapshot.superseded = superseded
                    end
                    superseded[object] = true
                    shown = false
                end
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

---Draws the floor the front has gone over: each quad once the front has passed all of it, dimmer than what stands on
---it, fading towards the edge of the range, flashing as the wave arrives. At most `count` quads, the nearest (the
---frame's plan).
local function drawFloor(snapshot, front, visibility, now, count)
    local runs = snapshot.floor
    if runs == nil or failedKinds.floor or not LinePainter.quadsEnabled() then
        return
    end
    local echo = Config.echo
    local radius = snapshot.radius
    local elapsed = now - snapshot.time
    local speed = math.max(EcholocationRenderer.waveSpeed(), 0.001)
    local settle = echo.flashMs
    local base = echo.floorAlpha * visibility
    drawingKind = "floor"
    for i = 1, math.min(count or #runs, #runs) do
        local run = runs[i]
        if LinePainter.remaining() <= 0 or run.far > front then
            break -- runs come nearest first: the rest are beyond the front
        end
        local dist = (run.near + run.far) / 2
        local a = base * EchoPainter.strength(dist, radius)
            * EchoFloor.edgeFade(dist, radius, echo.floorFadeFrom, echo.floorFadeTo)
        local since = elapsed - dist / speed * 1000
        if since >= 0 and since < FLASH_TAIL * settle then
            a = a * (1 + echo.floorFlash * math.exp(-since / settle))
        end
        if a >= MIN_FLOOR and (occluders == 0 or not hidden((run.x1 + run.x2) / 2, run.y + 0.5)) then
            EchoPainter.floor(run.x1, run.x2, run.y, run.z, a)
        end
    end
    drawingKind = nil
end

---A pulse's front: a ring with two fainter ripples behind it, only where the wave went, gone before it stops.
local function drawFront(snapshot, view)
    local strength = view.ring * view.visibility
    if strength <= 0 or failedKinds.front then
        return
    end
    drawingKind = "front"
    reachedSet = snapshot.reached
    EchoPainter.front(snapshot.x, snapshot.y, snapshot.z, view.front, strength,
        reachedSet ~= nil and wasReached or nil)
    reachedSet = nil
    drawingKind = nil
end

---Plans the frame for the pulses still shown (newest first, Pulse.layers views): what each may draw within the frame's
---budget, so drawing never runs out midway; drawn back to front, a frame that did would lose the solids nearest the
---camera. The newest pulse comes first: its ring, then its solids up to its front, then the older ones'; the floors
---take what is left, the newest pulse's nearest quads first. Costs are upper bounds (what a newer front covers costs
---nothing), and the hard limit above the budget is only a safety net.
local function plan(stack, layers, kept)
    local spare = Config.echo.maxDrawsPerFrame
    for i = 1, kept do
        local view = layers[i]
        local ring = view.ring * view.visibility > 0 and EchoPainter.frontCost(view.front) or 0
        view.ringOn = ring > 0 and ring <= spare
        if view.ringOn then
            spare = spare - ring
        end
        local reach, spent = EchoSolids.reachIn(stack[i].costs, spare, view.front)
        view.reach = reach
        spare = spare - spent
    end
    for i = 1, kept do
        local view = layers[i]
        local count = math.min(EchoFloor.countWithin(stack[i].floor, view.front), spare)
        view.floorCount = count
        spare = spare - count
    end
end

-- Exposed for unit tests only: newer is a list of { x, y, front } over the snapshot.
local function withNewer(newer, draw, ...)
    occluders = newer and #newer or 0
    for j = 1, occluders do
        occluderX[j], occluderY[j], occluderFront[j] = newer[j].x, newer[j].y, newer[j].front
    end
    local result = draw(...)
    occluders = 0
    return result
end

function EcholocationRenderer._drawSnapshot(snapshot, front, visibility, newer, now)
    return withNewer(newer, drawSnapshot, snapshot, front, visibility, now)
end

function EcholocationRenderer._drawFloor(snapshot, front, visibility, newer, now)
    return withNewer(newer, drawFloor, snapshot, front, visibility, now)
end

EcholocationRenderer._plan = plan

---Pulses covered by newer ones or faded out go; the rest keep their order (newest first), and so do their views.
local function dropGone(stack, layers)
    local kept = 0
    for i = 1, #stack do
        if not layers[i].gone then
            kept = kept + 1
            stack[kept] = stack[i]
            layers[kept], layers[i] = layers[i], layers[kept]
        end
    end
    for i = #stack, kept + 1, -1 do
        stack[i] = nil
    end
    return kept
end

local function renderPlayer(playerIndex, player, now)
    local stack = stacks[playerIndex]
    if stack == nil then
        return 0
    end
    local layers = Pulse.layers(stack, now, EcholocationRenderer.waveSpeed(), EcholocationRenderer.holdMs(),
        EcholocationRenderer.fadeMs(), Config.echo.ringFadeFrom, Config.echo.coverSlack, views[playerIndex])
    views[playerIndex] = layers
    local kept = dropGone(stack, layers)
    if kept == 0 then
        stacks[playerIndex] = nil
        return 0
    end
    plan(stack, layers, kept)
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
    drawingPlayer, drawingFloor = playerIndex, Projection.floorOf(player:getZ())
    local count = 0
    -- Floors first, the fronts' rings on them, then what stands there; the oldest pulse first, each only where no newer
    -- front has come. Each pulse's walls are cut as they were from where its player stood. Only the pulses of the
    -- player's floor: one sent upstairs, drawn where it is, would lie over this floor's picture.
    for pass = 1, 3 do
        for i = kept, 1, -1 do
            local snapshot, view = stack[i], layers[i]
            if onFloor(snapshot) then
                setOccluders(stack, layers, i)
                EchoPainter.begin(p, snapshot.viewX or snapshot.x, snapshot.viewY or snapshot.y, EchoPainter.LIVE)
                if pass == 1 then
                    drawFloor(snapshot, view.front, view.visibility, now, view.floorCount)
                elseif pass == 2 then
                    if view.ringOn then
                        drawFront(snapshot, view)
                    end
                else
                    count = count + drawSnapshot(snapshot, view.front, view.visibility, now, view.reach)
                end
            end
        end
    end
    occluders = 0
    drawnAt[playerIndex] = now
    local stats = EcholocationRenderer.stats
    stats.pulses = stats.pulses + kept
    stats.draws = stats.draws + budget - LinePainter.remaining()
    return count
end

local function renderAll()
    local now = getTimestampMs()
    frameNow = now
    local stats = EcholocationRenderer.stats
    stats.pulses, stats.solids, stats.draws = 0, 0, 0
    frozen = Settings.get("FreezeMovingEntities")
    for playerIndex = 0, 3 do
        local player = getSpecificPlayer(playerIndex)
        if player ~= nil and not player:isDead() and Darkness.isActive(playerIndex) then
            stats.solids = stats.solids + renderPlayer(playerIndex, player, now)
        else
            stacks[playerIndex] = nil -- not blind (any more) or gone: nothing stays
        end
    end
    stats.ms = getTimestampMs() - now
end

local function redraw(playerIndex, player, stack, layers, p, depth, left, top, right, bottom)
    LinePainter.begin(REDRAW)
    LinePainter.clip(left, top, right - left, bottom - top)
    EchoPainter.leaveRoomForText(player, p)
    -- Drawn once already under the figure: a second glow there would be brighter than elsewhere.
    EchoPainter.setGlow(false)
    drawingPlayer, drawingFloor = playerIndex, Projection.floorOf(player:getZ())
    inFrontOf, nearX, nearY = depth, player:getX(), player:getY()
    for i = #stack, 1, -1 do
        local snapshot, view = stack[i], layers[i]
        if onFloor(snapshot) then
            setOccluders(stack, layers, i)
            EchoPainter.begin(p, snapshot.viewX or snapshot.x, snapshot.viewY or snapshot.y, EchoPainter.LIVE)
            drawSnapshot(snapshot, view.front, view.visibility, frameNow, view.reach)
        end
    end
end

---Draws again, over the player's own figure, the solids of this frame's pulses that stand in front of them near them
---(design D10), only inside the rectangle (left, top, right, bottom) the figure was drawn in: a table in front of the
---player covers their legs, while what stands behind them stays behind. `depth` is the player's, as EchoSolids
---counts it (level * 1000 + x + y). A failure switches only this off, logged once.
function EcholocationRenderer.redrawInFront(playerIndex, player, depth, left, top, right, bottom)
    local stack, layers, p = stacks[playerIndex], views[playerIndex], projections[playerIndex]
    if failed or redrawFailed or stack == nil or layers == nil or p == nil or drawnAt[playerIndex] ~= frameNow then
        return -- nothing of theirs was drawn whole this frame: nothing to draw again
    end
    local ok, err = pcall(redraw, playerIndex, player, stack, layers, p, depth, left, top, right, bottom)
    inFrontOf, occluders, drawingKind = nil, 0, nil
    EchoPainter.setGlow(true)
    if not ok then
        redrawFailed = true
        Log.error("drawing pulses again in front of the player failed and is switched off: " .. tostring(err))
    end
end

---In WorldLayer, after remembered structure. A failing game call switches LinePainter to its next way of drawing
---(quads off, or the next way of drawing lines); a failing kind of solid is logged once and no longer drawn, so one
---bad solid cannot take the whole echo away; anything else switches the echo off, logged once.
function EcholocationRenderer.render()
    if failed then
        return
    end
    local ok, err = pcall(renderAll)
    occluders = 0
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
