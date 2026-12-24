---Eye transplants (design D19): the only way back for an eye that is gone (Eyes.LOST). An eye is cut out of a fresh
---zombie body with an enucleation spoon (TBHarvestEyeAction), then another player puts it into the patient under the
---same conditions as the eye surgery (Surgery: First Aid 10, a medical room, the patient still, the tools), so
---nobody can do it alone. It works with TransplantSuccessChance; otherwise the new eye takes but is blind, and the
---serum or the surgery may still wake it. The world setting EyeTransplants switches all of it off.
---The eyes are Food items, so the game ages them and a fridge slows that down: an eye in a container keeps for a day,
---a bare one starts its last two hours. Everything here changes the game where it keeps the result: in single player,
---or on the server in multiplayer.
local Log = require("TotalBlindness/Log")
local Settings = require("TotalBlindness/Settings")
local Eyes = require("TotalBlindness/Eyes")
local Surgery = require("TotalBlindness/Surgery")
local Notice = require("TotalBlindness/Notice")

local Transplant = {}

Transplant.SPOON = "TotalBlindness.EyeSpoon"
Transplant.CONTAINER = "TotalBlindness.EyeContainer"
Transplant.EYE = "TotalBlindness.ZombieEye"
Transplant.EYE_IN_CONTAINER = "TotalBlindness.ZombieEyeInContainer"

Transplant.EYES_PER_BODY = 2
Transplant.BODY_HOURS = 12 -- a body older than this has no eye worth taking
Transplant.BARE_HOURS = 2  -- how long an eye without a container keeps

local TAKEN = "totalBlindnessEyesTaken" -- in the body's modData, saved with it
local SPOIL_AT_ZERO, SPOIL_PER_LEVEL = 0.5, 0.05

function Transplant.enabled()
    return Settings.get("EyeTransplants") == true
end

-- Cutting an eye out -----------------------------------------------------------------------------------------------

---Pure: the chance to ruin the eye while cutting it out: half at First Aid 0, none at 10.
function Transplant.spoilChance(level)
    return math.max(0, SPOIL_AT_ZERO - SPOIL_PER_LEVEL * level)
end

---Pure: what is missing to cut an eye out of a body, as translation keys.
---facts: { zombie, skeleton, hoursDead, eyesTaken, hasSpoon }
---@return table keys
function Transplant.missingForHarvest(facts)
    local missing = {}
    if not facts.zombie or facts.skeleton or facts.hoursDead > Transplant.BODY_HOURS then
        missing[#missing + 1] = "UI_TotalBlindness_Harvest_Body"
    end
    if facts.eyesTaken >= Transplant.EYES_PER_BODY then
        missing[#missing + 1] = "UI_TotalBlindness_Harvest_NoEyes"
    end
    if not facts.hasSpoon then
        missing[#missing + 1] = "UI_TotalBlindness_Harvest_Spoon"
    end
    return missing
end

function Transplant.harvestFacts(character, body)
    return {
        zombie = body:isZombie(),
        skeleton = body:isSkeleton(),
        hoursDead = getGameTime():getWorldAgeHours() - body:getDeathTime(),
        eyesTaken = body:getModData()[TAKEN] or 0,
        hasSpoon = character:getInventory():getFirstTypeRecurse(Transplant.SPOON) ~= nil,
    }
end

---@return boolean whether the body itself still has an eye worth taking
function Transplant.canGive(body)
    return not body:isSkeleton() and (body:getModData()[TAKEN] or 0) < Transplant.EYES_PER_BODY
        and getGameTime():getWorldAgeHours() - body:getDeathTime() <= Transplant.BODY_HOURS
end

-- Takes an item out of whatever the character carries it in.
local function useUp(item)
    local container = item:getContainer()
    container:Remove(item)
    if isServer() then
        sendRemoveItemFromContainer(container, item)
    end
end

---Cuts one eye out. It goes into an eye container if the character carries one.
---@return InventoryItem|nil the eye, nil when it was ruined
function Transplant.harvest(character, body)
    local data = body:getModData()
    data[TAKEN] = (data[TAKEN] or 0) + 1
    if isServer() then
        body:transmitModData()
    end
    local who = tostring(character:getUsername())
    if ZombRandFloat(0, 1) < Transplant.spoilChance(character:getPerkLevel(Perks.Doctor)) then
        Notice.bad(character, "IGUI_TotalBlindness_EyeRuined")
        Log.info("eye cut out by " .. who .. ": ruined")
        return nil
    end
    local inventory = character:getInventory()
    local container = inventory:getFirstTypeRecurse(Transplant.CONTAINER)
    if container ~= nil then
        useUp(container)
    end
    local eye = inventory:AddItem(container ~= nil and Transplant.EYE_IN_CONTAINER or Transplant.EYE)
    if container == nil then
        eye:setAge(eye:getOffAge() - Transplant.BARE_HOURS / 24)
    end
    if isServer() then
        sendAddItemToContainer(inventory, eye)
    end
    Notice.good(character, "IGUI_TotalBlindness_EyeTaken")
    Log.info("eye cut out by " .. who .. (container ~= nil and ", in a container" or ", bare"))
    return eye
end

-- The operation ----------------------------------------------------------------------------------------------------

---@return InventoryItem|nil an eye that is still good, one in a container first
function Transplant.findEye(inventory)
    for _, fullType in ipairs({ Transplant.EYE_IN_CONTAINER, Transplant.EYE }) do
        local eyes = inventory:getAllTypeRecurse(fullType)
        for i = 0, eyes:size() - 1 do
            local eye = eyes:get(i)
            eye:updateAge()
            if eye:isFresh() then
                return eye
            end
        end
    end
    return nil
end

---What Surgery.missing needs for a transplant into one eye socket (see Surgery.facts for withPosture).
function Transplant.facts(surgeon, patient, side, withPosture)
    local facts = Surgery.facts(surgeon, patient, function(player)
        return Eyes.state(player, side) == Eyes.LOST
    end, withPosture)
    facts.eyeMissing = Transplant.findEye(surgeon:getInventory()) == nil
    return facts
end

---Uses the eye and the supplies, and applies the result.
---@return boolean|nil whether the eye sees; nil when there was nothing to do, and nothing was used
function Transplant.operate(surgeon, patient, side)
    local eye = Transplant.findEye(surgeon:getInventory())
    if eye == nil or not Transplant.enabled() or Eyes.state(patient, side) ~= Eyes.LOST then
        return nil
    end
    Surgery.useSupplies(surgeon)
    useUp(eye)
    local chance = Settings.get("TransplantSuccessChance")
    local sees = Surgery.succeeds(chance, ZombRandFloat(0, 1))
    Eyes.set(patient, side, sees and Eyes.HEALTHY or Eyes.BLIND)
    if sees then
        Notice.good(patient, "IGUI_TotalBlindness_SurgeryWorked")
        Notice.good(surgeon, "IGUI_TotalBlindness_SurgeryWorkedSurgeon")
    else
        Notice.bad(patient, "IGUI_TotalBlindness_TransplantBlind")
        Notice.bad(surgeon, "IGUI_TotalBlindness_TransplantBlind")
    end
    Log.info("eye transplant by " .. tostring(surgeon:getUsername()) .. " on " .. tostring(patient:getUsername())
        .. ", " .. side .. " eye: " .. (sees and "sees" or "blind") .. " (chance " .. tostring(chance) .. ")")
    return sees
end

return Transplant
