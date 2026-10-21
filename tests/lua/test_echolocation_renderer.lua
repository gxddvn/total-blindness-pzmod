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

-- «в такий ситуації в нас не буде таке що старе положення авто залишилося на місці» (the owner, 2026-10-21, D15).
function tests.a_running_engines_pulses_make_room_first()
    local function pulse(t, background)
        local snap = { time = t, x = 0.5, y = 0.5, z = 0, radius = 4, shapes = {}, entities = {}, vehicles = {},
            floor = {}, objects = {}, background = background }
        EcholocationRenderer.show(0, snap)
        return snap
    end
    local click = pulse(100, false)
    for k = 1, Config.echo.keptPulses + 2 do
        pulse(100 + k * 250, true)
    end
    local stack = EcholocationRenderer._stack(0)
    T.eq(#stack, Config.echo.keptPulses, "as many pulses as ever")
    T.eq(stack[#stack], click, "the click's picture stays: the engine's oldest made room")
    EcholocationRenderer.reset(0)
end

function tests.a_car_the_player_gets_into_leaves_the_pictures_it_stood_in()
    local car, other = {}, {}
    local function footprint(x, vehicle)
        return { corners = { { x, 0 }, { x + 2, 0 }, { x + 2, 4 }, { x, 4 } }, z = 0, cx = x + 1, cy = 2, dist = 1,
            vehicle = vehicle }
    end
    local snap = { time = 100, x = 0.5, y = 0.5, z = 0, radius = 8, shapes = {}, entities = {}, floor = {},
        objects = {}, vehicles = { footprint(2, car), footprint(6, other) } }
    EcholocationRenderer.show(0, snap)
    local solids = #snap.solids
    EcholocationRenderer.forgetVehicle(0, car)
    T.eq(#snap.vehicles, 1, "the car the player got into left the picture")
    T.eq(snap.vehicles[1].vehicle, other, "another car stays")
    T.eq(#snap.solids, solids / 2, "and so did its solids")
    EcholocationRenderer.reset(0)
end

-- One blind player 0 standing at (px, py), seen through a fake game: the renderer's whole frame runs.
local function inGame(px, py, test)
    local Darkness = require("TotalBlindness/Darkness")
    local real = { isActive = Darkness.isActive, player = getSpecificPlayer, isoX = isoToScreenX, isoY = isoToScreenY,
        left = getPlayerScreenLeft, top = getPlayerScreenTop, w = getPlayerScreenWidth, h = getPlayerScreenHeight,
        now = getTimestampMs, renderer = getRenderer }
    local player = {}
    function player:getX() return px end
    function player:getY() return py end
    function player:getZ() return 0 end
    function player:isDead() return false end
    function player:getHaloTimerCount() return 0 end
    function player:isSpeaking() return false end
    Darkness.isActive = function() return true end
    getSpecificPlayer = function(i) return i == 0 and player or nil end
    isoToScreenX = function(_, x, y) return 960 + (x - y) * 64 end
    isoToScreenY = function(_, x, y, z) return 600 + (x + y) * 32 - z * 192 end
    getPlayerScreenLeft, getPlayerScreenTop = function() return 0 end, function() return 0 end
    getPlayerScreenWidth, getPlayerScreenHeight = function() return 1920 end, function() return 1200 end
    getTimestampMs = function() return 2000 end
    local draws = { n = 0 }
    getRenderer = function()
        return { renderlinef = function() draws.n = draws.n + 1 end, renderPoly = function() draws.n = draws.n + 1 end }
    end
    LinePainter._reset()
    local ok, err = pcall(test, player, draws)
    Darkness.isActive, getSpecificPlayer, isoToScreenX, isoToScreenY = real.isActive, real.player, real.isoX, real.isoY
    getPlayerScreenLeft, getPlayerScreenTop, getPlayerScreenWidth, getPlayerScreenHeight = real.left, real.top, real.w,
        real.h
    getTimestampMs, getRenderer = real.now, real.renderer
    EcholocationRenderer.reset(0)
    if not ok then
        error(err, 0)
    end
end

local function crateAt(x, y, px, py)
    local snap = { time = 0, x = px, y = py, z = 0, radius = 8, vehicles = {}, entities = {}, floor = {},
        shapes = { { kind = "object", x = x, y = y, z = 0, dist = math.sqrt((x + 0.5 - px) ^ 2 + (y + 0.5 - py) ^ 2) } } }
    return snap
end

function tests.nothing_is_drawn_again_unless_it_was_drawn_this_frame()
    inGame(0.5, 0.5, function(player, draws)
        EcholocationRenderer.show(0, crateAt(0, 2, 0.5, 0.5))
        EcholocationRenderer.redrawInFront(0, player, 1.0, 0, 0, 1920, 1200)
        T.eq(draws.n, 0, "the pulse was not drawn this frame: nothing to draw again")
    end)
end

function tests.in_split_screen_each_player_is_drawn_again_with_their_own_hearing()
    inGame(0.5, 0.5, function(player, draws)
        local other = {}
        function other:getX() return 30.5 end
        function other:getY() return 30.5 end
        function other:getZ() return 0 end
        function other:isDead() return false end
        function other:getHaloTimerCount() return 0 end
        function other:isSpeaking() return false end
        getSpecificPlayer = function(i) return i == 0 and player or (i == 1 and other or nil) end
        local zombie = {}
        local snap = crateAt(0, 7, 0.5, 0.5)
        snap.entities = { { kind = "zombie", x = 0.5, y = 2.5, z = 0, dist = 2, fx = -1, fy = 0, pose = "walk",
            object = zombie } }
        EcholocationRenderer.show(0, snap)
        EcholocationRenderer.show(1, crateAt(30, 32, 30.5, 30.5)) -- player 1 is drawn last
        HeardFigures.hear(1, zombie, { kind = "figure", character = "zombie", x = 31, y = 31, z = 0 }, 500, 16)
        EcholocationRenderer.render()
        draws.n = 0
        EcholocationRenderer.redrawInFront(0, player, 1.0, 0, 0, 1920, 1200)
        T.truthy(draws.n > 0, "the zombie in front of player 0 is drawn again over them")
        T.eq(snap.superseded, nil, "player 1 hearing it changes nothing in player 0's pulse")
        HeardFigures.clear(1)
        EcholocationRenderer.reset(1)
    end)
end

function tests.what_stands_in_front_of_the_player_is_drawn_again_over_them()
    inGame(0.5, 0.5, function(player, draws)
        EcholocationRenderer.show(0, crateAt(0, 2, 0.5, 0.5)) -- south: nearer the camera than the player
        EcholocationRenderer.render()
        T.truthy(draws.n > 0, "the pulse is drawn")
        draws.n = 0
        EcholocationRenderer.redrawInFront(0, player, 1.0, 0, 0, 1920, 1200)
        T.truthy(draws.n > 0, "the crate in front is drawn again over the player")
    end)
    inGame(0.5, 0.5, function(player, draws)
        EcholocationRenderer.show(0, crateAt(0, -2, 0.5, 0.5)) -- north: behind the player
        EcholocationRenderer.render()
        draws.n = 0
        EcholocationRenderer.redrawInFront(0, player, 1.0, 0, 0, 1920, 1200)
        T.eq(draws.n, 0, "what stands behind stays behind")
    end)
    inGame(0.5, 0.5, function(player, draws)
        EcholocationRenderer.show(0, crateAt(0, 7, 0.5, 0.5)) -- far in front: cannot reach the player on screen
        EcholocationRenderer.render()
        draws.n = 0
        EcholocationRenderer.redrawInFront(0, player, 1.0, 0, 0, 1920, 1200)
        T.eq(draws.n, 0, "only what stands near")
    end)
end

-- A pulse sent downstairs, drawn where it is, would lie over the upstairs picture by the player (the owner, 2026-10-20).
function tests.a_pulse_is_drawn_only_on_the_floor_it_was_sent_on()
    inGame(0.5, 0.5, function(player, draws)
        EcholocationRenderer.show(0, crateAt(0, 2, 0.5, 0.5))
        function player:getZ() return 1 end
        EcholocationRenderer.render()
        T.eq(draws.n, 0, "upstairs, the ground floor's pulse is not drawn")
        EcholocationRenderer.redrawInFront(0, player, 1001.0, 0, 0, 1920, 1200)
        T.eq(draws.n, 0, "nor drawn again over the player")
        function player:getZ() return 0.4 end
        EcholocationRenderer.render()
        T.truthy(draws.n > 0, "back down (on the stairs' lower half): it shows again")
    end)
end

function tests.a_live_figure_that_went_to_another_floor_is_not_drawn()
    local Settings = require("TotalBlindness/Settings")
    local realGet = Settings.get
    Settings.get = function(name)
        if name == "FreezeMovingEntities" then
            return false
        end
        return realGet(name)
    end
    local ok, err = pcall(inGame, 0.5, 0.5, function(_, draws)
        local zombie = { z = 0 }
        function zombie:isDead() return false end
        function zombie:getCurrentSquare() return {} end
        function zombie:getX() return 3.5 end
        function zombie:getY() return 0.5 end
        function zombie:getZ() return self.z end
        local snap = crateAt(9, 9, 0.5, 0.5)
        snap.entities = { { kind = "zombie", x = 3.5, y = 0.5, z = 0, dist = 3, fx = -1, fy = 0, pose = "walk",
            object = zombie } }
        EcholocationRenderer.show(0, snap)
        EcholocationRenderer.render()
        local onFloor = draws.n
        T.truthy(onFloor > 0, "a zombie on the player's floor follows its character")
        draws.n = 0
        zombie.z = 1
        EcholocationRenderer.render()
        T.truthy(draws.n < onFloor, "gone upstairs: no longer drawn")
    end)
    Settings.get = realGet
    if not ok then
        error(err, 0)
    end
end

return tests
