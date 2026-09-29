---Draws what a blind character remembers around them (SpatialMemory; spec v2 §33–38), all the time, over the
---darkness in OnPreUIDraw. Memory must never look like a live scan (§36–37): it is thin, dim, cool-coloured
---lines whose strength follows familiarity, and nothing below Config.memory.showFrom:
---  * walls and fences as solid lines, doors and windows as dashed ones (openings);
---  * big furniture as a small square, trees as a small ring, stairs as three short steps;
---  * walked routes as dotted paths, roads as a warmer, wider line. Paths have their own line budget, drawn
---    after structure, so they never crowd out walls.
---Only the player's own floor is drawn, so buildings keep their levels (§38).
local Config = require("TotalBlindness/Config")
local Log = require("TotalBlindness/Log")
local MemoryMap = require("TotalBlindness/MemoryMap")
local SpatialMemory = require("TotalBlindness/SpatialMemory")
local Projection = require("TotalBlindness/Projection")
local LinePainter = require("TotalBlindness/LinePainter")
local Darkness = require("TotalBlindness/Darkness")

local MemoryRenderer = {}

---Numbers from the last frame, for DebugOverlay.
MemoryRenderer.stats = { chunks = 0, lines = 0 }

local projections = {} -- playerIndex -> Projection, reused every frame
local failed = false
local proj -- the projection being drawn with

local CHUNK = MemoryMap.CHUNK

local function toScreen(x, y, z)
    return Projection.toScreen(proj, x, y, z)
end

local function strength(familiarity)
    return Config.memory.alpha * familiarity
end

local function drawEdges(edges, color)
    for i = 1, #edges do
        local e = edges[i]
        local ax, ay = toScreen(e[1], e[2], e[5])
        local bx, by = toScreen(e[3], e[4], e[5])
        LinePainter.style(color[1], color[2], color[3], strength(e[7]))
        local kind = e[6]
        if kind == "door" or kind == "window" then
            LinePainter.dashed(ax, ay, bx, by, 3, 3)
        else
            LinePainter.line(ax, ay, bx, by)
        end
    end
end

local function square(x, y, z, inset)
    local ax, ay = toScreen(x + inset, y + inset, z)
    local bx, by = toScreen(x + 1 - inset, y + inset, z)
    local cx, cy = toScreen(x + 1 - inset, y + 1 - inset, z)
    local dx, dy = toScreen(x + inset, y + 1 - inset, z)
    LinePainter.line(ax, ay, bx, by)
    LinePainter.line(bx, by, cx, cy)
    LinePainter.line(cx, cy, dx, dy)
    LinePainter.line(dx, dy, ax, ay)
end

local function drawObjects(objects, color)
    for i = 1, #objects do
        local o = objects[i]
        local x, y, z, kind = o[1], o[2], o[3], o[4]
        LinePainter.style(color[1], color[2], color[3], strength(o[5]))
        if kind == "tree" then
            local px, py
            for step = 0, 6 do
                local angle = step / 6 * 2 * math.pi
                local sx, sy = toScreen(x + 0.5 + math.cos(angle) * 0.3, y + 0.5 + math.sin(angle) * 0.3, z)
                if px ~= nil then
                    LinePainter.line(px, py, sx, sy)
                end
                px, py = sx, sy
            end
        elseif kind == "stairs" then
            for step = 1, 3 do
                local t = step / 4
                local ax, ay = toScreen(x + 0.2, y + t, z)
                local bx, by = toScreen(x + 0.8, y + t, z)
                LinePainter.line(ax, ay, bx, by)
            end
        else
            square(x, y, z, 0.3)
        end
    end
end

---Path links; solid when dash is nil.
local function drawLinks(links, color, dash, gap)
    for i = 1, #links do
        local l = links[i]
        local ax, ay = toScreen(l[1], l[2], l[5])
        local bx, by = toScreen(l[3], l[4], l[5])
        LinePainter.style(color[1], color[2], color[3], strength(l[6]))
        if dash == nil then
            LinePainter.line(ax, ay, bx, by)
        else
            LinePainter.dashed(ax, ay, bx, by, dash, gap)
        end
    end
end

-- Chunks around the player, nearest first, so the line budget keeps what is closest.
local order = {}

local function nearer(a, b)
    return a[3] < b[3]
end

local function renderPlayer(playerIndex, player, map)
    local settings = Config.memory
    local p = projections[playerIndex]
    if p == nil then
        p = {}
        projections[playerIndex] = p
    end
    local px, py, pz = player:getX(), player:getY(), player:getZ()
    proj = Projection.update(p, playerIndex, px, py, pz)
    local z = math.floor(pz)
    local pcx, pcy = math.floor(px / CHUNK), math.floor(py / CHUNK)
    local reach = math.ceil(settings.drawRadius / CHUNK)
    local count = 0
    for dx = -reach, reach do
        for dy = -reach, reach do
            count = count + 1
            local entry = order[count]
            if entry == nil then
                entry = {}
                order[count] = entry
            end
            entry[1], entry[2], entry[3] = pcx + dx, pcy + dy, dx * dx + dy * dy
        end
    end
    for i = count + 1, #order do
        order[i] = nil
    end
    table.sort(order, nearer)
    -- Structure first, with the main budget, so paths can never crowd out walls.
    LinePainter.begin(settings.maxLinesPerFrame)
    LinePainter.clipTo(playerIndex)
    LinePainter.style(1, 1, 1, 1, 1)
    for i = 1, count do
        if LinePainter.remaining() <= 0 then
            break
        end
        local drawing = map:drawing(order[i][1], order[i][2], z, settings.showFrom)
        if #drawing.edges > 0 or #drawing.objects > 0 then
            MemoryRenderer.stats.chunks = MemoryRenderer.stats.chunks + 1
            drawObjects(drawing.objects, settings.color)
            drawEdges(drawing.edges, settings.color)
        end
    end
    local structureLines = settings.maxLinesPerFrame - LinePainter.remaining()
    -- Then roads (one solid line per link) and walked routes (dotted), with their own smaller budget.
    LinePainter.begin(settings.maxPathLinesPerFrame)
    LinePainter.clipTo(playerIndex)
    for i = 1, count do
        if LinePainter.remaining() <= 0 then
            break
        end
        local drawing = map:drawing(order[i][1], order[i][2], z, settings.showFrom)
        if #drawing.roads > 0 then
            LinePainter.style(1, 1, 1, 1, settings.roadWidth)
            drawLinks(drawing.roads, settings.roadColor, nil, nil)
        end
        if #drawing.routes > 0 then
            LinePainter.style(1, 1, 1, 1, 1)
            drawLinks(drawing.routes, settings.routeColor, 2, 5)
        end
    end
    return structureLines + settings.maxPathLinesPerFrame - LinePainter.remaining()
end

local function renderAll()
    local stats = MemoryRenderer.stats
    stats.chunks, stats.lines = 0, 0
    for playerIndex = 0, 3 do
        local player = Darkness.isActive(playerIndex) and getSpecificPlayer(playerIndex) or nil
        local map = player ~= nil and SpatialMemory.map(playerIndex) or nil
        if map ~= nil and not player:isDead() then
            stats.lines = stats.lines + renderPlayer(playerIndex, player, map)
        end
    end
end

---OnPreUIDraw, after the black canvas and before the pulse picture and sounds.
function MemoryRenderer.render()
    if failed then
        return
    end
    local ok, err = pcall(renderAll)
    if not ok then
        local mode = LinePainter.modeName()
        if LinePainter.drawFailed() and LinePainter.fallBack() then
            Log.warn("memory lines with " .. mode .. " failed (" .. tostring(err) .. "); switching to "
                .. LinePainter.modeName())
        else
            failed = true
            Log.error("memory drawing failed and is switched off: " .. tostring(err))
        end
    end
end

return MemoryRenderer
