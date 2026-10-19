local Config = require("TotalBlindness/Config")
local LinePainter = require("TotalBlindness/LinePainter")
local EchoShapes = require("TotalBlindness/EchoShapes")
local EchoSolids = require("TotalBlindness/EchoSolids")
local EchoPainter = require("TotalBlindness/EchoPainter")
local EchoFloor = require("TotalBlindness/EchoFloor")
local HeardFigures = require("TotalBlindness/HeardFigures")
local EcholocationRenderer = require("TotalBlindness/EcholocationRenderer")

local tests = {}

local PROJ = { wx = 0, wy = 0, wz = 0, ox = 0, oy = 0, ax = 32, ay = 16, bx = -32, by = 16, cx = 0, cy = -96 }

local function start(budget)
    local draws = { n = 0 }
    getRenderer = function()
        return {
            renderlinef = function() draws.n = draws.n + 1 end,
            renderPoly = function() draws.n = draws.n + 1 end,
        }
    end
    LinePainter._reset()
    LinePainter.begin(budget or 100000)
    EchoPainter.begin(PROJ, 0.5, 0.5)
    return draws
end

-- A pulse from (0.5, 0.5): a block 2 tiles away, a zombie 3 away, a block 6 away, and a wall run along y = -1 from
-- x = -3 to x = 7, one slab per tile (the tile straight across 1.5 away, its neighbours about 1.6, then 2.1, 2.9 ...).
local ZOMBIE = {} -- the zombie's object, as the pulse caught it

local function snapshot()
    local shapes = {}
    for x = -3, 6 do
        shapes[#shapes + 1] = { kind = "wall", x1 = x, y1 = -1, x2 = x + 1, y2 = -1, z = 0, dist = 1.5 }
    end
    shapes[#shapes + 1] = { kind = "object", x = 2, y = 1, z = 0, dist = 2 }
    shapes[#shapes + 1] = { kind = "object", x = 6, y = 1, z = 0, dist = 6 }
    local snap = { time = 0, x = 0.5, y = 0.5, z = 0, radius = 10, shapes = shapes, vehicles = {},
        entities = { { kind = "zombie", x = 3.5, y = 0.5, z = 0, dist = 3, fx = -1, fy = 0, pose = "walk",
            object = ZOMBIE } } }
    snap.drawables = EchoShapes.build(snap)
    snap.solids = EchoSolids.build(snap.drawables, snap.x, snap.y)
    return snap
end

function tests.only_what_the_front_has_reached_is_drawn()
    start()
    T.eq(EcholocationRenderer._drawSnapshot(snapshot(), 2.5, 1, nil, 0), 6,
        "five wall slabs and the near block; not the zombie at 3 or the block at 6")
    start()
    T.eq(EcholocationRenderer._drawSnapshot(snapshot(), 20, 1, nil, 0), 13, "everything once the front is past it")
end

function tests.a_wall_appears_tile_by_tile_as_the_front_comes()
    start()
    T.eq(EcholocationRenderer._drawSnapshot(snapshot(), 1.6, 1, nil, 0), 3,
        "the slab straight across and its two neighbours")
end

function tests.a_sweeping_pulse_leaves_only_what_lies_beyond_its_front()
    start()
    local newer = { { x = 0.5, y = 0.5, front = 4 } }
    T.eq(EcholocationRenderer._drawSnapshot(snapshot(), 20, 1, newer, 0), 4,
        "the far block and the three wall slabs beyond the new front; not the near block or the zombie")
    start()
    newer[2] = { x = 6.5, y = 1.5, front = 1 }
    T.eq(EcholocationRenderer._drawSnapshot(snapshot(), 20, 1, newer, 0), 3,
        "a second newer pulse, a small one by the far block, takes that too")
end

function tests.the_frames_budget_stops_the_drawing()
    local draws = start(3)
    EcholocationRenderer._drawSnapshot(snapshot(), 20, 1, nil, 0)
    T.truthy(draws.n <= 3, "no more lines and quads than the frame allows")
end

function tests.the_budget_keeps_the_nearest_solids_of_a_pulse()
    local snap = snapshot()
    local reach = EchoSolids.reach(snap.solids, 60)
    T.truthy(reach < 6, "the far block does not fit a small budget")
    T.truthy(reach >= 1.5, "the nearest wall slab does")
end

function tests.a_character_heard_after_the_pulse_shows_where_it_was_heard_instead()
    start()
    T.eq(EcholocationRenderer._drawSnapshot(snapshot(), 20, 1, nil, 0), 13, "not heard since: it stands as caught")
    local snap = snapshot()
    HeardFigures.hear(0, ZOMBIE, { kind = "figure", character = "zombie", x = 5, y = 0.5, z = 0 }, 500, 16)
    start()
    T.eq(EcholocationRenderer._drawSnapshot(snap, 20, 1, nil, 0), 12, "everything but the zombie")
    HeardFigures.clear(0) -- the heard one faded out
    start()
    T.eq(EcholocationRenderer._drawSnapshot(snap, 20, 1, nil, 0), 12, "and the pulse's older one never comes back")
end

function tests.a_frame_plans_every_pulse_so_the_newest_is_drawn_whole()
    local function big(time)
        local snap = snapshot()
        snap.time = time
        snap.solids = EchoSolids.build(snap.drawables, snap.x, snap.y)
        snap.costs = EchoSolids.costTable(snap.solids)
        local squares = {}
        for x = -10, 10 do
            for y = -10, 10 do
                squares[#squares + 1] = { x = x, y = y, z = 0, dist = math.sqrt(x * x + y * y) }
            end
        end
        snap.floor = EchoFloor.build(squares)
        return snap
    end
    local newer, older = big(1000), big(0)
    local whole = newer.costs.sums[#newer.costs.sums]
    local saved = Config.echo.maxDrawsPerFrame
    Config.echo.maxDrawsPerFrame = whole + 5 -- room for the newest pulse's solids and less than any other solid
    local layers = { { front = 20, visibility = 1, ring = 0 }, { front = 20, visibility = 1, ring = 0 } }
    EcholocationRenderer._plan({ newer, older }, layers, 2)
    T.eq(layers[1].reach, 20, "the newest pulse's solids all fit")
    T.eq(layers[2].reach, -1, "the older one gets what is left: none of its solids")
    T.eq(layers[1].floorCount, 5, "the floor takes the rest, the newest pulse's nearest quads first")
    T.eq(layers[2].floorCount, 0, "none left for the older one's")
    Config.echo.maxDrawsPerFrame = 100000
    layers[1].ring = 1
    EcholocationRenderer._plan({ newer, older }, layers, 2)
    T.truthy(layers[1].ringOn, "with room, the ring is drawn")
    T.eq(layers[2].ringOn, false, "a ring that has faded is not")
    T.eq(layers[1].floorCount, EchoFloor.countWithin(newer.floor, 20), "and the whole floor the front passed")
    Config.echo.maxDrawsPerFrame = saved
end

-- A pulse over open floor: every square within `radius` of (0.5, 0.5).
local function floorSnapshot(radius)
    local squares = {}
    for x = -8, 8 do
        for y = -8, 8 do
            local d = math.sqrt(x * x + y * y)
            if d <= radius then
                squares[#squares + 1] = { x = x, y = y, z = 0, dist = d }
            end
        end
    end
    return { time = 0, x = 0.5, y = 0.5, z = 0, radius = radius, floor = EchoFloor.build(squares) }
end

local function rowsRecorder()
    local rows = {}
    getRenderer = function()
        return {
            renderlinef = function() end,
            renderPoly = function(_, first, ...)
                local v = { ... }
                if type(first) == "table" then
                    rows[#rows + 1] = { x = (v[1] + v[3] + v[5] + v[7]) / 4, y = (v[2] + v[4] + v[6] + v[8]) / 4,
                        a = v[12] }
                end
            end,
        }
    end
    LinePainter._reset()
    LinePainter.begin(100000)
    EchoPainter.begin(PROJ, 0.5, 0.5)
    return rows
end

function tests.the_floor_shows_where_the_front_has_passed_dimmer_than_the_solids()
    local snap = floorSnapshot(6)
    local rows = rowsRecorder()
    EcholocationRenderer._drawFloor(snap, 2.5, 1, nil, 100000)
    local passed = 0
    for _, run in ipairs(snap.floor) do
        if run.far <= 2.5 then
            passed = passed + 1
        end
    end
    T.truthy(passed > 0, "some of the floor is behind the front")
    T.eq(#rows, passed, "a quad of rows for each part the front has passed, nothing beyond it")
    for _, q in ipairs(rows) do
        T.truthy(q.a <= Config.echo.floorAlpha + 1e-9, "dimmer than what stands on it, once the flash is over")
    end
    rows = rowsRecorder()
    EcholocationRenderer._drawFloor(snap, 6, 1, nil, 100000)
    T.truthy(#rows > passed, "more as the front goes on")
    local nearest, farthest = 0, 1
    for _, q in ipairs(rows) do
        local dx, dy = q.x / 32, q.y / 16 -- back to tiles from the origin: x - y and x + y
        local d = math.sqrt(((dx + dy) / 2) ^ 2 + ((dy - dx) / 2) ^ 2)
        if d < 1 then nearest = math.max(nearest, q.a) end
        if d > 5 then farthest = math.min(farthest, q.a) end
    end
    T.truthy(nearest > farthest * 3, "and fading out towards the edge of the range")
end

function tests.the_floor_flashes_as_the_wave_arrives_and_a_newer_front_takes_it_over()
    local snap = floorSnapshot(6)
    local speed = EcholocationRenderer.waveSpeed()
    local flashing = rowsRecorder()
    EcholocationRenderer._drawFloor(snap, 6, 1, nil, 2 / speed * 1000) -- the wave is two tiles out
    local settled = rowsRecorder()
    EcholocationRenderer._drawFloor(snap, 6, 1, nil, 100000)
    local brightest = function(rows)
        local a = 0
        for _, q in ipairs(rows) do a = math.max(a, q.a) end
        return a
    end
    T.truthy(brightest(flashing) > brightest(settled) * 1.5, "brighter where the wave just arrived")
    local behind = rowsRecorder()
    EcholocationRenderer._drawFloor(snap, 6, 1, { { x = 0.5, y = 0.5, front = 3 } }, 100000)
    T.truthy(#behind < #settled, "inside a newer front the newer floor shows instead")
end

function tests.a_player_sees_a_few_pulses_at_once_and_knows_whom_they_caught()
    local someone = {}
    for k = 1, Config.echo.keptPulses + 1 do
        EcholocationRenderer.show(0, { time = k * 100, x = 0.5, y = 0.5, z = 0, radius = 4, shapes = {},
            entities = {}, vehicles = {}, floor = {}, objects = k == 2 and { [someone] = true } or {} })
    end
    local latest = EcholocationRenderer.latest(0)
    T.eq(latest.time, (Config.echo.keptPulses + 1) * 100, "the newest first")
    T.truthy(EcholocationRenderer.shows(0, someone, 150), "a pulse at 200 ms caught it after a sound at 150 ms")
    T.truthy(not EcholocationRenderer.shows(0, someone, 250), "not after one at 250 ms")
    EcholocationRenderer.show(0, { time = 1000, x = 0.5, y = 0.5, z = 0, radius = 4, shapes = {}, entities = {},
        vehicles = {}, floor = {}, objects = {} })
    T.eq(latest.supersededAt, 1000, "the pulse before keeps when the next began")
    T.truthy(not EcholocationRenderer.shows(0, someone, 150), "beyond the kept pulses it is forgotten")
    EcholocationRenderer.reset(0)
    T.eq(EcholocationRenderer.latest(0), nil, "reset")
end

return tests
