---Draws heard sounds (Hearing, SoundClassifier) over the darkness in OnPreUIDraw, before the UI
---(spec v2 §22–27, §62; spec v3), each player's in their own viewport:
---  * unknown: a pulsing indicator where the sound seemed to come from: a small beating centre and dashed
---    rings that leave it one after another. Louder sounds send more rings and stay longer.
---  * partial: the same indicator with a small sign of the kind of source (Config.hearing.showSourceHints).
---  * recognized: the source in echolocation's language, frozen as it was when heard (EchoPainter): a character's
---    skeletal figure in its pose, a vehicle's wireframe, a doorway, a window, a barricade's planks, a box; with one
---    faint ring, so it still reads as a sound.
---Nothing else of the world is drawn here.
local Config = require("TotalBlindness/Config")
local Log = require("TotalBlindness/Log")
local EchoEvent = require("TotalBlindness/EchoEvent")
local EchoStore = require("TotalBlindness/EchoStore")
local SoundClassifier = require("TotalBlindness/SoundClassifier")
local Projection = require("TotalBlindness/Projection")
local LinePainter = require("TotalBlindness/LinePainter")
local EchoPainter = require("TotalBlindness/EchoPainter")
local Darkness = require("TotalBlindness/Darkness")

local SoundRenderer = {}

---Numbers from the last frame, for DebugOverlay.
SoundRenderer.stats = { markers = 0, dashes = 0, recognized = 0, partial = 0, unknown = 0 }

local projections = {} -- playerIndex -> Projection, reused every frame
local failed = false

local TWO_PI = 2 * math.pi
local RING_POINTS = 12
local SHAPE_DETAIL = 3 -- recognized sources are drawn as finely as a pulse's middle distance

-- Per-frame drawing state.
local proj, now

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
    if event.kind ~= EchoEvent.SOUND then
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
    if recognition == SoundClassifier.RECOGNIZED then
        stats.recognized = stats.recognized + 1
        EchoPainter.draw(event.reveal, fade, SHAPE_DETAIL)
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

local function renderAll()
    now = getTimestampMs()
    local stats = SoundRenderer.stats
    stats.markers, stats.dashes, stats.recognized, stats.partial, stats.unknown = 0, 0, 0, 0, 0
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
            EchoPainter.begin(proj)
            EchoPainter.color(Config.echo.color)
            LinePainter.begin(Config.render.maxDashesPerFrame)
            LinePainter.clipTo(playerIndex)
            LinePainter.style(1, 1, 1, 1, Config.render.thickness)
            EchoStore.forEach(playerIndex, drawSound)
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
        if LinePainter.drawFailed() and LinePainter.fallBack() then
            Log.warn("sound markers with " .. mode .. " failed (" .. tostring(err) .. "); switching to "
                .. LinePainter.modeName())
        else
            failed = true
            Log.error("sound marker drawing failed and is switched off: " .. tostring(err))
        end
    end
end

return SoundRenderer
