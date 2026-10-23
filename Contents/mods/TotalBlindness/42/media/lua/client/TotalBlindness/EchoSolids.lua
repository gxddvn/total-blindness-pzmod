---The solids of echolocation's look G (design D8, docs/concept/): every shape a pulse detected (EchoShapes), every
---remembered thing (MemoryRenderer) and every recognized sound's source becomes a few simple volumes, built once, which
---EchoPainter draws back to front as black faces carrying the screen's level rows, with thin outlines. Pure Lua.
---  * walls: one thin slab per tile of a run, so nearer things sort in front of the part of the wall behind them;
---    doorways: posts and the wall over them, the leaf open into its square or closed across it; windows: the wall
---    under and over a pane; fences: posts and two rails; barricades: planks;
---  * furniture by kind (ObjectKinds), turned the way it faces; outside (design D16) poles as thin posts, bushes as
---    crowns on the ground, stones as rounded lumps (a boulder once over all its squares), trash as low heaps,
---    gravestones as slabs; trees: a trunk under a crown; stairs: steps;
---    vehicles: a body on wheels under a glass cabin; characters: their silhouette, drawn on screen by EchoPainter.
---Solids on a wall line (walls, doorways, windows) are cut low when they stand on the camera's side of whoever looks,
---decided while drawing (a pulse's origin, or the player for memory and sounds), as the game cuts away the walls in
---front of the player.
---Records, sorted back to front by `depth`; `from` is the kind of shape each was built from (a failing kind of
---shape is switched off alone), `cost` an upper bound of the lines and quads drawing it takes:
---  prism  { kind, from, n, xs, ys, tx?, ty?, z0, z1, cx, cy, depth, dist, fam, seen, nx, ny, skipFace?, skipV?,
---           cutV?, cutLine?, cutTop?, glass?, thinTop?, dashWhenCut?, decals?, burners?, wheels?, cost }
---           (seen: the sides the camera sees; cutV/cutLine: the wall line it stands on; cutTop: its height when cut,
---           nil: gone when cut; thinTop: a top too narrow for a fill and rows; wheels: where along the long
---           sides wheels stand)
---  glass  { kind, from, ax, ay, bx, by, z0, z1, depth, dist, fam, cutV, cutLine, cost }
---  crown  { kind, from, x, y, z, r, rise?, seed, depth, dist, fam, cost } (rise: how much taller than a tree's it is)
---  figure { kind, from, shape, depth, dist, cost }
---Decals are lines on a face: { x1, y1, z1, x2, y2, z2, nx, ny, width, alpha, minDetail } (nx nil: on a top).
local EchoShapes = require("TotalBlindness/EchoShapes")

local EchoSolids = {}

EchoSolids.PRISM = "prism"
EchoSolids.GLASS = "glass"
EchoSolids.CROWN = "crown"
EchoSolids.FIGURE = "figure"

-- Sizes in tiles, heights in floor levels.
local WALL = 0.07                         -- wall thickness
local CUT = 0.3                           -- height of what is cut low on the camera's side
local DOOR_TOP, SILL, LINTEL = 0.85, 0.35, 0.85
local POST, FRAME, LEAF = 0.07, 0.05, 0.045
local SWING_ALONG, SWING_ACROSS, LEAF_LENGTH = 0.26, 0.97, 0.82 -- an open leaf stands at 75 degrees to its doorway
local FENCE_STEP, FENCE_POST, FENCE_TOP = 0.5, 0.06, 0.55
local RAILS = { { 0.4, 0.46 }, { 0.15, 0.21 } }
local PLANK = 0.035                       -- half a barricade plank's height
local TRUNK, TRUNK_TOP, CROWN_AT = 0.085, 1.1, 1.38
local THIN = 0.15                          -- a top narrower than this is only outlined
local SLICES = 3                           -- a vehicle's body and cabin, in slices along its length
local TWO_PI = 2 * math.pi

-- One build at a time: where distances are measured from, whether it is memory, the output, the shape's own values.
local originX, originY, memory, out, shapeDist, shapeFam, shapeKind

local function floorOf(z)
    return math.floor(z + 1e-6)
end

local function distanceTo(x, y)
    if originX == nil then
        return shapeDist
    end
    local dx, dy = x - originX, y - originY
    return math.sqrt(dx * dx + dy * dy)
end

local function distanceToSegment(x1, y1, x2, y2)
    if originX == nil then
        return shapeDist
    end
    return EchoShapes.nearestDistance(x1, y1, x2, y2, originX, originY)
end

---A prism: the convex floor polygon (xs, ys) raised from z0 to z1, optionally to a smaller top (extra.tx, extra.ty).
local function prism(xs, ys, z0, z1, extra)
    local n = #xs
    local cx, cy = 0, 0
    for i = 1, n do
        cx, cy = cx + xs[i], cy + ys[i]
    end
    cx, cy = cx / n, cy / n
    local seen, nxs, nys = {}, {}, {}
    for i = 1, n do
        local j = i % n + 1
        local nx, ny = ys[j] - ys[i], xs[i] - xs[j]
        if nx * ((xs[i] + xs[j]) / 2 - cx) + ny * ((ys[i] + ys[j]) / 2 - cy) < 0 then
            nx, ny = -nx, -ny
        end
        local length = math.sqrt(nx * nx + ny * ny)
        if length > 0 then
            nx, ny = nx / length, ny / length
        end
        nxs[i], nys[i] = nx, ny
        seen[i] = nx + ny > 1e-6 -- the camera looks from the south-east
    end
    local level = floorOf(z0)
    local minX, maxX, minY, maxY = xs[1], xs[1], ys[1], ys[1]
    for i = 2, n do
        minX, maxX = math.min(minX, xs[i]), math.max(maxX, xs[i])
        minY, maxY = math.min(minY, ys[i]), math.max(maxY, ys[i])
    end
    local p = { kind = EchoSolids.PRISM, from = shapeKind, n = n, xs = xs, ys = ys, z0 = z0, z1 = z1, cx = cx,
        cy = cy, thinTop = math.min(maxX - minX, maxY - minY) < THIN or nil,
        depth = level * 1000 + cx + cy + 0.3 * (z0 - level), seen = seen, nx = nxs, ny = nys, dist = shapeDist,
        fam = shapeFam }
    if extra ~= nil then
        for k, v in pairs(extra) do
            p[k] = v
        end
    end
    out[#out + 1] = p
    return p
end

local function box(x0, y0, x1, y1, z0, z1, extra)
    return prism({ x0, x1, x1, x0 }, { y0, y0, y1, y1 }, z0, z1, extra)
end

local function decal(p, x1, y1, z1, x2, y2, z2, nx, ny, width, alpha, minDetail)
    if memory then
        return -- memory is plain
    end
    p.decals = p.decals or {}
    p.decals[#p.decals + 1] = { x1, y1, z1, x2, y2, z2, nx, ny, width, alpha, minDetail }
end

---The thin slab of a wall-line edge (x, y) along x (horizontal) or along y.
local function slab(horizontal, x, y)
    if horizontal then
        return x, y - WALL / 2, x + 1, y + WALL / 2
    end
    return x - WALL / 2, y, x + WALL / 2, y + 1
end

-- Walls, doorways, windows, fences, barricades -----------------------------------------------------------------------

local function wallRun(s)
    local horizontal = s.y1 == s.y2
    local from = horizontal and math.min(s.x1, s.x2) or math.min(s.y1, s.y2)
    local length = horizontal and math.abs(s.x2 - s.x1) or math.abs(s.y2 - s.y1)
    local line = horizontal and s.y1 or s.x1
    for k = 0, length - 1 do
        local x, y = horizontal and from + k or s.x1, horizontal and s.y1 or from + k
        local x0, y0, x1, y1 = slab(horizontal, x, y)
        local before, after = k > 0 or s.openStart == true, k < length - 1 or s.openEnd == true
        local skipFace, skipV
        if before or after then
            skipFace, skipV = {}, {}
            -- Corners 1..4 are (x0, y0), (x1, y0), (x1, y1), (x0, y1); face i runs from corner i to the next.
            if horizontal then
                if before then skipFace[4], skipV[1], skipV[4] = true, true, true end
                if after then skipFace[2], skipV[2], skipV[3] = true, true, true end
            else
                if before then skipFace[1], skipV[1], skipV[2] = true, true, true end
                if after then skipFace[3], skipV[3], skipV[4] = true, true, true end
            end
        end
        box(x0, y0, x1, y1, s.z, s.z + 1, { skipFace = skipFace, skipV = skipV, cutV = not horizontal,
            cutLine = line, cutTop = CUT,
            dist = distanceToSegment(x, y, horizontal and x + 1 or x, horizontal and y or y + 1) })
    end
end

local function doorway(s)
    local horizontal = s.y1 == s.y2
    local line = horizontal and s.y1 or s.x1
    local x0, y0, x1, y1 = slab(horizontal, s.x1, s.y1)
    box(x0, y0, x1, y1, s.z + DOOR_TOP, s.z + 1, { cutV = not horizontal, cutLine = line })
    local post = { cutV = not horizontal, cutLine = line, cutTop = CUT }
    if horizontal then
        box(x0, y0 - 0.01, x0 + POST, y1 + 0.01, s.z, s.z + DOOR_TOP, post)
        box(x1 - POST, y0 - 0.01, x1, y1 + 0.01, s.z, s.z + DOOR_TOP, post)
    else
        box(x0 - 0.01, y0, x1 + 0.01, y0 + POST, s.z, s.z + DOOR_TOP, post)
        box(x0 - 0.01, y1 - POST, x1 + 0.01, y1, s.z, s.z + DOOR_TOP, post)
    end
    if memory then
        return -- memory keeps the doorway, not the leaf
    end
    local ux, uy = horizontal and 1 or 0, horizontal and 0 or 1
    local leaf, along, nx, ny
    if s.open then
        -- Hinged at the first end, swung into the square the doorway belongs to (south of one along x, east of one
        -- along y).
        local hx, hy = s.x1 + ux * POST, s.y1 + uy * POST
        local ex = hx + (ux * SWING_ALONG + uy * SWING_ACROSS) * LEAF_LENGTH
        local ey = hy + (uy * SWING_ALONG + ux * SWING_ACROSS) * LEAF_LENGTH
        local dx, dy = ex - hx, ey - hy
        local length = math.sqrt(dx * dx + dy * dy)
        nx, ny = -dy / length, dx / length
        local tx, ty = nx * LEAF / 2, ny * LEAF / 2
        leaf = prism({ hx + tx, ex + tx, ex - tx, hx - tx }, { hy + ty, ey + ty, ey - ty, hy - ty }, s.z,
            s.z + DOOR_TOP, post)
        along = function(t, side, z)
            return hx + dx * t + side * tx, hy + dy * t + side * ty, s.z + z
        end
    else
        if horizontal then
            leaf = box(x0 + POST, s.y1 - LEAF / 2, x1 - POST, s.y1 + LEAF / 2, s.z, s.z + DOOR_TOP, post)
        else
            leaf = box(s.x1 - LEAF / 2, y0 + POST, s.x1 + LEAF / 2, y1 - POST, s.z, s.z + DOOR_TOP, post)
        end
        nx, ny = uy, ux -- the side the camera sees: +y of a doorway along x, +x of one along y
        local tx, ty = nx * LEAF / 2, ny * LEAF / 2
        along = function(t, side, z)
            return s.x1 + ux * t + side * tx, s.y1 + uy * t + side * ty, s.z + z
        end
    end
    -- Panels and a handle on both sides; the painter shows those on the side it sees.
    for side = -1, 1, 2 do
        for _, rows in ipairs({ { 0.08, 0.38 }, { 0.46, 0.77 } }) do
            local corners = { { 0.2, rows[1] }, { 0.8, rows[1] }, { 0.8, rows[2] }, { 0.2, rows[2] } }
            for i = 1, 4 do
                local a, b = corners[i], corners[i % 4 + 1]
                local x1a, y1a, z1a = along(a[1], side, a[2])
                local x2a, y2a, z2a = along(b[1], side, b[2])
                decal(leaf, x1a, y1a, z1a, x2a, y2a, z2a, side * nx, side * ny, 1, 0.45, 3)
            end
        end
        local hx1, hy1, hz1 = along(0.86, side, 0.4)
        local hx2, hy2, hz2 = along(0.86, side, 0.45)
        decal(leaf, hx1, hy1, hz1, hx2, hy2, hz2, side * nx, side * ny, 2, 0.9, 1)
    end
end

local function window(s)
    local horizontal = s.y1 == s.y2
    local line = horizontal and s.y1 or s.x1
    local x0, y0, x1, y1 = slab(horizontal, s.x1, s.y1)
    local onLine = { cutV = not horizontal, cutLine = line }
    box(x0, y0, x1, y1, s.z, s.z + SILL, { cutV = not horizontal, cutLine = line, cutTop = CUT, dashWhenCut = true })
    box(x0, y0, x1, y1, s.z + LINTEL, s.z + 1, onLine)
    if horizontal then
        box(x0, y0, x0 + FRAME, y1, s.z + SILL, s.z + LINTEL, onLine)
        box(x1 - FRAME, y0, x1, y1, s.z + SILL, s.z + LINTEL, onLine)
    else
        box(x0, y0, x1, y0 + FRAME, s.z + SILL, s.z + LINTEL, onLine)
        box(x0, y1 - FRAME, x1, y1, s.z + SILL, s.z + LINTEL, onLine)
    end
    local level = floorOf(s.z)
    out[#out + 1] = { kind = EchoSolids.GLASS, from = shapeKind,
        ax = horizontal and s.x1 + FRAME or s.x1, ay = horizontal and s.y1 or s.y1 + FRAME,
        bx = horizontal and s.x1 + 1 - FRAME or s.x1, by = horizontal and s.y1 or s.y1 + 1 - FRAME,
        z0 = s.z + SILL, z1 = s.z + LINTEL, cutV = not horizontal, cutLine = line,
        depth = level * 1000 + s.x1 + s.y1 + 0.52, dist = shapeDist, fam = shapeFam }
end

local function barricade(s)
    local horizontal = s.y1 == s.y2
    local top = s.cut and CUT or DOOR_TOP
    local planks = (s.planks ~= nil and s.planks > 0) and s.planks or 3
    for k = 1, planks do
        local z = s.z + top * (k - 0.5) / planks
        if horizontal then
            box(s.x1 + 0.02, s.y1 - 0.03, s.x1 + 0.98, s.y1 + 0.03, z - PLANK, z + PLANK)
        else
            box(s.x1 - 0.03, s.y1 + 0.02, s.x1 + 0.03, s.y1 + 0.98, z - PLANK, z + PLANK)
        end
    end
end

local function fenceRun(s)
    local horizontal = s.y1 == s.y2
    local dx, dy = s.x2 - s.x1, s.y2 - s.y1
    local posts = math.max(1, math.floor(math.sqrt(dx * dx + dy * dy) / FENCE_STEP + 0.5))
    local half = FENCE_POST / 2
    for k = 0, posts do
        local x, y = s.x1 + dx * k / posts, s.y1 + dy * k / posts
        box(x - half, y - half, x + half, y + half, s.z, s.z + FENCE_TOP, { dist = distanceTo(x, y), thinTop = true })
    end
    for k = 0, posts - 1 do
        local xa, ya = s.x1 + dx * k / posts, s.y1 + dy * k / posts
        local xb, yb = s.x1 + dx * (k + 1) / posts, s.y1 + dy * (k + 1) / posts
        local extra = { dist = distanceTo((xa + xb) / 2, (ya + yb) / 2), thinTop = true }
        for _, rail in ipairs(RAILS) do
            if horizontal then
                box(math.min(xa, xb) + half, ya - 0.018, math.max(xa, xb) - half, ya + 0.018, s.z + rail[1],
                    s.z + rail[2], extra)
            else
                box(xa - 0.018, math.min(ya, yb) + half, xa + 0.018, math.max(ya, yb) - half, s.z + rail[1],
                    s.z + rail[2], extra)
            end
        end
    end
end

-- Furniture --------------------------------------------------------------------------------------------------------
-- Built in a local square where the front faces +v (south when facing S), then turned the way the tile faces.

local ROT = {
    S = function(u, v) return u, v end,
    N = function(u, v) return 1 - u, 1 - v end,
    E = function(u, v) return v, 1 - u end,
    W = function(u, v) return 1 - v, u end,
}
local ROT_NORMAL = {
    S = function(a, b) return a, b end,
    N = function(a, b) return -a, -b end,
    E = function(a, b) return b, -a end,
    W = function(a, b) return -b, a end,
}

-- Outdoor things (design D16) ----------------------------------------------------------------------------------------

-- A pseudo-random 0..1 for the i-th point of what stands at (a, b): the same at every pulse.
local function wobble(i, a, b)
    local v = math.sin(i * 12.9898 + a * 78.233 + b * 37.719) * 43758.5453
    return v - math.floor(v)
end

-- An n-gon around (cx, cy) with radii rx, ry times k, turned by `turn`; `rough` (0..1) roughens it, the same for the
-- same (a, b).
local function outline(cx, cy, rx, ry, k, n, turn, rough, a, b)
    local xs, ys = {}, {}
    for i = 1, n do
        local t = (i - 1) / n * TWO_PI + turn
        local w = rough > 0 and (1 - rough + rough * wobble(i, a, b)) or 1
        xs[i], ys[i] = cx + math.cos(t) * rx * k * w, cy + math.sin(t) * ry * k * w
    end
    return xs, ys
end

local POLE_HEIGHT = { tall = 1.6, sign = 0.95, short = 0.42 }
local POLE_RADIUS = { tall = 0.06, sign = 0.04, short = 0.05 }

-- A thin post: tall (a street lamp, a pylon's leg: a head on top), a sign (its plate, turned the way it faces), short
-- (a parking meter: a cap).
local function pole(s, F)
    local cx, cy, z = s.x + 0.5, s.y + 0.5, s.z
    local kind = POLE_HEIGHT[s.detail] ~= nil and s.detail or "tall"
    local r = POLE_RADIUS[kind]
    local xs, ys = outline(cx, cy, r, r, 1, 6, 0.3, 0)
    local txs, tys = outline(cx, cy, r, r, 0.75, 6, 0.3, 0)
    prism(xs, ys, z, z + POLE_HEIGHT[kind], { tx = txs, ty = tys, thinTop = true })
    if kind == "tall" then
        box(cx - 0.11, cy - 0.11, cx + 0.11, cy + 0.11, z + 1.6, z + 1.7)
    elseif kind == "sign" then
        F(0.3, 0.46, 0.7, 0.52, 0.95, 1.3)
    else
        F(0.42, 0.42, 0.58, 0.58, 0.42, 0.62)
    end
end

-- A bush or a hedge: a crown on the ground, rounder than a tree's, chest high when tall (EchoPainter.crown).
local function bush(s)
    local cx, cy = s.x + 0.5, s.y + 0.5
    local tall = s.detail == "tall"
    out[#out + 1] = { kind = EchoSolids.CROWN, from = shapeKind, x = cx, y = cy, z = s.z + (tall and 0.48 or 0.28),
        r = tall and 0.62 or 0.52, rise = tall and 1.64 or 1.25, seed = s.x * 7.3 + s.y * 3.1,
        depth = floorOf(s.z) * 1000 + cx + cy + 0.001, dist = shapeDist, fam = shapeFam }
end

local ROCK_HEIGHT = { large = 0.55, medium = 0.4, flat = 0.16 }
local ROCK_TIERS = { { 1, 0 }, { 0.94, 0.45 }, { 0.66, 0.85 }, { 0.3, 1 } } -- width, height at each tier's foot
local builtRocks = {} -- the boulders this build has made: each of their squares finds them

-- A stone: a rounded lump over all the squares a boulder takes (its extent), low and wide, narrowing in tiers to its
-- top, made once for all its squares. A flat rock, or one remembered (memory keeps no extent), on its own square.
local function rock(s)
    local e = s.extent
    local x0, y0, w, d = s.x, s.y, 1, 1
    if e ~= nil then
        x0, y0, w, d = e.x0, e.y0, e.w, e.h
    end
    local key = (x0 * 131072 + y0) * 64 + floorOf(s.z)
    if builtRocks[key] then
        return
    end
    builtRocks[key] = true
    local k = s.detail == "flat" and 0.44 or 0.47
    local h = ROCK_HEIGHT[s.detail] or ROCK_HEIGHT.medium
    local cx, cy, z, turn = x0 + w / 2, y0 + d / 2, s.z, x0 * 7.3 + y0 * 3.1
    for i = 1, #ROCK_TIERS - 1 do
        local foot, top = ROCK_TIERS[i], ROCK_TIERS[i + 1]
        local xs, ys = outline(cx, cy, w * k, d * k, foot[1], 9, turn, 0.16, x0, y0)
        local txs, tys = outline(cx, cy, w * k, d * k, top[1], 9, turn, 0.16, x0, y0)
        prism(xs, ys, z + h * foot[2], z + h * top[2], { tx = txs, ty = tys })
    end
end

local LITTER_HEAPS = { { -0.08, 0.04, 1, 0.07 }, { 0.12, -0.06, 0.75, 0.05 } } -- offset x, y, size, height

-- Trash on the ground: two low heaps.
local function litter(s)
    local cx, cy, z = s.x + 0.5, s.y + 0.5, s.z
    for i = 1, #LITTER_HEAPS do
        local heap = LITTER_HEAPS[i]
        local hx, hy = cx + heap[1], cy + heap[2]
        local xs, ys = outline(hx, hy, 0.24, 0.24, heap[3], 6, s.x + s.y, 0.4, s.x + i, s.y)
        local txs, tys = outline(hx, hy, 0.24, 0.24, heap[3] * 0.5, 6, s.x + s.y, 0.4, s.x + i, s.y)
        prism(xs, ys, z, z + heap[4], { tx = txs, ty = tys })
    end
end

local function furniture(s)
    local known = ROT[s.facing] ~= nil
    local facing = known and s.facing or "S"
    local R, RN = ROT[facing], ROT_NORMAL[facing]
    local x, y, z = s.x, s.y, s.z
    local function F(u0, v0, u1, v1, z0, z1)
        local ax, ay = R(u0, v0)
        local bx, by = R(u1, v1)
        return box(x + math.min(ax, bx), y + math.min(ay, by), x + math.max(ax, bx), y + math.max(ay, by), z + z0,
            z + z1)
    end
    local function W(u, v, h)
        local px, py = R(u, v)
        return x + px, y + py, z + h
    end
    local fnx, fny = RN(0, 1) -- the front
    local snx, sny = RN(1, 0) -- the +u side
    local function line(p, u1, v1, h1, u2, v2, h2, nx, ny, width, alpha, minDetail)
        local x1, y1, z1 = W(u1, v1, h1)
        local x2, y2, z2 = W(u2, v2, h2)
        decal(p, x1, y1, z1, x2, y2, z2, nx, ny, width, alpha, minDetail)
    end
    local function rect(p, u1, v1, h1, u2, v2, h2, nx, ny, alpha, minDetail) -- on a front (v fixed) or a top (h fixed)
        if h1 == h2 then
            line(p, u1, v1, h1, u2, v1, h1, nx, ny, 1, alpha, minDetail)
            line(p, u2, v1, h1, u2, v2, h1, nx, ny, 1, alpha, minDetail)
            line(p, u2, v2, h1, u1, v2, h1, nx, ny, 1, alpha, minDetail)
            line(p, u1, v2, h1, u1, v1, h1, nx, ny, 1, alpha, minDetail)
        else
            line(p, u1, v1, h1, u2, v1, h1, nx, ny, 1, alpha, minDetail)
            line(p, u2, v1, h1, u2, v1, h2, nx, ny, 1, alpha, minDetail)
            line(p, u2, v1, h2, u1, v1, h2, nx, ny, 1, alpha, minDetail)
            line(p, u1, v1, h2, u1, v1, h1, nx, ny, 1, alpha, minDetail)
        end
    end
    local category = s.category
    if category == "table" then
        for _, leg in ipairs({ { 0.09, 0.1 }, { 0.09, 0.84 }, { 0.85, 0.1 }, { 0.85, 0.84 } }) do
            F(leg[1], leg[2], leg[1] + 0.06, leg[2] + 0.06, 0, 0.38)
        end
        local top = F(0.04, 0.06, 0.96, 0.94, 0.38, 0.43)
        line(top, 0.08, 0.36, 0.43, 0.92, 0.36, 0.43, nil, nil, 1, 0.28, 3)
        line(top, 0.08, 0.64, 0.43, 0.92, 0.64, 0.43, nil, nil, 1, 0.28, 3)
    elseif category == "seat" then
        for _, leg in ipairs({ { 0.22, 0.24 }, { 0.72, 0.24 }, { 0.22, 0.72 }, { 0.72, 0.72 } }) do
            F(leg[1], leg[2], leg[1] + 0.055, leg[2] + 0.055, 0, 0.22)
        end
        F(0.2, 0.22, 0.8, 0.8, 0.22, 0.27)
        if known then
            F(0.2, 0.2, 0.8, 0.27, 0.27, 0.64) -- the back, away from where it faces; none rather than a wrong one
        end
    elseif category == "couch" then
        if known then
            F(0.06, 0.06, 0.94, 0.3, 0, 0.55)
            local seat = F(0.06, 0.3, 0.94, 0.94, 0, 0.25)
            line(seat, 0.5, 0.32, 0.25, 0.5, 0.92, 0.25, nil, nil, 1, 0.3, 3)
        else
            F(0.06, 0.06, 0.94, 0.94, 0, 0.28)
        end
    elseif category == "bed" then
        local mattress = F(0.04, 0.04, 0.96, 0.96, 0, 0.3)
        line(mattress, 0.04, 0.5, 0.3, 0.96, 0.5, 0.3, nil, nil, 1, 0.3, 3)
    elseif category == "counter" then
        local body = F(0.04, 0.1, 0.96, 0.92, 0, 0.46)
        F(0.02, 0.05, 0.98, 0.98, 0.46, 0.5)
        if known then
            line(body, 0.5, 0.92, 0.04, 0.5, 0.92, 0.34, fnx, fny, 1, 0.5, 3)
            line(body, 0.06, 0.92, 0.38, 0.94, 0.92, 0.38, fnx, fny, 1, 0.5, 3)
            line(body, 0.42, 0.92, 0.2, 0.42, 0.92, 0.26, fnx, fny, 2, 0.8, 3)
            line(body, 0.58, 0.92, 0.2, 0.58, 0.92, 0.26, fnx, fny, 2, 0.8, 3)
        end
    elseif category == "appliance" then
        local body = F(0.06, 0.1, 0.94, 0.92, 0, 0.48)
        if known then
            F(0.06, 0.08, 0.94, 0.17, 0.48, 0.64)
            rect(body, 0.16, 0.92, 0.06, 0.84, 0.92, 0.32, fnx, fny, 0.6, 3)
            line(body, 0.2, 0.92, 0.37, 0.8, 0.92, 0.37, fnx, fny, 2, 0.8, 3)
        end
        if s.detail == "stove" then
            body.burners = {}
            for _, b in ipairs({ { 0.32, 0.38 }, { 0.68, 0.38 }, { 0.32, 0.72 }, { 0.68, 0.72 } }) do
                local bx, by, bz = W(b[1], b[2], 0.48)
                body.burners[#body.burners + 1] = { bx, by, bz, 0.12 }
            end
        end
    elseif category == "tall" then
        local body = F(0.08, 0.12, 0.92, 0.9, 0, 0.95)
        if known then
            line(body, 0.08, 0.9, 0.62, 0.92, 0.9, 0.62, fnx, fny, 1, 0.6, 1)
            line(body, 0.82, 0.9, 0.4, 0.82, 0.9, 0.55, fnx, fny, 2, 0.85, 3)
            line(body, 0.82, 0.9, 0.68, 0.82, 0.9, 0.85, fnx, fny, 2, 0.85, 3)
        end
    elseif category == "shelf" then
        F(0.06, 0.18, 0.94, 0.25, 0, 0.95)
        F(0.06, 0.25, 0.12, 0.92, 0, 0.95)
        for _, h in ipairs({ 0, 0.31, 0.62 }) do
            F(0.12, 0.25, 0.88, 0.92, h, h + 0.035)
        end
        for _, row in ipairs({ { 0.035, 0.2 }, { 0.345, 0.18 }, { 0.655, 0.2 } }) do
            local books = F(0.15, 0.3, 0.82, 0.86, row[1], row[1] + row[2])
            for k = 1, 7 do
                local u = 0.15 + 0.67 * k / 8
                line(books, u, 0.86, row[1], u, 0.86, row[1] + row[2] * (0.75 + 0.25 * ((k * 7 + 3) % 5) / 4), fnx,
                    fny, 1, 0.45, 3)
            end
        end
        F(0.88, 0.25, 0.94, 0.92, 0, 0.95)
        F(0.06, 0.18, 0.94, 0.92, 0.95, 0.99)
    elseif category == "fixture" then
        F(0.22, 0.14, 0.78, 0.32, 0, 0.5)
        local bowl = F(0.27, 0.32, 0.73, 0.86, 0, 0.32)
        rect(bowl, 0.33, 0.4, 0.32, 0.67, 0.8, 0.32, nil, nil, 0.6, 3)
    elseif category == "crate" then
        local body = F(0.2, 0.2, 0.8, 0.8, 0, 0.4)
        F(0.17, 0.17, 0.83, 0.83, 0.4, 0.45)
        for _, u in ipairs({ 0.35, 0.5, 0.65 }) do
            line(body, u, 0.8, 0.04, u, 0.8, 0.36, fnx, fny, 1, 0.45, 3)
            line(body, 0.8, u, 0.04, 0.8, u, 0.36, snx, sny, 1, 0.45, 3)
        end
    elseif category == "pole" then
        pole(s, F)
    elseif category == "bush" then
        bush(s)
    elseif category == "rock" then
        rock(s)
    elseif category == "litter" then
        litter(s)
    elseif category == "grave" then
        F(0.2, 0.44, 0.8, 0.56, 0, 0.45) -- a slab across the square, turned the way it faces
    else
        F(0.1, 0.1, 0.9, 0.9, 0, 0.5) -- a solid object of no known kind
    end
end

-- Trees, stairs, vehicles, characters ------------------------------------------------------------------------------

local function tree(s)
    local cx, cy = s.x + 0.5, s.y + 0.5
    local xs, ys, txs, tys = {}, {}, {}, {}
    for i = 1, 6 do
        local t = (i - 1) / 6 * TWO_PI + 0.3
        xs[i], ys[i] = cx + math.cos(t) * TRUNK, cy + math.sin(t) * TRUNK
        txs[i], tys[i] = cx + math.cos(t) * TRUNK * 0.6, cy + math.sin(t) * TRUNK * 0.6
    end
    prism(xs, ys, s.z, s.z + TRUNK_TOP, { tx = txs, ty = tys, thinTop = true })
    local seed = s.x * 7.3 + s.y * 3.1
    local wobble = math.sin(seed) * 43758.5453
    local level = floorOf(s.z)
    out[#out + 1] = { kind = EchoSolids.CROWN, from = shapeKind, x = cx, y = cy, z = s.z + CROWN_AT,
        r = 0.9 + 0.25 * (wobble - math.floor(wobble)), seed = seed, depth = level * 1000 + cx + cy + 0.001,
        dist = shapeDist, fam = shapeFam }
end

local function stairs(s)
    local west = s.stairs == "west"
    local piece = s.piece or 0
    for k = 0, 1 do
        local h = (piece * 2 + k + 1) / 6
        local a, b = 1 - (k + 1) * 0.5, 1 - k * 0.5 -- along the climb, from this square's lower side
        if west then
            box(s.x + a, s.y + 0.05, s.x + b, s.y + 0.95, s.z, s.z + h)
        else
            box(s.x + 0.05, s.y + a, s.x + 0.95, s.y + b, s.z, s.z + h)
        end
    end
end

local function lerp(a, b, t)
    return a + (b - a) * t
end

---A point on a vehicle's footprint: t along its length (0 at corners 1-2, 1 at corners 4-3), u across.
local function footprint(c, t, u)
    return lerp(lerp(c[1][1], c[2][1], u), lerp(c[4][1], c[3][1], u), t),
        lerp(lerp(c[1][2], c[2][2], u), lerp(c[4][2], c[3][2], u), t)
end

---Which ends of slice k (of SLICES along a vehicle) are inner joints: those faces and their edges are not drawn.
---Slice corners are (t0, 0), (t0, 1), (t1, 1), (t1, 0): face 1 is its t0 end, face 3 its t1 end.
local function sliceJoints(k)
    local skipFace, skipV = {}, {}
    if k > 0 then
        skipFace[1], skipV[1], skipV[2] = true, true, true
    end
    if k < SLICES - 1 then
        skipFace[3], skipV[3], skipV[4] = true, true, true
    end
    return skipFace, skipV
end

---A vehicle: a body on wheels under a narrower glass cabin, both in slices along its length, so each part sorts
---against what stands beside it rather than by the vehicle's middle.
local function vehicle(s)
    local c = s.corners
    for k = 0, SLICES - 1 do
        local t0, t1 = k / SLICES, (k + 1) / SLICES
        local xs, ys = {}, {}
        xs[1], ys[1] = footprint(c, t0, 0)
        xs[2], ys[2] = footprint(c, t0, 1)
        xs[3], ys[3] = footprint(c, t1, 1)
        xs[4], ys[4] = footprint(c, t1, 0)
        local skipFace, skipV = sliceJoints(k)
        local wheels = nil
        if k == 0 then
            wheels = { 0.51 } -- 0.17 of the length
        elseif k == SLICES - 1 then
            wheels = { 0.49 } -- 0.83 of it
        end
        prism(xs, ys, s.z + 0.1, s.z + 0.42, { wheels = wheels, skipFace = skipFace, skipV = skipV })
    end
    for k = 0, SLICES - 1 do
        local a, b = k / SLICES, (k + 1) / SLICES
        local base0, base1 = lerp(0.27, 0.78, a), lerp(0.27, 0.78, b)
        local roof0, roof1 = lerp(0.37, 0.7, a), lerp(0.37, 0.7, b)
        local xs, ys, txs, tys = {}, {}, {}, {}
        xs[1], ys[1] = footprint(c, base0, 0.05)
        xs[2], ys[2] = footprint(c, base0, 0.95)
        xs[3], ys[3] = footprint(c, base1, 0.95)
        xs[4], ys[4] = footprint(c, base1, 0.05)
        txs[1], tys[1] = footprint(c, roof0, 0.14)
        txs[2], tys[2] = footprint(c, roof0, 0.86)
        txs[3], tys[3] = footprint(c, roof1, 0.86)
        txs[4], tys[4] = footprint(c, roof1, 0.14)
        local skipFace, skipV = sliceJoints(k)
        prism(xs, ys, s.z + 0.42, s.z + 0.8, { tx = txs, ty = tys, glass = true, skipFace = skipFace, skipV = skipV })
    end
end

local function figure(s)
    if memory then
        return -- characters are never remembered
    end
    out[#out + 1] = { kind = EchoSolids.FIGURE, from = shapeKind, shape = s,
        depth = floorOf(s.z or 0) * 1000 + s.x + s.y, dist = shapeDist }
end

local BUILDERS = {
    [EchoShapes.WALL] = wallRun,
    [EchoShapes.FENCE] = fenceRun,
    [EchoShapes.DOOR] = doorway,
    [EchoShapes.WINDOW] = window,
    [EchoShapes.BARRICADE] = barricade,
    [EchoShapes.BOX] = furniture,
    [EchoShapes.TREE] = tree,
    [EchoShapes.STAIRS] = stairs,
    [EchoShapes.VEHICLE] = vehicle,
    [EchoShapes.FIGURE] = figure,
}

-- Upper bounds of the lines and quads one solid takes (EchoPainter): a crown is two fans of triangles and its rim with
-- glow, a pane a few quads and lines, a figure its parts three to four times.
local COST = { glass = 10, crown = 100, figure = 50 }
local GLOW = 1.6         -- outlines drawn with their glow
local WHEEL = 22         -- one wheel: a disc, its rows and its rim
local CLIPPED = 1.1      -- a quad cut at the view's edge or around text may take a few more

---An upper bound of the lines and quads drawing the solid takes.
local function costOf(p)
    local fixed = COST[p.kind]
    if fixed ~= nil then
        return fixed
    end
    local n, faces = p.n, 0
    for i = 1, n do
        if p.seen[i] and not (p.skipFace and p.skipFace[i]) then
            faces = faces + 1
        end
    end
    local cost = faces * 2 -- a black face and its rows
    if not p.thinTop then
        cost = cost + 2 * math.max(1, math.floor((n - 1) / 2)) -- the top as a fan of quads, black and rows
    end
    cost = cost + (2 * n + faces) * GLOW -- outlines: the top's, the uprights, along the floor
    if p.decals ~= nil then
        cost = cost + 2 * #p.decals -- each cut into the rows: a black line under a fine one
    end
    if p.burners ~= nil then
        cost = cost + 14 * #p.burners
    end
    if p.wheels ~= nil then
        cost = cost + 2 * WHEEL * #p.wheels -- on both long sides at most
    end
    return math.ceil(cost * CLIPPED)
end

local function backToFront(a, b)
    if a.depth ~= b.depth then
        return a.depth < b.depth
    end
    return a.order < b.order
end

---The solids of `shapes` (EchoShapes records), sorted back to front. Distances of the parts of a run (wall tiles,
---fence posts) are measured from (x, y) when given; otherwise every part takes its shape's `dist`.
---@param options table|nil { memory = true }: no door leaves, no characters, no decals
---@return table solids
function EchoSolids.build(shapes, x, y, options)
    originX, originY = x, y
    memory = options ~= nil and options.memory == true
    out = {}
    builtRocks = {}
    for i = 1, #shapes do
        local s = shapes[i]
        local builder = BUILDERS[s.kind]
        if builder ~= nil then
            shapeDist, shapeFam, shapeKind = s.dist or 0, s.fam, s.kind
            builder(s)
        end
    end
    local solids = out
    out = nil
    for i = 1, #solids do
        solids[i].order = i
        solids[i].cost = costOf(solids[i])
    end
    table.sort(solids, backToFront)
    return solids
end

---Pure: where a solid stands on the floor: its middle (a prism's, a pane's), a crown's trunk, a figure's feet.
---@return number x, number y
function EchoSolids.anchor(s)
    local kind = s.kind
    if kind == EchoSolids.PRISM then
        return s.cx, s.cy
    elseif kind == EchoSolids.FIGURE then
        return s.shape.x, s.shape.y
    elseif kind == EchoSolids.GLASS then
        return (s.ax + s.bx) / 2, (s.ay + s.by) / 2
    end
    return s.x, s.y
end

---Pure: whether a solid standing on a wall line is on the camera's side of (x, y), and so cut low (or gone).
function EchoSolids.cutLow(solid, x, y)
    return solid.cutV ~= nil and EchoShapes.facesCamera(solid.cutV, solid.cutLine, x, y)
end

local function byDistance(a, b)
    return a.dist < b.dist
end

---Pure: the solids' costs by distance, once per pulse, so a frame can plan how far each pulse it draws may go:
---{ dists, sums }, distinct distances ascending and the cost of every solid up to each.
function EchoSolids.costTable(solids)
    local sorted = {}
    for i = 1, #solids do
        sorted[i] = solids[i]
    end
    table.sort(sorted, byDistance)
    local dists, sums = {}, {}
    local n, spent = 0, 0
    for i = 1, #sorted do
        local s = sorted[i]
        spent = spent + s.cost
        if n > 0 and dists[n] == s.dist then
            sums[n] = spent -- the same distance: drawn together or not at all
        else
            n = n + 1
            dists[n], sums[n] = s.dist, spent
        end
    end
    return { dists = dists, sums = sums }
end

---Pure: how far from the origin solids may be drawn, nearest first, within `budget` draws and `limit` tiles (the
---front): the farthest distance that fits (limit itself when all within it fit; -1 when none does), and what drawing
---up to it costs.
---@return number reach, number spent
function EchoSolids.reachIn(costs, budget, limit)
    local dists, sums = costs.dists, costs.sums
    -- The last distance within the limit whose sum fits: sums only grow, so a binary search finds it.
    local low, high = 0, #dists
    while low < high do
        local middle = math.floor((low + high + 1) / 2)
        if dists[middle] <= limit and sums[middle] <= budget then
            low = middle
        else
            high = middle - 1
        end
    end
    if low == #dists or (dists[low + 1] > limit) then
        return limit, low > 0 and sums[low] or 0 -- everything within the limit fits
    end
    if low == 0 then
        return -1, 0
    end
    return dists[low], sums[low]
end

---Pure: how far from the origin solids may be drawn within `budget` draws, nearest first (math.huge: all of them).
function EchoSolids.reach(solids, budget)
    return (EchoSolids.reachIn(EchoSolids.costTable(solids), budget, math.huge))
end

return EchoSolids
