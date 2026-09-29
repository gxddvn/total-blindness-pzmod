---Screen lines for the mod's overlays (sounds, spatial memory), drawn in OnPreUIDraw. A frame's lines share
---one budget, so a crowded scene cannot stall the game.
---SpriteRenderer.renderline has no vanilla Lua caller, so its signature is known only from the JavaDocs. If it
---throws, lines are drawn as thin renderPoly quads instead: callers run their frame in pcall and call
---LinePainter.fallBack() when it fails.
local Dashes = require("TotalBlindness/Dashes")

local LinePainter = {}

local MODES = { "renderline", "renderPoly" }
local mode = 1

-- Per-frame state in upvalues, so the dash callback needs no closure per line.
local renderer
local red, green, blue, alpha, thickness = 1, 1, 1, 1, 1
local budget = 0
local inDraw = false -- stays true when the game's line call threw

---Starts drawing with at most maxLines lines; each dash counts as one.
function LinePainter.begin(maxLines)
    renderer = getRenderer()
    budget = maxLines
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

local function draw(x1, y1, x2, y2)
    inDraw = true
    if mode == 1 then
        renderer:renderline(nil, x1, y1, x2, y2, red, green, blue, alpha, thickness)
    else
        local dx, dy = x2 - x1, y2 - y1
        local length = math.sqrt(dx * dx + dy * dy)
        if length > 0 then
            local nx, ny = -dy / length * thickness / 2, dx / length * thickness / 2
            renderer:renderPoly(x1 + nx, y1 + ny, x2 + nx, y2 + ny, x2 - nx, y2 - ny, x1 - nx, y1 - ny, red, green,
                blue, alpha)
        end
    end
    inDraw = false
end

---One solid screen line.
function LinePainter.line(x1, y1, x2, y2)
    if budget <= 0 then
        return
    end
    budget = budget - 1
    draw(x1, y1, x2, y2)
end

---One dashed screen line; the pattern restarts at every line.
function LinePainter.dashed(x1, y1, x2, y2, dash, gap)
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
