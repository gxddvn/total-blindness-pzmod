---Shows the blind player's own body over the darkness (design D4: your own body is the only thing you see; design D9:
---in the echo's own language). It is a white silhouette with rows, as echolocation draws people (EchoPainter), standing
---where the character stands and facing as they face. Its legs and arms swing with the distance the character covers,
---so the feet never slide: a walk, a longer and leaning stride when running; it stands when they stop (or push against
---a wall) and sits when they sit. Nothing of the game's own model shows: the world, the character in it, is black (ScanShader). Drawn in
---OnPreUIDraw after everything perceived, so it is never hidden, and before the UI.
local Config = require("TotalBlindness/Config")
local Log = require("TotalBlindness/Log")
local Darkness = require("TotalBlindness/Darkness")
local Projection = require("TotalBlindness/Projection")
local LinePainter = require("TotalBlindness/LinePainter")
local EchoShapes = require("TotalBlindness/EchoShapes")
local EchoPainter = require("TotalBlindness/EchoPainter")

local PlayerAvatar = {}

local DRAWS = 300     -- lines and quads per silhouette: a figure takes about 50
local TELEPORT = 2    -- tiles in one frame: a jump (a new position, not a step), so the stride does not race
local STILL = 0.05    -- below this much swing the silhouette stands
local MOVING_MS = 200 -- walking while the character moved this recently: frames between the game's updates move it
                      -- nothing, and pushing against a wall (still "moving" to the game) is standing
local TWO_PI = 2 * math.pi

---playerIndex -> { player, x, y, time, movedAt, phase, motion, shape, skeleton, projection }
local walkers = {}
local failed = false
local postureFailed = false

local function seated(player)
    return player:getVehicle() ~= nil or player:isSitOnGround() or player:isSittingOnFurniture()
end

local function walkerFor(playerIndex, player, now)
    local walker = walkers[playerIndex]
    if walker == nil or walker.player ~= player then
        walker = { player = player, x = player:getX(), y = player:getY(), time = now, movedAt = -MOVING_MS,
            phase = 0, motion = 0,
            shape = { kind = EchoShapes.FIGURE, character = EchoShapes.PERSON, pose = EchoShapes.STAND, fx = 0, fy = 1 },
            skeleton = EchoPainter.newSkeleton(), projection = {} }
        walkers[playerIndex] = walker
    end
    return walker
end

---Pure: the walk cycle after moving `moved` tiles in `dt` ms: the phase goes on with the distance (a full turn every
---stride), and the swing eases towards full while moving and towards none while not.
---@return number phase, number motion
function PlayerAvatar.step(phase, motion, moved, dt, moving, stride, easeMs)
    phase = (phase + moved / stride * TWO_PI) % TWO_PI
    local share = math.min(1, dt / math.max(easeMs, 1))
    motion = motion + ((moving and 1 or 0) - motion) * share
    return phase, motion
end

---Sets the silhouette's facing and pose for this frame and moves its walk cycle on.
local function pose(walker, player, now)
    local settings = Config.silhouette
    local x, y = player:getX(), player:getY()
    local dx, dy = x - walker.x, y - walker.y
    local moved = math.sqrt(dx * dx + dy * dy)
    if moved > TELEPORT then
        moved = 0
    end
    if moved > 0.001 then
        walker.movedAt = now
    end
    local running = player:isRunning() or player:isSprinting()
    walker.phase, walker.motion = PlayerAvatar.step(walker.phase, walker.motion, moved, now - walker.time,
        now - walker.movedAt < MOVING_MS, running and settings.runStride or settings.walkStride, settings.easeMs)
    walker.x, walker.y, walker.time = x, y, now
    local shape = walker.shape
    local dir = player:getDir()
    shape.fx, shape.fy = dir and dir:dx() or 0, dir and dir:dy() or 1
    local sitting = false
    if not postureFailed then
        local ok, result = pcall(seated, player)
        if ok then
            sitting = result
        else
            postureFailed = true
            Log.warn("reading whether the player sits failed; their silhouette stands from now on: "
                .. tostring(result))
        end
    end
    if sitting then
        shape.pose, shape.skeleton = EchoShapes.SIT, nil
    elseif walker.motion < STILL then
        shape.pose, shape.skeleton = EchoShapes.STAND, nil
    else
        local amplitude = walker.motion * (running and settings.runSwing or 1)
        shape.pose = EchoShapes.WALK
        shape.skeleton = EchoPainter.walkSkeleton(walker.skeleton, walker.phase, amplitude,
            running and settings.runLean * walker.motion or 0)
    end
end

local function renderAll()
    local now = getTimestampMs()
    for playerIndex = 0, 3 do
        local player = Darkness.isActive(playerIndex) and getSpecificPlayer(playerIndex) or nil
        if player ~= nil and not player:isDead() then
            local walker = walkerFor(playerIndex, player, now)
            pose(walker, player, now)
            local x, y, z = player:getX(), player:getY(), player:getZ()
            local p = Projection.update(walker.projection, playerIndex, x, y, z)
            LinePainter.begin(DRAWS)
            LinePainter.clipTo(playerIndex)
            EchoPainter.begin(p, x, y, EchoPainter.LIVE)
            EchoPainter.figureAt(walker.shape, 1, 0, 5, x, y, z)
        else
            walkers[playerIndex] = nil
        end
    end
end

---OnPreUIDraw, after the echo and the sounds. A failing game call switches LinePainter to its next way of drawing
---(the other renderers do the same); anything else switches the silhouette off, logged once.
function PlayerAvatar.render()
    if failed then
        return
    end
    local ok, err = pcall(renderAll)
    if ok then
        return
    end
    local mode = LinePainter.modeName()
    if LinePainter.drawFailed() and LinePainter.fallBack() then
        Log.warn("drawing the player's silhouette with " .. mode .. " failed (" .. tostring(err) .. "); switching to "
            .. LinePainter.modeName())
        return
    end
    failed = true
    Log.error("drawing the player's silhouette failed and is switched off: " .. tostring(err))
end

---A new player object took this index (new character, loaded save, respawn): its walk starts over.
---@param playerIndex integer
function PlayerAvatar.onPlayerCreated(playerIndex)
    walkers[playerIndex] = nil
end

---@param player IsoPlayer
function PlayerAvatar.onPlayerDeath(player)
    walkers[player:getPlayerNum()] = nil
end

return PlayerAvatar
