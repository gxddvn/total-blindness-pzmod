---Draws heard sounds (Hearing, SoundClassifier) over the darkness in OnPreUIDraw, before the UI
---(spec v2 §22–27, §62; spec v3), each player's in their own viewport:
---  * unknown: a pulsing indicator where the sound seemed to come from: a small beating centre and dashed
---    rings that leave it one after another. Louder sounds send more rings and stay longer.
---  * partial: the same indicator with a small sign of the kind of source (Config.hearing.showSourceHints).
---  * recognized: the source in echolocation's language (look G: EchoSolids drawn by EchoPainter), frozen as it was
---    when heard: a vehicle, a doorway, a window, a barricade's planks, a piece of furniture; with one faint ring, so it
---    still reads as a sound. Its solids are built once per sound. A character (a zombie, an animal, a person) is its
---    silhouette in its pose where it was last heard, and stays while it keeps being heard (HeardFigures, design D9),
---    unless a pulse caught it later (EcholocationRenderer.shows).
---Nothing else of the world is drawn here.
local Config = require("TotalBlindness/Config")
local Log = require("TotalBlindness/Log")
local EchoEvent = require("TotalBlindness/EchoEvent")
local EchoStore = require("TotalBlindness/EchoStore")
local SoundClassifier = require("TotalBlindness/SoundClassifier")
local Projection = require("TotalBlindness/Projection")
local LinePainter = require("TotalBlindness/LinePainter")
local EchoSolids = require("TotalBlindness/EchoSolids")
local EchoPainter = require("TotalBlindness/EchoPainter")
local EchoShapes = require("TotalBlindness/EchoShapes")
local HeardFigures = require("TotalBlindness/HeardFigures")
local EcholocationRenderer = require("TotalBlindness/EcholocationRenderer")
local Darkness = require("TotalBlindness/Darkness")

local SoundRenderer = {}

---Numbers from the last frame, for DebugOverlay.
SoundRenderer.stats = { markers = 0, dashes = 0, recognized = 0, partial = 0, unknown = 0, figures = 0 }

local projections = {} -- playerIndex -> Projection, reused every frame
local failed = false
local failedKinds = {} -- shape kind -> true once drawing a recognized source of it failed: shown as partial instead
local drawingKind = nil

local TWO_PI = 2 * math.pi
local RING_POINTS = 12
local SHAPE_DETAIL = 3 -- recognized sources are drawn as finely as a pulse's middle distance

-- Per-frame drawing state.
local proj, now, drawingPlayer
local drawingFloor = 0 -- the floor of the player drawn for: what was heard on another one is not drawn

local function dashedLine(ax, ay, bx, by)
    local style = Config.render
    LinePainter.dashed(ax, ay, bx, by, style.dash, style.gap)
end

local solidLine = LinePainter.line
local setAlpha = LinePainter.alpha

local function worldLine(x1, y1, z1, x2, y2, z2)
    local ax, ay = Projection.toScreen(proj, x1, y1, z1)
    local bx, by = Projection.toScreen(proj, x2, y2, z2)
    dashedLine(ax, ay, bx, by)
end

---A circle in the floor plane (an ellipse on screen), dashed or solid.
local function ring(cx, cy, z, radius, solid)
    local line = solid and solidLine or dashedLine
    local px, py
    for i = 0, RING_POINTS do
        local angle = i / RING_POINTS * TWO_PI
        local sx, sy = Projection.toScreen(proj, cx + math.cos(angle) * radius, cy + math.sin(angle) * radius, z)
        if px ~= nil then
            line(px, py, sx, sy)
        end
        px, py = sx, sy
    end
end

---The pulsing indicator: a beating centre and `rings` rings leaving it one after another.
---@param age number 0..1 of the sound's duration
---@param strength number 0..1 overall opacity
local function indicator(cx, cy, z, event, rings, age, strength)
    local elapsed = age * event.duration / 1000
    local beat = 0.5 + 0.5 * math.sin(elapsed * TWO_PI * 2)
    setAlpha(strength * (0.55 + 0.45 * beat))
    ring(cx, cy, z, 0.08 + 0.06 * beat, true)
    local maxRadius = event.radius * 2
    for k = 0, rings - 1 do
        local start = k / (rings + 1) * 0.6
        local progress = (age - start) / 0.55
        if progress >= 0 and progress <= 1 then
            setAlpha(strength * (1 - progress))
            ring(cx, cy, z, 0.15 + progress * maxRadius, false)
        end
    end
end

---A partially recognized sound's sign of its kind: upright for characters, a small box for vehicles, a
---small square for machines and other objects, a wall-like bar for doors, windows and barricades.
local function sign(event, strength)
    local x, y, z, category = event.x, event.y, event.z, event.category
    setAlpha(strength)
    if SoundClassifier.shownAs(category) == SoundClassifier.FIGURE then
        worldLine(x, y, z, x, y, z + (category == SoundClassifier.ANIMAL and 0.3 or 0.6))
    elseif category == SoundClassifier.VEHICLE then
        worldLine(x - 0.45, y - 0.22, z, x + 0.45, y - 0.22, z)
        worldLine(x + 0.45, y - 0.22, z, x + 0.45, y + 0.22, z)
        worldLine(x + 0.45, y + 0.22, z, x - 0.45, y + 0.22, z)
        worldLine(x - 0.45, y + 0.22, z, x - 0.45, y - 0.22, z)
    elseif category == SoundClassifier.MACHINE or category == SoundClassifier.OBJECT then
        worldLine(x - 0.15, y - 0.15, z + 0.3, x + 0.15, y - 0.15, z + 0.3)
        worldLine(x + 0.15, y - 0.15, z + 0.3, x + 0.15, y + 0.15, z + 0.3)
        worldLine(x + 0.15, y + 0.15, z + 0.3, x - 0.15, y + 0.15, z + 0.3)
        worldLine(x - 0.15, y + 0.15, z + 0.3, x - 0.15, y - 0.15, z + 0.3)
    else
        worldLine(x - 0.35, y, z + 0.4, x + 0.35, y, z + 0.4)
    end
end

local function drawSound(event)
    if event.kind ~= EchoEvent.SOUND or Projection.floorOf(event.z) ~= drawingFloor then
        return
    end
    local fade = EchoEvent.fade(event.time, event.duration, now, 1.2)
    if fade <= 0.02 then
        return
    end
    local stats = SoundRenderer.stats
    stats.markers = stats.markers + 1
    local age = (now - event.time) / event.duration
    local strength = fade * event.intensity
    local recognition = event.recognition
    if recognition == SoundClassifier.RECOGNIZED and failedKinds[event.reveal.kind] then
        recognition = SoundClassifier.PARTIAL
    end
    if recognition == SoundClassifier.RECOGNIZED then
        stats.recognized = stats.recognized + 1
        if event.reveal.kind ~= EchoShapes.FIGURE then -- a character's silhouette is HeardFigures'
            local solids = event.solids
            if solids == nil then
                solids = EchoSolids.build({ event.reveal })
                event.solids = solids
            end
            drawingKind = event.reveal.kind
            for i = 1, #solids do
                EchoPainter.solid(solids[i], fade, 0, SHAPE_DETAIL)
            end
            drawingKind = nil
        end
        LinePainter.style(1, 1, 1, 1, Config.render.thickness)
        indicator(event.x, event.y, event.z, event, 1, age, strength * 0.4)
        return
    end
    if recognition == SoundClassifier.PARTIAL then
        stats.partial = stats.partial + 1
    else
        stats.unknown = stats.unknown + 1
    end
    indicator(event.x, event.y, event.z, event, event.rings, age, strength)
    if recognition == SoundClassifier.PARTIAL and Config.hearing.showSourceHints then
        sign(event, strength)
    end
end

---A character the player still hears, where it was last heard, unless a pulse caught it since.
local function drawFigure(record, alpha, flash)
    local figure = record.figure
    if Projection.floorOf(figure.z) ~= drawingFloor
        or EcholocationRenderer.shows(drawingPlayer, record.source, record.heardAt) then
        return
    end
    SoundRenderer.stats.figures = SoundRenderer.stats.figures + 1
    EchoPainter.figureAt(figure, alpha, flash, SHAPE_DETAIL, figure.x, figure.y, figure.z)
end

local function renderAll()
    now = getTimestampMs()
    local stats = SoundRenderer.stats
    stats.markers, stats.dashes, stats.recognized, stats.partial, stats.unknown = 0, 0, 0, 0, 0
    stats.figures = 0
    for playerIndex = 0, 3 do
        local player = Darkness.isActive(playerIndex) and getSpecificPlayer(playerIndex) or nil
        if player ~= nil and not player:isDead() then
            EchoStore.prune(playerIndex, now)
            local p = projections[playerIndex]
            if p == nil then
                p = {}
                projections[playerIndex] = p
            end
            proj = Projection.update(p, playerIndex, player:getX(), player:getY(), player:getZ())
            drawingPlayer, drawingFloor = playerIndex, Projection.floorOf(player:getZ())
            LinePainter.begin(Config.render.maxDashesPerFrame)
            LinePainter.clipTo(playerIndex)
            EchoPainter.leaveRoomForText(player, proj)
            EchoPainter.begin(proj, player:getX(), player:getY(), EchoPainter.LIVE)
            LinePainter.style(1, 1, 1, 1, Config.render.thickness)
            EchoStore.forEach(playerIndex, drawSound)
            if not failedKinds[EchoShapes.FIGURE] then
                drawingPlayer, drawingKind = playerIndex, EchoShapes.FIGURE
                local settings = Config.hearing
                HeardFigures.forEach(playerIndex, now, settings.figureHoldMs, settings.figureFadeMs, drawFigure)
                drawingKind = nil
            end
            stats.dashes = stats.dashes + (Config.render.maxDashesPerFrame - LinePainter.remaining())
        end
    end
end

---OnPreUIDraw. On a failure it tries the next line mode; when none is left it logs once and switches
---sound drawing off instead of erroring every frame.
function SoundRenderer.render()
    if failed then
        return
    end
    local ok, err = pcall(renderAll)
    if not ok then
        local mode = LinePainter.modeName()
        if LinePainter.drawFailed() then
            if LinePainter.fallBack() then
                Log.warn("sound drawing with " .. mode .. " failed (" .. tostring(err) .. "); switching to "
                    .. LinePainter.modeName())
            else
                failed = true
                Log.error("sound drawing failed with every way of drawing and is switched off: " .. tostring(err))
            end
        elseif drawingKind ~= nil then
            failedKinds[drawingKind] = true
            Log.error("heard " .. drawingKind .. " shapes failed; such sounds are shown as partly recognized: "
                .. tostring(err))
        else
            failed = true
            Log.error("sound marker drawing failed and is switched off: " .. tostring(err))
        end
        drawingKind = nil
    end
end

return SoundRenderer
