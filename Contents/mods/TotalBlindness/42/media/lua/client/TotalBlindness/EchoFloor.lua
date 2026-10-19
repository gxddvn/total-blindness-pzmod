---The floor a pulse went over (look G, design D9): every square the wave reached carries the same screen rows as the
---solids standing on it, dimmer than they are, and fading out towards the edge of the range so nothing marks where the
---range ends. Indoors that is the room; outdoors a soft patch around where the pulse was sent. Squares of one row at
---about the same distance from the origin are drawn as one quad, so a wide open pulse costs a few hundred quads, not
---a thousand. Pure Lua: no game calls.
local EchoFloor = {}

local MERGE = 1.0 -- tiles: the centres of one quad's squares differ this much in distance from the origin at most
local LONGEST = 8 -- squares in one quad at most

local function rowOrder(a, b)
    if a.z ~= b.z then
        return a.z < b.z
    end
    if a.y ~= b.y then
        return a.y < b.y
    end
    return a.x < b.x
end

local function nearestFirst(a, b)
    return a.far < b.far
end

---The quads of a pulse's floor.
---@param squares table the squares the wave reached ({ x, y, z, dist }, dist from the origin to the square's centre),
---  in any order
---@param limit integer|nil quads at most: beyond it only the nearest are kept (a server's very long range would
---  otherwise spend the frame's budget on floor)
---@return table runs { x1, x2, y, z, near, far }, nearest first: squares x1 .. x2 - 1 of row y on level z; near and
---  far are the distances of the nearest and farthest of their centres
function EchoFloor.build(squares, limit)
    local sorted = {}
    for i = 1, #squares do
        sorted[i] = squares[i]
    end
    table.sort(sorted, rowOrder)
    local runs = {}
    local run
    for i = 1, #sorted do
        local square = sorted[i]
        local dist = square.dist
        if run ~= nil and square.z == run.z and square.y == run.y and square.x == run.x2
            and run.x2 - run.x1 < LONGEST and math.max(run.far, dist) - math.min(run.near, dist) <= MERGE then
            run.x2 = square.x + 1
            if dist < run.near then
                run.near = dist
            elseif dist > run.far then
                run.far = dist
            end
        else
            run = { x1 = square.x, x2 = square.x + 1, y = square.y, z = square.z, near = dist, far = dist }
            runs[#runs + 1] = run
        end
    end
    table.sort(runs, nearestFirst)
    if limit ~= nil then
        for i = #runs, limit + 1, -1 do
            runs[i] = nil
        end
    end
    return runs
end

---Pure: how many of the runs (nearest first) the front has passed all of: those it shows.
function EchoFloor.countWithin(runs, front)
    local low, high = 0, #runs
    while low < high do
        local middle = math.floor((low + high + 1) / 2)
        if runs[middle].far <= front then
            low = middle
        else
            high = middle - 1
        end
    end
    return low
end

---Pure: the share of the floor's brightness left at `dist` in a pulse of `radius`: all of it up to `from` of the range,
---none from `to` of it on, smoothly in between.
function EchoFloor.edgeFade(dist, radius, from, to)
    local inner, outer = radius * from, radius * to
    if dist <= inner then
        return 1
    elseif dist >= outer then
        return 0
    end
    local t = (dist - inner) / (outer - inner)
    return 1 - t * t * (3 - 2 * t)
end

return EchoFloor
