local Config = require("TotalBlindness/Config")
local BlindnessManager = require("TotalBlindness/BlindnessManager")
local GeometryScanner = require("TotalBlindness/GeometryScanner")
local EchoPulse = require("TotalBlindness/EchoPulse")
local EcholocationScan = require("TotalBlindness/EcholocationScan")
local ZombieReactions = require("TotalBlindness/ZombieReactions")

local tests = {}

local R = ZombieReactions

-- «коли зомбі падає чи починає відходити від удару, його анімація не змінюється, хоча по логіці він має пустити ехо від
-- себе, оскільки рухаеться та видає якийсь звук та рухи» (the owner, 2026-10-21, design D15).
function tests.reeling_back_or_going_down_sends_a_pulse_as_it_starts()
    T.eq(R.event(nil, R.REEL), R.REEL, "flung back")
    T.eq(R.event(nil, R.FALL), R.FALL, "knocked off its feet")
    T.eq(R.event(R.REEL, R.FALL), R.FALL, "reeling, then going down")
    T.eq(R.event(R.REEL, R.REEL), nil, "still reeling: nothing new")
    T.eq(R.event(R.REEL, nil), nil, "back on its feet: nothing")
end

function tests.hitting_the_floor_sends_one_from_reeling_going_down_or_standing()
    T.eq(R.event(R.REEL, R.DOWN), R.LAND, "reeled and fell")
    T.eq(R.event(R.FALL, R.DOWN), R.LAND, "went down")
    T.eq(R.event(R.STANDING, R.DOWN), R.LAND, "a fall quicker than a check")
    T.eq(R.event(nil, R.DOWN), nil, "found lying already: no thud")
    T.eq(R.event(R.DOWN, R.DOWN), nil, "lying still")
    T.eq(R.event(R.DOWN, R.STANDING), nil, "getting up")
    T.eq(R.event(nil, R.STANDING), nil, "just came within hearing")
end

function tests.a_thud_reaches_further_than_reeling()
    local settings = Config.zombieReactions
    T.eq(R.radiusFor(R.REEL, settings), 2, "reeling back: 2 tiles")
    T.eq(R.radiusFor(R.FALL, settings), 2, "going down: 2 tiles")
    T.eq(R.radiusFor(R.LAND, settings), 3, "hitting the floor: 3 tiles")
end

-- A world of zombies around the player at (10.5, 10.5): pulses are recorded instead of sent, the engine's states are
-- tables handed out by the exposed classes' instance(), as Lua gets them. restore() puts the real ones back.
local STAGGER, FALLDOWN, IDLE = { "StaggerBackState" }, { "ZombieFallDownState" }, { "ZombieIdleState" }
local real = { send = EchoPulse.send, isActive = BlindnessManager.isActive, hearing = BlindnessManager.hearingMultiplier,
    getTimestampMs = getTimestampMs, instanceof = instanceof, getCell = getCell, stagger = StaggerBackState,
    fall = ZombieFallDownState, scan = GeometryScanner.scan }
local sent, clock, zombies

local function stub()
    sent, clock, zombies = {}, 0, {}
    EchoPulse.send = function(_, radius, automatic, kind, x, y, z, source)
        sent[#sent + 1] = { radius = radius, automatic = automatic, kind = kind, x = x, y = y, z = z, source = source }
    end
    BlindnessManager.isActive = function() return true end
    BlindnessManager.hearingMultiplier = function() return 1 end
    getTimestampMs = function() return clock end
    instanceof = function(object, class)
        return type(object) == "table" and object.classes ~= nil and object.classes[class] == true
    end
    getCell = function()
        return { getObjectListForLua = function()
            return { size = function() return #zombies end, get = function(_, i) return zombies[i + 1] end }
        end }
    end
    StaggerBackState = { instance = function() return STAGGER end }
    ZombieFallDownState = { instance = function() return FALLDOWN end }
    EcholocationScan._resetFailures()
    ZombieReactions.reset(0)
end

local function restore()
    EchoPulse.send, BlindnessManager.isActive, BlindnessManager.hearingMultiplier = real.send, real.isActive, real.hearing
    getTimestampMs, instanceof, getCell = real.getTimestampMs, real.instanceof, real.getCell
    StaggerBackState, ZombieFallDownState, GeometryScanner.scan = real.stagger, real.fall, real.scan
    EcholocationScan._resetFailures()
    ZombieReactions.reset(0)
end

local function inWorld(fn)
    stub()
    local ok, err = pcall(fn)
    restore()
    if not ok then
        error(err, 0)
    end
end

local function zombie(x, y, z)
    local zb = { classes = { IsoZombie = true }, x = x, y = y, z = z or 0, state = IDLE, floor = false, dead = false }
    function zb:getX() return self.x end
    function zb:getY() return self.y end
    function zb:getZ() return self.z end
    function zb:getDir() return { dx = function() return -1 end, dy = function() return 0 end } end
    function zb:getCurrentState() return self.state end
    function zb:isOnFloor() return self.floor end
    function zb:isFallOnFront() return false end
    function zb:isCrawling() return false end
    function zb:isAttacking() return false end
    function zb:isDead() return self.dead end
    zombies[#zombies + 1] = zb
    return zb
end

local PLAYER = {}
function PLAYER:getPlayerNum() return 0 end
function PLAYER:getX() return 10.5 end
function PLAYER:getY() return 10.5 end
function PLAYER:getZ() return 0 end
function PLAYER:isDead() return false end
function PLAYER:getVehicle() return nil end

-- The next check, a poll later.
local function check()
    clock = clock + Config.zombieReactions.pollMs
    ZombieReactions.update(PLAYER)
end

function tests.a_zombie_flung_back_echoes_from_itself_and_again_as_it_lands()
    inWorld(function()
        local z = zombie(12.5, 10.5)
        check()
        T.eq(#sent, 0, "walking: nothing")
        z.state = STAGGER
        check()
        T.eq(#sent, 1, "flung back: a pulse")
        T.eq(sent[1].kind, R.REEL, "of reeling")
        T.eq(sent[1].radius, 2, "2 tiles")
        T.eq(sent[1].x, 12.5, "from the zombie")
        T.eq(sent[1].source, z, "catching it whatever the scan finds")
        T.truthy(sent[1].automatic, "memory learns from it as from an automatic pulse")
        check()
        T.eq(#sent, 1, "still reeling: no more")
        z.floor, z.x = true, 13.6
        check()
        T.eq(#sent, 2, "it hit the floor")
        T.eq(sent[2].kind, R.LAND, "a thud")
        T.eq(sent[2].radius, 3, "3 tiles")
        T.eq(sent[2].x, 13.6, "from where it landed")
        z.floor, z.state = false, IDLE
        check()
        T.eq(#sent, 2, "getting up sends nothing")
    end)
end

function tests.a_zombie_knocked_down_or_killed_echoes_as_it_goes_down_and_lands()
    inWorld(function()
        local z = zombie(11.5, 11.5)
        check()
        z.state, z.dead = FALLDOWN, true
        check()
        T.eq(#sent, 1, "the blow killed it: it still goes down as a zombie")
        T.eq(sent[1].kind, R.FALL, "going down")
        z.floor = true
        check()
        T.eq(#sent, 2, "and lands")
        T.eq(sent[2].kind, R.LAND, "with a thud")
    end)
end

function tests.a_crowd_shoved_at_once_echoes_nearest_first_then_the_others()
    inWorld(function()
        local far, near = zombie(14.5, 10.5), zombie(11.5, 10.5)
        check()
        far.state, near.state = STAGGER, STAGGER
        check()
        T.eq(#sent, 1, "one pulse per check")
        T.eq(sent[1].source, near, "the nearest first")
        check()
        T.eq(#sent, 2, "the other's turn comes at the next check")
        T.eq(sent[2].source, far, "it is still news")
        check()
        T.eq(#sent, 2, "and that is all")
    end)
end

function tests.a_fall_quicker_than_a_check_still_thuds()
    inWorld(function()
        local z = zombie(12.5, 10.5)
        check()
        z.floor = true
        check()
        T.eq(#sent, 1, "standing at one check, on the floor at the next")
        T.eq(sent[1].kind, R.LAND, "a thud")
    end)
end

function tests.one_waiting_its_turn_that_lands_meanwhile_sends_its_thud_instead()
    inWorld(function()
        local far, near = zombie(14.5, 10.5), zombie(11.5, 10.5)
        check()
        far.state, near.state = STAGGER, STAGGER
        check()
        T.eq(sent[1].source, near, "the nearer reels first")
        far.floor = true
        check()
        T.eq(#sent, 2, "the farther one's turn")
        T.eq(sent[2].source, far, "it")
        T.eq(sent[2].kind, R.LAND, "it fell meanwhile: its thud")
    end)
end

function tests.a_pulse_waits_its_turn_a_second_at_most()
    inWorld(function()
        local crowd = {}
        for i = 1, 15 do
            crowd[i] = zombie(11 + i * 0.4, 10.5)
        end
        check()
        for i = 1, 15 do
            crowd[i].state = STAGGER
        end
        for _ = 1, 20 do
            check()
        end
        T.eq(#sent, 1 + Config.zombieReactions.waitMs / Config.zombieReactions.pollMs,
            "one a check, the nearest first, while they are news")
        T.eq(sent[1].source, crowd[1], "the nearest")
    end)
end

function tests.zombies_out_of_hearing_or_on_another_floor_send_nothing()
    inWorld(function()
        local far = zombie(10.5 + Config.hearing.zombieRange + 1, 10.5)
        local above = zombie(11.5, 10.5, 1)
        check()
        far.state, above.state = STAGGER, FALLDOWN
        check()
        T.eq(#sent, 0, "too far to hear, or upstairs")
    end)
end

function tests.a_zombie_found_lying_sends_nothing_one_found_reeling_does()
    inWorld(function()
        local lying = zombie(11.5, 10.5)
        lying.floor = true
        local reeling = zombie(12.5, 10.5)
        reeling.state = STAGGER
        check()
        T.eq(#sent, 1, "only the one reeling")
        T.eq(sent[1].source, reeling, "is news")
    end)
end

function tests.a_reeling_or_falling_zombie_is_drawn_so()
    inWorld(function()
        local z = zombie(12.5, 10.5)
        local function pose()
            return EcholocationScan.character(z, GeometryScanner.ZOMBIE, z.x, z.y, z.z, 2).pose
        end
        T.eq(pose(), "walk", "walking")
        z.state = STAGGER
        T.eq(pose(), "stagger", "flung back")
        z.state = FALLDOWN
        T.eq(pose(), "fall", "going down")
        z.floor = true
        T.eq(pose(), "lieback", "on the floor it lies, whatever its state")
    end)
end

function tests.an_unreadable_state_leaves_poses_as_they_were_and_says_so_once()
    inWorld(function()
        local z = zombie(12.5, 10.5)
        function z:getCurrentState() error("no such method") end
        local before = #LOG_LINES
        local pose = EcholocationScan.character(z, GeometryScanner.ZOMBIE, z.x, z.y, z.z, 2).pose
        T.eq(pose, "walk", "drawn as before")
        EcholocationScan.character(z, GeometryScanner.ZOMBIE, z.x, z.y, z.z, 2)
        T.eq(#LOG_LINES - before, 1, "one warning")
        T.eq(EcholocationScan.reaction(z), nil, "and no reactions from then on")
    end)
end

function tests.the_pulse_of_a_zombie_killed_as_it_falls_still_catches_it()
    inWorld(function()
        GeometryScanner.scan = function() return {}, 0, {} end -- the scan leaves the dead out
        local z = zombie(12.5, 10.5)
        z.state, z.dead = FALLDOWN, true
        local snapshot = EcholocationScan.capture(PLAYER, 2, 0, true, z.x, z.y, z.z, z)
        T.eq(#snapshot.entities, 1, "the zombie that made the sound")
        T.eq(snapshot.entities[1].object, z, "is caught")
        T.eq(snapshot.entities[1].pose, "fall", "going down")
        T.truthy(snapshot.objects[z], "and counted as caught")
    end)
end

return tests
