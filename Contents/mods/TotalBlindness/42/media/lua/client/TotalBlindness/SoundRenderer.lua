---Draws heard sounds (Hearing) over the darkness in OnPreUIDraw, before the UI: a faint dashed ring near
---the source that widens as it fades (spec v2 §24, §26). A zombie's ring gets a short vertical tick when
---Config.hearing.showSourceHints is on. Nothing else of the world is drawn here.
local Config = require("TotalBlindness/Config")
local Log = require("TotalBlindness/Log")
local EchoEvent = require("TotalBlindness/EchoEvent")
local EchoStore = require("TotalBlindness/EchoStore")
local Projection = require("TotalBlindness/Projection")
local Dashes = require("TotalBlindness/Dashes")
local Darkness = require("TotalBlindness/Darkness")

local SoundRenderer = {}

---Numbers from the last frame, for DebugOverlay.
SoundRenderer.stats = { markers = 0, dashes = 0 }

local projections = {} -- playerIndex -> Projection, reused every frame
local failed = false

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

local function drawSound(event)
    if event.kind ~= EchoEvent.SOUND then
        return
    end
    local fade = EchoEvent.fade(event.time, event.duration, now, 1.2)
    if fade <= 0.02 then
        return
    end
    SoundRenderer.stats.markers = SoundRenderer.stats.markers + 1
    alpha = fade * event.intensity
    local age = (now - event.time) / event.duration
    ring(event.x, event.y, event.z, event.radius * (1 + 0.8 * age))
    if Config.hearing.showSourceHints and event.sourceType == "zombie" then
        worldLine(event.x, event.y, event.z, event.x, event.y, event.z + 0.6)
    end
end

local function renderAll()
    renderer = getRenderer()
    thickness = Config.render.thickness
    now = getTimestampMs()
    local stats = SoundRenderer.stats
    stats.markers, stats.dashes = 0, 0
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
---sound markers off instead of erroring every frame.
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
