---"Inject the serum" in the inventory context menu (Serum). Only a blind character can use it; a
---sighted one sees the option greyed out with the reason.
local BlindnessManager = require("TotalBlindness/BlindnessManager")
local Serum = require("TotalBlindness/Serum")
local Lang = require("TotalBlindness/Lang")
require("TotalBlindness/InjectSerumAction")

local SerumMenu = {}

local function inject(item, playerIndex)
    local playerObj = getSpecificPlayer(playerIndex)
    if playerObj == nil or item:getContainer() == nil then
        return
    end
    ISInventoryPaneContextMenu.transferIfNeeded(playerObj, item)
    ISTimedActionQueue.add(TBInjectSerumAction:new(playerObj, item))
end

---Events.OnFillInventoryObjectContextMenu(playerIndex, context, items)
function SerumMenu.onFillInventoryContextMenu(playerIndex, context, items)
    local playerObj = getSpecificPlayer(playerIndex)
    if playerObj == nil then
        return
    end
    local actualItems = ISInventoryPane.getActualItems(items)
    for i = 1, #actualItems do
        local item = actualItems[i]
        if item:getFullType() == Serum.TYPE then
            local option = context:addOption(Lang.text("UI_TotalBlindness_InjectSerum"), item, inject, playerIndex)
            if not BlindnessManager.isActive(playerObj) then
                option.notAvailable = true
                local tooltip = ISInventoryPaneContextMenu.addToolTip()
                tooltip.description = Lang.text("UI_TotalBlindness_SerumOnlyBlind")
                option.toolTip = tooltip
            end
            return
        end
    end
end

return SerumMenu
