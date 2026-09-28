---Draws echoes on the black canvas (OnPreUIDraw, after Darkness, before the UI). Everything is white and
---dashed (design D1, D4):
---  * a click's shapes appear when the wave front reaches them and then fade; farther ones are dimmer;
---  * a heard sound is a faint ring near its source that widens as it fades.
---Nothing else of the world is drawn, and the perception radius never is.
local Config = require("TotalBlindness/Config")
local Log = require("TotalBlindness/Log")
local EchoEvent = require("TotalBlindness/EchoEvent")
local EchoStore = require("TotalBlindness/EchoStore")
local Projection = require("TotalBlindness/Projection")
local Dashes = require("TotalBlindness/Dashes")
local GeometryScanner = require("TotalBlindness/GeometryScanner")
local Darkness = require("TotalBlindness/Darkness")

local EchoRenderer = {}

---Numbers from the last frame, for DebugOverlay.
EchoRenderer.stats = { echoes = 0, dashes = 0 }

local projections = {} -- playerIndex -> Projection, reused every frame
local failed = false
local suspended = false

---Stops drawing echoes while an experiment owns the picture.
---@param on boolean
function EchoRenderer.setSuspended(on)
    suspended = on
end

-- SpriteRenderer.renderline has no vanilla Lua caller, so its signature is known only from the JavaDocs.
-- If it throws, drawing falls back to renderPoly quads (same JavaDocs source, different code path).
local LINE_MODES = { "renderline", "renderPoly" }
local lineMode = 1

-- Per-frame drawing state, kept in upvalues so the dash callback needs no closure per line.
local renderer, alpha, thickness, budget, proj, now

local function drawDash(x1, y1, x2, y2)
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

local function screenLine(ax, ay, bx, by)
    local style = Config.render
    budget = budget - Dashes.line(ax, ay, bx, by, style.dash, style.gap, budget, drawDash)
end

local function worldLine(x1, y1, z1, x2, y2, z2)
    local ax, ay = Projection.toScreen(proj, x1, y1, z1)
    local bx, by = Projection.toScreen(proj, x2, y2, z2)
    screenLine(ax, ay, bx, by)
end

---A vertical rectangle standing on a tile edge: u0..u1 along the edge (0..1), h0..h1 floor levels above it.
local function edgeRect(shape, u0, u1, h0, h1, withBottom)
    local ex, ey = shape.x2 - shape.x1, shape.y2 - shape.y1
    local ax, ay = shape.x1 + ex * u0, shape.y1 + ey * u0
    local bx, by = shape.x1 + ex * u1, shape.y1 + ey * u1
    local bottom, top = shape.z + h0, shape.z + h1
    if withBottom then
        worldLine(ax, ay, bottom, bx, by, bottom)
    end
    worldLine(ax, ay, top, bx, by, top)
    worldLine(ax, ay, bottom, ax, ay, top)
    worldLine(bx, by, bottom, bx, by, top)
end

local function drawEdge(shape)
    local height = Config.render.wallHeight
    if shape.kind == GeometryScanner.FENCE then
        edgeRect(shape, 0, 1, 0, height * 0.4, true)
        return
    end
    edgeRect(shape, 0, 1, 0, height, true)
    if shape.kind == GeometryScanner.DOOR then
        edgeRect(shape, 0.2, 0.8, 0, height * 0.8, false)
    elseif shape.kind == GeometryScanner.WINDOW then
        edgeRect(shape, 0.2, 0.8, height * 0.35, height * 0.75, true)
    end
end

---Wireframe box on a square: top face and four uprights.
local function box(x, y, z, inset, height)
    local x0, y0, x1, y1 = x + inset, y + inset, x + 1 - inset, y + 1 - inset
    local top = z + height
    worldLine(x0, y0, top, x1, y0, top)
    worldLine(x1, y0, top, x1, y1, top)
    worldLine(x1, y1, top, x0, y1, top)
    worldLine(x0, y1, top, x0, y0, top)
    worldLine(x0, y0, z, x0, y0, top)
    worldLine(x1, y0, z, x1, y0, top)
    worldLine(x1, y1, z, x1, y1, top)
    worldLine(x0, y1, z, x0, y1, top)
end

local RING_POINTS = 12

---A circle in the floor plane (an ellipse on screen).
local function ring(cx, cy, z, radius)
    local px, py
    for i = 0, RING_POINTS do
        local angle = i / RING_POINTS * 2 * math.pi
        local sx, sy = Projection.toScreen(proj, cx + math.cos(angle) * radius, cy + math.sin(angle) * radius, z)
        if px ~= nil then
            screenLine(px, py, sx, sy)
        end
        px, py = sx, sy
    end
end

---A standing figure, screen-aligned: body sides, shoulders and a diamond head.
local function silhouette(x, y, z)
    local fx, fy = Projection.toScreen(proj, x, y, z)
    local hx, hy = Projection.toScreen(proj, x, y, z + 0.8)
    local w = (fy - hy) * 0.16
    local shoulders = hy + 2 * w
    screenLine(fx - w, fy, hx - w, shoulders)
    screenLine(fx + w, fy, hx + w, shoulders)
    screenLine(hx - w, shoulders, hx + w, shoulders)
    screenLine(hx, hy, hx + w, hy + w)
    screenLine(hx + w, hy + w, hx, shoulders)
    screenLine(hx, shoulders, hx - w, hy + w)
    screenLine(hx - w, hy + w, hx, hy)
end

local function drawShape(shape)
    local kind = shape.kind
    if shape.x1 ~= nil then
        drawEdge(shape)
    elseif kind == GeometryScanner.ZOMBIE then
        silhouette(shape.x, shape.y, shape.z)
    elseif kind == GeometryScanner.TREE then
        local cx, cy = shape.x + 0.5, shape.y + 0.5
        worldLine(cx, cy, shape.z, cx, cy, shape.z + 1.1)
        ring(cx, cy, shape.z + 1.3, 0.55)
    elseif kind == GeometryScanner.VEHICLE then
        box(shape.x, shape.y, shape.z, 0.05, 0.7)
    else
        box(shape.x, shape.y, shape.z, 0.15, 0.5)
    end
end

local function drawClick(event)
    local echo = Config.echo
    local tilesPerMs = echo.waveSpeed / 1000
    local shapes = event.shapes
    for i = 1, #shapes do
        if budget <= 0 then
            return
        end
        local shape = shapes[i]
        local reveal = event.time + shape.dist / tilesPerMs
        if reveal > now then
            return -- shapes are sorted by distance: the rest are not reached yet
        end
        local fade = EchoEvent.fade(reveal, event.duration, now, echo.fadePower)
        if fade > 0.02 then
            local dimming = 1 - echo.distanceDimming * math.min(1, shape.dist / event.radius)
            alpha = fade * dimming * event.intensity
            drawShape(shape)
        end
    end
end

local function drawSound(event)
    local fade = EchoEvent.fade(event.time, event.duration, now, 1.2)
    if fade <= 0.02 then
        return
    end
    alpha = fade * event.intensity
    local age = (now - event.time) / event.duration
    ring(event.x, event.y, event.z, event.radius * (1 + 0.8 * age))
    if Config.hearing.showSourceHints and event.sourceType == "zombie" then
        worldLine(event.x, event.y, event.z, event.x, event.y, event.z + 0.6)
    end
end

local function drawEvent(event)
    EchoRenderer.stats.echoes = EchoRenderer.stats.echoes + 1
    if event.kind == EchoEvent.CLICK then
        drawClick(event)
    else
        drawSound(event)
    end
end

local function renderAll()
    renderer = getRenderer()
    thickness = Config.render.thickness
    now = getTimestampMs()
    local stats = EchoRenderer.stats
    stats.echoes, stats.dashes = 0, 0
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
            EchoStore.forEach(playerIndex, drawEvent)
            stats.dashes = stats.dashes + (Config.render.maxDashesPerFrame - budget)
        end
    end
end

---OnPreUIDraw. On a failure it tries the next line mode; when none is left it logs once and switches echo
---drawing off instead of erroring every frame.
function EchoRenderer.render()
    if failed or suspended then
        return
    end
    local ok, err = pcall(renderAll)
    if not ok then
        if lineMode < #LINE_MODES then
            Log.warn("echo drawing with " .. LINE_MODES[lineMode] .. " failed (" .. tostring(err) .. "); switching to "
                .. LINE_MODES[lineMode + 1])
            lineMode = lineMode + 1
        else
            failed = true
            Log.error("echo drawing failed and is switched off: " .. tostring(err))
        end
    end
end

return EchoRenderer
