---"Put in eye drops" in the inventory context menu (EyeInfection). Greyed out with the reason when they would be wasted.
local EyeInfection = require("TotalBlindness/EyeInfection")
local Lang = require("TotalBlindness/Lang")
require("TotalBlindness/EyeDropsAction")

local EyeDropsMenu = {}

local WASTED_HOURS = 1 -- with more than this left of the last drops, new ones would be wasted

local function putIn(item, playerIndex)
    local playerObj = getSpecificPlayer(playerIndex)
    if playerObj == nil or item:getContainer() == nil then
        return
    end
    ISInventoryPaneContextMenu.transferIfNeeded(playerObj, item)
    ISTimedActionQueue.add(TBEyeDropsAction:new(playerObj, item))
end

---Pure: why the drops would be wasted, as text; nil when they would not.
function EyeDropsMenu.reasonNot(helps, hoursLeft)
    if not helps then
        return Lang.text("UI_TotalBlindness_DropsNotNeeded")
    elseif hoursLeft > WASTED_HOURS then
        return Lang.text("UI_TotalBlindness_DropsWorking", tostring(math.ceil(hoursLeft)))
    end
    return nil
end

---Events.OnFillInventoryObjectContextMenu(playerIndex, context, items)
function EyeDropsMenu.onFillInventoryContextMenu(playerIndex, context, items)
    local playerObj = getSpecificPlayer(playerIndex)
    if playerObj == nil then
        return
    end
    local actualItems = ISInventoryPane.getActualItems(items)
    for i = 1, #actualItems do
        local item = actualItems[i]
        if item:getFullType() == EyeInfection.DROPS then
            local option = context:addOption(Lang.text("UI_TotalBlindness_EyeDrops"), item, putIn, playerIndex)
            local reason = EyeDropsMenu.reasonNot(EyeInfection.dropsHelp(playerObj), EyeInfection.dropsHours(playerObj))
            if reason ~= nil then
                option.notAvailable = true
                local tooltip = ISInventoryPaneContextMenu.addToolTip()
                tooltip.description = reason
                option.toolTip = tooltip
            end
            return
        end
    end
end

return EyeDropsMenu
