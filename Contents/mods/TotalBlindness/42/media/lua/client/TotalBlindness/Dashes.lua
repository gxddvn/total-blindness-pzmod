---Splits screen-space lines into dashes. Pure Lua; drawing is done by the callback.
local Dashes = {}

---Hands each dash of the line (x1, y1)-(x2, y2) to draw(ax, ay, bx, by). The pattern restarts at every
---line, so corners always start with a dash. A dash for which draw returns false (clipped away) is not counted.
---@param budget integer maximum dashes to draw
---@return integer dashes drawn
function Dashes.line(x1, y1, x2, y2, dash, gap, budget, draw)
    if budget <= 0 then
        return 0
    end
    local dx, dy = x2 - x1, y2 - y1
    local length = math.sqrt(dx * dx + dy * dy)
    if length < 0.5 then
        return 0
    end
    local ux, uy = dx / length, dy / length
    local period = dash + gap
    local count, t = 0, 0
    while t < length and count < budget do
        local e = t + dash
        if e > length then
            e = length
        end
        if draw(x1 + ux * t, y1 + uy * t, x1 + ux * e, y1 + uy * e) ~= false then
            count = count + 1
        end
        t = t + period
    end
    return count
end

return Dashes
