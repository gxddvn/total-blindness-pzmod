local LinePainter = require("TotalBlindness/LinePainter")
local LookSprites = require("TotalBlindness/LookSprites")
local LookFrames = require("TotalBlindness/LookFrames")

local tests = {}

local PROJ = { wx = 0, wy = 0, wz = 0, ox = 500, oy = 400, ax = 64, ay = 32, bx = -64, by = 32, cx = 0, cy = -192 }

local function capture()
    local quads = {}
    getRenderer = function()
        return { renderPoly = function(_, texture, x1, y1, x2, y2, x3, y3, x4, y4, r, g, b, a, u1, v1, u2, v2, u3, v3)
            quads[#quads + 1] = { texture = texture, x1 = x1, y1 = y1, x3 = x3, y3 = y3, r = r, g = g, b = b, a = a,
                u1 = u1, v1 = v1, u3 = u3, v3 = v3 }
        end }
    end
    LinePainter._reset()
    LinePainter.begin(500)
    LookSprites._reset()
    return quads
end

-- A frame's numbers: the fill's texture (which of the layer's), x, y, w, h, feet x, y, then the halo's.
local function frameOf(id, index)
    local numbers = {}
    for n in string.gmatch(LookFrames.layers[id][3], "%-?%d+") do
        numbers[#numbers + 1] = tonumber(n)
    end
    local at = (index - 1) * 14
    local f = {}
    for i = 1, 14 do
        f[i] = numbers[at + i]
    end
    return f
end

-- The width of the texture a frame's fill (part 1) or halo (part 8) is in.
local function widthOf(id, f, part)
    return LookFrames.textures[LookFrames.layers[id][1][f[part]]][2]
end

function tests.every_layer_has_a_frame_for_every_pose_facing_and_phase()
    local count = 0
    for id, entry in pairs(LookFrames.layers) do
        local expected = 0
        for _, pose in ipairs(LookFrames.poses) do
            expected = expected + ((entry[2] == 8 or not pose[3]) and 8 or 5) * pose[2]
        end
        local frames = 0
        for _ in string.gmatch(entry[3], "[^;]+") do
            frames = frames + 1
        end
        T.truthy(entry[2] == 5 or entry[2] == 8, id .. ": five or eight facings")
        T.eq(frames, expected, id .. ": a frame for each pose, facing and phase")
        for _, name in ipairs(entry[1]) do
            T.truthy(LookFrames.textures[name] ~= nil, id .. ": its texture " .. name .. " is listed")
        end
        count = count + 1
    end
    T.truthy(count > 60, "bodies, clothes, hats, bags, hair and beards")
    for _, pose in ipairs({ "stand", "walk", "run", "sit", "sitground", "sneak", "sneakwalk", "sneaklow",
        "sneaklowwalk", "sneakrun" }) do
        T.truthy(LookSprites.phases(pose) > 0, pose .. " is a pose")
    end
end

function tests.strides_mirror_their_twin_half_a_stride_on_poses_held_still_do_not()
    local i, flip = LookSprites.frameIndex(5, "stand", 1, 1)
    T.eq(i, 1, "standing east: the first frame")
    T.eq(flip, false, "as rendered")
    i, flip = LookSprites.frameIndex(5, "stand", 3, 1)
    T.eq(i, 3, "standing south: its own frame (a pose held still has all eight)")
    T.eq(flip, false, "not mirrored: the other knee would be down")
    T.eq(LookSprites.frameIndex(5, "stand", 8, 1), 8, "north-east too")
    i, flip = LookSprites.frameIndex(5, "walk", 1, 1)
    T.eq(i, 9, "walking starts after standing's eight")
    i, flip = LookSprites.frameIndex(5, "walk", 3, 1)
    T.eq(i, 13, "walking south: east's stride half a cycle on (its fifth of eight), the other foot forward")
    T.eq(flip, true, "flipped")
    T.eq(LookSprites.frameIndex(5, "walk", 7, 2), 9 + 3 * 8 + 5, "north: west's sixth")
    T.eq(LookSprites.frameIndex(5, "walk", 2, 9), 9 + 8, "frame numbers wrap round the stride")
    T.eq(LookSprites.frameIndex(5, "walk", 2, 0), 9 + 8 + 7, "and backwards, without the game's negative remainder")
    T.eq(LookSprites.frameIndex(5, "run", 1, 1), 9 + 5 * 8, "running after walking's five facings")
    i, flip = LookSprites.frameIndex(8, "walk", 3, 1)
    T.eq(i, 8 + 2 * 8 + 1, "a bag on one side has all eight facings")
    T.eq(flip, false, "none mirrored")
    T.eq(LookSprites.frameIndex(5, "dance", 1, 1), nil, "no such pose")
end

function tests.a_swing_has_its_own_frames_in_every_facing()
    local east = LookSprites.frameIndex(5, "atk_2handed", 1, 2)
    local i, flip = LookSprites.frameIndex(5, "atk_2handed", 3, 2)
    T.eq(i, east + 2 * 3, "swinging south: its own second frame, two facings of three frames on")
    T.eq(flip, false, "not mirrored: the weapon would be in the other hand")
    T.eq(LookSprites.frameIndex(5, "atk_2handed", 8, 4), east + 7 * 3 - 1, "frame numbers wrap round the swing")
    T.eq(LookSprites.phases("atk_shove"), 3, "a shove has its three frames")
    T.eq(LookFrames.layers.m_weapon_bat[2], 8, "the weapon in the right hand faces all eight ways")
    T.truthy(LookFrames.layers.f_weapon_rifle ~= nil, "weapons in hand")
    local spear = frameOf("m_weapon_bat", LookSprites.frameIndex(8, "atk_spear", 2, 2))
    T.eq(spear[4], 0, "a bat has no frames for a spear's thrust")
    local bat = frameOf("m_weapon_bat", LookSprites.frameIndex(8, "atk_2handed", 2, 2))
    T.truthy(bat[4] > 0, "its own swing")
end

function tests.a_look_is_outlined_once_edged_dark_then_toned_back_to_front()
    local quads = capture()
    local look = { { "m_body_head", 0.8 }, { "m_cap", 0.4 } }
    T.truthy(LookSprites.ready(look), "the textures are there")
    local left, top, right, bottom = LookSprites.draw(PROJ, look, "stand", 2, 1, 1, 0, 0)
    T.eq(#quads, 2 + 4 * 2 + 2, "two halos, four dark copies of each layer, the two layers")
    T.eq(quads[1].r, 1, "halos first, white")
    T.eq(quads[2].r, 1, "both")
    for q = 3, 10 do
        T.eq(quads[q].r, 0, "then the dark edge")
    end
    T.near(quads[11].r, 0.8, 1e-9, "then the head in its tone")
    T.near(quads[12].r, 0.4, 1e-9, "the cap over it in its own")
    local f = frameOf("m_body_head", LookSprites.frameIndex(5, "stand", 2, 1))
    local footX, footY = 500 + 64, 400 + 32
    local scale = 192 / LookFrames.levelPx -- the frames are finer than zoom 1 (design D12)
    T.near(quads[11].x1, footX - f[6] * scale, 1e-9, "the layer's feet where the character stands: across")
    T.near(quads[11].y1, footY - f[7] * scale, 1e-9, "and down")
    T.near(quads[11].u1, f[2] / widthOf("m_body_head", f, 1), 1e-9, "its piece of its texture")
    T.near(quads[3].x1, quads[11].x1 + 1, 1e-9, "a dark copy one screen pixel aside at zoom 1")
    T.near(quads[1].x3 - quads[1].x1, f[11] * 2 * scale, 1e-9, "the halo, stored at half size, drawn full size")
    T.truthy(left <= quads[11].x1 and right >= quads[11].x3 and top <= quads[11].y1 and bottom >= quads[11].y3,
        "the box drawn holds the figure")
    LookSprites._reset()
end

function tests.a_mirrored_stride_flips_its_frame()
    local quads = capture()
    local look = { { "m_body_torso", 1 } }
    LookSprites.ready(look)
    LookSprites.draw(PROJ, look, "walk", 3, 1, 1, 0, 0)
    local f = frameOf("m_body_torso", 9 + 4)
    local fillQuad = quads[#quads]
    local width = widthOf("m_body_torso", f, 1)
    T.near(fillQuad.u1, (f[2] + f[4]) / width, 1e-9, "the left edge shows the frame's right")
    T.near(fillQuad.u3, f[2] / width, 1e-9, "and the right its left")
    local scale = 192 / LookFrames.levelPx
    T.near(fillQuad.x1, 500 + 64 - (f[4] - f[6]) * scale, 1e-9, "the feet mirrored too")
    LookSprites._reset()
end

function tests.a_layer_s_frames_may_lie_in_several_textures()
    local quads = capture()
    local real = getTexture
    local made = {}
    getTexture = function(path)
        made[path] = made[path] or { getHeight = function() return 64 end, getXStart = function() return 0 end,
            getXEnd = function() return 1 end, getYStart = function() return 0 end, getYEnd = function() return 1 end }
        return made[path]
    end
    local names = LookFrames.layers.m_trousers[1]
    T.eq(#names, 2, "trousers fill one texture and a little of another")
    local found
    for _, pose in ipairs(LookFrames.poses) do
        for d = 1, 8 do
            for k = 1, pose[2] do
                local i, flip = LookSprites.frameIndex(5, pose[1], d, k)
                if found == nil and not flip and frameOf("m_trousers", i)[1] == 2 then
                    found = { pose[1], d, k, i }
                end
            end
        end
    end
    T.truthy(found ~= nil, "a frame in the second")
    local look = { { "m_trousers", 1 } }
    T.eq(LookSprites.ready(look), true, "both loaded")
    T.truthy(made[LookFrames.textures[names[1]][1]] ~= nil and made[LookFrames.textures[names[2]][1]] ~= nil,
        "both asked for")
    LookSprites.draw(PROJ, look, found[1], found[2], found[3], 0, 0, 0)
    local f = frameOf("m_trousers", found[4])
    local fill = quads[#quads]
    T.eq(fill.texture, made[LookFrames.textures[names[2]][1]], "the fill drawn from the second texture")
    T.near(fill.u1, f[2] / LookFrames.textures[names[2]][2], 1e-9, "at its place there")
    getTexture = real
    LookSprites._reset()
end

function tests.a_look_waits_for_its_textures_and_skips_unknown_layers()
    capture()
    local height = 0
    local real = getTexture
    getTexture = function()
        return { getHeight = function() return height end, getXStart = function() return 0 end,
            getXEnd = function() return 1 end, getYStart = function() return 0 end, getYEnd = function() return 1 end }
    end
    local look = { { "m_body_head", 1 }, { "no_such_layer", 1 } }
    T.eq(LookSprites.ready(look), false, "still loading")
    height = 2048
    T.eq(LookSprites.ready(look), true, "loaded; the unknown layer does not hold it up")
    getTexture = function() return nil end
    LookSprites._reset()
    T.eq(LookSprites.ready({ { "m_body_head", 1 } }), false, "a missing texture: the default figure, logged once")
    getTexture = real
    LookSprites._reset()
end

return tests
