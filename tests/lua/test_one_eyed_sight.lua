-- One-eyed sight (design D19, look B): the dark side's geometry (BlindSide), its picture and the zombies hidden in it
-- (OneEyedSight).
local Eyes = require("TotalBlindness/Eyes")
local BlindSide = require("TotalBlindness/BlindSide")
local OneEyedSight = require("TotalBlindness/OneEyedSight")
local LinePainter = require("TotalBlindness/LinePainter")

local tests = {}
local BORN = "totalblindness:totalblindness"

local function character(...)
    local traits = {}
    for i = 1, select("#", ...) do traits[select(i, ...)] = true end
    local player = { lookX = 1, lookY = 0, x = 100, y = 100 }
    function player:getUsername() return "dom" end
    function player:getPlayerNum() return 0 end
    function player:hasTrait(trait) return traits[trait] == true end
    function player:getCharacterTraits()
        return { add = function(_, trait) traits[trait] = true end, remove = function(_, trait) traits[trait] = nil end }
    end
    function player:getX() return self.x end
    function player:getY() return self.y end
    function player:getZ() return 0 end
    function player:isDead() return self.dead == true end
    function player:isAsleep() return self.asleep == true end
    function player:getLookDirectionX() return self.lookX end
    function player:getLookDirectionY() return self.lookY end
    return player
end

local function eyes(left, right)
    local saved = sendSyncPlayerFields
    sendSyncPlayerFields = function() end
    local player = character()
    Eyes.set(player, Eyes.LEFT, left)
    Eyes.set(player, Eyes.RIGHT, right)
    sendSyncPlayerFields = saved
    return player
end

-- A zombie at an offset from the player, already drawn at `alpha`.
local function zombie(dx, dy, alpha)
    local z = { alpha = alpha or 1 }
    function z:getX() return 100 + dx end
    function z:getY() return 100 + dy end
    function z:getAlpha(playerIndex)
        T.eq(playerIndex, 0)
        return self.alpha
    end
    function z:setAlphaAndTarget(playerIndex, value)
        T.eq(playerIndex, 0)
        self.alpha, self.set = value, true
    end
    return z
end

-- Runs fn with one player on a 1000 by 800 screen, the game's projection (64 by 32 pixels a tile, 96 a level) with the
-- player in the middle; what is drawn goes into the list handed to fn.
local function onScreen(player, zombies, fn)
    local names = { "getSpecificPlayer", "getCell", "getRenderer", "isoToScreenX", "isoToScreenY", "getPlayerScreenLeft",
        "getPlayerScreenTop", "getPlayerScreenWidth", "getPlayerScreenHeight" }
    local saved = {}
    for i = 1, #names do saved[i] = _G[names[i]] end
    local quads = {}
    getSpecificPlayer = function(index) return index == 0 and player or nil end
    getCell = function()
        return { getZombieList = function()
            return { size = function() return #zombies end, get = function(_, i) return zombies[i + 1] end }
        end }
    end
    getRenderer = function()
        return { renderPoly = function(_, first, ...)
            if type(first) == "table" then
                local v = { ... }
                quads[#quads + 1] = { fade = true, xs = { v[1], v[3], v[5], v[7] }, ys = { v[2], v[4], v[6], v[8] },
                    r = v[9], a = v[12], us = { v[13], v[15], v[17], v[19] } }
            else
                local v = { first, ... }
                quads[#quads + 1] = { xs = { v[1], v[3], v[5], v[7] }, ys = { v[2], v[4], v[6], v[8] }, r = v[9],
                    a = v[12] }
            end
        end }
    end
    isoToScreenX = function(_, x, y) return 500 + (x - y) * 32 - (player.x - player.y) * 32 end
    isoToScreenY = function(_, x, y, z) return 400 + (x + y - player.x - player.y) * 16 - z * 96 end
    getPlayerScreenLeft = function() return 0 end
    getPlayerScreenTop = function() return 0 end
    getPlayerScreenWidth = function() return 1000 end
    getPlayerScreenHeight = function() return 800 end
    OneEyedSight._reset()
    LinePainter._reset()
    local ok, err = pcall(fn, quads)
    for i = 1, #names do _G[names[i]] = saved[i] end
    OneEyedSight._reset()
    LinePainter._reset()
    if not ok then error(err, 0) end
end

function tests.only_one_eye_out_has_a_blind_side()
    T.eq(BlindSide.of(eyes(Eyes.HEALTHY, Eyes.HEALTHY)), nil)
    T.eq(BlindSide.of(eyes(Eyes.BLIND, Eyes.HEALTHY)), Eyes.LEFT)
    T.eq(BlindSide.of(eyes(Eyes.HEALTHY, Eyes.LOST)), Eyes.RIGHT)
    T.eq(BlindSide.of(eyes(Eyes.BLIND, Eyes.LOST)), nil, "total blindness instead")
    T.eq(BlindSide.of(character(BORN)), nil, "the starting trait")
end

function tests.ahead_is_seen_and_the_side_and_behind_are_dark()
    T.eq(BlindSide.darknessAt(0), 0, "straight ahead")
    T.eq(BlindSide.darknessAt(BlindSide.FRONT_CLEAR), 0)
    T.eq(BlindSide.darknessAt(BlindSide.FRONT_DARK), 1)
    T.eq(BlindSide.darknessAt(90), 1, "beside")
    T.eq(BlindSide.darknessAt(160), 1, "behind the shoulder")
    T.eq(BlindSide.darknessAt(180), 0, "the edge right behind")
    local last = 0
    for angle = 0, 90 do
        T.truthy(BlindSide.darknessAt(angle) >= last, "grows from ahead to beside")
        last = BlindSide.darknessAt(angle)
    end
end

-- On the screen x runs right and down, y left and down: looking along x, the left hand points up the screen, to -y.
function tests.each_eye_darkens_its_own_side_wherever_they_look()
    T.eq(BlindSide.darkness(Eyes.LEFT, 1, 0, 0, -5), 1, "left of a look along x")
    T.eq(BlindSide.darkness(Eyes.LEFT, 1, 0, 0, 5), 0, "its right")
    T.eq(BlindSide.darkness(Eyes.RIGHT, 1, 0, 0, 5), 1)
    T.eq(BlindSide.darkness(Eyes.RIGHT, 1, 0, 0, -5), 0)
    T.eq(BlindSide.darkness(Eyes.LEFT, 0, 1, 5, 0), 1, "left of a look along y")
    T.eq(BlindSide.darkness(Eyes.LEFT, 1, 0, 5, 0), 0, "ahead")
    T.eq(BlindSide.darkness(Eyes.LEFT, 1, 0, 0, -1), 0, "an arm's length away is noticed")
    T.eq(BlindSide.darkness(Eyes.LEFT, 1, 0, 0, 0), 0, "on the same spot")
end

function tests.the_picture_and_the_zombies_use_the_same_side()
    local sides = { Eyes.LEFT, Eyes.RIGHT }
    for s = 1, 2 do
        for angle = 5, 175, 10 do
            local x, y = BlindSide.direction(sides[s], 0.6, -0.8, angle)
            T.near(x * x + y * y, 1, 1e-6, "a unit vector")
            T.near(BlindSide.darkness(sides[s], 0.6, -0.8, x * 6, y * 6), BlindSide.darknessAt(angle), 1e-3)
        end
    end
end

function tests.two_seeing_eyes_and_none_draw_nothing_and_hide_nobody()
    for _, player in pairs({ eyes(Eyes.HEALTHY, Eyes.HEALTHY), eyes(Eyes.LOST, Eyes.BLIND), character(BORN) }) do
        local beside = zombie(0, -5)
        onScreen(player, { beside }, function(quads)
            OneEyedSight.update(player)
            OneEyedSight.render()
            OneEyedSight.onTick()
            T.eq(#quads, 0)
            T.eq(beside.set, nil)
        end)
    end
end

local function inside(quad, x, y)
    local sign
    for i = 1, 4 do
        local j = i % 4 + 1
        local cross = (quad.xs[j] - quad.xs[i]) * (y - quad.ys[i]) - (quad.ys[j] - quad.ys[i]) * (x - quad.xs[i])
        if cross ~= 0 then
            if sign ~= nil and (cross > 0) ~= sign then return false end
            sign = cross > 0
        end
    end
    return true
end

local function darkAt(quads, x, y)
    local most = 0
    for i = 1, #quads do
        if inside(quads[i], x, y) then most = math.max(most, quads[i].a) end
    end
    return most
end

function tests.the_dark_covers_the_blind_side_only_and_never_the_character()
    local player = eyes(Eyes.LOST, Eyes.HEALTHY)
    onScreen(player, {}, function(quads)
        OneEyedSight.update(player) -- looks along x: to the right and down on the screen; the left is up and right
        OneEyedSight.render()
        T.truthy(#quads > 0 and #quads < 200, "within the budget: " .. #quads)
        for i = 1, #quads do T.eq(quads[i].r, 0, "black") end
        T.truthy(darkAt(quads, 900, 210) > 0.9, "the left side, far")
        T.truthy(darkAt(quads, 660, 320) > 0.9, "the left side, near")
        T.truthy(darkAt(quads, 505, 10) > 0.9, "behind the left shoulder, at the top edge")
        T.eq(darkAt(quads, 900, 600), 0, "ahead")
        T.eq(darkAt(quads, 300, 500), 0, "the right side")
        for y = 340, 400, 10 do
            T.eq(darkAt(quads, 500, y), 0, "the character's body at " .. y)
        end
        for i = 1, #quads do
            if quads[i].fade then
                T.truthy(quads[i].us[1] < 0.1 and quads[i].us[2] > 0.9, "fades from the body outwards")
                T.truthy(quads[i].us[4] < 0.1 and quads[i].us[3] > 0.9)
            end
        end
    end)
end

function tests.zombies_on_the_dark_side_are_gone_and_the_others_are_the_games()
    local player = eyes(Eyes.LOST, Eyes.HEALTHY)
    local beside, ahead, other, close, faded, far =
        zombie(0, -5), zombie(5, 0), zombie(0, 5), zombie(0, -1), zombie(0, -6, 0), zombie(0, -80)
    onScreen(player, { beside, ahead, other, close, faded, far }, function()
        OneEyedSight.update(player)
        OneEyedSight.onTick()
        T.eq(beside.alpha, 0, "on the blind side")
        T.eq(ahead.set, nil, "ahead")
        T.eq(other.set, nil, "the seeing side")
        T.eq(close.set, nil, "at arm's length")
        T.eq(faded.set, nil, "one the game already hides stays the game's")
        T.eq(far.set, nil, "off the screen")
        beside.alpha, beside.set = 1, nil
        player.lookX, player.lookY = 0, -1
        OneEyedSight.onTick()
        T.eq(beside.set, nil, "seen once they turn to it")
    end)
end

function tests.the_eye_cured_or_the_character_dead_ends_it()
    local player = eyes(Eyes.BLIND, Eyes.HEALTHY)
    local beside = zombie(0, -5)
    onScreen(player, { beside }, function(quads)
        OneEyedSight.update(player)
        player.dead = true
        OneEyedSight.update(player)
        OneEyedSight.render()
        OneEyedSight.onTick()
        T.eq(#quads, 0, "dead")
        T.eq(beside.set, nil)
        player.dead = nil
        OneEyedSight.update(player)
        OneEyedSight.reset(0)
        OneEyedSight.render()
        T.eq(#quads, 0, "a new character starts clean")
    end)
end

function tests.a_failing_draw_gives_the_whole_picture_back_once()
    local player = eyes(Eyes.BLIND, Eyes.HEALTHY)
    local beside = zombie(0, -5)
    onScreen(player, { beside }, function()
        getRenderer = function() return { renderPoly = function() error("no such call") end } end
        OneEyedSight.update(player)
        local before = #LOG_LINES
        OneEyedSight.render()
        OneEyedSight.render()
        T.eq(#LOG_LINES - before, 1, "logged once")
        T.eq(LinePainter.drawFailed(), false, "no other overlay takes it for its own")
        OneEyedSight.onTick()
        T.eq(beside.set, nil, "no zombie missing without the dark")
    end)
end

function tests.without_the_look_direction_the_body_is_used()
    local player = eyes(Eyes.BLIND, Eyes.HEALTHY)
    player.getLookDirectionX = nil
    function player:getForwardDirection()
        return { getX = function() return 1 end, getY = function() return 0 end }
    end
    local beside = zombie(0, -5)
    onScreen(player, { beside }, function()
        OneEyedSight.update(player)
        OneEyedSight.onTick()
        T.eq(beside.alpha, 0)
    end)
end

return tests
