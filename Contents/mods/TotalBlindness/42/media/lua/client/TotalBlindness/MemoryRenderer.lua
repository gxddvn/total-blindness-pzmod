---Draws what a blind character remembers around them (SpatialMemory; spec v2 §33–38, spec v3), all the time, over
---the darkness in OnPreUIDraw, in echolocation's own language (look G: EchoSolids drawn by EchoPainter) but plainly:
---dim cool outlines and sparse rows, no details, no door leaves, their strength following familiarity, nothing below
---Config.memory.showFrom. Memory must never look like a live scan (§36–37):
---  * walls and fences as slabs and posts, doors as doorways, windows as frames; those on the camera's side of the
---    player cut down low, as in a pulse;
---  * furniture by kind (a seat with its back where it was), trees, and stairs by their part of the flight;
---  * walked routes as dotted paths, roads as a warmer, wider line. Paths have their own budget, drawn after
---    structure, so they never crowd out walls.
---Only the player's own floor is drawn, so buildings keep their levels (§38). A chunk's solids are built once and kept
---with its cached drawing (MemoryMap:drawing), so they are rebuilt only when the chunk's memory changes.
local Config = require("TotalBlindness/Config")
local Log = require("TotalBlindness/Log")
local MemoryMap = require("TotalBlindness/MemoryMap")
local SpatialMemory = require("TotalBlindness/SpatialMemory")
local Projection = require("TotalBlindness/Projection")
local LinePainter = require("TotalBlindness/LinePainter")
local EchoShapes = require("TotalBlindness/EchoShapes")
local EchoSolids = require("TotalBlindness/EchoSolids")
local EchoPainter = require("TotalBlindness/EchoPainter")
local Darkness = require("TotalBlindness/Darkness")

local MemoryRenderer = {}

---Numbers from the last frame, for DebugOverlay: chunks drawn, lines and quads spent.
MemoryRenderer.stats = { chunks = 0, draws = 0 }

local projections = {} -- playerIndex -> Projection, reused every frame
local failed = false
local failedKinds = {} -- shape kind -> true once drawing it failed; the other kinds go on
local drawingKind = nil
local proj -- the projection being drawn with
local HARD_CAP = 1.5   -- the frame's hard limit, over the planned budget: a safety net, never what decides
local NEAR = 3         -- tiles: how far from the player something can stand and still cover them on screen
local REDRAW = 800     -- lines and quads for drawing again what stands in front of the player
local redrawFailed = false
local frame = 0        -- counts render calls
local drawnAt = {}     -- playerIndex -> the frame their memory was drawn in: only then is it drawn again

local CHUNK = MemoryMap.CHUNK

local EDGE_SHAPES = { wall = EchoShapes.WALL, fence = EchoShapes.FENCE, door = EchoShapes.DOOR,
    window = EchoShapes.WINDOW }
local ONE_PER_SQUARE = { door = true, window = true } -- a merged run of doors or windows is built square by square

---The shapes (EchoShapes records) of one chunk's remembered structure, with their familiarity.
local function shapesOf(drawing)
    local shapes = {}
    local edges = drawing.edges
    for i = 1, #edges do
        local e = edges[i]
        local kind = EDGE_SHAPES[e[6]]
        if kind ~= nil then
            local x1, y1, x2, y2, z, familiarity = e[1], e[2], e[3], e[4], e[5], e[7]
            if ONE_PER_SQUARE[e[6]] then
                local vertical = x1 == x2
                local length = vertical and y2 - y1 or x2 - x1
                for k = 0, length - 1 do
                    local ax, ay = vertical and x1 or x1 + k, vertical and y1 + k or y1
                    shapes[#shapes + 1] = { kind = kind, x1 = ax, y1 = ay, x2 = vertical and ax or ax + 1,
                        y2 = vertical and ay + 1 or ay, z = z, fam = familiarity }
                end
            else
                shapes[#shapes + 1] = { kind = kind, x1 = x1, y1 = y1, x2 = x2, y2 = y2, z = z, fam = familiarity,
                    openStart = e[8], openEnd = e[9] }
            end
        end
    end
    local objects = drawing.objects
    for i = 1, #objects do
        local o = objects[i]
        local parts = MemoryMap.objectParts(o[4])
        if parts ~= nil then
            local shape = { x = o[1], y = o[2], z = o[3], fam = o[5] }
            if parts.base == "tree" then
                shape.kind = EchoShapes.TREE
            elseif parts.base == "stairs" then
                -- Stairs remembered before they kept their direction are the middle of a flight to the north.
                shape.kind, shape.stairs, shape.piece = EchoShapes.STAIRS, parts.stairs or "north", parts.piece or 1
            else
                shape.kind, shape.category, shape.facing = EchoShapes.BOX, parts.category, parts.facing
            end
            shapes[#shapes + 1] = shape
        end
    end
    return shapes
end

-- Drawings that keep solids, oldest first: beyond Config.memory.keptChunks the oldest let theirs go, so a long walk
-- does not keep a town's solids; a chunk in range builds them again when drawn.
local kept = {}
local builtThisFrame = 0

---A chunk drawing's solids, built the first time they are needed and kept with it; nil when this frame has built
---its share already (Config.memory.buildChunksPerFrame): the chunk shows a frame or two later.
local function solidsOf(drawing)
    local solids = drawing.solids
    if solids == nil then
        if builtThisFrame >= Config.memory.buildChunksPerFrame then
            return nil
        end
        builtThisFrame = builtThisFrame + 1
        solids = EchoSolids.build(shapesOf(drawing), nil, nil, { memory = true })
        local cost = 0
        for i = 1, #solids do
            cost = cost + solids[i].cost
        end
        drawing.solids, drawing.cost = solids, cost
        kept[#kept + 1] = drawing
        if #kept > Config.memory.keptChunks then
            local oldest = table.remove(kept, 1)
            oldest.solids, oldest.cost = nil, nil
        end
    end
    return solids
end

---Draws one chunk's remembered structure, back to front (EchoPainter.begin with the MEMORY look comes first).
local function drawStructure(drawing)
    local solids = solidsOf(drawing)
    if solids == nil then
        return
    end
    for i = 1, #solids do
        if LinePainter.remaining() <= 0 then
            return
        end
        local s = solids[i]
        if not failedKinds[s.from] then
            drawingKind = s.from
            EchoPainter.solid(s, s.fam or 1)
        end
    end
    drawingKind = nil
end

-- Exposed for unit tests only.
MemoryRenderer._drawStructure = drawStructure
MemoryRenderer._newFrame = function()
    builtThisFrame = 0
end

---Path links; solid when dash is nil.
local function drawLinks(links, color, dash, gap)
    for i = 1, #links do
        local l = links[i]
        local ax, ay = Projection.toScreen(proj, l[1], l[2], l[5])
        local bx, by = Projection.toScreen(proj, l[3], l[4], l[5])
        LinePainter.style(color[1], color[2], color[3], Config.memory.alpha * l[6])
        if dash == nil then
            LinePainter.line(ax, ay, bx, by)
        else
            LinePainter.dashed(ax, ay, bx, by, dash, gap)
        end
    end
end

-- Chunks around the player: nearest first to choose what fits the budget, then back to front to draw.
local order = {}
local chosen = {}

local function nearer(a, b)
    return a[3] < b[3]
end

local function behind(a, b)
    if a[1] + a[2] ~= b[1] + b[2] then
        return a[1] + a[2] < b[1] + b[2]
    end
    return a[1] < b[1]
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
            entry[1], entry[2], entry[3], entry[4] = pcx + dx, pcy + dy, dx * dx + dy * dy, nil
        end
    end
    for i = count + 1, #order do
        order[i] = nil
    end
    table.sort(order, nearer)
    -- The nearest chunks that fit the budget, then drawn back to front so nearer structure hides what is behind it.
    local spent, picked = 0, 0
    for i = 1, count do
        local entry = order[i]
        local drawing = map:drawing(entry[1], entry[2], z, settings.showFrom)
        if (#drawing.edges > 0 or #drawing.objects > 0) and solidsOf(drawing) ~= nil then
            if spent + drawing.cost > settings.maxDrawsPerFrame and picked > 0 then
                break
            end
            spent = spent + drawing.cost
            entry[4] = drawing
            picked = picked + 1
            chosen[picked] = entry
        end
    end
    for i = picked + 1, #chosen do
        chosen[i] = nil
    end
    table.sort(chosen, behind)
    local budget = math.floor(settings.maxDrawsPerFrame * HARD_CAP)
    LinePainter.begin(budget)
    LinePainter.clipTo(playerIndex)
    EchoPainter.leaveRoomForText(player, proj)
    EchoPainter.begin(proj, px, py, EchoPainter.MEMORY)
    for i = 1, picked do
        drawStructure(chosen[i][4])
    end
    MemoryRenderer.stats.chunks = MemoryRenderer.stats.chunks + picked
    drawnAt[playerIndex] = frame
    local structureDraws = budget - LinePainter.remaining()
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
    return structureDraws + settings.maxPathLinesPerFrame - LinePainter.remaining()
end

local function renderAll()
    frame = frame + 1
    local stats = MemoryRenderer.stats
    stats.chunks, stats.draws = 0, 0
    builtThisFrame = 0
    for playerIndex = 0, 3 do
        local player = Darkness.isActive(playerIndex) and getSpecificPlayer(playerIndex) or nil
        local map = player ~= nil and SpatialMemory.map(playerIndex) or nil
        if map ~= nil and not player:isDead() then
            stats.draws = stats.draws + renderPlayer(playerIndex, player, map)
        end
    end
end

-- The chunk the player is in and those around it, back to front.
local AROUND = {}
for dx = -1, 1 do
    for dy = -1, 1 do
        AROUND[#AROUND + 1] = { dx, dy }
    end
end
table.sort(AROUND, function(a, b) return behind(a, b) end)

local function redraw(player, map, p, depth, left, top, right, bottom)
    local px, py, pz = player:getX(), player:getY(), player:getZ()
    LinePainter.begin(REDRAW)
    LinePainter.clip(left, top, right - left, bottom - top)
    EchoPainter.leaveRoomForText(player, p)
    EchoPainter.begin(p, px, py, EchoPainter.MEMORY)
    local z = math.floor(pz)
    local cx, cy = math.floor(px / CHUNK), math.floor(py / CHUNK)
    for k = 1, #AROUND do
        local solids = map:drawing(cx + AROUND[k][1], cy + AROUND[k][2], z, Config.memory.showFrom).solids
        if solids ~= nil then -- only chunks drawn already: nothing is built here
            for i = 1, #solids do
                local s = solids[i]
                if s.depth > depth and not failedKinds[s.from] then
                    local x, y = EchoSolids.anchor(s)
                    if math.abs(x - px) < NEAR and math.abs(y - py) < NEAR then
                        EchoPainter.solid(s, s.fam or 1)
                    end
                end
            end
        end
    end
end

---Draws again, over the player's own figure, the remembered structure that stands in front of them near them
---(design D10), only inside the rectangle the figure was drawn in. `depth` as EchoSolids counts it. A failure switches
---only this off, logged once.
function MemoryRenderer.redrawInFront(playerIndex, player, depth, left, top, right, bottom)
    local map, p = SpatialMemory.map(playerIndex), projections[playerIndex]
    if failed or redrawFailed or map == nil or p == nil or drawnAt[playerIndex] ~= frame then
        return -- their memory was not drawn this frame: nothing to draw again
    end
    local ok, err = pcall(redraw, player, map, p, depth, left, top, right, bottom)
    if not ok then
        redrawFailed = true
        Log.error("drawing memory again in front of the player failed and is switched off: " .. tostring(err))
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
        if LinePainter.drawFailed() then
            if LinePainter.fallBack() then
                Log.warn("memory drawing with " .. mode .. " failed (" .. tostring(err) .. "); switching to "
                    .. LinePainter.modeName())
            else
                failed = true
                Log.error("memory drawing failed with every way of drawing and is switched off: " .. tostring(err))
            end
        elseif drawingKind ~= nil then
            failedKinds[drawingKind] = true
            Log.error("remembered " .. drawingKind .. " shapes failed and are no longer drawn: " .. tostring(err))
        else
            failed = true
            Log.error("memory drawing failed and is switched off: " .. tostring(err))
        end
        drawingKind = nil
    end
end

return MemoryRenderer
