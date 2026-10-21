---Echoes of zombies reeling back, going down and landing (design D15). «коли зомбі падає чи починає відходити від удару
---... по логіці він має пустити ехо від себе, оскільки рухається та видає якийсь звук та рухи» (the owner, 2026-10-21).
---A zombie the player hears that is flung back by a blow or a shove, or knocked off its feet, sends a pulse of its own
---from where it is, which catches it in that pose (EcholocationScan.reaction); when it hits the floor, another catches
---it lying. A flinch sends none, nor does getting up. A zombie the blow killed is caught as it falls and as it lands,
---before the game turns it into a body.
---The engine raises no event when a zombie's state changes, so the zombies the player hears (Hearing's zombie range,
---on their floor) are checked a few times a second; one pulse per check, the nearest, so a crowd shoved at once does
---not drown the picture: the others wait for their turn (a second at most), and one that lands meanwhile sends its
---thud instead.
local Config = require("TotalBlindness/Config")
local Log = require("TotalBlindness/Log")
local BlindnessManager = require("TotalBlindness/BlindnessManager")
local EcholocationScan = require("TotalBlindness/EcholocationScan")
local EchoShapes = require("TotalBlindness/EchoShapes")
local EchoPulse = require("TotalBlindness/EchoPulse")
local Projection = require("TotalBlindness/Projection")

local ZombieReactions = {}

-- What a zombie is doing, as far as its echoes go, and the pulses it sends (EchoPulse kinds).
ZombieReactions.REEL = "reel"         -- reeling back
ZombieReactions.FALL = "fall"         -- going down
ZombieReactions.DOWN = "down"         -- on the floor
ZombieReactions.STANDING = "standing" -- none of these
ZombieReactions.LAND = "land"         -- the pulse of hitting the floor

local lastCheck = {} -- playerIndex -> ms
local states = {}    -- playerIndex -> zombie -> its state at the last check
local pending = {}   -- playerIndex -> zombie -> { event, at }: a pulse waiting for its turn
local failed = false

---Pure: the pulse a zombie's change from `before` to `now` sends (REEL, FALL or LAND), or nil. States are REEL, FALL,
---DOWN, STANDING, or nil when it was not checked before (it just came within hearing). Reeling back or going down sends
---one as it starts; reaching the floor, one from reeling, going down, or standing (a fall quicker than a check). One
---found lying, or getting up, sends none.
function ZombieReactions.event(before, now)
    if now == before then
        return nil
    elseif now == ZombieReactions.DOWN then
        if before == ZombieReactions.REEL or before == ZombieReactions.FALL or before == ZombieReactions.STANDING then
            return ZombieReactions.LAND
        end
        return nil
    elseif now == ZombieReactions.REEL or now == ZombieReactions.FALL then
        return now
    end
    return nil
end

---Pure: how far the pulse of `event` goes (Config.zombieReactions).
function ZombieReactions.radiusFor(event, settings)
    return event == ZombieReactions.LAND and settings.landRadius or settings.reelRadius
end

local function stateOf(zombie)
    if zombie:isOnFloor() then
        return ZombieReactions.DOWN
    end
    local reaction = EcholocationScan.reaction(zombie)
    if reaction == EchoShapes.STAGGER then
        return ZombieReactions.REEL
    elseif reaction == EchoShapes.FALL then
        return ZombieReactions.FALL
    end
    return ZombieReactions.STANDING
end

-- Every zombie the player hears: its state now, and the pulse its change sends, which waits its turn (a newer one of
-- the same zombie takes its place: a thud after reeling). The nearest waiting sends; one waiting longer than
-- Config.zombieReactions.waitMs, or gone out of hearing, is dropped. The dead are checked too: one the blow killed
-- falls and lands as a zombie before it becomes a body.
local function check(player, playerIndex, now)
    local px, py = player:getX(), player:getY()
    local floor = Projection.floorOf(player:getZ())
    local range = Config.hearing.zombieRange * BlindnessManager.hearingMultiplier(player)
    local waitMs = Config.zombieReactions.waitMs
    local before, waiting = states[playerIndex] or {}, pending[playerIndex] or {}
    local current, still = {}, {}
    local nearest, nearestDistance = nil, 0
    local objects = getCell():getObjectListForLua() -- the cell list vanilla Lua uses (DebugContextMenu.lua:601)
    for i = 0, objects:size() - 1 do
        local zombie = objects:get(i)
        if instanceof(zombie, "IsoZombie") and Projection.floorOf(zombie:getZ()) == floor then
            local dx, dy = zombie:getX() - px, zombie:getY() - py
            local distance = dx * dx + dy * dy
            if distance <= range * range then
                local state = stateOf(zombie)
                current[zombie] = state
                local event = ZombieReactions.event(before[zombie], state)
                local wait = waiting[zombie]
                if event ~= nil then
                    wait = { event = event, at = now }
                end
                if wait ~= nil and now - wait.at <= waitMs then
                    still[zombie] = wait
                    if nearest == nil or distance < nearestDistance then
                        nearest, nearestDistance = zombie, distance
                    end
                end
            end
        end
    end
    states[playerIndex], pending[playerIndex] = current, still
    if nearest ~= nil then
        local event = still[nearest].event
        still[nearest] = nil
        EchoPulse.send(player, ZombieReactions.radiusFor(event, Config.zombieReactions), true, event,
            nearest:getX(), nearest:getY(), nearest:getZ(), nearest)
    end
end

---OnPlayerUpdate: checks the zombies around a blind player every Config.zombieReactions.pollMs. A failure is logged
---once and switches these echoes off.
---@param player IsoPlayer
function ZombieReactions.update(player)
    if failed then
        return
    end
    local playerIndex = player:getPlayerNum()
    local now = getTimestampMs()
    if lastCheck[playerIndex] ~= nil and now - lastCheck[playerIndex] < Config.zombieReactions.pollMs then
        return
    end
    lastCheck[playerIndex] = now
    if player:isDead() or not BlindnessManager.isActive(player) then
        states[playerIndex], pending[playerIndex] = nil, nil
        return
    end
    local ok, err = pcall(check, player, playerIndex, now)
    if not ok then
        failed = true
        Log.error("echoes of zombies reeling and falling failed and are switched off: " .. tostring(err))
    end
end

---@param playerIndex integer
function ZombieReactions.reset(playerIndex)
    lastCheck[playerIndex], states[playerIndex], pending[playerIndex] = nil, nil, nil
end

return ZombieReactions
