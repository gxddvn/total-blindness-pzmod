---"Eye surgery on <name>" in the world context menu (Surgery): shown when the right-click is on or next to a
---blind player other than yourself. When something is missing, the option is greyed out and its tooltip lists
---every missing requirement, so the players know what to fetch.
local BlindnessManager = require("TotalBlindness/BlindnessManager")
local Settings = require("TotalBlindness/Settings")
local Surgery = require("TotalBlindness/Surgery")
local Lang = require("TotalBlindness/Lang")
require("TotalBlindness/EyeSurgeryAction")

local SurgeryMenu = {}

local function operate(surgeon, patient)
    if luautils.walkAdj(surgeon, patient:getCurrentSquare()) then
        ISTimedActionQueue.add(TBEyeSurgeryAction:new(surgeon, patient))
    end
end

local function addOption(context, surgeon, patient)
    local option = context:addOption(Lang.text("UI_TotalBlindness_EyeSurgery", patient:getDisplayName()), surgeon,
        operate, patient)
    local tooltip = ISWorldObjectContextMenu.addToolTip()
    local facts = Surgery.facts(surgeon, patient, BlindnessManager.isActive)
    local missing = Surgery.missing(facts)
    if #missing > 0 then
        option.notAvailable = true
        local lines = { Lang.text("UI_TotalBlindness_Surgery_Needs") }
        for i = 1, #missing do
            -- The skill line names the level this server asks for (SurgeryMinLevel); other lines ignore it.
            lines[#lines + 1] = Lang.text(missing[i], tostring(facts.minLevel))
        end
        tooltip.description = table.concat(lines, " <LINE> ")
    else
        tooltip.description = Lang.text("UI_TotalBlindness_Surgery_Ready",
            tostring(math.floor(Settings.get("SurgerySuccessChance") * 100 + 0.5)))
    end
    option.toolTip = tooltip
end

---A blind player (not an animal, not the surgeon) on or next to the clicked square.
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
                        and not object:isDead() and BlindnessManager.isActive(object) then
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
        addOption(context, surgeon, patient)
    end
end

return SurgeryMenu
