---Screen lines for the mod's overlays (echolocation, sounds, spatial memory), drawn in OnPreUIDraw. Each overlay
---starts a budget for each player it draws (begin), so a crowded scene cannot stall the game. OnPreUIDraw draws on the
---whole screen, so each player's lines are clipped to their own viewport (clipTo): in split-screen nothing of one
---player's perception reaches another's view, and lines off screen cost nothing.
---SpriteRenderer's line calls have no vanilla Lua caller; their signatures come from the bytecode (docs/game-api.md
---§8). renderlinef takes float coordinates and a half-width at each end; renderline rounds coordinates down to whole
---pixels; renderPoly draws the quad itself. If one throws, the next is used: callers run their frame in pcall and
---call LinePainter.fallBack() when it fails. Widths are in screen pixels.
local Dashes = require("TotalBlindness/Dashes")

local LinePainter = {}

local MODES = { "renderlinef", "renderline", "renderPoly" }
local mode = 1

-- Per-frame state in upvalues, so the dash callback needs no closure per line.
local renderer
local red, green, blue, alpha, thickness = 1, 1, 1, 1, 1
local budget = 0
local inDraw = false -- stays true when the game's line call threw
local clipping, left, top, right, bottom = false, 0, 0, 0, 0

---Starts drawing with at most maxLines lines, unclipped; each dash counts as one.
function LinePainter.begin(maxLines)
    renderer = getRenderer()
    budget = maxLines
    clipping = false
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

---Sets the colour, opacity and (optionally) width of the next lines.
function LinePainter.style(r, g, b, a, width)
    red, green, blue, alpha = r, g, b, a
    if width ~= nil then
        thickness = width
    end
end

function LinePainter.alpha(a)
    alpha = a
end

---@return integer lines still allowed in this frame
function LinePainter.remaining()
    return budget
end

local function render(x1, y1, x2, y2)
    inDraw = true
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
    inDraw = false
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

---After a frame threw: whether the game's line call was what failed (and not the caller's own code).
---Reading it resets it.
---@return boolean
function LinePainter.drawFailed()
    local failed = inDraw
    inDraw = false
    return failed
end

---Switches to the next way of drawing lines, after drawFailed() said the line call failed.
---@return boolean false when none is left
function LinePainter.fallBack()
    if mode < #MODES then
        mode = mode + 1
        return true
    end
    return false
end

---@return string the current way of drawing lines, for logs
function LinePainter.modeName()
    return MODES[mode]
end

return LinePainter
