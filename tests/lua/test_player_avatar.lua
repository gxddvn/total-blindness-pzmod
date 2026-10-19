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

return tests
