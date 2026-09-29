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

function tests.a_new_pulse_sweeps_through_the_previous_picture()
    local previous = { time = 0, radius = 16, x = 0, y = 0 }   -- full at 889 ms
    local current = { time = 1000, radius = 16, x = 0, y = 0 } -- starts a second later
    local view = Pulse.sweep(current, previous, 1250, 18, 1500, 1500, 0.6)
    T.near(view.currentFront, 4.5, 1e-9, "the new front is out 4.5 tiles")
    T.near(view.previousFront, 16, 1e-9, "beyond it the previous picture keeps its range: no blank restart")
    T.eq(view.previousVisibility, 1, "the previous picture still holds")
    T.eq(view.currentVisibility, 1, "the new one is fully visible")
    T.eq(view.currentRing, 1, "and its ring travels with its front")
    view = Pulse.sweep(current, previous, 2000, 18, 1500, 1500, 0.6)
    T.near(view.currentFront, 16, 1e-9, "the new front has caught up")
    T.eq(view.previousVisibility, 0, "the previous picture is replaced")
end

function tests.a_pulse_during_the_fade_neither_flashes_nor_pops()
    local previous = { time = 0, radius = 16, x = 0, y = 0 }    -- holds until 2389 ms, gone at 3889 ms
    local current = { time = 3500, radius = 16, x = 0, y = 0 }  -- the previous is at about 0.26 then
    local _, held = Pulse.timeline(previous, 3500, 18, 1500, 1500, 0.6)
    local start = Pulse.sweep(current, previous, 3500, 18, 1500, 1500, 0.6)
    T.near(start.previousVisibility, held, 1e-9, "no flash: the picture stays as bright as it was")
    T.near(start.previousFront, 16, 1e-9, "and as wide")
    local later = Pulse.sweep(current, previous, 4100, 18, 1500, 1500, 0.6) -- the previous alone would be gone
    T.near(later.previousFront, 16, 1e-9, "no pop: the previous part is held until the new front passes it")
    T.near(later.previousVisibility, held, 1e-9, "held, not faded out")
    local done = Pulse.sweep(current, previous, 4500, 18, 1500, 1500, 0.6)
    T.eq(done.previousVisibility, 0, "swept over")
    T.eq(done.currentVisibility, 1, "the new picture, fully")
end

function tests.the_held_part_fades_with_the_new_picture()
    local previous = { time = 0, radius = 30, x = 0, y = 0 }
    local current = { time = 1000, radius = 8, x = 0, y = 0 } -- a smaller pulse never covers the old range
    local view = Pulse.sweep(current, previous, 1000 + 444 + 1500 + 750, 18, 1500, 1500, 0.6)
    T.near(view.currentVisibility, 0.5, 1e-2, "the new picture half faded")
    T.truthy(view.previousVisibility <= view.currentVisibility, "the held part never outlives it")
end

function tests.the_previous_picture_stays_until_the_new_front_covers_it_from_where_the_player_moved()
    local previous = { time = 0, radius = 10, x = 0, y = 0 }
    local current = { time = 1000, radius = 10, x = 6, y = 8 } -- 10 tiles away
    local view = Pulse.sweep(current, previous, 1000 + 556, 18, 1500, 1500, 0.6)
    T.near(view.currentFront, 10, 1e-2, "the new front is at its full range")
    T.near(view.previousFront, 10, 1e-9, "the far side of the previous picture is 20 tiles away: still shown")
    T.truthy(view.previousVisibility > 0, "and visible")
end

function tests.a_faded_previous_picture_leaves_only_the_new_one()
    local previous = { time = 0, radius = 16, x = 0, y = 0 }
    local current = { time = 5000, radius = 16, x = 3, y = 4 }  -- the previous one faded out at about 3.9 s
    local view = Pulse.sweep(current, previous, 5250, 18, 1500, 1500, 0.6)
    T.eq(view.previousVisibility, 0, "gone")
    T.near(view.currentFront, 4.5, 1e-9, "only the new front")
    T.eq(view.originX, 3, "things are measured from the new pulse's origin")
    local nothing = Pulse.sweep(nil, nil, 100, 18, 1500, 1500, 0.6)
    T.eq(nothing.currentVisibility, 0, "no pulse: nothing")
    T.eq(nothing.previousVisibility, 0, "at all")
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
