---Draws heard sounds (Hearing, SoundClassifier) over the darkness in OnPreUIDraw, before the UI
---(spec v2 §22–27, §62):
---  * unknown: a pulsing indicator where the sound seemed to come from: a small beating centre and dashed
---    rings that leave it one after another. Louder sounds send more rings and stay longer.
---  * partial: the same indicator with a small sign of the kind of source (Config.hearing.showSourceHints).
---  * recognized: the source in the scan language, frozen as it was when heard: a vehicle's dark footprint
---    with white scan lines, or an object's own sprite in scan colours. Characters are figures
---    (SoundFigures); here they only get one faint ring.
---Nothing else of the world is drawn here.
local Config = require("TotalBlindness/Config")
local Log = require("TotalBlindness/Log")
local EchoEvent = require("TotalBlindness/EchoEvent")
local EchoStore = require("TotalBlindness/EchoStore")
local SoundClassifier = require("TotalBlindness/SoundClassifier")
local Projection = require("TotalBlindness/Projection")
local Dashes = require("TotalBlindness/Dashes")
local Darkness = require("TotalBlindness/Darkness")

local SoundRenderer = {}

---Numbers from the last frame, for DebugOverlay.
SoundRenderer.stats = { markers = 0, dashes = 0, recognized = 0, partial = 0, unknown = 0 }

local projections = {} -- playerIndex -> Projection, reused every frame
local failed = false
local partFailed = {}  -- "sprite" / "fill" -> true after its first error; those sounds fall back to signs

-- SpriteRenderer.renderline has no vanilla Lua caller, so its signature is known only from the JavaDocs.
-- If it throws, drawing falls back to renderPoly quads (same JavaDocs source, different code path).
local LINE_MODES = { "renderline", "renderPoly" }
local lineMode = 1

local TWO_PI = 2 * math.pi
local RING_POINTS = 12
local SCAN_SPACING = 4 -- screen pixels between the scan lines of a vehicle footprint
local SCAN_TINT = { 0.82, 0.82, 0.88 } -- scanned sprites, as in the tile snapshot

-- Per-frame drawing state, kept in upvalues so the dash callback needs no closure per line.
local renderer, alpha, thickness, budget, proj, now

local function drawSegment(x1, y1, x2, y2)
    if lineMode == 1 then
        renderer:renderline(nil, x1, y1, x2, y2, 1, 1, 1, alpha, thickness)
        return
    end
    local dx, dy = x2 - x1, y2 - y1
    local length = math.sqrt(dx * dx + dy * dy)
    if length <= 0 then
        return
    end
    local nx, ny = -dy / length * thickness / 2, dx / length * thickness / 2
    renderer:renderPoly(x1 + nx, y1 + ny, x2 + nx, y2 + ny, x2 - nx, y2 - ny, x1 - nx, y1 - ny, 1, 1, 1, alpha)
end

local function dashedLine(ax, ay, bx, by)
    local style = Config.render
    budget = budget - Dashes.line(ax, ay, bx, by, style.dash, style.gap, budget, drawSegment)
end

local function solidLine(ax, ay, bx, by)
    if budget > 0 then
        budget = budget - 1
        drawSegment(ax, ay, bx, by)
    end
end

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
    alpha = strength * (0.55 + 0.45 * beat)
    ring(cx, cy, z, 0.08 + 0.06 * beat, true)
    local maxRadius = event.radius * 2
    for k = 0, rings - 1 do
        local start = k / (rings + 1) * 0.6
        local progress = (age - start) / 0.55
        if progress >= 0 and progress <= 1 then
            alpha = strength * (1 - progress)
            ring(cx, cy, z, 0.15 + progress * maxRadius, false)
        end
    end
end

---A partially recognized sound's sign of its kind: upright for characters, a small box for vehicles, a
---wall-like bar for doors, windows and barricades, a small square for machines and other objects.
local function sign(event, strength)
    local x, y, z, category = event.x, event.y, event.z, event.category
    alpha = strength
    local shownAs = SoundClassifier.shownAs(category)
    if shownAs == SoundClassifier.FIGURE then
        worldLine(x, y, z, x, y, z + (category == SoundClassifier.ANIMAL and 0.3 or 0.6))
    elseif shownAs == SoundClassifier.OUTLINE then
        worldLine(x - 0.45, y - 0.22, z, x + 0.45, y - 0.22, z)
        worldLine(x + 0.45, y - 0.22, z, x + 0.45, y + 0.22, z)
        worldLine(x + 0.45, y + 0.22, z, x - 0.45, y + 0.22, z)
        worldLine(x - 0.45, y + 0.22, z, x - 0.45, y - 0.22, z)
    elseif category == SoundClassifier.MACHINE or category == SoundClassifier.OBJECT then
        worldLine(x - 0.15, y - 0.15, z + 0.3, x + 0.15, y - 0.15, z + 0.3)
        worldLine(x + 0.15, y - 0.15, z + 0.3, x + 0.15, y + 0.15, z + 0.3)
        worldLine(x + 0.15, y + 0.15, z + 0.3, x - 0.15, y + 0.15, z + 0.3)
        worldLine(x - 0.15, y + 0.15, z + 0.3, x - 0.15, y - 0.15, z + 0.3)
    elseif shownAs == SoundClassifier.SPRITE then
        worldLine(x - 0.35, y, z + 0.4, x + 0.35, y, z + 0.4)
    end
end

local function lerp(a, b, t)
    return a + (b - a) * t
end

-- Game calls that may fail on their own, wrapped so pcall gets a Lua function (no closure per frame).
local function darkQuad(x1, y1, x2, y2, x3, y3, x4, y4, a)
    renderer:renderPoly(x1, y1, x2, y2, x3, y3, x4, y4, 0, 0, 0, a)
end

local function scannedSprite(reveal, a)
    reveal.sprite:RenderGhostTileColor(reveal.x, reveal.y, reveal.z, SCAN_TINT[1], SCAN_TINT[2], SCAN_TINT[3], a)
end

---A recognized vehicle: its footprint as when heard, dark, with white scan lines across its length.
local function footprint(reveal, strength)
    local c, z = reveal.corners, reveal.z
    local x1, y1 = Projection.toScreen(proj, c[1][1], c[1][2], z)
    local x2, y2 = Projection.toScreen(proj, c[2][1], c[2][2], z)
    local x3, y3 = Projection.toScreen(proj, c[3][1], c[3][2], z)
    local x4, y4 = Projection.toScreen(proj, c[4][1], c[4][2], z)
    if not partFailed.fill then
        local ok, err = pcall(darkQuad, x1, y1, x2, y2, x3, y3, x4, y4, 0.85 * strength)
        if not ok then
            partFailed.fill = true
            Log.warn("dark vehicle bodies failed and are switched off (" .. tostring(err) .. "); outlines stay")
        end
    end
    -- Corners 1-2 and 4-3 are the two ends; lines run between the sides, spaced along the length.
    local lengthPx = math.sqrt(((x4 + x3) - (x1 + x2)) ^ 2 + ((y4 + y3) - (y1 + y2)) ^ 2) / 2
    local lines = math.max(2, math.min(60, math.floor(lengthPx / SCAN_SPACING)))
    alpha = strength * 0.75
    for i = 1, lines - 1 do
        local t = i / lines
        solidLine(lerp(x1, x4, t), lerp(y1, y4, t), lerp(x2, x3, t), lerp(y2, y3, t))
    end
    alpha = strength
    solidLine(x1, y1, x2, y2)
    solidLine(x2, y2, x3, y3)
    solidLine(x3, y3, x4, y4)
    solidLine(x4, y4, x1, y1)
end

---A recognized object: its own sprite, redrawn where it stands in scan colours.
---@return boolean false when sprites cannot be drawn (the sound is then drawn as partially recognized)
local function sprite(reveal, strength)
    if partFailed.sprite then
        return false
    end
    local ok, err = pcall(scannedSprite, reveal, strength)
    if not ok then
        partFailed.sprite = true
        Log.warn("recognized objects' sprites failed and are switched off (" .. tostring(err) .. "); signs are shown instead")
        return false
    end
    return true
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
        local reveal, shownAs = event.reveal, SoundClassifier.shownAs(event.category)
        if shownAs == SoundClassifier.FIGURE then
            indicator(reveal.x, reveal.y, reveal.z, event, 1, age, strength * 0.4)
            return
        elseif shownAs == SoundClassifier.OUTLINE then
            footprint(reveal, fade)
            return
        elseif sprite(reveal, fade) then
            return
        end
        recognition = SoundClassifier.PARTIAL -- the sprite could not be drawn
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
    renderer = getRenderer()
    thickness = Config.render.thickness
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
            budget = Config.render.maxDashesPerFrame
            EchoStore.forEach(playerIndex, drawSound)
            stats.dashes = stats.dashes + (Config.render.maxDashesPerFrame - budget)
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
        if lineMode < #LINE_MODES then
            Log.warn("sound markers with " .. LINE_MODES[lineMode] .. " failed (" .. tostring(err) .. "); switching to "
                .. LINE_MODES[lineMode + 1])
            lineMode = lineMode + 1
        else
            failed = true
            Log.error("sound marker drawing failed and is switched off: " .. tostring(err))
        end
    end
end

return SoundRenderer
