local Config = require("TotalBlindness/Config")
local LinePainter = require("TotalBlindness/LinePainter")
local EchoSolids = require("TotalBlindness/EchoSolids")
local EchoPainter = require("TotalBlindness/EchoPainter")

local tests = {}

local PROJ = { wx = 0, wy = 0, wz = 0, ox = 0, oy = 0, ax = 32, ay = 16, bx = -32, by = 16, cx = 0, cy = -96 }

-- A renderer that records lines, solid quads and textured quads (rows).
local function start(x, y, look, budget)
    local rec = { lines = {}, fills = {}, rows = {} }
    getRenderer = function()
        return {
            renderlinef = function(_, _, x1, y1, x2, y2, r, g, b, a, half)
                rec.lines[#rec.lines + 1] = { x1 = x1, y1 = y1, x2 = x2, y2 = y2, r = r, g = g, b = b, a = a,
                    width = half * 2 }
            end,
            renderPoly = function(_, first, ...)
                local v = { ... }
                if type(first) == "table" then
                    rec.rows[#rec.rows + 1] = { texture = first, ys = { v[2], v[4], v[6], v[8] }, r = v[9],
                        g = v[10], b = v[11], a = v[12], vs = { v[14], v[16], v[18], v[20] } }
                else
                    rec.fills[#rec.fills + 1] = { xs = { first, v[2], v[4], v[6] }, ys = { v[1], v[3], v[5], v[7] },
                        r = v[8], g = v[9], b = v[10], a = v[11] }
                end
            end,
        }
    end
    LinePainter._reset()
    LinePainter.begin(budget or 100000)
    EchoPainter.begin(PROJ, x or 0, y or 0, look)
    return rec
end

local function draw(shapes, ox, oy, a, flash, detail, options)
    for _, s in ipairs(EchoSolids.build(shapes, ox, oy, options)) do
        EchoPainter.solid(s, a or 1, flash or 0, detail or 5)
    end
end

local CRATE = { kind = "box", x = 2, y = 2, z = 0, category = "crate", dist = 2 }

function tests.a_solid_is_black_faces_carrying_rows_with_outlines()
    local rec = start(0, 0)
    draw({ CRATE }, 0, 0)
    T.truthy(#rec.fills > 0, "faces are filled")
    for _, f in ipairs(rec.fills) do
        T.truthy(f.r == 0 and f.g == 0 and f.b == 0 and f.a == 1, "in opaque black, hiding what is behind")
    end
    T.truthy(#rec.rows > 0, "and carry rows")
    local q = rec.rows[1]
    T.eq(q.texture, FAKE_TEXTURE, "the rows texture")
    for k = 1, 4 do
        T.near(q.vs[k], q.ys[k] / 4096, 1e-9, "v follows the screen y: rows line up across the screen")
    end
    T.truthy(#rec.lines > 0, "outlines on top")
end

function tests.walls_on_the_camera_side_are_cut_low_and_the_wall_over_a_doorway_goes()
    local function topOf(lines)
        local most = math.huge
        for _, l in ipairs(lines) do
            most = math.min(most, l.y1, l.y2)
        end
        return most
    end
    local wall = { kind = "wall", x1 = 0, y1 = 2, x2 = 3, y2 = 2, z = 0, dist = 1 }
    local fromNorth = start(1.5, 0.5)
    draw({ wall }, 1.5, 0.5)
    local fromSouth = start(1.5, 3.5)
    draw({ wall }, 1.5, 3.5)
    T.truthy(topOf(fromNorth.lines) > topOf(fromSouth.lines) + 40, "between the camera and the player: a low band")
    local door = { kind = "door", x1 = 0, y1 = 2, x2 = 1, y2 = 2, z = 0, dist = 1 }
    local cut = start(0.5, 0.5)
    draw({ door }, 0.5, 0.5)
    local standing = start(0.5, 3.5)
    draw({ door }, 0.5, 3.5)
    T.truthy(#cut.fills < #standing.fills, "cut low, the wall over the doorway is not drawn")
end

function tests.a_flash_brightens_what_the_wave_just_reached()
    local function brightest(rec)
        local most = 0
        for _, q in ipairs(rec.rows) do
            most = math.max(most, q.a)
        end
        return most
    end
    local calm = start(0, 0)
    draw({ CRATE }, 0, 0, 0.5, 0)
    local flashing = start(0, 0)
    draw({ CRATE }, 0, 0, 0.5, 1)
    T.truthy(brightest(flashing) > brightest(calm) + 0.1, "rows flash when the wave arrives")
end

function tests.memory_is_plain_dim_and_cool()
    local rec = start(0.5, 0.5, EchoPainter.MEMORY)
    local door = { kind = "door", x1 = 0, y1 = -1, x2 = 1, y2 = -1, z = 0, fam = 0.5, dist = 0 }
    for _, s in ipairs(EchoSolids.build({ door }, nil, nil, { memory = true })) do
        EchoPainter.solid(s, 0.5)
    end
    local memory = Config.memory
    for _, l in ipairs(rec.lines) do
        T.truthy(l.a <= memory.alpha * 0.5 + 1e-9, "outlines no brighter than familiarity allows")
        T.near(l.r, memory.color[1], 1e-9, "in memory's colour")
    end
    for _, q in ipairs(rec.rows) do
        T.truthy(q.a <= memory.rowsAlpha * 0.5 + 1e-9, "sparse, faint rows")
    end
    for _, f in ipairs(rec.fills) do
        T.eq(f.a, 1, "faces still hide what is behind")
    end
end

function tests.details_are_fine_lines_cut_into_the_rows_near_and_dropped_far()
    local fridge = { kind = "box", x = 2, y = 2, z = 0, category = "tall", facing = "S", dist = 1 }
    local near = start(0, 0)
    draw({ fridge }, 0, 0, 1, 0, 5)
    local far = start(0, 0)
    draw({ fridge }, 0, 0, 1, 0, 1)
    local function blackLines(rec)
        local n = 0
        for _, l in ipairs(rec.lines) do
            if l.r == 0 and l.g == 0 and l.b == 0 then
                n = n + 1
            end
        end
        return n
    end
    T.eq(blackLines(near), 3, "a fridge's doors and handles, each cut into the rows")
    T.eq(blackLines(far), 1, "far away only the split between its doors")
end

local function figure(character, pose)
    return { kind = "figure", character = character, x = 1.5, y = 1.5, z = 0, dist = 2, fx = 1, fy = 0,
        pose = pose or "stand" }
end

function tests.zombies_are_red_silhouettes_with_rows_and_people_are_white()
    local rec = start(0, 0)
    draw({ figure("zombie") }, 0, 0)
    local red = 0
    for _, f in ipairs(rec.fills) do
        if f.r > 0.5 and f.g < 0.6 then
            red = red + 1
        end
    end
    T.truthy(red > 0, "a red rim around the body")
    T.truthy(#rec.rows > 0 and rec.rows[1].r == 1 and rec.rows[1].g < 0.6, "red rows across it")
    local person = start(0, 0)
    draw({ figure("person") }, 0, 0)
    T.truthy(#person.rows > 0 and person.rows[1].g > 0.9, "a person's rows are white")
end

function tests.a_crawler_lies_low()
    local function height(rec)
        local top, bottom = math.huge, -math.huge
        for _, f in ipairs(rec.fills) do
            for k = 1, 4 do
                top, bottom = math.min(top, f.ys[k]), math.max(bottom, f.ys[k])
            end
        end
        return bottom - top
    end
    local standing = start(0, 0)
    draw({ figure("zombie", "walk") }, 0, 0)
    local crawling = start(0, 0)
    draw({ figure("zombie", "crawl") }, 0, 0)
    T.truthy(height(crawling) < height(standing) / 2, "a crawler is much lower than a walker")
end

function tests.the_front_is_drawn_only_where_the_wave_went()
    local everywhere = start(0, 0)
    EchoPainter.front(0.5, 0.5, 0, 3, 1, nil)
    local half = start(0, 0)
    EchoPainter.front(0.5, 0.5, 0, 3, 1, function(_, y) return y >= 0 end)
    T.truthy(#half.lines > #everywhere.lines * 0.3 and #half.lines < #everywhere.lines * 0.7,
        "a wall across the middle stops half of the ring")
    local none = start(0, 0)
    EchoPainter.front(0.5, 0.5, 0, 3, 1, function() return false end)
    T.eq(#none.lines, 0, "nothing where the wave did not go")
end

function tests.without_quads_only_outlines_are_drawn()
    local rec = start(0, 0)
    getRenderer = function()
        return {
            renderlinef = function(_, _, x1, y1, x2, y2) rec.lines[#rec.lines + 1] = { x1 = x1, y1 = y1 } end,
            renderPoly = function() error("no renderPoly") end,
        }
    end
    LinePainter.begin(100000)
    LinePainter.style(0, 0, 0, 1)
    T.truthy(not pcall(LinePainter.fill, 0, 0, 10, 0, 10, 10, 0, 10), "the game's quad call throws")
    T.truthy(LinePainter.drawFailed(), "and it was the game's call")
    T.truthy(LinePainter.fallBack(), "so quads switch off")
    T.truthy(not LinePainter.quadsEnabled(), "for good")
    draw({ CRATE, figure("zombie") }, 0, 0)
    T.truthy(#rec.lines > 0, "outlines are still drawn")
    LinePainter._reset()
end

function tests.the_budget_is_never_exceeded()
    local rec = start(0, 0, nil, 50)
    local shapes = {}
    for k = 0, 9 do
        shapes[#shapes + 1] = { kind = "box", x = k, y = 0, z = 0, category = "shelf", facing = "S", dist = k }
    end
    draw(shapes, 0, 0)
    T.truthy(#rec.lines + #rec.fills + #rec.rows <= 50, "no more lines and quads than allowed")
end

function tests.a_solids_cost_covers_what_drawing_it_takes()
    local cases = {
        { kind = "box", x = 2, y = 2, z = 0, category = "shelf", facing = "S", dist = 1 },
        { kind = "box", x = 2, y = 2, z = 0, category = "appliance", detail = "stove", facing = "S", dist = 1 },
        { kind = "box", x = 2, y = 2, z = 0, category = "tall", facing = "S", dist = 1 },
        { kind = "door", x1 = 2, y1 = 0, x2 = 3, y2 = 0, z = 0, open = false, dist = 1 },
        { kind = "door", x1 = 2, y1 = 0, x2 = 2, y2 = 1, z = 0, open = true, dist = 1 },
        { kind = "window", x1 = 2, y1 = 0, x2 = 3, y2 = 0, z = 0, dist = 1 },
        { kind = "fence", x1 = 0, y1 = 3, x2 = 4, y2 = 3, z = 0, dist = 1 },
        { kind = "tree", x = 2, y = 2, z = 0, dist = 1 },
        { kind = "figure", character = "zombie", x = 1.5, y = 1.5, z = 0, dist = 1, fx = 1, fy = 0, pose = "walk" },
        { kind = "vehicle", z = 0, dist = 1, corners = { { 3, 1 }, { 4.8, 1 }, { 4.8, 5.5 }, { 3, 5.5 } } },
    }
    for _, shape in ipairs(cases) do
        local cost = 0
        local solids = EchoSolids.build({ shape }, 0, 0)
        for _, s in ipairs(solids) do
            cost = cost + s.cost
        end
        local rec = start(0, -3) -- from the north: nothing on a wall line is cut
        for _, s in ipairs(solids) do
            EchoPainter.solid(s, 1, 0, 5)
        end
        local drawn = #rec.lines + #rec.fills + #rec.rows
        T.truthy(drawn <= cost, (shape.category or shape.kind) .. ": drew " .. drawn .. ", estimated " .. cost)
    end
end

function tests.strength_and_detail_weaken_with_distance()
    T.eq(EchoPainter.strength(0, 10), 1, "full next to the player")
    T.near(EchoPainter.strength(10, 10), 0.2, 1e-9, "a faint trace at the edge")
    T.eq(EchoPainter.detail(1, 10), 5, "fine near")
    T.eq(EchoPainter.detail(6, 10), 3, "half-way")
    T.eq(EchoPainter.detail(9, 10), 1, "plain at the edge")
end

return tests
