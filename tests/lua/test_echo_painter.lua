local Config = require("TotalBlindness/Config")
local LinePainter = require("TotalBlindness/LinePainter")
local EchoSolids = require("TotalBlindness/EchoSolids")
local EchoPainter = require("TotalBlindness/EchoPainter")
local FigureSprites = require("TotalBlindness/FigureSprites")
local FigureFrames = require("TotalBlindness/FigureFrames")

local tests = {}

-- Figures drawn by line, as when the game's frames cannot be had (FigureSprites).
local function withoutFrames(test)
    local real = getTexture
    getTexture = function(path)
        for _, set in pairs(FigureFrames.sets) do
            if path == set.texture then
                return nil
            end
        end
        return real(path)
    end
    FigureSprites._reset()
    local ok, err = pcall(test)
    getTexture = real
    FigureSprites._reset()
    if not ok then
        error(err, 0)
    end
end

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
    withoutFrames(function()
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
    end)
end

function tests.a_crawler_lies_low()
    withoutFrames(function()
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
    end)
end

function tests.a_walk_swings_opposite_limbs_and_lifts_the_foot_coming_through()
    local skeleton = EchoPainter.newSkeleton()
    local out = EchoPainter.walkSkeleton(skeleton, math.pi / 2, 1, 0) -- the first leg furthest forward
    T.eq(out, skeleton, "filled in place: no tables per frame")
    local arm1, arm2, leg1, leg2 = out.limbs[1], out.limbs[2], out.limbs[3], out.limbs[4]
    T.truthy(leg1[5] > 0.1 and leg2[5] < -0.1, "one foot forward, the other back")
    T.truthy(arm1[5] < 0 and arm2[5] > 0, "the arm opposite the forward leg swings forward")
    T.near(leg1[6], 0, 1e-9, "a foot at the end of its swing is down")
    EchoPainter.walkSkeleton(skeleton, 0, 1, 0) -- the legs pass each other, the first coming through
    T.truthy(skeleton.limbs[3][6] > 0.03, "the foot coming through is lifted")
    T.near(skeleton.limbs[4][6], 0, 1e-9, "the one under the body stays down")
    EchoPainter.walkSkeleton(skeleton, math.pi, 1, 0)
    T.truthy(skeleton.limbs[4][6] > 0.03 and skeleton.limbs[3][6] == 0, "half a cycle later, the other way round")
    local walking = EchoPainter.walkSkeleton(EchoPainter.newSkeleton(), math.pi / 2, 1, 0).limbs[3][5]
    local running = EchoPainter.walkSkeleton(EchoPainter.newSkeleton(), math.pi / 2, 1.3, 0.05)
    T.truthy(running.limbs[3][5] > walking, "running strides further")
    T.truthy(running.head[1] > 0.06, "and leans forward")
end

function tests.a_figure_with_its_own_skeleton_is_drawn_from_it()
    withoutFrames(function()
        local function feet(rec)
            local lowest = -math.huge
            for _, f in ipairs(rec.fills) do
                for k = 1, 4 do
                    lowest = math.max(lowest, f.ys[k])
                end
            end
            return lowest
        end
        local standing = start(0, 0)
        EchoPainter.figureAt({ kind = "figure", character = "person", pose = "stand", fx = 1, fy = 0 }, 1, 0, 5, 0, 0, 0)
        local skeleton = EchoPainter.walkSkeleton(EchoPainter.newSkeleton(), 0, 1, 0)
        local walking = start(0, 0)
        EchoPainter.figureAt({ kind = "figure", character = "person", pose = "walk", fx = 1, fy = 0, skeleton = skeleton },
            1, 0, 5, 0, 0, 0)
        T.truthy(#walking.rows > 0 and walking.rows[1].g > 0.9, "a white silhouette with rows")
        T.truthy(math.abs(feet(walking) - feet(standing)) < 6, "standing on the same ground")
        local differs = #walking.fills ~= #standing.fills
        for i = 1, math.min(#walking.fills, #standing.fills) do
            differs = differs or math.abs(walking.fills[i].xs[1] - standing.fills[i].xs[1]) > 0.5
        end
        T.truthy(differs, "in its own pose")
    end)
end

function tests.the_floor_is_rows_only_in_the_rows_colour()
    local rec = start(0, 0)
    EchoPainter.floor(0, 3, 0, 0, 0.3)
    T.eq(#rec.fills, 0, "never filled: the world under it is black already")
    T.eq(#rec.rows, 1, "one quad of rows")
    T.near(rec.rows[1].a, 0.3, 1e-9, "as strong as asked")
    T.near(rec.rows[1].b, Config.echo.rowsColor[3], 1e-9, "in the rows' colour")
end

function tests.people_and_zombies_are_frames_of_the_games_own_model()
    FigureSprites._reset()
    local near = start(0, 0)
    EchoPainter.figureAt({ kind = "figure", character = "zombie", pose = "walk", fx = 1, fy = 0 }, 1, 0, 5, 2, 2, 0)
    T.eq(#near.rows, 1, "a zombie is one textured quad")
    T.eq(near.rows[1].texture, FAKE_TEXTURE, "of the frames")
    T.eq(#near.lines + #near.fills, 0, "nothing drawn by line")
    T.truthy(EchoPainter.lastFrameRect() ~= nil, "and where it went is known")
    local far = start(0, 0)
    EchoPainter.figureAt({ kind = "figure", character = "zombie", pose = "walk", fx = 1, fy = 0 }, 0.3, 0, 1, 2, 2, 0)
    T.truthy(far.rows[1].r < near.rows[1].r, "a weaker echo is a darker figure")
    T.eq(far.rows[1].a, 1, "but still solid: it hides what is behind it")
    local person = start(0, 0)
    EchoPainter.figureAt({ kind = "figure", character = "person", pose = "sit", fx = 0, fy = 1 }, 1, 0, 5, 2, 2, 0)
    T.eq(#person.rows, 1, "a person too")
    local animal = start(0, 0)
    EchoPainter.figureAt({ kind = "figure", character = "animal", pose = "stand", fx = 1, fy = 0, height = 0.5 },
        1, 0, 5, 2, 2, 0)
    T.truthy(#animal.fills > 0, "an animal is still the echo's silhouette")
    T.eq(EchoPainter.lastFrameRect(), nil, "drawn by line: no frame rectangle")
    local own = start(0, 0)
    EchoPainter.figureAt({ kind = "figure", character = "person", pose = "walk", fx = 1, fy = 0, self = true,
        spritePose = "run", spriteFrame = 5 }, 0.2, 0, 5, 2, 2, 0)
    T.eq(own.rows[1].r, 1, "the player's own figure is always at full brightness")
    FigureSprites._reset()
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
