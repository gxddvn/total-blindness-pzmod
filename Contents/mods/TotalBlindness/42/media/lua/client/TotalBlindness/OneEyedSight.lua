---One-eyed sight (design D19, look B): the blind eye's side (BlindSide) is dark on the screen, and the zombies in it are
---not there to see. The game knows nothing of it: its field of view is one symmetric cone that no Lua call can bend, so
---for the game the character still sees both sides (accepted by the owner).
---The dark is a fan of black quads drawn over the world (WorldLayer), from around the character's body to beyond the
---screen. It leaves the body itself clear and fades in over a short way, so the character never disappears in it.
---Zombies: the game sets how solid each one is for each player (IsoPlayer.updateLOS) while the world updates, before
---OnTick, and draws them after it [bytecode]; OnTick is therefore the place to thin out those on the dark side. The game
---fades them back in by itself once they are not.
local Log = require("TotalBlindness/Log")
local BlindSide = require("TotalBlindness/BlindSide")
local LinePainter = require("TotalBlindness/LinePainter")
local Projection = require("TotalBlindness/Projection")

local OneEyedSight = {}

local DARK = 0.95      -- the dark side's opacity: the shape of the place just shows
local MAX_DRAWS = 200  -- quads per player and frame (the fan takes two for each pair of rays, about 140)
local RANGE = 45       -- tiles: zombies farther away are off any screen
local FADE_TEXTURE = "media/ui/TotalBlindness_Fade.png"

-- The room left around the character: ellipses about the middle of the body, in floor levels of screen height, and
-- circles on the ground, in tiles. The dark starts at the inner ones and is full at the outer ones.
local BODY_MIDDLE = 0.33
local INNER = { x = 0.20, y = 0.36, tiles = 0.7 }
local OUTER = { x = 0.42, y = 0.66, tiles = 1.3 }

-- The fan's rays, in degrees from the look direction: close together where the dark comes and goes.
local ANGLES = {}
do
    local function rays(from, to, step)
        for angle = from, to - step / 2, step do
            ANGLES[#ANGLES + 1] = angle
        end
    end
    rays(BlindSide.FRONT_CLEAR, BlindSide.FRONT_DARK, 0.65)
    rays(BlindSide.FRONT_DARK, BlindSide.BACK_DARK, 8)
    rays(BlindSide.BACK_DARK, BlindSide.BACK_CLEAR, 0.7)
    ANGLES[#ANGLES + 1] = BlindSide.BACK_CLEAR
end

---playerIndex -> the side that player doesn't see, or nil
local sides = {}
local failed = false
local lookFailed = false
local projection = {}

---Runs on every player update.
---@param player IsoPlayer
function OneEyedSight.update(player)
    local playerIndex = player:getPlayerNum()
    local side = not player:isDead() and BlindSide.of(player) or nil
    if side ~= sides[playerIndex] then
        sides[playerIndex] = side
        Log.info("one-eyed sight for player " .. tostring(playerIndex) .. ": " .. (side and "dark on the " .. side or "off"))
    end
end

function OneEyedSight.reset(playerIndex)
    sides[playerIndex] = nil
end

local looking
local function lookVector()
    return looking:getLookDirectionX(), looking:getLookDirectionY()
end

-- Where the character looks, as the game's own field of view has it (LightingJNI.updatePlayer [bytecode]): the head and
-- the aim, not only the feet.
local function lookOf(player)
    if not lookFailed then
        looking = player
        local ok, x, y = pcall(lookVector)
        looking = nil
        if ok then
            return x, y
        end
        lookFailed = true
        Log.warn("the look direction is not available (" .. tostring(x) .. "); the body's direction is used")
    end
    local forward = player:getForwardDirection()
    return forward:getX(), forward:getY()
end

---Pure: how far along a ray from the feet the clear room ends, in tiles.
---@param dx number screen pixels per tile of the ray
---@param dy number
---@param level number screen pixels per floor level
---@param room table INNER or OUTER
function OneEyedSight.edge(dx, dy, level, room)
    local rx, ry, down = room.x * level, room.y * level, BODY_MIDDLE * level
    local a = (dx / rx) * (dx / rx) + (dy / ry) * (dy / ry)
    local b = 2 * down * dy / (ry * ry)
    local c = (down / ry) * (down / ry) - 1 -- the feet are inside the ellipse: always below 0
    return math.max(room.tiles, (-b + math.sqrt(b * b - 4 * a * c)) / (2 * a))
end

-- Dark ----------------------------------------------------------------------------------------------------------------

local inner, outer, far = { x = {}, y = {} }, { x = {}, y = {} }, { x = {}, y = {} }

local function drawDark(playerIndex, side)
    local player = getSpecificPlayer(playerIndex)
    if player == nil or player:isDead() or player:isAsleep() then
        return
    end
    local lookX, lookY = lookOf(player)
    local p = Projection.update(projection, playerIndex, player:getX(), player:getY(), player:getZ())
    local level = Projection.levelHeight(p)
    local reach = getPlayerScreenWidth(playerIndex) + getPlayerScreenHeight(playerIndex) -- pixels: past every corner
    for i = 1, #ANGLES do
        local x, y = BlindSide.direction(side, lookX, lookY, ANGLES[i])
        local dx, dy = x * p.ax + y * p.bx, x * p.ay + y * p.by
        local t0, t1 = OneEyedSight.edge(dx, dy, level, INNER), OneEyedSight.edge(dx, dy, level, OUTER)
        local t2 = t1 + reach / math.sqrt(dx * dx + dy * dy)
        inner.x[i], inner.y[i] = p.ox + dx * t0, p.oy + dy * t0
        outer.x[i], outer.y[i] = p.ox + dx * t1, p.oy + dy * t1
        far.x[i], far.y[i] = p.ox + dx * t2, p.oy + dy * t2
    end
    local fade = getTexture(FADE_TEXTURE)
    LinePainter.begin(MAX_DRAWS)
    LinePainter.clipTo(playerIndex)
    for i = 1, #ANGLES - 1 do
        local j = i + 1
        LinePainter.style(0, 0, 0, DARK * BlindSide.darknessAt((ANGLES[i] + ANGLES[j]) / 2))
        LinePainter.fade(fade, inner.x[i], inner.y[i], outer.x[i], outer.y[i], outer.x[j], outer.y[j], inner.x[j],
            inner.y[j])
        LinePainter.fill(outer.x[i], outer.y[i], far.x[i], far.y[i], far.x[j], far.y[j], outer.x[j], outer.y[j])
    end
end

-- Zombies --------------------------------------------------------------------------------------------------------------

local function hideZombies(playerIndex, side)
    local player = getSpecificPlayer(playerIndex)
    if player == nil then
        return
    end
    local lookX, lookY = lookOf(player)
    local x, y = player:getX(), player:getY()
    local zombies = getCell():getZombieList()
    for i = 0, zombies:size() - 1 do
        local zombie = zombies:get(i)
        local dx, dy = zombie:getX() - x, zombie:getY() - y
        if dx < RANGE and dx > -RANGE and dy < RANGE and dy > -RANGE then
            local alpha = 1 - BlindSide.darkness(side, lookX, lookY, dx, dy)
            if alpha < 1 and zombie:getAlpha(playerIndex) > alpha then
                zombie:setAlphaAndTarget(playerIndex, alpha)
            end
        end
    end
end

-- For every player on this computer with one eye out. A failure is logged once and gives the whole picture back: zombies
-- must not be missing without the dark that explains it.
local function forEach(step, what)
    if failed or not LinePainter.quadsEnabled() then
        return
    end
    for playerIndex = 0, 3 do
        if sides[playerIndex] ~= nil then
            local ok, err = pcall(step, playerIndex, sides[playerIndex])
            if not ok then
                failed = true
                LinePainter.drawFailed() -- another overlay must not take this failure for its own
                Log.error(what .. " failed; one-eyed sight is switched off: " .. tostring(err))
                return
            end
        end
    end
end

---A step of WorldLayer.
function OneEyedSight.render()
    forEach(drawDark, "drawing the dark side")
end

---Events.OnTick
function OneEyedSight.onTick()
    forEach(hideZombies, "hiding zombies on the dark side")
end

---Tests only.
function OneEyedSight._reset()
    sides, failed, lookFailed = {}, false, false
end

return OneEyedSight
