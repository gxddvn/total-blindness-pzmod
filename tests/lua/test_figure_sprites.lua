local LinePainter = require("TotalBlindness/LinePainter")
local FigureSprites = require("TotalBlindness/FigureSprites")
local FigureFrames = require("TotalBlindness/FigureFrames")

local tests = {}

local PROJ = { wx = 0, wy = 0, wz = 0, ox = 500, oy = 400, ax = 64, ay = 32, bx = -64, by = 32, cx = 0, cy = -192 }

function tests.eight_directions_clockwise_from_east()
    T.eq(FigureSprites.direction(1, 0), 1, "east")
    T.eq(FigureSprites.direction(1, 1), 2, "south-east")
    T.eq(FigureSprites.direction(0, 1), 3, "south")
    T.eq(FigureSprites.direction(-1, 0), 5, "west")
    T.eq(FigureSprites.direction(0, -1), 7, "north")
    T.eq(FigureSprites.direction(1, -1), 8, "north-east")
    T.eq(FigureSprites.direction(0.9, 0.3), 1, "nearest of the eight")
    T.eq(FigureSprites.direction(0, 0), 3, "facing nowhere: towards the camera's left, as the game does")
end

-- The game's Lua takes % as Java's remainder (-1 % 8 is -1 there): facings north of east once found no frame, so the
-- player and zombies turned back into line figures. These run in Lua 5.1, whose % is floored, so they check the
-- wrap's own arithmetic; tools/validate.py rejects a % whose left side may go negative.
function tests.wrap_keeps_negative_numbers_in_range_without_the_remainder_operator()
    T.eq(FigureSprites.wrap(-1, 8), 7, "-1 -> 7")
    T.eq(FigureSprites.wrap(-4, 8), 4, "-4 -> 4")
    T.eq(FigureSprites.wrap(-8, 8), 0, "-8 -> 0")
    T.eq(FigureSprites.wrap(-9, 8), 7, "-9 -> 7")
    T.eq(FigureSprites.wrap(0, 8), 0, "0 stays")
    T.eq(FigureSprites.wrap(9, 8), 1, "9 -> 1")
    for k = 0, 7 do
        local angle = -k * math.pi / 4
        local d = FigureSprites.direction(math.cos(angle), math.sin(angle))
        T.truthy(d >= 1 and d <= 8, "facing " .. k .. " eighths north of east is a direction (" .. tostring(d) .. ")")
    end
    T.eq(FigureSprites.direction(-1, -1), 6, "north-west")
    T.eq(FigureSprites.direction(-1, -0.001), 5, "just north of west")
end

function tests.frames_wrap_around_their_pose()
    local strides = FigureSprites.frameCount(FigureSprites.PERSON, "walk")
    T.eq(strides, 8, "a stride of eight frames")
    local first = FigureSprites.frame(FigureSprites.PERSON, "walk", 3, 1)
    T.eq(FigureSprites.frame(FigureSprites.PERSON, "walk", 3, 9), first, "the ninth is the first again")
    T.eq(FigureSprites.frame(FigureSprites.PERSON, "walk", 3, 0), FigureSprites.frame(FigureSprites.PERSON, "walk", 3, 8),
        "and the one before the first is the last")
    T.truthy(FigureSprites.frame(FigureSprites.ZOMBIE, "crawl", 5, 1) ~= nil, "zombies crawl")
    T.eq(FigureSprites.frame(FigureSprites.ZOMBIE, "dance", 1, 1), nil, "no such pose")
    for set, entry in pairs(FigureFrames.sets) do
        for pose, byDirection in pairs(entry.poses) do
            T.eq(#byDirection, 8, set .. " " .. pose .. " faces eight ways")
        end
    end
end

function tests.a_frame_stands_on_its_feet_and_shows_its_own_piece_of_the_texture()
    local quads = {}
    getRenderer = function()
        return { renderPoly = function(_, texture, x1, y1, x2, y2, x3, y3, x4, y4, r, g, b, a, u1, v1, u2, v2, u3, v3)
            quads[#quads + 1] = { texture = texture, x1 = x1, y1 = y1, x3 = x3, y3 = y3, u1 = u1, v1 = v1, u3 = u3, v3 = v3 }
        end }
    end
    LinePainter._reset()
    LinePainter.begin(10)
    FigureSprites._reset()
    T.truthy(FigureSprites.available(), "the frames' texture is there")
    local frame = FigureSprites.frame(FigureSprites.ZOMBIE, "walk", 1, 1)
    local left, top, right, bottom = FigureSprites.draw(PROJ, frame, 1, 0, 0)
    T.eq(#quads, 1, "one quad")
    local footX, footY = 500 + 64, 400 + 32
    local scale = 192 / FigureFrames.levelPx -- the frames are finer than zoom 1 (design D12)
    T.near(left, footX - frame[5] * scale, 1e-9, "its feet where the character stands: across")
    T.near(top, footY - frame[6] * scale, 1e-9, "and down")
    T.near(right - left, frame[3] * scale, 1e-9, "at zoom 1 a level is 192 px, however fine the frame")
    local zombies = FigureFrames.sets.zombie
    T.near(quads[1].u1, frame[1] / zombies.width, 1e-9, "its piece of its set's texture: left")
    T.near(quads[1].v3, (frame[2] + frame[4]) / zombies.height, 1e-9, "and bottom")
    local person = FigureSprites.frame(FigureSprites.PERSON, "stand", 1, 1)
    FigureSprites.draw(PROJ, person, 1, 0, 0)
    T.near(quads[2].u1, person[1] / FigureFrames.sets.person.width, 1e-9, "people from theirs")
    local zoomedOut = { wx = 0, wy = 0, wz = 0, ox = 500, oy = 400, ax = 32, ay = 16, bx = -32, by = 16, cx = 0, cy = -96 }
    local l2, _, r2 = FigureSprites.draw(zoomedOut, frame, 1, 0, 0)
    T.near(r2 - l2, frame[3] * scale / 2, 1e-9, "zoomed out, half the size")
    FigureSprites._reset()
end

function tests.without_the_texture_figures_are_drawn_by_line()
    local real = getTexture
    getTexture = function() return nil end
    FigureSprites._reset()
    T.eq(FigureSprites.available(), false, "no frames")
    getTexture = real
    FigureSprites._reset()
end

function tests.textures_load_uncompressed_when_the_game_lets_lua_ask()
    local asked = {}
    Texture = { getSharedTexture = function(path, flags)
        asked[#asked + 1] = { path, flags }
        return FAKE_TEXTURE
    end }
    FigureSprites._reset()
    T.truthy(FigureSprites.available(), "loaded")
    T.truthy(#asked >= 2, "each set's texture asked for")
    T.eq(asked[1][2], 0, "with no flags: no compression")
    Texture = { getSharedTexture = function() error("no such overload") end }
    FigureSprites._reset()
    T.truthy(FigureSprites.available(), "when that fails, getTexture")
    Texture = nil
    FigureSprites._reset()
end

return tests
