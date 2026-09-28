local EchoEvent = require("TotalBlindness/EchoEvent")
local EchoStore = require("TotalBlindness/EchoStore")

local tests = {}

local function sound(time, duration)
    return EchoEvent.new(EchoEvent.SOUND, 0, 0, 0, time, { duration = duration })
end

function tests.event_expires_after_duration_or_lifetime()
    T.eq(sound(1000, 500).expires, 1500, "sound expiry")
    local click = EchoEvent.new(EchoEvent.CLICK, 0, 0, 0, 1000, { duration = 500, lifetime = 2000 })
    T.eq(click.expires, 3000, "click expiry uses lifetime")
end

function tests.fade_is_zero_outside_the_window_and_decreasing_inside()
    T.eq(EchoEvent.fade(100, 1000, 50, 1), 0, "before reveal")
    T.eq(EchoEvent.fade(100, 1000, 1100, 1), 0, "after fade")
    T.near(EchoEvent.fade(100, 1000, 100, 1), 1, 1e-9, "at reveal")
    T.near(EchoEvent.fade(100, 1000, 600, 1), 0.5, 1e-9, "half way, linear")
    T.near(EchoEvent.fade(100, 1000, 600, 2), 0.25, 1e-9, "half way, power 2")
end

function tests.capacity_drops_the_oldest_of_the_same_kind_only()
    EchoStore.clear(0)
    local click = EchoEvent.new(EchoEvent.CLICK, 0, 0, 0, 0, { lifetime = 99999 })
    EchoStore.add(0, click, 2)
    for i = 1, 5 do
        EchoStore.add(0, sound(i, 99999), 3)
    end
    T.eq(EchoStore.count(0), 4, "1 click + 3 sounds")
    local sawClick, oldestSound = false, math.pow(10, 9)
    EchoStore.forEach(0, function(event)
        if event.kind == EchoEvent.CLICK then sawClick = true else oldestSound = math.min(oldestSound, event.time) end
    end)
    T.truthy(sawClick, "click survives a burst of sounds")
    T.eq(oldestSound, 3, "sounds 1 and 2 were dropped")
end

function tests.prune_removes_expired_and_keeps_order()
    EchoStore.clear(1)
    EchoStore.add(1, sound(0, 100), 10)
    EchoStore.add(1, sound(10, 1000), 10)
    EchoStore.add(1, sound(20, 50), 10)
    EchoStore.prune(1, 200)
    local times = {}
    EchoStore.forEach(1, function(event) times[#times + 1] = event.time end)
    T.eq(#times, 1, "one left")
    T.eq(times[1], 10, "the long one")
end

function tests.clicks_come_first_and_newest_first()
    EchoStore.clear(3)
    EchoStore.add(3, sound(1, 9999), 10)
    EchoStore.add(3, EchoEvent.new(EchoEvent.CLICK, 0, 0, 0, 2, { lifetime = 9999 }), 10)
    EchoStore.add(3, EchoEvent.new(EchoEvent.CLICK, 0, 0, 0, 5, { lifetime = 9999 }), 10)
    local order = {}
    EchoStore.forEach(3, function(event) order[#order + 1] = event.kind .. event.time end)
    T.eq(table.concat(order, " "), "click5 click2 sound1", "order")
end

function tests.players_are_separate()
    EchoStore.clear(0)
    EchoStore.clear(2)
    EchoStore.add(2, sound(0, 100), 10)
    T.eq(EchoStore.count(0), 0, "player 0 untouched")
    T.eq(EchoStore.count(2), 1, "player 2 has it")
end

return tests
