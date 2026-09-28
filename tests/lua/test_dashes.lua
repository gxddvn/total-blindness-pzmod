local Dashes = require("TotalBlindness/Dashes")

local tests = {}

local function collect(x1, y1, x2, y2, dash, gap, budget)
    local out = {}
    local n = Dashes.line(x1, y1, x2, y2, dash, gap, budget, function(ax, ay, bx, by)
        out[#out + 1] = { ax, ay, bx, by }
    end)
    return n, out
end

function tests.splits_a_line_into_dashes_and_clips_the_last()
    local n, out = collect(0, 0, 30, 0, 7, 5, 100)
    T.eq(n, 3, "dashes at 0, 12, 24")
    T.near(out[3][1], 24, 1e-9, "third starts at 24")
    T.near(out[3][3], 30, 1e-9, "third is clipped to the end")
end

function tests.follows_any_direction()
    local n, out = collect(10, 10, 10, -14, 6, 6, 100)
    T.eq(n, 2, "24 px upwards")
    T.near(out[2][2], -2, 1e-9, "second starts 12 px up")
end

function tests.respects_the_budget_and_ignores_tiny_lines()
    local n = collect(0, 0, 1000, 0, 5, 5, 4)
    T.eq(n, 4, "budget")
    T.eq((collect(0, 0, 0.2, 0, 5, 5, 10)), 0, "too short")
    T.eq((collect(0, 0, 100, 0, 5, 5, 0)), 0, "no budget")
end

return tests
