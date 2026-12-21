---The director's pure logic (docs/release-media.md, "Director: trailer scenes"): no game calls, so tests/lua runs it
---as is. TotalBlindnessDirector.lua is the game side: menus, teleport, clothes, zombies, the path-find actions and the
---swings. Kahlua lacks next(), xpcall and math.random (docs/game-api.md): none is used here.
local Logic = {}

Logic.ROUTE_STEP = 3       -- tiles between the route points kept while recording; path-finding fills in between
Logic.SWING_PAUSE = 650    -- ms between two swings, on top of the game's own attack animation
Logic.STOMP_REACH = 1.1    -- tiles: a zombie on the floor is stomped from this close
Logic.REPATH_MOVED = 1.5   -- tiles: a zombie that moved this far from the path's goal gets a new path
Logic.AHEAD = 8            -- tiles ahead of the character when a scene needs a target and none was clicked

-- Zombie spots around a target, as the photo mode's SPREAD.
Logic.SPREAD = { { 0, 0 }, { 1, 0 }, { 0, 1 }, { -1, 0 }, { 0, -1 }, { 1, 1 }, { -1, -1 }, { 1, -1 } }

local function round1(value)
    return math.floor(value * 10 + 0.5) / 10
end

local function distance(ax, ay, bx, by)
    local dx, dy = bx - ax, by - ay
    return math.sqrt(dx * dx + dy * dy)
end
Logic.distance = distance

---Adds the character's position to a route being recorded: the first point, a change of floor, or ROUTE_STEP tiles
---from the last point kept (force: the end of the route, unless it is where the last point already is).
---@return boolean whether a point was added
function Logic.routeAdd(route, x, y, z, force)
    local last = route[#route]
    local far = last == nil or last.z ~= z or distance(last.x, last.y, x, y) >= Logic.ROUTE_STEP
    if force and last ~= nil and last.z == z and distance(last.x, last.y, x, y) < 0.5 then
        return false
    end
    if far or force then
        route[#route + 1] = { x = round1(x), y = round1(y), z = z }
        return true
    end
    return false
end

---The unit direction from one point towards another, or nil when they are the same point.
function Logic.direction(ax, ay, bx, by)
    local length = distance(ax, ay, bx, by)
    if length < 0.01 then
        return nil
    end
    return (bx - ax) / length, (by - ay) / length
end

---The square `tiles` ahead of a position along a facing.
function Logic.ahead(x, y, fx, fy, tiles)
    return math.floor(x + fx * tiles), math.floor(y + fy * tiles)
end

---count zombie spots around a target square, as { x, y } pairs.
function Logic.spread(tx, ty, count)
    local spots = {}
    for i = 1, count do
        local offset = Logic.SPREAD[(i - 1) % #Logic.SPREAD + 1]
        spots[i] = { x = tx + offset[1], y = ty + offset[2] }
    end
    return spots
end

---The index of the nearest living target, or nil. targets: { x, y, z, dead }; only the character's own floor counts.
function Logic.nearest(targets, px, py, pz, within)
    local best, bestDistance = nil, within or 1e9
    for i = 1, #targets do
        local target = targets[i]
        if not target.dead and target.z == pz then
            local d = distance(px, py, target.x, target.y)
            if d <= bestDistance then
                best, bestDistance = i, d
            end
        end
    end
    return best, bestDistance
end

---What the fighting character does this tick.
---s: { dist, reach, down (the zombie is on the floor), busy (a swing is still playing), sinceSwing (ms) }
---@return string "wait" | "approach" | "swing" | "stomp"
function Logic.fightMove(s)
    local close = s.down and s.dist <= Logic.STOMP_REACH or not s.down and s.dist <= s.reach
    if not close then
        if s.busy then
            return "wait"
        end
        return "approach"
    end
    if s.busy or s.sinceSwing < Logic.SWING_PAUSE then
        return "wait"
    end
    return s.down and "stomp" or "swing"
end

---Whether the character needs a new path towards a target: none yet, or the target moved REPATH_MOVED from its goal.
function Logic.needsPath(goal, tx, ty)
    return goal == nil or distance(goal.x, goal.y, tx, ty) >= Logic.REPATH_MOVED
end

-- Runner ----------------------------------------------------------------------------------------------------------
-- Plays a scene's steps in order. Each step is a table with `kind`; handlers[kind] = { start(step, ctx),
-- update(step, ctx, ms) -> true when done }. A handler without update is done once started; "wait" is built in.
-- Time only moves through tick(dt), so a paused game (dt 0) pauses the scene.

local Runner = {}
Runner.__index = Runner

function Logic.runner(steps, handlers, ctx)
    return setmetatable({ steps = steps, handlers = handlers, ctx = ctx, index = 0, stepMs = 0, totalMs = 0,
        done = false }, Runner)
end

function Runner:startNext()
    self.index = self.index + 1
    self.stepMs = 0
    local step = self.steps[self.index]
    if step == nil then
        self.done = true
        return nil
    end
    local handler = self.handlers[step.kind]
    if handler == nil and step.kind ~= "wait" then
        error("no handler for step " .. tostring(step.kind))
    end
    if handler ~= nil and handler.start ~= nil then
        handler.start(step, self.ctx)
    end
    return step
end

function Runner:stepDone(step)
    if step.kind == "wait" then
        return self.stepMs >= (step.ms or 0)
    end
    local handler = self.handlers[step.kind]
    if handler.update == nil then
        return true
    end
    return handler.update(step, self.ctx, self.stepMs) == true
end

---Advances the scene by dt ms. Steps that finish at once (a click, a spawn) run in the same tick, up to 32 of them.
---@return boolean whether the scene is over
function Runner:tick(dt)
    if self.done then
        return true
    end
    self.totalMs = self.totalMs + dt
    if self.index == 0 then
        self:startNext()
    else
        self.stepMs = self.stepMs + dt
    end
    for _ = 1, 32 do
        local step = self.steps[self.index]
        if step == nil then
            self.done = true
            break
        end
        if not self:stepDone(step) then
            break
        end
        self:startNext()
    end
    return self.done
end

---The step playing now, or nil.
function Runner:current()
    return self.steps[self.index]
end

return Logic
