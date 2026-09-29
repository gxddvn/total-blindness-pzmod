local LinePainter = require("TotalBlindness/LinePainter")
local Projection = require("TotalBlindness/Projection")
local EchoShapes = require("TotalBlindness/EchoShapes")
local EchoPainter = require("TotalBlindness/EchoPainter")

local tests = {}

-- A 2:1 isometric projection like the game's around world (0, 0, 0): +x right and down, +y left and down, one level
-- 96 pixels up.
local PROJ = { wx = 0, wy = 0, wz = 0, ox = 0, oy = 0, ax = 32, ay = 16, bx = -32, by = 16, cx = 0, cy = -96 }

-- Records the lines drawn: { x1, y1, x2, y2, alpha, width }.
local function start(budget)
    local lines = {}
    getRenderer = function()
        return { renderlinef = function(_, _, x1, y1, x2, y2, _, _, _, a, half)
            lines[#lines + 1] = { x1, y1, x2, y2, a, half * 2 }
        end }
    end
    LinePainter.begin(budget or 10000)
    EchoPainter.begin(PROJ)
    EchoPainter.color({ 1, 1, 1 })
    return lines
end

local function screen(x, y, z)
    return Projection.toScreen(PROJ, x, y, z)
end

local function has(lines, x1, y1, x2, y2)
    for _, l in ipairs(lines) do
        local same = math.abs(l[1] - x1) < 1e-6 and math.abs(l[2] - y1) < 1e-6 and math.abs(l[3] - x2) < 1e-6
            and math.abs(l[4] - y2) < 1e-6
        local reversed = math.abs(l[1] - x2) < 1e-6 and math.abs(l[2] - y2) < 1e-6 and math.abs(l[3] - x1) < 1e-6
            and math.abs(l[4] - y1) < 1e-6
        if same or reversed then
            return true
        end
    end
    return false
end

local function hasWorld(lines, x1, y1, z1, x2, y2, z2)
    local ax, ay = screen(x1, y1, z1)
    local bx, by = screen(x2, y2, z2)
    return has(lines, ax, ay, bx, by)
end

local function wall(cut)
    return { kind = EchoShapes.WALL, x1 = 0, y1 = 0, x2 = 4, y2 = 0, z = 0, dist = 1, cut = cut }
end

function tests.a_wall_is_an_outlined_plane_with_fewer_stripes_further_away()
    local lines = start()
    EchoPainter.draw(wall(false), 1, 5)
    T.eq(#lines, 9, "near: bottom, top, two end posts, five stripes")
    T.truthy(hasWorld(lines, 0, 0, 1, 4, 0, 1), "its top edge is one level up")
    lines = start()
    EchoPainter.draw(wall(false), 1, 1)
    T.eq(#lines, 5, "far: one stripe")
    lines = start()
    EchoPainter.draw(wall(false), 1, 0)
    T.eq(#lines, 4, "memory: the outline only")
end

function tests.a_wall_facing_the_camera_is_cut_down_to_a_low_band()
    local lines = start()
    EchoPainter.draw(wall(true), 1, 5)
    T.eq(#lines, 4, "outline and posts, no stripes")
    T.truthy(hasWorld(lines, 0, 0, 0.3, 4, 0, 0.3), "its top at 0.3 of a level")
end

function tests.a_wall_grows_with_the_front_and_has_a_post_only_at_its_real_end()
    local lines = start()
    EchoPainter.draw(wall(false), 1, 5, { 0, 0.5 })
    T.eq(#lines, 8, "no post where the front cuts it")
    T.truthy(hasWorld(lines, 0, 0, 0, 2, 0, 0), "drawn to half-way")
    T.truthy(not hasWorld(lines, 0, 0, 0, 4, 0, 0), "not beyond")
end

function tests.a_closed_door_shows_its_leaf_and_an_open_one_swings_into_its_square()
    local door = { kind = EchoShapes.DOOR, x1 = 2, y1 = 0, x2 = 3, y2 = 0, z = 0, dist = 1 }
    local lines = start()
    EchoPainter.draw(door, 1, 5)
    T.eq(#lines, 9, "the wall over it, two posts, three planks")
    door.open = true
    lines = start()
    EchoPainter.draw(door, 1, 5)
    T.eq(#lines, 11, "the wall over it, two posts, the leaf as a small plane")
    local ex, ey = 2 + 0.26 * 0.85, 0.97 * 0.85
    T.truthy(hasWorld(lines, 2, 0, 0, ex, ey, 0), "the leaf stands into the square south of the doorway")
    lines = start()
    EchoPainter.draw(door, 1, 0)
    T.eq(#lines, 6, "memory keeps the doorway without its leaf")
end

function tests.a_window_is_a_frame_with_a_cross_between_wall_parts()
    local window = { kind = EchoShapes.WINDOW, x1 = 0, y1 = 1, x2 = 0, y2 = 2, z = 0, dist = 1 }
    local lines = start()
    EchoPainter.draw(window, 1, 5)
    T.truthy(hasWorld(lines, 0, 1.5, 0.35, 0, 1.5, 0.85), "the cross's upright")
    T.truthy(hasWorld(lines, 0, 1, 0.6, 0, 2, 0.6), "the cross's bar")
    window.cut = true
    lines = start()
    EchoPainter.draw(window, 1, 5)
    T.truthy(#lines >= 4, "cut down: a low band with a dashed top")
    T.truthy(not hasWorld(lines, 0, 1.5, 0.35, 0, 1.5, 0.85), "and no cross above the cut")
end

function tests.a_barricade_is_planks_across_what_it_covers()
    local planks = { kind = EchoShapes.BARRICADE, x1 = 0, y1 = 2, x2 = 0, y2 = 3, z = 0, dist = 1, planks = 2 }
    local lines = start()
    EchoPainter.draw(planks, 1, 3)
    T.eq(#lines, 2, "one line per plank")
    planks.planks = nil
    lines = start()
    EchoPainter.draw(planks, 1, 3)
    T.eq(#lines, 3, "three when the count is unknown")
end

function tests.furniture_takes_its_kinds_shape_and_a_seat_has_its_back_away_from_its_facing()
    local tbl = { kind = EchoShapes.BOX, x = 3, y = 3, z = 0, dist = 1, category = "table" }
    local lines = start()
    EchoPainter.draw(tbl, 1, 5)
    T.eq(#lines, 10, "a top, four legs and two stripes across the top")
    local seat = { kind = EchoShapes.BOX, x = 3, y = 3, z = 0, dist = 1, category = "seat", facing = "S" }
    lines = start()
    EchoPainter.draw(seat, 1, 5)
    T.eq(#lines, 11, "a seat, four legs, a back")
    T.truthy(hasWorld(lines, 3.22, 3.22, 0.62, 3.78, 3.22, 0.62), "facing south, its back is on the north side")
    seat.facing = nil
    lines = start()
    EchoPainter.draw(seat, 1, 5)
    T.eq(#lines, 8, "facing unknown: no back rather than a wrong one")
    local block = { kind = EchoShapes.BOX, x = 0, y = 0, z = 0, dist = 1 }
    lines = start()
    EchoPainter.draw(block, 1, 5)
    T.eq(#lines, 12, "an unknown object is a plain block: every edge")
end

function tests.a_tree_is_a_trunk_under_canopy_rings_near_or_far()
    local tree = { kind = EchoShapes.TREE, x = 2, y = 2, z = 0, dist = 1 }
    local lines = start()
    EchoPainter.draw(tree, 1, 5)
    T.eq(#lines, 28, "near: two trunk lines and rings of 12, 8 and 6 segments")
    local top = math.huge
    for _, l in ipairs(lines) do
        top = math.min(top, l[2], l[4])
    end
    local _, canopyY = Projection.toScreen(PROJ, 2.5, 2.5, 1.4)
    T.truthy(top < canopyY, "the canopy stands above the trunk")
    lines = start()
    EchoPainter.draw(tree, 1, 1)
    T.eq(#lines, 14, "far: the outer ring only")
end

function tests.stairs_rise_up_the_flight()
    local flight = { kind = EchoShapes.STAIRS, x = 5, y = 5, z = 0, dist = 1, stairs = "north", piece = 0 }
    local lines = start()
    EchoPainter.draw(flight, 1, 5)
    T.eq(#lines, 10, "two steps: a front edge, two risers and two treads each")
    T.truthy(hasWorld(lines, 5.05, 6, 1 / 6, 5.95, 6, 1 / 6), "the first step at the south side, a sixth up")
    flight.piece = 2
    lines = start()
    EchoPainter.draw(flight, 1, 5)
    T.truthy(hasWorld(lines, 5.05, 5.5, 1, 5.95, 5.5, 1), "the top square's last step reaches the next level")
end

local function extent(lines)
    local minX, maxX, minY = math.huge, -math.huge, math.huge
    for _, l in ipairs(lines) do
        minX, maxX = math.min(minX, l[1], l[3]), math.max(maxX, l[1], l[3])
        minY = math.min(minY, l[2], l[4])
    end
    return minX, maxX, minY
end

function tests.a_zombie_reaches_the_way_it_faces_and_a_crawler_stays_low()
    local zombie = { kind = EchoShapes.FIGURE, character = "zombie", x = 0, y = 0, z = 0, dist = 1, fx = 1, fy = 0,
        pose = EchoShapes.WALK }
    local lines = start()
    EchoPainter.draw(zombie, 1, 5)
    local minX, maxX = extent(lines)
    T.truthy(maxX > -minX, "facing east is facing right on screen: the arms reach right")
    zombie.fx = -1
    lines = start()
    EchoPainter.draw(zombie, 1, 5)
    minX, maxX = extent(lines)
    T.truthy(-minX > maxX, "facing west: left")
    local _, _, top = extent(lines)
    T.truthy(top < -0.7 * 96 and top > -0.85 * 96, "about 0.78 of a level tall")
    zombie.pose = EchoShapes.CRAWL
    lines = start()
    EchoPainter.draw(zombie, 1, 5)
    _, _, top = extent(lines)
    T.truthy(top > -0.25 * 96, "a crawler stays near the floor")
end

function tests.an_animal_is_four_legged_and_as_tall_as_its_kind()
    local cow = { kind = EchoShapes.FIGURE, character = "animal", x = 0, y = 0, z = 0, dist = 1, fx = 1, fy = 0,
        height = 0.75 }
    local lines = start()
    EchoPainter.draw(cow, 1, 5)
    local _, _, top = extent(lines)
    T.truthy(top < -0.7 * 96 and top > -0.85 * 96, "the head at about its height")
    local legs = 0
    for _, l in ipairs(lines) do
        if math.abs(l[2]) < 1e-6 or math.abs(l[4]) < 1e-6 then
            legs = legs + 1
        end
    end
    T.eq(legs, 4, "four legs reach the floor")
end

function tests.a_vehicle_is_a_body_with_a_cabin()
    local car = { kind = EchoShapes.VEHICLE, z = 0, dist = 1, cx = 1, cy = 2,
        corners = { { 0, 0 }, { 2, 0 }, { 2, 4 }, { 0, 4 } } }
    local lines = start()
    EchoPainter.draw(car, 1, 5)
    T.eq(#lines, 22, "body top, posts and bottom; cabin roof and pillars; two side stripes")
    T.truthy(hasWorld(lines, 0, 0, 0.45, 2, 0, 0.45), "the body's top edge")
end

function tests.the_line_budget_is_never_exceeded()
    local lines = start(5)
    EchoPainter.draw(wall(false), 1, 5)
    T.eq(#lines, 5, "only as many lines as the frame allows")
end

function tests.the_front_is_a_dashed_ring_and_shapes_weaken_with_distance()
    local lines = start()
    EchoPainter.front(0, 0, 0, 5, 1)
    T.eq(#lines, 36, "every other of 72 segments")
    T.eq(EchoPainter.strength(0, 10), 1, "full next to the player")
    T.near(EchoPainter.strength(10, 10), 0.2, 1e-9, "a faint trace at the edge")
    T.eq(EchoPainter.detail(1, 10), 5, "near: five stripes")
    T.eq(EchoPainter.detail(6, 10), 3, "half-way: three")
    T.eq(EchoPainter.detail(9, 10), 1, "far: one")
end

return tests
