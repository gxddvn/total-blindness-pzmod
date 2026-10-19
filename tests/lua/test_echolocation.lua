local Settings = require("TotalBlindness/Settings")
local EcholocationSkill = require("TotalBlindness/EcholocationSkill")
local Pulse = require("TotalBlindness/Pulse")

local tests = {}

function tests.settings_fall_back_to_defaults_and_follow_sandbox_vars()
    SandboxVars = nil
    T.eq(Settings.get("EchoRangeBase"), 4, "default without SandboxVars")
    SandboxVars = { TotalBlindness = { EchoRangeBase = 6, FreezeMovingEntities = false } }
    T.eq(Settings.get("EchoRangeBase"), 6, "sandbox value")
    T.eq(Settings.get("FreezeMovingEntities"), false, "false is a value, not a missing one")
    T.eq(Settings.get("EchoRangeMax"), 16, "missing key falls back")
    SandboxVars = nil
end

function tests.range_grows_from_base_to_max_along_the_curve()
    T.near(EcholocationSkill.rangeForLevel(0, 4, 16, 1), 4, 1e-9, "level 0")
    T.near(EcholocationSkill.rangeForLevel(10, 4, 16, 1), 16, 1e-9, "level 10")
    T.near(EcholocationSkill.rangeForLevel(5, 4, 16, 1), 10, 1e-9, "linear midpoint")
    T.truthy(EcholocationSkill.rangeForLevel(5, 4, 16, 2) < 10, "curve 2 is slow at first")
    T.near(EcholocationSkill.rangeForLevel(14, 4, 16, 1), 16, 1e-9, "levels are clamped")
end

function tests.automatic_pulses_give_a_small_fraction_of_manual_xp()
    T.eq(EcholocationSkill.xpForPulse(false, 2, 0.001), 2, "manual")
    T.near(EcholocationSkill.xpForPulse(true, 2, 0.001), 0.002, 1e-12, "automatic")
end

function tests.pulse_front_grows_holds_and_fades()
    local snapshot = { time = 1000, radius = 9 }
    -- 18 tiles/s: the front needs 500 ms for 9 tiles; hold 1500 ms; fade 1000 ms.
    local front, visibility = Pulse.timeline(snapshot, 1250, 18, 1500, 1000)
    T.near(front, 4.5, 1e-9, "half way at 250 ms")
    T.eq(visibility, 1, "fully visible while growing")
    front, visibility = Pulse.timeline(snapshot, 2900, 18, 1500, 1000)
    T.near(front, 9, 1e-9, "full radius")
    T.eq(visibility, 1, "held")
    front, visibility = Pulse.timeline(snapshot, 3500, 18, 1500, 1000)
    T.near(visibility, 0.5, 1e-9, "half faded")
    front, visibility = Pulse.timeline(snapshot, 9000, 18, 1500, 1000)
    T.eq(visibility, 0, "gone")
    front, visibility = Pulse.timeline(snapshot, 500, 18, 1500, 1000)
    T.eq(visibility, 0, "not started")
end

function tests.rings_dissipate_before_the_front_stops()
    local snapshot = { time = 1000, radius = 9 } -- grows for 500 ms at 18 tiles/s
    local _, _, ring = Pulse.timeline(snapshot, 1100, 18, 1500, 1000, 0.6)
    T.eq(ring, 1, "full while the front is in the first 60 % of its way")
    local _, _, fading = Pulse.timeline(snapshot, 1400, 18, 1500, 1000, 0.6)
    T.truthy(fading > 0 and fading < 1, "dissipating over the last part")
    local _, visibility, stopped = Pulse.timeline(snapshot, 1500, 18, 1500, 1000, 0.6)
    T.eq(stopped, 0, "gone the moment the front stops: the range is never drawn")
    T.eq(visibility, 1, "the picture itself stays")
    local _, _, held = Pulse.timeline(snapshot, 2500, 18, 1500, 1000, 0.6)
    T.eq(held, 0, "no ring during the hold")
    local _, _, sharp = Pulse.timeline(snapshot, 1499, 18, 1500, 1000)
    T.eq(sharp, 1, "without ringFadeFrom the ring stays until the front stops")
    local _, _, none = Pulse.timeline(snapshot, 1500, 18, 1500, 1000)
    T.eq(none, 0, "and is gone when it stops")
end

-- Pulses newest first, at the default timing: 18 tiles/s, held 1.5 s, faded over 1.5 s, rings fading from 0.6.
local function layers(pulses, now, slack)
    return Pulse.layers(pulses, now, 18, 1500, 1500, 0.6, slack or 0)
end

function tests.a_new_pulse_sweeps_through_the_previous_picture()
    local previous = { time = 0, radius = 16, x = 0, y = 0 }   -- full at 889 ms
    local current = { time = 1000, radius = 16, x = 0, y = 0 } -- starts a second later
    local views = layers({ current, previous }, 1250)
    T.near(views[1].front, 4.5, 1e-9, "the new front is out 4.5 tiles")
    T.near(views[2].front, 16, 1e-9, "beyond it the previous picture keeps its range: no blank restart")
    T.eq(views[2].visibility, 1, "the previous picture still holds")
    T.eq(views[2].gone, false, "and shows")
    T.eq(views[1].visibility, 1, "the new one is fully visible")
    T.eq(views[1].ring, 1, "and its ring travels with its front")
    views = layers({ current, previous }, 2000)
    T.near(views[1].front, 16, 1e-9, "the new front has caught up")
    T.eq(views[2].gone, true, "the previous picture is replaced")
end

function tests.a_pulse_during_the_fade_neither_flashes_nor_pops()
    local previous = { time = 0, radius = 16, x = 0, y = 0 }    -- holds until 2389 ms, gone at 3889 ms
    local current = { time = 3500, radius = 16, x = 0, y = 0 }  -- the previous is at about 0.26 then
    local _, held = Pulse.timeline(previous, 3500, 18, 1500, 1500, 0.6)
    local start = layers({ current, previous }, 3500)
    T.near(start[2].visibility, held, 1e-9, "no flash: the picture stays as bright as it was")
    T.near(start[2].front, 16, 1e-9, "and as wide")
    local later = layers({ current, previous }, 4100) -- the previous alone would be gone
    T.near(later[2].front, 16, 1e-9, "no pop: the previous part is held until the new front passes it")
    T.near(later[2].visibility, held, 1e-9, "held, not faded out")
    T.eq(later[2].gone, false, "still shown")
    local done = layers({ current, previous }, 4500)
    T.eq(done[2].gone, true, "swept over")
    T.eq(done[1].visibility, 1, "the new picture, fully")
end

function tests.the_held_part_fades_with_the_new_picture()
    local previous = { time = 0, radius = 30, x = 0, y = 0 }
    local current = { time = 1000, radius = 8, x = 0, y = 0 } -- a smaller pulse never covers the old range
    local views = layers({ current, previous }, 1000 + 444 + 1500 + 750)
    T.near(views[1].visibility, 0.5, 1e-2, "the new picture half faded")
    T.truthy(views[2].visibility <= views[1].visibility, "the held part never outlives it")
end

function tests.the_previous_picture_stays_until_the_new_front_covers_it_from_where_the_player_moved()
    local previous = { time = 0, radius = 10, x = 0, y = 0 }
    local current = { time = 1000, radius = 10, x = 6, y = 8 } -- 10 tiles away
    local views = layers({ current, previous }, 1000 + 556)
    T.near(views[1].front, 10, 1e-2, "the new front is at its full range")
    T.near(views[2].front, 10, 1e-9, "the far side of the previous picture is 20 tiles away: still shown")
    T.truthy(views[2].visibility > 0 and not views[2].gone, "and visible")
end

function tests.a_faded_previous_picture_leaves_only_the_new_one()
    local previous = { time = 0, radius = 16, x = 0, y = 0 }
    local current = { time = 5000, radius = 16, x = 3, y = 4 }  -- the previous one faded out at about 3.9 s
    local views = layers({ current, previous }, 5250)
    T.eq(views[2].gone, true, "gone")
    T.near(views[1].front, 4.5, 1e-9, "only the new front")
    T.eq(#layers({}, 100), 0, "no pulse: nothing")
end

function tests.a_small_pulse_from_a_door_leaves_the_rest_of_the_picture_standing()
    local click = { time = 0, radius = 16, x = 0, y = 0, supersededAt = 1000 }
    local opened = { time = 1000, radius = 3, x = 5, y = 0.4, supersededAt = 1400 }
    local closed = { time = 1400, radius = 3, x = 5, y = 0.6 } -- closed from the other side of the door
    local views = layers({ closed, opened, click }, 1700, 0.5)
    T.eq(views[1].gone, false, "the newest shows inside its front")
    T.eq(views[2].gone, true, "the door's second sound covers its first, to within half a tile")
    T.eq(views[3].gone, false, "the click's picture stays beyond the doors' small fronts")
    T.eq(views[3].visibility, 1, "as bright as it was held")
    T.eq(layers({ closed, opened, click }, 1700)[2].gone, false, "without the slack a sliver of the first would stay")
end

function tests.an_older_picture_keeps_its_held_brightness_when_a_pulse_between_goes()
    local click = { time = 0, radius = 16, x = 0, y = 0, supersededAt = 3000 } -- fading by then
    local first = { time = 3000, radius = 3, x = 5, y = 0, supersededAt = 3200 }
    local second = { time = 3200, radius = 3, x = 5, y = 0 }
    local _, held = Pulse.timeline(click, 3000, 18, 1500, 1500, 0.6)
    local three = layers({ second, first, click }, 3400)
    T.eq(three[2].gone, true, "the first door pulse is covered")
    T.near(three[3].visibility, held, 1e-9, "the click held as it was when the first door pulse began")
    local two = layers({ second, click }, 3401)
    T.near(two[2].visibility, held, 1e-9, "and still so once the first is dropped")
end

function tests.the_player_sets_the_automatic_interval_unless_the_server_minimum_is_longer()
    local seconds, limited = Pulse.autoInterval(0.5, 0.5)
    T.eq(seconds, 0.5, "by default the player's choice counts, down to the spec's 0.5 s")
    T.eq(limited, false, "not limited")
    seconds, limited = Pulse.autoInterval(4, 0.5)
    T.eq(seconds, 4, "a slower choice is kept")
    seconds, limited = Pulse.autoInterval(0.5, 3)
    T.eq(seconds, 3, "a server minimum wins")
    T.eq(limited, true, "and the player is told")
end

return tests
