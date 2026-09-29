local ReadAloud = require("TotalBlindness/ReadAloud")

local tests = {}

local function near()
    return { dist = 2, sameFloor = true, sameRoom = true, moving = false, reading = false, asleep = false,
        deaf = false, dead = false }
end

function tests.a_listener_must_really_be_there()
    T.truthy(ReadAloud.canListen(near(), 3), "close, still, same room")
    local cases = { dist = 4, sameFloor = false, sameRoom = false, moving = true, reading = true, asleep = true,
        deaf = true, dead = true }
    for field, value in pairs(cases) do
        local info = near()
        info[field] = value
        T.eq(ReadAloud.canListen(info, 3), false, field)
    end
end

function tests.books_teach_listeners_by_vanillas_level_rules()
    T.truthy(ReadAloud.canLearn(0, 1, 2), "level 0 learns from volume 1")
    T.eq(ReadAloud.canLearn(0, 3, 4), false, "volume 2 is too hard at level 0")
    T.eq(ReadAloud.canLearn(2, 1, 2), false, "volume 1 is too simple at level 2")
    T.truthy(ReadAloud.canLearn(2, 3, 4), "level 2 learns from volume 2")
end

function tests.listeners_get_the_pages_they_heard_and_the_multiplier_for_them()
    local pages, multiplier = ReadAloud.progress(0, 110, 220, 3)
    T.eq(pages, 110, "half the book")
    T.near(multiplier, 1.5, 1e-9, "half of the maximum multiplier")
    pages, multiplier = ReadAloud.progress(200, 50, 220, 3)
    T.eq(pages, 220, "capped at the book")
    T.near(multiplier, 3, 1e-9, "the full multiplier")
    pages, multiplier = ReadAloud.progress(0, 15, 220, 3)
    T.eq(multiplier, 0, "under 10 % gives nothing yet, like reading")
end

function tests.the_same_pages_twice_teach_nothing_new()
    local pages = ReadAloud.progress(100, 100, 220, 3, 100)
    T.eq(pages, 100, "a second reader going over pages 0-100 adds nothing")
    pages = ReadAloud.progress(100, 20, 220, 3, 120)
    T.eq(pages, 120, "pages past what was heard before do count")
    pages = ReadAloud.progress(150, 10, 220, 3, 60)
    T.eq(pages, 150, "never less than already heard")
end

return tests
