---Draws what a blind character remembers around them (SpatialMemory; spec v2 §33–38, spec v3), all the time, over
---the darkness in OnPreUIDraw, in echolocation's own language (EchoPainter) but plainly: outlines only, no stripes and
---no door leaves, dim and cool-coloured, their strength following familiarity, nothing below Config.memory.showFrom.
---Memory must never look like a live scan (§36–37):
---  * walls and fences as planes and posts, doors as doorways, windows as frames with a cross; those on the camera's
---    side of the player cut down low, as in a pulse;
---  * furniture by kind (a seat with its back where it was), trees, and stairs by their part of the flight;
---  * walked routes as dotted paths, roads as a warmer, wider line. Paths have their own line budget, drawn
---    after structure, so they never crowd out walls.
---Only the player's own floor is drawn, so buildings keep their levels (§38).
local Config = require("TotalBlindness/Config")
local Log = require("TotalBlindness/Log")
local MemoryMap = require("TotalBlindness/MemoryMap")
local SpatialMemory = require("TotalBlindness/SpatialMemory")
local Projection = require("TotalBlindness/Projection")
local LinePainter = require("TotalBlindness/LinePainter")
local EchoShapes = require("TotalBlindness/EchoShapes")
local EchoPainter = require("TotalBlindness/EchoPainter")
local Darkness = require("TotalBlindness/Darkness")

local MemoryRenderer = {}

---Numbers from the last frame, for DebugOverlay.
MemoryRenderer.stats = { chunks = 0, lines = 0 }

local projections = {} -- playerIndex -> Projection, reused every frame
local failed = false
local proj -- the projection being drawn with

local CHUNK = MemoryMap.CHUNK
local OUTLINE_ONLY = 0 -- EchoPainter detail: no stripes, no door leaves

local EDGE_SHAPES = { wall = EchoShapes.WALL, fence = EchoShapes.FENCE, door = EchoShapes.DOOR,
    window = EchoShapes.WINDOW }
local ONE_PER_SQUARE = { door = true, window = true } -- a merged run of doors or windows is drawn square by square

local shape = {} -- one record, refilled for each remembered thing drawn (EchoPainter only reads it)

local function toScreen(x, y, z)
    return Projection.toScreen(proj, x, y, z)
end

local function strength(familiarity)
    return Config.memory.alpha * familiarity
end

---Remembered edges (merged runs from MemoryMap:drawing); px, py is the player, for what faces the camera.
local function drawEdges(edges, px, py)
    for i = 1, #edges do
        local e = edges[i]
        local kind = EDGE_SHAPES[e[6]]
        if kind ~= nil then
            local x1, y1, x2, y2 = e[1], e[2], e[3], e[4]
            local vertical = x1 == x2
            shape.kind, shape.z, shape.open, shape.openStart, shape.openEnd = kind, e[5], nil, e[8], e[9]
            shape.cut = EchoShapes.facesCamera(vertical, vertical and x1 or y1, px, py)
            local a = strength(e[7])
            if ONE_PER_SQUARE[e[6]] then
                local length = vertical and y2 - y1 or x2 - x1
                for k = 0, length - 1 do
                    shape.x1, shape.y1 = vertical and x1 or x1 + k, vertical and y1 + k or y1
                    shape.x2, shape.y2 = vertical and x1 or x1 + k + 1, vertical and y1 + k + 1 or y1
                    EchoPainter.draw(shape, a, OUTLINE_ONLY)
                end
            else
                shape.x1, shape.y1, shape.x2, shape.y2 = x1, y1, x2, y2
                EchoPainter.draw(shape, a, OUTLINE_ONLY)
            end
        end
    end
end

local function drawObjects(objects)
    for i = 1, #objects do
        local o = objects[i]
        local parts = MemoryMap.objectParts(o[4])
        if parts ~= nil then
            shape.x, shape.y, shape.z = o[1], o[2], o[3]
            if parts.base == "tree" then
                shape.kind = EchoShapes.TREE
            elseif parts.base == "stairs" then
                -- Stairs remembered before they kept their direction draw as the middle of a flight to the north.
                shape.kind, shape.stairs, shape.piece = EchoShapes.STAIRS, parts.stairs or "north", parts.piece or 1
            else
                shape.kind, shape.category, shape.facing = EchoShapes.BOX, parts.category, parts.facing
            end
            EchoPainter.draw(shape, strength(o[5]), OUTLINE_ONLY)
        end
    end
end

---One chunk's remembered structure; px, py is the player.
local function drawStructure(drawing, px, py)
    drawObjects(drawing.objects)
    drawEdges(drawing.edges, px, py)
end

-- Exposed for unit tests only.
MemoryRenderer._drawStructure = drawStructure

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
    EchoPainter.begin(proj)
    EchoPainter.color(settings.color)
    for i = 1, count do
        if LinePainter.remaining() <= 0 then
            break
        end
        local drawing = map:drawing(order[i][1], order[i][2], z, settings.showFrom)
        if #drawing.edges > 0 or #drawing.objects > 0 then
            MemoryRenderer.stats.chunks = MemoryRenderer.stats.chunks + 1
            drawStructure(drawing, px, py)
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
