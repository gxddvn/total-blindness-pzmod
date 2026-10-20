---World to screen projection for one player's view. The game's isometric projection is affine
---(orthographic), so four probe points per frame give exact coefficients. After that, projecting a point
---costs a few multiplications instead of two Java calls.
local Projection = {}

---Fills p with the projection around world point (wx, wy, wz) for the given player.
---@param p table reused between frames
---@return table p
function Projection.update(p, playerIndex, wx, wy, wz)
    local ox, oy = isoToScreenX(playerIndex, wx, wy, wz), isoToScreenY(playerIndex, wx, wy, wz)
    p.wx, p.wy, p.wz = wx, wy, wz
    p.ox, p.oy = ox, oy
    p.ax = isoToScreenX(playerIndex, wx + 1, wy, wz) - ox
    p.ay = isoToScreenY(playerIndex, wx + 1, wy, wz) - oy
    p.bx = isoToScreenX(playerIndex, wx, wy + 1, wz) - ox
    p.by = isoToScreenY(playerIndex, wx, wy + 1, wz) - oy
    p.cx = isoToScreenX(playerIndex, wx, wy, wz + 1) - ox
    p.cy = isoToScreenY(playerIndex, wx, wy, wz + 1) - oy
    return p
end

---@return number screenX, number screenY
function Projection.toScreen(p, x, y, z)
    local dx, dy, dz = x - p.wx, y - p.wy, z - p.wz
    return p.ox + dx * p.ax + dy * p.bx + dz * p.cx, p.oy + dx * p.ay + dy * p.by + dz * p.cy
end

---Pure: the floor (the game's level) a height is on. On the stairs it is the lower one until the top: a character
---half way up is still on the floor below, and the one above is someone else's.
function Projection.floorOf(z)
    return math.floor((z or 0) + 0.001)
end

---On-screen height in pixels of one floor level (useful for sizing screen-aligned marks).
function Projection.levelHeight(p)
    return math.sqrt(p.cx * p.cx + p.cy * p.cy)
end

return Projection
