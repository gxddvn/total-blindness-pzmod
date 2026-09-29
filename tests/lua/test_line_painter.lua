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

return tests
