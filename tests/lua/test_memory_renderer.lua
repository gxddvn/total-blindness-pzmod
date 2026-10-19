local Config = require("TotalBlindness/Config")
local LinePainter = require("TotalBlindness/LinePainter")
local EchoPainter = require("TotalBlindness/EchoPainter")
local MemoryRenderer = require("TotalBlindness/MemoryRenderer")

local tests = {}

local PROJ = { wx = 0, wy = 0, wz = 0, ox = 0, oy = 0, ax = 32, ay = 16, bx = -32, by = 16, cx = 0, cy = -96 }

local function draw(drawing, px, py)
    local rec = { lines = {}, fills = {}, rows = {} }
    getRenderer = function()
        return {
            renderlinef = function(_, _, x1, y1, x2, y2, r, g, b, a)
                rec.lines[#rec.lines + 1] = { r = r, a = a }
            end,
            renderPoly = function(_, first, ...)
                local v = { ... }
                if type(first) == "table" then
                    rec.rows[#rec.rows + 1] = { a = v[12] }
                else
                    rec.fills[#rec.fills + 1] = { r = v[8], a = v[11] }
                end
            end,
        }
    end
    LinePainter._reset()
    LinePainter.begin(10000)
    EchoPainter.begin(PROJ, px or 0, py or 0, EchoPainter.MEMORY)
    MemoryRenderer._newFrame()
    MemoryRenderer._drawStructure(drawing)
    return rec
end

local EMPTY = {}

local function solids(edges, objects)
    local drawing = { edges = edges or EMPTY, objects = objects or EMPTY }
    draw(drawing, 1.5, 1.5)
    return drawing.solids
end

function tests.remembered_structure_is_built_in_the_echo_language()
    T.eq(#solids({ { 0, 0, 3, 0, 0, "wall", 0.9 } }), 3, "a wall: one slab per tile")
    local doors = solids({ { 0, 0, 2, 0, 0, "door", 0.9 } })
    T.eq(#doors, 6, "two doors merged into one run: two doorways, no leaves")
    for _, s in ipairs(doors) do
        T.eq(s.decals, nil, "no panels in memory")
    end
    T.eq(#solids(nil, { { 3, 3, 0, "seat:S", 0.9 } }), 6, "a seat with its back, as it faced")
    T.eq(#solids(nil, { { 3, 3, 0, "stairs", 0.9 } }), 2, "stairs remembered before spec v3: two steps")
    T.eq(#solids(nil, { { 3, 3, 0, "no-such-kind", 0.9 } }), 0, "a kind this version does not know is skipped")
end

function tests.memory_is_dim_cool_and_never_brighter_than_familiarity_allows()
    local rec = draw({ edges = { { 0, -1, 3, -1, 0, "wall", 0.5 } }, objects = { { 3, 3, 0, "crate", 0.5 } } }, 1.5,
        1.5)
    T.truthy(#rec.lines > 0 and #rec.rows > 0 and #rec.fills > 0, "outlines, rows and faces")
    for _, l in ipairs(rec.lines) do
        T.truthy(l.a <= Config.memory.alpha * 0.5 + 1e-9, "outlines no brighter than alpha x familiarity")
        T.near(l.r, Config.memory.color[1], 1e-9, "in memory's colour")
    end
    for _, q in ipairs(rec.rows) do
        T.truthy(q.a <= Config.memory.rowsAlpha * 0.5 + 1e-9, "faint rows")
    end
    for _, f in ipairs(rec.fills) do
        T.truthy(f.r == 0 and f.a == 1, "black faces hide what is behind")
    end
end

function tests.a_frame_builds_only_a_few_chunks_and_old_ones_let_their_solids_go()
    local drawings = {}
    for k = 1, Config.memory.buildChunksPerFrame + 2 do
        drawings[k] = { edges = { { k * 10, 0, k * 10 + 1, 0, 0, "wall", 0.9 } }, objects = EMPTY }
    end
    draw({ edges = EMPTY, objects = EMPTY })
    for k = 1, #drawings do
        MemoryRenderer._drawStructure(drawings[k])
    end
    T.truthy(drawings[1].solids ~= nil, "the first chunks are built")
    T.eq(drawings[#drawings].solids, nil, "the rest wait for the next frame")
    for _ = 1, math.ceil(Config.memory.keptChunks / Config.memory.buildChunksPerFrame) + 2 do
        MemoryRenderer._newFrame()
        for k = 1, Config.memory.buildChunksPerFrame do
            MemoryRenderer._drawStructure({ edges = { { k, 5, k + 1, 5, 0, "wall", 0.9 } }, objects = EMPTY })
        end
    end
    T.eq(drawings[1].solids, nil, "beyond the kept chunks, the oldest let theirs go")
end

function tests.a_chunks_solids_are_built_once_and_kept_with_its_drawing()
    local drawing = { edges = { { 0, 0, 2, 0, 0, "wall", 0.9 } }, objects = EMPTY }
    draw(drawing, 1.5, 1.5)
    local first = drawing.solids
    draw(drawing, 1.5, 1.5)
    T.eq(drawing.solids, first, "built once")
    T.truthy(drawing.cost > 0, "with its cost, for the budget")
end

function tests.remembered_structure_in_front_of_the_player_is_drawn_again_over_them()
    local Darkness = require("TotalBlindness/Darkness")
    local SpatialMemory = require("TotalBlindness/SpatialMemory")
    local real = { isActive = Darkness.isActive, map = SpatialMemory.map, player = getSpecificPlayer, isoX = isoToScreenX,
        isoY = isoToScreenY, left = getPlayerScreenLeft, top = getPlayerScreenTop, w = getPlayerScreenWidth,
        h = getPlayerScreenHeight, renderer = getRenderer }
    local function run(objects, test)
        local player = {}
        function player:getX() return 4.5 end
        function player:getY() return 4.5 end
        function player:getZ() return 0 end
        function player:isDead() return false end
        function player:getHaloTimerCount() return 0 end
        function player:isSpeaking() return false end
        local drawings = {}
        local map = {}
        function map:drawing(cx, cy)
            local key = cx * 1000 + cy
            drawings[key] = drawings[key] or { edges = EMPTY, objects = (cx == 0 and cy == 0) and objects or EMPTY,
                roads = EMPTY, routes = EMPTY }
            return drawings[key]
        end
        Darkness.isActive = function() return true end
        SpatialMemory.map = function() return map end
        getSpecificPlayer = function(i) return i == 0 and player or nil end
        isoToScreenX = function(_, x, y) return 960 + (x - y) * 64 end
        isoToScreenY = function(_, x, y, z) return 600 + (x + y) * 32 - z * 192 end
        getPlayerScreenLeft, getPlayerScreenTop = function() return 0 end, function() return 0 end
        getPlayerScreenWidth, getPlayerScreenHeight = function() return 1920 end, function() return 1200 end
        local draws = { n = 0 }
        getRenderer = function()
            return { renderlinef = function() draws.n = draws.n + 1 end, renderPoly = function() draws.n = draws.n + 1 end }
        end
        LinePainter._reset()
        local ok, err = pcall(function()
            MemoryRenderer.render()
            draws.n = 0
            MemoryRenderer.redrawInFront(0, player, 9.0, 0, 0, 1920, 1200)
            test(draws)
        end)
        Darkness.isActive, SpatialMemory.map, getSpecificPlayer = real.isActive, real.map, real.player
        isoToScreenX, isoToScreenY, getRenderer = real.isoX, real.isoY, real.renderer
        getPlayerScreenLeft, getPlayerScreenTop, getPlayerScreenWidth, getPlayerScreenHeight = real.left, real.top,
            real.w, real.h
        if not ok then
            error(err, 0)
        end
    end
    run({ { 4, 6, 0, "crate", 0.9 } }, function(draws)
        T.truthy(draws.n > 0, "a remembered crate in front of the player is drawn again over them")
    end)
    run({ { 4, 2, 0, "crate", 0.9 } }, function(draws)
        T.eq(draws.n, 0, "one behind them is not")
    end)
end

return tests
