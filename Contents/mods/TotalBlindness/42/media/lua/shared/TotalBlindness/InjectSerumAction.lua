---The timed action of injecting the Optic Nerve Serum (Serum). A global class in shared code, like vanilla's
---ISTakePillAction, so a multiplayer server can rebuild it by name; the result is applied in complete(), which
---runs in single player and on the server.
require "TimedActions/ISBaseTimedAction"
local BlindnessManager = require("TotalBlindness/BlindnessManager")
local Serum = require("TotalBlindness/Serum")
local Lang = require("TotalBlindness/Lang")

TBInjectSerumAction = ISBaseTimedAction:derive("TBInjectSerumAction")

local DURATION = 300 -- ticks: slow and careful

function TBInjectSerumAction:isValid()
    if not BlindnessManager.isActive(self.character) then
        return false
    end
    if isClient() and self.item then
        return self.character:getInventory():containsID(self.item:getID())
    end
    return self.character:getInventory():contains(self.item)
end

function TBInjectSerumAction:start()
    if isClient() and self.item then
        self.item = self.character:getInventory():getItemById(self.item:getID())
    end
    self.item:setJobType(Lang.text("UI_TotalBlindness_InjectSerum"))
    self.item:setJobDelta(0.0)
    self:setActionAnim(CharacterActionAnims.TakePills)
    self:setOverrideHandModels(nil, self.item)
end

function TBInjectSerumAction:update()
    self.item:setJobDelta(self:getJobDelta())
end

function TBInjectSerumAction:stop()
    self.item:setJobDelta(0.0)
    ISBaseTimedAction.stop(self)
end

function TBInjectSerumAction:perform()
    self.item:setJobDelta(0.0)
    ISBaseTimedAction.perform(self)
end

function TBInjectSerumAction:complete()
    Serum.treat(self.character, self.item)
    return true
end

function TBInjectSerumAction:getDuration()
    if self.character:isTimedActionInstant() then
        return 1
    end
    return DURATION
end

function TBInjectSerumAction:new(character, item)
    local o = ISBaseTimedAction.new(self, character)
    o.item = item
    o.maxTime = o:getDuration()
    return o
end

return TBInjectSerumAction
