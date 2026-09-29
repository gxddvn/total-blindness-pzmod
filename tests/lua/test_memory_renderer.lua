local LinePainter = require("TotalBlindness/LinePainter")
local EchoPainter = require("TotalBlindness/EchoPainter")
local MemoryRenderer = require("TotalBlindness/MemoryRenderer")

local tests = {}

local PROJ = { wx = 0, wy = 0, wz = 0, ox = 0, oy = 0, ax = 32, ay = 16, bx = -32, by = 16, cx = 0, cy = -96 }

local function draw(drawing, px, py)
    local lines = {}
    getRenderer = function()
        return { renderlinef = function(_, _, x1, y1, x2, y2, _, _, _, a)
            lines[#lines + 1] = { x1, y1, x2, y2, a }
        end }
    end
    LinePainter.begin(10000)
    EchoPainter.begin(PROJ)
    EchoPainter.color({ 1, 1, 1 })
    MemoryRenderer._drawStructure(drawing, px or 0, py or 0)
    return lines
end

local EMPTY = {}

function tests.remembered_structure_is_drawn_plainly_in_the_echo_language()
    local lines = draw({ edges = { { 0, 0, 3, 0, 0, "wall", 0.9 } }, objects = EMPTY }, 1.5, 1.5)
    T.eq(#lines, 4, "a wall: its outline, no stripes")
    lines = draw({ edges = { { 0, 0, 3, 0, 0, "wall", 0.9, true, true } }, objects = EMPTY }, 1.5, 1.5)
    T.eq(#lines, 2, "a wall that goes on at both ends (a chunk border): no posts")
    lines = draw({ edges = { { 0, 0, 2, 0, 0, "door", 0.9 } }, objects = EMPTY }, 1.5, 1.5)
    T.eq(#lines, 12, "two doors merged into one run: two doorways, no leaves")
    lines = draw({ edges = EMPTY, objects = { { 3, 3, 0, "seat:S", 0.9 } } })
    T.eq(#lines, 11, "a seat with its back, as it faced")
    lines = draw({ edges = EMPTY, objects = { { 3, 3, 0, "stairs", 0.9 } } })
    T.eq(#lines, 8, "stairs remembered before spec v3: two steps")
    lines = draw({ edges = EMPTY, objects = { { 3, 3, 0, "no-such-kind", 0.9 } } })
    T.eq(#lines, 0, "a kind this version does not know is skipped")
end

function tests.memory_is_fainter_than_the_familiarity_allows_and_never_like_a_scan()
    local lines = draw({ edges = { { 0, 0, 3, 0, 0, "wall", 0.5 } }, objects = EMPTY }, 1.5, 1.5)
    for _, l in ipairs(lines) do
        T.truthy(l[5] <= 0.34 * 0.5 + 1e-9, "never brighter than alpha x familiarity")
    end
end

return tests
