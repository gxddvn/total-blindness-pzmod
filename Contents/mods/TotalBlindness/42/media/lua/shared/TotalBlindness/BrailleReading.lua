---Reading for blind characters (spec v2 §42–43). A blind character cannot read print: books, magazines,
---newspapers and pictures are closed to them. Braille editions of the skill books (LearningData,
---tools/gen_learning_items.py) teach exactly what the printed book does, are read by touch and so need no
---light, and only a blind reader can read them.
---This file is shared so the same rules hold wherever the reading action is checked (client and server).
local Log = require("TotalBlindness/Log")
local BlindnessManager = require("TotalBlindness/BlindnessManager")
local LearningData = require("TotalBlindness/LearningData")
local Lang = require("TotalBlindness/Lang")

local BrailleReading = {}

BrailleReading.CANNOT_SEE = "IGUI_TotalBlindness_CannotSeeText"
BrailleReading.IS_BRAILLE = "IGUI_TotalBlindness_CannotReadBraille"

local PREFIX = LearningData.braillePrefix

local vanillaNames = {} -- vanilla skill book name -> true
for i = 1, #LearningData.brailleBooks do
    vanillaNames[LearningData.brailleBooks[i]] = true
end

---@param fullType string e.g. "TotalBlindness.BrailleBookCarpentry1"
---@return boolean
function BrailleReading.isBrailleType(fullType)
    return type(fullType) == "string" and string.sub(fullType, 1, #PREFIX) == PREFIX
end

---@param item InventoryItem
---@return boolean
function BrailleReading.isBraille(item)
    return item ~= nil and BrailleReading.isBrailleType(item:getFullType())
end

---The braille edition of a vanilla skill book named in a loot list, or nil.
---@param name string "BookCarpentry1" or "Base.BookCarpentry1"
---@return string|nil full type of the braille edition
function BrailleReading.brailleFor(name)
    if type(name) ~= "string" then
        return nil
    end
    if string.sub(name, 1, 5) == "Base." then
        name = string.sub(name, 6)
    end
    if vanillaNames[name] then
        return PREFIX .. name
    end
    return nil
end

---Why this reader cannot read this item at all, as an IG_UI key; nil when the blindness rules allow it.
---@param blind boolean
---@param braille boolean
---@return string|nil
function BrailleReading.problem(blind, braille)
    if blind and not braille then
        return BrailleReading.CANNOT_SEE
    elseif braille and not blind then
        return BrailleReading.IS_BRAILLE
    end
    return nil
end

---Vanilla ISReadABook:isValid without its light check (ISReadABook.lua:5–19 in 42.21): braille is read by
---touch. Keep in step with vanilla when the game updates.
local function validWithoutLight(action)
    local character, item = action.character, action.item
    local vehicle = character:getVehicle()
    if vehicle and vehicle:isDriver(character) then
        return not vehicle:isEngineRunning() or vehicle:getSpeed2D() == 0
    end
    local pages = item:getNumberOfPages()
    local pagesLeft = (pages > 0 and item:getAlreadyReadPages() <= pages) or pages < 0
    if isClient() then
        return character:getInventory():containsID(item:getID()) and pagesLeft
    end
    return character:getInventory():contains(item) and pagesLeft
end

local installed = false

---Wraps the reading action's check once (OnGameBoot, after vanilla's shared files have loaded).
function BrailleReading.install()
    if installed then
        return
    end
    if ISReadABook == nil or ISReadABook.isValid == nil then
        Log.warn("ISReadABook.isValid not found yet; blind reading rules are not installed")
        return
    end
    installed = true
    local original = ISReadABook.isValid
    ISReadABook.isValid = function(self)
        if self.item == nil or self.character == nil then
            return original(self)
        end
        local braille = BrailleReading.isBraille(self.item)
        local problem = BrailleReading.problem(BlindnessManager.isActive(self.character), braille)
        if problem ~= nil then
            HaloTextHelper.addBadText(self.character, Lang.text(problem))
            return false
        end
        if braille then
            return validWithoutLight(self)
        end
        return original(self)
    end
end

-- Vanilla's shared/TimedActions load before shared/TotalBlindness, so the action is usually there already.
-- The events are fallbacks, also for a dedicated server; installing twice changes nothing.
if ISReadABook ~= nil then
    BrailleReading.install()
end
Events.OnGameBoot.Add(BrailleReading.install)
Events.OnServerStarted.Add(BrailleReading.install)

return BrailleReading
