---The eye surgeon's options in the world context menu. "Eye surgery on <name>" (Surgery) and "New left/right eye for
---<name>" (Transplant): shown when the right-click is on or next to another player with a blind or a lost eye. "Cut out
---an eye" (Transplant): on or next to a zombie's body, for a character who carries the spoon for it. When something is
---missing, the option is greyed out and its tooltip lists every missing requirement, so the players know what to fetch.
local Eyes = require("TotalBlindness/Eyes")
local Settings = require("TotalBlindness/Settings")
local Surgery = require("TotalBlindness/Surgery")
local Transplant = require("TotalBlindness/Transplant")
local Lang = require("TotalBlindness/Lang")
require("TotalBlindness/EyeSurgeryAction")
require("TotalBlindness/HarvestEyeAction")

local SurgeryMenu = {}

local NEW_EYE = { left = "UI_TotalBlindness_NewLeftEye", right = "UI_TotalBlindness_NewRightEye" }

local function operate(surgeon, patient, side)
    if luautils.walkAdj(surgeon, patient:getCurrentSquare()) then
        ISTimedActionQueue.add(TBEyeSurgeryAction:new(surgeon, patient, side))
    end
end

local function harvest(character, body)
    if luautils.walkAdj(character, body:getSquare()) then
        ISTimedActionQueue.add(TBHarvestEyeAction:new(character, body))
    end
end

local function percent(chance)
    return tostring(math.floor(chance * 100 + 0.5))
end

-- Greys the option out with everything that is missing, or shows what to expect.
local function explain(option, missing, ready, minLevel)
    local tooltip = ISWorldObjectContextMenu.addToolTip()
    if #missing > 0 then
        option.notAvailable = true
        local lines = { Lang.text("UI_TotalBlindness_Surgery_Needs") }
        for i = 1, #missing do
            -- The skill line names the level this server asks for (SurgeryMinLevel); other lines ignore it.
            lines[#lines + 1] = Lang.text(missing[i], tostring(minLevel))
        end
        tooltip.description = table.concat(lines, " <LINE> ")
    else
        tooltip.description = ready
    end
    option.toolTip = tooltip
end

local function addPatientOptions(context, surgeon, patient)
    local name = patient:getDisplayName()
    if Eyes.anyBlind(patient) then
        local facts = Surgery.facts(surgeon, patient, Eyes.anyBlind)
        explain(context:addOption(Lang.text("UI_TotalBlindness_EyeSurgery", name), surgeon, operate, patient),
            Surgery.missing(facts),
            Lang.text("UI_TotalBlindness_Surgery_Ready", percent(Settings.get("SurgerySuccessChance"))), facts.minLevel)
    end
    for _, side in ipairs(Eyes.SIDES) do
        if Transplant.enabled() and Eyes.state(patient, side) == Eyes.LOST then
            local facts = Transplant.facts(surgeon, patient, side)
            explain(context:addOption(Lang.text(NEW_EYE[side], name), surgeon, operate, patient, side),
                Surgery.missing(facts),
                Lang.text("UI_TotalBlindness_Transplant_Ready", percent(Settings.get("TransplantSuccessChance"))),
                facts.minLevel)
        end
    end
end

local function addBodyOption(context, character, body)
    local inventory = character:getInventory()
    local ready = Lang.text("UI_TotalBlindness_Harvest_Ready",
        percent(Transplant.spoilChance(character:getPerkLevel(Perks.Doctor)))) .. " <LINE> "
        .. Lang.text(inventory:getFirstTypeRecurse(Transplant.CONTAINER) ~= nil
            and "UI_TotalBlindness_Harvest_Container" or "UI_TotalBlindness_Harvest_Bare")
    explain(context:addOption(Lang.text("UI_TotalBlindness_CutOutEye"), character, harvest, body),
        Transplant.missingForHarvest(Transplant.harvestFacts(character, body)), ready)
end

---A zombie's body on or next to the clicked square: one that still has an eye to take, else any.
local function bodyNear(square)
    local cell, other = getCell(), nil
    for dx = -1, 1 do
        for dy = -1, 1 do
            local near = cell:getGridSquare(square:getX() + dx, square:getY() + dy, square:getZ())
            local bodies = near and near:getDeadBodys()
            for i = 0, bodies and bodies:size() - 1 or -1 do
                local body = bodies:get(i)
                if body:isZombie() then
                    if Transplant.canGive(body) then
                        return body
                    end
                    other = other or body
                end
            end
        end
    end
    return other
end

---A player with a blind or a lost eye (not an animal, not the surgeon) on or next to the clicked square.
local function patientNear(square, surgeon)
    local cell = getCell()
    for dx = -1, 1 do
        for dy = -1, 1 do
            local near = cell:getGridSquare(square:getX() + dx, square:getY() + dy, square:getZ())
            if near ~= nil then
                local moving = near:getMovingObjects()
                for i = 0, moving:size() - 1 do
                    local object = moving:get(i)
                    if instanceof(object, "IsoPlayer") and not instanceof(object, "IsoAnimal") and object ~= surgeon
                        and not object:isDead()
                        and (Eyes.anyBlind(object) or Eyes.anyLost(object)) then
                        return object
                    end
                end
            end
        end
    end
    return nil
end

---Events.OnFillWorldObjectContextMenu(playerIndex, context, worldobjects, test)
function SurgeryMenu.onFillWorldObjectContextMenu(playerIndex, context, worldobjects, test)
    if test then
        return
    end
    local surgeon = getSpecificPlayer(playerIndex)
    local first = worldobjects and worldobjects[1]
    local square = first and first:getSquare()
    if surgeon == nil or surgeon:isDead() or square == nil then
        return
    end
    local patient = patientNear(square, surgeon)
    if patient ~= nil then
        addPatientOptions(context, surgeon, patient)
    end
    if Transplant.enabled() and surgeon:getInventory():getFirstTypeRecurse(Transplant.SPOON) ~= nil then
        local body = bodyNear(square)
        if body ~= nil then
            addBodyOption(context, surgeon, body)
        end
    end
end

return SurgeryMenu
