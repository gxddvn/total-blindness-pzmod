---The "Read" entries of the inventory context menu under the blindness rules (BrailleReading; spec v2 §42–43).
---Vanilla builds them in ISInventoryPaneContextMenu.doLiteratureMenu and doPrintMediaMenu and greys them out
---when it is too dark. For a blind character:
---  * print (books, magazines, newspapers, pictures): a greyed-out "Read" that says they cannot see it;
---  * braille: a working "Read" with vanilla's other checks (illiterate, too hard, too simple, asleep), and
---    no light needed.
---A sighted character gets a greyed-out "Read" for braille. Everything else is vanilla.
local Log = require("TotalBlindness/Log")
local BlindnessManager = require("TotalBlindness/BlindnessManager")
local BrailleReading = require("TotalBlindness/BrailleReading")
local Lang = require("TotalBlindness/Lang")

local ReadingMenu = {}

local installed = false

local function disabled(context, text, tooltipText)
    local option = context:addOption(text)
    option.notAvailable = true
    local tooltip = ISInventoryPaneContextMenu.addToolTip()
    tooltip.description = tooltipText
    option.toolTip = tooltip
    return option
end

---Vanilla's reasons a skill book cannot be read yet (doLiteratureMenu, ISInventoryPaneContextMenu.lua:1051–1071).
---@return string|nil ContextMenu key
local function vanillaProblem(playerObj, item)
    if playerObj:hasTrait(CharacterTrait.ILLITERATE) then
        return "ContextMenu_Illiterate"
    end
    local skillBook = SkillBook[item:getSkillTrained()]
    local perk = skillBook and skillBook.perk
    if perk ~= nil then
        local level = playerObj:getPerkLevel(perk)
        if item:getLvlSkillTrained() ~= -1 and item:getLvlSkillTrained() > level + 1 then
            return "ContextMenu_TooComplicated"
        end
        if item:getMaxLevelTrained() ~= -1 and item:getMaxLevelTrained() <= level then
            return "ContextMenu_TooSimple"
        end
    end
    return nil
end

local function brailleMenu(context, items, player, playerObj, actualItems)
    for i = 1, #actualItems do
        local problem = vanillaProblem(playerObj, actualItems[i])
        if problem ~= nil then
            disabled(context, getText("ContextMenu_Read"), Lang.text(problem))
            return
        end
    end
    local option = context:addOption(getText("ContextMenu_Read"), items, ISInventoryPaneContextMenu.onLiteratureItems,
        player)
    if #actualItems == 1 then
        option.itemForTexture = actualItems[1]
    end
    if playerObj:isAsleep() then
        option.notAvailable = true
        local tooltip = ISInventoryPaneContextMenu.addToolTip()
        tooltip.description = getText("ContextMenu_NoOptionSleeping")
        option.toolTip = tooltip
    end
end

---@return boolean anyBraille, boolean anyPrint
local function kinds(actualItems)
    local anyBraille, anyPrint = false, false
    for i = 1, #actualItems do
        if BrailleReading.isBraille(actualItems[i]) then
            anyBraille = true
        else
            anyPrint = true
        end
    end
    return anyBraille, anyPrint
end

---Installs the wrappers once; call after vanilla UI files have loaded (OnGameBoot).
function ReadingMenu.install()
    if installed then
        return
    end
    installed = true
    local menu = ISInventoryPaneContextMenu
    if menu == nil or menu.doLiteratureMenu == nil then
        Log.warn("ISInventoryPaneContextMenu.doLiteratureMenu not found; the reading menu is vanilla")
        return
    end
    local originalLiterature = menu.doLiteratureMenu
    menu.doLiteratureMenu = function(context, items, player)
        local playerObj = getSpecificPlayer(player)
        if playerObj == nil then
            return originalLiterature(context, items, player)
        end
        local actualItems = ISInventoryPane.getActualUniqueItems(items)
        local anyBraille, anyPrint = kinds(actualItems)
        local blind = BlindnessManager.isActive(playerObj)
        if blind and anyPrint then
            disabled(context, getText("ContextMenu_Read"), Lang.text("UI_TotalBlindness_CannotSeeTextTooltip"))
        elseif not blind and anyBraille then
            disabled(context, getText("ContextMenu_Read"), Lang.text("UI_TotalBlindness_BrailleTooltip"))
        elseif blind then
            brailleMenu(context, items, player, playerObj, actualItems)
        else
            return originalLiterature(context, items, player)
        end
    end
    if menu.doPrintMediaMenu ~= nil then
        local originalPrintMedia = menu.doPrintMediaMenu
        menu.doPrintMediaMenu = function(context, items, player)
            local playerObj = getSpecificPlayer(player)
            if playerObj ~= nil and BlindnessManager.isActive(playerObj) then
                disabled(context, getText("ContextMenu_Inspect"), Lang.text("UI_TotalBlindness_CannotSeeTextTooltip"))
                return
            end
            return originalPrintMedia(context, items, player)
        end
    end
end

return ReadingMenu
