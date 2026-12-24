---What can take a character's sight during the game (design D19), with the chances from the world settings: a head wound
---from a zombie or a blade, falling face down on glass or stones while running, being hit by a car, drinking a deadly
---poison. Runs where the game keeps the character (EyeHazardEvents calls it in single player and on a server); only
---that a character fell on their face is seen where they are played, the server does not know it.
---A blind eye is still there (the serum and the surgery can help); a lost one is gone.
local Log = require("TotalBlindness/Log")
local Settings = require("TotalBlindness/Settings")
local Registries = require("TotalBlindness/Registries")
local Eyes = require("TotalBlindness/Eyes")
local Notice = require("TotalBlindness/Notice")
local ObjectKinds = require("TotalBlindness/ObjectKinds")

local EyeHazards = {}

EyeHazards.ZOMBIE = "zombie"
EyeHazards.BLADE = "blade"
EyeHazards.FALL = "fall"
EyeHazards.CAR = "car"
EyeHazards.POISON = "poison"

---cause -> the world setting with its chance
EyeHazards.CHANCES = {
    zombie = "EyeChanceZombie",
    blade = "EyeChanceBlade",
    fall = "EyeChanceFall",
    car = "EyeChanceCar",
    poison = "EyeChancePoison",
}

---What covers the eyes, best first.
EyeHazards.CLOSED = "closed"   -- a closed helmet, a gas or welding mask, a breathing set, a hazmat suit
EyeHazards.GOGGLES = "goggles"
EyeHazards.GLASSES = "glasses" -- ordinary ones: they help a little, and break into the eye

local CLOSED_DEFENSE = 50 -- a face covering with at least this scratch defence is hard (vanilla: masks 50-100, cloth 5-10)
-- Where the scratch defence misleads [game run, every garment of 42.23]: boxing headgear is hard but leaves the eyes
-- open, and a gas mask keeps its lenses without the filter.
local OPEN_FACED = { ["Base.Hat_BoxingRed"] = true, ["Base.Hat_BoxingBlue"] = true }
local WITH_LENSES = { ["Base.Hat_GasMask_nofilter"] = true }
local SOURCE_RANGE = 2.5  -- tiles: a zombie farther than this did not make the wound
local BLADE_MS = 1000     -- a wound this soon after a weapon's hit is the weapon's
-- The game's damage of a car's impact goes from 0 to 10: 13 km/h gives 0.1, 22 km/h 1.2 [game run]. A nudge does not cost
-- an eye, and neither do the wheels: over a body lying under them the game reports a small damage every tick [bytecode].
local CAR_DAMAGE = 1
local NEW_WOUND = 1       -- a wound's timer only falls while it heals (new ones start at several): a rise is a new wound
local LANDING_MS = 1100   -- from tripping on the run to the face on the ground [game run, filmed]

local STONE_ITEMS = { ["Base.Stone2"] = true, ["Base.LargeStone"] = true, ["Base.FlatStone"] = true,
    ["Base.SharpedStone"] = true }
local GLASS_ITEMS = { ["Base.BrokenGlass"] = true }

---Pure: the kind of the wound a body part got between two readings, the worst of several.
---@param before table|nil { scratch, cut, deep, bite } timers, nil for the first reading
---@return string|nil "bite", "deep", "cut" or "scratch"
function EyeHazards.newWound(before, now)
    if before == nil then
        return nil
    end
    local kinds = { "bite", "deep", "cut", "scratch" }
    for i = 1, #kinds do
        if now[kinds[i]] > before[kinds[i]] + NEW_WOUND then
            return kinds[i]
        end
    end
    return nil
end

---Pure: a chance behind what covers the eyes.
function EyeHazards.covered(chance, cover, closedProtection, glassesProtection)
    local protection = 0
    if cover == EyeHazards.CLOSED then
        protection = closedProtection
    elseif cover == EyeHazards.GOGGLES then
        protection = (closedProtection + glassesProtection) / 2
    elseif cover == EyeHazards.GLASSES then
        protection = glassesProtection
    end
    return chance * (1 - protection)
end

---Pure: what is left of the eye. detail: the wound's kind, or what the character fell on ("glass", "stones").
function EyeHazards.injuryOf(cause, detail, cover)
    if cause == EyeHazards.POISON then
        return Eyes.BLIND
    end
    if cover == EyeHazards.GLASSES or cause == EyeHazards.BLADE or detail == "glass"
        or (cause == EyeHazards.ZOMBIE and detail ~= "scratch") then
        return Eyes.LOST
    end
    return Eyes.BLIND
end

---Pure: which of the eyes that still see are hit. A deaf character always keeps one: without sight and hearing there is
---nothing left to play by.
---@param seeing table sides, from Eyes.SIDES
---@param roll number 0..1, picks the eye
---@return table sides
function EyeHazards.sidesHit(seeing, both, roll, deaf)
    if #seeing == 0 or (deaf and #seeing == 1) then
        return {}
    end
    if both and not deaf then
        return seeing
    end
    return { seeing[math.min(#seeing, math.floor(roll * #seeing) + 1)] }
end

---@return string|nil EyeHazards.CLOSED, GOGGLES or GLASSES
function EyeHazards.cover(player)
    local function defense(location)
        local item = location ~= nil and player:getWornItem(location) or nil
        if item == nil or not instanceof(item, "Clothing") then
            return nil
        end
        local fullType = item:getFullType()
        if OPEN_FACED[fullType] then
            return 0
        end
        return WITH_LENSES[fullType] and CLOSED_DEFENSE or item:getScratchDefense()
    end
    local at = ItemBodyLocation
    if defense(at.SCBA) or defense(at.SCBANOTANK) or defense(at.FULL_SUIT_HEAD) or defense(at.FULL_SUIT_HEAD_SCBA)
        or defense(at.MASK_FULL) or (defense(at.MASK_EYES) or 0) >= CLOSED_DEFENSE
        or (defense(at.FULL_HAT) or 0) >= CLOSED_DEFENSE then
        return EyeHazards.CLOSED
    end
    local glasses = defense(at.EYES)
    if glasses ~= nil then
        return glasses > 0 and EyeHazards.GOGGLES or EyeHazards.GLASSES
    end
    return nil
end

local function seeing(player)
    local sides = {}
    for i = 1, #Eyes.SIDES do
        if Eyes.state(player, Eyes.SIDES[i]) == Eyes.HEALTHY then
            sides[#sides + 1] = Eyes.SIDES[i]
        end
    end
    return sides
end

local TEXTS = {
    left = { blind = "IGUI_TotalBlindness_LeftEyeBlind", lost = "IGUI_TotalBlindness_LeftEyeLost" },
    right = { blind = "IGUI_TotalBlindness_RightEyeBlind", lost = "IGUI_TotalBlindness_RightEyeLost" },
}

---Something dangerous happened to the character's face: rolls the chance and applies the result.
---@return boolean whether an eye went out
function EyeHazards.strike(player, cause, detail)
    if not Settings.get("EyeInjuries") or player:isDead() or player:isGodMod() then
        return false
    end
    local deaf = Registries.getTrait("base:deaf")
    deaf = deaf ~= nil and player:hasTrait(deaf)
    local cover = cause ~= EyeHazards.POISON and EyeHazards.cover(player) or nil
    local chance = EyeHazards.covered(Settings.get(EyeHazards.CHANCES[cause]), cover,
        Settings.get("EyeProtectionClosed"), Settings.get("EyeProtectionGlasses"))
    local hit = ZombRandFloat(0, 1) < chance
    Log.debug("eyes: " .. cause .. " (" .. tostring(detail) .. "), cover " .. tostring(cover) .. ", chance "
        .. tostring(chance) .. ": " .. (hit and "hit" or "missed"))
    if not hit then
        return false
    end
    local both = cause == EyeHazards.POISON or ZombRandFloat(0, 1) < Settings.get("EyeChanceBoth")
    local sides = EyeHazards.sidesHit(seeing(player), both, ZombRandFloat(0, 1), deaf)
    local injury = EyeHazards.injuryOf(cause, detail, cover)
    for i = 1, #sides do
        Eyes.set(player, sides[i], injury)
        Notice.bad(player, TEXTS[sides[i]][injury])
    end
    return #sides > 0
end

---What lies on a square that can hurt an eye.
---@return string|nil "glass" or "stones"
function EyeHazards.groundOf(square)
    if square == nil then
        return nil
    end
    if square:getBrokenGlass() ~= nil then
        return "glass"
    end
    local stones = false
    local lying = square:getWorldObjects()
    for i = 0, lying:size() - 1 do
        local item = lying:get(i):getItem()
        local fullType = item ~= nil and item:getFullType() or nil
        if GLASS_ITEMS[fullType] then
            return "glass"
        end
        stones = stones or STONE_ITEMS[fullType] == true
    end
    local objects = square:getObjects()
    for i = 0, objects:size() - 1 do
        local sprite = objects:get(i):getSprite()
        local props = sprite ~= nil and sprite:getProperties() or nil
        if props ~= nil and (props:get("FootstepMaterial") == "Gravel"
            or ObjectKinds.named(props:get("CustomName"), props:get("GroupName")) == ObjectKinds.ROCK
            or ObjectKinds.flatRock(sprite:getName(), props:has("IsLow"), props:has(IsoFlagType.solid) or props:has(IsoFlagType.solidtrans))) then
            stones = true
        end
    end
    return stones and "stones" or nil
end

---What a character lying face down has under the face: their square, or the one ahead (glass first).
local function groundUnder(player)
    local square = player:getCurrentSquare()
    if square == nil then
        return nil
    end
    local forward = player:getForwardDirection()
    local ahead = getCell():getGridSquare(math.floor(player:getX() + forward:getX()),
        math.floor(player:getY() + forward:getY()), square:getZ())
    local here, there = EyeHazards.groundOf(square), EyeHazards.groundOf(ahead)
    return (here == "glass" or there == "glass") and "glass" or here or there
end

local watched = {} -- player -> { wounds, weapon = { at, sharp }, falling, ran, landAt }

local function watch(player)
    local entry = watched[player]
    if entry == nil then
        entry = {}
        watched[player] = entry
    end
    return entry
end

local function woundsOf(part)
    return { scratch = part:getScratchTime(), cut = part:getCutTime(), deep = part:getDeepWoundTime(),
        bite = part:getBiteTime() }
end

local function near(player, other)
    local dx, dy = other:getX() - player:getX(), other:getY() - player:getY()
    return math.floor(other:getZ()) == math.floor(player:getZ()) and dx * dx + dy * dy <= SOURCE_RANGE * SOURCE_RANGE
end

-- A new wound on the head: whose it is. Anything else (a fall, a car's windscreen, a debug menu) is not counted.
local function causeOf(player, entry, now)
    if entry.weapon ~= nil and now - entry.weapon.at <= BLADE_MS then
        return entry.weapon.sharp and EyeHazards.BLADE or nil
    end
    local attacker = player:getAttackedBy()
    if attacker ~= nil and instanceof(attacker, "IsoZombie") and near(player, attacker) then
        return EyeHazards.ZOMBIE
    end
    return nil
end

---Watches the head for new wounds. Call often.
function EyeHazards.watchWounds(player)
    local entry, now = watch(player), getTimestampMs()
    local wounds = woundsOf(player:getBodyDamage():getBodyPart(BodyPartType.Head))
    local wound = EyeHazards.newWound(entry.wounds, wounds)
    entry.wounds = wounds
    if wound ~= nil then
        local cause = causeOf(player, entry, now)
        if cause ~= nil then
            EyeHazards.strike(player, cause, wound)
        end
    end
end

---Watches a character played here for a fall on the run. Call often.
---@return boolean whether the face has just hit the ground
function EyeHazards.watchFall(player)
    local entry, now = watch(player), getTimestampMs()
    local falling = player:isBumpFall()
    -- "pushedFront" is a push in the chest: the character lands on their back [AnimSets/player/bumped]
    if falling and not entry.falling and entry.ran and player:getBumpFallType() ~= "pushedFront" then
        entry.landAt = now + LANDING_MS
    end
    entry.falling = falling
    entry.ran = player:isRunning() or player:isSprinting()
    if entry.landAt ~= nil and now >= entry.landAt then
        entry.landAt = nil
        return true
    end
    return false
end

---The character's face hit the ground: what lies there may hurt an eye.
function EyeHazards.onLanding(player)
    local ground = groundUnder(player)
    if ground ~= nil then
        EyeHazards.strike(player, EyeHazards.FALL, ground)
    end
end

local function isSharp(weapon)
    local script = weapon ~= nil and weapon:getScriptItem() or nil
    return script ~= nil and (script:containsWeaponCategory(WeaponCategory.SMALL_BLADE)
        or script:containsWeaponCategory(WeaponCategory.LONG_BLADE)
        or script:containsWeaponCategory(WeaponCategory.AXE)
        or script:containsWeaponCategory(WeaponCategory.SPEAR))
end

-- With injuries by other players switched off, only the world hurts an eye.
local function allowedFrom(attacker, victim)
    return Settings.get("EyeInjuryPvP") or attacker == nil or attacker == victim or not instanceof(attacker, "IsoPlayer")
end

---A weapon hit the character: whatever wound the head gets from it follows in EyeHazards.watchWounds.
function EyeHazards.onWeaponHit(attacker, victim, weapon)
    watch(victim).weapon = { at = getTimestampMs(), sharp = allowedFrom(attacker, victim) and isSharp(weapon) }
end

---A car hit the character.
function EyeHazards.onCarHit(player, damage)
    if damage >= CAR_DAMAGE and allowedFrom(player:getAttackedBy(), player) then
        EyeHazards.strike(player, EyeHazards.CAR, nil)
    end
end

---@param effect any the container's PoisonEffect before the drink
function EyeHazards.isDeadly(effect)
    return effect ~= nil and string.lower(tostring(effect)) == "deadly"
end

---@return boolean whether anything is remembered about the character
function EyeHazards.isWatched(player)
    return watched[player] ~= nil
end

---Drops what is remembered about a character who is gone.
function EyeHazards.forget(player)
    watched[player] = nil
end

---Drops what is remembered about everyone who is not among these (they left the server).
---@param present table player -> true
function EyeHazards.forgetOthers(present)
    for player in pairs(watched) do
        if not present[player] then
            watched[player] = nil
        end
    end
end

return EyeHazards
