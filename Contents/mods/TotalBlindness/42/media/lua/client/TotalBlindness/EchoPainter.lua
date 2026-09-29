---Draws echolocation's abstract shapes (spec v3, design D7) on one player's screen: EchoShapes records turned into
---lines over the black world, never any of the game's own image. The look follows the mockup the owner approved:
---  * walls: planes with an outline and horizontal stripes, more stripes the nearer they are; on the camera's side of
---    the pulse (shape.cut) a low band, as the game cuts away the walls in front of the player;
---  * doors: a frame under the wall over it, with the leaf closed across it or swung open into its square;
---  * windows: the wall under and over a framed opening with a cross; barricades (heard only): planks across;
---  * fences: rows of posts with rails;
---  * furniture: outlined volumes by kind (ObjectKinds.SHAPES): tables and seats on legs, backs on the side away from
---    where they face, shelves, stripes across tops;
---  * trees: a trunk under rings of canopy; stairs: steps rising up the flight; vehicles: a body with a cabin;
---  * characters: skeletal striped silhouettes in their pose, facing the way they faced; animals four-legged.
---The caller sets up the frame (LinePainter.begin and clipTo, EchoPainter.begin with the player's projection) and the
---colour. `alpha` is a shape's strength; `detail` how finely it is drawn (EchoPainter.detail), where 0 is the plain
---outline memory uses: no stripes, no door leaves.
local Projection = require("TotalBlindness/Projection")
local LinePainter = require("TotalBlindness/LinePainter")
local EchoShapes = require("TotalBlindness/EchoShapes")

local EchoPainter = {}

-- Heights in floor levels, sizes in tiles.
local WALL_TOP = 1.0
local CUT_TOP = 0.3                          -- walls, doors and windows on the camera's side of the pulse
local DOOR_TOP, LEAF_WIDTH = 0.85, 0.85
local SWING_ALONG, SWING_ACROSS = 0.26, 0.97 -- an open leaf stands at 75 degrees to its doorway
local SILL, LINTEL = 0.35, 0.85
local PLANK_TILT = 0.04
local FENCE_TOP, FENCE_STEP, RAIL_HIGH, RAIL_LOW = 0.55, 0.5, 0.45, 0.2
local LEG_INSET = 0.08
local TRUNK, TRUNK_TOP, CANOPY = 0.05, 1.0, 1.4
local CANOPY_RINGS = { { 0.8, 12, 1 }, { 0.55, 8, 0.6 }, { 0.3, 6, 0.45 } } -- radius, segments, opacity
local STEPS, STAIR_INSET = 2, 0.05           -- steps per stair square: a flight of three squares has six
local BODY_TOP, CABIN_TOP = 0.45, 0.8
local CABIN_FROM, CABIN_TO, CABIN_SIDE = 0.3, 0.75, 0.12 -- the cabin over the body: along its length, in from its sides

-- Line widths in screen pixels, and opacities relative to the shape's strength.
local OUTLINE, THIN = 2, 1
local STRIPE, POST, BOTTOM, TOP_STRIPE, LEAF, RIB = 0.5, 0.8, 0.7, 0.45, 0.9, 0.6

local TWO_PI = 2 * math.pi

local proj -- the projection of the player being drawn
local red, green, blue = 1, 1, 1

---@param projection table Projection for the player being drawn
function EchoPainter.begin(projection)
    proj = projection
end

---@param rgb table { r, g, b }
function EchoPainter.color(rgb)
    red, green, blue = rgb[1], rgb[2], rgb[3]
end

---Pure: how strong a shape at `dist` is in a pulse of `radius`: the echo weakens with distance, to a faint trace.
function EchoPainter.strength(dist, radius)
    return math.max(0.2, math.min(1, 1.15 - dist / math.max(radius, 1)))
end

---Pure: how finely a shape at `dist` is drawn in a pulse of `radius`: a wall near the player has 5 stripes, one
---half-way 3, one at the edge 1.
function EchoPainter.detail(dist, radius)
    local share = dist / math.max(radius, 1)
    if share <= 0.45 then
        return 5
    elseif share <= 0.75 then
        return 3
    end
    return 1
end

local function pen(a, width)
    LinePainter.style(red, green, blue, a, width)
end

local function seg(x1, y1, z1, x2, y2, z2)
    local ax, ay = Projection.toScreen(proj, x1, y1, z1)
    local bx, by = Projection.toScreen(proj, x2, y2, z2)
    LinePainter.line(ax, ay, bx, by)
end

-- Unit circles by segment count, computed once: circles are drawn every frame, trigonometry need not be.
local unitCircles = {}

---@return table cos, table sin for i = 0..segments
local function unitCircle(segments)
    local circle = unitCircles[segments]
    if circle == nil then
        circle = { {}, {} }
        for i = 0, segments do
            circle[1][i], circle[2][i] = math.cos(i / segments * TWO_PI), math.sin(i / segments * TWO_PI)
        end
        unitCircles[segments] = circle
    end
    return circle[1], circle[2]
end

---A circle of `segments` lines in the floor plane.
local function circle(cx, cy, z, radius, segments)
    local cos, sin = unitCircle(segments)
    for i = 1, segments do
        seg(cx + cos[i - 1] * radius, cy + sin[i - 1] * radius, z, cx + cos[i] * radius, cy + sin[i] * radius, z)
    end
end

---A vertical plane over the floor segment (ax, ay)-(bx, by) of level z, from height z0 to z1: its outline at both
---heights, a post at each end asked for, and `stripes` lines evenly between.
local function plane(ax, ay, bx, by, z, z0, z1, a, stripes, startPost, endPost)
    pen(a, OUTLINE)
    seg(ax, ay, z + z0, bx, by, z + z0)
    seg(ax, ay, z + z1, bx, by, z + z1)
    pen(a, THIN)
    if startPost then
        seg(ax, ay, z + z0, ax, ay, z + z1)
    end
    if endPost then
        seg(bx, by, z + z0, bx, by, z + z1)
    end
    if stripes > 0 then
        pen(a * STRIPE, THIN)
        for k = 1, stripes do
            local h = z + z0 + (z1 - z0) * k / (stripes + 1)
            seg(ax, ay, h, bx, by, h)
        end
    end
end

local WHOLE = { 0, 1 }

---A wall run, only its parts `parts` (t0, t1, ... along it; EchoShapes.visibleParts). Posts stand only at its real
---ends, so a wall the front is still passing grows without a post at the front, and none where the wall goes on
---beyond the run (s.openStart, s.openEnd: memory splits walls at its chunk borders).
local function wall(s, a, detail, parts)
    parts = parts or WHOLE
    local top = s.cut and CUT_TOP or WALL_TOP
    local stripes = s.cut and 0 or detail
    local dx, dy = s.x2 - s.x1, s.y2 - s.y1
    for i = 1, #parts - 1, 2 do
        local t0, t1 = parts[i], parts[i + 1]
        plane(s.x1 + dx * t0, s.y1 + dy * t0, s.x1 + dx * t1, s.y1 + dy * t1, s.z, 0, top, a, stripes,
            t0 <= 0 and not s.openStart, t1 >= 1 and not s.openEnd)
    end
end

---A fence run: posts every FENCE_STEP and rails, only its parts `parts`.
local function fence(s, a, detail, parts)
    parts = parts or WHOLE
    local dx, dy, z = s.x2 - s.x1, s.y2 - s.y1, s.z
    local posts = math.max(1, math.floor(math.sqrt(dx * dx + dy * dy) / FENCE_STEP + 0.5))
    for i = 1, #parts - 1, 2 do
        local t0, t1 = parts[i], parts[i + 1]
        local ax, ay, bx, by = s.x1 + dx * t0, s.y1 + dy * t0, s.x1 + dx * t1, s.y1 + dy * t1
        pen(a * POST, THIN)
        seg(ax, ay, z + RAIL_HIGH, bx, by, z + RAIL_HIGH)
        if detail >= 3 then
            seg(ax, ay, z + RAIL_LOW, bx, by, z + RAIL_LOW)
        end
        pen(a, OUTLINE)
        for k = math.ceil(t0 * posts - 1e-6), math.floor(t1 * posts + 1e-6) do
            local x, y = s.x1 + dx * k / posts, s.y1 + dy * k / posts
            seg(x, y, z, x, y, z + FENCE_TOP)
        end
    end
end

---A doorway: its posts and the wall over it, with the leaf closed across it or swung open into the square the
---doorway belongs to (south of a doorway along x, east of one along y), hinged at its first end.
local function door(s, a, detail)
    local x1, y1, x2, y2, z = s.x1, s.y1, s.x2, s.y2, s.z
    local top = s.cut and CUT_TOP or DOOR_TOP
    if not s.cut then
        plane(x1, y1, x2, y2, z, DOOR_TOP, WALL_TOP, a, 0, true, true)
    end
    pen(a, OUTLINE)
    seg(x1, y1, z, x1, y1, z + top)
    seg(x2, y2, z, x2, y2, z + top)
    if detail <= 0 then
        return -- memory keeps the doorway, not the leaf
    end
    local ux, uy = x2 - x1, y2 - y1
    if s.open then
        local ex = x1 + (ux * SWING_ALONG + uy * SWING_ACROSS) * LEAF_WIDTH
        local ey = y1 + (uy * SWING_ALONG + ux * SWING_ACROSS) * LEAF_WIDTH
        plane(x1, y1, ex, ey, z, 0, top, a * LEAF, detail >= 3 and 2 or 0, false, true)
    else
        pen(a * LEAF, THIN)
        local planks = detail >= 3 and 3 or 1
        for k = 1, planks do
            local t = k / (planks + 1)
            local x, y = x1 + ux * t, y1 + uy * t
            seg(x, y, z, x, y, z + top)
        end
    end
end

---A window: the wall under and over it, the frame's sides and a cross; cut down, the low wall with its top dashed.
local function window(s, a, detail)
    local x1, y1, x2, y2, z = s.x1, s.y1, s.x2, s.y2, s.z
    if s.cut then
        pen(a, OUTLINE)
        seg(x1, y1, z, x2, y2, z)
        pen(a, THIN)
        seg(x1, y1, z, x1, y1, z + CUT_TOP)
        seg(x2, y2, z, x2, y2, z + CUT_TOP)
        local ax, ay = Projection.toScreen(proj, x1, y1, z + CUT_TOP)
        local bx, by = Projection.toScreen(proj, x2, y2, z + CUT_TOP)
        LinePainter.dashed(ax, ay, bx, by, 4, 4)
        return
    end
    plane(x1, y1, x2, y2, z, 0, SILL, a, detail >= 3 and 1 or 0, true, true)
    plane(x1, y1, x2, y2, z, LINTEL, WALL_TOP, a, 0, true, true)
    pen(a, THIN)
    seg(x1, y1, z + SILL, x1, y1, z + LINTEL)
    seg(x2, y2, z + SILL, x2, y2, z + LINTEL)
    local mx, my, middle = (x1 + x2) / 2, (y1 + y2) / 2, z + (SILL + LINTEL) / 2
    seg(mx, my, z + SILL, mx, my, z + LINTEL)
    seg(x1, y1, middle, x2, y2, middle)
end

---A barricade: its planks across the doorway or window it covers, each nailed a little askew (3 when the count is
---unknown).
local function barricade(s, a, detail)
    local x1, y1, x2, y2, z = s.x1, s.y1, s.x2, s.y2, s.z
    local planks = (s.planks ~= nil and s.planks > 0) and s.planks or 3
    local top = s.cut and CUT_TOP or DOOR_TOP
    pen(a, OUTLINE)
    for k = 1, planks do
        local h = z + top * (k - 0.5) / planks
        local tilt = (k % 2 == 0 and 1 or -1) * PLANK_TILT
        seg(x1, y1, h - tilt, x2, y2, h + tilt)
    end
end

---A seat's or couch's back, on the side away from where it faces (a chair facing south has its back to the north).
local function back(s, x0, y0, x1, y1, seat, top, a)
    local ax, ay, bx, by
    if s.facing == "S" then
        ax, ay, bx, by = x0, y0, x1, y0
    elseif s.facing == "N" then
        ax, ay, bx, by = x0, y1, x1, y1
    elseif s.facing == "E" then
        ax, ay, bx, by = x0, y0, x0, y1
    elseif s.facing == "W" then
        ax, ay, bx, by = x1, y0, x1, y1
    else
        return -- which way it faces is unknown: no back rather than a wrong one
    end
    pen(a, THIN)
    seg(ax, ay, seat, ax, ay, top)
    seg(bx, by, seat, bx, by, top)
    seg(ax, ay, top, bx, by, top)
end

---Furniture and other blocking objects: an outlined volume shaped by its kind (EchoShapes.boxShape).
local function box(s, a, detail)
    local shape = EchoShapes.boxShape(s.category)
    local inset = shape.inset or 0.1
    local x0, y0, x1, y1 = s.x + inset, s.y + inset, s.x + 1 - inset, s.y + 1 - inset
    local z = s.z
    local h = z + shape.height
    pen(a, OUTLINE)
    seg(x0, y0, h, x1, y0, h)
    seg(x1, y0, h, x1, y1, h)
    seg(x1, y1, h, x0, y1, h)
    seg(x0, y1, h, x0, y0, h)
    pen(a * POST, THIN)
    if shape.legs then
        local l = LEG_INSET
        seg(x0 + l, y0 + l, z, x0 + l, y0 + l, h)
        seg(x1 - l, y0 + l, z, x1 - l, y0 + l, h)
        seg(x1 - l, y1 - l, z, x1 - l, y1 - l, h)
        seg(x0 + l, y1 - l, z, x0 + l, y1 - l, h)
    else
        seg(x0, y0, z, x0, y0, h)
        seg(x1, y0, z, x1, y0, h)
        seg(x1, y1, z, x1, y1, h)
        seg(x0, y1, z, x0, y1, h)
        pen(a * BOTTOM, THIN)
        seg(x0, y0, z, x1, y0, z)
        seg(x1, y0, z, x1, y1, z)
        seg(x1, y1, z, x0, y1, z)
        seg(x0, y1, z, x0, y0, z)
    end
    if shape.back then
        back(s, x0, y0, x1, y1, h, z + shape.back, a)
    end
    if detail < 3 then
        return
    end
    if shape.topStripes then
        pen(a * TOP_STRIPE, THIN)
        for k = 1, shape.topStripes do
            local y = y0 + (y1 - y0) * k / (shape.topStripes + 1)
            seg(x0, y, h, x1, y, h)
        end
    end
    if shape.shelves then
        pen(a * RIB, THIN)
        for k = 1, shape.shelves do
            local shelf = z + shape.height * k / (shape.shelves + 1)
            seg(x0, y1, shelf, x1, y1, shelf) -- on the two sides the camera sees
            seg(x1, y0, shelf, x1, y1, shelf)
        end
    end
end

---A tree: two trunk lines side by side on screen ((x + d, y - d) moves only sideways in the isometric view) under
---rings of canopy; the inner rings only as near as the detail allows.
local function tree(s, a, detail)
    local cx, cy, z = s.x + 0.5, s.y + 0.5, s.z
    pen(a, OUTLINE)
    seg(cx - TRUNK, cy + TRUNK, z, cx - TRUNK, cy + TRUNK, z + TRUNK_TOP)
    seg(cx + TRUNK, cy - TRUNK, z, cx + TRUNK, cy - TRUNK, z + TRUNK_TOP)
    local rings = detail >= 5 and 3 or (detail >= 3 and 2 or 1)
    for i = 1, rings do
        local ring = CANOPY_RINGS[i]
        pen(a * ring[3], THIN)
        circle(cx, cy, z + CANOPY, ring[1], ring[2])
    end
end

---Stairs: this square's steps, rising up the flight (towards north or west) by its piece (0 bottom .. 2 top). Each
---step is its front edge, a riser at both sides and its tread along the sides.
local function stairs(s, a, detail)
    local west = s.stairs == "west"
    local piece = s.piece or 0
    local rise = 1 / (3 * STEPS)
    for k = 0, STEPS - 1 do
        local u0, u1 = k / STEPS, (k + 1) / STEPS -- along the climb, from this square's lower side
        local h = s.z + (piece * STEPS + k + 1) * rise
        local ax, ay, bx, by, cx, cy, dx, dy
        if west then
            ax, ay, bx, by = s.x + 1 - u0, s.y + STAIR_INSET, s.x + 1 - u0, s.y + 1 - STAIR_INSET
            cx, cy, dx, dy = s.x + 1 - u1, s.y + STAIR_INSET, s.x + 1 - u1, s.y + 1 - STAIR_INSET
        else
            ax, ay, bx, by = s.x + STAIR_INSET, s.y + 1 - u0, s.x + 1 - STAIR_INSET, s.y + 1 - u0
            cx, cy, dx, dy = s.x + STAIR_INSET, s.y + 1 - u1, s.x + 1 - STAIR_INSET, s.y + 1 - u1
        end
        pen(a, OUTLINE)
        seg(ax, ay, h, bx, by, h)
        pen(a * POST, THIN)
        seg(ax, ay, h - rise, ax, ay, h)
        seg(bx, by, h - rise, bx, by, h)
        pen(a * RIB, THIN)
        seg(ax, ay, h, cx, cy, h)
        if detail >= 3 then
            seg(bx, by, h, dx, dy, h)
        end
    end
end

local function lerp(p, q, t)
    return p + (q - p) * t
end

---A point on a vehicle's footprint: t along its length (0 at corners 1-2, 1 at corners 4-3), u across (0 at the
---side of corners 1 and 4, 1 at the other).
local function footprintPoint(c, t, u)
    return lerp(lerp(c[1][1], c[2][1], u), lerp(c[4][1], c[3][1], u), t),
        lerp(lerp(c[1][2], c[2][2], u), lerp(c[4][2], c[3][2], u), t)
end

---A vehicle as a wireframe: its footprint raised into a body, with a smaller cabin on top.
local function vehicle(s, a, detail)
    local c, z = s.corners, s.z
    local top = z + BODY_TOP
    pen(a, OUTLINE)
    for i = 1, 4 do
        local p, q = c[i], c[i % 4 + 1]
        seg(p[1], p[2], top, q[1], q[2], top)
    end
    pen(a * POST, THIN)
    for i = 1, 4 do
        seg(c[i][1], c[i][2], z, c[i][1], c[i][2], top)
    end
    pen(a * BOTTOM, THIN)
    for i = 1, 4 do
        local p, q = c[i], c[i % 4 + 1]
        seg(p[1], p[2], z, q[1], q[2], z)
    end
    local roof = z + CABIN_TOP
    local ax, ay = footprintPoint(c, CABIN_FROM, CABIN_SIDE)
    local bx, by = footprintPoint(c, CABIN_FROM, 1 - CABIN_SIDE)
    local cx, cy = footprintPoint(c, CABIN_TO, 1 - CABIN_SIDE)
    local dx, dy = footprintPoint(c, CABIN_TO, CABIN_SIDE)
    pen(a, OUTLINE)
    seg(ax, ay, roof, bx, by, roof)
    seg(bx, by, roof, cx, cy, roof)
    seg(cx, cy, roof, dx, dy, roof)
    seg(dx, dy, roof, ax, ay, roof)
    pen(a * POST, THIN)
    seg(ax, ay, top, ax, ay, roof)
    seg(bx, by, top, bx, by, roof)
    seg(cx, cy, top, cx, cy, roof)
    seg(dx, dy, top, dx, dy, roof)
    if detail >= 3 then
        pen(a * STRIPE, THIN)
        local middle = z + BODY_TOP / 2
        seg(c[1][1], c[1][2], middle, c[4][1], c[4][2], middle)
        seg(c[2][1], c[2][2], middle, c[3][1], c[3][2], middle)
    end
end

-- Characters -------------------------------------------------------------------------------------------------------
-- Drawn upright on screen from their feet, in levels: u forward (the way they face on screen), v up. Humans are
-- about 0.78 levels tall.

local HEAD_RADIUS = 0.075
local RIBS = { { 0.2, 0.07 }, { 0.36, 0.065 }, { 0.52, 0.055 } } -- down the spine (share of it), half-width

---A skeleton for one pose: head { u, v, radius }, neck { u, v }, hip { u, v }, limbs as polylines { u1, v1, ... }.
local function skeleton(head, neck, hip, limbs)
    return { head = head, neck = neck, hip = hip, limbs = limbs }
end

local STRAIGHT_LEGS = { { -0.05, 0.31, -0.07, 0 }, { 0.05, 0.31, 0.07, 0 } }
local STRIDE = { { -0.03, 0.31, -0.1, 0.14, -0.07, 0 }, { 0.03, 0.31, 0.1, 0 } }
local SITTING = skeleton({ 0.02, 0.57 }, { 0.02, 0.47 }, { 0, 0.2 }, {
    { -0.07, 0.43, 0.13, 0.24 }, { 0.07, 0.43, 0.17, 0.23 },
    { -0.03, 0.2, 0.18, 0.21, 0.19, 0 }, { 0.03, 0.2, 0.22, 0.2, 0.23, 0 } })

local PERSON_POSES = {
    [EchoShapes.STAND] = skeleton({ 0.01, 0.70 }, { 0.01, 0.60 }, { 0, 0.31 }, {
        { -0.09, 0.56, -0.11, 0.33 }, { 0.09, 0.56, 0.11, 0.33 }, STRAIGHT_LEGS[1], STRAIGHT_LEGS[2] }),
    [EchoShapes.WALK] = skeleton({ 0.03, 0.70 }, { 0.02, 0.60 }, { 0, 0.31 }, {
        { -0.08, 0.56, -0.15, 0.37 }, { 0.08, 0.56, 0.14, 0.36 }, STRIDE[1], STRIDE[2] }),
    [EchoShapes.SIT] = SITTING,
}

-- Zombies reach forward with both arms.
local ZOMBIE_POSES = {
    [EchoShapes.STAND] = skeleton({ 0.04, 0.69 }, { 0.03, 0.59 }, { 0, 0.31 }, {
        { -0.07, 0.55, 0.23, 0.52 }, { 0.09, 0.55, 0.27, 0.5 }, STRAIGHT_LEGS[1], STRAIGHT_LEGS[2] }),
    [EchoShapes.WALK] = skeleton({ 0.04, 0.69 }, { 0.03, 0.59 }, { 0, 0.31 }, {
        { -0.07, 0.55, 0.23, 0.52 }, { 0.09, 0.55, 0.27, 0.5 }, STRIDE[1], STRIDE[2] }),
    [EchoShapes.ATTACK] = skeleton({ 0.1, 0.66 }, { 0.07, 0.57 }, { 0, 0.31 }, {
        { -0.03, 0.53, 0.3, 0.6 }, { 0.11, 0.53, 0.34, 0.55 },
        { -0.03, 0.31, -0.13, 0 }, { 0.03, 0.31, 0.1, 0.16, 0.13, 0 } }),
    [EchoShapes.CRAWL] = skeleton({ 0.34, 0.12, 0.065 }, { 0.26, 0.1 }, { -0.1, 0.07 }, {
        { 0.24, 0.12, 0.38, 0 }, { 0.24, 0.08, 0.3, 0 }, { -0.1, 0.07, -0.42, 0.02 }, { -0.1, 0.07, -0.38, 0.06 } }),
    [EchoShapes.SIT] = SITTING,
}

-- The figure being drawn: its feet on screen, pixels per level, and +1 facing right on screen or -1 left.
local footX, footY, unit, facing = 0, 0, 1, 1

local function limb(u1, v1, u2, v2)
    LinePainter.line(footX + u1 * unit * facing, footY - v1 * unit, footX + u2 * unit * facing, footY - v2 * unit)
end

local function polyline(points)
    for i = 1, #points - 3, 2 do
        limb(points[i], points[i + 1], points[i + 2], points[i + 3])
    end
end

local function head(u, v, radius, segments)
    local cx, cy, r = footX + u * unit * facing, footY - v * unit, radius * unit
    local cos, sin = unitCircle(segments)
    for i = 1, segments do
        LinePainter.line(cx + cos[i - 1] * r, cy + sin[i - 1] * r * 1.08, cx + cos[i] * r, cy + sin[i] * r * 1.08)
    end
end

---A person or zombie: head, spine, shoulders and pelvis across the spine, limbs, and ribs striped across it.
local function humanoid(pose, a, detail)
    local nu, nv, hu, hv = pose.neck[1], pose.neck[2], pose.hip[1], pose.hip[2]
    local su, sv = hu - nu, hv - nv
    local length = math.sqrt(su * su + sv * sv)
    su, sv = su / length, sv / length -- down the spine
    local pu, pv = -sv, su            -- across it
    pen(a, OUTLINE)
    limb(nu, nv, hu, hv)
    pen(a, THIN)
    head(pose.head[1], pose.head[2], pose.head[3] or HEAD_RADIUS, detail >= 3 and 10 or 6)
    local cu, cv = nu + su * 0.04, nv + sv * 0.04
    limb(cu - pu * 0.095, cv - pv * 0.095, cu + pu * 0.095, cv + pv * 0.095)
    limb(hu - pu * 0.065, hv - pv * 0.065, hu + pu * 0.065, hv + pv * 0.065)
    for i = 1, #pose.limbs do
        polyline(pose.limbs[i])
    end
    if detail >= 3 then
        pen(a * RIB, THIN)
        for i = 1, #RIBS do
            local t, w = RIBS[i][1] * length, RIBS[i][2]
            local ru, rv = nu + su * t, nv + sv * t
            limb(ru - pu * w, rv - pv * w, ru + pu * w, rv + pv * w)
        end
    end
end

---An animal on four legs, `height` levels tall at the head: back, belly, legs, neck, head, tail, ribs across.
local function quadruped(height, a, detail)
    local H = height
    pen(a, OUTLINE)
    limb(-0.55 * H, 0.72 * H, 0.42 * H, 0.75 * H)
    pen(a, THIN)
    limb(-0.48 * H, 0.42 * H, 0.36 * H, 0.42 * H)
    limb(-0.55 * H, 0.72 * H, -0.48 * H, 0.42 * H)
    limb(0.42 * H, 0.75 * H, 0.36 * H, 0.42 * H)
    limb(0.3 * H, 0.42 * H, 0.33 * H, 0)
    limb(0.22 * H, 0.42 * H, 0.2 * H, 0)
    limb(-0.4 * H, 0.42 * H, -0.43 * H, 0)
    limb(-0.32 * H, 0.42 * H, -0.3 * H, 0)
    limb(0.42 * H, 0.75 * H, 0.58 * H, 0.93 * H)
    head(0.66 * H, 0.95 * H, 0.1 * H, 6)
    limb(-0.55 * H, 0.72 * H, -0.68 * H, 0.5 * H)
    if detail >= 3 then
        pen(a * RIB, THIN)
        for k = -1, 1 do
            limb(k * 0.18 * H, 0.45 * H, k * 0.18 * H, 0.71 * H)
        end
    end
end

---A character's silhouette standing at (x, y, z), which may differ from where the shape was seen (a figure that
---follows its living character: sandbox FreezeMovingEntities off).
function EchoPainter.figureAt(s, a, detail, x, y, z)
    footX, footY = Projection.toScreen(proj, x, y, z)
    unit = Projection.levelHeight(proj)
    -- The facing's sideways share on screen: +x runs right and down, +y left and down.
    local side = (s.fx or 0) * proj.ax + (s.fy or 0) * proj.bx
    facing = side < 0 and -1 or 1
    if s.character == EchoShapes.ANIMAL then
        quadruped(s.height or EchoShapes.animalHeight(nil), a, detail)
        return
    end
    local poses = s.character == EchoShapes.ZOMBIE and ZOMBIE_POSES or PERSON_POSES
    humanoid(poses[s.pose] or poses[EchoShapes.STAND], a, detail)
end

local function figure(s, a, detail)
    EchoPainter.figureAt(s, a, detail, s.x, s.y, s.z)
end

local PAINTERS = {
    [EchoShapes.WALL] = wall,
    [EchoShapes.FENCE] = fence,
    [EchoShapes.DOOR] = door,
    [EchoShapes.WINDOW] = window,
    [EchoShapes.BARRICADE] = barricade,
    [EchoShapes.BOX] = box,
    [EchoShapes.TREE] = tree,
    [EchoShapes.STAIRS] = stairs,
    [EchoShapes.VEHICLE] = vehicle,
    [EchoShapes.FIGURE] = figure,
}

---Draws one shape from EchoShapes.build.
---@param a number strength 0..1
---@param detail integer EchoPainter.detail, or 0 for memory's plain outline
---@param parts table|nil for walls and fences: the parts to draw (EchoShapes.visibleParts); nil draws all of it
function EchoPainter.draw(s, a, detail, parts)
    local painter = PAINTERS[s.kind]
    if painter ~= nil then
        painter(s, a, detail, parts)
    end
end

local RING_SEGMENTS = 72

---The pulse front: a dashed circle in the floor plane of level z around (cx, cy).
function EchoPainter.front(cx, cy, z, radius, a)
    local cos, sin = unitCircle(RING_SEGMENTS)
    pen(a, THIN)
    for i = 0, RING_SEGMENTS - 1, 2 do
        seg(cx + cos[i] * radius, cy + sin[i] * radius, z, cx + cos[i + 1] * radius, cy + sin[i + 1] * radius, z)
    end
end

return EchoPainter
