---Draws echolocation's look G (design D8, docs/concept/) on one player's screen: the solids of what was detected
---(EchoSolids), never any of the game's own image. Everything is drawn back to front, so nearer things hide what is
---behind them:
---  * every face the camera sees is black and carries level rows that line up across the whole screen (LinePainter
---    rows), brighter on tops and on the sides that face the player;
---  * thin outlines trace every edge and corner, with a soft glow on near outlines; details (door panels, a fridge's
---    doors, a stove's burners, book spines) are fine lines cut into the rows;
---  * people and zombies are the game's own models in black and white with an outline, white for people and red for
---    zombies (FigureSprites, design D10), darker as the echo weakens; animals, and everyone when those frames cannot
---    be had, are solid silhouettes in their pose, outlined, with rows across the body (zombies red); a walking figure
---    (the player's own, PlayerAvatar) can bring its own frame or skeleton (walkSkeleton);
---  * the floor a pulse went over carries the same rows, dimmer (floor, EchoFloor);
---  * the pulse front is a ring on the floor, drawn only where the wave really went (walls stop it), with two fainter
---    ripples behind it.
---Memory uses the same solids plainly: dim cool outlines and sparse rows, no details, no characters.
---The caller sets up the frame (LinePainter.begin and clipTo) and calls begin with the player's projection.
local Config = require("TotalBlindness/Config")
local Log = require("TotalBlindness/Log")
local Projection = require("TotalBlindness/Projection")
local LinePainter = require("TotalBlindness/LinePainter")
local EchoShapes = require("TotalBlindness/EchoShapes")
local EchoSolids = require("TotalBlindness/EchoSolids")
local FigureSprites = require("TotalBlindness/FigureSprites")

local EchoPainter = {}

EchoPainter.LIVE = "live"
EchoPainter.MEMORY = "memory"

-- Outline widths in screen pixels: an outline, an edge on the floor, a crease between two faces the camera sees.
local SILHOUETTE, BASE, CREASE = 2.0, 1.6, 1.15
local GLOW_WIDTH, GLOW = 4, 0.08 -- the glow under near outlines: extra width, opacity
local THIN_FACE = 0.1            -- tiles: a narrower face (a leg, a post) is only outlined
local TOP_LIGHT, GLASS_LIGHT = 0.95, 0.32
local MEMORY_WIDTH = 1.2

local proj           -- the projection of the player being drawn
local glowOn = true  -- the soft glow under near outlines (off while drawing again what was drawn once already)
local ox, oy = 0, 0  -- who looks: walls on the camera's side of them are cut low; faces turned to them are brighter
local look = EchoPainter.LIVE
local rows, memoryRows
local texturesLoaded = false

-- Scratch screen points, reused.
local bx, by, tx, ty = {}, {}, {}, {}
local px, py = {}, {}

local function loadTextures()
    texturesLoaded = true
    local echo = Config.echo
    rows = getTexture(echo.rowsTexture)
    memoryRows = getTexture(echo.memoryRowsTexture)
    if rows == nil or memoryRows == nil then
        Log.warn("echo rows textures not found (" .. tostring(echo.rowsTexture) .. "); surfaces are outlined only")
    end
end

---@param projection table Projection for the player being drawn
---@param x number who looks (a pulse's origin, or the player), for cut walls and lit faces
---@param lookName string|nil EchoPainter.LIVE (default) or EchoPainter.MEMORY
function EchoPainter.begin(projection, x, y, lookName)
    proj, ox, oy = projection, x or 0, y or 0
    look = lookName or EchoPainter.LIVE
    if not texturesLoaded then
        loadTextures()
    end
    LinePainter.setRows(look == EchoPainter.MEMORY and memoryRows or rows)
end

---Pure: how strong a shape at `dist` is in a pulse of `radius`: the echo weakens with distance, to a faint trace.
function EchoPainter.strength(dist, radius)
    return math.max(0.2, math.min(1, 1.15 - dist / math.max(radius, 1)))
end

---Pure: how finely a shape at `dist` is drawn in a pulse of `radius`: 5 near, 3 half-way, 1 at the edge.
function EchoPainter.detail(dist, radius)
    local share = dist / math.max(radius, 1)
    if share <= 0.45 then
        return 5
    elseif share <= 0.75 then
        return 3
    end
    return 1
end

-- The solid being drawn: its strength, its flash (the wave reaching it) and detail, and the colours it uses.
local strength, flash, detail = 1, 0, 5
local edgeR, edgeG, edgeB, edgeA = 1, 1, 1, 1
local rowsR, rowsG, rowsB, rowsA = 1, 1, 1, 1

local function setColours(edgeColour, rowsColour)
    if look == EchoPainter.MEMORY then
        local c, m = Config.memory.color, Config.memory
        edgeR, edgeG, edgeB, edgeA = c[1], c[2], c[3], m.alpha * strength
        rowsR, rowsG, rowsB, rowsA = c[1], c[2], c[3], m.rowsAlpha * strength
        return
    end
    edgeR, edgeG, edgeB = edgeColour[1], edgeColour[2], edgeColour[3]
    edgeA = math.min(1, strength * (1 + 0.6 * flash))
    rowsR, rowsG, rowsB = rowsColour[1], rowsColour[2], rowsColour[3]
    rowsA = math.min(1, strength * (1 + flash))
end

local function line(x1, y1, x2, y2, kind)
    if look == EchoPainter.MEMORY then
        LinePainter.style(edgeR, edgeG, edgeB, edgeA, MEMORY_WIDTH)
        LinePainter.line(x1, y1, x2, y2)
        return
    end
    local width = kind == SILHOUETTE and SILHOUETTE or (kind == BASE and BASE or CREASE)
    if glowOn and kind ~= CREASE and detail >= 3 then
        local glow = Config.echo.glowColor
        LinePainter.style(glow[1], glow[2], glow[3], edgeA * GLOW, width + GLOW_WIDTH)
        LinePainter.line(x1, y1, x2, y2)
    end
    LinePainter.style(edgeR, edgeG, edgeB, edgeA, width)
    LinePainter.line(x1, y1, x2, y2)
end

local function black()
    LinePainter.style(0, 0, 0, 1)
end

local function rowsStyle(light)
    LinePainter.style(rowsR, rowsG, rowsB, math.min(1, rowsA * light))
end

---How much sound a face sends back to the player: more when it faces them.
local function faceLight(p, i)
    local dx, dy = ox - p.cx, oy - p.cy
    local length = math.sqrt(dx * dx + dy * dy)
    local facing = length > 0 and (p.nx[i] * dx + p.ny[i] * dy) / length or 0
    return 0.42 + 0.38 * (0.5 + 0.5 * facing)
end

local function project(x, y, z)
    return Projection.toScreen(proj, x, y, z)
end

-- Prisms -----------------------------------------------------------------------------------------------------------

local function decals(p)
    local list = p.decals
    for k = 1, #list do
        local d = list[k]
        if detail >= d[11] and (d[7] == nil or d[7] + d[8] > 1e-6) then
            local x1, y1 = project(d[1], d[2], d[3])
            local x2, y2 = project(d[4], d[5], d[6])
            LinePainter.style(0, 0, 0, 1, d[9] + 3)
            LinePainter.line(x1, y1, x2, y2)
            LinePainter.style(edgeR, edgeG, edgeB, math.min(1, edgeA * d[10] * 1.3), d[9])
            LinePainter.line(x1, y1, x2, y2)
        end
    end
end

local function burners(p)
    if detail < 3 then
        return
    end
    LinePainter.style(edgeR, edgeG, edgeB, edgeA * 0.7, 1)
    for k = 1, #p.burners do
        local b = p.burners[k]
        local lastX, lastY
        for i = 0, 14 do
            local t = i / 14 * 2 * math.pi
            local sx, sy = project(b[1] + math.cos(t) * b[4], b[2] + math.sin(t) * b[4], b[3])
            if lastX ~= nil then
                LinePainter.line(lastX, lastY, sx, sy)
            end
            lastX, lastY = sx, sy
        end
    end
end

---A vehicle's wheels on the long sides the camera sees, at p.wheels along them: dark discs with rows and a rim.
local WHEEL_SIDES = { 2, 4 } -- a footprint's long sides (corners 2-3 and 4-1)

local function wheels(p)
    for s = 1, 2 do
        local side = WHEEL_SIDES[s]
        if p.seen[side] then
            local j = side % 4 + 1
            local ax, ay, cx2, cy2 = p.xs[side], p.ys[side], p.xs[j], p.ys[j]
            local ux, uy = cx2 - ax, cy2 - ay
            local length = math.sqrt(ux * ux + uy * uy)
            ux, uy = ux / length, uy / length
            for w = 1, #p.wheels do
                local t = p.wheels[w]
                local wx, wy = ax + (cx2 - ax) * t + p.nx[side] * 0.01, ay + (cy2 - ay) * t + p.ny[side] * 0.01
                local r, z = 0.3, p.z0 + 0.02
                local sx, sy = 0, 0
                for k = 1, 12 do
                    local th = (k - 1) / 12 * 2 * math.pi
                    px[k], py[k] = project(wx + ux * math.cos(th) * r, wy + uy * math.cos(th) * r,
                        z + math.sin(th) * r / 2.68)
                    sx, sy = sx + px[k], sy + py[k]
                end
                if look == EchoPainter.LIVE and LinePainter.quadsEnabled() then
                    black()
                    LinePainter.fillConvex(px, py, 12)
                    rowsStyle(0.55)
                    LinePainter.rowsConvex(px, py, 12)
                end
                for k = 1, 12 do
                    local m = k % 12 + 1
                    line(px[k], py[k], px[m], py[m], CREASE)
                end
            end
        end
    end
end

local function prism(p)
    local z1, cut = p.z1, false
    if p.cutV ~= nil and EchoShapes.facesCamera(p.cutV, p.cutLine, ox, oy) then
        if p.cutTop == nil then
            return -- gone on the camera's side: the wall over a doorway, a window's upper part
        end
        cut = true
        z1 = math.min(z1, p.z0 + p.cutTop)
    end
    local n, xs, ys = p.n, p.xs, p.ys
    local topX, topY = p.tx or xs, p.ty or ys
    for i = 1, n do
        bx[i], by[i] = project(xs[i], ys[i], p.z0)
        tx[i], ty[i] = project(topX[i], topY[i], z1)
    end
    local seen, skipFace, skipV = p.seen, p.skipFace, p.skipV
    local memory = look == EchoPainter.MEMORY
    if LinePainter.quadsEnabled() then
        for i = 1, n do
            if seen[i] and not (skipFace and skipFace[i]) then
                local j = i % n + 1
                local dx, dy = xs[j] - xs[i], ys[j] - ys[i]
                if dx * dx + dy * dy >= THIN_FACE * THIN_FACE then
                    black()
                    LinePainter.fill(bx[i], by[i], bx[j], by[j], tx[j], ty[j], tx[i], ty[i])
                    rowsStyle(p.glass and GLASS_LIGHT or faceLight(p, i))
                    LinePainter.rows(bx[i], by[i], bx[j], by[j], tx[j], ty[j], tx[i], ty[i])
                end
            end
        end
        if not p.thinTop then
            black()
            LinePainter.fillConvex(tx, ty, n)
            rowsStyle(TOP_LIGHT)
            LinePainter.rowsConvex(tx, ty, n)
        end
    end
    if not memory and not cut then
        if p.decals ~= nil then
            decals(p)
        end
        if p.burners ~= nil then
            burners(p)
        end
        if p.glass and detail >= 3 then
            LinePainter.style(edgeR, edgeG, edgeB, edgeA * 0.45, 1)
            for i = 1, n do
                if seen[i] then -- a glint across each pane the camera sees
                    local j = i % n + 1
                    local ux, uy, vx, vy = bx[j] - bx[i], by[j] - by[i], tx[i] - bx[i], ty[i] - by[i]
                    LinePainter.line(bx[i] + ux * 0.15 + vx * 0.2, by[i] + uy * 0.15 + vy * 0.2,
                        bx[i] + ux * 0.35 + vx * 0.85, by[i] + uy * 0.35 + vy * 0.85)
                end
            end
        end
    end
    if p.wheels then
        wheels(p)
    end
    local floor = p.z0 - math.floor(p.z0 + 1e-6) < 0.01
    for i = 1, n do
        local j = i % n + 1
        if not (skipFace and skipFace[i]) then
            if cut and p.dashWhenCut and seen[i] and not memory then
                LinePainter.style(edgeR, edgeG, edgeB, edgeA, 1.4)
                LinePainter.dashed(tx[i], ty[i], tx[j], ty[j], 5, 4) -- a window cut low: its sill's top dashed
            else
                line(tx[i], ty[i], tx[j], ty[j], seen[i] and CREASE or SILHOUETTE)
            end
            if floor and seen[i] then
                line(bx[i], by[i], bx[j], by[j], BASE)
            end
        end
        local prev = i > 1 and i - 1 or n
        if (seen[i] or seen[prev]) and not (skipV and skipV[i]) then
            line(bx[i], by[i], tx[i], ty[i], (seen[i] and seen[prev]) and CREASE or SILHOUETTE)
        end
    end
end

-- Window panes, crowns -----------------------------------------------------------------------------------------------

local function glass(g)
    if EchoShapes.facesCamera(g.cutV, g.cutLine, ox, oy) then
        return -- a window cut low has no pane
    end
    local x1, y1 = project(g.ax, g.ay, g.z0)
    local x2, y2 = project(g.bx, g.by, g.z0)
    local x3, y3 = project(g.bx, g.by, g.z1)
    local x4, y4 = project(g.ax, g.ay, g.z1)
    local mx, my, mz = (g.ax + g.bx) / 2, (g.ay + g.by) / 2, (g.z0 + g.z1) / 2
    if look == EchoPainter.LIVE and LinePainter.quadsEnabled() then
        black()
        LinePainter.fill(x1, y1, x2, y2, x3, y3, x4, y4)
        rowsStyle(GLASS_LIGHT)
        LinePainter.rows(x1, y1, x2, y2, x3, y3, x4, y4)
    end
    line(x1, y1, x2, y2, CREASE)
    line(x2, y2, x3, y3, CREASE)
    line(x3, y3, x4, y4, CREASE)
    line(x4, y4, x1, y1, CREASE)
    local cx1, cy1 = project(mx, my, g.z0)
    local cx2, cy2 = project(mx, my, g.z1)
    line(cx1, cy1, cx2, cy2, CREASE)
    local hx1, hy1 = project(g.ax, g.ay, mz)
    local hx2, hy2 = project(g.bx, g.by, mz)
    line(hx1, hy1, hx2, hy2, CREASE)
    if look == EchoPainter.LIVE and detail >= 3 then
        local ax1, ay1 = project(g.ax + (g.bx - g.ax) * 0.12, g.ay + (g.by - g.ay) * 0.12, mz + 0.04)
        local ax2, ay2 = project(g.ax + (g.bx - g.ax) * 0.36, g.ay + (g.by - g.ay) * 0.36, g.z1 - 0.04)
        LinePainter.style(edgeR, edgeG, edgeB, edgeA * 0.4, 1)
        LinePainter.line(ax1, ay1, ax2, ay2)
    end
end

local CROWN_POINTS = 24

local function crown(c)
    local cx, cy = project(c.x, c.y, c.z)
    local level = Projection.levelHeight(proj)
    local rx, ry = 0.48 * level * c.r, 0.365 * level * c.r * (c.rise or 1) -- a bush is rounder than a tree's crown
    for i = 1, CROWN_POINTS do
        local t = (i - 1) / CROWN_POINTS * 2 * math.pi
        local w = 1 + 0.1 * math.sin(5 * t + c.seed) + 0.06 * math.sin(9 * t + c.seed * 1.7)
        px[i], py[i] = cx + math.cos(t) * rx * w, cy + math.sin(t) * ry * w
    end
    if LinePainter.quadsEnabled() then
        black()
        LinePainter.fillFan(cx, cy, px, py, CROWN_POINTS)
        rowsStyle(0.7)
        LinePainter.rowsFan(cx, cy, px, py, CROWN_POINTS)
    end
    for i = 1, CROWN_POINTS do
        local j = i % CROWN_POINTS + 1
        line(px[i], py[i], px[j], py[j], SILHOUETTE)
    end
end

-- Characters -------------------------------------------------------------------------------------------------------
-- Drawn upright on screen from their feet, in levels: u forward (the way they face on screen), v up. Humans are about
-- 0.72 levels tall.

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

-- Lying, a line figure is drawn flat as one crawling; reeling back, as one lunging; going down, as one lying.
ZOMBIE_POSES[EchoShapes.LIE_BACK] = ZOMBIE_POSES[EchoShapes.CRAWL]
ZOMBIE_POSES[EchoShapes.LIE_FRONT] = ZOMBIE_POSES[EchoShapes.CRAWL]
ZOMBIE_POSES[EchoShapes.STAGGER] = ZOMBIE_POSES[EchoShapes.ATTACK]
ZOMBIE_POSES[EchoShapes.FALL] = ZOMBIE_POSES[EchoShapes.CRAWL]
PERSON_POSES[EchoShapes.LIE_BACK] = ZOMBIE_POSES[EchoShapes.CRAWL]
PERSON_POSES[EchoShapes.LIE_FRONT] = ZOMBIE_POSES[EchoShapes.CRAWL]

---A skeleton for walkSkeleton to fill, one per walking figure: no tables are made per frame.
function EchoPainter.newSkeleton()
    return skeleton({ 0, 0 }, { 0, 0 }, { 0, 0 }, { { 0, 0, 0, 0, 0, 0 }, { 0, 0, 0, 0, 0, 0 },
        { 0, 0, 0, 0, 0, 0 }, { 0, 0, 0, 0, 0, 0 } })
end

-- An arm from the shoulder, on the body's line, through the elbow to the hand; k from -1 (back) to 1 (forward).
local function swingArm(limb, k, run, lean)
    local shoulder = 0.7 * lean
    limb[1], limb[2] = shoulder, 0.56
    limb[3], limb[4] = shoulder + 0.02 + 0.06 * k, 0.45 + 0.02 * run
    limb[5], limb[6] = shoulder + 0.1 * k + 0.05 * run, 0.35 + 0.02 * math.max(0, k) + 0.09 * run
end

-- A leg from the hip through the knee to the foot; the leg swinging forward lifts its foot and bends its knee.
local function swingLeg(limb, k, lift)
    limb[1], limb[2] = 0, 0.31
    limb[3], limb[4] = 0.03 + 0.07 * k + 0.03 * lift, 0.16 + 0.025 * math.max(0, k) + 0.02 * lift
    limb[5], limb[6] = 0.15 * k, 0.05 * lift
end

---Fills `out` (newSkeleton) with a walk cycle seen from the side, as the figures are: both hips and both shoulders on
---the body's line, one leg and the opposite arm forward while the others are back, and the foot coming through lifted.
---@param phase number radians along the cycle (a full turn is two steps)
---@param amplitude number how far the limbs swing: 1 walking, more running, less starting or stopping
---@param lean number how far the upper body leans forward (screen units of the figure, running)
function EchoPainter.walkSkeleton(out, phase, amplitude, lean)
    local sw, cw = math.sin(phase), math.cos(phase)
    local run = math.max(0, math.min(1, (amplitude - 1) / 0.3))
    out.head[1], out.head[2] = 0.025 + lean, 0.70 - 0.006 * math.abs(sw) * amplitude - 0.01 * run
    out.neck[1], out.neck[2] = 0.02 + 0.8 * lean, 0.60 - 0.008 * run
    out.hip[1], out.hip[2] = 0, 0.31
    local limbs = out.limbs
    swingArm(limbs[1], -sw * amplitude, run, lean)
    swingArm(limbs[2], sw * amplitude, run, lean)
    swingLeg(limbs[3], sw * amplitude, math.max(0, cw) * amplitude)
    swingLeg(limbs[4], -sw * amplitude, math.max(0, -cw) * amplitude)
    return out
end

-- An animal on four legs, in shares of its height: body, legs, neck, tail (u1, v1, u2, v2, width), head.
local ANIMAL_PARTS = {
    { -0.5, 0.58, 0.38, 0.6, 0.32 },
    { 0.3, 0.45, 0.33, 0, 0.07 }, { 0.2, 0.45, 0.18, 0, 0.07 }, { -0.38, 0.45, -0.41, 0, 0.07 },
    { -0.3, 0.45, -0.28, 0, 0.07 },
    { 0.38, 0.65, 0.58, 0.88, 0.12 }, { -0.55, 0.68, -0.68, 0.5, 0.04 },
}
local ANIMAL_HEAD = { 0.66, 0.95, 0.1 }

-- The figure being drawn, as screen-space parts: segments (x1, y1, x2, y2, width), a torso quad, a head polygon.
local segX1, segY1, segX2, segY2, segW = {}, {}, {}, {}, {}
local segments = 0
local torso = {}
local headX, headY, headR = 0, 0, 0
local hasTorso = false

local function addSegment(x1, y1, x2, y2, width)
    segments = segments + 1
    segX1[segments], segY1[segments], segX2[segments], segY2[segments], segW[segments] = x1, y1, x2, y2, width
end

local function buildParts(s, x, y, z)
    local footX, footY = project(x, y, z)
    local level = Projection.levelHeight(proj)
    local side = (s.fx or 0) * proj.ax + (s.fy or 0) * proj.bx
    local facing = side < 0 and -1 or 1
    segments, hasTorso = 0, false
    if s.character == EchoShapes.ANIMAL then
        local h = (s.height or EchoShapes.animalHeight(nil)) * level
        for i = 1, #ANIMAL_PARTS do
            local a = ANIMAL_PARTS[i]
            addSegment(footX + a[1] * h * facing, footY - a[2] * h, footX + a[3] * h * facing, footY - a[4] * h, a[5] * h)
        end
        headX, headY, headR = footX + ANIMAL_HEAD[1] * h * facing, footY - ANIMAL_HEAD[2] * h, ANIMAL_HEAD[3] * h
        return
    end
    local unit = level * 0.93
    local poses = s.character == EchoShapes.ZOMBIE and ZOMBIE_POSES or PERSON_POSES
    local pose = s.skeleton or poses[s.pose] or poses[EchoShapes.STAND]
    local du = unit * facing
    local nx, ny = footX + pose.neck[1] * du, footY - pose.neck[2] * unit
    local hx, hy = footX + pose.hip[1] * du, footY - pose.hip[2] * unit
    local sx, sy = hx - nx, hy - ny
    local length = math.sqrt(sx * sx + sy * sy)
    if length > 0 then
        sx, sy = sx / length, sy / length
    end
    local qx, qy = -sy, sx
    local shoulder, hips = 0.062 * unit, 0.048 * unit
    torso[1], torso[2] = nx + qx * shoulder, ny + qy * shoulder
    torso[3], torso[4] = nx - qx * shoulder, ny - qy * shoulder
    torso[5], torso[6] = hx - qx * hips, hy - qy * hips
    torso[7], torso[8] = hx + qx * hips, hy + qy * hips
    hasTorso = true
    headX, headY = footX + pose.head[1] * du, footY - pose.head[2] * unit
    headR = (pose.head[3] or 0.072) * unit
    addSegment(headX, headY, nx, ny, 0.04 * unit)
    for i = 1, #pose.limbs do
        local limb = pose.limbs[i]
        local width = (i <= 2 and 0.042 or 0.052) * unit
        for k = 1, #limb - 3, 2 do
            addSegment(footX + limb[k] * du, footY - limb[k + 1] * unit, footX + limb[k + 2] * du,
                footY - limb[k + 3] * unit, width)
        end
    end
end

---One segment of a body as a quad `grow` pixels wider than itself, longer by half its width at each end, so
---joints close up.
local function segmentQuad(i, grow)
    local x1, y1, x2, y2 = segX1[i], segY1[i], segX2[i], segY2[i]
    local dx, dy = x2 - x1, y2 - y1
    local length = math.sqrt(dx * dx + dy * dy)
    if length == 0 then
        dx, dy, length = 0, 1, 1
    end
    dx, dy = dx / length, dy / length
    local half = segW[i] / 2 + grow
    local ex, ey = dx * half, dy * half
    local wx, wy = -dy * half, dx * half
    px[1], py[1] = x1 - ex + wx, y1 - ey + wy
    px[2], py[2] = x2 + ex + wx, y2 + ey + wy
    px[3], py[3] = x2 + ex - wx, y2 + ey - wy
    px[4], py[4] = x1 - ex - wx, y1 - ey - wy
end

local function headPolygon(grow)
    local r = headR + grow
    for k = 1, 8 do
        local t = (k - 1) / 8 * 2 * math.pi
        px[k], py[k] = headX + math.cos(t) * r, headY + math.sin(t) * r * 1.08
    end
end

local function torsoPolygon(grow)
    local cx, cy = (torso[1] + torso[3] + torso[5] + torso[7]) / 4, (torso[2] + torso[4] + torso[6] + torso[8]) / 4
    for k = 1, 4 do
        local x, y = torso[2 * k - 1], torso[2 * k]
        local dx, dy = x - cx, y - cy
        local length = math.sqrt(dx * dx + dy * dy)
        if length > 0 then
            x, y = x + dx / length * grow, y + dy / length * grow
        end
        px[k], py[k] = x, y
    end
end

---Every part filled (fill = true) or carrying rows, `grow` pixels wider than itself.
local function body(rowsToo, grow)
    for i = 1, segments do
        segmentQuad(i, grow)
        if rowsToo then LinePainter.rowsConvex(px, py, 4) else LinePainter.fillConvex(px, py, 4) end
    end
    if hasTorso then
        torsoPolygon(grow)
        if rowsToo then LinePainter.rowsConvex(px, py, 4) else LinePainter.fillConvex(px, py, 4) end
    end
    headPolygon(grow)
    if rowsToo then LinePainter.rowsConvex(px, py, 8) else LinePainter.fillConvex(px, py, 8) end
end

---The outline of the whole body when quads cannot be drawn: each part's outline.
local function outlineBody()
    for i = 1, segments do
        segmentQuad(i, 0)
        for k = 1, 4 do
            local m = k % 4 + 1
            LinePainter.line(px[k], py[k], px[m], py[m])
        end
    end
    headPolygon(0)
    for k = 1, 8 do
        local m = k % 8 + 1
        LinePainter.line(px[k], py[k], px[m], py[m])
    end
end

-- The game's own frames (FigureSprites): which pose a figure's pose is drawn with, per set.
local FRAME_POSES = {
    person = { stand = "stand", walk = "walk", sit = "sit", attack = "stand", crawl = "sitground",
        lieback = "sitground", liefront = "sitground", stagger = "stand", fall = "sitground" },
    zombie = { stand = "stand", walk = "walk", attack = "attack", crawl = "crawl", sit = "stand",
        lieback = "floorback", liefront = "floorfront", stagger = "stagger", fall = "fall" },
}
local FADE_OUT = 0.15 -- below this strength a frame also fades out, as solids stop being drawn

-- Where the last figure drawn as a frame went on screen, for the player's own figure (PlayerAvatar).
local frameLeft, frameTop, frameRight, frameBottom = 0, 0, 0, 0

---A person or a zombie as a frame of the game's own model; false when it cannot be (an animal, no frames). A figure
---can choose its frame (spritePose, spriteFrame: the player's own); others take their pose's, the stride's frame
---varying from figure to figure.
local function frameFigure(s, x, y, z)
    if s.character == EchoShapes.ANIMAL or look ~= EchoPainter.LIVE or not FigureSprites.available() then
        return false
    end
    local set = s.character == EchoShapes.ZOMBIE and FigureSprites.ZOMBIE or FigureSprites.PERSON
    local pose = s.spritePose or FRAME_POSES[set][s.pose] or "stand"
    local k = s.spriteFrame
    if k == nil then
        k = math.floor(math.abs(x * 7.13 + y * 3.71)) + 1 -- a figure standing still keeps its frame
        if set == FigureSprites.PERSON and pose == "walk" then
            k = 3 -- a person caught walking: mid-stride
        end
    end
    local frame = FigureSprites.frame(set, pose, FigureSprites.direction(s.fx or 0, s.fy or 1), k)
    if frame == nil then
        return false
    end
    local b = s.self and 1 or math.min(1, strength ^ 0.6 * (1 + 0.25 * flash))
    LinePainter.style(b, b, b, s.self and 1 or math.min(1, strength / FADE_OUT))
    frameLeft, frameTop, frameRight, frameBottom = FigureSprites.draw(proj, frame, x, y, z)
    return true
end

local function figure(s, x, y, z)
    if frameFigure(s, x, y, z) then
        return
    end
    buildParts(s, x, y, z)
    local zombie = s.character == EchoShapes.ZOMBIE
    local echo = Config.echo
    setColours(zombie and echo.zombieEdgeColor or echo.edgeColor, zombie and echo.zombieRowsColor or echo.rowsColor)
    if not LinePainter.quadsEnabled() then
        LinePainter.style(edgeR, edgeG, edgeB, edgeA, 1)
        outlineBody()
        return
    end
    if glowOn and detail >= 3 then
        local glow = zombie and echo.zombieGlowColor or echo.glowColor
        LinePainter.style(glow[1], glow[2], glow[3], edgeA * 0.06)
        body(false, 6)
    end
    -- The rim: every part a little wider in the outline colour, opaque (premultiplied), so overlaps leave no seams;
    -- then every part at its own size in black; then rows across it.
    LinePainter.style(edgeR * edgeA, edgeG * edgeA, edgeB * edgeA, 1)
    body(false, 2)
    black()
    body(false, 0)
    LinePainter.style(rowsR, rowsG, rowsB, math.min(1, rowsA))
    body(true, 0)
end

-- Public -----------------------------------------------------------------------------------------------------------

---Draws one solid (EchoSolids).
---@param a number strength 0..1: a pulse's distance and fade, memory's familiarity, a sound's fade
---@param f number|nil flash: how freshly the wave reached it (0 none, 1 just now)
---@param d integer|nil detail (EchoPainter.detail); memory ignores it
function EchoPainter.solid(s, a, f, d)
    strength, flash, detail = a, f or 0, d or 5
    local kind = s.kind
    if kind == EchoSolids.FIGURE then
        local shape = s.shape
        figure(shape, shape.x, shape.y, shape.z)
        return
    end
    local echo = Config.echo
    setColours(echo.edgeColor, echo.rowsColor)
    if kind == EchoSolids.PRISM then
        prism(s)
    elseif kind == EchoSolids.GLASS then
        glass(s)
    elseif kind == EchoSolids.CROWN then
        crown(s)
    end
end

---A character's silhouette standing at (x, y, z), which may differ from where it was seen (a figure that follows its
---living character: sandbox FreezeMovingEntities off).
function EchoPainter.figureAt(shape, a, f, d, x, y, z)
    strength, flash, detail = a, f or 0, d or 5
    frameLeft = nil
    figure(shape, x, y, z)
end

---Switches the soft glow under near outlines on or off (off while drawing again what was drawn once already).
function EchoPainter.setGlow(on)
    glowOn = on
end

---@return number|nil left, number top, number right, number bottom: where the last figureAt drew its frame on screen,
---  nil when it drew a silhouette by line instead
function EchoPainter.lastFrameRect()
    if frameLeft == nil then
        return nil
    end
    return frameLeft, frameTop, frameRight, frameBottom
end

-- Room for text above a head ------------------------------------------------------------------------------------
-- The game draws halo notes and speech over this layer, or under it when WorldLayer falls back to drawing before the
-- UI; while a player's text shows, fills and rows leave room for it above their head, so it stands on black.
-- getHaloTimerCount (the halo note's clock, 0 when none shows) and isSpeaking have no vanilla Lua caller ([bytecode]
-- IsoGameCharacter): if they fail, text may be covered, nothing else breaks.
local TEXT_WIDTH, TEXT_HEIGHT = 520, 170 -- screen pixels: text does not zoom
local textBroken = false
local textPlayer

local function textShows()
    return textPlayer:getHaloTimerCount() > 0 or textPlayer:isSpeaking()
end

---Call after LinePainter.begin: keeps fills and rows out of the place above the player's head while text shows there.
function EchoPainter.leaveRoomForText(player, projection)
    if textBroken or player == nil then
        return
    end
    textPlayer = player
    local ok, shows = pcall(textShows)
    textPlayer = nil
    if not ok then
        textBroken = true
        Log.warn("reading a player's halo text failed (" .. tostring(shows) .. "); the echo may cover it")
        return
    end
    if shows then
        local x, y = Projection.toScreen(projection, player:getX(), player:getY(), player:getZ())
        local head = y - 0.72 * Projection.levelHeight(projection)
        LinePainter.hole(x - TEXT_WIDTH / 2, head - TEXT_HEIGHT, TEXT_WIDTH, TEXT_HEIGHT + 20)
    end
end

---One quad of a pulse's floor (EchoFloor): squares x1 .. x2 - 1 of row y on level z, carrying the rows at opacity `a`.
---It is not filled: the world under it is black already, and whatever stands on it is drawn after it.
function EchoPainter.floor(x1, x2, y, z, a)
    local colour = Config.echo.rowsColor
    local x1s, y1s = project(x1, y, z)
    local x2s, y2s = project(x2, y, z)
    local x3s, y3s = project(x2, y + 1, z)
    local x4s, y4s = project(x1, y + 1, z)
    LinePainter.style(colour[1], colour[2], colour[3], math.min(1, a))
    LinePainter.rows(x1s, y1s, x2s, y2s, x3s, y3s, x4s, y4s)
end

-- Unit circles by segment count, computed once.
local unitCircles = {}

local function unitCircle(segments)
    local circle = unitCircles[segments]
    if circle == nil then
        circle = { {}, {} }
        for i = 0, segments do
            circle[1][i], circle[2][i] = math.cos(i / segments * 2 * math.pi), math.sin(i / segments * 2 * math.pi)
        end
        unitCircles[segments] = circle
    end
    return circle[1], circle[2]
end

local RIPPLES = { { 0, 1, true }, { 0.35, 0.42, false }, { 0.75, 0.18, false } } -- behind the front, opacity, glow

local function frontSegments(radius)
    return math.max(36, math.min(288, math.ceil(radius * 18)))
end

---The most lines the front takes at `radius`: its ring with a glow and two ripples.
function EchoPainter.frontCost(radius)
    return 4 * frontSegments(radius)
end

---The pulse front: a ring on the floor of level z around (cx, cy) with two fainter ripples behind it, drawn only
---where the wave went: reached(squareX, squareY) says whether it reached a square (nil: everywhere).
function EchoPainter.front(cx, cy, z, radius, a, reached)
    local ring = Config.echo.ringColor
    local glow = Config.echo.glowColor
    for r = 1, #RIPPLES do
        local ripple = RIPPLES[r]
        local radiusHere = radius - ripple[1]
        if radiusHere > 0.08 then
            local count = frontSegments(radiusHere)
            local cos, sin = unitCircle(count)
            local alpha = a * ripple[2]
            for i = 0, count - 1 do
                local mid = (i + 0.5) / count * 2 * math.pi
                if reached == nil or reached(math.floor(cx + math.cos(mid) * radiusHere),
                    math.floor(cy + math.sin(mid) * radiusHere)) then
                    local x1, y1 = project(cx + cos[i] * radiusHere, cy + sin[i] * radiusHere, z)
                    local x2, y2 = project(cx + cos[i + 1] * radiusHere, cy + sin[i + 1] * radiusHere, z)
                    if ripple[3] then
                        LinePainter.style(glow[1], glow[2], glow[3], alpha * 0.1, 8)
                        LinePainter.line(x1, y1, x2, y2)
                    end
                    LinePainter.style(ring[1], ring[2], ring[3], alpha, 1.8)
                    LinePainter.line(x1, y1, x2, y2)
                end
            end
        end
    end
end

return EchoPainter
