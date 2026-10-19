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

function tests.frames_wrap_around_their_pose()
    local strides = FigureSprites.frameCount(FigureSprites.PERSON, "walk")
    T.eq(strides, 8, "a stride of eight frames")
    local first = FigureSprites.frame(FigureSprites.PERSON, "walk", 3, 1)
    T.eq(FigureSprites.frame(FigureSprites.PERSON, "walk", 3, 9), first, "the ninth is the first again")
    T.eq(FigureSprites.frame(FigureSprites.PERSON, "walk", 3, 0), FigureSprites.frame(FigureSprites.PERSON, "walk", 3, 8),
        "and the one before the first is the last")
    T.truthy(FigureSprites.frame(FigureSprites.ZOMBIE, "crawl", 5, 1) ~= nil, "zombies crawl")
    T.eq(FigureSprites.frame(FigureSprites.ZOMBIE, "dance", 1, 1), nil, "no such pose")
    for set, poses in pairs(FigureFrames.sets) do
        for pose, byDirection in pairs(poses) do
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
    T.near(left, footX - frame[5], 1e-9, "its feet where the character stands: across")
    T.near(top, footY - frame[6], 1e-9, "and down")
    T.near(right - left, frame[3], 1e-9, "at zoom 1 a pixel of the frame is a pixel on screen")
    T.near(quads[1].u1, frame[1] / FigureFrames.width, 1e-9, "its piece of the texture: left")
    T.near(quads[1].v3, (frame[2] + frame[4]) / FigureFrames.height, 1e-9, "and bottom")
    local zoomedOut = { wx = 0, wy = 0, wz = 0, ox = 500, oy = 400, ax = 32, ay = 16, bx = -32, by = 16, cx = 0, cy = -96 }
    local l2, _, r2 = FigureSprites.draw(zoomedOut, frame, 1, 0, 0)
    T.near(r2 - l2, frame[3] / 2, 1e-9, "zoomed out, half the size")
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

return tests
