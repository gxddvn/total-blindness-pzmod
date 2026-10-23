---Turns an echolocation snapshot (EcholocationScan) into the abstract shapes the blind player perceives (spec v3):
---never the game's own image, only simplified geometry built from what the pulse detected. EchoPainter draws them.
---  * walls and fences: runs of neighbouring edges on one line, drawn as striped planes and rows of posts;
---  * doors (open or closed) and windows: single edges, drawn as frames; barricades (heard only) as planks;
---  * furniture and other blocking objects, trees, stairs: one square each, drawn as outlined volumes;
---  * vehicles: their footprints, drawn as wireframes;
---  * characters: skeletal silhouettes where and as they were at the pulse.
---A shape appears when the wave front reaches it: a run only up to where the front has come (visibleParts).
---Walls, doors and windows on the camera's side of the player who perceives the pulse (south or east of them) are
---marked `cut`: they are drawn low, as the game itself cuts away the walls in front of the player, so they never hide
---the view.
---Pure Lua: no game calls.
local ObjectKinds = require("TotalBlindness/ObjectKinds")

local EchoShapes = {}

-- Poses of a character's silhouette.
EchoShapes.STAND = "stand"
EchoShapes.WALK = "walk"
EchoShapes.ATTACK = "attack"
EchoShapes.CRAWL = "crawl"
EchoShapes.SIT = "sit"
EchoShapes.LIE_BACK = "lieback"   -- on the floor (knocked down, or lying still): on its back
EchoShapes.LIE_FRONT = "liefront" -- or on its front
EchoShapes.STAGGER = "stagger"    -- a zombie reeling back from a blow or a shove
EchoShapes.FALL = "fall"          -- a zombie going down, knocked off its feet or killed

-- Shape kinds.
EchoShapes.WALL = "wall"
EchoShapes.FENCE = "fence"
EchoShapes.DOOR = "door"
EchoShapes.WINDOW = "window"
EchoShapes.BARRICADE = "barricade"
EchoShapes.BOX = "box"
EchoShapes.TREE = "tree"
EchoShapes.STAIRS = "stairs"
EchoShapes.VEHICLE = "vehicle"
EchoShapes.FIGURE = "figure"

-- Characters a figure can be (GeometryScanner's kinds).
EchoShapes.ZOMBIE = "zombie"
EchoShapes.ANIMAL = "animal"
EchoShapes.PERSON = "person"

-- Scanner kinds that become runs, and the rest.
local RUN_KINDS = { wall = EchoShapes.WALL, fence = EchoShapes.FENCE }
local EDGE_KINDS = { door = EchoShapes.DOOR, window = EchoShapes.WINDOW }
local SQUARE_KINDS = { object = EchoShapes.BOX, tree = EchoShapes.TREE, stairs = EchoShapes.STAIRS }
local CHARACTER_KINDS = { zombie = true, animal = true, person = true }

-- Animal heights (floor levels) by the game's animal types (IsoAnimal:getAnimalType; AnimalDefinitions in
-- shared/Definitions/animal/). Breeds extend a type ("cowangus", "henleghorn"), so the longest matching start wins:
-- "rabdoe" is a rabbit, not a deer, and "turkeyhen" a turkey. Young animals have their own types.
local ANIMAL_HEIGHTS = {
    bull = 0.8, cow = 0.75, cowcalf = 0.5,
    buck = 0.75, doe = 0.65, fawn = 0.4,
    boar = 0.5, sow = 0.45, piglet = 0.25,
    ram = 0.5, ewe = 0.45, lamb = 0.3,
    gobblers = 0.32, turkeyhen = 0.28, turkeypoult = 0.15,
    cockerel = 0.25, hen = 0.22, chick = 0.12,
    rabbuck = 0.18, rabdoe = 0.18, rabkitten = 0.1,
    raccoonboar = 0.25, raccoonsow = 0.25, raccoonkit = 0.15,
    rat = 0.08, ratfemale = 0.08, ratbaby = 0.05,
    mouse = 0.06, mousefemale = 0.06, mousepups = 0.04,
}
local ANIMAL_TYPES = {} -- the types above, longest first
for name in pairs(ANIMAL_HEIGHTS) do
    ANIMAL_TYPES[#ANIMAL_TYPES + 1] = name
end
table.sort(ANIMAL_TYPES, function(a, b)
    if #a ~= #b then
        return #a > #b
    end
    return a < b
end)
local ANIMAL_DEFAULT = 0.4
local BABY_SCALE = 0.6

---Pure: an animal's silhouette height from its type (IsoAnimal:getAnimalType). An unknown type gets a middling size,
---smaller when the animal is young.
function EchoShapes.animalHeight(animalType, baby)
    if type(animalType) == "string" then
        local lower = string.lower(animalType)
        for i = 1, #ANIMAL_TYPES do
            local name = ANIMAL_TYPES[i]
            if string.sub(lower, 1, #name) == name then
                return ANIMAL_HEIGHTS[name]
            end
        end
    end
    return baby and ANIMAL_DEFAULT * BABY_SCALE or ANIMAL_DEFAULT
end

---Pure: whether a plane on the line x = line (vertical) or y = line lies on the camera's side of (ox, oy). The
---camera looks from the south-east, so that is east or south of it.
function EchoShapes.facesCamera(vertical, line, ox, oy)
    if vertical then
        return line > ox
    end
    return line > oy
end

local function distanceTo(ox, oy, x, y)
    local dx, dy = x - ox, y - oy
    return math.sqrt(dx * dx + dy * dy)
end

---Merges the edges of one kind that continue each other on one line into runs { x1, y1, x2, y2, z }.
local function mergeRuns(edges)
    table.sort(edges, function(a, b)
        if a.vertical ~= b.vertical then
            return a.vertical
        end
        if a.line ~= b.line then
            return a.line < b.line
        end
        return a.from < b.from
    end)
    local runs, run = {}, nil
    for i = 1, #edges do
        local e = edges[i]
        if run ~= nil and run.vertical == e.vertical and run.line == e.line and run.to == e.from then
            run.to = e.to
        else
            run = { vertical = e.vertical, line = e.line, from = e.from, to = e.to, z = e.z }
            runs[#runs + 1] = run
        end
    end
    for i = 1, #runs do
        local r = runs[i]
        if r.vertical then
            r.x1, r.y1, r.x2, r.y2 = r.line, r.from, r.line, r.to
        else
            r.x1, r.y1, r.x2, r.y2 = r.from, r.line, r.to, r.line
        end
    end
    return runs
end

---The shapes of a snapshot, nearest first: { kind, dist, ... } with the geometry each kind needs.
---@param snapshot table { x, y, z, viewX, viewY, shapes, entities, vehicles } from EcholocationScan.capture:
---  distances are measured from where the pulse was sent (x, y), cuts from who perceives it (viewX, viewY)
---@return table shapes
function EchoShapes.build(snapshot)
    local ox, oy = snapshot.x, snapshot.y
    local vx, vy = snapshot.viewX or ox, snapshot.viewY or oy
    local out = {}
    local runEdges = { wall = {}, fence = {} }
    local shapes = snapshot.shapes or {}
    for i = 1, #shapes do
        local s = shapes[i]
        if RUN_KINDS[s.kind] then
            local vertical = s.x1 == s.x2
            local list = runEdges[s.kind]
            list[#list + 1] = { vertical = vertical, line = vertical and s.x1 or s.y1,
                from = vertical and math.min(s.y1, s.y2) or math.min(s.x1, s.x2),
                to = vertical and math.max(s.y1, s.y2) or math.max(s.x1, s.x2), z = s.z }
        elseif EDGE_KINDS[s.kind] then
            local vertical = s.x1 == s.x2
            out[#out + 1] = { kind = EDGE_KINDS[s.kind], dist = s.dist, x1 = s.x1, y1 = s.y1, x2 = s.x2, y2 = s.y2,
                z = s.z, open = s.open == true,
                cut = EchoShapes.facesCamera(vertical, vertical and s.x1 or s.y1, vx, vy) }
        elseif SQUARE_KINDS[s.kind] then
            out[#out + 1] = { kind = SQUARE_KINDS[s.kind], dist = s.dist, x = s.x, y = s.y, z = s.z,
                category = s.category, facing = s.facing, detail = s.detail, extent = s.extent, stairs = s.stairs,
                piece = s.piece }
        end
    end
    for kind, edges in pairs(runEdges) do
        local runs = mergeRuns(edges)
        for i = 1, #runs do
            local r = runs[i]
            -- A run appears from its nearest point: the distance to the closest point of its segment.
            local dist = EchoShapes.nearestDistance(r.x1, r.y1, r.x2, r.y2, ox, oy)
            out[#out + 1] = { kind = RUN_KINDS[kind], dist = dist, x1 = r.x1, y1 = r.y1, x2 = r.x2, y2 = r.y2,
                z = r.z, cut = EchoShapes.facesCamera(r.vertical, r.line, vx, vy) }
        end
    end
    local vehicles = snapshot.vehicles or {}
    for i = 1, #vehicles do
        local v = vehicles[i]
        out[#out + 1] = { kind = EchoShapes.VEHICLE, dist = v.dist, corners = v.corners, z = v.z, cx = v.cx,
            cy = v.cy }
    end
    local entities = snapshot.entities or {}
    for i = 1, #entities do
        local figure = EchoShapes.figure(entities[i])
        if figure ~= nil then
            out[#out + 1] = figure
        end
    end
    table.sort(out, function(a, b) return a.dist < b.dist end)
    return out
end

---Pure: a character's figure from its record (EcholocationScan.character), or nil for anything else.
---@param e table { kind, x, y, z, dist, fx, fy, pose, height, object }
---@return table|nil
function EchoShapes.figure(e)
    if not CHARACTER_KINDS[e.kind] then
        return nil
    end
    return { kind = EchoShapes.FIGURE, dist = e.dist or 0, character = e.kind, x = e.x, y = e.y, z = e.z, fx = e.fx,
        fy = e.fy, pose = e.pose, height = e.height, object = e.object }
end

---Pure: the distance from (px, py) to the nearest point of the segment (x1, y1)-(x2, y2).
function EchoShapes.nearestDistance(x1, y1, x2, y2, px, py)
    local dx, dy = x2 - x1, y2 - y1
    local lengthSq = dx * dx + dy * dy
    local t = lengthSq > 0 and math.max(0, math.min(1, ((px - x1) * dx + (py - y1) * dy) / lengthSq)) or 0
    return distanceTo(px, py, x1 + dx * t, y1 + dy * t)
end

---Pure: the part [t0, t1] (0..1 along the segment) inside the circle (cx, cy, r), or nil when none is.
function EchoShapes.inside(x1, y1, x2, y2, cx, cy, r)
    local dx, dy = x2 - x1, y2 - y1
    local fx, fy = x1 - cx, y1 - cy
    local a = dx * dx + dy * dy
    if a == 0 then
        return (fx * fx + fy * fy <= r * r) and 0 or nil, 1
    end
    local b = 2 * (fx * dx + fy * dy)
    local c = fx * fx + fy * fy - r * r
    local disc = b * b - 4 * a * c
    if disc < 0 then
        return nil
    end
    local root = math.sqrt(disc)
    local t0 = math.max(0, (-b - root) / (2 * a))
    local t1 = math.min(1, (-b + root) / (2 * a))
    if t0 >= t1 then
        return nil
    end
    return t0, t1
end

---Pure: the parts of a segment to draw for one snapshot, as a flat list t0, t1, t0, t1 ... (0..1 along it): inside
---the snapshot's own front (from its origin), and with `swept`, outside the new pulse's front (from the new origin),
---where an older picture still shows during a sweep (Pulse.layers).
---@param swept table|nil { originX, originY, currentFront }
function EchoShapes.visibleParts(x1, y1, x2, y2, ox, oy, front, swept, out)
    out = out or {}
    for i = #out, 1, -1 do
        out[i] = nil
    end
    local a, b = EchoShapes.inside(x1, y1, x2, y2, ox, oy, front)
    if a == nil then
        return out
    end
    if swept == nil then
        out[1], out[2] = a, b
        return out
    end
    local c, d = EchoShapes.inside(x1, y1, x2, y2, swept.originX, swept.originY, swept.currentFront)
    if c == nil or d <= a or c >= b then
        out[1], out[2] = a, b
        return out
    end
    local n = 0
    if c > a then
        out[n + 1], out[n + 2] = a, c
        n = n + 2
    end
    if d < b then
        out[n + 1], out[n + 2] = d, b
    end
    return out
end

---@return table the drawing parameters of a box's category (ObjectKinds.SHAPES), or the default block
function EchoShapes.boxShape(category)
    return ObjectKinds.shape(category) or EchoShapes.DEFAULT_BOX
end

EchoShapes.DEFAULT_BOX = { height = 0.5, inset = 0.1 }

return EchoShapes
