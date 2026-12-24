---Screen drawing for the mod's overlays (echolocation, sounds, spatial memory; WorldLayer draws them): lines, filled
---quadrilaterals and rows. Each overlay starts a budget for each player it draws (begin), so a crowded scene cannot
---stall the game; every line and every quad counts once. They draw on the whole screen, so each player's
---drawing is clipped to their own viewport (clipTo): in split-screen nothing of one player's perception reaches another's
---view, and what is off screen costs nothing.
---SpriteRenderer's line and polygon calls have no vanilla Lua caller; their signatures come from the bytecode
---(docs/game-api.md §8). renderlinef takes float coordinates and a half-width at each end; renderline rounds coordinates
---down to whole pixels; renderPoly draws a quad in one colour, or with a texture and a UV for each corner.
---Rows (look G, design D8): every surface carries level lines that line up across the whole screen. They are one
---texture of level lines (media/ui/TotalBlindness_Rows*.png) drawn on a quad with UVs taken from the quad's own screen
---positions, so a face of any size is one call and the rows of all faces fall on the same screen rows.
---Images (design D10): a piece of a texture over a screen rectangle (a figure's frame), its UVs also following the
---screen, so a clipped part still shows its own piece.
---The game draws the text above heads (halo notes, speech) over this layer (WorldLayer), but before the UI when the
---layer falls back there, where opaque quads could hide it: while a player's text shows, fills and rows leave a
---rectangle above their head empty (hole), which also keeps the text on black; lines still cross it.
---If a game call throws, the next way is used: callers run their frame in pcall and call LinePainter.fallBack() when
---drawFailed() says the game's call was what failed. A failing quad call switches quads off (outlines stay).
---Widths are in screen pixels.
local Dashes = require("TotalBlindness/Dashes")

local LinePainter = {}

local MODES = { "renderlinef", "renderline", "renderPoly" }
local mode = 1
local quadsOn = true -- false once renderPoly threw: fills and rows are skipped, outlines go on

-- Per-frame state in upvalues, so the dash callback needs no closure per line.
local renderer
local red, green, blue, alpha, thickness = 1, 1, 1, 1, 1
local budget = 0
local inDraw = nil     -- "line" or "quad" while the game's call runs; stays set when it threw
local failedCall = nil -- what drawFailed() found, for fallBack()
local clipping, left, top, right, bottom = false, 0, 0, 0, 0
local holing, holeLeft, holeTop, holeRight, holeBottom = false, 0, 0, 0, 0

-- The rows texture and how a screen y becomes its v (a tall texture of level lines, one texel per screen pixel).
local rowsTexture, rowsU, rowsV0, rowsScale = nil, 0.5, 0, 0
local rowsFor = nil -- the texture rowsU/rowsV0/rowsScale were read from

-- What a quad carries: nothing (a fill in the colour), rows (true), or the image being drawn (IMAGE), whose UVs come
-- from screen positions: u = imgU0 + (x - imgX) * imgUScale, v likewise.
local IMAGE = "image"
local imageTexture, imgX, imgY, imgU0, imgV0, imgUScale, imgVScale = nil, 0, 0, 0, 0, 0, 0

-- Scratch polygons for clipping: no tables are made per call.
local ax, ay, bx, by, sx, sy = {}, {}, {}, {}, {}, {}
local FAR = 1e9

-- The fade texture's ends, half a texel in (it is 64 wide), so that its two edges never blend into each other.
local FADE_FROM, FADE_TO = 0.5 / 64, 63.5 / 64

---Starts drawing with at most maxDraws lines and quads, unclipped; each dash counts as one line.
function LinePainter.begin(maxDraws)
    renderer = getRenderer()
    budget = maxDraws
    clipping = false
    holing = false
end

---Keeps fills and rows out of the rectangle (x, y, w, h) until the next begin: room for text above a head.
function LinePainter.hole(x, y, w, h)
    holing, holeLeft, holeTop, holeRight, holeBottom = true, x, y, x + w, y + h
end

---Clips the next lines to the rectangle (x, y, w, h) in screen pixels.
function LinePainter.clip(x, y, w, h)
    clipping, left, top, right, bottom = true, x, y, x + w, y + h
end

---Clips the next lines to a player's viewport (split-screen aware).
function LinePainter.clipTo(playerIndex)
    LinePainter.clip(getPlayerScreenLeft(playerIndex), getPlayerScreenTop(playerIndex),
        getPlayerScreenWidth(playerIndex), getPlayerScreenHeight(playerIndex))
end

---Pure: the part of the segment inside the rectangle (Liang-Barsky), or nil when none is.
---@return number|nil x1, number y1, number x2, number y2
function LinePainter.clipSegment(x1, y1, x2, y2, minX, minY, maxX, maxY)
    local dx, dy = x2 - x1, y2 - y1
    local t0, t1 = 0, 1
    for side = 1, 4 do
        local p, q
        if side == 1 then
            p, q = -dx, x1 - minX
        elseif side == 2 then
            p, q = dx, maxX - x1
        elseif side == 3 then
            p, q = -dy, y1 - minY
        else
            p, q = dy, maxY - y1
        end
        if p == 0 then
            if q < 0 then
                return nil -- parallel to this side and outside it
            end
        else
            local r = q / p
            if p < 0 then
                if r > t1 then
                    return nil
                elseif r > t0 then
                    t0 = r
                end
            elseif r < t0 then
                return nil
            elseif r < t1 then
                t1 = r
            end
        end
    end
    return x1 + dx * t0, y1 + dy * t0, x1 + dx * t1, y1 + dy * t1
end

---Sets the colour, opacity and (optionally) width of the next lines and quads.
function LinePainter.style(r, g, b, a, width)
    red, green, blue, alpha = r, g, b, a
    if width ~= nil then
        thickness = width
    end
end

function LinePainter.alpha(a)
    alpha = a
end

---@return integer lines and quads still allowed in this frame
function LinePainter.remaining()
    return budget
end

local function render(x1, y1, x2, y2)
    inDraw = "line"
    local half = thickness / 2
    if mode == 1 then
        renderer:renderlinef(nil, x1, y1, x2, y2, red, green, blue, alpha, half, half)
    elseif mode == 2 then
        renderer:renderline(nil, x1, y1, x2, y2, red, green, blue, alpha, half)
    else
        local dx, dy = x2 - x1, y2 - y1
        local length = math.sqrt(dx * dx + dy * dy)
        if length > 0 then
            local nx, ny = -dy / length * half, dx / length * half
            renderer:renderPoly(x1 + nx, y1 + ny, x2 + nx, y2 + ny, x2 - nx, y2 - ny, x1 - nx, y1 - ny, red, green,
                blue, alpha)
        end
    end
    inDraw = nil
end

---Draws what is inside the clip; returns false when nothing was (the dash callback: those dashes cost nothing).
local function draw(x1, y1, x2, y2)
    if clipping then
        x1, y1, x2, y2 = LinePainter.clipSegment(x1, y1, x2, y2, left, top, right, bottom)
        if x1 == nil then
            return false
        end
    end
    render(x1, y1, x2, y2)
    return true
end

---One solid screen line.
function LinePainter.line(x1, y1, x2, y2)
    if budget > 0 and draw(x1, y1, x2, y2) then
        budget = budget - 1
    end
end

---One dashed screen line; the pattern restarts at every line, and only dashes inside the clip count.
function LinePainter.dashed(x1, y1, x2, y2, dash, gap)
    if budget <= 0 or (clipping and LinePainter.clipSegment(x1, y1, x2, y2, left, top, right, bottom) == nil) then
        return
    end
    budget = budget - Dashes.line(x1, y1, x2, y2, dash, gap, budget, draw)
end

-- Quads ------------------------------------------------------------------------------------------------------------

-- A rows texture's measures (Texture: no vanilla Lua caller for the UV getters; read once, in pcall).
local measured
local function measure()
    local height = measured:getHeight()
    local v0, v1 = measured:getYStart(), measured:getYEnd()
    return height, (measured:getXStart() + measured:getXEnd()) / 2, v0, v1
end

---Uses `texture` (a tall texture of level lines) for the next rows, or none: rows are then skipped. Its measures are
---read once it has loaded (a texture still loading has no height: no rows until it has); if they cannot be read, the
---mod's own textures' are assumed (a power of two: UVs 0..1, 4096 rows).
function LinePainter.setRows(texture)
    if texture ~= nil and texture ~= rowsFor then
        measured = texture
        local ok, height, u, v0, v1 = pcall(measure)
        measured = nil
        if not ok then
            height, u, v0, v1 = 4096, 0.5, 0, 1
        end
        if height == nil or height <= 0 then
            rowsTexture = nil
            return
        end
        rowsU, rowsV0, rowsScale, rowsFor = u, v0, (v1 - v0) / height, texture
    end
    rowsTexture = texture
end

---@return boolean whether fills and rows are drawn at all (false after renderPoly failed)
function LinePainter.quadsEnabled()
    return quadsOn
end

local function emit(textured, x1, y1, x2, y2, x3, y3, x4, y4)
    inDraw = "quad"
    if textured == IMAGE then
        renderer:renderPoly(imageTexture, x1, y1, x2, y2, x3, y3, x4, y4, red, green, blue, alpha,
            imgU0 + (x1 - imgX) * imgUScale, imgV0 + (y1 - imgY) * imgVScale,
            imgU0 + (x2 - imgX) * imgUScale, imgV0 + (y2 - imgY) * imgVScale,
            imgU0 + (x3 - imgX) * imgUScale, imgV0 + (y3 - imgY) * imgVScale,
            imgU0 + (x4 - imgX) * imgUScale, imgV0 + (y4 - imgY) * imgVScale)
    elseif textured then
        renderer:renderPoly(rowsTexture, x1, y1, x2, y2, x3, y3, x4, y4, red, green, blue, alpha,
            rowsU, rowsV0 + y1 * rowsScale, rowsU, rowsV0 + y2 * rowsScale, rowsU, rowsV0 + y3 * rowsScale,
            rowsU, rowsV0 + y4 * rowsScale)
    else
        renderer:renderPoly(x1, y1, x2, y2, x3, y3, x4, y4, red, green, blue, alpha)
    end
    inDraw = nil
end

---Pure: one Sutherland-Hodgman pass. Keeps the part of the polygon (xs, ys, n) on one side of a vertical (onX) or
---horizontal line at `bound`: at or above it when keepAbove, at or below it otherwise; writes into (ox, oy).
---@return integer the vertex count written
function LinePainter.clipPass(xs, ys, n, ox, oy, onX, bound, keepAbove)
    if n == 0 then
        return 0
    end
    local m = 0
    local sx, sy = xs[n], ys[n]
    local sv = onX and sx or sy
    local sIn
    if keepAbove then sIn = sv >= bound else sIn = sv <= bound end
    for i = 1, n do
        local ex, ey = xs[i], ys[i]
        local ev = onX and ex or ey
        local eIn
        if keepAbove then eIn = ev >= bound else eIn = ev <= bound end
        if eIn ~= sIn then
            local t = (bound - sv) / (ev - sv)
            m = m + 1
            ox[m], oy[m] = sx + (ex - sx) * t, sy + (ey - sy) * t
        end
        if eIn then
            m = m + 1
            ox[m], oy[m] = ex, ey
        end
        sx, sy, sv, sIn = ex, ey, ev, eIn
    end
    return m
end

---Draws the convex polygon in (ax, ay) as a fan of quads, the last one a triangle when the count is odd.
local function fan(textured, n)
    local i = 2
    while i + 1 <= n and budget > 0 do
        local j = (i + 2 <= n) and i + 2 or i + 1
        emit(textured, ax[1], ay[1], ax[i], ay[i], ax[i + 1], ay[i + 1], ax[j], ay[j])
        budget = budget - 1
        i = i + 2
    end
end

---Clips the polygon in (ax, ay, n) to a rectangle, in place.
local function clipRect(n, minX, minY, maxX, maxY)
    n = LinePainter.clipPass(ax, ay, n, bx, by, true, minX, true)
    n = LinePainter.clipPass(bx, by, n, ax, ay, true, maxX, false)
    n = LinePainter.clipPass(ax, ay, n, bx, by, false, minY, true)
    return LinePainter.clipPass(bx, by, n, ax, ay, false, maxY, false)
end

---Draws the polygon in (ax, ay, n) around the hole: the parts above, below, left and right of it.
local function aroundHole(textured, n)
    for i = 1, n do
        sx[i], sy[i] = ax[i], ay[i]
    end
    for band = 1, 4 do
        for i = 1, n do
            ax[i], ay[i] = sx[i], sy[i]
        end
        local m
        if band == 1 then
            m = clipRect(n, -FAR, -FAR, FAR, holeTop)
        elseif band == 2 then
            m = clipRect(n, -FAR, holeBottom, FAR, FAR)
        elseif band == 3 then
            m = clipRect(n, -FAR, holeTop, holeLeft, holeBottom)
        else
            m = clipRect(n, holeRight, holeTop, FAR, holeBottom)
        end
        if m >= 3 then
            fan(textured, m)
        end
    end
end

---Draws the convex polygon already in (ax, ay, n), clipped to the viewport.
local function convex(textured, n)
    if budget <= 0 or not quadsOn or (textured == true and rowsTexture == nil) or n < 3 then
        return
    end
    local minX, maxX, minY, maxY = ax[1], ax[1], ay[1], ay[1]
    for i = 2, n do
        local x, y = ax[i], ay[i]
        if x < minX then minX = x elseif x > maxX then maxX = x end
        if y < minY then minY = y elseif y > maxY then maxY = y end
    end
    if clipping then
        if maxX <= left or minX >= right or maxY <= top or minY >= bottom then
            return -- off this view: costs nothing
        end
        if minX < left or maxX > right or minY < top or maxY > bottom then
            n = clipRect(n, left, top, right, bottom)
            if n < 3 then
                return
            end
        end
    end
    if holing and maxX > holeLeft and minX < holeRight and maxY > holeTop and minY < holeBottom then
        aroundHole(textured, n)
        return
    end
    fan(textured, n)
end

local function quad(textured, x1, y1, x2, y2, x3, y3, x4, y4)
    ax[1], ay[1], ax[2], ay[2], ax[3], ay[3], ax[4], ay[4] = x1, y1, x2, y2, x3, y3, x4, y4
    convex(textured, 4)
end

---A convex quad in the current colour.
function LinePainter.fill(x1, y1, x2, y2, x3, y3, x4, y4)
    quad(false, x1, y1, x2, y2, x3, y3, x4, y4)
end

---A convex quad's rows in the current colour (setRows).
function LinePainter.rows(x1, y1, x2, y2, x3, y3, x4, y4)
    quad(true, x1, y1, x2, y2, x3, y3, x4, y4)
end

---The piece u0..u1, v0..v1 of `texture` over the screen rectangle (x, y, w, h), in the current colour, which
---multiplies it: one quad, clipped and kept off the text above a head as fills are.
function LinePainter.image(texture, x, y, w, h, u0, v0, u1, v1)
    if texture == nil or w <= 0 or h <= 0 then
        return
    end
    imageTexture, imgX, imgY = texture, x, y
    imgU0, imgV0, imgUScale, imgVScale = u0, v0, (u1 - u0) / w, (v1 - v0) / h
    quad(IMAGE, x, y, x + w, y, x + w, y + h, x, y + h)
    imageTexture = nil
end

---A quad that fades in the current colour from nothing along its side 1-4 to the full opacity along its side 2-3.
---`texture` is a power of two in size and its opacity rises from left to right (media/ui/TotalBlindness_Fade.png).
---Not clipped to the view: for small quads around a character on the screen.
function LinePainter.fade(texture, x1, y1, x2, y2, x3, y3, x4, y4)
    if texture == nil or budget <= 0 or not quadsOn then
        return
    end
    inDraw = "quad"
    renderer:renderPoly(texture, x1, y1, x2, y2, x3, y3, x4, y4, red, green, blue, alpha, FADE_FROM, 0.5, FADE_TO, 0.5,
        FADE_TO, 0.5, FADE_FROM, 0.5)
    inDraw = nil
    budget = budget - 1
end

local function copy(xs, ys, n)
    for i = 1, n do
        ax[i], ay[i] = xs[i], ys[i]
    end
end

---A convex polygon (xs, ys, n) in the current colour, or its rows.
function LinePainter.fillConvex(xs, ys, n)
    copy(xs, ys, n)
    convex(false, n)
end

function LinePainter.rowsConvex(xs, ys, n)
    copy(xs, ys, n)
    convex(true, n)
end

---A polygon every point of which can be seen from (cx, cy) (a tree's crown, a head), as triangles from that centre;
---filled in the current colour, or its rows.
local function starShaped(textured, cx, cy, xs, ys, n)
    for i = 1, n do
        local j = i % n + 1
        ax[1], ay[1], ax[2], ay[2], ax[3], ay[3] = cx, cy, xs[i], ys[i], xs[j], ys[j]
        convex(textured, 3)
    end
end

function LinePainter.fillFan(cx, cy, xs, ys, n)
    starShaped(false, cx, cy, xs, ys, n)
end

function LinePainter.rowsFan(cx, cy, xs, ys, n)
    starShaped(true, cx, cy, xs, ys, n)
end

-- Failures ---------------------------------------------------------------------------------------------------------

---After a frame threw: whether one of the game's drawing calls was what failed (and not the caller's own code).
---Reading it resets it.
---@return boolean
function LinePainter.drawFailed()
    failedCall = inDraw
    inDraw = nil
    return failedCall ~= nil
end

---Switches to the next way of drawing, after drawFailed() said the game's call failed: quads off when a quad call
---failed, otherwise the next way of drawing lines.
---@return boolean false when none is left
function LinePainter.fallBack()
    local call = failedCall
    failedCall = nil
    if call == "quad" then
        if quadsOn then
            quadsOn = false
            return true
        end
        return false
    end
    if mode < #MODES then
        mode = mode + 1
        return true
    end
    return false
end

---Tests only: back to the first way of drawing, with quads.
function LinePainter._reset()
    mode, quadsOn, failedCall, inDraw = 1, true, nil, nil
end

---@return string the current way of drawing, for logs
function LinePainter.modeName()
    return MODES[mode] .. (quadsOn and " with fills" or " without fills")
end

return LinePainter
