local LinePainter = require("TotalBlindness/LinePainter")

local tests = {}

-- A renderer that records the lines it is asked to draw.
local function installRecorder()
    local lines = {}
    getRenderer = function()
        return { renderlinef = function(_, _, x1, y1, x2, y2) lines[#lines + 1] = { x1, y1, x2, y2 } end }
    end
    return lines
end

function tests.segments_are_clipped_to_the_rectangle()
    local x1, y1, x2, y2 = LinePainter.clipSegment(-50, 50, 150, 50, 0, 0, 100, 100)
    T.eq(x1, 0, "enters at the left side")
    T.eq(x2, 100, "leaves at the right side")
    T.eq(y1, 50, "keeps its height")
    T.eq(LinePainter.clipSegment(-50, -10, 150, -10, 0, 0, 100, 100), nil, "passes above: nothing")
    T.eq(LinePainter.clipSegment(120, 0, 200, 100, 0, 0, 100, 100), nil, "wholly to the right: nothing")
    local a, b, c, d = LinePainter.clipSegment(10, 10, 20, 30, 0, 0, 100, 100)
    T.truthy(a == 10 and b == 10 and c == 20 and d == 30, "wholly inside: unchanged")
    local _, _, cx, cy = LinePainter.clipSegment(50, 50, 150, 150, 0, 0, 100, 100)
    T.truthy(cx == 100 and cy == 100, "a diagonal leaves at the corner")
end

function tests.lines_outside_a_players_view_are_not_drawn_and_cost_nothing()
    local lines = installRecorder()
    getPlayerScreenLeft = function() return 100 end
    getPlayerScreenTop = function() return 0 end
    getPlayerScreenWidth = function() return 100 end
    getPlayerScreenHeight = function() return 100 end
    LinePainter.begin(2)
    LinePainter.clipTo(1)
    LinePainter.line(0, 10, 50, 10)    -- in the other player's half
    LinePainter.line(50, 20, 150, 20)  -- crosses into this player's view
    T.eq(#lines, 1, "only the line reaching this view is drawn")
    T.eq(lines[1][1], 100, "and only from the view's edge")
    T.eq(LinePainter.remaining(), 1, "the line off screen cost nothing")
    LinePainter.begin(5)
    LinePainter.line(0, 10, 50, 10)
    T.eq(#lines, 2, "begin() starts unclipped")
end

function tests.dashes_count_only_when_drawn()
    local lines = installRecorder()
    LinePainter.begin(100)
    LinePainter.clip(0, 0, 30, 30)
    LinePainter.dashed(0, 10, 120, 10, 6, 6) -- ten dashes, three of them inside
    T.eq(#lines, 3, "dashes inside the clip")
    T.eq(LinePainter.remaining(), 97, "the others cost nothing")
    LinePainter.dashed(40, 40, 90, 90, 6, 6)
    T.eq(#lines, 3, "a dashed line wholly outside draws nothing")
end

-- A renderer that records quads: solid ones { xs, ys } and textured ones { texture, ys, vs }.
local function quadRecorder()
    local rec = { fills = {}, rows = {} }
    getRenderer = function()
        return { renderPoly = function(_, first, ...)
            local v = { ... }
            if type(first) == "table" then
                rec.rows[#rec.rows + 1] = { texture = first, xs = { v[1], v[3], v[5], v[7] },
                    ys = { v[2], v[4], v[6], v[8] }, r = v[9], us = { v[13], v[15], v[17], v[19] },
                    vs = { v[14], v[16], v[18], v[20] } }
            else
                rec.fills[#rec.fills + 1] = { xs = { first, v[2], v[4], v[6] }, ys = { v[1], v[3], v[5], v[7] } }
            end
        end }
    end
    LinePainter._reset()
    return rec
end

function tests.quads_are_clipped_to_the_view_and_cost_nothing_off_it()
    local rec = quadRecorder()
    LinePainter.begin(100)
    LinePainter.clip(0, 0, 100, 100)
    LinePainter.fill(10, 10, 50, 10, 50, 50, 10, 50)
    T.eq(#rec.fills, 1, "a quad inside is drawn as it is")
    T.eq(rec.fills[1].xs[1], 10, "unchanged")
    LinePainter.fill(200, 10, 250, 10, 250, 50, 200, 50)
    T.eq(#rec.fills, 1, "a quad off the view is not drawn")
    T.eq(LinePainter.remaining(), 99, "and costs nothing")
    LinePainter.fill(-50, 10, 50, 10, 50, 50, -50, 50)
    T.eq(#rec.fills, 2, "a quad across the edge is cut to the view")
    for k = 1, 4 do
        T.truthy(rec.fills[2].xs[k] >= -1e-9, "nothing of it left of the view")
    end
end

function tests.a_polygon_is_drawn_as_a_fan_of_quads()
    local rec = quadRecorder()
    LinePainter.begin(100)
    local xs, ys = {}, {}
    for k = 1, 8 do
        xs[k], ys[k] = 50 + math.cos(k / 8 * 2 * math.pi) * 20, 50 + math.sin(k / 8 * 2 * math.pi) * 20
    end
    LinePainter.fillConvex(xs, ys, 8)
    T.eq(#rec.fills, 3, "an octagon is three quads")
    LinePainter.fillFan(50, 50, xs, ys, 8)
    T.eq(#rec.fills, 11, "around a centre: one triangle per side")
end

function tests.rows_take_their_texture_coordinates_from_the_screen()
    local rec = quadRecorder()
    LinePainter.begin(100)
    LinePainter.setRows(FAKE_TEXTURE)
    LinePainter.rows(0, 100, 10, 100, 10, 205, 0, 205)
    T.eq(#rec.rows, 1, "one call for the whole face")
    T.near(rec.rows[1].vs[1], 100 / 4096, 1e-12, "a corner at y 100 samples texel row 100")
    T.near(rec.rows[1].vs[3], 205 / 4096, 1e-12, "one at y 205 texel row 205")
    LinePainter.setRows(nil)
    LinePainter.rows(0, 100, 10, 100, 10, 205, 0, 205)
    T.eq(#rec.rows, 1, "no texture, no rows")
end

function tests.an_image_shows_its_own_piece_even_where_it_is_clipped()
    local rec = quadRecorder()
    LinePainter.begin(10)
    LinePainter.clip(0, 0, 100, 100)
    LinePainter.style(0.5, 0.5, 0.5, 1)
    -- the piece 0.25..0.5 x 0.5..1 of a texture over the rectangle (60, 20) 80 x 40: its right half is off the view
    LinePainter.image(FAKE_TEXTURE, 60, 20, 80, 40, 0.25, 0.5, 0.5, 1)
    T.eq(#rec.rows, 1, "one textured quad")
    local q = rec.rows[1]
    T.eq(q.texture, FAKE_TEXTURE, "of the image's texture")
    for k = 1, 4 do
        T.truthy(q.xs[k] <= 100 + 1e-9, "clipped at the view's edge")
        T.near(q.us[k], 0.25 + (q.xs[k] - 60) / 80 * 0.25, 1e-9, "u follows the screen x")
        T.near(q.vs[k], 0.5 + (q.ys[k] - 20) / 40 * 0.5, 1e-9, "v follows the screen y")
    end
    T.near(q.r, 0.5, 1e-9, "in the colour set before, which darkens it")
end

function tests.a_rows_texture_still_loading_draws_no_rows_until_it_has()
    local rec = quadRecorder()
    LinePainter.begin(100)
    local height = 0
    local loading = { getHeight = function() return height end, getXStart = function() return 0 end,
        getXEnd = function() return 1 end, getYStart = function() return 0 end, getYEnd = function() return 1 end }
    LinePainter.setRows(loading)
    LinePainter.rows(0, 100, 10, 100, 10, 205, 0, 205)
    T.eq(#rec.rows, 0, "no height yet: no rows")
    height = 4096
    LinePainter.setRows(loading)
    LinePainter.rows(0, 100, 10, 100, 10, 205, 0, 205)
    T.eq(#rec.rows, 1, "loaded: rows")
    T.near(rec.rows[1].vs[1], 100 / 4096, 1e-12, "measured once it had loaded")
end

function tests.a_failing_quad_call_switches_quads_off_and_keeps_lines()
    local lines = 0
    getRenderer = function()
        return { renderPoly = function() error("no such method") end, renderlinef = function() lines = lines + 1 end }
    end
    LinePainter._reset()
    LinePainter.begin(100)
    T.truthy(not pcall(LinePainter.fill, 0, 0, 10, 0, 10, 10, 0, 10), "the game's call throws")
    T.truthy(LinePainter.drawFailed(), "it was the game's call")
    T.truthy(LinePainter.fallBack(), "a way is left")
    T.truthy(not LinePainter.quadsEnabled(), "quads are off")
    LinePainter.fill(0, 0, 10, 0, 10, 10, 0, 10)
    LinePainter.line(0, 0, 10, 10)
    T.eq(lines, 1, "lines go on")
    T.truthy(string.find(LinePainter.modeName(), "without fills", 1, true) ~= nil, "the logs say so")
    LinePainter._reset()
end

function tests.fills_and_rows_leave_room_for_text_above_a_head()
    local rec = quadRecorder()
    LinePainter.begin(100)
    LinePainter.hole(40, 0, 20, 30)
    LinePainter.fill(0, 0, 100, 0, 100, 100, 0, 100)
    T.eq(#rec.fills, 4, "a face across the text's place is drawn around it: above, below, left, right")
    for _, f in ipairs(rec.fills) do
        local minX, maxX, minY, maxY = math.huge, -math.huge, math.huge, -math.huge
        for k = 1, 4 do
            minX, maxX = math.min(minX, f.xs[k]), math.max(maxX, f.xs[k])
            minY, maxY = math.min(minY, f.ys[k]), math.max(maxY, f.ys[k])
        end
        T.truthy(maxX <= 40 + 1e-9 or minX >= 60 - 1e-9 or maxY <= 0 + 1e-9 or minY >= 30 - 1e-9,
            "no piece reaches into the text's place")
    end
    LinePainter.fill(200, 200, 220, 200, 220, 220, 200, 220)
    T.eq(#rec.fills, 5, "a face elsewhere is drawn whole")
    LinePainter.begin(100)
    LinePainter.fill(0, 0, 100, 0, 100, 100, 0, 100)
    T.eq(#rec.fills, 6, "begin() forgets the hole")
end

return tests
