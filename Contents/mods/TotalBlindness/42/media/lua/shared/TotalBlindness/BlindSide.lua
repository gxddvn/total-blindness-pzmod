---What a character with one eye out doesn't see (design D19, look B "dark side"): straight ahead the other eye makes up
---for it, and from there round to right behind them the blind eye's side is dark. Pure geometry on the game's map, kept
---apart from drawing (OneEyedSight), so another way of showing the world can use it.
---Directions are vectors on the map; angles are degrees away from where the character looks, towards the blind side.
local BlindnessManager = require("TotalBlindness/BlindnessManager")
local Eyes = require("TotalBlindness/Eyes")

local BlindSide = {}

BlindSide.FRONT_CLEAR, BlindSide.FRONT_DARK = 16, 42  -- the dark comes on between these two
BlindSide.BACK_DARK, BlindSide.BACK_CLEAR = 170, 180  -- and ends right behind, where the game's own shade goes on
local NEAR, FAR = 1.2, 1.8 -- tiles: what is this close is noticed anyway

---The side a character doesn't see, or nil with both eyes seeing or none (Total Blindness).
---@return string|nil Eyes.LEFT or Eyes.RIGHT
function BlindSide.of(player)
    local left = Eyes.state(player, Eyes.LEFT) ~= Eyes.HEALTHY
    local right = Eyes.state(player, Eyes.RIGHT) ~= Eyes.HEALTHY
    if left == right or BlindnessManager.isActive(player) then
        return nil
    end
    return left and Eyes.LEFT or Eyes.RIGHT
end

local function smooth(value, from, to)
    local t = math.max(0, math.min(1, (value - from) / (to - from)))
    return t * t * (3 - 2 * t)
end

---Pure: how dark a direction is, 0 to 1.
---@param angle number degrees, 0 to 180
function BlindSide.darknessAt(angle)
    return smooth(angle, BlindSide.FRONT_CLEAR, BlindSide.FRONT_DARK)
        * (1 - smooth(angle, BlindSide.BACK_DARK, BlindSide.BACK_CLEAR))
end

---Pure: the direction `angle` degrees away from the look direction (a unit vector), towards the blind side.
---On the map x runs down the screen to the right and y down to the left, so the left hand of someone looking along
---(1, 0) is at (0, -1).
---@return number x, number y
function BlindSide.direction(side, lookX, lookY, angle)
    local radians = math.rad(angle)
    local ahead, aside = math.cos(radians), math.sin(radians)
    if side == Eyes.RIGHT then
        aside = -aside
    end
    return ahead * lookX + aside * lookY, ahead * lookY - aside * lookX
end

---Pure: how dark it is at an offset of (dx, dy) tiles from the character, 0 (seen) to 1.
function BlindSide.darkness(side, lookX, lookY, dx, dy)
    local aside = dx * lookY - dy * lookX
    if side == Eyes.RIGHT then
        aside = -aside
    end
    if aside <= 0 then
        return 0
    end
    local distance = math.sqrt(dx * dx + dy * dy)
    if distance <= NEAR then
        return 0
    end
    local angle = math.deg(math.atan2(aside, dx * lookX + dy * lookY))
    return BlindSide.darknessAt(angle) * smooth(distance, NEAR, FAR)
end

return BlindSide
