-- The test kit's director (tools/testkit, docs/release-media.md "Director: trailer scenes"): its pure logic only.
-- The test kit is not part of the mod, so its folder is added to the path here.
package.path = "tools/testkit/TotalBlindnessTestKit/42/media/lua/client/?.lua;" .. package.path
local Logic = require("TotalBlindnessDirectorLogic")

local tests = {}

-- «щоб я зайшов ... в дебазі вибрав ... сценарій ... і гра і персонаж сам все зробив» (the owner, 2026-12-21)
function tests.a_route_keeps_a_point_every_few_tiles_and_on_a_new_floor()
    local route = {}
    T.truthy(Logic.routeAdd(route, 10.04, 20.06, 0), "the first point")
    T.eq(route[1].x, 10, "rounded to a tenth")
    T.eq(route[1].y, 20.1, "rounded to a tenth")
    T.truthy(not Logic.routeAdd(route, 11, 21, 0), "under ROUTE_STEP tiles: not kept")
    T.truthy(Logic.routeAdd(route, 13.1, 20.1, 0), "ROUTE_STEP tiles on: kept")
    T.truthy(Logic.routeAdd(route, 13.2, 20.1, 1), "up the stairs: kept however close")
    T.eq(#route, 3, "points")
end

function tests.the_end_of_a_route_is_kept_unless_it_is_the_last_point()
    local route = {}
    Logic.routeAdd(route, 0, 0, 0)
    T.truthy(Logic.routeAdd(route, 1.5, 0, 0, true), "the end, 1.5 tiles on")
    T.truthy(not Logic.routeAdd(route, 1.6, 0, 0, true), "the end again on the same spot")
    T.eq(#route, 2, "points")
end

function tests.ahead_and_direction_follow_the_facing()
    local fx, fy = Logic.direction(0, 0, 0, 4)
    T.near(fx, 0, 1e-9, "x")
    T.near(fy, 1, 1e-9, "y")
    T.eq(Logic.direction(2, 2, 2, 2), nil, "no direction to the same point")
    local x, y = Logic.ahead(10.5, 10.5, 1, 0, 8)
    T.eq(x, 18, "eight tiles east")
    T.eq(y, 10, "same row")
end

function tests.zombies_spread_around_the_target_and_wrap_round()
    local spots = Logic.spread(100, 200, 10)
    T.eq(#spots, 10, "one spot each")
    T.eq(spots[1].x, 100, "the first on the target")
    T.eq(spots[1].y, 200, "the first on the target")
    T.eq(spots[9].x, spots[1].x, "the ninth wraps to the first offset")
end

function tests.the_nearest_living_zombie_on_the_own_floor_is_fought()
    local targets = {
        { x = 5, y = 0, z = 0, dead = false },
        { x = 1, y = 0, z = 0, dead = true },
        { x = 2, y = 0, z = 1, dead = false },
        { x = 3, y = 0, z = 0, dead = false },
    }
    local index, d = Logic.nearest(targets, 0, 0, 0, 20)
    T.eq(index, 4, "the dead one and the one upstairs are skipped")
    T.eq(d, 3, "distance")
    T.eq(Logic.nearest(targets, 0, 0, 0, 2), nil, "none within 2 tiles")
end

function tests.the_fighter_walks_up_swings_and_stomps_the_fallen()
    local function move(dist, down, busy, sinceSwing)
        return Logic.fightMove({ dist = dist, reach = 1.4, down = down, busy = busy, sinceSwing = sinceSwing or 5000 })
    end
    T.eq(move(5, false, false), "approach", "far: walk up")
    T.eq(move(5, false, true), "wait", "far, mid-swing: the swing ends first")
    T.eq(move(1.2, false, false), "swing", "in reach")
    T.eq(move(1.2, false, true), "wait", "in reach, mid-swing")
    T.eq(move(1.2, false, false, 100), "wait", "in reach, just swung")
    T.eq(move(1.3, true, false), "approach", "on the floor, a step too far to stomp")
    T.eq(move(0.9, true, false), "stomp", "on the floor at the feet")
end

function tests.a_new_path_only_when_the_zombie_moved_off_its_goal()
    T.truthy(Logic.needsPath(nil, 3, 3), "no path yet")
    T.truthy(not Logic.needsPath({ x = 3, y = 3 }, 3.5, 3.5), "moved under 1.5 tiles")
    T.truthy(Logic.needsPath({ x = 3, y = 3 }, 5, 3), "moved 2 tiles")
end

-- A runner over fake handlers: "say" records its start, "until" is done once its ms have passed.
local function fakeRunner(steps, log)
    local handlers = {
        say = { start = function(step) log[#log + 1] = step.text end },
        ["until"] = { start = function(step) log[#log + 1] = "until " .. step.ms end,
            update = function(step, _, ms) return ms >= step.ms end },
    }
    return Logic.runner(steps, handlers, {})
end

function tests.the_runner_plays_steps_in_order_and_runs_instant_ones_together()
    local log = {}
    local runner = fakeRunner({ { kind = "say", text = "a" }, { kind = "say", text = "b" }, { kind = "wait", ms = 100 },
        { kind = "say", text = "c" } }, log)
    T.truthy(not runner:tick(0), "starts")
    T.eq(table.concat(log, ","), "a,b", "both instant steps in the first tick")
    T.eq(runner:current().kind, "wait", "now waiting")
    T.truthy(not runner:tick(60), "60 of 100 ms")
    T.truthy(runner:tick(50), "the wait over, the last step and the end")
    T.eq(table.concat(log, ","), "a,b,c", "all steps")
    T.eq(runner.totalMs, 110, "total time")
end

function tests.a_paused_game_holds_the_scene()
    local log = {}
    local runner = fakeRunner({ { kind = "until", ms = 200 }, { kind = "say", text = "after" } }, log)
    runner:tick(0)
    for _ = 1, 10 do
        runner:tick(0) -- paused: no time passes
    end
    T.eq(#log, 1, "still on the first step")
    runner:tick(150)
    T.truthy(not runner.done, "150 of 200 ms")
    T.truthy(runner:tick(50), "done")
    T.eq(log[2], "after", "the next step ran")
end

function tests.an_unknown_step_fails_loudly()
    local runner = Logic.runner({ { kind = "nope" } }, {}, {})
    local ok, err = pcall(function() runner:tick(0) end)
    T.truthy(not ok, "fails")
    T.truthy(string.find(tostring(err), "no handler for step nope", 1, true), "names the step")
end

return tests
