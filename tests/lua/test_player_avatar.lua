local PlayerAvatar = require("TotalBlindness/PlayerAvatar")

local tests = {}

local TWO_PI = 2 * math.pi

function tests.the_legs_keep_pace_with_the_ground()
    local phase = PlayerAvatar.step(0, 1, 0.75, 16, true, 1.5, 120)
    T.near(phase, math.pi, 1e-9, "half a stride covered: half a cycle")
    phase = PlayerAvatar.step(phase, 1, 0, 16, true, 1.5, 120)
    T.near(phase, math.pi, 1e-9, "pushing against a wall: the feet do not slide")
    phase = PlayerAvatar.step(phase, 1, 1.5, 16, true, 1.5, 120)
    T.near(phase, math.pi, 1e-9, "a whole stride more: the cycle comes round")
    T.truthy(PlayerAvatar.step(0, 1, 1.4, 16, true, 1.5, 120) < TWO_PI, "the phase stays within one turn")
end

function tests.the_swing_starts_and_settles_smoothly()
    local _, motion = PlayerAvatar.step(0, 0, 0, 60, true, 1.5, 120)
    T.near(motion, 0.5, 1e-9, "half way after half the easing time")
    _, motion = PlayerAvatar.step(0, motion, 0, 240, true, 1.5, 120)
    T.eq(motion, 1, "full after more")
    _, motion = PlayerAvatar.step(0, motion, 0, 30, false, 1.5, 120)
    T.near(motion, 0.75, 1e-9, "stopping: settles the same way")
end

function tests.the_stride_frame_follows_the_walk_cycle()
    T.eq(PlayerAvatar.strideFrame(0, 8), 1, "the cycle's start: the first frame")
    T.eq(PlayerAvatar.strideFrame(math.pi, 8), 5, "half way: the fifth of eight")
    T.eq(PlayerAvatar.strideFrame(TWO_PI - 0.01, 8), 8, "the end: the last")
    T.eq(PlayerAvatar.strideFrame(TWO_PI, 8), 1, "and round again")
end

function tests.crouching_has_its_own_poses_and_strides()
    local settings = { walkStride = 1.2, runStride = 1.7, sneakStride = 0.96, sneakLowStride = 0.81,
        sneakRunStride = 1.37 }
    local pose, stride = PlayerAvatar.gait(true, false, false, false, settings)
    T.eq(pose, "walk", "walking")
    T.eq(stride, 1.2, "a walk's stride")
    T.eq(PlayerAvatar.gait(false, false, false, false, settings), "stand", "standing")
    T.eq(PlayerAvatar.gait(true, true, false, false, settings), "run", "running")
    pose, stride = PlayerAvatar.gait(true, false, true, false, settings)
    T.eq(pose, "sneakwalk", "sneaking")
    T.eq(stride, 0.96, "a shorter stride")
    T.eq(PlayerAvatar.gait(false, false, true, false, settings), "sneak", "crouched still")
    pose, stride = PlayerAvatar.gait(true, false, true, true, settings)
    T.eq(pose, "sneaklowwalk", "low by a wall")
    T.eq(stride, 0.81, "shorter still")
    T.eq(PlayerAvatar.gait(false, false, true, true, settings), "sneaklow", "low and still")
    pose, stride = PlayerAvatar.gait(true, true, true, false, settings)
    T.eq(pose, "sneakrun", "running crouched")
    T.eq(stride, 1.37, "its own stride")
    T.eq(PlayerAvatar.gait(true, true, true, true, settings), "sneaklowwalk", "low wins over running")
end

function tests.a_swing_is_the_weapons_and_empty_hands_shove()
    local attacks = { ["2handed"] = "atk_2handed", knife = "atk_knife", handgun = "atk_handgun" }
    T.eq(PlayerAvatar.swingPose("2handed", false, attacks), "atk_2handed", "a bat swings")
    T.eq(PlayerAvatar.swingPose("knife", false, attacks), "atk_knife", "a knife stabs")
    T.eq(PlayerAvatar.swingPose("", false, attacks), "atk_shove", "empty hands shove (the owner, 2026-10-20)")
    T.eq(PlayerAvatar.swingPose(nil, false, attacks), "atk_shove", "nothing known: a shove")
    T.eq(PlayerAvatar.swingPose("2handed", true, attacks), "atk_shove", "a shove with a weapon in hand is a shove")
    T.eq(PlayerAvatar.swingPose("trumpet", false, attacks), "atk_shove", "anything else: a shove")
    T.eq(PlayerAvatar.swingPose("knife", false, nil), "atk_shove", "no table: a shove")
end

function tests.at_a_zombie_lying_at_the_feet_it_stomps_or_strikes_down()
    local attacks = { ["2handed"] = "atk_2handed", handgun = "atk_handgun", stomp = "atk_stomp" }
    local floors = { ["2handed"] = "atk_floor2handed" }
    T.eq(PlayerAvatar.swingPose("", true, attacks, true, false, floors), "atk_stomp",
        "a shove at a zombie lying close is the stomp (the owner, 2026-11-02: no animation kicking one lying)")
    T.eq(PlayerAvatar.swingPose("2handed", true, attacks, true, false, floors), "atk_stomp", "with a bat in hand too")
    T.eq(PlayerAvatar.swingPose("2handed", true, attacks, false, false, floors), "atk_shove", "else the shove")
    T.eq(PlayerAvatar.swingPose("2handed", false, attacks, false, true, floors), "atk_floor2handed",
        "a bat strikes down at the floor")
    T.eq(PlayerAvatar.swingPose("handgun", false, attacks, false, true, floors), "atk_handgun",
        "a gun has no strike at the floor: it shoots")
    T.eq(PlayerAvatar.swingPose("", true, { }, true, false, floors), "atk_shove", "no stomp frames: a shove")
    T.truthy(PlayerAvatar.swingFrame("atk_stomp", 500) ~= nil, "a stomp lasts longer than a shove")
    T.truthy(PlayerAvatar.swingFrame("atk_floorheavy", 1200) ~= nil, "a heavy strike at the floor longer still")
end

function tests.a_swing_goes_through_its_three_frames_then_ends()
    T.eq(PlayerAvatar.swingFrame("atk_2handed", 0), 1, "raised")
    T.eq(PlayerAvatar.swingFrame("atk_2handed", 200), 2, "striking")
    T.eq(PlayerAvatar.swingFrame("atk_2handed", 400), 3, "gone through")
    T.eq(PlayerAvatar.swingFrame("atk_2handed", 450), nil, "over")
    T.truthy(PlayerAvatar.swingFrame("atk_heavy", 800) ~= nil, "a heavy swing takes longer")
    T.eq(PlayerAvatar.swingFrame("atk_firearm", 300), nil, "a shot is quick")
    T.eq(PlayerAvatar.swingFrame("atk_2handed", -5), nil, "not yet")
end

return tests
