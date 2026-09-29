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

function tests.a_pulse_settles_after_growing_and_holding()
    T.near(Pulse.settleMs(16, 18, 1500), 16 / 18 * 1000 + 1500, 1e-9, "grow + hold")
    T.truthy(Pulse.settleMs(16, 18, 1500) > 2000, "an automatic pulse every 0.5 s could never finish a picture")
end

return tests
