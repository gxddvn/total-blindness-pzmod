---An infected eye (design D19): the one hurt to an eye that leaves time to act. A head wound that is infected (vanilla's
---own wound infection) can pass it on to an eye. The eye still sees, but the infection grows and after a few days blinds
---it. Eye drops hold it back for hours and keep a new one off; antibiotics kill it, twice as fast with the drops.
---That an eye is infected is a hidden trait (Eyes), which the game saves and sends to the player. How far it has got and
---how long the drops last are kept in world ModData under the character, like the serum's count (Serum), and only where
---the game keeps the character: in single player, or on the server in multiplayer.
local Log = require("TotalBlindness/Log")
local Settings = require("TotalBlindness/Settings")
local Registries = require("TotalBlindness/Registries")
local Eyes = require("TotalBlindness/Eyes")
local Serum = require("TotalBlindness/Serum")
local Notice = require("TotalBlindness/Notice")

local EyeInfection = {}

EyeInfection.DROPS = "TotalBlindness.EyeDrops"
EyeInfection.DROPS_HOURS = 8

EyeInfection.WORSE = "worse"
EyeInfection.HELD = "held"       -- by the drops
EyeInfection.HEALING = "healing" -- antibiotics are working

local TICKS_PER_DAY = 144 -- Events.EveryTenMinutes
local TICK_HOURS = 24 / TICKS_PER_DAY
local START = 0.1         -- how far a new infection is; at 1 the eye goes blind
local WARNING = 0.5
-- One dose of antibiotics works for about four hours of the game [game run], so it takes off some 0.15, or 0.3 with drops.
local ANTIBIOTICS_PER_HOUR, WITH_DROPS_PER_HOUR = 0.04, 0.08

local TEXTS = { left = "IGUI_TotalBlindness_LeftEyeInfected", right = "IGUI_TotalBlindness_RightEyeInfected" }

---Pure: the chance per ten minutes of the game that adds up to a chance per day.
function EyeInfection.chancePerTick(perDay)
    if perDay >= 1 then
        return 1
    end
    return 1 - (1 - math.max(0, perDay)) ^ (1 / TICKS_PER_DAY)
end

---Pure: which way an infection goes.
---@return string EyeInfection.WORSE, HELD or HEALING
function EyeInfection.course(antibiotics, drops)
    return antibiotics and EyeInfection.HEALING or drops and EyeInfection.HELD or EyeInfection.WORSE
end

---Pure: how far an infection moves in an hour.
---@param days number how long an untreated one takes to blind an eye
function EyeInfection.perHour(antibiotics, drops, days)
    if antibiotics then
        return drops and -WITH_DROPS_PER_HOUR or -ANTIBIOTICS_PER_HOUR
    end
    return drops and 0 or (1 - START) / (days * 24)
end

---Pure: which eye an infection may get into: one that sees and is not infected yet. A deaf character always keeps a
---sound one (EyeHazards.sidesHit).
---@param eyes table side -> { sees, infected }
---@return table sides
function EyeInfection.open(eyes, deaf)
    local sides, seeing = {}, 0
    for i = 1, #Eyes.SIDES do
        local eye = eyes[Eyes.SIDES[i]]
        if eye.sees then
            seeing = seeing + 1
            if not eye.infected then
                sides[#sides + 1] = Eyes.SIDES[i]
            end
        end
    end
    if deaf and (seeing < 2 or #sides < 2) then
        return {}
    end
    return sides
end

local function all()
    local data = ModData.getOrCreate(Serum.MOD_DATA)
    data.eyeInfections = data.eyeInfections or {}
    return data.eyeInfections
end

-- { left, right = how far (0..1), dropsUntil = world hours }, or nil
local function recordOf(player)
    return all()[Serum.characterKey(player)]
end

local function newRecordOf(player)
    local key = Serum.characterKey(player)
    local records = all()
    records[key] = records[key] or {}
    return records[key]
end

local function hoursNow()
    return getGameTime():getWorldAgeHours()
end

---@return number|nil until when the drops work, in world hours. A client knows it from the server.
function EyeInfection.dropsUntil(player)
    if isClient() then
        return Eyes.toldDropsUntil(player)
    end
    local record = recordOf(player)
    return record ~= nil and record.dropsUntil or nil
end

---@return number how many hours the drops still work; 0 without any
function EyeInfection.dropsHours(player)
    local dropsUntil = EyeInfection.dropsUntil(player)
    return dropsUntil ~= nil and math.max(0, dropsUntil - hoursNow()) or 0
end

local function onAntibiotics(player)
    return player:getReduceInfectionPower() > 0
end

---Which way the character's infected eyes are going. A client knows it from the server, which keeps the drops.
---@return string|nil EyeInfection.WORSE, HELD or HEALING; nil on a client that was not told yet
function EyeInfection.courseOf(player)
    if isClient() then
        return Eyes.toldCourse(player)
    end
    return EyeInfection.course(onAntibiotics(player), EyeInfection.dropsHours(player) > 0)
end

local function headInfected(player)
    return player:getBodyDamage():getBodyPart(BodyPartType.Head):isInfectedWound()
end

---@return boolean whether eye drops do anything: an eye is infected, or an infected head wound may reach one that sees
function EyeInfection.dropsHelp(player)
    if Eyes.anyInfected(player) then
        return true
    end
    return headInfected(player) and (Eyes.state(player, Eyes.LEFT) == Eyes.HEALTHY
        or Eyes.state(player, Eyes.RIGHT) == Eyes.HEALTHY)
end

---Uses the drops. Runs where the game applies action results (single player, or the server in multiplayer).
---@return boolean whether they were used
function EyeInfection.applyDrops(player, item)
    if not EyeInfection.dropsHelp(player) then
        return false -- checked again where it is applied: none are wasted
    end
    item:UseAndSync()
    newRecordOf(player).dropsUntil = hoursNow() + EyeInfection.DROPS_HOURS
    if Eyes.onChange ~= nil then
        Eyes.onChange(player) -- the player's client greys the drops out while these work
    end
    Notice.good(player, "IGUI_TotalBlindness_DropsIn")
    Log.info("eye drops used by " .. tostring(player:getUsername()))
    return true
end

---An eye gets infected.
function EyeInfection.infect(player, side)
    if Eyes.setInfected(player, side, true) then
        newRecordOf(player)[side] = START
        Notice.bad(player, TEXTS[side])
    end
end

local function isDeaf(player)
    local deaf = Registries.getTrait("base:deaf")
    return deaf ~= nil and player:hasTrait(deaf)
end

local function eyesOf(player)
    local eyes = {}
    for i = 1, #Eyes.SIDES do
        local side = Eyes.SIDES[i]
        eyes[side] = { sees = Eyes.state(player, side) == Eyes.HEALTHY, infected = Eyes.infected(player, side) }
    end
    return eyes
end

-- Moves one eye's infection on by ten minutes.
local function advance(player, record, side, perHour)
    local before = record[side] or START
    local now = before + perHour * TICK_HOURS
    if now <= 0 then
        record[side] = nil
        Eyes.setInfected(player, side, false)
        Notice.good(player, "IGUI_TotalBlindness_InfectionCured")
        return
    end
    if now >= 1 then
        local other = side == Eyes.LEFT and Eyes.RIGHT or Eyes.LEFT
        if isDeaf(player) and Eyes.state(player, other) ~= Eyes.HEALTHY then
            record[side] = 1 -- the last thing a deaf character has left: it hurts, but it sees
            return
        end
        record[side] = nil
        Eyes.set(player, side, Eyes.BLIND)
        Notice.bad(player, side == Eyes.LEFT and "IGUI_TotalBlindness_LeftEyeBlind"
            or "IGUI_TotalBlindness_RightEyeBlind")
        return
    end
    record[side] = now
    if before < WARNING and now >= WARNING then
        Notice.bad(player, "IGUI_TotalBlindness_InfectionHalf")
    end
end

---Ten minutes of the game pass for a character: infections move on, and an infected head wound may reach an eye.
---With eye injuries switched off in the world nothing gets worse, but what is there can still be treated.
function EyeInfection.everyTenMinutes(player)
    local harmful = Settings.get("EyeInjuries") == true and not player:isGodMod()
    local antibiotics, drops = onAntibiotics(player), EyeInfection.dropsHours(player) > 0
    if Eyes.anyInfected(player) then
        local record = newRecordOf(player)
        local perHour = EyeInfection.perHour(antibiotics, drops, Settings.get("EyeInfectionDays"))
        for i = 1, #Eyes.SIDES do
            local side = Eyes.SIDES[i]
            if Eyes.infected(player, side) and (perHour < 0 or harmful) then
                advance(player, record, side, perHour)
            end
        end
    elseif not drops then
        EyeInfection.forget(player)
    end
    if not harmful or antibiotics or drops or not headInfected(player) then
        return
    end
    local perDay = Settings.get("EyeInfectionChance")
    if Eyes.anyInfected(player) then
        perDay = perDay * Settings.get("EyeChanceBoth") -- both eyes at a time are as rare as from any other cause
    end
    if ZombRandFloat(0, 1) < EyeInfection.chancePerTick(perDay) then
        local sides = EyeInfection.open(eyesOf(player), isDeaf(player))
        if #sides > 0 then
            EyeInfection.infect(player, sides[math.min(#sides, math.floor(ZombRandFloat(0, 1) * #sides) + 1)])
        end
    end
end

---Drops what is kept about a character with nothing going on, or who died.
function EyeInfection.forget(player)
    all()[Serum.characterKey(player)] = nil
end

return EyeInfection
