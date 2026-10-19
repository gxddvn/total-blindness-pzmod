local HeardFigures = require("TotalBlindness/HeardFigures")

local tests = {}

local HOLD, FADE = 3000, 1500

local function figure(x, y)
    return { kind = "figure", character = "zombie", x = x, y = y, z = 0, fx = 1, fy = 0, pose = "walk" }
end

local function collect(playerIndex, now)
    local seen = {}
    HeardFigures.forEach(playerIndex, now, HOLD, FADE, function(record, alpha, flash)
        seen[#seen + 1] = { record = record, alpha = alpha, flash = flash }
    end)
    return seen
end

function tests.a_character_heard_again_moves_and_stays_until_silence()
    local zombie = {}
    HeardFigures.hear(0, zombie, figure(1, 1), 0, 16)
    HeardFigures.hear(0, zombie, figure(2.5, 1), 1400, 16)
    local seen = collect(0, 1500)
    T.eq(#seen, 1, "one silhouette per character")
    T.eq(seen[1].record.figure.x, 2.5, "where it was heard last")
    T.eq(seen[1].alpha, 1, "fully shown")
    T.truthy(seen[1].flash > 0, "flashing: just heard")
    seen = collect(0, 1400 + HOLD)
    T.eq(seen[1].alpha, 1, "still there after the hold")
    T.eq(seen[1].flash, 0, "settled")
    seen = collect(0, 1400 + HOLD + FADE / 2)
    T.near(seen[1].alpha, 0.5, 1e-9, "half faded in the silence")
    T.eq(#collect(0, 1400 + HOLD + FADE), 0, "gone, and forgotten")
    T.eq(HeardFigures.count(0), 0, "nothing kept")
end

function tests.each_player_hears_their_own_and_the_oldest_goes_first()
    local a, b, c = {}, {}, {}
    HeardFigures.hear(1, a, figure(5, 5), 100, 2)
    HeardFigures.hear(1, b, figure(1, 1), 200, 2)
    HeardFigures.hear(1, c, figure(3, 3), 300, 2)
    T.eq(HeardFigures.count(1), 2, "two kept")
    T.eq(HeardFigures.heardSince(1, a, 0), false, "the one heard longest ago is forgotten")
    local seen = collect(1, 400)
    T.eq(seen[1].record.source, b, "back to front: the one further from the camera first")
    T.eq(seen[2].record.source, c, "then the nearer one")
    T.eq(#collect(2, 400), 0, "another player hears none of them")
    HeardFigures.clear(1)
    T.eq(HeardFigures.count(1), 0, "cleared")
end

function tests.a_pulse_taken_before_the_last_sound_is_older_news()
    local zombie = {}
    HeardFigures.hear(3, zombie, figure(0, 0), 1000, 16)
    T.truthy(HeardFigures.heardSince(3, zombie, 900), "heard after a pulse at 900 ms")
    T.truthy(not HeardFigures.heardSince(3, zombie, 1100), "not after one at 1100 ms")
    T.truthy(not HeardFigures.heardSince(3, {}, 0), "a character never heard")
    HeardFigures.clear(3)
end

return tests
